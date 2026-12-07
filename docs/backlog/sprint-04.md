# Sprint 4 backlog — Homebrew and the Brewfile

| | |
| --- | --- |
| **Status** | Draft 0.2 — **accepted** by PO, 2026-12-07 |
| **Milestone** | `Sprint 4 — Homebrew and the Brewfile` |
| **Goal** | Homebrew is installed and usable by the run, and the Brewfile converges. |
| **How to use this file** | Create the milestone and issues by hand, as described in `docs/backlog/sprint-01.md`. New label needed: `epic/packages`. |

## Decisions

All five decided 2026-12-07.

| ID | Question | Decision | Owner |
| --- | --- | --- | --- |
| D1 | Architecture §6 says the `brew bundle` apply passes its output through unmodified (CR-10), and FR-15.4 extends that to the Homebrew installer. `lib/converge.zsh` cannot do it: `_converge_run` captures every function's stdout and stderr with `$(...)`. | `converge` gains one option, `--passthrough`, that changes the apply step only. Apply still runs in a subshell, so it cannot leave state behind, but its output goes straight to the terminal. The `CHANGED` and `FAIL` messages use fixed wording, and the `FAIL` remedy points at the output above. Check and verify are still captured. Recorded in architecture §6 in the same PR (issue 1). No new ADR: §6 and ADR-0005 already decide that the output passes through. Rejected: the `brew` module running check, apply and verify itself, which breaks architecture §5 and puts check-mode handling in two more places; and a second helper, `converge_passthrough`, which duplicates the validation. | Tech lead |
| D2 | The release plan puts `brew shellenv` in `.zprofile` in this sprint (FR-6.3, ADR-0005). `.zprofile` is a linked dotfile (ADR-0007), and the linking engine is sprint 6. Writing `~/.zprofile` now breaks FR-8.2, and the sprint 6 linker would back up our own file with a `WARN`. | **A.** This sprint makes Homebrew usable inside the run only: the `brew` module evaluates `brew shellenv` for its own process. The `.zprofile` line moves to sprint 6's `.zshrc` and `.zprofile` story. FR-6.3 is met at sprint 6. | PO |
| D3 | A §8.1 app already in `/Applications` from a manual install has no Homebrew record, so its cask install fails. | **The run fails and the user resolves it.** The program does not detect, adopt or remove the app. Homebrew's own error names the app and passes through (D1). The Brewfile item's `FAIL` remedy tells the user to remove the manually installed app named above, then re-run (FR-15.1). Homebrew's default behavior stands, so no ADR changes. A wiped Mac never hits this case. | PO, tech lead |
| D4 | FR-13.1 prints the Brewfile pointer "at the end of a successful run" without defining success, or saying whether `--check` counts. | The `NOTE` prints as the last summary line when the run exits 0, in normal and in check mode. Architecture §4's summary block gains the line in the same PR (issue 5). | PO |
| D5 | Should the program run Homebrew's documented installer command, which fetches `install.sh` from `HEAD`, or a pinned commit with a checksum? | **A.** The documented command: ADR-0005's "official installer". No ADR change. | Tech lead |

## Before the sprint starts

- The PO edits `docs/release-plan.md` for D2: the sprint 4 goal becomes "Homebrew is installed and usable by the run, and the Brewfile converges", and the `.zprofile` part of the first candidate story moves to sprint 6, with a changelog row.

## What this sprint changes on the Mac

The Mac already has Homebrew 7.0.2 and every §8.1 formula except `neovim`. The only cask it has is `google-chrome`. The first live run therefore:

- reports Homebrew `OK`. The install path (issue 3) rests on fixture tests and first runs for real at the release wipe (CR-4);
- installs `neovim` and ten casks, including `microsoft-office`, which is a large download. Homebrew asks for the password once more for its `pkg` installer. That stop is expected (CR-20, architecture §4);
- upgrades any outdated entry, as Homebrew does on every run (CR-11).

Formulae on the Mac that are not in the Brewfile, such as `node` and `fzf`, are left alone (FR-14.2).

## Consequences of developing on macOS 26

As in sprints 2 and 3: every run prints the tolerated-tier `WARN`, fixtures carry the version in their file names, and the live checks are repeated on macOS 27 in sprint 8 (DEC-37).

## Suggested order

1 → 2 → 3 → 4 → 5. Issues 3 and 4 need issue 1's passthrough. Issue 4 needs the Brewfile from issue 2 and the stage from issue 3. Issue 5 needs only the Brewfile, so it can run in parallel with 3 and 4.

## Issues

### Issue 1: Converge — pass an apply's output through to the terminal
- **Labels:** type/story, epic/engine
- **Milestone:** Sprint 4 — Homebrew and the Brewfile

**Story.** As the stakeholder, I want to see Homebrew's own progress while it installs, so that a long download never looks like a hung run.

**Scope.** `lib/converge.zsh` and `tests/converge_spec.zsh`, per D1. Architecture §6 gains the option as a *this PR* doc diff. No module uses the option yet.

