# Release v1: evidence

| | |
| --- | --- |
| **Status** | Pre-wipe part, issue 128. The wipe part is added by issue 129 (sprint 10, D4). |
| **Requirements** | PRD v1.11 |
| **Proof format** | A spec under `tests/`, then the sprint and its backlog issue (`docs/backlog/sprint-NN.md`). A live result names the sprint review or issue that ran it on the Mac. |

## PRD §15 Definition of Done

- [ ] All MUST requirements pass their acceptance criteria on the stakeholder's Mac. Every MUST FR has a proof in the table below. The fresh-run rows, FR-1.1, FR-1.2 and M2, are measured at the release wipe, issue 129.
- [ ] M2 and M3 measured and met; results recorded in the repo. Release wipe, issue 129.
- [x] M4: every §8.4 intent converges on the verified-tier version (FR-10.2). Sprint 9 review on macOS 27, 2026-12-13; the three-run sequence on `main` in issue 128.
- [x] Every script passes `zsh -n`, and the fixture test suite passes. `scripts/check` on `main`, issue 128.
- [x] Every §8.3 file meets FR-8.6. `tests/config_headers_spec.zsh`; sprint 6, issue 3, live start of each tool.
- [x] README covers the seven items in PRD §15. Issue 127.
- [x] No secrets or personal identifiers in the repo or its history (NFR-3). Issue 126; repeated after the release PR merges, issue 129.
- [ ] Release acceptance: one planned wipe-and-provision of the stakeholder's Mac, after a Time Machine backup and a full iCloud Drive sync. The backup and the sync are pre-wipe checks in issue 128; the wipe is issue 129.

## MUST requirements

Live, below, means the three-run sequence on the Mac: `bin/provision --check`, `bin/provision`, a second `bin/provision` (ADR-0004).

