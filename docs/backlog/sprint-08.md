# Sprint 8 backlog — Settings engine and the first areas

| | |
| --- | --- |
| **Status** | Draft 0.3, D1 to D6 decided by PO, 2026-12-10; D1 revised 2026-12-11 |
| **Milestone** | `Sprint 8 — Settings engine and the first areas` |
| **Goal** | On macOS 27, the settings manifest converges for Dock, Spaces and Finder, with one compact line per intent, and each of those intents has M4 evidence. (Release plan goal, plus the upgrade from DEC-37 and the evidence from FR-10.2.) |
| **How to use this file** | Create the milestone and issues by hand, as described in `docs/backlog/sprint-01.md`. No new label: `epic/settings` and `epic/release` exist. |

## Decisions

All six decided 2026-12-10: D1 to D5 A, D6 B. D1 revised to C on 2026-12-11.

| ID | Question | Decision | Owner |
| --- | --- | --- | --- |
| D1 | Spike S-7 is read-only (release plan, ADR-0004), but finding the key that works means changing a setting and watching it take effect. The release plan also limits S-7 to the three ⚠ Finder rows, while Apple can rename any key between releases. | **C, revised 2026-12-11 (was A).** The settings are written by the engine from `macos/defaults.conf` (issues 5, 6 and 8) and checked by read-back. A key that is written but has no effect is found by the M4 observation in issue 8 (D4) and fixed then. Accepted risk: a read-back matches after almost any write, so converge alone cannot show a key without effect. S-7 keeps only the read-only fixture capture that issue 6 needs, and records the keys for the three ⚠ rows: the alternatives §8.4 names (`NSGlobalDomain` `AppleShowAllExtensions`, `_FXShowPosixPathInTitle`, `_FXSortFoldersFirst`), proposed as a CR for issue 4. The spike still never runs `defaults write`. Rejected: A, the by-hand diff of all 19 rows, decided 2026-12-10 and dropped after a partial run as too slow per row; B, the diff for the three ⚠ rows only; closing S-7, which leaves issue 6 without 27 captures. | Tech lead |
| D2 | §8.5 prints settings in a compact form, `<label> .... <current> → <desired>  <result>`, and architecture §6 and ADR-0009 say the `defaults` module formats that message. `converge` cannot do it: it builds every message itself, in fixed phrasing (`already <state> — skipping`, `<result> — verified`). The module also needs the label width of its whole area before the first line, so the arrows align. | **A.** New ADR-0013 (issue 4). `converge` gains one option, `--format <fn>`, valid only as the first argument, as `--passthrough` is. After the outcome is known, `converge` calls `<fn>` with the outcome, the observed state, apply's result and the read-back, and logs what it returns with an empty subject (log.zsh already prints the message alone). Status and counters stay in `converge`. The module computes the padded width per area and passes it in `[args...]`. Rejected: B, the module runs its own check, apply and verify and calls `log` directly, which breaks architecture §5 and puts check-mode handling in a second place, the reason sprint 4 D1 rejected the same idea for Homebrew. | Tech lead |
| D3 | FR-10.3 asks the run to restart the Dock and Finder. No document says which domain restarts which process, when, or what the run prints. NFR-4 says adding a setting needs no logic change. | **A.** Recorded in ADR-0013. The module holds a fixed map: `com.apple.dock` restarts the Dock, `com.apple.finder` restarts Finder. A domain absent from the map restarts nothing. Each process restarts at most once per run, after every area has converged, and only when an intent in its domain reported `CHANGED`. Each restart is one converge item under `[defaults]`: apply is `killall <process>`, verify is `pgrep -x <process>` once launchd has started it again, so the line reads `Dock: restarted — verified`. Never in check mode. A new setting in a mapped domain stays two lines (NFR-4); a new domain that needs a restart costs one map line, which sprint 9 may need for the menu bar clock. Rejected: B, a `[restart <process>]` header flag in `defaults.conf`, which changes ADR-0006's format and needs a superseding ADR for one sprint 9 row. | Tech lead |
| D4 | FR-10.2 and M4 want evidence per setting. ADR-0006 says it "can be recorded per header" but names no file, no format, and no rule for a setting this Mac cannot show. Two rows cannot be shown without other hardware: no `.DS_Store` on network volumes, and on USB volumes. | **A.** New `docs/m4-evidence.md`: one row per §8.4 intent with the macOS build, the date, what was observed in the UI, and the result: verified, unverified, or dropped with PO approval. The stakeholder observes the effect after the run that wrote the setting. The USB row is verified with any USB stick. The network row is verified if an SMB share is reachable; otherwise it is listed as unverified, which M4's "how measured" allows. Rejected: B, evidence as comments in `defaults.conf`, which mixes data with a test record that changes per macOS version. | PO |
| D5 | DEC-37 repeats "fixtures and live checks from sprints 2 to 7" on 27. Some fixtures depend on the macOS version (`sw_vers`, `socketfilterfw`, `fdesetup`, `scutil`, `dscl`, the bundled `ssh-keygen`, `ssh-add` and `git`). Others depend only on a tool's own version (`brew`, `mise`, `gh`). The `dscl` fixtures are still constructed: issue 73 never received the capture. | **A.** Re-capture only the macOS-dependent fixtures, and replace the constructed `dscl/usershell-zsh.txt` with a capture. Tool-versioned fixtures stay as they are; they are re-captured when the tool's output changes, as before. Rejected: B, re-capture every fixture, which repeats Homebrew and mise captures whose output macOS does not affect. | PO |
| D6 | The module column is 16 wide and never truncates (architecture §7). `[defaults.spaces]` and `[defaults.finder]` are 17 characters, so their lines shift one column right. Sprint 9 adds longer names, and an area with a space, `menu bar`. | **B.** Accept the one-column shift in sprint 8. Decide the column width and the area-name rule once in sprint 9 planning, when every area name is known. Rejected now: A, widening the column, which changes every expected line in every spec for a problem sprint 9 has to solve anyway. | Tech lead |

