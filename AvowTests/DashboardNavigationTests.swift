import Testing
@testable import Avow

@Suite("DashboardNavigation")
@MainActor
struct DashboardNavigationTests {

    @Test func leaveModelPage_returnsToOverviewFromModelPages() {
        let navigation = DashboardNavigation()
        let pages: [DashboardView.SidebarItem] = [
            .project(Project(name: "Project")),
            .facet(Facet(name: "design")),
            .projectGroup(ProjectGroup(name: "Client A")),
        ]
        for page in pages {
            navigation.selection = page
            navigation.leaveModelPage()
            #expect(navigation.selection == .overview)
        }
    }

    @Test func leaveModelPage_keepsPagesWithoutAModel() {
        let navigation = DashboardNavigation()
        navigation.selection = .calendar
        navigation.leaveModelPage()
        #expect(navigation.selection == .calendar)
    }

    @Test func whileUnloaded_unloadsOnlyDuringWork() {
        let navigation = DashboardNavigation()
        navigation.selection = .project(Project(name: "Project"))
        var duringWork: (unloaded: Bool, selection: DashboardView.SidebarItem?)?

        navigation.whileUnloaded { duringWork = (navigation.isUnloaded, navigation.selection) }

        #expect(duringWork?.unloaded == true)
        #expect(duringWork?.selection == .overview)
        #expect(navigation.isUnloaded == false)
    }
}
