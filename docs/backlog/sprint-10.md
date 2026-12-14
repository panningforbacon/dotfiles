# Sprint 10 backlog — Release

| | |
| --- | --- |
| **Status** | Draft 0.4. D1 to D6 decided by PO and tech lead, 2026-12-13. |
| **Milestone** | `Sprint 10 — Release` |
| **Goal** | The DoD is met: the Mac, wiped, is provisioned from the README's command within the stop budget, a second and a third run change nothing, and the results are recorded in the repo (PRD §15, M2, M3, CR-4). (Release plan goal, with the DoD's evidence named.) |
| **How to use this file** | Create the milestone and issues by hand, as described in `docs/backlog/sprint-01.md`. No new label: `epic/release` and `epic/engine` exist. |

## Decisions

All six decided 2026-12-13: D1 A, D2 C, D3 A, D4 A, D5 A, D6 A. D6 was raised by D2's decision.

| ID | Question | Decision | Owner |
| --- | --- | --- | --- |
| D1 | Sprint 9 suggested a leftovers block before sprint 10, as after sprint 5. Three items are open: check mode has no "blocked" outcome, so an obstruction reads as `DIFF` where a real run would `FAIL` (sprint 1 issue 7, sprint 6 follow-up; `tests/defaults_spec.zsh` names a follow-up ADR that does not exist); `wait_for_user` in `lib/prompt.zsh` is unused, yet architecture §6 lists it (sprint 7 follow-up); ADR-0004's Consequences still say "M4 evidence exists for macOS 27 only. The repo lists unverified settings explicitly (CR-2)", which CR-34 retired. | **A, decided.** One chore, first in this sprint (issue 117). Remove `wait_for_user` and its tests, and drop it from architecture §6. Record the missing "blocked" outcome in architecture §6 as a known gap of v1 check mode, and make the spec comment point there instead of to an ADR. Correct ADR-0004 under working agreements §6 (follows CR-34). Rejected: B, a leftovers milestone that builds the "blocked" outcome, which changes every module and needs an ADR right before the only fresh-run test, for a wording gap in a SHOULD feature (FR-16.1); C, carry all three past v1, which leaves a public doc that contradicts the PRD (NFR-6). | Tech lead |
| D2 | How is the history audited (NFR-3)? Some identifiers are private values the developer must never see: the account short name, a real name, a personal email, a hostname. History is a real risk: before sprint 7, `~/.gitconfig` on the Mac set `user.name` and `user.email` (ADR-0012, Context), so early commits may carry a personal address. | **C, decided.** GitHub secret scanning alone. It runs free on public repositories and covers the whole history on every branch. Issue 118 reads its alerts. It finds secrets only, not personal identifiers, so D6 decides the identifier half. Rejected: A, gitleaks in the container plus a private-value scan on the Mac; B, gitleaks installed on the Mac. | Tech lead |
| D3 | What happens if the audit finds something in history? Removing it means rewriting history with `git filter-repo` and force-pushing `main`, which breaks working agreements §2 ("nothing is committed to it directly") and changes every later commit's SHA, so issue and PR links to commits stop resolving. | **A, decided.** Agree the rule now and decide each finding in the audit session. A live secret is revoked at once, whatever else is decided. A personal identifier in history is removed by one rewrite, done in issue 118, before the README and the wipe, recorded as a one-time exception to §2 in the issue. A finding only in the current tree is fixed forward in a normal PR. Rejected: B, accept identifiers in history, which fails NFR-3 and the DoD; C, decide only after a finding, which can stall the sprint on a decision this table can make now. | PO |
| D4 | The DoD requires M2 and M3 "measured and met; results recorded in the repo". No document says where. CR-34 retired the per-setting evidence file, so there is no precedent. | **A, decided.** New `docs/release-v1.md`. Issue 120 writes its first part: the PRD §15 checklist, each MUST requirement with the issue or spec that proves it. Issue 121 adds the wipe: date, macOS version, each manual stop in the order it came, the stop count against M2, and the summary lines of runs 2 and 3 for M3. Rejected: B, comments on the wipe issue, which are not in the repo; C, rows in `docs/release-plan.md`, which mixes the plan with its evidence. | PO |
| D5 | The DoD names no release marker. A reader of a public portfolio repo (NFR-6) looks for one. | **A, decided.** After issue 121 merges, the tech lead tags that squash commit `v1.0.0` and publishes a GitHub release that links `docs/release-v1.md`. Rejected: B, no tag, which leaves "v1" undefined in git. | PO |
| D6 | GitHub secret scanning (D2) finds secrets, not personal identifiers. NFR-3 and the DoD also forbid personal identifiers other than the GitHub username in the repo and its history. Without a check, the DoD box for NFR-3 cannot be ticked. The known risk is commit metadata: before sprint 7, `~/.gitconfig` set `user.name` and `user.email` (ADR-0012, Context). | **A, decided.** The stakeholder runs one command on the Mac, `git log --all --format='%an <%ae>%n%cn <%ce>' \| sort -u`, and confirms that every line shows the GitHub username or a no-reply address. A personal value found there follows D3. No tool installed, no value shared. Rejected: B, leave identifiers unchecked and tick the box anyway, which records a check that never ran; C, a CR that narrows the DoD's NFR-3 item to secrets, which weakens a requirement the public repo depends on. | PO |

