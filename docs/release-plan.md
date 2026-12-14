# Release plan — v1

| | |
| --- | --- |
| **Status** | Charter v1.0 — **accepted** by PO, 2026-09-29 |
| **Scope** | PRD v1.11 |

## How to read this plan

- A **sprint** is a small set of commits that leaves the repo runnable and produces a result the PO can see in the terminal. There is no calendar and no velocity tracking.
- An **epic** is a group of related stories. On GitHub, epics are labels (`epic/…`).
- A **spike** is a time-boxed, **read-only** investigation on the stakeholder's Mac. It produces a findings file in `docs/spikes/` and, where useful, captured command output in `tests/fixtures/`. Spikes never change system state, because the test machine is the stakeholder's only Mac (ADR-0004).
- **macOS version:** the Mac stays on macOS 26 through sprint 7 and is upgraded to 27 before sprint 8 (DEC-37, superseding DEC-9). Until then every live run is on the tolerated tier, and fixtures and live checks from sprints 2 to 7 are repeated on 27 after the upgrade.

## Epics

| Epic | Label | Requirements |
| --- | --- | --- |
| E1 Bootstrap and entry point | `epic/bootstrap` | FR-1, CR-6, CR-15 |
| E2 Preflight | `epic/preflight` | FR-2.1–FR-2.3, CR-1 |
| E3 Per-machine identity | `epic/inputs` | FR-3 |
| E4 Security baseline | `epic/security` | FR-5 |
| E5 Packages and apps | `epic/packages` | FR-6, FR-12, FR-13, CR-8, CR-10, CR-11, CR-17 |
| E6 Runtimes | `epic/runtimes` | FR-7, FR-12.2 |
| E7 Shell and dotfiles | `epic/dotfiles` | FR-8, CR-14 |
| E8 Git, SSH and GitHub | `epic/identity` | FR-9 |
| E9 macOS settings | `epic/settings` | FR-10, M4, CR-12, CR-16, CR-33, CR-34 |
| ~~E10 iCloud~~ | — | *Removed by CR-17* |
| E11 Run engine and logging | `epic/engine` | FR-14, FR-15, §8.5, CR-5, CR-9, CR-18 |
| E12 Release and docs | `epic/release` | DoD, M2, M3, NFR-3, NFR-6, CR-4, CR-7 |

## Sprints

### Sprint 1 — Walking skeleton

**Goal:** paste one command and watch a complete, correctly formatted run: preflight, one real managed item, a summary.

The walking skeleton is the thinnest end-to-end path through every layer: loader, entry point, library, one module, summary. Later sprints thicken it; none has to re-architect it.

Stories: see `docs/backlog/sprint-01.md` (10 issues: 1 chore for scaffolding, 1 chore for the quality gate, 6 build stories, 2 spikes).

| Spike | Question | Unblocks |
| --- | --- | --- |
| S-2 | How should the bootstrap install the Command Line Tools on macOS 27? Does a live sudo ticket prevent second prompts from Homebrew? | Sprint 1 bootstrap, sprint 4, ADR-0008 |
| S-6 | Which zsh test framework? | Sprint 1 quality gate |
| ~~S-1~~ | *Cancelled with DEC-3 (no VMs)* | — |
| ~~S-3~~ | *Cancelled by CR-12 and CR-13; FileVault detection moves into its story* | — |
| ~~S-4~~ | *Cancelled by PO; answered from Homebrew docs (ADR-0005)* | — |
| ~~S-5~~ | *Cancelled by CR-17* | — |

### Sprint 2 — Admin rights and the security baseline

**Goal:** our code asks for the admin password once; the firewall is on; FileVault is reported.

Candidate stories:
- Admin password once, plus the sudo keep-alive (FR-2.3, ADR-0008).
- Firewall on (FR-5.2).
- FileVault warning (FR-5.1).

### Sprint 3 — Per-machine identity

**Goal:** a first run asks for per-machine values once; changing `COMPUTER_NAME` renames the Mac.

Candidate stories:
- `.env` loading and a single prompt for missing keys (FR-3.1, FR-3.2).
- Apply the computer name to all three name identifiers (FR-3.3, FR-3.4).

### Sprint 4 — Homebrew and the Brewfile

**Goal:** Homebrew is installed and usable by the run, and the Brewfile converges.

Candidate stories:
- Install Homebrew non-interactively; `brew shellenv` for the run (FR-6.3). The `.zprofile` line is sprint 6 (sprint 4, D2).
- Brewfile module as one logged item with passthrough (FR-6.1, FR-6.2, CR-10, CR-11).
- Brewfile content from §8.1: a setup-note comment on every entry that needs one, and a header with the scope rule and the iCloud reminder (CR-8, CR-17, DEC-21R).
- The `NOTE` pointer line in the summary (FR-13.1).

### Sprint 5 — Runtimes

**Goal:** mise installs every declared runtime and resolves the defaults for the run; the uv config forbids uv's own Python downloads. The new-shell check is sprint 6 (sprint 5, D1).

Candidate stories:
- mise global config with Node 22, 24, 26 and Python 3.12, 3.14, plus defaults (FR-7.1–7.3).
- uv config (FR-7.4); `uv_venv_auto` (FR-7.5); `.python-version` discovery (FR-7.6).
- `--upgrade` for runtimes (CR-11).

### Sprint 6 — Dotfile linking, the shell, and config files

