# ADR-0012: Identity stage: SSH key, GitHub login and git identity

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-09 |
| **Deciders** | PO (gh in the run, passthrough, the email line), tech lead (key, Keychain loading, item order, checks, template) |
| **Related** | Sprint 7 decisions D1 to D5; issue 80 decisions 1 to 5; spike S-8; FR-3.4, FR-3.5, FR-8.6, FR-9.1–FR-9.5, FR-14.2, FR-14.3, FR-15.2, FR-15.4, FR-15.8, FR-16.1, NFR-3, M2; CR-18, CR-19, CR-29, CR-30, CR-31; ADR-0004, ADR-0007, ADR-0009, ADR-0010, ADR-0011 |

## Context

- FR-9 names outcomes: a key per Mac, a browser login, the key registered twice, a git identity with SSH signing, and the passphrase in the Keychain. It names no tool, no key path and no output rule (D1, D2).
- The Mac today *(S-8, run)*:
  - one key, `~/.ssh/id_rsa`, RSA with no passphrase;
  - no Ed25519 key and no `~/.ssh/config`;
  - `~/.gitconfig` sets `user.name` and `user.email`;
  - no commit signing;
  - gh not installed.
- macOS does not load Keychain passphrases into the agent at login. git signs through `ssh-keygen -Y sign`, which never reads the Keychain or `~/.ssh/config`. Without something that loads the key at login, a commit after a logout asks for the passphrase or fails *(S-8, run)*.
- git reads `~/.config/git/config` before `~/.gitconfig`, so a value in `~/.gitconfig` wins. FR-14.2 forbids changing that file (D4).
- GitHub marks a commit **Verified** only when its email belongs to the account that holds the signing key. `.env` accepts any no-reply address (CR-25), so a typo passes the prompt (D5).
- FR-15.4 lets only Homebrew's and mise's output through, and two of this stage's tools prompt on the terminal (D2).

**Sources.**
- *(S-8, run)*: checked on the Mac by spike S-8, on macOS 26.6.2, with Apple's OpenSSH 10.3p1, Homebrew's git 2.56.1 and Apple Git 2.50.1.
- *(OpenSSH-354.0.3)*: read in Apple's OpenSSH source at that tag.
- *(gh 2.106.1)*: read in gh's source at that tag. gh was not installed on the Mac, so no gh fact has been run. Issue 4 runs them, and a fact that turns out different is corrected here under working agreements §6.

## Decision

**Tools (D1).**

- `gh` logs in to GitHub and registers the key. It is a Brewfile entry, so the `brew` stage installs it before `identity` runs (CR-29).
- The SSH tools are Apple's, called by full path: `/usr/bin/ssh-keygen` and `/usr/bin/ssh-add`. Homebrew's OpenSSH has no `--apple-*` flags *(S-8, run)*.
- git is the first `git` on `PATH`. Homebrew's 2.56.1 and Apple's 2.50.1 both sign with SSH, which needs 2.34 or later *(S-8, run)*.
- In check mode on a fresh Mac, gh is not installed yet. The GitHub items then print one `NOTE`, `checked once gh is installed`, as the runtimes stage does for mise. In a normal run a missing gh is one `FAIL`.

**Order.** The items run in PRD §7 order:

1. GitHub login.
2. The email check (D5). It is a check, not a managed item.
3. SSH key.
4. Registration as an authentication key.
5. Registration as a signing key.
6. Identity file, then the effective-value checks (D4).

A `FAIL` from the login, the email check or the SSH key ends the stage with return 1. Every later item depends on the account, the address or the key (issue 82 decision 3).

**GitHub login (FR-9.2; issue 80 decision 4).**

- Check: `gh auth status --hostname github.com --json hosts`, filtered by gh's own `--jq` option, so zsh never parses JSON. Logged out, gh prints `{"hosts":{}}` and exits 0. Logged in, each account carries `state`, `active`, `login`, `tokenSource` and `scopes` *(gh 2.106.1)*.
- The login is in the desired state when the active github.com account has:
  - `state` set to `success`;
  - `tokenSource` set to `keyring`;
  - `write:public_key` and `write:ssh_signing_key` among its `scopes`.
- Apply when logged out, through `converge --passthrough`:

  ```
  gh auth login --hostname github.com --git-protocol ssh --web --skip-ssh-key --scopes write:public_key,write:ssh_signing_key
  ```

  These flags leave no question. gh prints a one-time code and waits for Enter before it opens the browser *(gh 2.106.1)*. That wait is the FR-9.2 stop.
