# Sprint 6 backlog — Dotfile linking, the shell, and config files

| | |
| --- | --- |
| **Status** | Draft 0.3, **accepted** by PO, 2026-12-08 |
| **Milestone** | `Sprint 6 — Dotfile linking, the shell, and config files` |
| **Goal** | zsh starts with antidote, starship and zoxide active and no errors; every §8.3 file is linked; existing files are backed up with a `WARN`. (Release plan goal, unchanged. The git config stays in sprint 7.) |
| **How to use this file** | Create the milestone and issues by hand, as described in `docs/backlog/sprint-01.md`. New label needed: `epic/dotfiles`. |

## Decisions

The leftovers from sprints 2 to 5 (sprint 5, D4) are not in this sprint. The tech lead closed them in separate sessions on 2026-12-08, including the PRD v1.7 merge.

| ID | Question | Decision | Owner |
| --- | --- | --- | --- |
| D1 | FR-8.3 asks for a `WARN` naming the original and the backup path. `converge` captures apply's output and logs exactly one line per item (architecture §6), so a `WARN` logged inside apply never reaches the terminal, and its counter update is lost with the subshell. | **A, decided 2026-12-08.** The module picks the backup path before calling `converge` and passes it in `[args...]`. Apply renames the file to that path. After `converge` returns, the module logs the `WARN` when the backup path exists. No library change. The `WARN` comes after the item's `CHANGED` or `FAIL` line, which reverses the order in the §8.5 excerpt; the excerpt is marked illustrative, so no CR. Architecture §6 gains one sentence in issue 1. Rejected: B, a `converge` option that lets apply return one extra line, which changes the library contract for one module; C, a CR that folds the backup into the `CHANGED` text and drops the `WARN`, which weakens FR-8.3. | Tech lead |
| D2 | ADR-0007 backs up "a regular file or a wrong link". It says nothing about other obstructions: a directory at the link target, or a regular file where a parent directory should be. A real run cannot link through either, but `--check` would show them as `DIFF` (the sprint 1 known gap). A parent directory that is a symlink, for example `~/.config` pointing elsewhere, is a third case. | **A, decided 2026-12-08.** A directory at the target, or a file in place of a parent, is one `FAIL` naming the path, left untouched, with the remedy "move it aside, then re-run". In check mode the check names the obstruction in its phrase, for example `blocked by a directory — would change`; no new status. A parent directory that is a symlink to a directory is followed, as the defaults module treats a symlink to a folder as present (FR-14.2). A general "blocked" outcome for every module is not in this sprint. Rejected: B, renaming a directory as a backup, which FR-8.3 does not ask for and which can move a whole tool's data. | Tech lead |
| D3 | FR-8.1 requires zsh as the login shell. A4 says the macOS zsh, `/bin/zsh`, is the login shell, and a new Mac already uses it. Changing the login shell with `chsh` asks for the user's password, after `brew` has reset the sudo ticket (architecture §4). | **A, decided 2026-12-08.** A check with nothing to apply, in CR-19's form: `/bin/zsh` → `OK`, for example `login shell: /bin/zsh — as required`; anything else → one `FAIL` with the remedy `chsh -s /bin/zsh, then re-run`. No password, no manual stop, no root. Rejected: B, `chsh` as an apply, which adds a password prompt for a case a new Mac never hits; C, no check, which leaves FR-8.1's login-shell clause untested. | PO |

## Before the sprint starts

- The tech lead runs these read-only commands on the Mac and pastes the output into issue 1's session. Each answer changes what the first live run backs up.
  - `ls -la ~/.zshrc ~/.zprofile ~/.zsh_plugins.txt ~/.config/starship.toml`
  - `ls -la ~/.config ~/.config/mise ~/.config/uv ~/.config/nvim ~/.config/ghostty`
  - `dscl . -read /Users/$USER UserShell`
  - `/Applications/Ghostty.app/Contents/MacOS/ghostty +version`
- The tech lead reads the current `~/.zshrc` and `~/.zprofile` and saves anything worth keeping. The first live run of issue 2 moves both aside, and nothing in them loads after that.

## What this sprint changes on the Mac