## Before the sprint starts

- If the Mac is already on macOS 27, issue 1's first task is done; its live re-verification still applies.

## Suggested order

1 → 2 and 3 → 4 → 5 → 6 → 7 → 8. Issues 2 and 3 need macOS 27 from issue 1 and can run in either order. Issue 4 needs S-7's findings, because an intent that needs a mechanism other than `defaults write` would need its own ADR (ADR-0006). Issue 5 is pure parsing. Issue 6 needs the parser and the `defaults read` fixtures from issue 3. Issue 7 needs the `CHANGED` outcomes from issue 6. Issue 8 needs the working engine.

## Issues

### Issue 1: Upgrade the Mac to macOS 27 and re-verify sprints 2 to 7 live
- **Labels:** type/chore, epic/release
- **Milestone:** Sprint 8 — Settings engine and the first areas

**Why.** DEC-37 puts the upgrade before any other sprint 8 work. Every live check so far ran on the tolerated tier, and M4 evidence must come from the verified tier (NFR-5).

**Tasks**
- Upgrade the Mac to the current macOS 27 release, outside the program (§5.2: the program never updates macOS).
- Run the live sequence: `bin/provision --check`, `bin/provision`, a second `bin/provision`.
- Repeat each live check listed in `docs/backlog/sprint-02.md` to `sprint-07.md`, and record any difference from 26 as a comment on this issue.

**Acceptance criteria**
- [ ] `sw_vers -productVersion` prints 27.x.
- [ ] Preflight prints `OK` for the verified tier and no tolerated-tier `WARN` (FR-2.2, CR-1).
- [ ] The second run changes nothing other than upstream releases and stops only for the admin password (M3).
- [ ] A commit from this Mac on a branch shows Verified on GitHub, and `ssh -T git@github.com` authenticates (FR-9).
- [ ] Every difference from macOS 26 is either fixed in a separate issue or noted as harmless on this issue.

### Issue 2: Re-capture the macOS-dependent fixtures on macOS 27
- **Labels:** type/chore, epic/release
- **Milestone:** Sprint 8 — Settings engine and the first areas

**Why.** DEC-37, as scoped by D5. Parsers tested only against 26 output can break on 27 without a test failing.

**Tasks**
- Capture on 27, with the same commands as the 26 captures: `sw_vers`, `sysctl`, `socketfilterfw --getglobalstate`, `fdesetup status`, `scutil --get` for the three names, `dscl . -read … UserShell`, and the S-8 captures from the bundled `ssh-keygen`, `ssh-add` and `git`.
- Add each as a new file beside its 26 counterpart, with the 27 version in its name; the 26 files stay (DEC-37).
- Replace the constructed `dscl/usershell-zsh.txt` with a capture (D5).
- Add the new files to the parameter tables of their specs, and a row each to `tests/fixtures/README.md`.
- Redact as the existing captures do: the owner's name becomes Bacon, per-user temp paths become the placeholder (NFR-3).

**Acceptance criteria**
- [ ] Every parser that reads a macOS-dependent fixture is tested against a 27 capture.
- [ ] `tests/fixtures/README.md` lists every new file with its command and origin.
- [ ] No fixture contains a personal identifier other than the GitHub username (NFR-3).
- [ ] `scripts/check` passes.

