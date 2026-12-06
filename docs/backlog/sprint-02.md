# Sprint 2 backlog — Admin rights and the security baseline

| | |
| --- | --- |
| **Status** | Draft 0.3 — for PO review. Not ready until decisions D1 to D3 below are made. D4 is decided. |
| **Milestone** | `Sprint 2 — Admin rights and the security baseline` |
| **Goal** | Our code asks for the admin password once; the firewall is on; FileVault is reported. |
| **How to use this file** | Create the milestone and issues by hand, as described in `docs/backlog/sprint-01.md`. New label needed: `epic/security`. |

## Decisions needed before the sprint starts

| ID | Question | Recommendation | Owner |
| --- | --- | --- | --- |
| D1 | FR-2.3 says "no second password prompt". Spike S-2 showed Homebrew prompts again for a `pkg` cask. No change request covers this: ADR-0008 cites CR-19, but CR-19 is the phrasing rule for checks. | Approve CR-20 (issue 1). | PO |
| D2 | Preflight asks for the password on every run (ADR-0008). M3 demands a second run with 0 manual stops. A password prompt is a manual stop (M2 definition). Both cannot hold. | Approve CR-21 (issue 1): M3 excludes the admin password prompt. The alternative is asking only when an apply first needs root, which reverses ADR-0008 and needs a new ADR. | PO, tech lead |
| D3 | DEC-9 said the Mac is on macOS 27 before sprint 1. It is on 26 and stays there for now. | Record DEC-37 (issue 1) with a named upgrade point. Proposed: before sprint 8, because M4 evidence must come from the verified tier. | PO |
| D4 | CR-22 changes `log_start`'s signature, which ADR-0009 fixes. Working agreements §6 allowed editing an accepted ADR only to record a pending decision. The CR-20 reference fix in ADR-0008 hit the same rule. | **Decided 2026-12-06.** §6 amended in working agreements v1.3: an accepted ADR may be edited to follow an approved CR that leaves its decision standing, or to correct an error, with a changelog row. ADR-0009 (CR-22) and ADR-0008 (CR-20 reference) are edited under that rule. | Tech lead |

## Consequences of developing on macOS 26

- Every run prints the preflight `WARN` for the tolerated tier (CR-1). That is expected output, not a defect.
- Fixtures captured this sprint are macOS 26 output. Their file names carry the version.
- Everything verified live in sprints 2 to 7 is verified on the tolerated tier only. It is re-verified after the upgrade (DEC-37).

## Suggested order

1 → 2 → 3 → 4 → 5. Issue 2 needs CR-22 merged by issue 1. Issues 3 to 5 come after issue 2, so their tests are written against the new start header. Issue 4 depends on issue 3 (the firewall apply needs root). Issue 5 depends only on the module file that issue 4 creates.

## Issues

### Issue 1: Merge PRD v1.5 and record the spike S-2 decisions
- **Labels:** type/chore, epic/release
- **Milestone:** Sprint 2 — Admin rights and the security baseline

**Why.** Sprint 2's stories trace to FR-2.3 and M3, and both are wrong as written (D1, D2). The docs also still say the Mac is on macOS 27 (D3).

**Proposed text, CR-20 (FR-2.3).** "Request the admin password once, in preflight. The program never asks for it again itself. Homebrew may ask once more for each package whose installer needs root."
*Reason:* spike S-2; Homebrew resets the sudo ticket by design.

**Proposed text, CR-21 (§3, M3 target).** "Second consecutive run makes 0 changes other than upstream releases, and has 0 manual stops other than the admin password prompt (FR-2.3)."
*Reason:* ADR-0008 asks for the password in preflight on every run.

**Proposed text, CR-22 (§8.5).**
- Status vocabulary, "Module start" row: phrasing rule `start`; example message `start`.
- Illustrative excerpt: both start lines read `start`. This also removes the `start — 7 settings` line, which contradicted the rule.

*Reason:* PO decision. The item count adds nothing: the finish header carries the counts that matter. Dropping it also fixes the current output `start — 1 items`.

