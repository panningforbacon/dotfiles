# PRD v1.7 change requests

| | |
| --- | --- |
| **Applies to** | `docs/prd.md` v1.6 |
| **Status** | All CRs approved by PO. **All merged into PRD v1.7 on 2026-12-08.** This file is now a historical record. |

---

## CR-27 — The Brewfile pointer ends a run that exits 0

- **Sections:** FR-13.1, FR-15.3, §8.5 Rules ("The run ends with a summary")
- **Proposed text (FR-13.1, third sentence):** "At the end of a run that exits 0, with or without the check option, print one `NOTE` line directing the user to these comments."
- **Proposed text (FR-15.3):** "End every run with a summary: counts of items changed, already correct, and failed; any logout notices; then, if the run exits 0, the Brewfile pointer (FR-13.1)."
- **Proposed text (§8.5 rule):** "**The run ends with a summary**: totals across modules, any logout notices, then, if the run exits 0, the Brewfile pointer (FR-13.1)."
- **Reason:** FR-15.3 and §8.5 put the pointer in every summary. FR-13.1 limits it to "a successful run" but doesn't define success or say whether check mode counts. Sprint 4, D4 settled both: exit 0, in normal and check mode. Found while planning sprint 4, issue 48.
- **Status:** Approved by PO, 2026-12-07 · Merged in PRD v1.7

## CR-28 — mise's install and upgrade output passes through

- **Section:** FR-15.4
- **Proposed text (FR-15.4, replace the two sentences that begin "Exception:"):** "Exception: output from Homebrew commands (the Homebrew installer and `brew bundle`) and from mise's install and upgrade commands passes through unmodified between their module's start and finish headers. The `brew` module reports the Brewfile as a single item, and the `runtimes` module reports the mise config as a single item."
- **Reason:** PO decision, sprint 5 D2. mise installs and upgrades take minutes, and mise's own progress shows the run has not hung, as Homebrew's does. FR-15.4 as written lets only Homebrew's output pass through. Found while planning sprint 5, issue 54.
- **Status:** Approved by PO, 2026-12-07 · Merged in PRD v1.7
- 
---

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-07 | CR-27 drafted (sprint 4, D4; issue 48). |
| 0.2 | 2026-12-07 | CR-28 drafted (sprint 5, D2; issue 54). |
| 1.0 | 2026-12-08 | All CRs merged into PRD v1.7. |
