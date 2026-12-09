# Spike S-8: SSH key, Keychain, git signing and gh on this Mac

| | |
| --- | --- |
| **Issue** | #79 |
| **Date** | 2026-12-09 |
| **Status** | Complete. Probe run on the Mac 2026-12-09; Keychain item removed the same day (see "The Keychain item"). |
| **Related** | FR-3.5, FR-9.1 to FR-9.5, FR-14.2, FR-15.8, NFR-3; ADR-0004, ADR-0007; sprint 7 D1 to D5; issues 2 to 5 of sprint 7 |

## Answers

1. **What is on the Mac.**
   - One key pair, `~/.ssh/id_rsa`: RSA 4096 with **no passphrase**, and its comment is the GitHub no-reply address. There is no Ed25519 key and no `~/.ssh/config`.
   - The login agent holds no keys.
   - `~/.gitconfig` sets `user.name` and `user.email` at global scope. `~/.config/git/` does not exist.
   - No signing setting exists anywhere, so no commit-signing setup is in use today.
   - gh is not installed.
2. **Signing after a logout asks for the passphrase, or fails.** macOS does not load Keychain passphrases into the agent at login, and `ssh-keygen -Y sign` never reads the Keychain or `~/.ssh/config`.
   - With `user.signingkey` as a path to the `.pub` file, `ssh-keygen` falls back to the private key file and asks for the passphrase on every commit.
   - With a `key::` literal, the commit fails with "Couldn't find key in agent".
   - Once something has put the key in the agent, both forms sign with no prompt.

   `UseKeychain yes` and `AddKeysToAgent yes` act only during an `ssh` connection, after the server has accepted the key. So they help signing only after the first `git fetch` or `git push` of the session, never before it.
3. **The passphrase is typed three times, in one stop:** twice for `ssh-keygen` (enter and confirm), once for `ssh-add --apple-use-keychain`. No dialog appears. Fewer typings would need our code to hold the passphrase, which D2 rejected, because Apple's `ssh-keygen` has no Keychain option. FR-9.5's "one manual stop" holds.
4. **gh flags:**

   ```
   gh auth login --hostname github.com --git-protocol ssh --web --skip-ssh-key --scopes write:public_key,write:ssh_signing_key
   ```

   These flags leave no question. What remains is gh printing a one-time code and waiting for Enter before it opens the browser, and that wait is the FR-9.2 stop. gh was not installed, so its output is answered from gh 2.106.1's source, and the gh fixtures are constructed (decision 1 A). Live capture happens in issue 4.
5. **Homebrew's git 2.56.1 runs by default.** `/opt/homebrew/bin/git` comes first on `PATH`, in a login shell too. `/usr/bin/git` is Apple Git 2.50.1. Both are later than 2.34.

## Recommendations for ADR-0012

- **Key path:** `~/.ssh/id_ed25519`. The path is free, so the first run generates the key there and leaves `id_rsa` alone (FR-14.2).
- **`user.signingkey`:** the absolute path to `~/.ssh/id_ed25519.pub`, written by the template. If the agent is empty, a commit then asks for the passphrase instead of failing.
- **Loading the key at login.** FR-9.5 needs something that loads the key into the agent at every login. The candidate is one line, `ssh-add --apple-load-keychain -q`, run at login:
  - It never prompts for keys it has no stored passphrase for.
  - It is a no-op when the key is already loaded.

  Where the line lives is a decision for ADR-0012. Two candidates:
  - `home/.zprofile`: every login shell, so every new Ghostty window.
  - A LaunchAgent: GUI apps too, but one more managed file.
- **`~/.ssh/config`: not needed.** Once the key is loaded at login, `ssh` takes it from the agent. `UseKeychain` and `AddKeysToAgent` add nothing for signing.
- **gh:**
  - Use the login flags above.
  - Use `write:` scopes, not `admin:`. `write:public_key` covers creating and listing authentication keys. `write:ssh_signing_key` covers creating signing keys, and gh treats every `write:` scope as also granting `read:`. The `admin:` scopes would also allow deleting keys, which the run never does.
  - When the scopes are missing, refresh them with `gh auth refresh --hostname github.com --scopes write:public_key,write:ssh_signing_key`. That opens the browser again.
- **Reading gh's state:** `gh auth status --hostname github.com --json hosts` is gh's machine-readable interface. It always exits 0, and the logged-out form is `{"hosts":{}}`. Reading it avoids parsing gh's wording, which is D2's reason for passing gh's output through untouched. The text form is captured as well, in case ADR-0012 decides otherwise.

## Consequences for the rest of sprint 7

- **Issue 5, D4:** `~/.gitconfig` sets `user.name` and `user.email` itself. The first live run of issue 5 therefore reports one `FAIL` per key naming `~/.gitconfig`, until the stakeholder removes the two lines. Plan the removal before that run.
- **Issue 4 and the sprint review, step 3:** `id_rsa` has no passphrase and is probably registered on GitHub, though this was not checked because gh is absent. Agent keys are offered first, so with the new key loaded, `ssh -T git@github.com` should use it. To prove it, step 3 can run `ssh -T -i ~/.ssh/id_ed25519 -o IdentitiesOnly=yes git@github.com`.
- **Architecture §4:** the key stop is one stop with three typings. The expected stop count is unchanged.

## The Keychain item (D3)

- **Name:** a generic password in the data-protection Keychain:
  - service `OpenSSH`;
  - account `<path>` and label `SSH: <path>`, where `<path>` is `$TMPDIR/s8-identity/key/id_ed25519`;
  - access group `com.apple.ssh.passphrases`.

  Source: Apple OpenSSH-354.0.3, `keychain.m` lines 114 to 119.
- **What the probe got wrong:** it looked the item up and deleted it with `security`, which cannot see the data-protection Keychain. Setup's `MISS` and cleanup's `PASS` therefore say nothing. The item did exist: after the logout, `ssh-add --apple-use-keychain` loaded the key with no prompt (case e).
- **Removal:** `s8-remove.zsh` (appendix B) recreates a key with no passphrase at the same path. `ssh-add --apple-load-keychain` adds that key only while an item for the path exists. The script runs that test, deletes the item with `ssh-add -d --apple-use-keychain`, which removes it by path before reading the key file (`ssh-add.c`, `delete_file`), and runs the test again.

**Result on the Mac.**

- **Run 1,** step 1 of the delivery procedure, before the commits: the tech lead ran the script. Its output was not kept, and the tech lead does not remember the `before:` line.
- **Runs 2 and 3,** 2026-12-09 at 14:18 and 14:21: both printed the output below.
- **What this means:** run 1 removed the item, so runs 2 and 3 found nothing before removal and nothing after.
- **Limit:** the presence test was proven only against a stub Keychain in the container, never against an item known to exist on the Mac. Runs 2 and 3 confirm the item is absent only as far as that test is sound. A positive control would need a second throwaway Keychain item, which D3 does not allow, so it was not done.

