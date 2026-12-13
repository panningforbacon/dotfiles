# Sprint 9 backlog — Remaining settings

| | |
| --- | --- |
| **Status** | Draft 0.1, D1 to D5 decided by PO and tech lead, 2026-12-12 |
| **Milestone** | `Sprint 9 — Remaining settings` |
| **Goal** | Every remaining §8.4 row is verified effective, or explicitly dropped with PO approval, and the run summary names every setting that needs a logout. At the end of the sprint, all 41 rows of `docs/m4-evidence.md` are filled. (Release plan goal, plus FR-10.3's second sentence.) |
| **How to use this file** | Create the milestone and issues by hand, as described in `docs/backlog/sprint-01.md`. No new label: `epic/settings`, `epic/engine` and `type/spike` exist. |

## Decisions

All five decided 2026-12-12, as recommended.

| ID | Question | Decision | Owner |
| --- | --- | --- | --- |
| D1 | The module column is 16 wide and never truncates (architecture §7; sprint 8, D6). The manifest allows lowercase letters, digits and hyphens in an area name, so `menu bar` becomes `menu-bar`. The longest module this sprint is `[defaults.activity-monitor]`, 27 characters. | **A.** The column becomes 27 wide. Area names stay descriptive and hyphenated: `keyboard`, `menu-bar`, `trackpad`, `screenshots`, `mission-control`, `textedit`, `activity-monitor`. An area name is at most 16 characters, so every `[defaults.<area>]` fits. Every expected line in every spec changes, in whitespace only, so `git diff -w` shows nothing but the constant. Recorded in ADR-0014 (issue 2), applied in issue 3. Rejected: B, width 20 with area names of at most 9 characters, which reads as cryptic; C, keep 16 and accept ragged lines. | Tech lead |
| D2 | Some trackpad and keyboard settings may live in the per-host preferences (`defaults -currentHost`). The manifest cannot express that, and ADR-0006 requires a new ADR for any mechanism other than a plain `defaults` key. Sprint 8 D1 C left key problems to the M4 observation. | **A.** Spike S-9, read-only, before the area stories (issue 1). It reads each of the 22 remaining keys in both scopes after the stakeholder sets each setting by hand in System Settings or the app. A row that needs another mechanism stops for a planning decision before its story starts. Rejected: B, no spike, with M4 finding it mid-story. | Tech lead |
| D3 | FR-10.3 and FR-15.3 put logout notices in the summary. No document says what the line reads, when it prints, or how the summary learns which intents need a logout. `_provision_summary` reads only `LOG_COUNTS`, and modules share state only through the variables architecture §5 lists. | **A.** One `NOTE` per intent, under `[summary]`, with the intent label as subject: `<label>: needs logout — log out and back in to finish applying it`. The notices print after the totals line and before the "stopped at" line or the Brewfile pointer, whatever the exit code. They print only for `[logout]` intents that printed `CHANGED` in this run, so check mode and a converged second run print none (M3). The `defaults` module fills one global array that the summary reads; architecture §5 lists it. Recorded in ADR-0014 (issue 2), built in issue 4. Rejected: B, one combined line listing every label, which grows long and is harder to scan. | PO (wording), tech lead (mechanism) |
| D4 | Which rows carry `[logout]`? §8.4 flags only three-finger drag. Others, such as key repeat and tracking speed, may also need a logout. | **A.** Only three-finger drag at first. Any other row gets the flag when M4 shows it needs one. The M4 procedure gains a rule: a row with no visible effect is observed again after a logout before it counts as ineffective; if the effect then appears, its header gets `[logout]`, a one-line edit (NFR-4). Recorded in `docs/m4-evidence.md` by issue 2. Rejected: B, pre-flag the likely rows without evidence. | PO |
| D5 | The screenshot location reads back as `/Users/<account>/Desktop/Screenshots`. `modules/defaults.zsh` and `bin/provision` keep the account name out of log lines by showing `~`, but ADR-0013 §2 shows values "as read". | **A.** In the compact line, a value that starts with the home folder at a whole path component shows that part as `~`, as `${(D)}` does. Display only: the comparison still uses the expanded value. Recorded in ADR-0014 (issue 2), built in issue 7. Rejected: B, print the value as read. | Tech lead |

## Before the sprint starts

- The 19 Dock, Spaces and Finder rows of `docs/m4-evidence.md` from sprint 8 issue 8 are merged and uploaded to the Project. The synced copy showed every row empty on 2026-12-12.
- `docs/release-plan.md`: sprint 9's candidate stories gain spike S-9, with a changelog row (PO, working agreements §6, "Order").

## Suggested order

1 → 2 → 3 → 4 → 5 to 8. Issue 2 needs S-9's findings, because a key that needs another mechanism needs an ADR or a CR before its story. Issue 3 applies the width that issue 2 records. Issue 4 is written against the 27-wide column. Issues 5 to 8 need the keys from issue 1 and the rules from issue 2, and run in any order, except that issue 6 needs issue 4, because three-finger drag is the one row already flagged `[logout]`.

## Issues

### Issue 108: Spike S-9 — where the remaining keys live on macOS 27
- **Labels:** type/spike, epic/settings
- **Milestone:** Sprint 9 — Remaining settings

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

### Issue 109: ADR-0014 — column width, logout notices, home paths and the M4 procedure
- **Labels:** type/chore, epic/settings
- **Milestone:** Sprint 9 — Remaining settings

**Why.** D1, D3 and D5 change decisions that ADR-0013 and architecture §7 state. D4 changes how M4 evidence is collected. S-9 may change §8.4.

**Tasks**
- Write `docs/adr/0014-settings-summary-and-display.md`:
  - D1: the module column is 27 wide; an area name is at most 16 characters. Replaces ADR-0013 §5's last sentence.
  - D3: the logout notice line, its position in the summary, when it prints, and the global array the `defaults` module fills and the summary reads.
  - D5: a leading home folder shows as `~` in the compact line, display only. Replaces "as read" in ADR-0013 §2 and §3 for that case.
  - The restart map: the ADR states the rule (a domain restarts its process once, after the areas, only after a `CHANGED` intent in it), and the module holds the list. A sprint 9 story that needs a new process restart adds one map line and no ADR edit.
- `docs/adr/0013-settings-engine.md`: status notes that ADR-0014 replaces the two points above, with a changelog row (working agreements §6).
- `docs/architecture.md`: §4 adds the notice line to the summary lines; §5 lists the new global; §7 says 27; §10 adds ADR-0014.
- `docs/m4-evidence.md`, "How to fill a row" (D4):
  - a row with no visible effect is observed again after a logout; if the effect then appears, the row says so and its header in `macos/defaults.conf` gets `[logout]`;
  - for TextEdit and Activity Monitor rows, quit the app before the run and reopen it to observe, because an app reads its preferences at launch and may write its own values back when it quits.
- If S-9 proposed CRs: add them to a new `docs/prd-v1.10-change-requests.md`; the PO approves or rejects each; merge the approved ones into `docs/prd.md` as v1.10, in one commit, with a changelog row. A row that needs `-currentHost` is not designed here: it goes back to planning.
- Upload the changed `docs/` files to the Project.

**Acceptance criteria**
- [ ] ADR-0014 is accepted and listed in architecture §10.
- [ ] ADR-0013 and ADR-0014 no longer disagree about the column width or how a home path shows.
- [ ] Architecture §4, §5 and §7 match ADR-0014.
- [ ] `docs/m4-evidence.md` states the logout rule and the quit-the-app rule.
- [ ] Every approved CR, if any, is merged and marked merged.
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

### Issue 112: Keyboard and menu bar in the manifest, with M4 evidence
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 9 — Remaining settings

**Story.** As the stakeholder, I want my keyboard and menu bar clock preferences applied on every Mac, and proof that each works on macOS 27, so that a setting that only writes a key never passes as done.

**Scope.** `macos/defaults.conf` gains the 8 keyboard intents (area `keyboard`) and the 2 menu bar intents (area `menu-bar`) from §8.4, with the keys S-9 confirmed and any CR merged in issue 2. If M4 shows the clock needs a process restart, the restart map gains one line (ADR-0014). FR-10.1 to FR-10.3, M4.

**Acceptance criteria**
- [ ] Each of the 10 intents is one header in `defaults.conf`.
- [ ] Adding them changed only `defaults.conf`, apart from at most one restart map line (NFR-4).
- [ ] Live on the Mac: the first run prints `CHANGED` or `OK` for each intent; the second run prints `OK` for each and restarts nothing (M3).
- [ ] Each of the 10 rows in `docs/m4-evidence.md` is verified, or unverified with the reason, or dropped with the PO's approval recorded; a row that needed a logout says so, and its header carries `[logout]` (D4).

### Issue 113: Trackpad in the manifest, with M4 evidence
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 9 — Remaining settings

**Story.** As the stakeholder, I want tap to click, my tracking speed and three-finger drag on every Mac, and proof that each works on macOS 27.

**Scope.** `macos/defaults.conf` gains the 3 trackpad intents (area `trackpad`) from §8.4: tap to click with its three keys, tracking speed, and three-finger drag with its two domains and `[logout]`. Keys as S-9 confirmed. FR-10.1 to FR-10.3, M4.

**Acceptance criteria**
- [ ] Each of the 3 intents is one header in `defaults.conf`; three-finger drag carries `[logout]` (§8.4 flag).
- [ ] Adding them changed only `defaults.conf` (NFR-4).
- [ ] Live on the Mac: the first run prints `CHANGED` or `OK` for each intent, and the summary names three-finger drag if it changed (issue 4); the second run prints `OK` for each and no notice (M3).
- [ ] Each of the 3 rows in `docs/m4-evidence.md` is verified, unverified with the reason, or dropped with the PO's approval recorded, observed after a logout where D4 applies.

### Issue 114: Screenshots and Mission Control in the manifest, with M4 evidence
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 9 — Remaining settings

**Story.** As the stakeholder, I want screenshots saved as PNG to my Screenshots folder with no floating thumbnail, and a faster Mission Control that groups windows by app, on every Mac.

**Scope.** `macos/defaults.conf` gains the 3 screenshot intents (area `screenshots`) and the 2 Mission Control intents (area `mission-control`) from §8.4. The location value is `~/Desktop/Screenshots`, expanded by the parser (ADR-0006) and shown as `~` (D5, ADR-0014). Mission Control's keys are in `com.apple.dock`, so the Dock restart covers them. If M4 shows the screenshot settings need a process restart, the restart map gains one line. FR-10.1 to FR-10.4, M4.

**Acceptance criteria**
- [ ] Each of the 5 intents is one header in `defaults.conf`.
- [ ] Adding them changed only `defaults.conf`, apart from the display rule of D5 and at most one restart map line (NFR-4).
- [ ] The location line shows `~/Desktop/Screenshots` on both sides of the arrow, never the account name; a fixture test covers it.
- [ ] Live on the Mac: the first run prints `CHANGED` or `OK` for each intent and restarts the Dock if a Mission Control intent changed; the second run prints `OK` for each and restarts nothing (M3).
- [ ] Each of the 5 rows in `docs/m4-evidence.md` is verified, unverified with the reason, or dropped with the PO's approval recorded.

### Issue 115: TextEdit and Activity Monitor in the manifest, with M4 evidence
- **Labels:** type/story, epic/settings
- **Milestone:** Sprint 9 — Remaining settings

**Story.** As the stakeholder, I want TextEdit to open plain UTF-8 text and Activity Monitor to show every process sorted by CPU, on every Mac.

**Scope.** `macos/defaults.conf` gains the 2 TextEdit intents (area `textedit`) and the 2 Activity Monitor intents (area `activity-monitor`) from §8.4. UTF-8 has two keys, and sort by CPU has a string key and an int key. Neither domain restarts a process: the app reads its preferences at launch, and the M4 procedure quits it first (D4, ADR-0014). FR-10.1, FR-10.2, M4.

**Acceptance criteria**
- [ ] Each of the 4 intents is one header in `defaults.conf`.
- [ ] Adding them changed only `defaults.conf` (NFR-4).
- [ ] Live on the Mac, with both apps quit: the first run prints `CHANGED` or `OK` for each intent and restarts nothing for these domains; the second run prints `OK` for each (M3).
- [ ] Each of the 4 rows in `docs/m4-evidence.md` is verified, unverified with the reason, or dropped with the PO's approval recorded.

## Suggested follow-ups, not in this sprint

- A leftovers block before sprint 10, as after sprint 5: the check-mode "blocked" outcome for every module, and `wait_for_user` unused in `lib/prompt.zsh` (sprints 6 to 8).
- NFR-5 says a version enters the verified tier only after M4 passes on it, but preflight already calls 27 verified. Close this at the sprint 9 review if all 41 rows are filled; otherwise file the CR that ties the tier name to the release.
- Any row S-9 finds needs `-currentHost`: its ADR and story, decided at a planning step, not inside issue 2.

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-12 | First draft, with D1 to D5 decided as recommended. |