## Before the sprint starts

- The sprint 9 review confirmed that every §8.4 intent converged on macOS 27 (PO, 2026-12-13). The NFR-5 follow-up from the sprint 9 backlog is closed: 27 is the verified tier, as preflight says.
- Issue 117 adds this sprint's two extra issues to `docs/release-plan.md`, as a diff the PO approves in that session (working agreements §6: the PO owns the order of work).

## Suggested order

117 → 118 → 119 → 120 → 121.

- Issue 117 clears the open leftovers, so the README describes the code as released.
- Issue 118 comes early because a history rewrite (D3) changes every SHA; doing it before more PRs merge keeps the damage small.
- Issue 119 is the README that FR-1.1's acceptance pastes from, so it precedes the wipe.
- Issue 120 finds any DoD gap while the Mac is still the development machine. A gap found after the wipe costs a second wipe.
- Issue 121 is last because it is the only fresh-install evidence and it costs the stakeholder a machine rebuild (release plan, risk-driven ordering).

## Issues

### Issue 125: Sprint 10 docs, unused `wait_for_user`, and the check-mode gap
- **Labels:** type/chore, epic/engine
- **Milestone:** Sprint 10 — Release

**Why.** D1. The release must not ship unused code or a doc that contradicts the PRD (NFR-6).

**Tasks**
- Commit `docs/backlog/sprint-10.md` with the decisions as taken.
- `docs/release-plan.md`: sprint 10's candidate stories gain the leftovers chore (D1) and the DoD walk with the pre-wipe checks (issue 120); a changelog row. Delivered as a diff for the PO to approve.
- `lib/prompt.zsh`: remove `wait_for_user`, its header note and call-tree entry; remove its tests.
- `docs/architecture.md`: §6 drops `wait_for_user` from the manual-stop helpers, and states the known gap: in check mode an obstruction a real run would refuse is reported as `DIFF`. A changelog row.
- `tests/defaults_spec.zsh`: the known-gap comment points to architecture §6, not to a follow-up ADR. Comment only (architecture §12.7).
- `docs/adr/0004-test-environment-and-strategy.md`: the M4 consequence follows CR-34, with a changelog row (working agreements §6, an approved CR that leaves the decision standing).
- Upload the changed files to the Project.

**Acceptance criteria**
- [ ] No file in the repo names `wait_for_user`, apart from changelogs.
- [ ] No document requires per-setting M4 evidence or lists unverified settings.
- [ ] `git diff` of `tests/defaults_spec.zsh` changes comment lines only.
- [ ] Live on the Mac: the three-run sequence passes unchanged (ADR-0004).
- [ ] `scripts/check` passes.

### Issue 126: History audit for secrets and personal identifiers
- **Labels:** type/chore, epic/release
- **Milestone:** Sprint 10 — Release

**Why.** NFR-3 and the DoD forbid secrets and personal identifiers other than the GitHub username anywhere in the repo or its history. Early commits may carry a personal email (D6).