```
== S-8 Keychain item removal
item: generic password, service OpenSSH, label 'SSH: <path>', account <path>
path: $TMPDIR/s8-identity/key/id_ed25519
before: item NOT found. Removing anyway; report this line.
PASS  after removal: load-keychain no longer finds an item for the path
PASS  $TMPDIR/s8-identity removed
== done 2026-12-09 14:21
```

## Limits of this spike

- macOS 26.6.2, not 27 (DEC-37). Repeat in sprint 8.
- gh was not installed. Every gh fact comes from source, and every gh fixture is constructed.
- The `ssh` side of `UseKeychain` and `AddKeysToAgent` was not run, because a throwaway key cannot be registered on GitHub (D3). It is answered from Apple's source.
- The origin of the `~/.ssh/agent` directory (mode 700) was not established. Nothing in this spike created it.

## Sources

| Source | Pinned at |
| --- | --- |
| Apple OpenSSH: `openssh/keychain.m`, `ssh-add.c`, `sshconnect2.c`, `ssh-keygen.c`, `sshsig.c` | apple-oss-distributions/OpenSSH tag `OpenSSH-354.0.3`, commit `f386b2e9` |
| gh: `pkg/cmd/auth/login/login.go`, `pkg/cmd/auth/shared/login_flow.go`, `internal/authflow/flow.go`, `pkg/cmd/auth/status/status.go`, `pkg/cmd/ssh-key/list/list.go`, `pkg/cmd/root/help.go`, `internal/ghcmd/cmd.go`, `api/client.go` | cli/cli tag `v2.106.1`, commit `9171e63` |
| GitHub REST API, SSH signing keys: create needs `write:ssh_signing_key`, list needs `read:ssh_signing_key`, delete needs `admin:ssh_signing_key` | docs.github.com/en/rest/users/ssh-signing-keys |
| GitHub OAuth scopes: `write:public_key` creates, lists and views public keys | docs.github.com/en/apps/oauth-apps/building-oauth-apps/scopes-for-oauth-apps |

## Question 2 in detail

Each case is one signed empty commit in a throwaway repository, with no user or system git config, and with `gpg.ssh.program` set to `/usr/bin/ssh-keygen`. `SSH_ASKPASS` points at a detector that records the call and refuses, so `asked=yes` means `ssh-keygen` wanted the passphrase.

| Case | Agent | `user.signingkey` | Signed | Asked |
| --- | --- | --- | --- | --- |
| control | none | private key file | no | yes |
| a | login agent, as after a login | `.pub` path | no | yes |
| b | login agent | `key::` literal | no | no: "Couldn't find key in agent" |
| c | none | `.pub` path | no | yes |
| d | none, `HOME` with `UseKeychain yes` and `AddKeysToAgent yes` | `.pub` path | no | yes |
| d | same | `key::` literal | no | no: "Couldn't get agent socket" |
| e | private agent after `ssh-add --apple-use-keychain <key>`, which asked nothing | both | yes | no |
| f | private agent after `ssh-add --apple-load-keychain` | both | yes | no |

Why d matches c, and when `~/.ssh/config` does act:
- Apple's `ssh-keygen.c` and `sshsig.c` contain no Keychain code, and `ssh-keygen` does not read `ssh_config`.
- In `ssh`, the Keychain passphrase is read when an identity file is loaded (`sshconnect2.c` line 1544), and the key is added to the agent right after (line 1608).
- An identity file with a `.pub` beside it is loaded only after the server answers "Server accepts key" (line 743).

## Question 4 in detail

**Prompts each flag removes** (gh 2.106.1):
- `--hostname`: "GitHub.com or Other" (`login.go` line 212).
- `--web`: "web browser or token" (`login_flow.go` line 89).
- `--git-protocol ssh`: the protocol question (line 116), and the HTTPS credential-helper question, which applies only to HTTPS (line 137).
- `--skip-ssh-key`: upload or generate a key, with its passphrase and title (line 150).

gh always requests `repo`, `read:org` and `gist` (`internal/authflow/flow.go` line 46). With a terminal it prints the one-time code and waits for Enter before opening the browser (lines 95 to 101). Without a terminal it prints the URL and does not wait, but the identity stage bails before that point (architecture §6).

**What each command prints:**

| Command | Logged out | Logged in |
| --- | --- | --- |
| `gh auth status --hostname github.com` | stderr "You are not logged into any GitHub hosts. To log in, run: gh auth login"; exit 1 | stdout: host, account, protocol, masked token, "Token scopes" line; exit 0 |
| same with `--json hosts` | stdout `{"hosts":{}}`, same stderr line; exit 0 | stdout one compact JSON line with `state`, `login`, `scopes`, `gitProtocol`, no token; exit 0 |
| `gh api user --jq '.id, .login'` | stderr "To get started with GitHub CLI…" (two lines); exit 4 | the ID and the login, one per line; exit 0 |
| `gh ssh-key list` | same as `gh api`; exit 4 | when output is not a terminal: tab-separated title, key, added, ID, type, no header; nothing at all for an empty list; exit 0 |

When gh is logged in but lacks a scope, `gh ssh-key list` prints `warning:` and a line naming the scope and the `gh auth refresh` command on stderr (`list.go` `printError`, `api/client.go` `generateScopesSuggestion`).

## Fixtures

Listed in `tests/fixtures/README.md` under `ssh-keygen/`, `ssh-add/`, `git/` and `gh/`. Placeholders follow NFR-3: account ID 12345, login bacon, the no-reply placeholder address, and `/var/folders/xx/placeholder/T` for the per-user folder. The only key material in them is the deleted throwaway public key.

## Result on the Mac

Phase logs as the probe printed them, redacted by the probe. Paths under the per-user folder are shown as `$TMPDIR`, and the launchd socket name is shortened. The `== setup` passphrase prompts were shown on the terminal and are listed in answer 3.

