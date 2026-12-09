# PRD v1.8 change requests

| | |
| --- | --- |
| **Applies to** | `docs/prd.md` v1.7 |
| **Status** | All CRs approved by PO. **All merged into PRD v1.8 on 2026-12-09.** This file is now a historical record. |

---

## CR-29 — The GitHub CLI joins the run, and its token joins the Keychain

- **Sections:** §8.1, FR-3.5
- **Proposed text (§8.1, new row after `git`):** `| gh | CLI | Used by the run to log in to GitHub and register the SSH key (FR-9.2, FR-9.3) |`
- **Proposed text (FR-3.5):** "`.env` never holds secrets. Two secrets exist in v1, both in the macOS Keychain: the SSH key passphrase (FR-9.5) and the GitHub CLI's login token (FR-9.2)."
- **Reason:** Sprint 7, D1. The run logs in and registers the key with `gh`, and gh keeps its login token in the Keychain. That makes FR-3.5's "the only secret in v1" false. The wording follows issue 80, decision 2: the token comes from a login the run starts, so "the only secret the program creates" would also be false.
- **Status:** Approved by PO, 2026-12-09 · Merged in PRD v1.8

## CR-30 — The identity tools' prompts and gh's login output pass through

- **Section:** FR-15.4
- **Proposed text (append to FR-15.4):** "Exception: the passphrase prompts of `ssh-keygen` and `ssh-add`, and the output of `gh auth login` and `gh auth refresh`, pass through unmodified between the `identity` module's start and finish headers. Each manual stop is reported as one item after it returns."
- **Reason:** Sprint 7, D2. `ssh-keygen` and `ssh-add` ask for the passphrase on the terminal, and gh prints a one-time code the user must read. Issue 80, decision 2 adds two things:
  - `gh auth refresh`, because a login without the key scopes is refreshed through the browser, which is a stop too;
  - "each manual stop", because the key's three typings are one stop (spike S-8).
- **Status:** Approved by PO, 2026-12-09 · Merged in PRD v1.8

## CR-31 — `.zprofile` loads the Keychain's SSH keys at login

- **Section:** §8.3, the zsh row
- **Proposed text (Required active content):** "mise activation, starship init, zoxide init, antidote plugin loading (FR-7.3, FR-8.1); in `.zprofile`, loading into the agent the SSH keys whose passphrases are in the Keychain (FR-9.5)"
- **Reason:** Spike S-8. macOS does not load Keychain passphrases into the agent at login, and git's signing never reads the Keychain. Without this line, a commit after a logout asks for the passphrase, and FR-9.5's "never requested again" fails. FR-8.6 allows only the content §8.3 requires, so the line needs this row. Issue 80, decision 1.
- **Status:** Approved by PO, 2026-12-09 · Merged in PRD v1.8

---

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-09 | CR-29 to CR-31 drafted (sprint 7, D1 and D2; issue 80, decisions 1 and 2). |
| 1.0 | 2026-12-09 | All CRs approved by PO and merged into PRD v1.8. |
