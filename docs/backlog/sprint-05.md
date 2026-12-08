# Sprint 5 backlog — Runtimes

| | |
| --- | --- |
| **Status** | Draft 0.2, approved 2026-12-07 |
| **Milestone** | `Sprint 5 — Runtimes` |
| **Goal** | mise installs every declared runtime and resolves the defaults for the run; the uv config forbids uv's own Python downloads. (Release plan goal, edited for D1.) |
| **How to use this file** | Create the milestone and issues by hand, as described in `docs/backlog/sprint-01.md`. New label needed: `epic/runtimes`. |

## Decisions

| ID | Question | Decision | Owner |
| --- | --- | --- | --- |
| D1 | The release plan's goal needs `node` and `python3` in a new shell. That needs `.zshrc` to activate mise and the mise config to be linked, and both are sprint 6. The `runtimes` stage also runs before `dotfiles` on every run (architecture §4), so on a fresh Mac the linked config does not exist yet when the runtimes stage needs it. | **A, decided 2026-12-07.** The new-shell part moves to sprint 6, a release-plan edit. FR-7.3 is unchanged and is met at sprint 6, so no CR. For the run itself, the `runtimes` module points mise at the repo file with `MISE_GLOBAL_CONFIG_FILE=$DOTFILES_DIR/home/.config/mise/config.toml`. That stays permanently, because every fresh run reaches the runtimes stage before any dotfile is linked. | PO, tech lead |
| D2 | How does the runtimes stage report? FR-15.4's passthrough exception names Homebrew only. | **Passthrough, decided 2026-12-07.** Needs CR-28 (issue 1). Granularity, decided 2026-12-07: **one item for the whole mise config**, as the Brewfile is one item. One `mise install` installs every missing version in parallel, and the module never has to list or parse versions (NFR-4). mise runs with `MISE_YES=1`, so it never waits on the terminal for an answer, and with color off whenever our color is off (as DEC-28 does for Homebrew). Rejected: one passthrough item per version, which needs the module to enumerate versions from mise's output and repeats a passthrough block per version. | PO (CR-28), tech lead (granularity) |
| D3 | `mise upgrade` keeps each version inside its declared range, and by default removes the patch it upgraded away from. Does that conflict with FR-14.2? | ~~**A, decided 2026-12-07.** Accept mise's default. The declaration is the major (Node) or minor (Python), and the old patch is replaced inside it.~~ **Replaced by ADR-0011** (issue 54, decision 1): the program never removes a runtime version, so no old patch is replaced. No CR. | PO |
| D4 | Sprint 4 deferred "sprint 3 leftovers". | **Decided 2026-12-07.** Not in this sprint. Leftovers from sprints 2 to 5 are handled in one block after sprint 5. | PO |

## Before the sprint starts

- The PO edits `docs/release-plan.md` for D1: the sprint 5 goal becomes the goal above, and sprint 6 gains the candidate story "a new shell resolves `node` and `python3` to the mise defaults, and `uv` reads the linked config", with a changelog row.
- The tech lead runs these read-only commands on the Mac and pastes the output into issue 3's session. Each answer changes what the first live run does.
  - `mise --version` and `uv --version`
  - `ls -la ~/.config/mise ~/.config/uv`
  - `mise ls`
  - `which -a node python3`
  - `grep -n mise ~/.zshrc ~/.zprofile`

## What this sprint changes on the Mac

- mise installs Node 22, 24 and 26 and Python 3.12 and 3.14, each at its latest patch, under mise's data directory (FR-7.1, FR-7.2). mise's own progress shows between the `runtimes` start and finish headers (D2).
- Nothing is written to `~/.config/mise` or `~/.config/uv`. The two config files live in `home/` and are linked in sprint 6 (D1).
- Homebrew's `node` formula stays installed and stays on `PATH` (FR-14.2). Until sprint 6 activates mise in `.zshrc`, a new shell may resolve `node` to Homebrew's copy. That is expected, not a defect.

## Consequences of developing on macOS 26

As in sprints 2 to 4: every run prints the tolerated-tier `WARN`, fixtures carry the version in their file names, and the live checks are repeated on macOS 27 in sprint 8 (DEC-37).

## Suggested order

1 → 2 → 3 → 4. Issue 2 needs ADR-0011 from issue 1. Issue 3 needs CR-28 approved and the config from issue 2. Issue 4 extends issue 3's item.

## Issues

### Issue 1: ADR-0011 and CR-28 — runtimes through mise, with passthrough
- **Labels:** type/chore, epic/runtimes
- **Milestone:** Sprint 5 — Runtimes