```
== inventory (question 1 and 5). Reads only.
macOS 26.6.2, zsh 5.9
Apple ssh: OpenSSH_10.3p1, LibreSSL 3.3.6
ssh-keygen on PATH, in order: /usr/bin/ssh-keygen
ssh-add on PATH, in order: /usr/bin/ssh-add
-- ~/.ssh entries
   drwx------  agent
   -rw-------@  id_rsa
   -rw-r--r--@  id_rsa.pub
   -rw-------@  known_hosts
   -rw-r--r--@  known_hosts.old
-- key id_rsa.pub: 4096 SHA256:REDACTED-1 12345+bacon@users.noreply.github.com (RSA)
   passphrase: none (empty passphrase accepted)
-- ~/.ssh/config: keywords; values shown only for the ones this spike needs
   (no file)
-- ssh -G github.com, the settings that matter here
   identitiesonly no
   identityfile ~/.ssh/id_rsa
   identityfile ~/.ssh/id_ecdsa
   identityfile ~/.ssh/id_ecdsa_sk
   identityfile ~/.ssh/id_ed25519
   identityfile ~/.ssh/id_ed25519_sk
   addkeystoagent false
-- login agent /var/run/com.apple.launchd.<id>/Listeners
   ssh-add -l exit 1
   | The agent has no identities.
-- git config files
   exists: ~/.gitconfig
-- effective git values, with scope and origin (git on PATH, run from /)
   user.name: global  file:/Users/bacon/.gitconfig  Bacon
   user.email: global  file:/Users/bacon/.gitconfig  12345+bacon@users.noreply.github.com
   user.signingkey: (unset)
   gpg.format: (unset)
   gpg.ssh.program: (unset)
   commit.gpgsign: (unset)
   tag.gpgsign: (unset)
   gpg.ssh.allowedSignersFile: (unset)
-- question 5: git
   git on PATH, in order: /opt/homebrew/bin/git, /usr/bin/git, /opt/homebrew/bin/git
   login shell finds: /opt/homebrew/bin/git
-- git-version-usr-bin (exit 0)
   out| git version 2.50.1 (Apple Git-155)
-- git-version-homebrew (exit 0)
   out| git version 2.56.1
-- git-config-show-origin (exit 0)
   out| global  file:$TMPDIR/s8-identity/gitconfig-probe       12345+bacon@users.noreply.github.com
-- gh
   not installed
== inventory done
== setup (question 3)
Type a new throwaway passphrase when asked. Count every passphrase prompt
from here until the line 'passphrase prompts end here'.
== passphrase prompts end here
MISS  no Keychain item found for $TMPDIR/s8-identity/key/id_ed25519
-- ssh-keygen-l (exit 0)
   out| 256 SHA256:/Add+oUhWzRbVYSyIyVXithXPAf6VB4AzEjNT2XSJGA S-8 throwaway (ED25519)
-- ssh-keygen-y-protected (exit 255)
   err| Load key "$TMPDIR/s8-identity/key/id_ed25519": incorrect passphrase supplied to decrypt private key
-- ssh-keygen-y-no-passphrase (exit 0)
   out| ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIN11RZgEq+PT6bjTXclXW2V7P87+uqqgammfk9mnmOm/ S-8 no passphrase
-- ssh-add-l-one-key (exit 0)
   out| 256 SHA256:/Add+oUhWzRbVYSyIyVXithXPAf6VB4AzEjNT2XSJGA S-8 throwaway (ED25519)
-- ssh-add-l-no-identities (exit 1)
   out| The agent has no identities.
-- ssh-add-l-no-agent (exit 2)
   err| Could not open a connection to your authentication agent.
== setup done. Log out, log back in, open a new terminal window, then run: after
== after logout (question 2)
setup ran:              2026-12-09 10:33:31
this login session:     unknown (loginwindow start; must be after setup)
login agent:            /var/run/com.apple.launchd.<id>/Listeners
   login agent | The agent has no identities.
-- control: the private key file, no agent. The detector must fire.
control-key-file-no-agent                    signed=no   asked=yes   (error: Load key "$TMPDIR/s8-identity/key/id_ed25519": incorrect passphrase supplied to decrypt private key?)
PASS  detector works
-- as a fresh login session is: login agent, nothing loaded by us
a-login-agent-pub-path                       signed=no   asked=yes   (error: Load key "$TMPDIR/s8-identity/key/id_ed25519": incorrect passphrase supplied to decrypt private key?)
b-login-agent-key-literal                    signed=no   asked=no   (error: Couldn't find key in agent?)
c-no-agent-pub-path                          signed=no   asked=yes   (error: Load key "$TMPDIR/s8-identity/key/id_ed25519": incorrect passphrase supplied to decrypt private key?)
-- HOME holds an ssh config with UseKeychain yes, AddKeysToAgent yes; no agent
d-ssh-config-pub-path                        signed=no   asked=yes   (error: Load key "$TMPDIR/s8-identity/key/id_ed25519": incorrect passphrase supplied to decrypt private key?)
d-ssh-config-key-literal                     signed=no   asked=no   (error: Couldn't get agent socket?)
-- private agent, then ssh-add --apple-use-keychain for this key only
   ssh-add --apple-use-keychain $TMPDIR/s8-identity/key/id_ed25519 -> exit 0, asked=no
   | Identity added: $TMPDIR/s8-identity/key/id_ed25519 (S-8 throwaway)
e-use-keychain-pub-path                      signed=yes  asked=no
e-use-keychain-key-literal                   signed=yes  asked=no
-- fresh private agent, then ssh-add --apple-load-keychain (every stored key)
   ssh-add --apple-load-keychain -q -> exit 0, asked=no
   private agent | 256 SHA256:/Add+oUhWzRbVYSyIyVXithXPAf6VB4AzEjNT2XSJGA S-8 throwaway (ED25519)
f-load-keychain-pub-path                     signed=yes  asked=no
f-load-keychain-key-literal                  signed=yes  asked=no
== after done. Next: gh
== gh (question 4)
gh not installed. Logged-in fixtures will be constructed (decision 1 A).
== stage: $TMPDIR/s8-out/fixtures
   git/config-show-origin-captured-26.6.2-2.56.1  exit 0  stdout 126 B  stderr 0 B
   git/version-homebrew-captured-26.6.2  exit 0  stdout 19 B  stderr 0 B
   git/version-usr-bin-captured-26.6.2  exit 0  stdout 35 B  stderr 0 B
   ssh-add/l-no-agent-captured-26.6.2-10.3p1  exit 2  stdout 0 B  stderr 58 B
   ssh-add/l-no-identities-captured-26.6.2-10.3p1  exit 1  stdout 29 B  stderr 0 B
   ssh-add/l-one-key-captured-26.6.2-10.3p1  exit 0  stdout 79 B  stderr 0 B
   ssh-keygen/l-ed25519-captured-26.6.2-10.3p1  exit 0  stdout 79 B  stderr 0 B
   ssh-keygen/y-empty-passphrase-none-captured-26.6.2-10.3p1  exit 0  stdout 99 B  stderr 0 B
   ssh-keygen/y-empty-passphrase-protected-captured-26.6.2-10.3p1  exit 255  stdout 0 B  stderr 142 B
== stage done. Next: cleanup
== cleanup
PASS  no Keychain item for $TMPDIR/s8-identity/key/id_ed25519
PASS  $TMPDIR/s8-identity removed
== cleanup done. Next: check
== check: $TMPDIR/s8-out/fixtures
PASS  no personal value, email, token or private key in the staged fixtures
```

## Appendix A: the probe

Run as `/bin/zsh -f "$TMPDIR/s8-probe.zsh" <phase>`, in the order inventory, setup, (log out, log in), after, gh, stage, cleanup, check. Defect found on the Mac: its Keychain lookup and cleanup use `security`, which cannot see the data-protection Keychain (see above). It is kept as run.

**Checked in the container.** `zsh -n` passes. A full run against upstream OpenSSH 9.6p1, with stubs for the Keychain, Apple's `--apple-*` flags, gh, `scutil` and `sw_vers`, passes. Planted personal values never reached a fixture or a log, and `check` fails on planted secrets.

