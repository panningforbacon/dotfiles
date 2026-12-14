# ADR-0014: Settings display, logout notices, restarts and the end of M4 evidence

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-13 |
| **Deciders** | Tech lead (column width, notice mechanism, home-path display, restart map), PO (notice wording, evidence record) |
| **Related** | Sprint 9 decisions D1, D3, D5, and D2 and D4 as revised 2026-12-13; spike S-9 (#108, closed unrun); FR-10.2, FR-10.3, FR-15.3, FR-15.6, FR-16.1, §8.4, §8.5, M3, M4, NFR-3, NFR-4; CR-33, CR-34, CR-35; ADR-0006, ADR-0009, ADR-0013; issues 110, 111, 114, 116 |

## Context

- The module column is 16 wide and never truncates (architecture §7; sprint 8, D6; ADR-0013 §5). Sprint 9's longest module is `[defaults.activity-monitor]`, 27 characters, so most new areas would shift their lines right (D1).
- FR-10.3 and FR-15.3 put logout notices in the run summary. No document says what a notice reads, when it prints, or how the summary learns which intents need a logout. `_provision_summary` reads only `LOG_COUNTS`, and modules share state only through the variables architecture §5 lists (D3).
- ADR-0013 §2 and §3 show values "as read". The screenshot location reads back as `/Users/<account>/Desktop/Screenshots`, which puts the account name in the log (D5, NFR-3).
- ADR-0013 §6 lists the restart map's entries in the ADR, so a story that adds a restart would also edit an accepted ADR.
- PRD v1.10 accepts a setting by its line in the run, and M4 measures convergence (CR-33, CR-34). ADR-0013 §8's evidence record, `docs/m4-evidence.md`, has no requirement left behind it. ADR-0013 §2's read-back remedy still names that file.

## Decision

### 1. The module column is 27 wide

- `lib/log.zsh` pads `[module]` to 27 characters, followed by two spaces. A longer name still shifts its line right and is never truncated.
- An area name in `macos/defaults.conf` is at most 16 characters, so every `[defaults.<area>]` fits: 10 characters for `[defaults.`, at most 16 for the area, 1 for `]`. The rule is a header note in the manifest. The parser does not enforce it.
- Replaces ADR-0013 §5's last sentence. Applied in issue 110.

### 2. Logout notices in the summary

- **The record.** `bin/provision` declares one global array, `DEFAULTS_LOGOUT`, empty, before the first stage runs, so the summary can read it whether or not the `defaults` stage ran. Architecture §5 lists it as shared state.
- **Who fills it.** The `defaults` module appends an intent's label when the intent has the `[logout]` flag and printed `CHANGED`. It tells a changed intent the way ADR-0013 §6 does: by its area's `changed` counter in `LOG_COUNTS` rising during the item. The label is the header's intent text without the flag, as in the compact line.
- **The line.** One `NOTE` per label, under `[summary]`, with the label as subject:

  ```
  HH:MM:SS  NOTE     [summary]                    <label>: needs logout — log out and back in to finish applying it
  ```

- **Position.** After the totals line, and before the "stopped at" line or the Brewfile pointer. Labels appear in the order the intents ran.
- **When.** Whatever the exit code, including after a later `FAIL` or a stop, because a written setting stays written. Only `CHANGED` intents count, so check mode, a converged second run, and an intent that printed `OK`, `DIFF` or `FAIL` give no notice (FR-16.1, M3).
- **Counters.** `NOTE` has no counter (architecture §7), so the totals are unchanged.
- Built in issue 111.

### 3. A home folder shows as `~` in the compact line

- In the compact line, a value that starts with the home folder at a whole path component shows that part as `~`, as `${(D)}` does, but without the shell quoting `${(D)}` adds: `(unset)` stays `(unset)`, not `\(unset\)`. `bin/provision` already uses that rule for the checkout path.
- The rule covers every value the line shows: the current value, the desired value, and the value after `read-back:` on a `FAIL`.
- **Display only.** Comparison and writing use the expanded value (ADR-0006, ADR-0013 §3).
- **Widths.** The value column's width (ADR-0013 §2) is measured on the text as shown, so the arrows still align.
- Replaces "as read" in ADR-0013 §2 and §3 for a value under the home folder. Built in issue 114.

### 4. The restart map lives in the module

- **The rule stays as ADR-0013 §6 states it.** A process restarts once per run, after every area has converged, and only when an intent with a key in its domain printed `CHANGED`. The item, its line, its failure and check mode are unchanged.
- **The entries live in `modules/defaults.zsh`,** one line per domain and process. The entries at the date of this ADR are `com.apple.dock` to `Dock` and `com.apple.finder` to `Finder`.
- **Adding a restart** is one map line in the module, with no ADR edit.
- **Order.** Processes restart in map order, in place of "Dock, then Finder".
- Replaces ADR-0013 §6's list of entries and its order.

### 5. No per-setting evidence record

- **ADR-0013 §8 is withdrawn.** No file records the effect of each setting (CR-34).
- **What accepts a setting.** Its line in the run, `CHANGED` with `verified` or `OK`, on the verified-tier version (CR-33). The stakeholder judges each setting's effect in daily use and fixes or removes a setting without effect (FR-10.2).
- **ADR-0013's consequence** "Only the M4 observation shows effect" becomes: a read-back that matches proves the write, not the effect, and the stakeholder sees the effect in use.
- **The read-back remedy.** ADR-0013 §2's remedy for a failed read-back named `docs/m4-evidence.md`. It reads `macOS kept another value: check the key and type in macos/defaults.conf, then re-run` (issue 116, decision 2).

## Rejected alternatives

- **Module column 20 wide, with area names of at most 9 characters** (D1 B). The names read as cryptic.
- **Keep the column at 16** (D1 C). Most sprint 9 areas print ragged lines.
- **One combined notice line listing every label** (D3 B). It grows long and is harder to scan.
- **Print values exactly as read** (D5 B). The screenshot line would show the account name (NFR-3).
- **Keep the map's entries in the ADR** (ADR-0013 §6 as written). Each new restart would edit an accepted ADR, for a one-line data change.
- **Keep `docs/m4-evidence.md`** (sprint 8 D4, as decided). The PO judged per-setting observation not worth its cost. A read-back cannot show effect, and daily use does (sprint 9, D2 revised).

## Consequences

- Every expected line in every spec gains 11 spaces in the module column, a whitespace-only change (issue 110).
- `bin/provision` declares one more global before the stages, and `_provision_summary` reads it.
- A `[logout]` intent that changed prints `verified · needs logout` on its own line and a notice in the summary. The two come from the same flag, so they cannot disagree.
- A setting with no visible effect is checked again after a logout before its line counts as wrong. If the effect then appears, its header gets `[logout]`, a one-line edit (NFR-4; sprint 9, D4 revised). The rule is a header note in `macos/defaults.conf`.
- A setting whose key macOS ignores still converges and prints `CHANGED` or `OK`. Only use shows it (CR-35).
- `docs/m4-evidence.md` is deleted (#117).

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 1.0 | 2026-12-13 | Accepted (sprint 9, issue 109; D1, D3, D5; D2 and D4 revised; CR-33 to CR-35). |
| 1.1 | 2026-12-13 | §5: records the read-back remedy this ADR left to issue 116 (decision 2). Consequences: corrects an error: #117 already deleted `docs/m4-evidence.md`, which the text said stayed until issue 116. |
| 1.2 | 2026-12-13 | §3: corrects an error: `${(D)}` also shell-quotes its result, so the rule is its prefix replacement without the quoting (issue 114, decision 2). |