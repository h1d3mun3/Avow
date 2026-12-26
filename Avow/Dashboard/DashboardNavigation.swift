import Observation

/// Which page the Dashboard window is showing.
///
/// Lives outside `DashboardView` because Settings is a separate window: wiping the store from there
/// has to move the Dashboard off any page backed by a model that is about to be deleted.
@Observable
final class DashboardNavigation {
    var selection: DashboardView.SidebarItem? = .overview

    /// Returns to Overview if the current page holds a model. Call before deleting all data.
    func leaveModelPage() {
        switch selection {
        case .project, .facet, .projectGroup: selection = .overview
        case .overview, .calendar, .none: break
        }
    }
}