- Every file under `home/` is linked into the home folder, one symlink per file (ADR-0007). Any regular file or wrong link already at a target is renamed to `<name>.bak-<YYYYMMDD-HHMMSS>`, never deleted, with a `WARN` (FR-8.3).
- `~/.config/mise/config.toml` and `~/.config/uv/uv.toml` become links to the repo files from sprint 5. A mise config already there is backed up, and any tool it declared is no longer active in new shells.
- A new shell gets Homebrew from `.zprofile`, and mise, starship, zoxide and antidote from `.zshrc`. `node` and `python3` resolve to mise's 24 and 3.14 ahead of Homebrew's `node`.
- The run itself is unaffected: every script starts with `#!/bin/zsh -f`, so it never reads these files (DEC-18).

## Consequences of developing on macOS 26

As in sprints 2 to 5: every run prints the tolerated-tier `WARN`, and the live checks repeat on macOS 27 in sprint 8 (DEC-37).

## Suggested order

1 → 2 → 3. Issues 2 and 3 add files under `home/`, which issue 1's engine links with no code change (NFR-4). Issues 2 and 3 do not depend on each other.

## Issues

### Issue 1: Dotfiles stage — link every file under `home/`
- **Labels:** type/story, epic/dotfiles
- **Milestone:** Sprint 6 — Dotfile linking, the shell, and config files

**Story.** As the stakeholder, I want every config file in the repo linked into my home folder, so that an edit to a live file shows up in `git status`.

**Scope.** New `modules/dotfiles.zsh` with `mod_dotfiles_run`, added to the stage array after `runtimes` (architecture §4). `tests/dotfiles_spec.zsh`; `tests/provision_spec.zsh` gains the `dotfiles` stub. Architecture §6, one sentence on the backup `WARN` (D1), as a *this PR* doc diff. FR-8.2, FR-8.3, FR-14, FR-16.1, ADR-0007, D1, D2.

**Acceptance criteria**
- [ ] Every regular file under `home/`, at any depth, is one item, linked to the same relative path under `$HOME`. The module holds no file list; adding a file under `home/` and re-running links it (ADR-0007, NFR-4).
- [ ] Links are per file. A missing parent directory is created as a real directory (ADR-0007).
- [ ] The link points at the file in `$DOTFILES_DIR`, so `ls -la` shows where each file comes from.
- [ ] Target already linked to the repo file → one `OK` (FR-14.1).
- [ ] Target missing → one `CHANGED` after the read-back (CR-18).
- [ ] A regular file or a link pointing elsewhere at the target → renamed to `<name>.bak-<YYYYMMDD-HHMMSS>`, never deleted; one `CHANGED`, then one `WARN` naming both paths (FR-8.3, D1).
- [ ] A directory at the target, or a file in place of a parent directory → one `FAIL` naming the path, which is left untouched (D2).
- [ ] A parent directory that is a symlink to a directory is followed (D2).
- [ ] With `--check`: one `DIFF` per item that differs, with the obstruction in its phrase; nothing created, renamed or linked (FR-16.1, D2).
- [ ] A dotfile removed from `home/` leaves its link in place; the module never removes a link (ADR-0007, FR-14.2).
- [ ] The stage needs no root, and the existing "every stage that needs root runs before brew" test still passes (architecture §4).
- [ ] Fixture tests run against a temporary `HOME` and cover: missing, already linked, regular file, wrong link, dangling link, directory at the target, file in place of a parent, symlinked parent, check mode, and a second run.
- [ ] Live on the Mac: the run links `~/.config/mise/config.toml` and `~/.config/uv/uv.toml`; from `~`, without `--config-file`, `uv python find 3.12` prints a path under mise's install directory (sprint 5 follow-up).
- [ ] The second consecutive run makes zero changes (M3).

### Issue 2: Shell startup files — Homebrew, mise, starship, zoxide and antidote in a new shell
- **Labels:** type/story, epic/dotfiles
- **Milestone:** Sprint 6 — Dotfile linking, the shell, and config files

**Story.** As the stakeholder, I want a new terminal to open with my prompt, my plugins, directory jumping and my default runtimes, so that a provisioned Mac is ready to work in.

**Scope.** New `home/.zprofile`, `home/.zshrc` and `home/.zsh_plugins.txt`, each with the FR-8.6 header and its required block only (§8.3). The login-shell check (D3) in `modules/dotfiles.zsh`. A spec that reads the three files. FR-6.3, FR-7.3, FR-7.4, FR-8.1, FR-8.6, A4, A5, D3.