### Issue 3: Spike S-7 — parser fixtures and the ⚠ keys on macOS 27
- **Labels:** type/spike, epic/settings
- **Milestone:** Sprint 8 — Settings engine and the first areas

**Question.** What does `defaults` print on macOS 27 for each value type and for a missing key? Which key does each ⚠ row use?

**Time-box.** One short session.

**Method (D1, revised).** Read-only. One script reads existing keys with `defaults read` and `defaults read-type`. The spike never runs `defaults write`. The ⚠ keys are the alternatives §8.4 names; issue 8's M4 check shows whether they take effect.

**Output**
- `docs/spikes/S-7-settings-keys.md`: the revised method and why, the key for each ⚠ row, the capture results, and the settings touched by the abandoned by-hand run.
- Fixtures for the engine's parsers, captured on 27: `defaults read <domain> <key>` for a bool, an int, a float, a string and a missing key; and `defaults read-type` for each type. Stdout and stderr recorded separately, with the exit code.
- A proposed CR for the three ⚠ rows.

**Acceptance criteria**
- [ ] Every capture listed under Output exists, and `tests/fixtures/README.md` lists each with its command and exit code.
- [ ] The three ⚠ rows each have a stated key, and the CR proposes it.
- [ ] Every setting changed during the abandoned by-hand run is back to its original value, and the findings file says so.

### Issue 4: ADR-0013 — the settings engine, restarts and M4 evidence
- **Labels:** type/chore, epic/settings
- **Milestone:** Sprint 8 — Settings engine and the first areas

**Why.** D2, D3 and D4 change the converge contract and add a record no document defines. S-7 may change §8.4.

**Tasks**
- Write `docs/adr/0013-settings-engine.md`: the `--format` option of `converge` and the formatter's arguments (D2); padding per area; how values read back are normalized and compared per type, including a key stored with another type and a missing key shown as `(unset)` (§8.5); the restart map, timing and item (D3); check mode; the `defaults` path overridable for tests, as the other modules do.
- If S-7 proposed CRs: add them to a new `docs/prd-v1.9-change-requests.md`; the PO approves or rejects each; merge the approved ones into `docs/prd.md` as v1.9, in one commit, with a changelog row.
- Create `docs/m4-evidence.md` with its header and one empty row per §8.4 intent (D4).
- `docs/architecture.md`: §2 lists ADR-0013's files and `docs/m4-evidence.md`; §6 documents `--format` beside `--passthrough`; §10 adds ADR-0013.
- `docs/release-plan.md`: the header's scope reads PRD v1.8 (or v1.9). It still says v1.7, although changelog row 1.6 moved it to v1.8.
- Upload the changed `docs/` files to the Project.

**Acceptance criteria**
- [ ] ADR-0013 is accepted and listed in architecture §10.
- [ ] Architecture §6 and ADR-0009 no longer disagree about who formats the compact line.
- [ ] `docs/m4-evidence.md` exists with a row per §8.4 intent.
- [ ] Every approved CR, if any, is merged and marked merged.
- [ ] `scripts/check` passes.

### Issue 5: Parse `macos/defaults.conf` into intents
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 8 — Settings engine and the first areas

**Story.** As the stakeholder, I want a mistake in the settings file reported with its line number before anything is written, so that a typo never half-applies a group.

**Scope.** Pure parsing functions in `modules/defaults.zsh`, per ADR-0006. No `defaults` command runs. FR-10.1, NFR-4, DEC-22, DEC-23, DEC-25.

**Acceptance criteria**
- [ ] `# <area>: <intent>` starts an intent; every setting line up to the next header belongs to it (DEC-22).
- [ ] `[logout]` on a header is read as a flag and removed from the label (DEC-23).
- [ ] A setting line is `<domain> <key> -<type> <value>` with type `bool`, `int`, `float` or `string`; it is split with shell-style word splitting, so quotes work, and never passed to `eval` (DEC-25).
- [ ] A leading `~` in a value is expanded to the home folder; no other expansion happens.
- [ ] `##` lines and blank lines are ignored.
- [ ] Each of these is one `FAIL` naming the line number and the line, and nothing from the file is applied: a single-`#` line that is not a valid header, a setting line before the first header, a header with no setting lines, an unknown type, a wrong field count, a value that does not match its type (`-bool maybe`, `-int 4.5`).
- [ ] Fixture tests cover every rule above with small manifest files under `tests/fixtures/defaults-conf/`.

### Issue 6: Converge each intent, with one compact line
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 8 — Settings engine and the first areas

**Story.** As the stakeholder, I want one aligned line per setting showing what it was and what it became, so that a converged run is a quiet column of `OK`s and a change is easy to spot.

