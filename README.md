<p align="left">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-e58a12.svg" alt="License: MIT"></a>
</p>

<p align="center">
  <img src="resources/icon.png" alt="Avow" width="200">
</p>

<p align="center">
  <b>A menu bar time tracker for macOS</b>: declare what you are doing now, and look back later at
  where the time went.
</p>

> **avow** — to declare openly and publicly.

Picking a task in Avow is a declaration: *"This is what I'm doing right now."* The clock starts the
moment you choose, the menu bar keeps the elapsed time in view, and every entry is kept so you can
later see how many hours went into which kind of work.

## Why Avow

- **Starting is a declaration, not a timer.** Choose a task from the menu bar or from the quick
  panel (⌥⇧Space by default, from any app) and tracking starts. Choosing another task switches to
  it; there is nothing to set up or remember to start.
- **Built for looking back.** The Overview shows total, weekly, and daily time with a per-project
  breakdown, and the Calendar shows any day as a timeline of entries. Facets label kinds of work
  across projects, and project groups bundle projects for combined reporting.
- **Records stay exact.** Start and end times are stored at full precision. Rounding to whole
  minutes is a display setting only, so turning it on or off never changes the data. Any entry can
  be edited or deleted afterwards.
- **Your data stays on your Mac, in files you can read.** Everything is stored locally, with no
  account and no sync. A JSON backup round-trips every project, task, entry, facet, and group, and
  restores by merging or replacing in a single transaction; a CSV export of all entries is there for
  spreadsheets.
- **Decisions are written down.** Avow does not color-code projects or facets, on purpose; the
  reasoning, and what would make it worth revisiting, is recorded in
  [`docs/decisions/`](docs/decisions/0001-no-color-coding.md).

## Install

Avow needs a Mac with Apple silicon running macOS 26.0 or later.

Download the DMG from [Releases](https://github.com/h1d3mun3/Avow/releases), open it, and drag Avow
to Applications.

## Getting started

1. **Create a task.** With the Dashboard open, press ⌘N, type a task and its project, such as
   `Review notes @Client work`, and press Return. The project is created along with the task.
2. **Declare it.** Click the arc in the menu bar and choose the task, or press ⌥⇧Space in any app,
   type part of its name and press Return. The clock starts. Choose another task to switch, or the
   same one to stop.
3. **Look back.** Open the Dashboard: the Overview shows where the time went by project, and the
   Calendar shows it day by day.

The [user guide](docs/guide.md) covers the rest: organizing with facets and groups, correcting
records, backups, and [keyboard shortcuts](docs/guide.md#keyboard-shortcuts).

## Development

To build Avow from source, run the tests or make a release, see
[docs/development.md](docs/development.md).

## License

MIT. See [LICENSE](LICENSE).
