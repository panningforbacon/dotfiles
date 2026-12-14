# PRD v1.10 change requests

| | |
| --- | --- |
| **Applies to** | `docs/prd.md` v1.9 |
| **Status** | All CRs approved by PO. **All merged into PRD v1.10 on 2026-12-13.** This file is now a historical record. |

---

## CR-33 — The run's line is the acceptance test for a setting

- **Sections:** FR-10.2; §8.4 introduction
- **Proposed text (FR-10.2):** replace "**FR-10.2 (MUST)** A setting is \"done\" only when its **effect** has been verified on each supported macOS version (M4). A successful write alone does not count." with "**FR-10.2 (MUST)** A setting is done when its line in the run reports `CHANGED` with `verified`, or `OK`, on the verified-tier macOS version (§8.5, M4). The stakeholder judges its effect in daily use. A setting found to have no effect is fixed in `macos/defaults.conf` or removed (NFR-4)."
- **Proposed text (§8.4 introduction):** replace "Every row requires effect verification (FR-10.2)." with "Each row is accepted by its line in the run (FR-10.2)."
- **Reason:** PO decision, 2026-12-13. Spike S-9 (#108) was closed unrun. No check can show beforehand that macOS reads a key, and a read-back proves only the write, which the engine already verifies (ADR-0013 §3). The stakeholder sees each setting's effect in daily use, and a fix is a one-line edit to the manifest.
- **Status:** Approved by PO, 2026-12-13 · Merged in PRD v1.10

## CR-34 — M4 measures convergence of settings

- **Sections:** §3, M4; §15 DoD, the M4 item; §11, D3
- **Proposed text (§3, M4 row):**

  | ID | Metric | Target | How measured |
  | --- | --- | --- | --- |
  | M4 | Settings converge | Every §8.4 intent's line reads `CHANGED` with `verified`, or `OK`, on the verified-tier macOS version (NFR-5). | Run output on the stakeholder's Mac (§8.5). |

- **Proposed text (§15 DoD):** replace "M4: each §8.4 setting verified effective on the verified-tier version, with evidence recorded. Ineffective settings are fixed or explicitly dropped with stakeholder approval." with "M4: every §8.4 intent converges on the verified-tier version (FR-10.2). A setting found without effect in use is fixed or removed."
- **Proposed text (§11, D3):** replace "Resolved v1.4, amended v1.5: the stakeholder's single Mac. Not wipeable during development. No virtual machines. M4 evidence comes from the verified-tier version (NFR-5)." with "Resolved v1.4, amended v1.5 and v1.10: the stakeholder's single Mac. Not wipeable during development. No virtual machines. M4 is measured on the verified-tier version (NFR-5)."
- **Reason:** Follows CR-33. The per-setting evidence record (`docs/m4-evidence.md`, sprint 8 D4) is retired. The ID M4 is kept, so NFR-5, the release plan's E9 row and ADR-0013 still refer to a defined metric. NFR-5 needs no change: a version enters the verified tier once every intent converges on it.
- **Status:** Approved by PO, 2026-12-13 · Merged in PRD v1.10

## CR-35 — The key-change risk names its current mitigation

- **Section:** §12, the row "Apple changes or retires defaults keys between releases"
- **Proposed text (Impact):** replace "Settings silently do nothing (M4)" with "A setting converges but has no effect."
- **Proposed text (Mitigation):** replace "Intent-based requirements (FR-10.1); per-version verification; the supported-version gate (NFR-5)" with "Intent-based requirements (FR-10.1). The stakeholder notices a setting without effect in daily use and fixes its line (FR-10.2, NFR-4). A mechanism for per-machine (`-currentHost`) keys is added when a setting first needs one. The supported-version gate (NFR-5)."
- **Reason:** The old mitigation, per-version verification, was the evidence record that CR-34 retires. The impact no longer cites M4, because M4 now measures convergence, which a setting without effect still meets.
- **Status:** Approved by PO, 2026-12-13 · Merged in PRD v1.10

---

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-13 | CR-33 to CR-35 drafted (spike S-9 closed unrun; sprint 9, D2 and D4 revised; issue 109). |
| 1.0 | 2026-12-13 | CR-33 to CR-35 approved by PO and merged into PRD v1.10. |