**Tasks**
- On GitHub, **Settings → Code security**: confirm secret scanning is on (D2). Optionally turn on push protection, so a later push with a secret is refused.
- **Security → Secret scanning**: read every alert, open and closed.
- Identifiers (D6): on the Mac, run `git log --all --format='%an <%ae>%n%cn <%ce>' | sort -u` in the checkout after `git fetch --all`. Every line shows the GitHub username or a no-reply address, such as `ID+USERNAME@users.noreply.github.com` or `noreply@github.com` for commits GitHub makes. Report the line count and any line that fails, without its value.
- Classify each finding: secret, personal identifier, or false positive with the reason.
- Apply D3 to each real finding. A rewrite follows the procedure agreed in the issue: back up a mirror clone, `git filter-repo`, force-push, re-clone the Mac's checkout, and record the old and new SHA of `main` in the issue.
- Record the result as a comment on this issue: the date of the check, the alert count, counts per class.

**Acceptance criteria**
- [ ] Secret scanning is on, or it shows no open alert (D2).
- [ ] Every author and committer line shows the GitHub username or a no-reply address, or each failing line was handled under D3 (D6).
- [ ] Any secret found was revoked, and the issue says so (D3).
- [ ] No value of a finding appears in the issue, a commit message or a PR.
- [ ]Pull request refs are included, or each failing line in them was handled under D3" (decisions 2 and 4).
- [ ] No term from the search list appears in any file, path, commit message or tag in history" (decision 3).

### Issue 127: README for v1
- **Labels:** type/story, epic/release
- **Milestone:** Sprint 10 — Release

**Story.** As someone who lands on the repo, I want the README to tell me what this does, how to run it, what it will ask me, and how to change it, so that I can provision a Mac, or judge the work, without reading `docs/`.

**Scope.** `README.md` rewritten for v1: the PRD §15 README items, plus the README follow-ups from sprints 4, 6, 7 and the leftovers block. The development section stays. DoD, CR-13, NFR-6.

**Acceptance criteria**
- [ ] The "under construction" note and "This command does not work yet" are gone.
- [ ] It covers each PRD §15 README item: what the solution does; the design principles, minimum-not-mirror and idempotency; update macOS before running (CR-13); the bootstrap command; `--check` and `--upgrade`; the expected manual stops; how to add a package or a setting.
- [ ] The stops list matches architecture §4 one for one, with the budget of 12 (M2), and says each stop is announced by an `ACTION` line.
- [ ] "How to change it" covers a Brewfile entry and its setup note, a runtime version in the mise config, a dotfile under `home/`, and a `macos/defaults.conf` intent with `[logout]`, each a one-file edit (NFR-4).
- [ ] It says: close apps before a run, because Homebrew quits an app to upgrade it (leftovers D2); Homebrew may ask for the password again for an installer that needs root (CR-20); existing dotfiles are backed up with a `WARN` (FR-8.3); logout notices at the end of a run (FR-10.3); the Brewfile pointer for per-app setup (FR-13.1).
- [ ] A second Mac: the run creates a new key and registers it; the program never removes the old Mac's key from GitHub, so the user removes it there by hand (FR-14.2).
- [ ] A re-run runs the local checkout as it stands and never pulls (CR-6).
- [ ] It contains no personal identifier other than the GitHub username (NFR-3).
- [ ] Live on the Mac: every command in the README runs as written, `--check` and `--upgrade` included. The bootstrap command, pasted on the provisioned Mac, runs the existing checkout.
- [ ] `scripts/check` passes.

### Issue 128: Walk the DoD and get the Mac ready to wipe
- **Labels:** type/chore, epic/release
- **Milestone:** Sprint 10 — Release

**Why.** The wipe is the last and most expensive check. Every DoD item that does not need a fresh Mac is proved before it, and nothing on the Mac is lost to it (CR-4).

**Tasks**
- New `docs/release-v1.md` (D4): the PRD §15 checklist. For "all MUST requirements", one row per MUST FR, with the issue or spec that proves it; the rows for FR-1.1 and M2 read "release wipe, issue 121".
- A MUST with no proof becomes a new issue in this milestone, and the wipe waits for it.
- Recheck spike S-2's finding on the current Homebrew release (sprint 4 follow-up). If Homebrew no longer resets the sudo ticket, architecture §4's stop count and the README change, as a *this PR* doc diff.
- On `main`: the three-run live sequence, and `scripts/check`.
- Pre-wipe checks, recorded as ticked boxes in the issue, never with values:
  - [ ] One Time Machine backup completed after the last change on the Mac (CR-4).
  - [ ] iCloud Drive fully synced: no pending uploads in Finder (CR-4).
  - [ ] Every local branch of every repo on the Mac pushed, or knowingly dropped.
  - [ ] Files outside iCloud Drive and outside any repo copied or knowingly dropped.
  - [ ] The values for `.env` at hand: computer name, git name, no-reply email (FR-3).
  - [ ] GitHub sign-in possible from the fresh Mac: password manager on another device, second factor at hand (FR-9.2).
  - [ ] The old SSH key's registrations noted, to remove from GitHub after the wipe (FR-14.2).