**Why.** No ADR says how the program drives mise (D1 to D3), and FR-15.4 does not allow mise's output to pass through (D2).

**Proposed text, CR-28 (FR-15.4, exception).** "Exception: output from Homebrew commands (the Homebrew installer and `brew bundle`) and from mise's install and upgrade commands passes through unmodified between their module's start and finish headers. The `brew` module reports the Brewfile as a single item, and the `runtimes` module reports the mise config as a single item."
*Reason:* PO decision, sprint 5 D2: mise installs and upgrades take minutes, and its own progress shows the run has not hung, as Homebrew's does.

**Tasks**
- Add CR-28 to `docs/prd-v1.7-change-requests.md`, beside CR-27; the PO approves or rejects it. The PRD merge waits for the v1.7 batch.
- Write `docs/adr/0011-runtimes-through-mise.md`: the config path for the run (D1); one passthrough item for the config, `MISE_YES=1` and the color rule (D2); upgrade within the declared range and mise's pruning (D3); the mise path override for tests; the version list lives only in the mise config (NFR-4).
- `docs/architecture.md`: §4's runtimes row cites ADR-0011; §6 and §7 name mise beside Homebrew as a passthrough user; §10 lists ADR-0011.
- Upload the changed `docs/` files to the Project.

**Acceptance criteria**
- [ ] CR-28 is approved, or the sprint stops for a new D2.
- [ ] ADR-0011 is accepted and listed in architecture §10.
- [ ] Every fact the ADR states about mise or uv names the tool version it was checked against.
- [ ] `scripts/check` passes.

### Issue 2: mise and uv global config files
- **Labels:** type/story, epic/runtimes
- **Milestone:** Sprint 5 — Runtimes

**Story.** As the stakeholder, I want the runtime versions and the uv rules in two repo files, so that adding a Node major is one line and uv can never fetch a Python of its own.

**Scope.** New `home/.config/mise/config.toml` and `home/.config/uv/uv.toml`, each with the FR-8.6 header and its required block only (§8.3). A spec that reads both files. Not linked: that is sprint 6 (D1).

**Acceptance criteria**
- [ ] mise config declares Node `24`, `22`, `26` and Python `3.14`, `3.12`, with the default first in each list (FR-7.1, FR-7.2, FR-7.3, A5). The syntax that makes the first entry the default is checked against current mise docs.
- [ ] mise config sets `python.uv_venv_auto = "source"` (FR-7.5) and `idiomatic_version_file_enable_tools = ["python"]` (FR-7.6). The issue session confirms both keys take effect in a global config on the installed mise version.
- [ ] uv config sets `python-downloads = "never"` and `python-preference = "only-system"` (FR-7.4). The session records, against current uv docs, that uv counts mise's interpreters as system Pythons.
- [ ] Each file starts with a header naming the tool and linking to its official settings reference (FR-8.6).
- [ ] Live on the Mac: `MISE_GLOBAL_CONFIG_FILE=~/.dotfiles/home/.config/mise/config.toml mise config ls` lists the file with no warning, and `uv --config-file ~/.dotfiles/home/.config/uv/uv.toml python list` runs with no error (FR-8.6 acceptance).
- [ ] `scripts/check` passes.

### Issue 3: Runtimes stage — the mise config converges as one item
- **Labels:** type/story, epic/runtimes
- **Milestone:** Sprint 5 — Runtimes

**Story.** As the stakeholder, I want one run to install every Node and Python version the mise config declares, with mise's own progress, so that a new Mac has my runtimes without a single `mise install` by hand.

**Scope.** New `modules/runtimes.zsh` with `mod_runtimes_run`, added to the stage array after `brew` (architecture §4). `tests/runtimes_spec.zsh`; `tests/provision_spec.zsh` gains the `runtimes` stub. FR-7.1 to FR-7.3 within the run, FR-15.4 with CR-28, per D1 and D2.

