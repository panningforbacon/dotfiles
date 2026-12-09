# Leftovers backlog — sprints 2 to 5

| | |
| --- | --- |
| **Status** | 1.0, accepted by PO 2026-12-08 |
| **Milestone** | `Leftovers — sprints 2 to 5` |
| **Goal** | Every follow-up suggested in sprints 2 to 5 is either filed or closed with a recorded reason, before sprint 6 starts. |
| **How to use this file** | The milestone and its issues were created by hand on GitHub. GitHub is the source of truth for the issues; this file records the decisions, including the items closed without an issue, which GitHub does not show. |

## Background

Sprint 4 deferred the sprint 3 leftovers, and sprint 5 (D4) moved every leftover from sprints 2 to 5 into one block after sprint 5. The follow-ups came from "Not in this issue" sections of development sessions. None had become an issue.

Before this block, issue #62 merged PRD v1.7 and corrected the docs that contradicted CR-27, CR-28 and ADR-0011.

## Decisions

All decided 2026-12-08.

| ID | Question | Decision | Owner |
| --- | --- | --- | --- |
| D1 | Where does the remaining work go? | **A.** This milestone, which closes before sprint 6 starts. No sprint 3 leftovers could be found in the repo or in past sessions, so none are carried. | PO |
| D2 | Homebrew quits a running app before upgrading its cask (issue 47). Keep that default? | **A.** Keep Homebrew's default (ADR-0005). The Brewfile header tells the user to close apps before a run; the sprint 10 README repeats it. Rejected: `HOMEBREW_NO_UPGRADE_QUIT_CASKS`, which changes ADR-0005's decision and needs a new ADR. | PO |
| D3 | Print a `NOTE` before the Brewfile check, since `brew bundle check` may update Homebrew first (issue 47)? | **B.** Closed. No pause was seen in the issue 47 live run, and a line on every run breaks §8.5's quiet converged run. Reopen if a pause is seen. | PO |
| D4 | An unreadable module is reported as "is missing" (issue 48). | **A.** Separate checks and messages for a missing and an unreadable module (FR-15.1). Filed. | Tech lead |
| D5 | Blanks at the edges of `.env` values are kept (ADR-0010), so a value macOS trims would never read back (issue 37). | **C.** Closed. The prompt trims typed answers, so only a hand edit can cause it, and the resulting `FAIL` names the key. Either fix would change ADR-0010's decision and need a new ADR. | PO |
| D6 | Two inputs tests print "no such file" while passing (issue 38). | **A.** A test-only chore. Filed as #66, then closed as not planned: no message on `main` in the Mac's full `scripts/check` run at a terminal, or in the container. | Tech lead |

## Closed without an issue

| Item | Source | Reason |
| --- | --- | --- |
| Correct the Homebrew version in the sprint 4 backlog | Issue 47 | Correct when written: `brew --version` printed 7.0.2 at sprint 4 planning. Homebrew has since updated itself (7.0.20 on 2026-12-08). |
| `mise --version` prints a hint to switch installs | Issue 55 | Nothing parses that output. The runtimes module calls only `mise install` and `mise upgrade`. |
| Logout notices must come before the Brewfile pointer | Issue 48 | FR-15.3 in PRD v1.7 sets the order. The sprint 9 story traces to it. |
| `NOTE` before the Brewfile check | Issue 47 | D3. |
| Blanks at the edges of `.env` values | Issues 37, 38 | D5. |

## Suggested order

B → C → A, smallest risk first. None depends on another.

## Issues

### Issue A: Brewfile header — Homebrew quits apps it upgrades
- **Labels:** type/chore, epic/packages
- **Milestone:** Leftovers — sprints 2 to 5

**Why.** Homebrew quits a running app before upgrading its cask, so a run can close Chrome or Office while they are in use. The run keeps Homebrew's default (ADR-0005; D2). The Brewfile header is where the user reads what to do around a run (FR-13.1).

**Scope.** The `Brewfile` header comment and `tests/brewfile_spec.zsh`. No code changes.

**Tasks**
- Confirm against Homebrew 7.0.20's source that `brew bundle` quits a running app when it upgrades its cask. If it does not, stop and close this issue as not planned.
- Add one sentence to the header: Homebrew quits an app it upgrades, so close your apps before a run.
- Add a phrase from that sentence to the spec's `HEADER` list, so the note cannot be lost.

**Acceptance criteria**
- [ ] The header states that Homebrew quits apps it upgrades, and how to avoid it (FR-13.1, ADR-0005).
- [ ] `tests/brewfile_spec.zsh` fails when that sentence is removed.
- [ ] `scripts/check` passes.
- [ ] Live: `bin/provision --check` and `bin/provision` output is unchanged; `brew bundle` ignores comments.

### Issue B: Report an unreadable module separately from a missing one
- **Labels:** type/story, epic/engine
- **Milestone:** Leftovers — sprints 2 to 5

**Story.** As the stakeholder, I want a module that cannot be read reported as unreadable, not missing, so that the fix the run suggests is the right one.

**Scope.** `_provision_load_modules` in `bin/provision` and `tests/provision_spec.zsh`. FR-15.1; D4.

**Acceptance criteria**
- [ ] A module file that does not exist: one `FAIL` with today's wording, "is missing — restore it (git status shows what changed), then re-run" (FR-15.1).
- [ ] A module file that exists but cannot be read: one `FAIL` saying it cannot be read, with a remedy that names checking its permissions (FR-15.1).
- [ ] Both fail before any stage runs, print the summary, exit 1, and print no Brewfile pointer.
- [ ] Fixture tests cover both cases; the existing missing-module test still passes unchanged.
- [ ] Live: with `chmod a-r modules/defaults.zsh`, `bin/provision --check` shows the unreadable `FAIL` and exits 1. `chmod a+r modules/defaults.zsh` restores it, and `git status` is then clean.
- [ ] The usual live sequence: `--check`, a run, and a second run with zero changes (M3).

### Issue C: Silence the "no such file" messages in the inputs tests
- **Labels:** type/chore, epic/inputs
- **Milestone:** Leftovers — sprints 2 to 5

**Why.** Two existing tests in `tests/inputs_spec.zsh` print "no such file" messages while passing. Noise in `scripts/check` trains the reader to skip its output (working agreements §1). D6.

**Scope.** `tests/inputs_spec.zsh` only. Each affected fixture is read inside a helper function, as the newer tests in the file do.

**Acceptance criteria**
- [ ] `scripts/check` prints no "no such file" message.
- [ ] The example count is unchanged, and no expectation is weakened or removed (ADR-0004).
- [ ] Only `tests/inputs_spec.zsh` changes; `git diff --stat` lists one file.
- [ ] `scripts/check` passes.

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 1.0 | 2026-12-08 | Decisions D1 to D6; three issues filed; five items closed with reasons. |
| 1.1 | 2026-12-08 | #66 (issue C) closed as not reproducible; D6 records the evidence. |