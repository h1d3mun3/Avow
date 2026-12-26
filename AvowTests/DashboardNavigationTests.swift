import Testing
@testable import Avow

@Suite("DashboardNavigation")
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
}
