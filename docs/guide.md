# Avow user guide

This guide follows the `main` branch, so it can describe changes that are not in the
[latest release](https://github.com/h1d3mun3/Avow/releases) yet.

- [Track time](#track-time)
- [Create tasks quickly](#create-tasks-quickly)
- [Organize](#organize)
- [Fix your records](#fix-your-records)
- [Look back](#look-back)
- [Back up and export](#back-up-and-export)
- [Keyboard shortcuts](#keyboard-shortcuts)

## Track time

Choose a task and its clock starts. You can do that from three places:

- **The menu bar.** Click the arc. While you are tracking, the arc gains a "now" point and the
  elapsed time appears next to it.
- **The quick panel.** Press ⌥⇧Space in any app, type part of a task or project name, and press
  Return.
- **Quick start**, on the Dashboard's Overview. It lists the five tasks you tracked most recently;
  its search covers every active task.

Only one task runs at a time. Choosing another task ends the current record and starts a new one;
choosing the task that is already running stops it.

The clock runs until you stop it or switch. Closing the Dashboard window doesn't stop it (reopen the
window from the menu bar panel or the Dock), and neither does completing the task or archiving its
project. Quitting doesn't either: the next time Avow opens, the record is still running, and the
time in between is counted. Time your Mac spends asleep counts too. If you forgot to stop, [correct
the record](#fix-your-records) afterwards.

The menu bar item and the quick panel are there only while Avow is running, and Avow doesn't open
itself at login. To have it do so, add it in **System Settings > General > Login Items**.

To change the quick panel's shortcut, open **Settings > Shortcuts**, click the field and press the
new keys. The shortcut must include ⌘, ⌃ or ⌥. Avow doesn't tell you if macOS refuses the
combination, so try it once.

Settings opens with ⌘, or from the **Avow** menu, so Avow has to be the frontmost app. The Dashboard
window can be closed.

## Create tasks quickly

You can create a task, and everything it belongs to, by typing one line:

```
review notes @Client work #meeting +Work
```

This creates the task "review notes" in the project "Client work", labels the task with the facet
"meeting", and puts the project in the group "Work". The task name comes first; the other parts can
be in any order, and names can contain spaces. [Organize](#organize) explains facets and groups.

The line works in two places, which differ in what happens next:

| | Quick panel (⌥⇧Space) | New Task or Project (⌘N) |
| --- | --- | --- |
| Available | In any app | While the Dashboard is the active window |
| After creating | Starts tracking the task | Shows the project, without tracking |
| Project when you leave out `@` | The one you tracked most recently | The one shown in the Dashboard, otherwise the one you tracked most recently |

If the default project is archived or there isn't one, the task goes to the first project in the
sidebar. Until you have a project, you need `@`.

As you type a part, matching names appear below. Press ↑ or ↓ to choose one and Tab to complete it,
or Return to create the task with the highlighted choice. Return uses the highlighted name, not
necessarily the one you typed: to create a project `Work` when `Homework` exists, move down to the
row for the new project.

- **Names that don't exist yet are created**, and capitalization is ignored when matching existing
  ones. Archived names are not suggested; [Archive](#archive) describes what happens if you type one.
- **`#` and `+` can be repeated** to add several facets or groups. If you type `@` twice, the last
  one counts.
- **`@Name` alone creates a project**, and `@Name +Group` also puts it in a group. The second form
  works for an existing project too. Neither starts tracking.
- **`@`, `#` and `+` count only at the start or after a space.** `C++` and `me@example.com` are safe
  in a name, but `Fix bug #12` creates a task "Fix bug" with a facet "12". To put such a name in,
  rename the task afterwards.

In the quick panel, plain text searches your tasks first, and the row that creates a task comes after
any matches. That row is missing when an active task already has exactly that name. As soon as you
type `@`, `#` or `+`, the panel only creates: `review @Avow` makes a second "review" even if Avow
already has one.

## Organize

Time is recorded on tasks, and every task belongs to a project. Two optional labels cut across that:

- A **facet** labels tasks by kind of work, such as "meeting" or "review", in any project.
- A **group** bundles projects, such as everything for one client.

To add or remove them, Control-click a task and choose **Facets…**, or Control-click a project in
the sidebar and choose **Groups…**. Changes apply immediately. The field for a new name there
distinguishes capitals, unlike quick entry, so "Meeting" and "meeting" become two facets.

**Move a task** by dragging its row onto another project in the sidebar. Its records move with it, so
past time also changes project. Drag the projects themselves to reorder them.

**Rename** a project, facet, group or task by selecting it and pressing Return.

**Complete a task** by selecting it and pressing Space, or by clicking its circle. It leaves the
menu bar and the quick panel but keeps its time. Press Space on a completed task to reopen it.
The selection then moves to the next task, so you can press Space repeatedly to work down the list.

### Archive

Control-click a project, facet or group in the sidebar and choose **Archive**. It moves to
**Archived** at the end of its section, where you can unarchive it. No records are deleted.

- **Archiving a project changes your totals.** Its time leaves the Overview and the totals of its
  facets and groups until you unarchive it. The Calendar, the menu bar's Today figure and exports
  still include it. Its tasks can no longer be chosen for tracking.
- **Archiving a facet or group only hides it** from pickers and suggestions. Tasks and projects that
  carry it keep it, and it still collects their time.

Typing the name of something archived in quick entry has different results:

- **A facet or group is unarchived**, if you type its name with the same capitals. The row says
  "(new)", but you get the existing one back. With different capitals you get a separate, new one.
- **A project is not unarchived.** You get a second project with the same name.

### Delete

Deleting a project deletes its tasks and their records, and deleting a task deletes its records.
Avow asks first, but you can't undo it; archive or complete instead to keep the time. If you are
tracking the task, or a task in the project, the clock stops. Deleting a facet or group only removes
the label, and no records are lost.

## Fix your records

Select a task in its project to see its records, or select a day in the Calendar to see that day's.

- **Edit** the start and end with the pencil. While a record is running you can change only its start.
- **Add** time you forgot to track with the **+** next to the task's name. This is available from the
  task, not from the Calendar. Avow doesn't check whether the record overlaps another one.
- **Delete** a record with the trash button. It is deleted at once, with no confirmation and no undo.
  Deleting the running record stops the clock.

A record can't be moved to a different task. Add it to the right task, then delete the original.

## Look back

- **Overview** shows your total, this week and today, and how the total divides among projects.
- **Calendar** shows one day: its records in order of start time, with totals by project, group and
  facet.
- **A facet or group** in the sidebar shows its total and the tasks or projects behind it.

A record counts entirely toward the day it started. If you work from 23:00 to 01:00, both hours belong
to the first day, in the Overview, the Calendar and the menu bar alike.

Facet and group totals can overlap. A task with two facets counts in full toward each, so the rows
can add up to more than the day. Time without a facet or group isn't listed in those totals.

The Overview's Today can be lower than the menu bar's because only the Overview leaves out
[archived projects](#archive).

Summaries show hours and minutes and drop the seconds, so rows can appear to add up to less than
their total. To make the rows in the Overview, a project and a Calendar day add up, turn on
**Settings > Time display > Round summaries to the minute**. It is off by default. To make the sum
work, a single row can differ slightly from its own rounded time. The rows on a facet's or group's
page are rounded one by one, so they can still be slightly off. Rounding affects only what is
displayed: stored records and exports don't change, and the running clock and the menu bar's Today
figure still show seconds.

## Back up and export

Everything here is in **Settings**.

### Back up to JSON

**Export JSON** saves every project, task, record, facet and group, including completed and archived
ones. It doesn't include your settings. You can export while tracking; the record keeps running.

### Restore from JSON

**Import JSON** asks how to combine the file with what you have:

- **Merge** adds what is missing and leaves alone anything that isn't in the file. Where an item is in
  both, the file's version wins, even if you have changed yours since the backup. A project or task
  you recreated by hand doesn't match its old self, so you get both; facets and groups do match by
  name.
- **Replace** deletes everything first, then loads the file. Export a backup of your current data
  before you do this.

**An import never starts the clock.** A record that was running when you exported is imported as ended
at the time of the export. There is one exception: if you merge and Avow still has that record, its
start and end stay as they are now, so a record that is still running keeps running.

An import either succeeds completely or changes nothing, so a failed Replace keeps your data.

Avow refuses a backup whose format is newer than it knows. The format changed after 1.2.0, so 1.2.0
and earlier can't read backups made by later versions; keep that in mind before going back to an
older version. In the other direction, backups made by 0.2.0 or later can be imported; those made by
0.1 can't.

Backups from 1.2.0 or earlier don't say which facets and groups are archived, and those from before
0.6.0 contain no groups at all. Merge leaves these as they are in Avow. After Replace, every facet
and group is unarchived, and with a backup from before 0.6.0 you have no groups.

### Export to CSV

**Export CSV** writes one row per record for use in a spreadsheet, including records from archived
projects. Times are in UTC and durations in seconds. Facets are included, but groups are not. A
running record has no end or duration. A CSV can't be imported, so use JSON for backups.

### Reset

**Reset** deletes all projects, tasks, records, facets and groups after one confirmation. It can't be
undone, except by importing a backup.

## Keyboard shortcuts

| Keys | Action | Where |
| --- | --- | --- |
| ⌥⇧Space | Open or close the quick panel | Any app (change it in Settings) |
| ⌘N | New task or project | Dashboard is the active window |
| ⌘1 | Overview | Dashboard is the active window |
| ⌘2 | Calendar | Dashboard is the active window |
| ⌘, | Settings | Avow is the frontmost app |
| ↑ ↓ | Choose a row | Quick panel, ⌘N |
| Tab | Complete the project, facet or group being typed | Quick panel, ⌘N |
| Return | Start, stop or create the highlighted row | Quick panel, ⌘N (create only) |
| Esc | Close without doing anything | Quick panel, ⌘N |
| Return | Rename the selected item | Sidebar (unless archived), task list |
| Space | Complete or reopen the selected task | Task list |