**Acceptance criteria**
- [ ] `docs/release-v1.md` lists every MUST FR, each with its proof or "release wipe".
- [ ] No MUST is without proof, or each gap has its own issue in this milestone.
- [ ] The S-2 recheck's result is a comment on this issue, with the Homebrew version.
- [ ] Every pre-wipe box is ticked.
- [ ] `scripts/check` passes.

### Issue 129: The release wipe
- **Labels:** type/chore, epic/release
- **Milestone:** Sprint 10 — Release

**Why.** The development Mac is never fresh, so FR-1.1 and M2 can only be measured on a wiped one (CR-4, DEC-7). M3 is measured on the runs after it.

**Tasks**
- Erase the Mac with Erase All Content and Settings, or its macOS 27 equivalent. Complete Setup Assistant, signing in to iCloud.
- Update macOS if an update is offered, as the README says (CR-13).
- Paste the README's command into the stock Terminal app (FR-1.1). Count every manual stop as it comes, by M2's definition, and note each one: what asked, and why.
- When the run ends, run `bin/provision` twice more. Keep the summary lines of both.
- Remove the old Mac's key from GitHub by hand, as the README says.
- From the fresh Mac: add the wipe section to `docs/release-v1.md` (D4), tick the DoD items, and open the PR. Its commit shows **Verified** on GitHub (FR-9).
- After the release PR merges, check the Security tab again for new secret scanning alerts, and repeat issue 118's identifier check, so the last commits are audited too.
- After the merge: tag `v1.0.0` and publish the GitHub release (D5).

**If the run fails.** The failure is a `fix(...)` on a branch, merged as usual; the fresh Mac pulls it and re-runs, which converges (FR-14.3). The stops count toward M2 only on the first run; each bail-out that needs a re-run counts as one stop (M2). If the Mac cannot be made usable, restore from the Time Machine backup with Migration Assistant, and the wipe is repeated after the fix.

**Acceptance criteria**
- [ ] The first run started from the pasted command with no prior manual install (FR-1.1).
- [ ] Manual stops ≤ 12, each one listed in `docs/release-v1.md` (M2, NFR-2).
- [ ] The second and third runs each make 0 changes other than upstream releases and stop only for the admin password (M3).
- [ ] Every §8.4 intent's line reads `CHANGED` with `verified`, or `OK`, on the first run (M4).
- [ ] Architecture §4 and the README match the stops measured, or a *this PR* doc diff makes them match.
- [ ] No new secret scanning alert, and the identifier check passes on `main` (NFR-3).
- [ ] Every PRD §15 box in `docs/release-v1.md` is ticked.
- [ ] `scripts/check` passes on the fresh Mac.

## Sprint review: what the PO runs

The sprint review is issue 121. The PO confirms:

1. `docs/release-v1.md` on `main`: every §15 box ticked; the stop count and the M3 summary lines recorded.
2. The release PR's branch commit, made on the fresh Mac, shows **Verified** on GitHub. Check the branch commit, not the squash commit on `main` (sprint 7 review).
3. The `v1.0.0` tag and its GitHub release exist (D5).

## Suggested follow-ups, not in this sprint

- The check-mode "blocked" outcome for every module, with its ADR (D1). After v1.
- A setting that needs `-currentHost`: its ADR and issue, when a setting first needs one (sprint 9, D2).
- `gpg.ssh.allowedSignersFile` for local signature checks, and CI on macOS runners (PRD §16).

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-13 | First draft. D1 to D5 open. |
| 0.2 | 2026-12-13 | D1, D3, D4, D5 decided A; D2 decided C, so issues 2 and 5 use GitHub secret scanning. D6 added: the identifier half of NFR-3. Sprint 9 review confirmed convergence; the NFR-5 follow-up is closed. The release-plan edit moves into issue 1 as a diff. |
| 0.3 | 2026-12-13 | D6 decided A: issue 2 lists commit authors and committers on the Mac. Ready for the PO to create the milestone and issues. |
| 0.4 | 2026-12-13 | Issues numbered as on GitHub: 117 to 121. |