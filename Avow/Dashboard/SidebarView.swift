import SwiftUI
import SwiftData
import AppKit

struct SidebarView: View {
    @Environment(AppState.self) private var appState
    @Environment(Repositories.self) private var repositories
    @Environment(TimeRoundingSettings.self) private var roundingSettings

    @Query(sort: \Project.sortOrder)
    private var projects: [Project]

    @Query(sort: \Facet.name)
    private var facets: [Facet]

    @Query(sort: \ProjectGroup.name)
    private var projectGroups: [ProjectGroup]

    @State private var viewModel: SidebarViewModel

    @Binding var selection: DashboardView.SidebarItem?

    @State private var showingNewProject = false
    @State private var renamingProject: Project?
    @State private var renameText: String = ""
    @FocusState private var renameFieldFocused: Bool
    @State private var showArchived = false
    @State private var showArchivedFacets = false
    @State private var showArchivedProjectGroups = false
    @State private var showProjects = true
    @State private var showFacets = true
    @State private var showProjectGroups = true
    @State private var projectToDelete: Project?
    @State private var renamingFacet: Facet?
    @State private var facetToDelete: Facet?
    @State private var renamingProjectGroup: ProjectGroup?
    @State private var projectGroupToDelete: ProjectGroup?
    @State private var projectForGroupPicker: Project?
    @State private var dropTargetProjectID: Project.ID?
    @State private var errorMessage: String?

    init(selection: Binding<DashboardView.SidebarItem?>, projectRepository: any ProjectRepository) {
        _selection = selection
        _viewModel = State(initialValue: SidebarViewModel(projectRepository: projectRepository))
    }