**Proposed text, DEC-37 (architecture §11).** "The Mac stays on macOS 26 through sprint 7 and is upgraded to 27 before sprint 8. Supersedes DEC-9. Fixtures and live checks from sprints 2 to 7 are repeated on 27 after the upgrade." By PO.

**Tasks**
- Add CR-20, CR-21 and CR-22 to `docs/prd-v1.5-change-requests.md`; PO approves or rejects each.
- Commit `docs/working-agreements.md` v1.3 (D4, already written).
- `docs/adr/0009-…` and `docs/architecture.md` §7: `log_start <module>`, with no item count (CR-22).
- Merge CR-19 and the approved CRs into `docs/prd.md` as v1.5, in one commit, with a changelog row (working agreements §6).
- `docs/adr/0008-…`: correct the reference "(CR-19)" to "(CR-20)", with a changelog row.
- `docs/architecture.md`: §4 expected manual stops become six; §4 or §9 states the rule that every stage needing root runs before the first non-fast-path `brew` command; §9 no longer says the ticket lasts the whole run; §11 gains DEC-37 and marks DEC-9 superseded.
- `docs/release-plan.md`: replace the macOS 27 prerequisite line with DEC-37; add the upgrade and the repeat verification to sprint 8's candidate stories.
- Upload the changed `docs/` files to the Project.

**Acceptance criteria**
- [ ] `docs/prd.md` is v1.5, and every approved CR in the v1.5 file is marked merged.
- [ ] No document cites CR-19 for the Homebrew password prompt.
- [ ] No document says the Mac is on macOS 27.
- [ ] No document shows `log_start` with an item count or a start header with `— <n> items`.
- [ ] `scripts/check` passes.

### Issue 2: Module start header without an item count
- **Labels:** type/story, epic/engine
- **Milestone:** Sprint 2 — Admin rights and the security baseline

**Story.** As the stakeholder, I want each module's start header to say only that it started, so that the header carries no number I have to ignore.

**Scope.** `lib/log.zsh`, every caller of `log_start`, and the tests that assert the start line. §8.5 as amended by CR-22. Known callers: `modules/defaults.zsh`, `modules/preflight.zsh`, the stub writer in `tests/provision_spec.zsh`. Search for any other.

**Acceptance criteria**
- [ ] `log_start <module>` prints `▶` with the message `start` (§8.5, CR-22). It still sets `LOG_MODULE` and zeroes the module's counters (FR-15.5).
- [ ] A call with no module or with more than one argument prints one `FAIL` naming the correct call, counts as failed, and returns 1 (architecture §7).
- [ ] No caller passes an item count.
- [ ] Fixture tests cover the new header and the misuse cases. The test for a non-numeric item count is removed.
- [ ] The finish header is unchanged.
- [ ] Live on the Mac: `bin/provision` prints `start` with no number for every module.

### Issue 3: Admin password once, with a sudo keep-alive
- **Labels:** type/story, epic/preflight
- **Milestone:** Sprint 2 — Admin rights and the security baseline

**Story.** As the stakeholder, I want to type my password once at the start of a run, so that I can walk away while our own stages finish.

**Scope.** `lib/sudo.zsh` per ADR-0008, called from `modules/preflight.zsh` after the hardware and version checks. FR-2.3 as amended by CR-20.

**Acceptance criteria**
- [ ] A normal run prompts for the password exactly once, after the Apple Silicon and macOS checks pass (FR-2.3). On an unsupported Mac, no password is requested.
- [ ] A background loop refreshes the ticket about every 60 seconds and ends when the main process ends: normal exit, `FAIL` exit and Ctrl-C (ADR-0008). After each, no keep-alive process remains.
- [ ] A wrong password or a non-admin account produces one `FAIL` with a remedy, handled like the other preflight refusals (architecture §3 and §6); no later stage runs.
- [ ] With `--check`, no password is requested and no keep-alive starts (ADR-0008). Preflight prints one `NOTE` saying so.
- [ ] The password never passes through our code or our output (FR-15.8).
- [ ] The `sudo` command path is overridable for tests. Fixture tests with a stub `sudo` cover: ticket granted, ticket refused, check mode, and loop shutdown.
- [ ] Live on the Mac: the run shows one prompt; a second run within the ticket's lifetime shows none.