**Acceptance criteria**
- [ ] Every mise call runs with `MISE_GLOBAL_CONFIG_FILE` set to the repo file (D1) and `MISE_YES=1` (D2).
- [ ] A project config in the caller's current directory cannot change what the run installs.
- [ ] Check: mise's own report of missing versions, captured (architecture §6). Nothing missing → one `OK`; apply is not called (FR-14.1).
- [ ] Apply: `mise install` through `converge --passthrough`, then one `CHANGED` after the read-back finds nothing missing (CR-28, CR-18).
- [ ] The module never lists the versions itself. Adding a version to the config and re-running installs it with no code change (NFR-4).
- [ ] An install failure → one `FAIL` whose remedy points at mise's output above; the stage returns 1 (FR-15.1).
- [ ] mise missing in a normal run → one `FAIL` whose remedy names the Brewfile; the stage returns 1.
- [ ] With `--check`: one `DIFF` when versions are missing, nothing downloaded. With mise missing, one `NOTE` saying the runtimes are checked once mise is installed (FR-16.1, sprint 3 precedent).
- [ ] When our color is off, mise's color is off too (FR-15.7).
- [ ] The stage needs no root, and the existing "every stage that needs root runs before brew" test still passes (architecture §4).
- [ ] The mise path can be overridden for tests, as `DOTFILES_SUDO` can.
- [ ] Fixture tests cover nothing missing, missing then installed, install failure, read-back failure, mise missing, and check mode.
- [ ] Live on the Mac: the run installs the five versions; from `~`, with `MISE_GLOBAL_CONFIG_FILE` set, `mise exec -- node --version` prints `v24.…` and `mise exec -- python3 --version` prints `Python 3.14.…`.
- [ ] The second consecutive run makes zero changes (M3).

### Issue 4: Runtimes stage — `--upgrade`
- **Labels:** type/story, epic/runtimes
- **Milestone:** Sprint 5 — Runtimes

**Story.** As the stakeholder, I want `--upgrade` to move each runtime to its newest patch, and a plain run never to, so that upgrades happen only when I ask.

**Scope.** `modules/runtimes.zsh` and `tests/runtimes_spec.zsh`. FR-12.2, CR-11, DEC-34, D3.

**Acceptance criteria**
- [ ] Without `--upgrade`: the item is `OK` when nothing is missing, even when a newer patch exists (FR-12.2).
- [ ] With `--upgrade`: the check also asks mise for outdated versions within the declared ranges. Any missing or outdated → apply installs and upgrades through passthrough, then one `CHANGED` after the read-back. Nothing to do → one `OK`.
- [ ] An upgrade never crosses the declared range: Node stays within its major, Python within its minor (FR-12.2).
- [ ] The old patch stays installed: the program never removes a runtime version (ADR-0011). An old patch still installed is not reported as a difference.
- [ ] With `--check --upgrade`: one `DIFF` when anything is outdated; nothing downloaded or removed.
- [ ] Fixture tests cover up to date, outdated then upgraded, upgrade failure, and check mode, with and without `--upgrade`.
- [ ] Live on the Mac: `bin/provision --upgrade` reports `OK` or `CHANGED`, and a second `bin/provision --upgrade` makes zero changes other than upstream releases (M3).

## Sprint review: what the PO runs

1. `bin/provision --check`: `[runtimes]` shows one `DIFF`. Afterwards, `mise ls` is unchanged.
2. `bin/provision`: mise's own progress appears between the `runtimes` start and finish headers, then one `CHANGED`. No password prompt from this stage.
3. From `~`, with `MISE_GLOBAL_CONFIG_FILE=~/.dotfiles/home/.config/mise/config.toml`: `mise exec -- node --version` prints `v24.…`; `mise exec -- python3 --version` prints `Python 3.14.…`.
4. With the same variable: `mise exec -- uv --config-file ~/.dotfiles/home/.config/uv/uv.toml python find 3.12` prints a path under mise's install directory, and `uv --config-file ~/.dotfiles/home/.config/uv/uv.toml python install 3.13` is refused.
5. `bin/provision` again: the runtimes item is `OK`.
6. `bin/provision --upgrade`, twice: the second run shows the runtimes item `OK`.

## Suggested follow-ups, not in this sprint

- After this sprint: the leftovers block for sprints 2 to 5 (D4).
- Sprint 6 (D1): `.zshrc` activates mise after `brew shellenv`, so mise's `node` comes before Homebrew's on `PATH`; the linker links both config files; the review checks `node` and `python3` in a new shell and `uv python find` without `--config-file`.
- Sprint 8: repeat the mise captures and the live sequence on macOS 27 (DEC-37).
- Sprint 10: the README explains `--upgrade`, how to add a runtime version, and mise's output in the run (DoD).
- Release wipe: the first real fresh-run test of D1, where the runtimes stage runs before any dotfile is linked.

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-07 | First draft. |
| 0.2 | 2026-12-07 | D1 to D4 decided. D2: passthrough, one item for the config (granularity confirmed by PO), CR-28 in issue 1. Issues 3 and 4 rewritten for one passthrough item. Goal follows D1. |
| 0.3 | 2026-12-08 | D3 marked as replaced by ADR-0011. Issue 4's old-patch criterion already follows the ADR (issue 57). |