**Goal:** zsh starts with antidote, starship and zoxide active and no errors; every §8.3 file is linked; existing files are backed up with a `WARN`.

Candidate stories:
- Linking engine per ADR-0007 (FR-8.2, FR-8.3).
- `.zshrc` and `.zprofile` with their required blocks, including `brew shellenv` in `.zprofile` (FR-8.1, FR-6.3, CR-14).
- A new shell resolves `node` and `python3` to the mise defaults, and `uv` reads the linked config (FR-7.3, FR-7.4; sprint 5, D1).
- Header-only files for antidote, starship, Ghostty and Neovim (FR-8.5, CR-14).

### Sprint 7 — Git, SSH and GitHub

**Goal:** a commit made on this Mac shows as **Verified** on GitHub.

Candidate stories:
- Per-machine SSH key with a passphrase stored in the Keychain (FR-9.1, FR-9.5).
- GitHub browser login; register the key for authentication and signing (FR-9.2, FR-9.3).
- Shared git config plus the generated identity file (FR-9.4, ADR-0007).

### Sprint 8 — Settings engine and the first areas

**Goal:** the settings manifest converges for Dock, Spaces and Finder, with one compact line per intent.

Candidate stories:
- Upgrade the Mac to macOS 27, before any other sprint 8 story (DEC-37).
- Repeat on macOS 27 the fixture captures and live checks from sprints 2 to 7. Fixtures captured on 26 keep their version-named files; 27 captures are added beside them (DEC-37).
- Spike S-7: on macOS 27, find the working key for each remaining ⚠ Finder row in §8.4. Read-only.
- Parser and engine per ADR-0006; restart the Dock and Finder (FR-10.1, FR-10.3).
- Dock, Spaces and Finder entries (FR-10.2, M4).

### Sprint 9 — Remaining settings

**Goal:** every remaining §8.4 row converges on macOS 27, and the run summary names every setting that needs a logout (FR-10.2, FR-10.3, M4).

Candidate stories:
- The remaining §8.4 areas (FR-10.1, FR-10.2).
- Logout notices in the summary (FR-10.3).
- A key stored with another type than declared warns and is left unchanged (§8.5).

### Sprint 10 — Release

**Goal:** the DoD is met.

Candidate stories:
- README: purpose, design principles, the "update macOS first" instruction, bootstrap command, `--check`, `--upgrade`, expected stops, how to add a package or setting (DoD, CR-13).
- History audit for secrets and personal identifiers (NFR-3).
- Leftovers before the release: drop a prompt helper that was never written from the architecture doc, record check mode's missing "blocked" outcome as a known gap, and align ADR-0004 with CR-34 (sprint 10, D1).
- Walk the DoD on the development Mac and complete the pre-wipe checks, so a gap is found before the wipe (CR-4).
- **The release wipe** (CR-4): back up, wipe, provision from the pasted command, measure M2, and run twice more for M3.

## Risk-driven ordering

- The two remaining spikes come in sprint 1, because the bootstrap and the test gate depend on them.
- Settings come late because Apple changes defaults keys between releases. Settings verification then happens on the final macOS version before release.
- The release wipe comes last because it is the only fresh-install evidence and it costs the stakeholder a machine rebuild.

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-09-28 | First draft. Sprint 0 folded into sprint 1. |
| 1.0 | 2026-09-28 | No content changes; version aligned with the charter. |
| 0.2 | 2026-09-28 | Applied CR-12 to CR-18: 10 sprints; spikes S-3 and S-5 cancelled; E10 removed; E4 renamed. |
| 1.1 | 2026-12-06 | Scope is PRD v1.5. The macOS 27 prerequisite is replaced by DEC-37; sprint 8 gains the upgrade and the repeat verification. Sprint 2 goal follows CR-20. |
| 1.2 | 2026-12-06 | Scope is PRD v1.6 (CR-24 to CR-26, sprint 3 issue 1). |
| 1.3 | 2026-12-07 | Sprint 4 decision D2: `brew shellenv` in `.zprofile` moves to sprint 6; the sprint 4 goal reads "usable by the run". |
| 1.4 | 2026-12-07 | Sprint 5 decision D1: the new-shell check for `node` and `python3` moves to sprint 6; the sprint 5 goal reads "for the run". |
| 1.5 | 2026-12-08 | Scope is PRD v1.7 (CR-27, CR-28). |
| 1.6 | 2026-12-09 | Scope is PRD v1.8 (CR-29 to CR-31). |
| 1.7 | 2026-12-11 | Scope is PRD v1.9 (CR-32). The header still read v1.7 after row 1.6 (sprint 8, issue 92). |
| 1.8 | 2026-12-13 | Scope is PRD v1.10 (CR-33 to CR-35). Sprint 9: the goal and the area stories follow CR-33 and CR-34, with no evidence record; the type warning joins the candidate stories. Spike S-9 was closed unrun (#108), so the plan gains no spike (sprint 9 backlog v0.2; issue 109). |
| 1.9 | 2026-12-13 | Scope is PRD v1.11 (CR-36; issue 116). |
| 1.10 | 2026-12-13 | Sprint 8: the Dock, Spaces and Finder story no longer records effect verification (CR-34). Sprint 10: the leftovers chore (D1) and the DoD walk with the pre-wipe checks join the candidate stories (issues #ISSUE_NO and #DODWALK_NO). |