    var body: some View {
        List(selection: $selection) {
            NavigationLink(value: DashboardView.SidebarItem.overview) {
                Label("Overview", systemImage: "square.grid.2x2")
            }
            NavigationLink(value: DashboardView.SidebarItem.calendar) {
                Label("Calendar", systemImage: "calendar")
            }

            projectsSection
            archivedSection
            projectGroupsSection
            archivedProjectGroupsSection
            facetsSection
            archivedFacetsSection
        }
        .listStyle(.sidebar)
        // Return on the selected project, facet or group renames it inline. While a name field is
        // being edited the field editor is first responder and handles Return itself, so leave it be.
        .onKeyPress(.return) {
            guard !(NSApp.keyWindow?.firstResponder is NSText), renameInProgress == false else { return .ignored }
            switch selection {
            case .project(let project) where !project.isArchived: beginRename(project)
            case .facet(let facet) where !facet.isArchived: beginRename(facet)
            case .projectGroup(let group) where !group.isArchived: beginRename(group)
            default: return .ignored
            }
            return .handled
        }
        .onChange(of: projects, initial: true) { _, new in
            viewModel.update(projects: new)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            List(selection: $selection) {
                NavigationLink(value: DashboardView.SidebarItem.settings) {
                    Label("Settings", systemImage: "gear")
                }
            }
            .listStyle(.sidebar)
            .scrollDisabled(true)
            .frame(height: 44)
        }
        .frame(minWidth: 200)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingNewProject = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("New project")
            }
        }
        .sheet(isPresented: $showingNewProject) {
            NewProjectSheet()
        }
        .confirmationDialog(
            "Delete \"\(projectToDelete?.name ?? "")\"?",
            isPresented: Binding(get: { projectToDelete != nil }, set: { if !$0 { projectToDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Delete Project", role: .destructive) {
                if let project = projectToDelete {
                    if case .project(let selected) = selection, selected.id == project.id {
                        selection = .overview
                    }
                    do { try repositories.project.delete(project) } catch { errorMessage = error.localizedDescription }
                }
                projectToDelete = nil
            }
        } message: {
            Text("All tasks and time records in this project will be permanently deleted.")
        }
        .confirmationDialog(
            "Delete \"\(facetToDelete?.name ?? "")\"?",
            isPresented: Binding(get: { facetToDelete != nil }, set: { if !$0 { facetToDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Delete Facet", role: .destructive) {
                if let facet = facetToDelete {
                    if case .facet(let selected) = selection, selected.id == facet.id {
                        selection = .overview
                    }
                    do { try repositories.facet.delete(facet) } catch { errorMessage = error.localizedDescription }
                }
                facetToDelete = nil
            }
        } message: {
            Text("This facet will be removed from every task that carries it. Time records are not affected.")
        }
        .confirmationDialog(
            "Delete \"\(projectGroupToDelete?.name ?? "")\"?",
            isPresented: Binding(get: { projectGroupToDelete != nil }, set: { if !$0 { projectGroupToDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Delete Group", role: .destructive) {
                if let group = projectGroupToDelete {
                    if case .projectGroup(let selected) = selection, selected.id == group.id {
                        selection = .overview
                    }
                    do { try repositories.projectGroup.delete(group) } catch { errorMessage = error.localizedDescription }
                }
                projectGroupToDelete = nil
            }
        } message: {
            Text("This group will be removed from every project that carries it. Time records are not affected.")
        }
        .errorAlert($errorMessage)
    }

    @ViewBuilder
    private var projectsSection: some View {
        Section("Projects", isExpanded: $showProjects) {
            ForEach(viewModel.activeProjects) { project in
                NavigationLink(value: DashboardView.SidebarItem.project(project)) {
                    HStack(spacing: 8) {
                        if renamingProject?.id == project.id {
                            TextField("", text: $renameText)
                                .textFieldStyle(.plain)
                                .focused($renameFieldFocused)
                                .onSubmit { commitRename() }
                                .onExitCommand { renamingProject = nil }
                        } else {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(project.name)
                                if let groups = groupNames(for: project) {
                                    Text(groups)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            let total = roundingSettings.display(project.totalDuration)
                            Text(total.shortFormatted)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    .padding(.vertical, 2)
                    .background(
                        dropTargetProjectID == project.id ? Color.accentColor.opacity(0.25) : .clear,
                        in: RoundedRectangle(cornerRadius: 6)
                    )
                }
                .dropDestination(for: TaskTransfer.self) { transfers, _ in
                    moveTasks(transfers, to: project)
                } isTargeted: { targeted in
                    dropTargetProjectID = targeted ? project.id : nil
                }
                .contextMenu {
                    Button("Rename") { beginRename(project) }
                    Button("Archive") {
                        if case .project(let selected) = selection, selected.id == project.id {
                            selection = .overview
                        }
                        do { try repositories.project.archive(project) } catch { errorMessage = error.localizedDescription }
                    }
                    Button("Groups…") {
                        projectForGroupPicker = project
                    }
                    Divider()
                    Button("Delete…", role: .destructive) {
                        projectToDelete = project
                    }
                }
                .popover(isPresented: groupPickerBinding(for: project)) {
                    ProjectGroupPicker(project: project)
                }
            }
            .onMove(perform: moveProjects)
        }
    }

    @ViewBuilder
    private var archivedSection: some View {
        if !viewModel.archivedProjects.isEmpty {
            Section {
                DisclosureGroup(isExpanded: $showArchived) {
                    ForEach(viewModel.archivedProjects) { project in
                        NavigationLink(value: DashboardView.SidebarItem.project(project)) {
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(project.name)
                                        .foregroundStyle(.secondary)
                                    if let groups = groupNames(for: project) {
                                        Text(groups)
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                let total = roundingSettings.display(project.totalDuration)
                                Text(total.shortFormatted)
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                    .monospacedDigit()
                            }
                        }
                        .contextMenu {
                            Button("Unarchive") {
                                do { try repositories.project.unarchive(project) } catch { errorMessage = error.localizedDescription }
                            }
                            Button("Groups…") {
                                projectForGroupPicker = project
                            }
                            Divider()
                            Button("Delete…", role: .destructive) {
                                projectToDelete = project
                            }
                        }
                        .popover(isPresented: groupPickerBinding(for: project)) {
                            ProjectGroupPicker(project: project)
                        }
                    }
                } label: {
                    Text("Archived Projects")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private var facetsSection: some View {
        if !activeFacets.isEmpty {
            Section("Facets", isExpanded: $showFacets) {
                ForEach(activeFacets) { facet in
                    NavigationLink(value: DashboardView.SidebarItem.facet(facet)) {
                        HStack(spacing: 8) {
                            if renamingFacet?.id == facet.id {
                                TextField("", text: $renameText)
                                    .textFieldStyle(.plain)
                                    .focused($renameFieldFocused)
                                    .onSubmit { commitFacetRename() }
                                    .onExitCommand { renamingFacet = nil }
                            } else {
                                Text(facet.name)
                                Spacer()
                                Text(roundingSettings.display(facet.totalDuration).shortFormatted)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                        }
                    }
                    .contextMenu {
                        Button("Rename") { beginRename(facet) }
                        Button("Archive") {
                            if case .facet(let selected) = selection, selected.id == facet.id {
                                selection = .overview
                            }
                            do { try repositories.facet.archive(facet) } catch { errorMessage = error.localizedDescription }
                        }
                        Divider()
                        Button("Delete…", role: .destructive) {
                            facetToDelete = facet
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var projectGroupsSection: some View {
        if !activeProjectGroups.isEmpty {
            Section("Project Groups", isExpanded: $showProjectGroups) {
                ForEach(activeProjectGroups) { group in
                    NavigationLink(value: DashboardView.SidebarItem.projectGroup(group)) {
                        HStack(spacing: 8) {
                            if renamingProjectGroup?.id == group.id {
                                TextField("", text: $renameText)
                                    .textFieldStyle(.plain)
                                    .focused($renameFieldFocused)
                                    .onSubmit { commitProjectGroupRename() }
                                    .onExitCommand { renamingProjectGroup = nil }
                            } else {
                                Text(group.name)
                                Spacer()
                                Text(roundingSettings.display(group.totalDuration).shortFormatted)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                        }
                    }
                    .contextMenu {
                        Button("Rename") { beginRename(group) }
                        Button("Archive") {
                            if case .projectGroup(let selected) = selection, selected.id == group.id {
                                selection = .overview
                            }
                            do { try repositories.projectGroup.archive(group) } catch { errorMessage = error.localizedDescription }
                        }
                        Divider()
                        Button("Delete…", role: .destructive) {
                            projectGroupToDelete = group
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var archivedFacetsSection: some View {
        if !archivedFacets.isEmpty {
            Section {
                DisclosureGroup(isExpanded: $showArchivedFacets) {
                    ForEach(archivedFacets) { facet in
                        NavigationLink(value: DashboardView.SidebarItem.facet(facet)) {
                            HStack(spacing: 8) {
                                Text(facet.name)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(roundingSettings.display(facet.totalDuration).shortFormatted)
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                    .monospacedDigit()
                            }
                        }
                        .contextMenu {
                            Button("Unarchive") {
                                do { try repositories.facet.unarchive(facet) } catch { errorMessage = error.localizedDescription }
                            }
                            Divider()
                            Button("Delete…", role: .destructive) {
                                facetToDelete = facet
                            }
                        }
                    }
                } label: {
                    Text("Archived Facets")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private var archivedProjectGroupsSection: some View {
        if !archivedProjectGroups.isEmpty {
            Section {
                DisclosureGroup(isExpanded: $showArchivedProjectGroups) {
                    ForEach(archivedProjectGroups) { group in
                        NavigationLink(value: DashboardView.SidebarItem.projectGroup(group)) {
                            HStack(spacing: 8) {
                                Text(group.name)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(roundingSettings.display(group.totalDuration).shortFormatted)
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                    .monospacedDigit()
                            }
                        }
                        .contextMenu {
                            Button("Unarchive") {
                                do { try repositories.projectGroup.unarchive(group) } catch { errorMessage = error.localizedDescription }
                            }
                            Divider()
                            Button("Delete…", role: .destructive) {
                                projectGroupToDelete = group
                            }
                        }
                    }
                } label: {
                    Text("Archived Groups")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var activeFacets: [Facet] { facets.filter { !$0.isArchived } }
    private var archivedFacets: [Facet] { facets.filter { $0.isArchived } }
    private var activeProjectGroups: [ProjectGroup] { projectGroups.filter { !$0.isArchived } }
    private var archivedProjectGroups: [ProjectGroup] { projectGroups.filter { $0.isArchived } }

    /// The project's group names as a single subtitle line, or nil when it carries none.
    /// Mirrors how `TaskDetailRow` renders a task's facets, keeping the two
    /// cross-cutting labels (Facet on Tasks, ProjectGroup on Projects) presented alike.
    private func groupNames(for project: Project) -> String? {
        guard !project.projectGroups.isEmpty else { return nil }
        return project.projectGroups.map(\.name).sorted().joined(separator: " · ")
    }

    private func groupPickerBinding(for project: Project) -> Binding<Bool> {
        Binding(
            get: { projectForGroupPicker?.id == project.id },
            set: { if !$0 { projectForGroupPicker = nil } }
        )
    }

    /// Reassigns dropped tasks to the project. Returns false when nothing moved,
    /// so a task dropped back onto the project it already belongs to is refused.
    private func moveTasks(_ transfers: [TaskTransfer], to project: Project) -> Bool {
        do {
            var moved = false
            for transfer in transfers {
                if try repositories.task.move(taskWithID: transfer.taskID, to: project) { moved = true }
            }
            return moved
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func moveProjects(from source: IndexSet, to destination: Int) {
        do { try viewModel.move(from: source, to: destination) } catch { errorMessage = error.localizedDescription }
    }

    private var renameInProgress: Bool {
        renamingProject != nil || renamingFacet != nil || renamingProjectGroup != nil
    }

    /// Opens the row's inline name field. Focus is set asynchronously so it lands after the
    /// TextField has been inserted into the row.
    private func beginRename(_ project: Project) {
        renamingProject = project
        renameText = project.name
        DispatchQueue.main.async { renameFieldFocused = true }
    }

    private func beginRename(_ facet: Facet) {
        renamingFacet = facet
        renameText = facet.name
        DispatchQueue.main.async { renameFieldFocused = true }
    }

    private func beginRename(_ group: ProjectGroup) {
        renamingProjectGroup = group
        renameText = group.name
        DispatchQueue.main.async { renameFieldFocused = true }
    }

    private func commitRename() {
        if let project = renamingProject {
            do { try viewModel.commitRename(project, to: renameText) } catch { errorMessage = error.localizedDescription }
        }
        renamingProject = nil
        renameText = ""
    }

    private func commitFacetRename() {
        if let facet = renamingFacet {
            do { try repositories.facet.rename(facet, to: renameText) } catch { errorMessage = error.localizedDescription }
        }
        renamingFacet = nil
        renameText = ""
    }

    private func commitProjectGroupRename() {
        if let group = renamingProjectGroup {
            do { try repositories.projectGroup.rename(group, to: renameText) } catch { errorMessage = error.localizedDescription }
        }
        renamingProjectGroup = nil
        renameText = ""
    }
}
