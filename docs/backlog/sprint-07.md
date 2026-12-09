# Sprint 7 backlog — Git, SSH and GitHub

| | |
| --- | --- |
| **Status** | Draft 0.2, **accepted** by PO, 2026-12-09 |
| **Milestone** | `Sprint 7 — Git, SSH and GitHub` |
| **Goal** | A commit made on this Mac shows as **Verified** on GitHub, and `ssh -T git@github.com` authenticates. (Release plan goal, plus the second half of FR-9's acceptance.) |
| **How to use this file** | Create the milestone and issues by hand, as described in `docs/backlog/sprint-01.md`. New label needed: `epic/identity`. |

## Decisions

| ID | Question | Decision | Owner |
| --- | --- | --- | --- |
| D1 | FR-9.2 asks for a browser login and FR-9.3 for key registration through the GitHub API. Nothing in §8.1 or the Brewfile can do either. A6 names the GitHub CLI as an example of tooling the run may install for itself, but no document says the run uses it. | **A, decided 2026-12-09.** `gh` joins the Brewfile and §8.1 (CR-29, issue 2). The `brew` stage installs it before `identity` runs (architecture §4). `gh auth login --web` is the login, and `gh ssh-key add` registers the key twice: `--type authentication` and `--type signing`. gh keeps its token in the macOS Keychain, so FR-3.5's "the only secret in v1" becomes false and CR-29 corrects it. Rejected: B, our own OAuth device flow with `curl`, which needs a registered OAuth app and our own token storage; C, an `ACTION` line telling the user to paste the key into github.com, which adds stops and cannot check FR-9.3's "skip if already registered". | PO (CR-29), tech lead |
| D2 | Two of this sprint's prompts belong to other programs. `ssh-keygen` asks for the passphrase on the terminal (FR-9.5), and `gh auth login --web` prints a one-time code the user must read. FR-15.4 lets only Homebrew's and mise's output through. | **A, decided 2026-12-09.** CR-30 extends FR-15.4's exception to the passphrase prompts of `ssh-keygen` and `ssh-add`, and to `gh auth login`. Each is one item, reported after the tool returns, as `converge --passthrough` already does. `ssh-keygen` reads the passphrase without echo, so FR-15.8 holds. Rejected: B, our own `read -s` passed to `ssh-keygen -N`, which puts the passphrase in our code and in the process list; C, capturing gh's output and re-logging the code as `ACTION`, which parses wording gh does not promise to keep. | PO |
| D3 | Spikes are read-only (release plan, ADR-0004). One question this sprint cannot answer without a write: after a reboot, does a commit get signed without a passphrase prompt? That needs a passphrase in the Keychain. | **A, decided 2026-12-09.** Spike S-8 may add one Keychain item for a throwaway key in a temporary folder, and removes it before it ends. The findings file records the item's name and the removal. The real key, `~/.ssh`, git config and the GitHub account are read only. Rejected: B, answering from documentation alone, which leaves the sprint goal to the first live run of issue 4; C, using the real key, which changes the stakeholder's working setup during a spike. | PO |
| D4 | git reads `~/.config/git/config` first and `~/.gitconfig` after it, so any value in `~/.gitconfig` wins. If the Mac already has a `~/.gitconfig` with `user.email` or signing settings, our files are correct and git still ignores them. FR-14.2 forbids changing that file. | **A, decided 2026-12-09.** Each git setting the `identity` stage owns is verified by reading git's effective value with its origin, never the file the stage wrote. A value set elsewhere is one `FAIL` naming the key, the value found and the file it came from, with the remedy "remove it from that file, then re-run". The file is left untouched. Rejected: B, moving `~/.gitconfig` aside, which FR-8.3 does not cover and FR-14.2 forbids; C, writing `~/.gitconfig` instead of the XDG path, which reverses ADR-0007's layout. | Tech lead |
| D5 | GitHub marks a commit **Verified** only when its email belongs to the account that holds the signing key. `.env` accepts any address ending in `@users.noreply.github.com` (CR-25), so a typo in the ID or username passes the prompt and fails the sprint goal silently. | **A, decided 2026-12-09.** After the login, the stage builds the account's no-reply address from `gh api user` and compares it with `GIT_AUTHOR_EMAIL`. A mismatch is one `FAIL` showing the expected address, with the remedy "set `GIT_AUTHOR_EMAIL` in `.env` to it, then re-run". `.env` stays the source of truth (FR-3.4): the stage never rewrites it. No CR: FR-9.4 already requires the no-reply address of the account. Rejected: B, a `WARN`, which lets the run finish green with unverifiable commits; C, rewriting `.env` from the API, which overwrites a value the user wrote (ADR-0010). | Tech lead |

## Before the sprint starts

- The tech lead runs spike S-8 (issue 1) first. Its inventory of the Mac decides what the first live run of issues 3 to 5 creates and what it leaves alone.
- The tech lead notes any commit-signing setup in use today. Issue 5's live run turns on signing for every commit on this Mac, and from then on a commit without a working key fails.

## What this sprint changes on the Mac

- `gh` is installed by the Brewfile and logged in to github.com. Its token lives in the Keychain.
- If no SSH key exists at the path ADR-0012 names, one is generated with a passphrase the user types, and the passphrase is stored in the Keychain (FR-9.1, FR-9.5). An existing key is kept.
- The public key is registered on the GitHub account twice: for authentication and for signing (FR-9.3).
- `~/.config/git/config` becomes a link into the repo (ADR-0007), and `~/.config/git/identity` is written from `templates/git-identity.tmpl` and `.env`. Every commit is signed with the SSH key from then on (FR-9.4).
- `~/.gitconfig`, if present, is never changed (D4).

## Consequences of developing on macOS 26

As in sprints 2 to 6: every run prints the tolerated-tier `WARN`, and the live checks repeat on macOS 27 in sprint 8 (DEC-37). Fixtures captured this sprint carry the macOS version and the tool version in their file names.

## Suggested order

1 → 2 → 3 → 4 → 5. The spike answers questions the ADR records (issue 2). The key (issue 3) needs no network and no login. Registration (issue 4) needs both the key and the login. The git config (issue 5) comes last because it turns on signing the moment the `dotfiles` stage links it: merged earlier, it would break every commit the tech lead makes before the key is registered.

Inside the `identity` stage, items run in PRD §7 order: GitHub login, SSH key, key registration, identity file.

## Issues

### Issue 1: Spike S-8 — SSH key, Keychain, git signing and gh on this Mac
- **Labels:** type/spike, epic/identity
- **Milestone:** Sprint 7 — Git, SSH and GitHub

**Questions**
1. What exists on the Mac today: SSH keys and their comments, whether each has a passphrase, `~/.ssh/config`, keys loaded in the agent, `~/.gitconfig` and `~/.config/git/`, and `gh` with its login state?
2. With a passphrase stored through `ssh-add --apple-use-keychain`, does a signed commit after a reboot or a logout ask for the passphrase? Test both `user.signingkey` as a path to the `.pub` file and as a `key::` literal. Is `~/.ssh/config` with `UseKeychain yes` and `AddKeysToAgent yes` needed, and does it help signing, which goes through `ssh-keygen -Y sign` rather than `ssh`?
3. How many times does the user type the passphrase from generation to Keychain storage, and can the count be one stop (FR-9.5)?
4. Which `gh auth login` flags give a browser login with no further questions and with the scopes `gh ssh-key add` needs for both key types? What do `gh auth status`, `gh api user` and `gh ssh-key list` print, logged in and logged out?
5. Which git version runs by default: `/usr/bin/git` or Homebrew's? Both must support SSH signing (git 2.34 or later).

**Time-box.** One working session.

**Limits (D3).** Read-only on the Mac, except one Keychain item for a throwaway key in a temporary folder, removed before the spike ends. No change to `~/.ssh`, git config or the GitHub account. A throwaway key is never registered on GitHub.

**Output**
- `docs/spikes/S-8-identity.md`: the answers, the probe script, and a recommendation for the key path, the `~/.ssh/config` question and the gh flags.
- Fixtures in `tests/fixtures/` for every command output a module will parse, with the GitHub account ID and any email replaced by placeholders (NFR-3).

**Acceptance criteria**
- [ ] Every question above has an answer backed by captured output or a cited document.
- [ ] The findings file records the Keychain item's name and that it was removed.
- [ ] No fixture contains the account ID, an email address or a private key (NFR-3).
- [ ] `scripts/check` passes.

### Issue 2: ADR-0012 and PRD v1.8 for the identity stage
- **Labels:** type/chore, epic/release
- **Milestone:** Sprint 7 — Git, SSH and GitHub

**Why.** FR-9 names outcomes but no tool, key path or output rule (D1, D2). D4 and D5 add checks that need a written home. S-8's answers become decisions here.

**Proposed text, CR-29 (§8.1, FR-3.5).**
- §8.1, new row: `gh` | CLI | Used by the run to log in to GitHub and register the SSH key (FR-9.2, FR-9.3).
- FR-3.5, second sentence: "The only secret the program creates in v1, the SSH key passphrase, lives in the macOS Keychain (FR-9.5). The GitHub CLI keeps its own login token in the Keychain."

*Reason:* D1.

**Proposed text, CR-30 (FR-15.4).** Append: "Exception: the passphrase prompts of `ssh-keygen` and `ssh-add`, and the output of `gh auth login`, pass through unmodified between the `identity` module's start and finish headers. Each is reported as one item after it returns."

*Reason:* D2.

**Tasks**
- Write `docs/adr/0012-identity-stage.md`: the tools (D1); the key type, path and comment; how the passphrase reaches the Keychain and what makes it survive a reboot (S-8); the order of items; check mode; a run without a terminal; reading effective git values with their origin (D4); the email check (D5); the identity template's placeholder syntax, filled by substitution, never `eval`.
- Add CR-29 and CR-30 to a new `docs/prd-v1.8-change-requests.md`; PO approves or rejects each.
- Merge the approved CRs into `docs/prd.md` as v1.8, in one commit, with a changelog row.
- `docs/architecture.md`: §2 lists the new change-request file and `modules/identity.zsh`; §4's identity row cites ADR-0012 and CR-30, and the expected-stops paragraph is checked against S-8's passphrase count; §7 adds the third passthrough exception; §8 adds the gh token row; §10 adds ADR-0012.
- `docs/release-plan.md`: scope becomes PRD v1.8.
- Upload the changed `docs/` files to the Project.

**Acceptance criteria**
- [ ] ADR-0012 is accepted and listed in architecture §10.
- [ ] `docs/prd.md` is v1.8, and every approved CR in the v1.8 file is marked merged.
- [ ] No document still says the SSH passphrase is the only secret in v1.
- [ ] `scripts/check` passes.

### Issue 3: Identity stage — a per-machine SSH key with its passphrase in the Keychain
- **Labels:** type/story, epic/identity
- **Milestone:** Sprint 7 — Git, SSH and GitHub

**Story.** As the stakeholder, I want each Mac to get its own passphrase-protected SSH key the first time it runs, so that I type the passphrase once and never again.

**Scope.** New `modules/identity.zsh` with `mod_identity_run`, added to `PROVISION_STAGES` between `dotfiles` and `defaults` (architecture §4), and `tests/provision_spec.zsh` updated for the new stage. The key item per ADR-0012. FR-9.1, FR-9.5, FR-15.8, CR-30.

**Acceptance criteria**
- [ ] No key at the ADR-0012 path: one stop generates an Ed25519 key whose comment includes `COMPUTER_NAME`, with the passphrase typed by the user and stored in the Keychain; then one `CHANGED` line after the key is read back (FR-9.1, FR-9.5, CR-18).
- [ ] A key already there: one `OK`, and it is never regenerated or overwritten (FR-14.2).
- [ ] An existing key without a passphrase: one `FAIL` with the remedy `ssh-keygen -p -f <path>, then re-run` (FR-9.5). The check passes an empty passphrase only, never a real one.
- [ ] The passphrase never appears in our output, in an argument list or in a file (FR-15.8).
- [ ] No terminal: the stage bails with one `ACTION` line and returns 2 (architecture §6).
- [ ] Check mode: a missing key is one `DIFF`; nothing is generated (FR-16.1).
- [ ] Fixture tests cover every case above with stubbed `ssh-keygen` and `ssh-add`, using S-8's fixtures.
- [ ] Live on the Mac, as S-8 found: after a logout, `ssh-add -l` or a signing probe needs no passphrase.

### Issue 4: Identity stage — GitHub login and key registration
- **Labels:** type/story, epic/identity
- **Milestone:** Sprint 7 — Git, SSH and GitHub

**Story.** As the stakeholder, I want the run to log me in to GitHub in my browser and register this Mac's key, so that I can push and sign without visiting GitHub's settings.

**Scope.** Two items in `modules/identity.zsh`: the login before the key, and the registration after it (PRD §7). `gh` in the Brewfile with its comment, and its row in `tests/brewfile_spec.zsh`. FR-9.2, FR-9.3, CR-29, CR-30, D5.

**Acceptance criteria**
- [ ] Logged out: one stop runs the browser login with the flags ADR-0012 names; gh's own output passes through; one `CHANGED` after `gh auth status` confirms the login (FR-9.2, CR-30).
- [ ] Logged in with the needed scopes: one `OK`, no browser. Logged in without them: one stop that refreshes the scopes.
- [ ] `GIT_AUTHOR_EMAIL` differs from the account's no-reply address: one `FAIL` showing the expected address, with the remedy to set it in `.env`; `.env` is not written (D5).
- [ ] The key is registered once as an authentication key and once as a signing key; each already registered is one `OK` and is skipped (FR-9.3). Matching is by key content, not by title.
- [ ] Each registration is read back from `gh ssh-key list` before its `CHANGED` line (CR-18).
- [ ] Check mode: logged out is one `DIFF` for the login and one per registration that cannot be confirmed; no browser opens (FR-16.1).
- [ ] No output line, fixture or commit message contains the account ID or the token (NFR-3, FR-15.8).
- [ ] Fixture tests cover every case above, using S-8's fixtures.
- [ ] Live on the Mac: `ssh -T git@github.com` greets the account by name (FR-9 acceptance).

### Issue 5: Shared git config and the generated identity file
- **Labels:** type/story, epic/identity
- **Milestone:** Sprint 7 — Git, SSH and GitHub

**Story.** As the stakeholder, I want git on every Mac to sign each commit with that Mac's key under my name and no-reply address, so that every commit I push shows as Verified.

**Scope.** New `home/.config/git/config` with its FR-8.6 header and required block: SSH signing on for all commits, and an `[include]` of `~/.config/git/identity` (ADR-0007). New `templates/git-identity.tmpl`. The identity item in `modules/identity.zsh` renders the template from `INPUTS` and the key path into `~/.config/git/identity`. The git row joins `tests/config_headers_spec.zsh`. FR-9.4, FR-8.6, NFR-4, D4.

**Acceptance criteria**
- [ ] The `dotfiles` stage links `home/.config/git/config` with no code change (NFR-4, ADR-0007).
- [ ] The identity file holds the author name, the author email and the signing key, filled by substitution, never `eval` (ADR-0012). Missing or different content is one `CHANGED` after a read-back; the same content is one `OK`.
- [ ] The file is written through a temporary file and a rename (as ADR-0010 does for `.env`), and `git status` never shows it (NFR-3).
- [ ] Each owned setting is verified as git's effective value. A value set in another file is one `FAIL` naming the key, the value and its origin; that file is untouched (D4).
- [ ] Editing `GIT_AUTHOR_NAME` in `.env` and re-running updates the identity file (FR-3.4).
- [ ] Check mode: a missing or different identity file is one `DIFF`; nothing is written.
- [ ] The header spec covers the git config (FR-8.6).
- [ ] Live on the Mac: `git config --show-origin --get commit.gpgsign` names the linked file; a commit pushed on a branch shows **Verified** on GitHub.

## Sprint review: what the PO runs

1. `bin/provision --check`: `[identity]` shows one `DIFF` per missing item; no browser opens and no passphrase is asked. Afterwards, `ls -la ~/.ssh ~/.config/git` is unchanged.
2. `bin/provision`: the GitHub login stop and, on a Mac with no key, the passphrase stop; one `CHANGED` per item; `[dotfiles]` links `~/.config/git/config`.
3. `ssh -T git@github.com`: greets the account. It exits 1 even on success, because GitHub offers no shell.
4. Log out and back in. In a new Ghostty window, on a throwaway branch of this repo: `git commit --allow-empty -m "chore: signing check"`. No passphrase prompt.
5. `git push -u origin <branch>`, then open the commit on GitHub: **Verified**. Check the branch commit, not a squash commit on `main`: GitHub signs squash merges with its own key, so those show Verified whatever the Mac does. Delete the branch.
6. `gh ssh-key list`: this Mac's key appears twice, once per type.
7. `bin/provision` again: every identity item `OK`; no stop other than the admin password (M3).

## Suggested follow-ups, not in this sprint

- The check-mode "blocked" outcome for every module (sprint 6 follow-up), still open.
- `gpg.ssh.allowedSignersFile`, so `git log --show-signature` verifies locally. FR-9 asks only for Verified on GitHub.
- `wait_for_user` in `lib/prompt.zsh` is still unused if gh and `ssh-keygen` handle their own waiting. Remove it from architecture §6, or keep it for sprint 9's logout notices.
- Sprint 8: repeat the sprint 7 live checks on macOS 27 (DEC-37).
- Sprint 10: the README explains the two identity stops and what to do on a second Mac (DoD).
- Release wipe: the first run with no key, no gh login and no git config.

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-09 | First draft. |
| 0.2 | 2026-12-09 | Accepted by PO. D1 to D5 decided A. |