# PRD v1.6 change requests

| | |
| --- | --- |
| **Applies to** | `docs/prd.md` v1.5 |
| **Status** | All CRs approved by PO. **All merged into PRD v1.6 on 2026-12-06.** This file is now a historical record. |

---

## CR-24 — Hostnames are derived from the computer name

- **Section:** FR-3.3
- **Proposed text:** "Apply the computer name to all of the machine's name identifiers. The computer name is used as written. The local hostname and the hostname are derived from it: spaces become hyphens, every other character outside ASCII letters, digits and hyphens is dropped, and leading and trailing hyphens are dropped. A name that derives to an empty hostname is refused at the prompt."
- **Reason:** macOS accepts any text as the computer name, but the local hostname accepts only ASCII letters, digits and hyphens. A name such as `Bacon's MacBook Air` cannot be applied as written to all three identifiers (sprint 3, D2). The rule matches what System Settings does. The length limit and repeated hyphens are tested on the Mac by the rename story.
- **Status:** Approved by PO, 2026-12-06 · Merged in PRD v1.6

## CR-25 — `GIT_AUTHOR_EMAIL` has no default

- **Section:** FR-3.1, the `GIT_AUTHOR_EMAIL` key
- **Proposed text:** "`GIT_AUTHOR_EMAIL`, which must be a GitHub no-reply address (`ID+USERNAME@users.noreply.github.com`, FR-9.4, NFR-3)."
- **Reason:** The no-reply address contains the GitHub account ID, which the program cannot know before the GitHub login (FR-9.2), five stages after the inputs prompt (sprint 3, D3).
- **Status:** Approved by PO, 2026-12-06 · Merged in PRD v1.6

## CR-26 — FR-9.4 takes the email from FR-3

- **Section:** FR-9.4, the second bullet
- **Proposed text:** "the author email from FR-3 (`GIT_AUTHOR_EMAIL`, a GitHub no-reply address);"
- **Reason:** FR-9.4 also said the email defaults to the no-reply address. The default is impossible for the reason given in CR-25. Found while reviewing sprint 3, issue 1.
- **Status:** Approved by PO, 2026-12-06 · Merged in PRD v1.6

---

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-06 | CR-24 to CR-26 drafted and approved (sprint 3 planning, decisions D2 and D3; issue 1 review). |
| 1.0 | 2026-12-06 | All CRs merged into PRD v1.6. |
