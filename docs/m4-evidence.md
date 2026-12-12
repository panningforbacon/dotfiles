# M4 evidence: settings take effect

| | |
| --- | --- |
| **Metric** | M4: 100% of declared settings verified effective on the verified-tier macOS version (NFR-5) |
| **Applies to** | `docs/prd.md` v1.9, §8.4: one row per intent |
| **Decision** | Sprint 8, D4; ADR-0013 §8 |

## How to fill a row

- After the run that wrote the setting, look for its effect in the UI, then fill the row.
- **macOS build:** the output of `sw_vers -productVersion` and `sw_vers -buildVersion`, for example `27.2.1 (26B131)`.
- **Date:** the day of the observation, `YYYY-MM-DD`.
- **Observed in the UI:** what you saw, in one sentence, for example "The Dock stays hidden until the pointer reaches the screen edge."
- **Result:** one of
  - `verified`: the effect was seen;
  - `unverified`: the effect could not be seen on this Mac, with the reason. *No .DS_Store on network volumes* is unverified when no SMB share is reachable (D4);
  - `dropped`: the setting has no effect and is removed, with the PO's approval and its date.
- *No .DS_Store on USB volumes* is checked with any USB stick (D4).
- A row whose setting has no effect is fixed in `macos/defaults.conf` and observed again, or dropped (DoD, M4).
- On a new macOS major version, every row is observed again, and the change gets a changelog row here.

## Evidence

| Area | Intent | macOS build | Date | Observed in the UI | Result |
| --- | --- | --- | --- | --- | --- |
| Dock | Icon size 48 px |  |  |  |  |
| Dock | Auto-hide |  |  |  |  |
| Dock | No auto-hide delay |  |  |  |  |
| Dock | Faster hide animation |  |  |  |  |
| Dock | Hide recent apps |  |  |  |  |
| Dock | Scale minimize effect |  |  |  |  |
| Spaces | Don't reorder Spaces by use |  |  |  |  |
| Finder | Show all file extensions |  |  |  |  |
| Finder | Show path bar |  |  |  |  |
| Finder | Show status bar |  |  |  |  |
| Finder | Full path in window title |  |  |  |  |
| Finder | Search current folder by default |  |  |  |  |
| Finder | No extension-change warning |  |  |  |  |
| Finder | No .DS_Store on network volumes |  |  |  |  |
| Finder | No .DS_Store on USB volumes |  |  |  |  |
| Finder | List view default |  |  |  |  |
| Finder | Folders first when sorting |  |  |  |  |
| Finder | Show hidden files |  |  |  |  |
| Finder | New window opens home |  |  |  |  |
| Menu bar | Clock shows seconds |  |  |  |  |
| Menu bar | 24-hour clock |  |  |  |  |
| Keyboard | Fast key repeat |  |  |  |  |
| Keyboard | Short repeat delay |  |  |  |  |
| Keyboard | No autocorrect |  |  |  |  |
| Keyboard | No auto-capitalization |  |  |  |  |
| Keyboard | No smart dashes |  |  |  |  |
| Keyboard | No smart quotes |  |  |  |  |
| Keyboard | No double-space period |  |  |  |  |
| Keyboard | Full keyboard access |  |  |  |  |
| Trackpad | Tap to click |  |  |  |  |
| Trackpad | Tracking speed |  |  |  |  |
| Trackpad | Three-finger drag |  |  |  |  |
| Screenshots | Save to `~/Desktop/Screenshots` |  |  |  |  |
| Screenshots | PNG format |  |  |  |  |
| Screenshots | No floating thumbnail |  |  |  |  |
| Mission Control | Faster animation |  |  |  |  |
| Mission Control | Group windows by app |  |  |  |  |
| TextEdit | Plain text by default |  |  |  |  |
| TextEdit | UTF-8 open/save |  |  |  |  |
| Activity Monitor | Show all processes |  |  |  |  |
| Activity Monitor | Sort by CPU |  |  |  |  |

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 1.0 | 2026-12-11 | Created with one empty row per §8.4 intent (sprint 8, issue 92). |