| ID | Requirement | Proof |
| --- | --- | --- |
| FR-1.1 | One pasted command starts provisioning on a fresh macOS | Release wipe, issue 129 |
| FR-1.2 | The bootstrap installs the Command Line Tools, then clones | Release wipe, issue 129. Before it: `tests/bootstrap_spec.zsh`, installer and clone paths with stubs; sprint 1, issue 8 |
| FR-1.3 | One entry point; a re-run runs the local checkout and never pulls | `tests/bootstrap_spec.zsh`; sprint 1, issue 8; live, issue 127 (the pasted command runs the existing checkout) |
| FR-2.1 | Refuse Intel with a message | `tests/preflight_spec.zsh`; sprint 1, issue 6 |
| FR-2.2 | Refuse a macOS outside the two tiers | `tests/preflight_spec.zsh`; sprint 1, issue 6; live on 26 and 27 |
| FR-2.3 | Ask for the admin password once; Homebrew may ask again | `tests/preflight_spec.zsh`, `tests/sudo_spec.zsh`; sprint 2, issue 3; live |
| FR-3.1 | `.env` holds the three keys, is ignored, and is documented | `.gitignore`, `.env.example`; sprint 1, issue 1; `tests/inputs_spec.zsh` |
| FR-3.2 | One stop asks for every missing key; no stop when all are set | `tests/inputs_spec.zsh`; sprint 3, issue 37; live |
| FR-3.3 | The computer name sets every name; the hostnames derive from it | `tests/inputs_spec.zsh`; sprint 3; live |
| FR-3.4 | Editing `.env` and re-running applies the new value | `tests/inputs_spec.zsh`, `tests/identity_spec.zsh`; sprint 3; sprint 7 |
| FR-3.5 | `.env` holds no secrets; both secrets live in the Keychain | `tests/inputs_spec.zsh`; sprint 3; sprint 7 |
| FR-5.1 | Warn when FileVault is off; never enable it | `tests/security_spec.zsh`; sprint 2, issue 5; live |
| FR-5.2 | Turn on the application firewall | `tests/security_spec.zsh`; sprint 2, issue 4; live |
| FR-6.1 | Install every item in §8.1 | `tests/brew_spec.zsh`; sprint 4, issue 4; live |
| FR-6.2 | One manifest lists all packages | `Brewfile`; `tests/brew_spec.zsh`; sprint 4, issue 4 |
| FR-6.3 | Homebrew installed and usable from the user's shell | `tests/brew_spec.zsh`, `tests/shell_startup_spec.zsh`; sprint 4; sprint 6, issue 2 |
| FR-7.1 | Node 22, 24 and 26 through mise | `home/.config/mise/config.toml`; `tests/runtimes_spec.zsh`; sprint 5; live |
| FR-7.2 | Python 3.12 and 3.14 through mise | `home/.config/mise/config.toml`; `tests/runtimes_spec.zsh`; sprint 5; live |
| FR-7.3 | Global defaults in mise's config; mise active in every shell | `tests/shell_startup_spec.zsh`; sprint 6, issue 2, live `node` and `python3` in a new shell |
| FR-7.4 | uv uses mise's interpreters and never downloads its own | `home/.config/uv/uv.toml`; `tests/dotfiles_spec.zsh`; sprint 6, issue 1, live `uv python find 3.12` |
| FR-7.5 | A uv project's environment activates on entry | `home/.config/mise/config.toml`; `tests/runtimes_spec.zsh`; sprint 5 |
| FR-8.1 | zsh with antidote, starship and zoxide in new shells | `tests/shell_startup_spec.zsh`, `tests/dotfiles_spec.zsh`; sprint 6, issue 2, live in a new Ghostty window |
| FR-8.2 | Config files are linked, not copied | `tests/dotfiles_spec.zsh`; sprint 6, issue 1; live |
| FR-8.3 | A file in the way is backed up with a `WARN` | `tests/dotfiles_spec.zsh`; sprint 6, issue 1; live |
| FR-8.4 | VS Code installed only; Settings Sync noted in the Brewfile | `Brewfile`; no VS Code file under `home/`; sprint 4 |
| FR-8.5 | Neovim and Ghostty configs linked | `tests/config_headers_spec.zsh`, `tests/dotfiles_spec.zsh`; sprint 6, issue 3 |
| FR-8.6 | Each §8.3 file holds its header and required block only | `tests/config_headers_spec.zsh`; sprint 6, issue 3, live start of each tool |
| FR-9.1 | A per-machine SSH key, its comment naming the computer | `tests/identity_spec.zsh`; sprint 7; live |
| FR-9.2 | Browser login to GitHub | `tests/identity_spec.zsh`; sprint 7; live |
| FR-9.3 | Key registered for authentication and signing, once | `tests/identity_spec.zsh`; sprint 7; live |
| FR-9.4 | git name, no-reply email and SSH signing | `tests/identity_spec.zsh`; sprint 7 review, a commit shows **Verified** |
| FR-9.5 | Passphrase at generation, stored in the Keychain | `tests/identity_spec.zsh`, `tests/shell_startup_spec.zsh`; sprint 7, spike S-8 |
| FR-10.1 | Apply every §8.4 setting | `macos/defaults.conf`; `tests/defaults_spec.zsh`; sprints 8 and 9 |
| FR-10.2 | A setting is done when its line reads `CHANGED` with `verified`, or `OK`, on 27 | `tests/defaults_spec.zsh`; sprint 9 review on macOS 27 |
| FR-10.3 | Restart the Dock and Finder; logout notices in the summary | `tests/defaults_spec.zsh`, `tests/provision_spec.zsh`; sprints 8 and 9 |
| FR-10.4 | Create `~/Desktop/Screenshots` if missing | `tests/defaults_spec.zsh`; sprint 1, issue 7; live |
| FR-12.2 | Homebrew upgrades every run; `--upgrade` upgrades runtimes | `tests/brew_spec.zsh`, `tests/runtimes_spec.zsh`; sprints 4 and 5; live, issue 127 |
| FR-13.1 | Setup notes in the Brewfile; one pointer line at exit 0 | `Brewfile`; `tests/provision_spec.zsh`; sprint 4, issue 5; live |
| FR-14.1 | Check first; change only what differs | `tests/converge_spec.zsh` and every module spec; live second run |
| FR-14.2 | Nothing undeclared is removed or changed | `tests/converge_spec.zsh`, `tests/dotfiles_spec.zsh`, `tests/brew_spec.zsh`, `tests/security_spec.zsh` |
| FR-14.3 | An interrupted run converges when re-run | `tests/provision_spec.zsh` (Ctrl-C ends the run cleanly); every apply is safe to repeat (architecture §6); live re-runs after failures in sprints 4 and 6 |
| FR-15.1 | A failure ends with a `FAIL` line naming the step and a remedy | `tests/converge_spec.zsh`, `tests/provision_spec.zsh` |
| FR-15.2 | Terminal output only; no log files | `tests/log_spec.zsh`; `lib/log.zsh` writes to stdout and stderr only |
| FR-15.3 | Every run ends with the summary | `tests/provision_spec.zsh`; sprint 1, issue 5; sprint 4, issue 5 |
| FR-15.4 | Every line follows §8.5, with the passthrough exceptions | `tests/log_spec.zsh`, `tests/converge_spec.zsh`, module specs |
| FR-15.5 | Start and finish headers per module | `tests/log_spec.zsh`; sprint 2, issue 2 |
| FR-15.6 | Compact one-line form for settings | `tests/defaults_spec.zsh`; sprint 8 |
| FR-15.7 | Color only at a terminal without `NO_COLOR` | `tests/log_spec.zsh`, `tests/runtimes_spec.zsh`, `tests/brew_spec.zsh` |
| FR-15.8 | No secret or passphrase in output | `tests/sudo_spec.zsh`, `tests/identity_spec.zsh` |
| M2 | Manual stops on a fresh run ≤ 12 | Release wipe, issue 129 |
