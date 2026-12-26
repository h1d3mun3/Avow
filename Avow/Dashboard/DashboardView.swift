import SwiftUI

struct DashboardView: View {
    @Environment(Repositories.self) private var repositories
    @Environment(DashboardNavigation.self) private var navigation

    enum SidebarItem: Hashable {
        case overview
        case calendar
        case project(Project)
        case facet(Facet)
        case projectGroup(ProjectGroup)
    }

    @State private var showingNewTask = false

    /// The project whose detail is on screen, if any — the default home for a new task.
    private var shownProject: Project? {
        if case .project(let project) = navigation.selection { return project }
        return nil
    }

    var body: some View {
        if navigation.isUnloaded {
            Color.clear
        } else {
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        @Bindable var navigation = navigation

        NavigationSplitView {
            SidebarView(selection: $navigation.selection, projectRepository: repositories.project)
        } detail: {
            switch navigation.selection {
            case .overview, .none:
                OverviewView()
            case .calendar:
                CalendarView()
            case .project(let project):
                ProjectDetailView(project: project, taskRepository: repositories.task)
                    .id(project.id)
            case .facet(let facet):
                FacetDetailView(facet: facet)
                    .id(facet.id)
            case .projectGroup(let group):
                ProjectGroupDetailView(group: group)
                    .id(group.id)
            }
        }
        .focusedSceneValue(\.showSidebarItemAction) { navigation.selection = $0 }
        .focusedSceneValue(\.newTaskAction) { showingNewTask = true }
        .sheet(isPresented: $showingNewTask) {
            NewTaskSheet(preferredProject: shownProject) { project in
                navigation.selection = .project(project)
            }
        }
    }
}
