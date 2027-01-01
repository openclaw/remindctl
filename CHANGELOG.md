# Changelog

## Unreleased

- Look up reminders by full ID without fetching the entire list.
- Skip sorting reminders for unique ID prefixes. Numeric indexes and ambiguous matches keep their display order.
- Wait seven days before Dependabot proposes routine Swift or GitHub Actions updates.

## 0.4.2 - 2026-12-22

**Highlights:** The binary now includes the text explaining why remindctl needs full Reminders access on macOS 14 and later. Invalid edits and blank titles are rejected before remindctl reads reminders or asks for access.

- Include the macOS 14 full-access purpose string when requesting Reminders permission.
- Reject blank reminder titles in `add` and `edit`, and report invalid edits before requesting Reminders access.
- Keep the full Homebrew command and Copy button visible on narrow docs pages.

First-time permission prompts on a fresh Mac were not tested.

## 0.4.1 - 2026-12-21

**Highlights:** An empty list name or ID now stops the command before it can read or write the wrong list. Documentation builds include a Node.js security fix.

- Reject empty list names and ID prefixes instead of silently using the default list or matching unrelated reminders.
- Build documentation with Node.js 26.15.1 to fix CVE-2026-143945 in `JSON.parse`. Thanks @joshavant. (#128)
- Limit the CI documentation build checkout to its inputs, avoiding Swift source and release tooling in that job.
- Update pnpm to 12.30.1 and refresh the CodeQL and documentation actions. (#129)

## 0.4.0 - 2026-12-09

**Highlights:** Set precise location reminders with exact coordinates, bypassing ambiguous landmark geocoding.

- Accept paired exact coordinates for location reminders, with an optional display label, to bypass imprecise landmark geocoding. Thanks @adambiggs. (#112, #114)

## 0.3.10 - 2026-12-05

**Highlights:** Creating and editing due dates no longer crashes with ISO 8601 or other non-Gregorian system calendars.

- Fix due-date add/edit crashes with ISO 8601 and other non-Gregorian system calendars while preserving all-day dates, times, and time zones. Thanks @atremar.
- Update the documentation runtime to Node.js 26.14.0 and the development package manager to pnpm 12.26.0.
- Update Commander to 0.3.1 for inherited command fields and consistent positional argument ordering.
- Pin CI and local SwiftLint to checksum-verified 0.65.1 while keeping formatting on the selected Xcode toolchain.
- Update the documentation runtime to Node.js 26.13.0 and the development package manager to pnpm 12.16.1.
- Run main CodeQL analysis on the existing weekly schedule instead of every push, preserving PR scans and allowing scheduled scans to finish.

## 0.3.9 - 2026-10-20

**Highlights:** Repeated reminder targets are handled once with accurate counts, and all-digit reminder ID prefixes now resolve correctly.

- Resolve repeated reminder indexes, IDs, and prefixes once for delete and complete, preserving input order and accurate preview/confirmation counts. Thanks @SebTardif.
- Resolve all-digit reminder ID prefixes when the number is outside the current index range, while preserving valid index precedence. Thanks @goutamadwant.
- Explain EventKit's shared-list move limitation when `edit --list` or `--list-id` fails with ReminderKit error -3002, and direct users to move the reminder in Reminders.app. Thanks @paulchiu.
- Use the shared Swift CLI release workflow for macOS-only signed releases and no-publish rehearsals, replacing the duplicated release pipeline.

## 0.3.8 - 2026-09-24

**Highlights:** Surplus arguments and unsafe date inputs are rejected before they can silently change the intended command or reminder date.

- Reject surplus positional arguments instead of silently discarding them, using Commander 0.3.0 for strict command validation.
- Reject impossible ISO dates, malformed offsets, and trailing date text; select explicit field order so day-first inputs cannot silently become another date while retaining unambiguous legacy spellings.
- Keep numeric reminder indexes stable across reordered EventKit fetches by breaking equal due-date/title sort ties with the reminder ID.
- Handle CRLF as a complete newline when removing managed URL notes and exporting CSV, preventing stale URL mirrors, split CSV records, and missed formula prefixes.

## 0.3.7 - 2026-09-13

**Highlights:** `--delete --rename` can no longer silently delete a list, and list mutations are validated before Reminders is touched.

- Reject conflicting list mutations and missing targets before accessing Reminders, preventing combinations such as `--delete --rename` from silently deleting a list.
- Honor the supplied calendar's time zone when RemindCore parses local dates, while retaining explicit ISO 8601 offsets.
- Respect `--` when interpreting help/version flags and allow the CLI executable to be renamed without breaking command resolution.
- Reject infinite geofence radii before geocoding or saving a reminder.
- Reject out-of-range numeric reminder indexes before converting them to array offsets, preventing an arithmetic-overflow crash for the minimum integer.
- Update CI and Swift CodeQL builds to Xcode 26.6 on macOS 26 while retaining the macOS 14 deployment target.
- Run developer checks once with the existing 90% coverage gate, pin CI to Swift 6.2 and current Node/pnpm tooling, and execute universal CLI smoke checks in CI.

## 0.3.6 - 2026-09-07

**Highlights:** Clearer alarm guidance and a repaired Homebrew release handoff.

- Clarify in `add`/`edit` help and command docs that `--alarm` schedules a notification without enabling Apple's native Urgent toggle; use Reminders.app to enable Urgent. Thanks @Amitdvl.
- Unblock Homebrew updates by accepting GitHub's bare release-verifier workflow path while retaining exact branch, source commit, freshness, and native-architecture checks.

## 0.3.5 - 2026-09-05

**Highlights:** Repeated list creation now preserves existing lists, reminder reads and writes handle missing calendars, and week views respect calendar boundaries.

- Make `list --create` reuse a unique existing list instead of inserting another calendar with the same title, and report its current reminder counts in JSON. Thanks @SebTardif.
- Return a calendar-missing error from add, edit, and complete instead of trapping when EventKit leaves a reminder without a calendar after save. Thanks @SebTardif.
- Exclude reminders due at the start of next week from `week` and `show week` listings. Thanks @SebTardif.
- Skip fetched reminders with a missing calendar so orphaned rows cannot crash reminder reads. Thanks @SebTardif.
- Bound `doctor` rich-read sqlite3 probes to 30 seconds so a stuck local database query fails with a timeout instead of hanging the CLI. Thanks @SebTardif.
- Update the docs workflow to Node.js 26 and `actions/setup-node@v7`, and verify the docs build in pull-request CI.
- Keep release-policy tests runnable while release notes are still `Unreleased`, without relaxing the finalized-notes requirement for real releases.

## 0.3.4 - 2026-08-09

**Highlight:** the CLI can no longer hang forever on an unresponsive system
service.

- Bound EventKit reminder fetches and Core Location geocoding to 30 seconds so stalled system callbacks fail with a clear error instead of hanging the CLI indefinitely. Both paths share one timeout contract, and cancellation now propagates to the underlying EventKit fetch or geocoder rather than leaving it running; thanks @SebTardif and @vincentkoc.

## 0.3.3 - 2026-07-09
- Keep every alarm unchanged for due-only edits, and preserve relative and location alarms when `edit --alarm` or `edit --clear-alarm` replaces or clears absolute alarms.
- Ship official macOS archives as universal hardened-runtime binaries signed by OpenClaw Foundation, notarized locally, verified with the standalone-binary notarization constraint, and Gatekeeper-tested through naturally quarantined clean-VM execution before publication.
- Bind release assets to the live protected commit and exact verified signed tag, require native Apple Silicon and Intel verification, and fail closed across draft publication and Homebrew handoff.

## 0.3.2 - 2026-07-01
- Make `--url` visible in Reminders.app by retaining the EventKit URL and mirroring one managed notes link; `--clear-url` removes only that link; thanks @TurboTheTurtle.
- Build the release archive as a universal arm64/x86_64 macOS binary and verify both slices before publishing; thanks @TurboTheTurtle.
- Update GitHub Actions workflows to `actions/checkout@v7` for current dependency and fork-checkout security fixes.

## 0.3.1 - 2026-06-11
- Add support for setting the reminder URL field via `--url` on `add`/`edit` and `--clear-url` on `edit`; thanks @jeremylahners.
- Redesign the GitHub Pages documentation site with light/dark mode and a reminder-focused overview.

## 0.3.0 - 2026-05-28
- Add exact `--list-id` targeting, normalized list-name resolution, `doctor`, `export`, `link`, `open`, shell completion generation, table output, and release preflight checks.
- Add a GitHub Pages documentation site for remindctl.sh.
- Raise the RemindCore coverage gate to 90% and run SwiftLint in strict mode.
- Add `search` and `info` commands for title, notes, URL lookup, and detailed reminder inspection.
- Resolve numeric edit/complete/delete indexes against the default `show` view instead of unrelated completed reminders.
- Add a release helper for Homebrew tap updates; thanks @dinakars777.

## 0.2.0 - 2026-05-04
- Add location-based reminder triggers via `--location`, `--leaving`, and `--radius`
- Add simple recurrence support via `--repeat` and `--no-repeat`
- Add EventKit alarm support via `--alarm` and `--clear-alarm`
- Add reminder `url` to JSON output when EventKit exposes one
- Add `lastModifiedDate` to reminder JSON output
- Add `creationDate` to reminder JSON output
- Add `open` filter for all incomplete reminders
- Accept local ISO 8601 due dates without a timezone suffix
- Preserve date-only due inputs as all-day reminders instead of midnight reminders
- Allow `list` to show reminders from multiple list names in one command

## 0.1.1 - 2026-01-11
- Fix Swift 6 strict concurrency crash when fetching reminders

## 0.1.0 - 2026-01-03
- Reminders CLI with Commander-based command router
- Show reminders with filters (today/tomorrow/week/overdue/upcoming/completed/all/date)
- Manage lists (list, create, rename, delete)
- Add, edit, complete, and delete reminders
- Authorization status and permission prompt command
- JSON and plain output modes for scripting
- Flexible date parsing (relative, ISO 8601, and common formats)
- GitHub Actions CI with lint, tests, and coverage gate
