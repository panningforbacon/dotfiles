# PRD v1.5 change requests

| | |
| --- | --- |
| **Applies to** | `docs/prd.md` v1.4 |
| **Status** | All CRs approved by PO. **All merged into PRD v1.5 on 2026-12-06.** This file is now a historical record. |

---

## CR-19 — Phrasing rules for checks that are not managed items

- **Section:** §8.5, Rules
- **Proposed text (new rule):** "**Checks that are not managed items.** The phrasing rules in the status vocabulary describe managed items. A check with nothing to apply, such as a preflight check, states the fact it found: `OK` as `<value> — <verdict>`, for example `macOS: 27.0 — verified tier`. `FAIL` keeps its rule."
- **Reason:** The `OK` rule, `already <state> — skipping`, assumes an item that could have been changed. Preflight checks (FR-2.1, FR-2.2) change nothing, so the rule produces lines such as `macOS: already 27 — skipping`. Found while building the preflight story in sprint 1.
- **Status:** Approved by PO, 2026-10-02 · Merged in PRD v1.5

## CR-20 — Homebrew may ask for the admin password again

- **Section:** FR-2.3
- **Proposed text:** "Request the admin password once, in preflight. The program never asks for it again itself. Homebrew may ask once more for each package whose installer needs root."
- **Reason:** Spike S-2. Homebrew resets the sudo ticket by design on every `brew` command that is not a fast-path one, so a `pkg` cask such as `microsoft-office` prompts again. No keep-alive can prevent it.
- **Status:** Approved by PO, 2026-12-06 · Merged in PRD v1.5

## CR-21 — M3 excludes the admin password prompt

- **Section:** §3, M3 target
- **Proposed text:** "Second consecutive run makes 0 changes other than upstream releases, and has 0 manual stops other than the admin password prompt (FR-2.3)."
- **Reason:** ADR-0008 asks for the password in preflight on every run, and a password prompt is a manual stop under M2's definition. M3 as written could never be met.
- **Status:** Approved by PO, 2026-12-06 · Merged in PRD v1.5

## CR-22 — Module start header without an item count

- **Section:** §8.5
- **Proposed text (status vocabulary, "Module start" row):** phrasing rule `start`; example message `start`.
- **Proposed text (illustrative excerpt):** both start lines read `start`. This also removes the `start — 7 settings` line, which contradicted the rule.
- **Reason:** PO decision. The item count adds nothing: the finish header carries the counts that matter. Dropping it also fixes the current output `start — 1 items`.
- **Status:** Approved by PO, 2026-12-06 · Merged in PRD v1.5

## CR-23 — D3 no longer ties the Mac to the verified tier

- **Section:** §11, D3
- **Proposed text:** "Resolved v1.4: the stakeholder's single Mac. Not wipeable during development. No virtual machines. M4 evidence comes from the verified-tier version (NFR-5)."
- **Reason:** The Mac stays on macOS 26, the tolerated tier, through sprint 7 (DEC-37, superseding DEC-9). D3 said it runs the verified-tier version. What matters is where M4 evidence comes from, and M4 already says so.
- **Status:** Approved by PO, 2026-12-06 · Merged in PRD v1.5

---

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-10-02 | CR-19 drafted and approved. |
| 0.2 | 2026-12-06 | CR-20 to CR-23 drafted and approved (sprint 2 planning, decisions D1 to D3). |
| 1.0 | 2026-12-06 | All CRs merged into PRD v1.5. |