**Not in scope.** Keeping the ticket alive across `brew` (impossible, spike S-2). Proof that the loop outlasts the ticket's expiry is in spike S-2, not repeated here.

### Issue 4: Security stage — the firewall is on
- **Labels:** type/story, epic/security
- **Milestone:** Sprint 2 — Admin rights and the security baseline

**Story.** As the stakeholder, I want the application firewall turned on when it is off, so that a fresh Mac meets my security baseline without a trip to System Settings.

**Scope.** New `modules/security.zsh` with `mod_security_run`, added to the stage array between `preflight` and `defaults`. One converge item (FR-5.2).

**First task.** On the Mac, confirm which command reads the firewall state and that it works without root. Capture its output to `tests/fixtures/`. If reading needs root, stop and report: ADR-0008's "unknown" result has no status in §8.5.

**Acceptance criteria**
- [ ] Firewall off → one `CHANGED` line, after the read-back confirms it is on (FR-5.2, CR-18).
- [ ] Firewall on → one `OK` line; apply is not called (FR-14.1).
- [ ] A stricter state, such as "block all incoming", counts as on and is left alone (FR-14.2).
- [ ] With `--check` and the firewall off → one `DIFF` line, no password prompt, no change (CR-5).
- [ ] The apply command runs through `sudo` and uses the ticket from issue 3 without prompting.
- [ ] The state parser is a pure function, fixture-tested with on, off, stricter and unrecognized output (ADR-0004). Fixtures not captured on the Mac are labelled as constructed.
- [ ] Unrecognized output → one `FAIL` quoting it, with a remedy (FR-15.1).
- [ ] The second consecutive run makes zero changes (M3).

**Live test note.** If the firewall is already on, the Mac only ever shows `OK`. Seeing `DIFF` and `CHANGED` live means turning the firewall off by hand first. That is the tech lead's choice; otherwise those paths rest on fixture tests.

### Issue 5: Security stage — FileVault is reported
- **Labels:** type/story, epic/security
- **Milestone:** Sprint 2 — Admin rights and the security baseline

**Story.** As the stakeholder, I want a warning when the disk is not encrypted, so that I never carry an unencrypted Mac without knowing it.

**Scope.** A check in `modules/security.zsh` (FR-5.1). It is not a managed item: there is no apply, so it does not go through `converge`. Phrasing follows CR-19.

**First task.** As in issue 4: confirm the read command works without root, and capture its output.

**Acceptance criteria**
- [ ] FileVault on → one `OK` line in CR-19's form, `<value> — <verdict>`.
- [ ] FileVault off, or any state not recognized as on → one `WARN` line naming the state and where to turn FileVault on (FR-5.1).
- [ ] The program never enables FileVault (FR-5.1).
- [ ] The `WARN` does not stop the run and does not change the exit code (architecture §3).
- [ ] `--check` prints the same line as a normal run.
- [ ] The state parser is a pure function, fixture-tested with on, off and in-progress output (ADR-0004). Fixtures not captured on the Mac are labelled as constructed.

## Sprint review: what the PO runs

1. `bin/provision --check`: no password prompt; the macOS 26 `WARN`; firewall and FileVault lines.
2. `bin/provision`: one password prompt; the security stage between preflight and settings.
3. `bin/provision` again: zero changes.

## Suggested follow-ups, not in this sprint

- Sprint 8: check whether any §8.4 setting needs root. If one does, it prompts again, because the settings stage runs after `brew`.
- Sprint 4: the `brew` stage needs a live ticket for the Homebrew installer, so no root-free stage may be moved ahead of it carelessly.

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-10-04 | First draft. |
| 0.2 | 2026-12-06 | CR-22: the module start header drops its item count. New issue 2 carries the code change; former issues 2 to 4 become 3 to 5. Decision D4 added. |
| 0.3 | 2026-12-06 | D4 decided: working agreements v1.3 amends §6. |