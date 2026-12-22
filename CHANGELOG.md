# Changelog

All notable changes to Nightcap are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.1.1] - Not released yet

### Added
- A small welcome window on first launch shows where Nightcap is, and offers the
  apps to watch and Launch at Login. Open Nightcap again to see it later.
- Pause Until Morning pauses a watched app and resumes it at 6 AM.
- Allow Sleep Below 20% Battery, off by default, lets a MacBook sleep on low
  battery even while a watched app runs.

### Changed
- The menu names the app keeping the Mac awake, and each watched app says whether
  it is running, not running or paused.
- New layered app icon.
- VoiceOver reads the state of the menu bar icon.
- The rating request waits until Nightcap has kept the Mac awake for three jobs.

### Fixed
- Apps already on your list show a checkmark in Add Running App again.
- The menu says when macOS refuses to keep the Mac awake, with a Try Again item.
- Launch at Login shows its current state each time the menu opens, and says when
  a change fails.
- Finder and Nightcap can't be added, because they would keep the Mac awake all
  the time.
- Apps without a Dock icon, such as menu bar apps, now keep the Mac awake when
  they start and let it sleep again when they quit.

## [1.1] - 2026-12-13

Mac App Store only.

### Added
- Add Running App menu for watching apps that are already open, with watched
  apps shown as disabled checkmarked rows.
- A rating request after adding an app.

### Changed
- New users start with an empty list. Saved lists stay the same.

## [1.0] - 2026-05-14

### Added
- Pause/resume watching for saved apps, so an app can stay in the list without
  keeping the Mac awake.
- Homebrew cask release packaging, notarized GitHub Release publishing, and tap
  updates.
- README hero image showing the active and idle menu states.

### Changed
- Menu status now uses stable active-app counts instead of expanding with app
  names.
- Watched-app rows show paused state and use clearer Pause/Resume/Remove copy.

## [0.1.0] - 2026-05-14

### Added
- Menu-bar app that prevents idle system sleep while user-selected apps run
- Per-app watch list with persistence via `@Shared(.fileStorage)`
- Atomic-swap `IOPMAssertion` lifecycle — no sleep-gap during reason refresh
- `NSWorkspace.didWakeNotification` reconciliation — handles sleep/wake cycles
- Multi-instance terminate handling — assertion stays held while any instance runs
- Launch-at-login via `SMAppService.mainApp` with error rollback on failure
- "Approve in System Settings" affordance when login item requires approval
- Submenu Remove pattern (no more accidental tap-to-remove)
- 7 unit tests covering launch / terminate / wake / multi-instance / duplicate /
  rollback / quit paths
- `PrivacyInfo.xcprivacy` declaring zero data collection and required-reason
  API categories (UserDefaults `CA92.1`, file timestamp `C617.1`)
- Full sandbox + hardened runtime (Release configuration)

[Unreleased]: https://github.com/Abdo-codes/Nightcap/compare/v1.0...HEAD
[1.0]: https://github.com/Abdo-codes/Nightcap/compare/v0.1.0...v1.0
[0.1.0]: https://github.com/Abdo-codes/Nightcap/releases/tag/v0.1.0
