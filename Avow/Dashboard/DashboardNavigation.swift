import AppKit
import Observation

/// Which page the Dashboard window is showing.
///
/// Lives outside `DashboardView` because Settings is a separate window: wiping the store from there
/// has to take the Dashboard's content down first, wherever it is.
@MainActor
@Observable
final class DashboardNavigation {
    var selection: DashboardView.SidebarItem? = .overview

    /// While true the Dashboard shows nothing, so no view holds a model.
    private(set) var isUnloaded = false

    /// Runs `work`, which deletes models in bulk, with the Dashboard's content taken down.
    ///
    /// The sidebar and most pages cache models or derive from them, and SwiftUI may re-evaluate such
    /// a view after the delete but before its `@Query` refreshes. Reading a deleted model's
    /// attributes traps, so the views have to be gone before `work` starts, not just scheduled to go.
    func whileUnloaded(_ work: () -> Void) {
        leaveModelPage()
        isUnloaded = true
        // Apply the change now rather than on the next run-loop pass.
        for window in NSApp.windows { window.contentView?.layoutSubtreeIfNeeded() }
        work()
        isUnloaded = false
    }

    /// Returns to Overview if the current page holds a model.
    func leaveModelPage() {
        switch selection {
        case .project, .facet, .projectGroup: selection = .overview
        case .overview, .calendar, .none: break
        }
    }
}
