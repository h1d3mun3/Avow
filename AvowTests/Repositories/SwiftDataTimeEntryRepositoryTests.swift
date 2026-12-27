import Testing
import Foundation
import SwiftData
@testable import Avow

@Suite("SwiftDataTimeEntryRepository")
struct SwiftDataTimeEntryRepositoryTests {

    private func makeRepository() throws -> (SwiftDataTimeEntryRepository, ModelContext) {
        let context = try makeInMemoryContext()
        return (SwiftDataTimeEntryRepository(context: context), context)
    }

    /// Inserts a Project -> Task -> TimeEntry chain and returns the entry.
    private func makeEntry(
        in context: ModelContext,
        startDate: Date = Date(timeIntervalSinceReferenceDate: 0)
    ) -> TimeEntry {
        let project = Project(name: "P")
        context.insert(project)
        let task = Task(name: "T", project: project)
        context.insert(task)
        let entry = TimeEntry(startDate: startDate, task: task)
        context.insert(entry)
        return entry
    }

    /// Inserts a Project -> Task chain and returns the task.
    private func makeTask(in context: ModelContext) -> Task {
        let project = Project(name: "P")
        context.insert(project)
        let task = Task(name: "T", project: project)
        context.insert(task)
        return task
    }

    @Test func start_insertsRunningEntry() throws {
        let (repo, context) = try makeRepository()
        let task = makeTask(in: context)

        let entry = try repo.start(task: task)

        #expect(entry.endDate == nil)

        let persisted = try context.fetch(FetchDescriptor<TimeEntry>())
        #expect(persisted.contains { $0.id == entry.id })
    }

    @Test func stop_setsEndDate() throws {
        let (repo, context) = try makeRepository()
        let task = makeTask(in: context)
        let entry = try repo.start(task: task)

        try repo.stop(entry)

        #expect(entry.endDate != nil)
    }

    @Test func fetchRunning_returnsTheRunningEntry() throws {
        let (repo, context) = try makeRepository()
        let task = makeTask(in: context)
        let entry = try repo.start(task: task)

        let running = try repo.fetchRunning()

        #expect(running?.id == entry.id)
    }

    @Test func fetchRunning_nilWhenNoneRunning() throws {
        let (repo, context) = try makeRepository()
        let task = makeTask(in: context)
        let entry = try repo.start(task: task)
        try repo.stop(entry)

        let running = try repo.fetchRunning()

        #expect(running == nil)
    }

    @Test(arguments: [[0.0, 100.0], [100.0, 0.0]])
    func fetchRunning_severalRunning_returnsLatestStart(starts: [TimeInterval]) throws {
        let (repo, context) = try makeRepository()
        for start in starts {
            _ = makeEntry(in: context, startDate: Date(timeIntervalSinceReferenceDate: start))
        }
        try context.save()

        let running = try repo.fetchRunning()

        #expect(running?.startDate == Date(timeIntervalSinceReferenceDate: 100))
    }

    @Test func update_changesStartDate() throws {
        let (repo, context) = try makeRepository()
        let entry = makeEntry(in: context, startDate: Date(timeIntervalSinceReferenceDate: 0))
        entry.endDate = Date(timeIntervalSinceReferenceDate: 3600)

        let newStart = Date(timeIntervalSinceReferenceDate: 1000)
        try repo.update(entry, start: newStart, end: entry.endDate)

        #expect(entry.startDate == newStart)
    }

    @Test func update_runningEntry_doesNotSetEnd() throws {
        let (repo, context) = try makeRepository()
        let entry = makeEntry(in: context)
        // A running entry has no end date.
        #expect(entry.endDate == nil)

        try repo.update(
            entry,
            start: entry.startDate,
            end: Date(timeIntervalSinceReferenceDate: 3600)
        )

        // The guard must keep a running entry running even when an end is passed.
        #expect(entry.endDate == nil)
    }

