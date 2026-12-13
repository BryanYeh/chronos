# Chronos

A local-only time tracker for macOS, in the spirit of Toggl Track — start a timer, track
time against clients and projects, review where the hours went, and issue invoices.

Everything lives on your Mac. There is no account, no server, no sync and no network
access of any kind.

<p align="center">
  <img src="screenshots/1-timer.png" width="820" alt="The Chronos timer screen">
</p>

## Screenshots

<table>
<tr>
<td width="50%"><img src="screenshots/2-client.png" alt="Clients"></td>
<td width="50%"><img src="screenshots/3-project.png" alt="Projects"></td>
</tr>
<tr>
<td width="50%"><img src="screenshots/4-entries.png" alt="Time entries"></td>
<td width="50%"><img src="screenshots/5-reports.png" alt="Reports"></td>
</tr>
<tr>
<td width="50%"><img src="screenshots/6-invoice-creation.png" alt="Creating an invoice"></td>
<td width="50%"><img src="screenshots/7-invoice-preview.png" alt="Invoice preview"></td>
</tr>
<tr>
<td width="50%"><img src="screenshots/8-settings.png" alt="Settings"></td>
</tr>
</table>

## Features

**Timer**
- Start/stop tracking with a description, client, project, tags and a billable flag
- Menu bar extra showing a live `▶ 01:23:45 | Design work` readout, with quick start/stop
  and "Continue last entry" from the menu
- `⌘⇧Space` toggles the timer while the window is focused
- A project must be selected before tracking starts; picking a project switches to the
  client that owns it
- Favorite projects are listed first in the project picker, and a star next to the
  picker favorites the project that is selected
- Task favourites save the task name, client, project and billable flag, and start
  again in one click

**Time entries**
- Manual entry for past work, with start/end times, duration presets and a notes field
- Full ledger grouped by day, searchable by description, project and tag
- Select entries — or a whole day — to delete them in bulk
- Per-entry actions: resume as a new running entry, edit, duplicate, delete
- Past entries can be added to the favourites

**Clients, projects and tags**
- Clients carry a default hourly rate and a full postal address
- Projects belong to exactly one client, have a colour, a rate and can be archived
- Projects can be starred as favorites, from the project row or its action menu
- Tags are plain strings on each entry, entered through a chip field with autocomplete
  and a popover of recently used tags; clicking a tag filters the list
- Archived projects are hidden from the pickers but keep all their history

**Reports**
- Date range (today, this week, this month, last month, custom), client and project filters
- KPI cards for total, billable and non-billable time, total earnings and unbilled earnings
- Daily activity bar chart and a per-project time distribution donut
- Searchable ledger, with a filter by client and by tag

**Invoicing**
- Build an invoice from a client's uninvoiced billable entries within a date range
- Editable invoice number (`INV-YYYYMMDD-NNNN`), multi-line notes
- One-page PDF export via `ImageRenderer`, saved wherever you choose
- Invoice history, with the option to delete an invoice and release its entries

**Settings**
- Your own details (name, company, full postal address) which appear on the invoices you issue
- Database location, with migration to another folder and the ability to move it back
- Manage tags and task favourites, and reset the database to start clean

## Requirements

- macOS 14 or later
- Xcode 15 or later — the full Xcode, not just the Command Line Tools, because the
  SwiftData `@Model` macro ships only inside `Xcode.app` (built and tested with Xcode 26.3)
- Swift 5.9 or later (the package builds in Swift 5 language mode)

## Building

The app is a Swift Package; no `.xcodeproj` is needed.

```bash
./Scripts/build_app.sh          # release build -> build/Chronos.app
./Scripts/build_app.sh debug    # debug build
open build/Chronos.app
```

The script picks up Xcode automatically. If you have several versions installed, point it
at the one you want:

```bash
DEVELOPER_DIR=/Applications/Xcode-26.3.0.app/Contents/Developer ./Scripts/build_app.sh
```

You can also open `Package.swift` in Xcode and run the `Chronos` scheme, but the script is
what produces a launchable `.app` bundle with the icon and `Info.plist` wired up.

### Running the tests

```bash
swift test
```

### Regenerating the app icon

```bash
./Scripts/make_icon.sh
```

The icon is drawn in SwiftUI in `Scripts/make_icon.swift`; edit it and re-run the script
to rebuild `Resources/AppIcon.icns`.

## Where the data lives

The database is a SQLite store created by SwiftData at:

```
~/Library/Application Support/Chronos.store
```

You can move it anywhere — including a synced folder — from **Settings → Storage**. The
app restarts itself to perform the move, because the store has to be closed cleanly before
its files can be relocated.

## Project layout

```
Sources/Chronos/
  Models/          Client, Project, TimeEntry, Invoice, TaskFavorite
  Services/        StorageManager, MenuBarController, AppDelegate
  ViewModels/      Timer, reports, invoice builder, editors
  Views/           Timer, reports, entries, invoices, clients, projects, settings
  Support/         Formatting, colours, date ranges, tags, layout helpers
Scripts/           Build and icon generation
Tests/             Unit tests
```

## License

MIT — see [LICENSE](LICENSE).

---

*This project was written with AI assistance from [MiniMax](https://www.minimax.io)
(MiniMax-M3.1-Flash), under the direction of a human maintainer.*