```zsh
#!/bin/zsh -f
# Throwaway probe for spike S-8 (issue 79). Not project code: output goes
# through a redaction filter and print, not lib/log.zsh.
#
# Run the phases in this order, one command each:
#   inventory, setup, (log out, log in), after, gh, stage, cleanup, check
#
# Writes only:
#   $TMPDIR/s8-identity  work folder: throwaway keys, raw captures, repos.
#                        Removed by cleanup.
#   $TMPDIR/s8-out       redacted logs and staged fixtures, kept for review.
#   one Keychain item    made by setup for the throwaway key, deleted by
#                        cleanup (sprint 7, D3).
# Keys are only ever loaded into a private ssh-agent that the probe starts
# and stops. The login agent is only listed (issue 79, decision 3 A).

emulate -R zsh                          # idiom: reset options to zsh defaults at script top level
setopt EXTENDED_GLOB

S8_BIN=${S8_BIN:-/usr/bin}              # Apple's OpenSSH. Homebrew's lacks the --apple-* flags. Overridable for stubs.
TMP=${${TMPDIR:-/tmp}%/}                # idiom: nested expansion, default then strip one trailing slash
WORK=$TMP/s8-identity
OUT=$TMP/s8-out
RAW=$WORK/raw
KEY=$WORK/key/id_ed25519
NOPASS=$WORK/key/id_nopass
LOGIN_SOCK=${SSH_AUTH_SOCK:-}           # the login agent, before anything here changes the variable
PLACEHOLDER_EMAIL=12345+bacon@users.noreply.github.com
AGENT_PID=
AGENT_SOCK=$WORK/agent.sock
PHASE=${1:-}

# ---------------------------------------------------------------- redaction

typeset -ga SECRET_FROM SECRET_TO

# add_secret <value> <placeholder>: values shorter than 3 characters are ignored.
#
# ssh-keygen and ssh-add print a key comment's non-ASCII bytes as octal
# escapes (\342\200\231 for a curly apostrophe), so that form is added too.
#
# Every function starts with emulate -L zsh -o extended_glob: emulate resets
# options to zsh defaults for the function, which turns EXTENDED_GLOB off
# again, and the # and ## patterns below need it.
add_secret() {
  emulate -L zsh -o extended_glob
  (( ${#1} >= 3 )) || return 0
  SECRET_FROM+=( $1 ); SECRET_TO+=( $2 )
  local escaped=$(octal_escape $1)
  [[ $escaped != $1 ]] && { SECRET_FROM+=( $escaped ); SECRET_TO+=( $2 ) }
  return 0
}

# octal_escape <text>: every byte outside printable ASCII written as \ooo.
octal_escape() {
  emulate -L zsh -o extended_glob
  local LC_ALL=C s=$1 out= c i      # C locale: ${s[i]} is one byte, not one character
  for (( i = 1; i <= ${#s}; i++ )); do
    c=${s[i]}
    if [[ $c == [\ -~] ]]; then
      out+=$c
    else
      out+=$(printf '\\%03o' "'$c")  # idiom: printf's "'c" argument is the byte's numeric value
    fi
  done
  print -r -- $out
}

# collect_secrets: the personal values this Mac would leak into output.
collect_secrets() {
  emulate -L zsh -o extended_glob
  SECRET_FROM=(); SECRET_TO=()
  local v
  if (( $+commands[gh] )) && gh auth status --hostname github.com >/dev/null 2>&1 </dev/null; then
    v=$(gh api user --jq .id 2>/dev/null </dev/null)    && [[ $v == <-> ]] && add_secret "$v" 12345   # idiom: <-> matches any whole number
    v=$(gh api user --jq .login 2>/dev/null </dev/null) && add_secret "$v" bacon
  fi
  v=$(cd / && git config --get user.email 2>/dev/null)   && add_secret "$v" $PLACEHOLDER_EMAIL
  v=$(cd / && git config --get user.name 2>/dev/null)    && add_secret "$v" Bacon
  v=$(id -F 2>/dev/null)                                 && add_secret "$v" Bacon
  v=$(scutil --get ComputerName 2>/dev/null)             && add_secret "$v" BaconAir
  v=$(scutil --get LocalHostName 2>/dev/null)            && add_secret "$v" BaconAir
  v=$(scutil --get HostName 2>/dev/null)                 && add_secret "$v" BaconAir
  add_secret "$USER" bacon
}

# tag_of <map-name> <prefix> <value>: a stable numbered placeholder per value,
# so two fixtures that show the same real key still show the same placeholder.
tag_of() {
  emulate -L zsh -o extended_glob
  local map=$WORK/$1.map line n=0
  if [[ ! -d $WORK ]]; then print -r -- "${2}x"; return; fi
  if [[ -f $map ]]; then
    for line in "${(@f)$(<$map)}"; do   # idiom: (@f) splits the file into lines
      (( n++ ))
      if [[ ${line#* } == $3 ]]; then print -r -- "$2${line%% *}"; return; fi
    done
  fi
  (( n++ ))
  print -r -- "$n $3" >> $map
  print -r -- "$2$n"
}

# keep_list: the throwaway keys' own blobs and fingerprints, which stay readable.
typeset -ga KEEP
keep_list() {
  emulate -L zsh -o extended_glob
  local f
  KEEP=()
  for f in $KEY.pub $NOPASS.pub; do
    [[ -f $f ]] || continue
    KEEP+=( ${${(s: :)$(<$f)}[2]} )      # idiom: (s: :) splits on spaces; [2] is the base64 blob
    KEEP+=( ${${(s: :)$($S8_BIN/ssh-keygen -l -f $f 2>/dev/null)}[2]} )
  done
}

# redact_text <text>: prints the text with personal values replaced.
redact_text() {
  emulate -L zsh -o extended_glob
  local text=$1 i
  local -a order
  # Longest values first, so a full email goes before the login inside it.
  if (( $#SECRET_FROM )); then
    order=( ${(f)"$(for i in {1..$#SECRET_FROM}; do print -r -- "${#SECRET_FROM[i]} $i"; done | sort -rn)"} )
    for i in ${order##* }; do            # idiom: ${array##pattern} applies to each element: keep the index
      text=${text//"${SECRET_FROM[i]}"/${SECRET_TO[i]}}   # idiom: a quoted pattern in ${var//pattern/new} matches literally
    done
  fi
  for i in {1..$#KEEP}; do
    (( $#KEEP )) && text=${text//"${KEEP[i]}"/S8KEEP${i}S8}
  done
  text=${text//git@github.com/S8GITHOST}
  # idiom: [[ =~ ]] sets $MATCH to the first match; the loop replaces until none is left.
  while [[ $text =~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' ]]; do
    text=${text//"$MATCH"/S8EMAIL}
  done
  while [[ $text =~ 'AAAA[A-Za-z0-9+/=]{20,}' ]]; do
    text=${text//"$MATCH"/$(tag_of blob AAAA-REDACTED- $MATCH)}
  done
  while [[ $text =~ 'SHA256:[A-Za-z0-9+/]{43}' ]]; do
    text=${text//"$MATCH"/$(tag_of fingerprint SHA256:REDACTED- $MATCH)}
  done
  while [[ $text =~ 'gh[opsur]_[A-Za-z0-9_]{10,}' ]]; do
    text=${text//"$MATCH"/gho_REDACTED}
  done
  text=${text//S8EMAIL/$PLACEHOLDER_EMAIL}
  text=${text//S8GITHOST/git@github.com}
  for i in {1..$#KEEP}; do
    (( $#KEEP )) && text=${text//S8KEEP${i}S8/${KEEP[i]}}
  done
  print -r -- $text
}

# say <text>: print redacted, and append to this phase's log.
say() {
  emulate -L zsh -o extended_glob
  local line
  line=$(redact_text "$*")
  print -r -- $line
  [[ -d $OUT ]] && print -r -- $line >> $OUT/$PHASE.log
}

# ---------------------------------------------------------------- capture

# cap <name> <command...>: run once with no stdin; keep stdout, stderr and the
# exit status raw in $RAW, then print them redacted.
cap() {
  emulate -L zsh -o extended_glob
  local name=$1
  shift
  mkdir -p $RAW
  "$@" > $RAW/$name.out 2> $RAW/$name.err < /dev/null
  print -r -- $? > $RAW/$name.rc
  report $name
}

# in_root <command...>: run the command from /, in a subshell, so no repository config is read.
in_root() { ( cd / && "$@" ) }

report() {
  emulate -L zsh -o extended_glob
  local name=$1 line
  say "-- $name (exit $(<$RAW/$name.rc))"
  if [[ -s $RAW/$name.out ]]; then
    for line in "${(@f)$(<$RAW/$name.out)}"; do say "   out| $line"; done
  fi
  if [[ -s $RAW/$name.err ]]; then
    for line in "${(@f)$(<$RAW/$name.err)}"; do say "   err| $line"; done
  fi
}

# ---------------------------------------------------------------- private agent

agent_start() {
  emulate -L zsh -o extended_glob
  local env_out
  rm -f $AGENT_SOCK
  env_out=$($S8_BIN/ssh-agent -s -a $AGENT_SOCK) || return 1
  # ssh-agent -s prints sh lines such as: SSH_AGENT_PID=1234; export SSH_AGENT_PID;
  AGENT_PID=${${env_out#*SSH_AGENT_PID=}%%;*}   # idiom: strip up to the name, then from the first ; on
  print -r -- $AGENT_PID > $WORK/agent.pid
}

agent_stop() {
  emulate -L zsh -o extended_glob
  [[ -z $AGENT_PID && -f $WORK/agent.pid ]] && AGENT_PID=$(<$WORK/agent.pid)
  [[ -n $AGENT_PID ]] && kill $AGENT_PID 2>/dev/null
  AGENT_PID=
  rm -f $AGENT_SOCK $WORK/agent.pid
}

# idiom: TRAPEXIT is zsh's named exit trap; defined at top level it runs when the script exits.
TRAPEXIT() { [[ -n $AGENT_PID ]] && kill $AGENT_PID 2>/dev/null }
TRAPINT()  { exit 130 }

# ---------------------------------------------------------------- Keychain

# keychain_find: returns 0 and prints the item's attributes if the throwaway
# key's item exists. Tries the path as given and resolved (/var is a link to
# /private/var), by label and by service and account. Never prints the secret.
keychain_find() {
  emulate -L zsh -o extended_glob
  local p line
  for p in $KEY ${KEY:A}; do            # idiom: :A makes the path absolute and resolves links
    if security find-generic-password -l "SSH: $p" > $WORK/keychain.out 2>&1; then
      say "Keychain item found by label: SSH: $p"
    elif security find-generic-password -s OpenSSH -a $p > $WORK/keychain.out 2>&1; then
      say "Keychain item found by service OpenSSH, account $p"
    else
      continue
    fi
    for line in "${(@f)$(<$WORK/keychain.out)}"; do
      [[ $line == *(\"acct\"|\"svce\"|\"labl\"|class|keychain:)* ]] && say "   $line"
    done
    return 0
  done
  return 1
}

# ---------------------------------------------------------------- signing cases

# sign_case <label> <user.signingkey> <login|private|none> [home]
# One signed empty commit in a throwaway repository, with no user or system
# git config. SSH_ASKPASS points at a detector that records the call and
# refuses, so "asked" means ssh-keygen wanted the passphrase.
sign_case() {
  emulate -L zsh -o extended_glob
  local label=$1 skey=$2 agent=$3 home=${4:-$HOME} repo=$WORK/repo-$1 asked=no signed=no err
  local -a envs=( GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 HOME=$home
                  SSH_ASKPASS=$WORK/askpass SSH_ASKPASS_REQUIRE=force DISPLAY=${DISPLAY:-:0} )
  case $agent in
    login)   envs+=( SSH_AUTH_SOCK=$LOGIN_SOCK ) ;;
    private) envs+=( SSH_AUTH_SOCK=$AGENT_SOCK ) ;;
  esac
  rm -rf $repo
  env GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git init -q $repo
  : > $WORK/askpass.log
  # env -u drops the variable first; an assignment in $envs puts it back for the agent cases.
  err=$(env -u SSH_AUTH_SOCK $envs git -C $repo -c user.name=S8 -c user.email=s8@example.invalid \
        -c gpg.format=ssh -c gpg.ssh.program=$S8_BIN/ssh-keygen -c user.signingkey=$skey \
        -c commit.gpgsign=true commit --allow-empty -q -m probe 2>&1 </dev/null)
  [[ -s $WORK/askpass.log ]] && asked=yes
  git -C $repo cat-file commit HEAD 2>/dev/null | grep -q 'BEGIN SSH SIGNATURE' && signed=yes
  say "${(r:44:)label} signed=${(r:4:)signed} asked=$asked${err:+   (${err%%$'\n'*})}"   # idiom: (r:44:) pads on the right
  print -r -- "$label signed=$signed asked=$asked" >> $WORK/results
  [[ $asked == yes ]]
}

# add_with_detector <ssh-add arguments...>: run ssh-add into the private agent
# with the detector as askpass. Prints whether it asked.
add_with_detector() {
  emulate -L zsh -o extended_glob
  local rc
  : > $WORK/askpass.log
  env SSH_AUTH_SOCK=$AGENT_SOCK SSH_ASKPASS=$WORK/askpass SSH_ASKPASS_REQUIRE=force \
      DISPLAY=${DISPLAY:-:0} $S8_BIN/ssh-add "$@" > $WORK/add.out 2>&1 </dev/null
  rc=$?
  say "   ssh-add $* -> exit $rc, asked=$([[ -s $WORK/askpass.log ]] && print yes || print no)"
  local line
  for line in "${(@f)$(<$WORK/add.out)}"; do [[ -n $line ]] && say "   | $line"; done
  return 0
}

# ---------------------------------------------------------------- phases

phase_inventory() {
  emulate -L zsh -o extended_glob
  local pub key f k v
  say "== inventory (question 1 and 5). Reads only."
  say "macOS $(sw_vers -productVersion 2>/dev/null), zsh $ZSH_VERSION"
  say "Apple ssh: $($S8_BIN/ssh -V 2>&1)"
  say "ssh-keygen on PATH, in order: ${(j:, :)${(f)"$(whence -ap ssh-keygen)"}}"   # idiom: (j:, :) joins with ", "
  say "ssh-add on PATH, in order: ${(j:, :)${(f)"$(whence -ap ssh-add)"}}"

  say "-- ~/.ssh entries"
  for f in ~/.ssh/*(ND); do say "   ${${(s: :)$(ls -ld $f)}[1]}  ${f:t}"; done
  for pub in ~/.ssh/*.pub(N); do
    key=${pub%.pub}
    say "-- key ${pub:t}: $($S8_BIN/ssh-keygen -l -f $pub 2>&1)"
    if [[ ! -f $key ]]; then
      say "   private key: no file beside it"
    elif $S8_BIN/ssh-keygen -y -P '' -f $key >/dev/null 2>&1 </dev/null; then
      say "   passphrase: none (empty passphrase accepted)"
    else
      say "   passphrase: set (empty passphrase refused)"
    fi
  done

  say "-- ~/.ssh/config: keywords; values shown only for the ones this spike needs"
  if [[ -f ~/.ssh/config ]]; then
    local line word
    for line in "${(@f)$(<~/.ssh/config)}"; do
      line=${line##[[:space:]]#}
      [[ -z $line || $line == \#* ]] && continue
      word=${line%%[[:space:]=]*}
      case ${(L)word} in
        usekeychain|addkeystoagent|identityfile|identitiesonly|include) say "   $line" ;;
        host|match) [[ $line == *github* ]] && say "   $line" || say "   $word <value hidden>" ;;
        *) say "   $word <value hidden>" ;;
      esac
    done
  else
    say "   (no file)"
  fi
  say "-- ssh -G github.com, the settings that matter here"
  $S8_BIN/ssh -G github.com 2>&1 </dev/null | grep -iE '^(usekeychain|addkeystoagent|identityfile|identitiesonly) ' |
    while read -r line; do say "   $line"; done

  say "-- login agent ${LOGIN_SOCK:-(SSH_AUTH_SOCK unset)}"
  v=$(env SSH_AUTH_SOCK=$LOGIN_SOCK $S8_BIN/ssh-add -l 2>&1 </dev/null)
  say "   ssh-add -l exit $?"
  for f in "${(@f)v}"; do say "   | $f"; done

  say "-- git config files"
  local -a gitfiles=( ~/.gitconfig(N) ~/.config/git/*(ND) )
  for f in $gitfiles; do say "   exists: ${f/#$HOME/~}"; done
  (( $#gitfiles )) || say "   none"
  say "-- effective git values, with scope and origin (git on PATH, run from /)"
  for k in user.name user.email user.signingkey gpg.format gpg.ssh.program commit.gpgsign tag.gpgsign \
           gpg.ssh.allowedSignersFile; do
    v=$(cd / && git config --show-scope --show-origin --get $k 2>/dev/null) || v='(unset)'
    say "   $k: ${v//$'\t'/  }"
  done

  say "-- question 5: git"
  say "   git on PATH, in order: ${(j:, :)${(f)"$(whence -ap git)"}}"
  say "   login shell finds: $(/bin/zsh -lic 'whence -p git' 2>/dev/null </dev/null | tail -1)"
  [[ -x /usr/bin/git ]] && cap git-version-usr-bin /usr/bin/git --version
  [[ -x /opt/homebrew/bin/git ]] && cap git-version-homebrew /opt/homebrew/bin/git --version
  # A known config file, so the --show-origin fixture holds no personal value.
  mkdir -p $WORK
  print -r -- $'[user]\n\temail = '$PLACEHOLDER_EMAIL$'\n[commit]\n\tgpgsign = true' > $WORK/gitconfig-probe
  cap git-config-show-origin in_root env GIT_CONFIG_GLOBAL=$WORK/gitconfig-probe GIT_CONFIG_NOSYSTEM=1 \
      git config --show-scope --show-origin --get user.email

  say "-- gh"
  if (( $+commands[gh] )); then
    say "   $(whence -p gh): $(gh --version 2>&1 | head -1)"
    cap gh-auth-status-current gh auth status --hostname github.com
  else
    say "   not installed"
  fi
  say "== inventory done"
}

phase_setup() {
  emulate -L zsh -o extended_glob
  if [[ -e $WORK/key ]]; then
    say "setup already ran: $WORK/key exists. Run cleanup, then setup again."
    return 1
  fi
  mkdir -p $WORK/key && chmod 700 $WORK $WORK/key
  say "== setup (question 3)"
  say "Type a new throwaway passphrase when asked. Count every passphrase prompt"
  say "from here until the line 'passphrase prompts end here'."
  $S8_BIN/ssh-keygen -q -t ed25519 -C 'S-8 throwaway' -f $KEY || return 1
  agent_start || return 1
  env SSH_AUTH_SOCK=$AGENT_SOCK $S8_BIN/ssh-add --apple-use-keychain $KEY || return 1
  say "== passphrase prompts end here"
  keep_list

  if keychain_find; then
    say "PASS  Keychain item present"
  else
    say "MISS  no Keychain item found for $KEY"
  fi
  date '+%Y-%m-%d %H:%M:%S' > $WORK/setup.time

  # Fixtures. The second key has no passphrase and never touches the Keychain.
  $S8_BIN/ssh-keygen -q -t ed25519 -C 'S-8 no passphrase' -N '' -f $NOPASS </dev/null || return 1
  keep_list
  cap ssh-keygen-l               $S8_BIN/ssh-keygen -l -f $KEY.pub
  cap ssh-keygen-y-protected     $S8_BIN/ssh-keygen -y -P '' -f $KEY
  cap ssh-keygen-y-no-passphrase $S8_BIN/ssh-keygen -y -P '' -f $NOPASS
  cap ssh-add-l-one-key          env SSH_AUTH_SOCK=$AGENT_SOCK $S8_BIN/ssh-add -l
  agent_stop
  agent_start || return 1
  cap ssh-add-l-no-identities    env SSH_AUTH_SOCK=$AGENT_SOCK $S8_BIN/ssh-add -l
  agent_stop
  cap ssh-add-l-no-agent         env -u SSH_AUTH_SOCK $S8_BIN/ssh-add -l
  say "== setup done. Log out, log back in, open a new terminal window, then run: after"
}

phase_after() {
  emulate -L zsh -o extended_glob
  [[ -f $KEY ]] || { say "no throwaway key: run setup first"; return 1 }
  keep_list
  : > $WORK/results
  print -l '#!/bin/sh' "echo asked >> '$WORK/askpass.log'" 'exit 1' > $WORK/askpass
  chmod 700 $WORK/askpass
  mkdir -p $WORK/home/.ssh
  print -l 'Host *' '  UseKeychain yes' '  AddKeysToAgent yes' > $WORK/home/.ssh/config

  say "== after logout (question 2)"
  say "setup ran:              $(<$WORK/setup.time)"
  local lw
  lw=$(pgrep -x -U $UID loginwindow 2>/dev/null | head -1)
  say "this login session:     ${${lw:+$(ps -o lstart= -p $lw)}:-unknown} (loginwindow start; must be after setup)"
  say "login agent:            ${LOGIN_SOCK:-(SSH_AUTH_SOCK unset)}"
  local v f
  v=$(env SSH_AUTH_SOCK=$LOGIN_SOCK $S8_BIN/ssh-add -l 2>&1 </dev/null)
  for f in "${(@f)v}"; do say "   login agent | $f"; done

  say "-- control: the private key file, no agent. The detector must fire."
  if ! sign_case control-key-file-no-agent $KEY none; then
    say "MISS  the detector did not fire, so 'asked=no' below would mean nothing. Stopping."
    return 1
  fi
  say "PASS  detector works"

  say "-- as a fresh login session is: login agent, nothing loaded by us"
  sign_case a-login-agent-pub-path      $KEY.pub            login
  sign_case b-login-agent-key-literal   "key::$(<$KEY.pub)" login
  sign_case c-no-agent-pub-path         $KEY.pub            none
  say "-- HOME holds an ssh config with UseKeychain yes, AddKeysToAgent yes; no agent"
  sign_case d-ssh-config-pub-path       $KEY.pub            none $WORK/home
  sign_case d-ssh-config-key-literal    "key::$(<$KEY.pub)" none $WORK/home

  say "-- private agent, then ssh-add --apple-use-keychain for this key only"
  agent_start || return 1
  add_with_detector --apple-use-keychain $KEY
  sign_case e-use-keychain-pub-path     $KEY.pub            private
  sign_case e-use-keychain-key-literal  "key::$(<$KEY.pub)" private
  agent_stop

  say "-- fresh private agent, then ssh-add --apple-load-keychain (every stored key)"
  agent_start || return 1
  add_with_detector --apple-load-keychain -q
  v=$(env SSH_AUTH_SOCK=$AGENT_SOCK $S8_BIN/ssh-add -l 2>&1 </dev/null)
  for f in "${(@f)v}"; do say "   private agent | $f"; done
  sign_case f-load-keychain-pub-path    $KEY.pub            private
  sign_case f-load-keychain-key-literal "key::$(<$KEY.pub)" private
  agent_stop
  say "== after done. Next: gh"
}

phase_gh() {
  emulate -L zsh -o extended_glob
  say "== gh (question 4)"
  if (( ! $+commands[gh] )); then
    say "gh not installed. Logged-in fixtures will be constructed (decision 1 A)."
    return 0
  fi
  say "$(gh --version 2>&1 | head -1)"
  mkdir -p $WORK/gh-empty
  cap gh-auth-status-logged-out  env -u GH_TOKEN -u GITHUB_TOKEN GH_CONFIG_DIR=$WORK/gh-empty gh auth status --hostname github.com
  cap gh-ssh-key-list-logged-out env -u GH_TOKEN -u GITHUB_TOKEN GH_CONFIG_DIR=$WORK/gh-empty gh ssh-key list
  if [[ $(<$RAW/gh-auth-status-logged-out.rc) == 0 ]]; then
    say "MISS  an empty GH_CONFIG_DIR still counts as logged in; the logged-out captures are not logged out"
  fi
  if gh auth status --hostname github.com >/dev/null 2>&1 </dev/null; then
    cap gh-auth-status-logged-in gh auth status --hostname github.com
    cap gh-api-user-id-login     gh api user --jq '.id, .login'
    cap gh-ssh-key-list          gh ssh-key list
  else
    say "gh is logged out. Logged-in fixtures will be constructed (decision 1 A)."
  fi
  say "== gh done. Next: stage"
}

# stage: redacted copies of the raw captures, named for tests/fixtures/.
phase_stage() {
  emulate -L zsh -o extended_glob
  local macos ossh ghv gitv name dest f
  macos=$(sw_vers -productVersion 2>/dev/null)
  ossh=$($S8_BIN/ssh -V 2>&1); ossh=${${ossh#OpenSSH_}%%[, ]*}
  ghv=$(gh --version 2>/dev/null | head -1); ghv=${${ghv#gh version }%% *}
  gitv=$(git --version 2>/dev/null); gitv=${${gitv#git version }%% *}
  keep_list
  typeset -A dest_of=(
    ssh-keygen-l               ssh-keygen/l-ed25519-captured-$macos-$ossh
    ssh-keygen-y-protected     ssh-keygen/y-empty-passphrase-protected-captured-$macos-$ossh
    ssh-keygen-y-no-passphrase ssh-keygen/y-empty-passphrase-none-captured-$macos-$ossh
    ssh-add-l-one-key          ssh-add/l-one-key-captured-$macos-$ossh
    ssh-add-l-no-identities    ssh-add/l-no-identities-captured-$macos-$ossh
    ssh-add-l-no-agent         ssh-add/l-no-agent-captured-$macos-$ossh
    gh-auth-status-logged-out  gh/auth-status-logged-out-captured-$macos-$ghv
    gh-ssh-key-list-logged-out gh/ssh-key-list-logged-out-captured-$macos-$ghv
    gh-auth-status-logged-in   gh/auth-status-logged-in-captured-$macos-$ghv
    gh-api-user-id-login       gh/api-user-id-login-captured-$macos-$ghv
    gh-ssh-key-list            gh/ssh-key-list-captured-$macos-$ghv
    git-version-usr-bin        git/version-usr-bin-captured-$macos
    git-version-homebrew       git/version-homebrew-captured-$macos
    git-config-show-origin     git/config-show-origin-captured-$macos-$gitv
  )
  rm -rf $OUT/fixtures
  mkdir -p $OUT/fixtures
  say "== stage: $OUT/fixtures"
  for name in ${(ko)dest_of}; do       # idiom: (ko) the keys, sorted
    [[ -f $RAW/$name.rc ]] || continue
    dest=$OUT/fixtures/${dest_of[$name]}
    mkdir -p ${dest:h}
    stage_file $RAW/$name.out $dest.txt
    [[ -s $RAW/$name.err ]] && stage_file $RAW/$name.err $dest.stderr.txt
    say "   ${dest_of[$name]}  exit $(<$RAW/$name.rc)  stdout $(wc -c < $RAW/$name.out | tr -d ' ') B  stderr $(wc -c < $RAW/$name.err | tr -d ' ') B"
  done
  say "== stage done. Next: cleanup"
}

# stage_file <raw> <dest>: redacted copy that keeps the final newline as it was.
stage_file() {
  emulate -L zsh -o extended_glob
  local text
  if [[ ! -s $1 ]]; then : > $2; return; fi
  text=$(redact_text "$(<$1)")
  if [[ $(tail -c 1 $1 | od -An -tx1) == *0a* ]]; then
    print -r -- $text > $2
  else
    print -rn -- $text > $2
  fi
}

phase_cleanup() {
  emulate -L zsh -o extended_glob
  local p
  say "== cleanup"
  agent_stop
  for p in $KEY ${KEY:A}; do
    security delete-generic-password -l "SSH: $p" >/dev/null 2>&1 && say "deleted Keychain item by label: SSH: $p"
    security delete-generic-password -s OpenSSH -a $p >/dev/null 2>&1 && say "deleted Keychain item: service OpenSSH, account $p"
  done
  if keychain_find; then say "MISS  the Keychain item is still there"; else say "PASS  no Keychain item for $KEY"; fi
  rm -rf $WORK
  if [[ -e $WORK ]]; then say "MISS  $WORK still exists"; else say "PASS  $WORK removed"; fi
  say "== cleanup done. Next: check"
}

# check: no personal value, email, private key or real key blob in the staged fixtures.
phase_check() {
  emulate -L zsh -o extended_glob
  local f text s bad=0
  say "== check: $OUT/fixtures"
  for f in $OUT/fixtures/**/*.txt(N.); do
    text=$(<$f)
    for s in $SECRET_FROM; do
      [[ $text == *"$s"* ]] && { say "MISS  ${f#$OUT/fixtures/}: holds a personal value"; bad=1 }
    done
    text=${text//$PLACEHOLDER_EMAIL}
    text=${text//git@github.com}
    [[ $text =~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' ]] && { say "MISS  ${f#$OUT/fixtures/}: holds an email"; bad=1 }
    [[ $text == *PRIVATE\ KEY* ]] && { say "MISS  ${f#$OUT/fixtures/}: holds a private key"; bad=1 }
    [[ $text =~ 'gh[opsur]_[A-Za-z0-9_]{10,}' ]] && { say "MISS  ${f#$OUT/fixtures/}: holds a token"; bad=1 }
  done
  (( bad )) && say "== check failed" || say "PASS  no personal value, email, token or private key in the staged fixtures"
  return $bad
}

case $PHASE in
  inventory|setup|after|gh|stage|cleanup|check) ;;
  *) print -r -- "usage: ${0:t} inventory|setup|after|gh|stage|cleanup|check"; exit 2 ;;
esac
mkdir -p $OUT && chmod 700 $OUT
: > $OUT/$PHASE.log
if [[ $PHASE == (inventory|setup|after|gh|stage) ]]; then mkdir -p $WORK && chmod 700 $WORK; fi
collect_secrets
phase_$PHASE
```

