# PRD v1.9 change requests

| | |
| --- | --- |
| **Applies to** | `docs/prd.md` v1.8 |
| **Status** | All CRs approved by PO. **All merged into PRD v1.9 on 2026-12-11.** This file is now a historical record. |

---

## CR-32 — The three ⚠ Finder rows take the keys §8.4 names as common

- **Section:** §8.4
- **Proposed text (§8.4 introduction):** replace "\"⚠\" marks settings suspected to be ineffective on current macOS or written to an uncommon key. These are *suspicions to verify, not verdicts*. Every row requires effect verification (FR-10.2)." with "Every row requires effect verification (FR-10.2)."
- **Proposed text (§8.4 rows):**
  - *Show all file extensions:* `` `NSGlobalDomain` `AppleShowAllExtensions` ``, flag cleared.
  - *Full path in window title:* `` `com.apple.finder` `_FXShowPosixPathInTitle` ``, flag cleared.
  - *Folders first when sorting:* `` `com.apple.finder` `_FXSortFoldersFirst` ``, flag cleared.
- **Reason:** Spike S-7 (sprint 8, D1 revised). Each ⚠ flag already named the common key, and S-7 takes it. FR-10.1 lets the domain and key change to whatever achieves the intent, and FR-10.2 still requires M4 evidence of effect, which issue 8 records in `docs/m4-evidence.md`. No ⚠ row remains, so the sentence that defines ⚠ goes too.
- **Status:** Approved by PO, 2026-12-11 · Merged in PRD v1.9

---

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-11 | CR-32 drafted (spike S-7; sprint 8, issue 92). |
| 1.0 | 2026-12-11 | CR-32 approved by PO and merged into PRD v1.9. |
