import SwiftUI

// MARK: - Focused values

// Views that own the "create" behaviour publish it as a focused scene value; the menu commands
// below read it. A value exists only while its view is on screen, so a menu item is enabled
// exactly when the action is meaningful (i.e. when the Dashboard window is the key window).

private struct NewTaskActionKey: FocusedValueKey {
    typealias Value = () -> Void
}

private struct ShowSidebarItemActionKey: FocusedValueKey {
    typealias Value = (DashboardView.SidebarItem) -> Void
}

extension FocusedValues {
    var showSidebarItemAction: ((DashboardView.SidebarItem) -> Void)? {
        get { self[ShowSidebarItemActionKey.self] }
        set { self[ShowSidebarItemActionKey.self] = newValue }
    }

    var newTaskAction: (() -> Void)? {
        get { self[NewTaskActionKey.self] }
        set { self[NewTaskActionKey.self] = newValue }
    }
}

// MARK: - Commands

struct AppCommands: Commands {
    @FocusedValue(\.newTaskAction) private var newTask
    @FocusedValue(\.showSidebarItemAction) private var showSidebarItem

    var body: some Commands {
        // Jump between the top-level Dashboard pages, in sidebar order.
        CommandGroup(before: .sidebar) {
            Button("Overview") { showSidebarItem?(.overview) }
                .keyboardShortcut("1", modifiers: .command)
                .disabled(showSidebarItem == nil)
            Button("Calendar") { showSidebarItem?(.calendar) }
                .keyboardShortcut("2", modifiers: .command)
                .disabled(showSidebarItem == nil)
            Divider()
        }
        CommandGroup(replacing: .newItem) {
            // One entry point for both: the sheet takes `name @project`, and `@project` alone creates
            // just a project, so a separate New Project command would be redundant.
            Button("New Task or Project…") { newTask?() }
                .keyboardShortcut("n", modifiers: .command)
                .disabled(newTask == nil)
        }
    }
}