**Scope.** `lib/converge.zsh` gains `--format` (ADR-0013). `modules/defaults.zsh` converges every intent of the parsed manifest, one log module per area (`defaults.<area>`), after the screenshot folder, which stays under `[defaults]`. FR-10.1, FR-10.2, FR-14, FR-16.1, §8.5, ADR-0006.

**Acceptance criteria**
- [ ] `converge --format <fn>` passes the outcome and phrases to `<fn>` and logs its result with an empty subject; status, stream and counters are unchanged. Misuse rules from architecture §6 apply to `--format` as to `--passthrough`.
- [ ] Each intent prints exactly one line in the §8.5 compact form, with labels dot-padded so the arrows align within an area.
- [ ] Current equals desired for every key: `OK`, `no change`, and nothing is written (FR-14.1).
- [ ] Otherwise every key of the intent is written, then read back; `CHANGED` with `verified` only when every key reads back as desired, else one `FAIL` with `read-back: <value>` (ADR-0006, FR-10.2, CR-18).
- [ ] A `[logout]` intent ends `verified · needs logout`. The summary's logout notices are sprint 9 (FR-10.3).
- [ ] A missing key shows as `(unset)` (§8.5).
- [ ] Check mode: `DIFF` with `would change`; nothing is written (FR-16.1).
- [ ] A parse failure from issue 5 stops the stage before any write, and the module returns 1.
- [ ] Fixture tests cover every outcome with a stubbed `defaults` that keeps its state in files, and the read parsers against S-7's 27 captures (ADR-0004).

### Issue 7: Restart the Dock and Finder after a change
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 8 — Settings engine and the first areas

**Story.** As the stakeholder, I want a changed Dock or Finder setting to show at the end of the run, so that I never have to log out to see it.

**Scope.** The restart map and items in `modules/defaults.zsh`, per ADR-0013 (D3). FR-10.3, first sentence.

**Acceptance criteria**
- [ ] A `CHANGED` intent in `com.apple.dock` (Dock or Spaces) restarts the Dock once; one in `com.apple.finder` restarts Finder once; each restart is one line, `<process>: restarted — verified`, under `[defaults]` (D3).
- [ ] No `CHANGED` intent in a mapped domain: no restart and no line.
- [ ] A `com.apple.desktopservices` change restarts nothing.
- [ ] Check mode restarts nothing and prints no restart line (FR-16.1).
- [ ] A process that does not come back within the time ADR-0013 sets is one `FAIL` with a remedy.
- [ ] Fixture tests use stubbed `killall` and `pgrep`.

### Issue 8: Dock, Spaces and Finder in the manifest, with M4 evidence
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 8 — Settings engine and the first areas

**Story.** As the stakeholder, I want my Dock, Spaces and Finder preferences applied on every Mac, and proof that each one works on macOS 27, so that a setting that only writes a key never passes as done.

**Scope.** `macos/defaults.conf` gains the 19 Dock, Spaces and Finder intents from §8.4, with the ⚠ keys S-7 chose and any CR merged in issue 4. `docs/m4-evidence.md` gains their rows (D4). A row whose effect M4 cannot see is fixed here or recorded as unverified (D1, revised). FR-10.1, FR-10.2, M4.

**Acceptance criteria**
- [ ] Every Dock, Spaces and Finder intent of §8.4 is one header in `defaults.conf`; Spaces' `mru-spaces` appears once (§8.4 flag).
- [ ] Adding each intent changed only `defaults.conf` (NFR-4).
- [ ] Live on the Mac: the first run prints `CHANGED` or `OK` for each intent and restarts the Dock and Finder; the second run prints `OK` for each and restarts nothing (M3).
- [ ] Each of the 19 rows in `docs/m4-evidence.md` is verified, or unverified with the reason, or dropped with the PO's approval recorded (M4, D4).

## Suggested follow-ups, not in this sprint

- Sprint 9 planning: module column width and the area-name rule for `menu bar`, `keyboard` and `trackpad` (D6).
- Sprint 9: logout notices in the summary (FR-10.3, second sentence); the screenshot location row uses ADR-0006's `~` expansion.
- Still open from sprint 6 and 7: the check-mode "blocked" outcome for every module; `wait_for_user` unused in `lib/prompt.zsh`.
- NFR-5 says a version enters the verified tier only after M4 passes on it, but preflight already calls 27 verified. M4 completes in sprint 9, so the wording only matters if sprint 9 slips. A CR could tie the tier name to the release instead.

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-10 | First draft. |
| 0.2 | 2026-12-10 | D1 to D5 decided A, D6 decided B. |
| 0.3 | 2026-12-11 | D1 revised to C: settings are checked by the engine's read-back and the M4 observation; S-7 keeps the fixture capture and the ⚠ keys. Issue 3 and issue 8's scope follow. |