## Appendix B: the removal script

**Checked in the container**, against a stub Keychain: it removes a leftover item, reports a missing one, refuses to run when the path is taken, and reports `MISS` when removal fails.

```zsh
#!/bin/zsh -f
# Removes the Keychain item that spike S-8's setup phase made, and proves it
# is gone. Throwaway, not project code: output uses print, not lib/log.zsh.
#
# Apple's ssh-add keeps passphrases in the data-protection Keychain (service
# OpenSSH, access group com.apple.ssh.passphrases; OpenSSH-354.0.3
# keychain.m). The `security` command cannot see that Keychain, so the probe's
# own lookup and cleanup missed the item. Only ssh-add can reach it:
#   - `ssh-add -d --apple-use-keychain <path>` deletes the item whose account
#     is <path>, before it even reads the key file (ssh-add.c, delete_file);
#   - `ssh-add --apple-load-keychain` loads every stored item whose key file
#     exists. That is the presence test below.
#
# Writes: a key with no passphrase at the old path, used only for the
# presence test, and a private agent. Both are gone when the script ends.

emulate -R zsh                          # idiom: reset options to zsh defaults at script top level

B=${S8_BIN:-/usr/bin}                   # Apple's OpenSSH; overridable for stubs
TMP=${${TMPDIR:-/tmp}%/}                # idiom: default, then strip one trailing slash
WORK=$TMP/s8-identity
KEY=$WORK/key/id_ed25519                # the account string setup stored: this exact path
SOCK=$TMP/s8-remove.sock
AGENT_PID=

agent_start() {
  emulate -L zsh
  local env_out
  rm -f $SOCK
  env_out=$($B/ssh-agent -s -a $SOCK) || return 1
  AGENT_PID=${${env_out#*SSH_AGENT_PID=}%%;*}   # idiom: strip up to the name, then from the first ; on
}

agent_stop() {
  emulate -L zsh
  [[ -n $AGENT_PID ]] && kill $AGENT_PID 2>/dev/null
  AGENT_PID=
  rm -f $SOCK
}

# idiom: TRAPEXIT is zsh's named exit trap; it runs when the script exits.
TRAPEXIT() { [[ -n $AGENT_PID ]] && kill $AGENT_PID 2>/dev/null; rm -f $SOCK }
TRAPINT()  { exit 130 }

# stored: returns 0 if --apple-load-keychain adds the key at $KEY, which it
# does only while an item for that path exists. Askpass is /usr/bin/false, so
# any other stored key whose passphrase no longer fits is skipped, not asked.
stored() {
  emulate -L zsh
  local out
  agent_start || return 2
  out=$(env SSH_AUTH_SOCK=$SOCK SSH_ASKPASS=/usr/bin/false SSH_ASKPASS_REQUIRE=force \
        DISPLAY=${DISPLAY:-:0} $B/ssh-add --apple-load-keychain 2>&1 </dev/null)
  agent_stop
  [[ $out == *"Identity added: $KEY ("* ]]
}

print -r -- "== S-8 Keychain item removal"
print -r -- "item: generic password, service OpenSSH, label 'SSH: <path>', account <path>"
print -r -- "path: \$TMPDIR/s8-identity/key/id_ed25519"
if [[ -e $KEY ]]; then
  print -r -- "MISS  something already exists at the path. Stopping; nothing was changed."
  exit 1
fi

mkdir -p ${KEY:h} && chmod 700 $WORK ${KEY:h}   # idiom: :h is the directory part, like dirname
$B/ssh-keygen -q -t ed25519 -N '' -C 'S-8 removal check' -f $KEY </dev/null || exit 1

if stored; then
  print -r -- "before: item present (load-keychain added the key at the path)"
else
  print -r -- "before: item NOT found. Removing anyway; report this line."
fi

agent_start || exit 1
env SSH_AUTH_SOCK=$SOCK $B/ssh-add -d --apple-use-keychain $KEY >/dev/null 2>&1 </dev/null
agent_stop

if stored; then
  print -r -- "MISS  after removal: the item is still there"
  result=1
else
  print -r -- "PASS  after removal: load-keychain no longer finds an item for the path"
  result=0
fi

rm -rf $WORK
if [[ -e $WORK ]]; then
  print -r -- "MISS  \$TMPDIR/s8-identity still exists"
  result=1
else
  print -r -- "PASS  \$TMPDIR/s8-identity removed"
fi
print -r -- "== done $(date '+%Y-%m-%d %H:%M')"
exit $result
```

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 1.0 | 2026-12-09 | Findings from the probe run on the Mac. |