**Acceptance criteria**
- [ ] `converge --passthrough <subject> …` runs apply in a subshell with stdout, stderr and stdin connected to the terminal; nothing from apply is captured (CR-10, FR-15.4).
- [ ] Check and verify are still captured and joined into one line, as without the option (architecture §6).
- [ ] Success prints one `CHANGED` line after the read-back, with fixed wording. Apply failure prints one `FAIL` naming the exit code, with a remedy that points at the output above (FR-15.1).
- [ ] Check mode never runs apply: one `DIFF`, as without the option (FR-16.1).
- [ ] An unknown option, or `--passthrough` in any position but the first, prints one `FAIL` naming the correct call, like the other misuse cases.
- [ ] Every existing converge test still passes unchanged.
- [ ] Fixture tests cover passthrough success, apply failure, verify failure, check mode, and output reaching the terminal uncaptured.

### Issue 2: The Brewfile — §8.1 packages with setup notes
- **Labels:** type/story, epic/packages
- **Milestone:** Sprint 4 — Homebrew and the Brewfile

**Story.** As the stakeholder, I want one file listing every package with the manual steps each one needs, so that adding software is one line and the reminders sit next to it.

**Scope.** A new `Brewfile` at the repo root (ADR-0005, architecture §2). Data only.

**First task.** Confirm each §8.1 item's exact formula or cask name against Homebrew (§8.1 asks the dev team to). Spike S-2 already confirmed the cask names at a pinned commit: `docker-desktop` for Docker Desktop and `google-chrome` for Chrome.

**Acceptance criteria**
- [ ] One entry for each §8.1 item and nothing else: 8 formulae and 11 casks (FR-6.1, FR-6.2).
- [ ] A header comment states the scope rule, that `mas` and `vscode` entries are out of scope (DEC-21R, PRD §5.2). It also holds the iCloud sign-in reminder (FR-13.1, CR-17).
- [ ] A comment next to each entry that needs one, covering at least the FR-13.1 list: Rectangle, Bartender, Docker Desktop, VS Code, and the sign-ins for Bitwarden, Chrome, Microsoft Office, Notion and Spotify. The §8.1 notes for `uv`, `mise` and `zsh` are carried over (CR-8).
- [ ] A fixture test checks that every §8.1 item has an entry and every FR-13.1 reminder appears. A missing note fails the gate, so nothing has to be remembered.
- [ ] Live on the Mac: `brew bundle list --all --file ~/.dotfiles/Brewfile` lists the 19 entries.
- [ ] `scripts/check` passes.

### Issue 3: Packages stage — Homebrew is installed and usable by the run
- **Labels:** type/story, epic/packages
- **Milestone:** Sprint 4 — Homebrew and the Brewfile

**Story.** As the stakeholder, I want the run to install Homebrew when it is missing, without asking me anything, so that a fresh Mac reaches the package list on its own.

**Scope.** New `modules/brew.zsh` with `mod_brew_run`, added to the stage array after `security` (architecture §4). This issue covers the Homebrew item only; the Brewfile item is issue 4. FR-6.3 within the run, per D2.

**Acceptance criteria**
- [ ] Homebrew present: one `OK` line. The check runs `brew --version` at the Apple Silicon prefix. That command is on the fast path, so the check does not reset the sudo ticket (spike S-2).
- [ ] Homebrew missing: the official installer runs with `NONINTERACTIVE=1` through `converge --passthrough`, then one `CHANGED` line after the read-back (ADR-0005, FR-15.4). No password prompt appears, because the ticket from preflight is live (ADR-0008).
- [ ] After the item, the module evaluates `brew shellenv` for its own process, so later steps find `brew` without a full path. Nothing in `$HOME` is written (D2).
- [ ] When color is off, `HOMEBREW_NO_COLOR=1` is exported for Homebrew (DEC-28).
- [ ] An installer failure prints one `FAIL` with a remedy. The stage returns 1, so the Brewfile is not attempted (architecture §4).
- [ ] With `--check` and Homebrew missing: one `DIFF`, and nothing is downloaded (FR-16.1).
- [ ] No stage that needs root follows `brew` in the stage array. A test asserts the order (architecture §4, "Root before Homebrew").
- [ ] The Homebrew prefix and the installer command can be overridden for tests, as `DOTFILES_SUDO` can.
- [ ] Fixture tests cover present, missing then installed, installer failure, read-back failure, and check mode with Homebrew missing.
- [ ] Live on the Mac: `bin/provision` prints `OK` for Homebrew.

**Live test note.** Homebrew is already on the Mac, so live runs only show `OK`. The install path rests on fixture tests until the release wipe, like the firewall's `DIFF` path in sprint 2.

### Issue 4: Packages stage — the Brewfile converges as one item
- **Labels:** type/story, epic/packages
- **Milestone:** Sprint 4 — Homebrew and the Brewfile

**Story.** As the stakeholder, I want one run to install and upgrade everything in the Brewfile, with Homebrew's own output, so that adding a line and re-running is all it takes.

**Scope.** The Brewfile item in `modules/brew.zsh` (ADR-0005, architecture §6): check `brew bundle check`, apply `brew bundle` through `converge --passthrough`, verify `brew bundle check`. Each call names `$DOTFILES_DIR/Brewfile` explicitly. FR-6.1, FR-6.2, FR-12.2, CR-10, CR-11.

