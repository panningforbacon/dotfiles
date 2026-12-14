# PRD v1.11 change requests

| | |
| --- | --- |
| **Applies to** | `docs/prd.md` v1.10 |
| **Status** | All CRs approved by PO. **All merged into PRD v1.11 on 2026-12-13.** This file is now a historical record. |

---

## CR-36 — A key stored with another type warns and is left alone

- **Sections:** §8.5, the "Line counts" rule and the compact form's STATUS and Result rows; §12, the row "Apple changes or retires defaults keys between releases"
- **Proposed text (§8.5, "Line counts"):** replace "Every managed item emits exactly **one** line: `OK` if already correct, `CHANGED` if applied and the read-back confirms it, `DIFF` in check mode, or `FAIL`." with "Every managed item emits exactly **one** line: `OK` if already correct, `CHANGED` if applied and the read-back confirms it, `DIFF` in check mode, or `FAIL`. A macOS setting may emit `WARN` instead (compact form below)."
- **Proposed text (§8.5 compact form, STATUS row):** append "`WARN` if a key that exists is stored with another type than its line declares, so no key of that setting is written, in check mode too."
- **Proposed text (§8.5 compact form, Result row):** replace "or `read-back: <value>` (on FAIL)" with "`read-back: <value>` (on FAIL), or `kept: stored as <type>, declared <type>` and what to do (on WARN)".
- **Proposed text (§12, Mitigation):** after "fixes its line (FR-10.2, NFR-4).", insert "A key whose stored type differs from its line's type prints a `WARN` and is left alone, so neither a mistake in the line nor a type Apple changed overwrites a setting that works."
- **Reason:** Issue 116. ADR-0013 §3 overwrote a key stored with another type. A wrong type in `macos/defaults.conf` could then break a setting that works, and the run would still print `CHANGED`. The stakeholder chose a warning and an unchanged key (ADR-0015). `WARN` has no counter, so a warned setting meets neither `CHANGED` nor `OK`, and M4 is not met until its line is fixed.
- **Status:** Approved by PO, 2026-12-13 · Merged in PRD v1.11

---

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-13 | CR-36 drafted (sprint 9, issue 116). |
| 1.0 | 2026-12-13 | CR-36 approved by PO and merged into PRD v1.11. |
