# ADR-0011: Runtimes through mise

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-07 |
| **Deciders** | PO (passthrough, pruning), tech lead (config path, granularity, isolation) |
| **Related** | Sprint 5 decisions D1 to D3; issue 54 decisions 1 and 2; DEC-28, DEC-34; FR-7.1–FR-7.5, FR-12.2, FR-14.1, FR-14.2, FR-15.4, FR-15.7, FR-16.1, NFR-4; CR-11, CR-18, CR-28; ADR-0005, ADR-0007, ADR-0009 |

## Context

- mise owns the Node and Python interpreters (FR-7). The versions and the defaults are declared in mise's global config, a linked dotfile at `home/.config/mise/config.toml` (FR-7.3, `docs/architecture.md` §8).
- The `runtimes` stage runs before the `dotfiles` stage (`docs/architecture.md` §4). On a fresh Mac the linked config therefore does not exist yet when the runtimes stage runs (sprint 5, D1).
- Installing five runtimes takes minutes. FR-15.4 as written lets only Homebrew's output pass through, so mise's progress would be captured and the run would look hung (sprint 5, D2).
- A run must never wait on the terminal for an answer the user was not told to give. `--check` changes nothing (FR-16.1), and every system change happens inside an apply function (`docs/architecture.md` §5).
- Runtimes upgrade only with `--upgrade`, and only within the declared major for Node and the declared minor for Python (FR-12.2, DEC-34).

**Sources.** The facts about mise below come from mise's documentation for v2026.12.5, read on 2026-12-07. mise was not run while writing this ADR. Issue 3 of sprint 5 (issue 56) ran mise 2026.12.5 on the Mac on 2026-12-07 and confirmed the check and its exit codes, `MISE_GLOBAL_CONFIG_FILE`, `MISE_COLOR` and `MISE_UPGRADE_AUTO_PRUNE`; the facts it added are marked *(mise 2026.12.5, run)*. Each other fact is marked *(mise 2026.12.5)*.

## Decision

**The config file for the run (D1).**

- Every mise call runs with `MISE_GLOBAL_CONFIG_FILE=$DOTFILES_DIR/home/.config/mise/config.toml`. mise then reads that one file as its global config, in place of the files in `~/.config/mise` *(mise 2026.12.5)*.
- This stays after sprint 6 links the file, because every fresh run reaches the runtimes stage before any dotfile is linked. Once linked, `~/.config/mise/config.toml` is the same file.
- The version list lives only in that file. The module never names, lists or parses a version. Adding a version to the file and re-running installs it with no code change (NFR-4).

**Isolation from the caller's directory (issue 54, decision 2).**

- Every mise call runs with `/` as its current directory. mise loads project config files from the current directory and each of its parents, and `MISE_GLOBAL_CONFIG_FILE` does not stop `~/.config/mise/config.toml` from loading as a project config when the current directory is under the home folder *(mise 2026.12.5)*. No mise config file sits on the path to `/`, so only the repo file applies.
- Check, apply and verify each run in a subshell (`docs/architecture.md` §6), so the change of directory never reaches the rest of the run.

**One item, with passthrough (D2, CR-28).**

- The whole mise config is one item, as the Brewfile is (ADR-0005).
- Check: `mise install --dry-run-code`, which exits 1 when any declared version is missing *(mise 2026.12.5)*. Its output is captured, like every check.
- The check reports on stderr, one line per missing version *(mise 2026.12.5, run)*. A config mise cannot parse also exits 1, so a broken config is reported as a difference: a `DIFF` that quotes mise's error in check mode, and in a normal run a `FAIL` after mise's own error (issue 56, decision 2).
- A `MISE_GLOBAL_CONFIG_FILE` that names no file reads as a config that declares nothing: the check exits 0 and reports every tool installed *(mise 2026.12.5, run)*. The module therefore refuses a missing repo config with one `FAIL` before mise runs, in both modes (issue 56, decision 3).
- Apply: `mise install`, through `converge --passthrough`. With no arguments it installs every declared version that is missing, several at once *(mise 2026.12.5)*. Its output reaches the terminal unmodified.
- Verify: the check again.
- Every mise call runs with `MISE_YES=1`, which answers yes to every confirmation prompt *(mise 2026.12.5)*. mise therefore never waits on the terminal.
- When `log_color_on 1` says our color is off, every mise call also runs with `MISE_COLOR=false` *(mise 2026.12.5: the `color` setting)*. mise's color then follows our decision, as Homebrew's does (DEC-28, FR-15.7).