**First task.** Read the installed Homebrew release's source and confirm two things. First, whether `brew bundle check` updates Homebrew itself or writes anything; if it does, the check must switch that off, because `--check` changes nothing (FR-16.1). Second, `brew bundle check`'s exit codes for missing and for outdated entries. Third, how `brew bundle check` treats casks that update themselves, such as Chrome and Office. If it counts them as outdated on every run, M3 can never pass cleanly, and that is raised as a decision before any code is written. Capture its output on the Mac for the fixtures.

**Acceptance criteria**
- [ ] Everything installed and current: one `OK` line, and `brew bundle` does not run (FR-14.1).
- [ ] Anything missing or outdated: Homebrew's output passes through between the module's start and finish headers, then one `CHANGED` line after the read-back (FR-15.4, CR-10, CR-11).
- [ ] `brew bundle` failing, or the read-back still unsatisfied, gives one `FAIL` with a remedy, and the stage returns 1 (FR-15.1).
- [ ] The `FAIL` remedy covers an app already installed by hand: remove the app Homebrew names above, then re-run. The program does not detect, adopt or remove such an app (D3).
- [ ] With `--check`: one `DIFF` and no install or upgrade. If Homebrew is missing, one `NOTE` says the Brewfile is checked once Homebrew is installed, following the sprint 3 precedent (FR-16.1).
- [ ] The `pkg` cask's password prompt comes from Homebrew, not from our code (FR-2.3 as amended by CR-20).
- [ ] Nothing installed outside the Brewfile is removed or changed (FR-14.2). `brew bundle cleanup` is never run.
- [ ] Fixture tests cover satisfied, applied and verified, apply failure, read-back failure, check mode, and check mode with no Homebrew. They use captured `brew bundle check` output and a stub `brew`.
- [ ] Live: the second consecutive run reports the Brewfile `OK`, or `CHANGED` only when upstream has published a release (M3, CR-11).

**Live test note.** The first live run installs ten casks, including Office, and Homebrew asks for the password once for Office (see "What this sprint changes on the Mac"). Any §8.1 app installed by hand makes that run end in `FAIL` (D3). That is a live test of the remedy, not a defect: remove the app, re-run, and the run converges.

### Issue 5: Summary — the Brewfile pointer
- **Labels:** type/story, epic/engine
- **Milestone:** Sprint 4 — Homebrew and the Brewfile

**Story.** As the stakeholder, I want the run to end by telling me where the manual setup steps are, so that I never have to remember which apps still need a sign-in.

**Scope.** `_provision_summary` in `bin/provision` and `tests/provision_spec.zsh`. Architecture §4's summary block, as a *this PR* doc diff. FR-13.1, FR-15.3, D4.

**Acceptance criteria**
- [ ] A run that exits 0 ends with one `NOTE` under `[summary]` pointing to the setup notes in the Brewfile, worded like the §8.5 example and naming the checkout's real path (FR-13.1, FR-15.3).
- [ ] The line comes after the count line and is the last line of the run (FR-15.3).
- [ ] A run that exits 1 or 2 does not print it (D4).
- [ ] With `--check`, the same rule applies (D4).
- [ ] Fixture tests cover exit 0 in both modes, a `FAIL` and a stop.

## Sprint review: what the PO runs

1. `bin/provision --check`: no password prompt. `[brew]` shows Homebrew `OK` and the Brewfile `DIFF`. The last line is the Brewfile pointer. Afterwards, `brew list --cask` is unchanged.
2. `bin/provision`: one password prompt from our code. Homebrew's own output appears between the `brew` start and finish headers, and Homebrew asks for the password once for Office. The Brewfile shows `CHANGED`. The last line is the pointer. If an app installed by hand blocks a cask, the Brewfile shows `FAIL` with the D3 remedy and there is no pointer; remove the app and run step 2 again.
3. `brew bundle check --file ~/.dotfiles/Brewfile`: satisfied.
4. `bin/provision` again: the Brewfile shows `OK`, or `CHANGED` only for an upstream release. No Homebrew password prompt.

## Suggested follow-ups, not in this sprint

- Sprint 3 leftovers, as agreed with the tech lead: triage after this sprint.
- Sprint 6: `brew shellenv` in the linked `.zprofile`, which completes FR-6.3 for the user's shell (D2 A).
- Sprint 8: repeat the `brew bundle check` captures and the live sequence on macOS 27 (DEC-37).
- Before the release wipe: recheck spike S-2's finding on a current Homebrew release. On unreleased `main`, the sudo reset only happened when a command first needed sudo. If that has shipped, the stop count in architecture §4 may change.
- Sprint 10: the README explains the Brewfile, its notes and the Homebrew password prompt (DoD).

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-07 | First draft. |
| 0.2 | 2026-12-07 | D1 to D5 decided. D3: the run fails with a remedy and the user removes the app. Issue 4 gains the D3 remedy and a check of self-updating casks. "Before the sprint starts" lists the PO's release-plan edit for D2. |