- Apply when logged in without both scopes, also through `--passthrough`:

  ```
  gh auth refresh --hostname github.com --scopes write:public_key,write:ssh_signing_key
  ```

  It opens the browser again, which makes one stop.
- The scopes are `write:` ones, not `admin:`. `write:public_key` creates and lists authentication keys. `write:ssh_signing_key` creates signing keys, and gh treats a `write:` scope as also granting `read:`. The `admin:` scopes would also allow deleting keys, which the run never does *(gh 2.106.1; GitHub REST API docs)*.
- A token whose `tokenSource` is not `keyring` is one `FAIL`. gh fell back to its own config file, and CR-29 puts the token in the Keychain. Remedy: `run gh auth logout, check that the login Keychain is unlocked, then re-run`.
- A `state` other than `success` is one `FAIL` (issue 82 decision 2):
  - `timeout`: github.com did not answer. Remedy: `check the network connection, then re-run`.
  - any other value: GitHub no longer accepts the token. Remedy: `run gh auth logout --hostname github.com, then re-run`. The next run then logs in through the usual stop.
- Verify: the check again.

**Email check (D5; issue 80 decision 3).**

- The stage reads `gh api user --jq '.id, .login'` and builds `<id>+<login>@users.noreply.github.com`.
- It compares that address with `INPUTS[GIT_AUTHOR_EMAIL]`.
  - Equal: one `OK` in CR-19's form, `<value> — <verdict>`. The value names the account, not the address, as in `bacon's no-reply address — verified`, because the address holds the account ID (issue 82 decision 1).
  - Different: one `FAIL` that shows the expected address, with the remedy `set GIT_AUTHOR_EMAIL in .env to it, then re-run`.
- `.env` stays the source of truth (FR-3.4). The stage never writes it (ADR-0010).
- In check mode with gh logged out, the address cannot be built. The check prints one `NOTE`, `checked once gh is logged in`.

**SSH key (FR-9.1, FR-9.5).**

- The key is Ed25519, at `~/.ssh/id_ed25519`. Its comment is `INPUTS[COMPUTER_NAME]` as written.
- The path is free on this Mac, so the first run creates the key there and leaves `~/.ssh/id_rsa` alone (FR-14.2) *(S-8, run)*.
- Check, in this order:
  1. When neither `id_ed25519` nor `id_ed25519.pub` exists, the state is `missing`, unless `ssh-add -l` exits 2: then step 5's `FAIL` comes first, so no passphrase is typed for a key the agent cannot take (issue 81 decision 3).
  2. When only one of the two exists, the check prints one `FAIL` naming the file it found, with the remedy `restore the other file or move this one aside, then re-run`. The program never overwrites a key file.
  3. `/usr/bin/ssh-keygen -y -P '' -f ~/.ssh/id_ed25519` exits 0 for a key with no passphrase. That is one `FAIL`, with the remedy `ssh-keygen -p -f ~/.ssh/id_ed25519, then re-run` (FR-9.5). A protected key makes it exit 255 with "incorrect passphrase supplied to decrypt private key" *(S-8, run)*. The check passes an empty passphrase only, never a real one.
  4. When the agent at `SSH_AUTH_SOCK` lists the key's fingerprint, the state is `present`. The fingerprint comes from `ssh-keygen -l -f`, and the list from `ssh-add -l`. Otherwise the state is `not loaded from the Keychain`.
  5. When `ssh-add -l` exits 2, no agent is reachable. That is one `FAIL`, with the remedy `run from a terminal window on the Mac, then re-run` *(S-8, run)*.
- Apply runs through `converge --passthrough`. It first prints one `ACTION` line saying what will be asked.
  - State `missing`: when `~/.ssh` does not exist, the apply first creates it with mode 700, because `ssh-keygen -f` does not *(OpenSSH 9.6p1, run in the container; issue 81 decision 2)*. The apply then runs `ssh-keygen -q -t ed25519 -C <COMPUTER_NAME> -f ~/.ssh/id_ed25519`, which asks for the new passphrase twice. It then runs `ssh-add --apple-use-keychain ~/.ssh/id_ed25519`, which asks once more and stores the passphrase in the Keychain. That makes three typings in one stop (M2) *(S-8, run)*.
  - State `not loaded from the Keychain`: the apply runs only `ssh-add --apple-use-keychain`. With the passphrase already stored, it loads the key without asking *(S-8, run)*. Otherwise it asks once and stores the passphrase. A first run interrupted between the two tools therefore converges on the next run (FR-14.3).
  - The passphrase goes only into the tools' own prompts, which do not echo. Our code never reads it, never passes it as an argument and never writes it to a file (FR-15.8, D2).
- Verify: the check again.
- **Limit.** The check proves the key is in the agent, not that its passphrase is in the Keychain. The Keychain item lives in the data-protection Keychain, which `security` cannot see. Only `ssh-add` reaches it *(S-8, run; OpenSSH-354.0.3)*. The proof is the login line below: after a logout, the key is in the agent because that line loaded it from the Keychain. Issue 3's live check covers this.

**Surviving a logout (issue 80 decision 1, CR-31).**

- `home/.zprofile` gains one line. When an agent is reachable, it runs `/usr/bin/ssh-add --apple-load-keychain -q`.
- That command loads every key whose passphrase is stored. It never asks for a key with no stored passphrase, and it does nothing to a key already loaded *(S-8, run; OpenSSH-354.0.3)*.
- Every login shell runs the line, so every new Ghostty window does. A GUI git client used before any terminal opens still asks once.
- There is no `~/.ssh/config`. `UseKeychain` and `AddKeysToAgent` act only during an `ssh` connection, after the server accepts the key, so they never help signing *(S-8, run; OpenSSH-354.0.3)*.

**Registration (FR-9.3).** There are two items, `authentication` and `signing`.

- Check: `gh ssh-key list`. When its output is not a terminal, each line holds title, key, added, ID and type, separated by tabs, with no header. An empty list prints nothing *(gh 2.106.1)*.
- An item is in the desired state when a line has its type and the same key type and base64 text as `~/.ssh/id_ed25519.pub`. Titles and key comments are ignored.
- Apply: `gh ssh-key add ~/.ssh/id_ed25519.pub --type <type> --title <COMPUTER_NAME>`. Its output is captured, because it asks nothing.
- Verify: the check again (CR-18).
- In check mode while the login is not in its desired state, logged out or without the key scopes, each registration is one `DIFF` saying it cannot be confirmed. `gh ssh-key list` is not called (issue 82 decision 3).
- When `gh ssh-key list` fails, the registration is one `FAIL` quoting gh, and no key is added. Adding without the list could add the key twice.

**Identity file (FR-9.4, ADR-0007; issue 80 decision 5).**

- `templates/git-identity.tmpl` is git config text with three placeholders: `{{GIT_AUTHOR_NAME}}`, `{{GIT_AUTHOR_EMAIL}}` and `{{SIGNING_KEY}}`. There are no others.
- Rendering uses zsh pattern substitution, one placeholder at a time. Nothing is passed to `eval`, and nothing inside a value is expanded.
- Each value is written as a git config quoted string: the value goes inside double quotes, and every `\` and `"` in it gets a `\` in front. Without the quotes, a name holding `#` or `;` would be cut off at a comment. `.env` values never hold a newline (ADR-0010).
- If any `{{` is left after substitution, the stage prints one `FAIL` naming the placeholder and writes nothing.
- `{{SIGNING_KEY}}` becomes the absolute path of `~/.ssh/id_ed25519.pub`.
  - With the key in the agent, git signs without asking.
  - With the agent empty, a commit asks for the passphrase instead of failing, as a `key::` literal would *(S-8, run)*.