    @Test func update_stoppedEntry_setsEnd() throws {
        let (repo, context) = try makeRepository()
        let entry = makeEntry(in: context)
        entry.endDate = Date(timeIntervalSinceReferenceDate: 3600)

        let newEnd = Date(timeIntervalSinceReferenceDate: 7200)
        try repo.update(entry, start: entry.startDate, end: newEnd)

        #expect(entry.endDate == newEnd)
    }

    @Test func update_throwsWhenEndBeforeStart() throws {
        let (repo, context) = try makeRepository()
        let entry = makeEntry(in: context)
        entry.endDate = Date(timeIntervalSinceReferenceDate: 3600)

        let start = Date(timeIntervalSinceReferenceDate: 1000)
        let end = Date(timeIntervalSinceReferenceDate: 500)
        #expect(throws: TimeEntryRepositoryError.self) {
            try repo.update(entry, start: start, end: end)
        }
    }

    @Test func update_allowsMovingBothTimesIntoThePast() throws {
        let (repo, context) = try makeRepository()
        let entry = makeEntry(in: context, startDate: Date(timeIntervalSinceReferenceDate: 100_000))
        entry.endDate = Date(timeIntervalSinceReferenceDate: 103_600)

        let newStart = Date(timeIntervalSinceReferenceDate: 0)
        let newEnd = Date(timeIntervalSinceReferenceDate: 3600)
        try repo.update(entry, start: newStart, end: newEnd)

        #expect(entry.startDate == newStart)
        #expect(entry.endDate == newEnd)
    }

    @Test func update_stoppedEntry_canResetToRunning() throws {
        let (repo, context) = try makeRepository()
        let entry = makeEntry(in: context)
        entry.endDate = Date(timeIntervalSinceReferenceDate: 3600)

        try repo.update(entry, start: entry.startDate, end: nil)

        #expect(entry.endDate == nil)
    }

    @Test func add_insertsCompletedEntry() throws {
        let (repo, context) = try makeRepository()
        let task = makeTask(in: context)
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let end = Date(timeIntervalSinceReferenceDate: 3600)

        let entry = try repo.add(task: task, start: start, end: end)

        #expect(entry.startDate == start)
        #expect(entry.endDate == end)
        #expect(entry.task?.id == task.id)

        let persisted = try context.fetch(FetchDescriptor<TimeEntry>())
        #expect(persisted.contains { $0.id == entry.id })
    }

    @Test func add_throwsWhenEndBeforeStart() throws {
        let (repo, context) = try makeRepository()
        let task = makeTask(in: context)
        let start = Date(timeIntervalSinceReferenceDate: 3600)
        let end = Date(timeIntervalSinceReferenceDate: 0)

        #expect(throws: TimeEntryRepositoryError.self) {
            _ = try repo.add(task: task, start: start, end: end)
        }
    }

    @Test func add_allowsEqualStartAndEnd() throws {
        let (repo, context) = try makeRepository()
        let task = makeTask(in: context)
        let instant = Date(timeIntervalSinceReferenceDate: 0)

        let entry = try repo.add(task: task, start: instant, end: instant)

        #expect(entry.startDate == instant)
        #expect(entry.endDate == instant)
    }

    @Test func add_entryIsLinkedToTask() throws {
        let (repo, context) = try makeRepository()
        let task = makeTask(in: context)

        let entry = try repo.add(
            task: task,
            start: Date(timeIntervalSinceReferenceDate: 0),
            end: Date(timeIntervalSinceReferenceDate: 60)
        )

        #expect(task.timeEntries.contains { $0.id == entry.id })
    }

    @Test func delete_removesEntry() throws {
        let (repo, context) = try makeRepository()
        let entry = makeEntry(in: context)
        try context.save()

        try repo.delete(entry)

        let remaining = try context.fetch(FetchDescriptor<TimeEntry>())
        #expect(remaining.isEmpty)
    }
}