**Acceptance criteria**
- [ ] `.zprofile` evaluates `brew shellenv` (FR-6.3; sprint 4, D2).
- [ ] `.zshrc` activates mise, then initializes starship and zoxide, and loads the antidote plugin list (§8.3, FR-7.3, FR-8.1). Each line is checked against the tool's current docs, with the version.
- [ ] mise is activated after `brew shellenv` has run, so mise's `node` comes before Homebrew's on `PATH` (sprint 5 follow-up).
- [ ] `.zsh_plugins.txt` holds commented example plugins only (§8.3).
- [ ] Each file starts with a header naming the tool and linking to its official settings reference (FR-8.6).
- [ ] Login shell `/bin/zsh` → one `OK` in CR-19's form; anything else → one `FAIL` with the `chsh` remedy; nothing is changed (D3). The issue session reads the Brewfile's note on `zsh` and reports any conflict with A4.
- [ ] `scripts/check` passes, including `zsh -n` on `home/.zshrc` and `home/.zprofile`.
- [ ] Live on the Mac, in a new Ghostty window: no error or warning at startup; the starship prompt shows; `z` jumps to a visited directory; `node --version` prints `v24.…`; `python3 --version` prints `Python 3.14.…`; `which brew` prints `/opt/homebrew/bin/brew` (FR-8.1, FR-8.6 acceptance, A5).

### Issue 3: Header-only config files for starship, Ghostty and Neovim
- **Labels:** type/story, epic/dotfiles
- **Milestone:** Sprint 6 — Dotfile linking, the shell, and config files

**Story.** As the stakeholder, I want a config file for each of my tools in the repo, so that I have one known place to customize each of them.

**Scope.** New `home/.config/starship.toml`, the Ghostty config and `home/.config/nvim/init.lua`, each the FR-8.6 header alone (§8.3). The Ghostty file name and location come from current Ghostty docs, checked against the installed version (architecture §2). A spec that checks the header of every §8.3 file present under `home/`. FR-8.5, FR-8.6.

**Acceptance criteria**
- [ ] Each file is a header comment only, naming the tool and linking to its official settings reference (FR-8.6).
- [ ] The Ghostty file name is the one the installed Ghostty reads, with the version recorded in the issue; architecture §2's Ghostty line is updated as a *this PR* doc diff.
- [ ] The header spec fails when any §8.3 file under `home/` lacks its header.
- [ ] Live on the Mac: `starship print-config` reports no error; Ghostty starts with no config error; `nvim --headless +qa` exits 0 with no message (FR-8.6 acceptance).
- [ ] The run links all three with no code change (NFR-4).

## Sprint review: what the PO runs

1. `bin/provision --check`: `[dotfiles]` shows one `DIFF` per file not yet linked, naming any file that would be backed up. Afterwards, `ls -la ~/.zshrc` is unchanged.
2. `bin/provision`: one `CHANGED` per newly linked file; one `WARN` per backup, naming both paths; the login shell `OK`.
3. `ls -la ~/.zshrc ~/.config/mise/config.toml`: both are links into `~/.dotfiles/home`.
4. Open a new Ghostty window: the checks in issue 2's last criterion.
5. Edit `~/.config/starship.toml`, then `git -C ~/.dotfiles status`: the change shows. Revert it.
6. `bin/provision` again: every dotfile `OK`; no new backup files.

## Suggested follow-ups, not in this sprint

- The check-mode "blocked" outcome from sprint 1, issue 7, if D2's answer for this module should apply to every module. `tests/defaults_spec.zsh` names a follow-up ADR for it that does not exist yet.
- Sprint 7: `home/.config/git/config` is linked by this sprint's engine with no code change; the identity file is generated, not linked (ADR-0007).
- Sprint 8: repeat the live checks on macOS 27 (DEC-37).
- Sprint 10: the README explains linking, backups, and how to add a dotfile (DoD).
- Release wipe: the first run where no file exists at any target.

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-08 | First draft. |
| 0.2 | 2026-12-08 | The leftovers question is out of scope, so the draft's D1 is removed. The draft's D2 to D4 become D1 to D3, each decided A. Issue 1 adds no CR. |
| 0.3 | 2026-12-08 | Accepted by PO. The PRD v1.7 chore is removed: the leftovers sessions merged PRD v1.7 and updated the release plan and architecture §2. Issues 2 to 4 become 1 to 3. |