- The text is written to `~/.config/git/identity` through a temporary file in the same folder and a rename, as ADR-0010 does for `.env`.
  - The same content is one `OK`.
  - Missing or different content is one `CHANGED` after a read-back.
- The file is never written inside the checkout. When `~/.config/git` resolves into it, the check reports that, and the apply refuses with one `FAIL` and writes nothing. A folder where the file belongs is one `FAIL` too (issue 83 decision 2).

**Effective git values (D4).**

- After the identity file is written, the stage reads each setting it owns as git's effective value, with its origin: `git config --show-scope --show-origin --get <key>`. It runs from `/`, so no repository's own `.git/config` takes part *(S-8, run)*.
- The owned settings:
  - `user.name`, `user.email` and `user.signingkey`, from the identity file;
  - `gpg.format` and `commit.gpgsign`, from the linked `home/.config/git/config`.
- A value whose origin is one of those two files is one `OK`. The line names the key and the file, not the value.
- A value from any other file, such as `~/.gitconfig`, is one `FAIL`. The line names the key, the value found and the file, with the remedy `remove it from that file, then re-run`. That file is never changed (FR-14.2).
- A setting no file sets is one `FAIL` in a normal run, with the remedy to check that `~/.config/git/config` links into the repo and includes the identity file. In check mode, where nothing has been written yet, it is one `NOTE`, `checked once the run has written it`. A value from another file is a `FAIL` in check mode too (issue 83 decision 1).

