# Sprint 9 backlog — Remaining settings

| | |
| --- | --- |
| **Status** | Draft 0.2. D1 to D5 decided by PO and tech lead, 2026-12-12. D2 and D4 revised 2026-12-13: spike S-9 closed unrun (#108). |
| **Milestone** | `Sprint 9 — Remaining settings` |
| **Goal** | Every remaining §8.4 row converges on macOS 27: its line in the run reads `CHANGED` with `verified`, or `OK` (FR-10.2, M4, as amended by CR-33 and CR-34). The run summary names every setting that needs a logout. (Release plan goal, plus FR-10.3's second sentence.) |
| **How to use this file** | Create the milestone and issues by hand, as described in `docs/backlog/sprint-01.md`. No new label: `epic/settings`, `epic/engine` and `type/spike` exist. |

## Decisions

All five decided 2026-12-12, as recommended. D2 and D4 revised 2026-12-13.

| ID | Question | Decision | Owner |
| --- | --- | --- | --- |
| D1 | The module column is 16 wide and never truncates (architecture §7; sprint 8, D6). The manifest allows lowercase letters, digits and hyphens in an area name, so `menu bar` becomes `menu-bar`. The longest module this sprint is `[defaults.activity-monitor]`, 27 characters. | **A.** The column becomes 27 wide. Area names stay descriptive and hyphenated: `keyboard`, `menu-bar`, `trackpad`, `screenshots`, `mission-control`, `textedit`, `activity-monitor`. An area name is at most 16 characters, so every `[defaults.<area>]` fits. Every expected line in every spec changes, in whitespace only, so `git diff -w` shows nothing but the constant. Recorded in ADR-0014 (issue 109), applied in issue 110. Rejected: B, width 20 with area names of at most 9 characters, which reads as cryptic; C, keep 16 and accept ragged lines. | Tech lead |
| D2 | Some trackpad and keyboard settings may live in the per-host preferences (`defaults -currentHost`). The manifest cannot express that, and ADR-0006 requires a new ADR for any mechanism other than a plain `defaults` key. Sprint 8 D1 C left key problems to the M4 observation. | **Revised 2026-12-13: no spike.** Spike S-9 (#108) is closed unrun, by PO decision. No check can show beforehand that macOS uses a key, and the stakeholder judges each setting's effect in daily use. The run's line becomes the acceptance test (CR-33 to CR-35, issue 109). A key stored with a type other than the declared one becomes a warning (issue 116). A setting that needs `-currentHost` gets its own ADR and issue the first time one does. Rejected: A, spike S-9, decided 2026-12-12, because the stakeholder must set 22 settings by hand for an answer that daily use gives anyway; B as worded on 2026-12-12, M4 finding it mid-story, because M4 no longer observes effect (CR-34). | PO, tech lead |
| D3 | FR-10.3 and FR-15.3 put logout notices in the summary. No document says what the line reads, when it prints, or how the summary learns which intents need a logout. `_provision_summary` reads only `LOG_COUNTS`, and modules share state only through the variables architecture §5 lists. | **A.** One `NOTE` per intent, under `[summary]`, with the intent label as subject: `<label>: needs logout — log out and back in to finish applying it`. The notices print after the totals line and before the "stopped at" line or the Brewfile pointer, whatever the exit code. They print only for `[logout]` intents that printed `CHANGED` in this run, so check mode and a converged second run print none (M3). The `defaults` module fills one global array that the summary reads; architecture §5 lists it. Recorded in ADR-0014 (issue 109), built in issue 111. Rejected: B, one combined line listing every label, which grows long and is harder to scan. | PO (wording), tech lead (mechanism) |
| D4 | Which rows carry `[logout]`? §8.4 flags only three-finger drag. Others, such as key repeat and tracking speed, may also need a logout. | **A, revised 2026-12-13.** Only three-finger drag at first. Any other row gets the flag when the stakeholder sees that it needs one. The rule: a setting with no visible effect is checked again after a logout before its line counts as wrong; if the effect then appears, its header gets `[logout]`, a one-line edit (NFR-4). Recorded as a header note in `macos/defaults.conf` by issue 109. It was to be recorded in `docs/m4-evidence.md`, which CR-34 retires. Rejected: B, pre-flag the likely rows without evidence. | PO |
| D5 | The screenshot location reads back as `/Users/<account>/Desktop/Screenshots`. `modules/defaults.zsh` and `bin/provision` keep the account name out of log lines by showing `~`, but ADR-0013 §2 shows values "as read". | **A.** In the compact line, a value that starts with the home folder at a whole path component shows that part as `~`, as `${(D)}` does. Display only: the comparison still uses the expanded value. Recorded in ADR-0014 (issue 109), built in issue 114. Rejected: B, print the value as read. | Tech lead |

## Before the sprint starts

Nothing. Spike S-9 was closed unrun, so the release plan gains no spike, and the sprint 8 evidence rows are no longer needed (CR-34).

## Suggested order

109 → 110 → 111 → 116 → 112 to 115.

- Issue 109 merges PRD v1.10, which every story traces to.
- Issue 110 applies the width that issue 109 records.
- Issue 111 is written against the 27-wide column.
- Issue 116 comes before the area stories, so each new line in `defaults.conf` gets the type warning.
- Issues 112 to 115 run in any order, except that issue 113 needs issue 111, because three-finger drag is the one row already flagged `[logout]`.

## Issues

### Issue 108: Spike S-9 — where the remaining keys live on macOS 27
- **Labels:** type/spike, epic/settings
- **Milestone:** Sprint 9 — Remaining settings
- **Status:** Closed as not planned, 2026-12-13 (D2, revised). The text below is kept as the record of what was planned.

**Question.** For each of the 22 remaining §8.4 rows, does macOS 27 store the setting in the domain and key §8.4 names, in the per-host preferences (`-currentHost`), or under another key?

**Time-box.** One short session.

**Method (D2).** Read-only.
- Before the spike, the stakeholder sets each of the 22 settings to its §8.4 value by hand, in System Settings or in the app. That is an ordinary use of the Mac, not a spike step.
- One script reads each key with `defaults read` and `defaults read-type`, once plainly and once with `-currentHost`. Stdout, stderr and the exit code are recorded per read.
- If a key is missing in both scopes, the script dumps that domain in both scopes, so the findings can name the key the UI wrote. Dumps are read and discarded, never committed (NFR-3).
- The spike never runs `defaults write`.

**Output**
- `docs/spikes/S-9-remaining-keys.md`: one row per intent with the §8.4 key, the plain read, the `-currentHost` read, and the conclusion: *§8.4 key*, *another key: `<domain>` `<key>`*, or *needs `-currentHost`*.
- For each *another key* row, a proposed CR for §8.4 (FR-10.1 allows the change; M4 still decides effect).
- For each *needs `-currentHost`* row, a one-paragraph statement of the ADR it needs, for a planning decision. The spike does not design the mechanism.

**Acceptance criteria**
- [ ] Each of the 22 keys is read in both scopes, and the findings file records each result.
- [ ] Each row has one of the three conclusions.
- [ ] Every proposed CR names its section, proposed text and reason, ready for issue 2.
- [ ] No setting on the Mac was changed by the spike's script.

### Issue 109: ADR-0014: column width, logout notices, home paths and retiring M4 evidence
- **Labels:** type/chore, epic/settings
- **Milestone:** Sprint 9 — Remaining settings

**Why.** D1, D3 and D5 change decisions that ADR-0013 and architecture §7 state. S-9 was closed unrun (#108). CR-33 to CR-35 make the run's line the acceptance test and retire the evidence file (D2, D4, revised).

**Tasks**
- Commit `docs/backlog/sprint-09.md` v0.2.
- New `docs/prd-v1.10-change-requests.md` with CR-33 to CR-35. The PO approves or rejects each, and the approved ones merge into `docs/prd.md` as v1.10 in one commit, with a changelog row.
- Write `docs/adr/0014-settings-summary-and-display.md`:
  - D1: the module column is 27 wide; an area name is at most 16 characters. Replaces ADR-0013 §5's last sentence.
  - D3: the logout notice line, its position in the summary, when it prints, and the global array the `defaults` module fills and the summary reads.
  - D5: a leading home folder shows as `~` in the compact line, display only. Replaces "as read" in ADR-0013 §2 and §3 for that case.
  - The restart map: the ADR states the rule (a domain restarts its process once, after the areas, only after a `CHANGED` intent in it), and the module holds the list. A sprint 9 story that needs a new process restart adds one map line and no ADR edit.
  - The evidence record: replaces ADR-0013 §8. There is no per-setting evidence record (CR-34). The verify-failed remedy no longer names a file; issue 116 decides its new text.
- `docs/adr/0013-settings-engine.md`: status notes what ADR-0014 replaces, with a changelog row (working agreements §6).
- `docs/architecture.md`: §2 lists the v1.10 change-request file; §4 adds the notice line to the summary lines; §5 lists the new global; §7 says 27; §10 adds ADR-0014; a changelog row.
- `docs/release-plan.md`: scope PRD v1.10; sprint 9's goal and candidate stories follow CR-33 and CR-34; a changelog row.
- `macos/defaults.conf` header note: a setting with no visible effect is checked again after a logout; if it then works, its header gets `[logout]` (D4).
- Upload the changed files to the Project.

**Acceptance criteria**
- [ ] ADR-0014 is accepted and listed in architecture §10.
- [ ] ADR-0013 and ADR-0014 agree on the column width and on how a home path shows.
- [ ] Architecture §4, §5 and §7 match ADR-0014.
- [ ] `docs/prd.md` is v1.10, and each approved CR is marked merged.
- [ ] No document requires per-setting evidence, apart from `docs/m4-evidence.md` itself until issue 116 deletes it.
- [ ] `scripts/check` passes.

### Issue 110: Module column fits every area name
- **Labels:** type/chore, epic/engine
- **Milestone:** Sprint 9 — Remaining settings

**Why.** D1, as recorded in ADR-0014. `[defaults.spaces]` and `[defaults.finder]` already shift one column right, and sprint 9's area names shift up to 11.

**Tasks**
- `lib/log.zsh`: the module column pads to 27.
- Every spec: re-pad each expected line to the new column. A scripted rewrite is fine; the diff must be whitespace only.
- `macos/defaults.conf` header notes: an area name is at most 16 characters.

**Acceptance criteria**
- [ ] `git diff -w` on `tests/` is empty.
- [ ] `git diff -w` on `lib/log.zsh` shows only the width.
- [ ] A live `bin/provision --check` shows every module column aligned, `[defaults.finder]` included.
- [ ] `scripts/check` passes.

### Issue 111: Logout notices in the summary
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 9 — Remaining settings

**Story.** As the stakeholder, I want the end of the run to name each setting that needs a logout, so that I don't have to scan the whole run for `needs logout`.

**Scope.** `modules/defaults.zsh` records the label of each `[logout]` intent that printed `CHANGED`. `bin/provision`'s summary prints one notice per label, per ADR-0014 (D3). FR-10.3 (second sentence), FR-15.3, §8.5.

**Acceptance criteria**
- [ ] Each `[logout]` intent that printed `CHANGED` gives one summary line: `NOTE [summary] <label>: needs logout — log out and back in to finish applying it`.
- [ ] The notices come after the totals line and before the "stopped at" line or the Brewfile pointer.
- [ ] They print whatever the exit code, including after a later `FAIL`.
- [ ] No notice for an intent that printed `OK`, `DIFF` or `FAIL`, so check mode and a converged second run print none (FR-16.1, M3).
- [ ] No `[logout]` intent changed: the summary is unchanged from today.
- [ ] Fixture tests cover each rule: the module's array with `engine.conf`'s `[logout]` intent, and the summary in `tests/provision_spec.zsh` with a stubbed array.

### Issue 112: Keyboard and menu bar in the manifest
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 9 — Remaining settings

**Story.** As the stakeholder, I want my keyboard and menu bar clock preferences applied on every Mac.

**Scope.** `macos/defaults.conf` gains the 8 keyboard intents (area `keyboard`) and the 2 menu bar intents (area `menu-bar`) from §8.4, with the keys §8.4 names. If the clock needs a process restart to take effect, the restart map gains one line (ADR-0014). FR-10.1 to FR-10.3, M4.

**Acceptance criteria**
- [ ] Each of the 10 intents is one header in `defaults.conf`.
- [ ] Adding them changed only `defaults.conf`, apart from at most one restart map line (NFR-4).
- [ ] Live on the Mac: the first run prints `CHANGED` or `OK` for each intent; the second run prints `OK` for each and restarts nothing (M3).
- [ ] A setting that needed a logout to take effect carries `[logout]` (D4).

### Issue 113: Trackpad in the manifest
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 9 — Remaining settings

**Story.** As the stakeholder, I want tap to click, my tracking speed and three-finger drag on every Mac.

**Scope.** `macos/defaults.conf` gains the 3 trackpad intents (area `trackpad`) from §8.4, with the keys §8.4 names: tap to click with its three keys, tracking speed, and three-finger drag with its two domains and `[logout]`. FR-10.1 to FR-10.3, M4.

**Acceptance criteria**
- [ ] Each of the 3 intents is one header in `defaults.conf`; three-finger drag carries `[logout]` (§8.4 flag).
- [ ] Adding them changed only `defaults.conf` (NFR-4).
- [ ] Live on the Mac: the first run prints `CHANGED` or `OK` for each intent, and the summary names three-finger drag if it changed (issue 111); the second run prints `OK` for each and no notice (M3).
- [ ] Any other trackpad setting that needed a logout to take effect carries `[logout]` (D4).

### Issue 114: Screenshots and Mission Control in the manifest
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 9 — Remaining settings

**Story.** As the stakeholder, I want screenshots saved as PNG to my Screenshots folder with no floating thumbnail, and a faster Mission Control that groups windows by app, on every Mac.

**Scope.** `macos/defaults.conf` gains the 3 screenshot intents (area `screenshots`) and the 2 Mission Control intents (area `mission-control`) from §8.4. The location value is `~/Desktop/Screenshots`, expanded by the parser (ADR-0006) and shown as `~` (D5, ADR-0014). Mission Control's keys are in `com.apple.dock`, so the Dock restart covers them. If the screenshot settings need a process restart to take effect, the restart map gains one line. FR-10.1 to FR-10.4, M4.

**Acceptance criteria**
- [ ] Each of the 5 intents is one header in `defaults.conf`.
- [ ] Adding them changed only `defaults.conf`, apart from the display rule of D5 and at most one restart map line (NFR-4).
- [ ] The location line shows `~/Desktop/Screenshots` on both sides of the arrow, never the account name; a fixture test covers it.
- [ ] Live on the Mac: the first run prints `CHANGED` or `OK` for each intent and restarts the Dock if a Mission Control intent changed; the second run prints `OK` for each and restarts nothing (M3).

### Issue 115: TextEdit and Activity Monitor in the manifest
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 9 — Remaining settings

**Story.** As the stakeholder, I want TextEdit to open plain UTF-8 text and Activity Monitor to show every process sorted by CPU, on every Mac.

**Scope.** `macos/defaults.conf` gains the 2 TextEdit intents (area `textedit`) and the 2 Activity Monitor intents (area `activity-monitor`) from §8.4. UTF-8 has two keys, and sort by CPU has a string key and an int key. Neither domain restarts a process. Each app reads its preferences at launch and may write its own values back when it quits, so both apps are quit before the run and reopened to see the effect. FR-10.1, FR-10.2, M4.

**Acceptance criteria**
- [ ] Each of the 4 intents is one header in `defaults.conf`.
- [ ] Adding them changed only `defaults.conf` (NFR-4).
- [ ] Live on the Mac, with both apps quit: the first run prints `CHANGED` or `OK` for each intent and restarts nothing for these domains; the second run prints `OK` for each (M3).

### Issue 116: A key stored with another type warns instead of being overwritten
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 9 — Remaining settings

**Story.** As the stakeholder, when a line in `macos/defaults.conf` declares a type other than the one macOS stores for an existing key, I want a warning and the key left alone, so that a mistake in my line cannot break a setting that works.

**Scope.**
- ADR-0013 §3, "Another type", changes from overwrite to warn. This issue's session decides whether that is an ADR-0013 edit with a changelog row or a section in ADR-0014.
- §8.5's compact form has no `WARN` row, so this issue drafts CR-36 for §8.5. CR-36 also adds the warning to the §12 risk row that CR-35 rewrites.
- The verify-failed remedy no longer names `docs/m4-evidence.md`, and that file is deleted (CR-34).
- FR-10.2, §8.5, §12.

**Acceptance criteria**
- [ ] An intent with an existing key stored as another type than declared prints one `WARN` line naming both types, with a remedy, and writes no key of that intent.
- [ ] A missing key still shows `(unset)` and is written (ADR-0013 §3).
- [ ] Check mode prints the same `WARN` line (FR-16.1).
- [ ] The verify-failed remedy names no file, and no file in the repo refers to `docs/m4-evidence.md`.
- [ ] CR-36 is approved by the PO and merged into `docs/prd.md`, with a changelog row.
- [ ] Fixture tests cover each rule.
- [ ] Live on the Mac: the run prints no `WARN` for the manifest as merged. A temporary line with the wrong type for an existing key prints the `WARN` and leaves the key unchanged; the line is then removed.
- [ ] `scripts/check` passes.

## Suggested follow-ups, not in this sprint

- A leftovers block before sprint 10, as after sprint 5: the check-mode "blocked" outcome for every module, and `wait_for_user` unused in `lib/prompt.zsh` (sprints 6 to 8).
- NFR-5 says a version enters the verified tier only after M4 passes on it, but preflight already calls 27 verified. M4 now measures convergence (CR-34). Close this at the sprint 9 review if every §8.4 intent converges on 27; otherwise file the CR that ties the tier name to the release.
- A setting that needs `-currentHost`: its ADR and issue, raised the first time a setting needs one (D2, revised).

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-12 | First draft, with D1 to D5 decided as recommended. |
| 0.2 | 2026-12-13 | Spike S-9 (#108) closed unrun; D2 and D4 revised. Goal follows CR-33 and CR-34. Issues numbered as on GitHub. Issue 109 gains the CRs and the evidence record's retirement; issues 112 to 115 drop their evidence criteria; issue 116 added. New order. |