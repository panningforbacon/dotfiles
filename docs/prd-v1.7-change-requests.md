# PRD v1.7 change requests

| | |
| --- | --- |
| **Applies to** | `docs/prd.md` v1.6 |
| **Status** | Drafted 2026-12-07. Awaiting PO approval. |

---

## CR-27 — The Brewfile pointer ends a run that exits 0

- **Sections:** FR-13.1, FR-15.3, §8.5 Rules ("The run ends with a summary")
- **Proposed text (FR-13.1, third sentence):** "At the end of a run that exits 0, with or without the check option, print one `NOTE` line directing the user to these comments."
- **Proposed text (FR-15.3):** "End every run with a summary: counts of items changed, already correct, and failed; any logout notices; then, if the run exits 0, the Brewfile pointer (FR-13.1)."
- **Proposed text (§8.5 rule):** "**The run ends with a summary**: totals across modules, any logout notices, then, if the run exits 0, the Brewfile pointer (FR-13.1)."
- **Reason:** FR-15.3 and §8.5 put the pointer in every summary. FR-13.1 limits it to "a successful run" but doesn't define success or say whether check mode counts. Sprint 4, D4 settled both: exit 0, in normal and check mode. Found while planning sprint 4, issue 48.
- **Status:** Drafted, awaiting PO

---

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-07 | CR-27 drafted (sprint 4, D4; issue 48). |