**Check mode (FR-16.1).**

- Every item runs its check only. No browser opens, and nothing is generated, asked or written.
- Each item that differs is one `DIFF`.
- With gh logged out, the output is:
  - one `DIFF` for the login;
  - one `NOTE` for the email check;
  - one `DIFF` per registration, saying it cannot be confirmed.

**A run without a terminal.**

- Three applies need a stop: the login, the scope refresh and the key.
- Before any of them, when stdin is not a terminal, the stage prints one `ACTION` line naming what needs a terminal and returns 2 (`bail`, `docs/architecture.md` §6).
- Items before that point have already run.

**Output (D2, CR-30).**

- The applies of the login, the scope refresh and the key run through `converge --passthrough`. gh's output and the SSH tools' prompts reach the terminal unmodified, between the module's start and finish headers.
- Each manual stop is one item, reported after the tools return.
- Every other gh, ssh and git call is captured, as for any item.

## Rejected alternatives

- **Our own OAuth device flow with `curl`** (D1 B). It needs a registered OAuth app and our own token storage.
- **An `ACTION` line asking the user to paste the key into github.com** (D1 C). It adds stops and cannot check FR-9.3's "skip if already registered".
- **Our own `read -s` passed to `ssh-keygen -N`** (D2 B). It puts the passphrase in our code and in the process list.
- **Capturing gh's output and re-logging the one-time code as `ACTION`** (D2 C). That parses wording gh does not promise to keep.
- **A LaunchAgent for the login-time load** (issue 80 decision 1 B). It covers GUI apps too, but it is one more managed file, and nobody checked whether it reaches the login agent's socket.
- **`~/.ssh/config` with `UseKeychain` and `AddKeysToAgent`.** It does nothing for signing *(S-8, run)*.
- **`user.signingkey` as a `key::` literal.** With the agent empty, a commit fails instead of asking *(S-8, run)*.
- **Parsing gh's text output** (issue 80 decision 4 B). D2 already rejected relying on gh's wording.
- **`@KEY@` placeholders** (issue 80 decision 5 B). They work the same way and are harder to spot.
- **`${KEY}` placeholders.** They look like shell and invite `eval`.
- **Moving `~/.gitconfig` aside** (D4 B), which FR-14.2 forbids.
- **Writing `~/.gitconfig` in place of the XDG path** (D4 C). That reverses ADR-0007's layout.
- **A `WARN` for an email mismatch** (D5 B). The run would finish green with commits GitHub cannot verify.
- **Rewriting `.env` from the API** (D5 C). That overwrites a value the user wrote (ADR-0010).
- **An email `FAIL` that names only the username** (issue 80 decision 3 B). The user would have to look the address up.

## Consequences

- A fresh run has two stops here: the GitHub login, and the SSH passphrase, typed three times. Architecture §4's count stays at six. A login that lacks the key scopes adds one stop on a later run.
- On this Mac, the first run with issue 5's git config prints one `FAIL` for `user.name` and one for `user.email`, both naming `~/.gitconfig`, until the stakeholder removes those two lines *(S-8, run)*.
- `~/.ssh/id_rsa` stays. Agent keys are offered first, so with the new key loaded, `ssh` uses it.
- gh stays installed (A6). Its token lives in the Keychain (CR-29).
- The GitHub account ID can reach the terminal in two lines only: the D5 `FAIL`, and a D4 `FAIL` for `user.email`. Both show the user's own value, and no log file is written (FR-15.2). The ID never reaches the repo, a fixture or a commit message (NFR-3).
- Every check reads captured output, so each is fixture-tested with S-8's fixtures (ADR-0004).
- Sprint 8 repeats the live checks on macOS 27 (DEC-37).

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 1.0 | 2026-12-09 | Accepted (sprint 7, issue 80; sprint 7 decisions D1 to D5 and issue 80 decisions 1 to 5). |
| 1.1 | 2026-12-09 | SSH key: the agent is checked before a key is generated, and a missing `~/.ssh` is created with mode 700 (issue 81 decisions 2 and 3). |
| 1.2 | 2026-12-09 | A key `FAIL` ends the stage; login states other than `success`; the email `OK` names the account, not the address; registrations in check mode without the key scopes, and when the list fails (issue 82 decisions 1 to 3). |
| 1.3 | 2026-12-10 | Identity file: never inside the checkout. Effective values: a setting no file sets, in both modes (issue 83 decisions 1 and 2). |
