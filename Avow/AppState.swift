import Combine
import Foundation
import SwiftData

@Observable
final class AppState {
    /// The currently running time entry, if any.
    var activeEntry: TimeEntry?

    /// Incremented every second while tracking, to trigger SwiftUI updates.
    var tick: UInt64 = 0

    /// Fired synchronously whenever `activeEntry` changes (start, stop, switch, restore). Lets
    /// non-SwiftUI observers (MenuBarStatusController's AppKit-driven status item) refresh
    /// immediately instead of waiting for their own poll interval.
    var onActiveEntryChange: (() -> Void)?

    /// Fired synchronously on the same 1s timer tick that increments `tick`. Lets non-SwiftUI
    /// observers stay in lockstep with the SwiftUI views that read `liveDuration` instead of
    /// running their own, independently-phased poll timer (which would visibly drift out of sync
    /// with the SwiftUI-rendered clocks by up to ~1s).
    var onTick: (() -> Void)?

    private let clock: any AppClock
    private let timeEntries: any TimeEntryRepository
    private var clockToken: ClockToken?
    @ObservationIgnored private var deletionObserver: AnyCancellable?

    var isTracking: Bool {
        activeEntry != nil
    }

    /// Reads `tick` so SwiftUI re-renders every second while tracking, then returns the entry's current duration.
    func liveDuration(of entry: TimeEntry) -> TimeInterval {
        _ = tick
        return entry.duration
    }

    init(clock: any AppClock = SystemClock(), timeEntries: any TimeEntryRepository) {
        self.clock = clock
        self.timeEntries = timeEntries
    }

    // MARK: - Timer control

    /// Start tracking a task. Stops any currently running entry first.
    func startTracking(task: Task) {
        if let current = activeEntry {
            // Fire-and-forget: AppState has no error channel; a persistence failure is intentionally swallowed.
            try? timeEntries.stop(current)
        }

        // Fire-and-forget: AppState has no error channel; a persistence failure is intentionally swallowed.
        activeEntry = try? timeEntries.start(task: task)

        startDisplayTimer()
        onActiveEntryChange?()
    }

    /// Stop the currently running entry.
    func stopTracking() {
        guard let entry = activeEntry else { return }
        // Fire-and-forget: AppState has no error channel; a persistence failure is intentionally swallowed.
        try? timeEntries.stop(entry)
        activeEntry = nil

        stopDisplayTimer()
        onActiveEntryChange?()
    }

    /// Switch to a different task (stop current, start new).
    func switchTask(to task: Task) {
        startTracking(task: task)
    }

    // MARK: - Display timer

    private func startDisplayTimer() {
        stopDisplayTimer()
        clockToken = clock.scheduleRepeating(interval: 1.0) { [weak self] in
            self?.tick += 1
            self?.onTick?()
        }
    }

    private func stopDisplayTimer() {
        clockToken?.cancel()
        clockToken = nil
    }

    // MARK: - Bulk data changes

    /// Drops the reference to the running entry without stopping it. Call before deleting all data,
    /// so nothing reads a deleted entry, then `restoreActiveEntry()` to pick up whatever is running
    /// afterwards (the same entry, if the deletion was rolled back).
    func releaseActiveEntry() {
        guard activeEntry != nil else { return }
        activeEntry = nil
        stopDisplayTimer()
        onActiveEntryChange?()
    }

    /// Runs `work`, which may stop, start, change or delete entries behind AppState's back, then
    /// picks up whatever is running afterwards.
    func whileReleased(_ work: () -> Void) {
        releaseActiveEntry()
        work()
        restoreActiveEntry()
    }

    // MARK: - Deletion of the running entry

    /// Releases the running entry once a save in `context` has deleted it, directly or by cascade
    /// from its task or project, so that no delete path has to remember to. `context` must be the
    /// one `activeEntry` belongs to, and be used on the main actor.
    ///
    /// This acts after the save. Bulk deletions still need `releaseActiveEntry()` beforehand.
    func releaseActiveEntryWhenDeleted(from context: ModelContext) {
        deletionObserver = NotificationCenter.default
            .publisher(for: ModelContext.didSave, object: context)
            .sink { [weak self] notification in
                let key = ModelContext.NotificationKey.deletedIdentifiers.rawValue
                let deleted = notification.userInfo?[key] as? [PersistentIdentifier] ?? []
                // Delivered synchronously on the saving thread, which is the main one.
                MainActor.assumeIsolated {
                    guard let self, let entry = self.activeEntry,
                          deleted.contains(entry.persistentModelID) else { return }
                    self.releaseActiveEntry()
                }
            }
    }

    // MARK: - Restore state on launch

    /// Called once at launch to check if there's an unfinished entry
    /// (e.g. app crashed while tracking).
    func restoreActiveEntry() {
        if let running = try? timeEntries.fetchRunning() {
            activeEntry = running
            startDisplayTimer()
            onActiveEntryChange?()
        }
    }
}