**Upgrades (FR-12.2, DEC-34).**

- Without `--upgrade`, the item checks only for missing versions. It is `OK` when nothing is missing, even when a newer patch exists.
- With `--upgrade`, the check also runs `mise upgrade --dry-run-code`, which exits 1 when an installed version is older than the newest release its declared range allows *(mise 2026.12.5)*. The apply runs `mise install`, then `mise upgrade --no-prune`.
- `mise upgrade` with no tool names also upgrades anything declared under `[skills]` *(mise 2026.12.5)*. The repo config declares none. A `[skills]` entry added later is upgraded by `--upgrade` too.

**Pruning: the program never removes a runtime version (issue 54, decision 1; replaces sprint 5 D3).**

- `mise upgrade` does not remove the version it upgraded away from. It schedules the removal for after `upgrade.prune_after`, 24 hours by default, and a later mise command carries it out while `upgrade.auto_prune` is on, which is the default *(mise 2026.12.5; the behavior dates from mise 2026.8.15)*.
- Every mise call the program makes runs with `MISE_UPGRADE_AUTO_PRUNE=false`, and the upgrade apply passes `--no-prune`. No call the program makes removes a version, whether the program's own upgrade or the user's scheduled it.
- The user removes old patches with `mise prune` when they choose.

**Tests.** The mise command can be overridden for tests, as `DOTFILES_SUDO` can. The variable is `DOTFILES_MISE`. It defaults to `mise` on `PATH`, which the `brew` stage sets up (`docs/architecture.md` §5).

## Rejected alternatives

- **mise's default pruning** (sprint 5 D3 as decided). The removal happens during whatever mise command runs next. That can be the check of a `--check` run (FR-16.1), and it is outside any apply function (`docs/architecture.md` §5). mise's documentation also advises turning automatic pruning off when a virtualenv uses the interpreter's path *(mise 2026.12.5)*. uv's virtual environments are built from mise's interpreters (FR-7.4, FR-7.5).
- **`mise upgrade --prune` in the apply.** This removes the old patch at once and inside apply, so it keeps D3's outcome. But any uv virtual environment built on that patch breaks at the same moment.
- **One passthrough item per version** (D2). The module would have to enumerate versions from mise's output, and the module would repeat the passthrough block for each version.
- **Reading the linked `~/.config/mise/config.toml`.** On a fresh Mac it does not exist until the `dotfiles` stage, which runs later (D1).
- **`MISE_CEILING_PATHS` for isolation.** It stops the search at the listed directories, but a project below them still loads its config.

## Consequences

- Each `--upgrade` that moves a runtime to a new patch leaves the old patch installed. FR-14.2 holds with no special reading, because the program removes nothing.
- A mise command the user runs in their own shell still uses mise's defaults. Old patches that the user's own `mise upgrade` scheduled are removed then, not by the program.
- mise's per-version progress is in mise's format, not §8.5 (CR-28).
- `MISE_<TOOL>_VERSION` and `MISE_ENV` in the caller's environment still reach mise. A `MISE_<TOOL>_VERSION` variable overrides every config file *(mise 2026.12.5)*. The program does not clear them, because no acceptance criterion needs it (issue 54, decision 2).
- The stage needs no root, so it may run after `brew` (`docs/architecture.md` §4, "Root before Homebrew").
- Sprint 5 D3's reading, that the declaration is the major or minor and the old patch is replaced inside it, is no longer needed. Nothing is replaced.

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 1.0 | 2026-12-07 | Accepted (sprint 5, issue 54; decisions D1 and D2, and issue 54 decisions 1 and 2, which replace D3). |
| 1.1 | 2026-12-07 | Facts confirmed by running mise 2026.12.5 on the Mac: the check's stream, a broken config, a missing config (issue 56). |
| 1.2 | 2026-12-08 | Edited under working agreements §6 to correct an omission: `mise upgrade` also covers `[skills]` (issue 57). |