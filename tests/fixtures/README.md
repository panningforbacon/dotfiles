# Test fixtures

Saved output of system commands, fed to the parsers under test (ADR-0004).
Each file holds exactly what the command printed on stdout, nothing else.

| File | Command | Origin |
| --- | --- | --- |
| `sw_vers/captured-dev-mac.txt` | `/usr/bin/sw_vers -productVersion` | Captured on the development Mac |
| `sw_vers/27.0.txt`, `27.0.1.txt` | same | Hand-written: verified tier |
| `sw_vers/26.3.1.txt` | same | Hand-written: tolerated tier, never reachable on the development Mac |
| `sw_vers/15.7.1.txt`, `28.0.txt` | same | Hand-written: unsupported, older and newer |
| `sysctl/arm64-captured-dev-mac.txt` | `/usr/sbin/sysctl -n hw.optional.arm64` | Captured on the development Mac |
| `sysctl/arm64-apple-silicon.txt` | same | Hand-written |
| `sysctl/arm64-intel.txt` | same | Hand-written and empty: on Intel the key does not exist, so stdout is empty |
| `socketfilterfw/getglobalstate-off-captured-26.6.2.txt` | `/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate`, run without root | Captured on the development Mac, macOS 26.6.2, firewall off |
| `socketfilterfw/getglobalstate-on.txt` | same | Constructed: the captured off line with the on state |
| `socketfilterfw/getglobalstate-block-all.txt` | same | Constructed: block all incoming, State = 2. The wording is a guess; the parser trusts only the state number |
| `socketfilterfw/getglobalstate-unrecognized.txt` | same | Constructed: a line without a state number |
| `fdesetup/status-on-captured-26.6.2.txt` | `/usr/bin/fdesetup status`, run without root | Captured on the development Mac, macOS 26.6.2, FileVault on |
| `fdesetup/status-off.txt` | same | Constructed: the captured line with Off |
| `fdesetup/status-encrypting.txt` | same | Constructed: on, with a progress line. The progress wording is a guess; if Apple words it differently, the parser rejects it and the run warns |
| `fdesetup/status-decrypting.txt` | same | Constructed: off, with a progress line. The wording is a guess, as above |
| `fdesetup/status-unrecognized.txt` | same | Constructed: a restart-pending state the parser does not know, so it is never taken for on |
| `scutil/get-ComputerName-captured-26.6.2.txt` | `/usr/sbin/scutil --get ComputerName`, run without root; exit 0 | Captured on the development Mac, macOS 26.6.2, with the owner's name replaced by Bacon. The apostrophe is the captured curly one, U+2019 |
| `scutil/get-LocalHostName-captured-26.6.2.txt` | `/usr/sbin/scutil --get LocalHostName`, run without root; exit 0 | Captured on the development Mac, macOS 26.6.2, with the owner's name replaced by Bacon |
| `scutil/get-HostName-not-set-captured-26.6.2.txt` | `/usr/sbin/scutil --get HostName`, run without root; exit 1 | Captured on the development Mac, macOS 26.6.2, hostname not set. The only fixture that is not stdout: stdout was empty, and this line came on stderr. The module reads both streams together |
| `brew/version-7.0.2.txt` | `/opt/homebrew/bin/brew --version` | Constructed from Homebrew 7.0.2's `cmd/--version.sh`: the first line alone, which is all it prints when neither the core nor the cask tap is installed |
| `brew/version-with-taps.txt` | same | Constructed: the first line, then the two lines `--version` adds when both taps are installed. The revisions and dates are made up; the parser reads the first line only |
| `brew/bundle-check-unsatisfied-captured-7.0.20.txt` | `HOMEBREW_NO_AUTO_UPDATE=1 brew bundle check --verbose --file ~/.dotfiles/Brewfile`, stdout and stderr together; exit 1 | Captured on the development Mac, Homebrew 7.0.20, with the sprint 4 Brewfile: 8 formulae outdated or missing, 11 casks. Homebrew prints the verdict and the entries on stderr |
| `brew/bundle-check-satisfied-captured-7.0.20.txt` | same, with an empty Brewfile; exit 0 | Captured on the development Mac, Homebrew 7.0.20. An empty Brewfile was the only satisfied one available: every formula in the real Brewfile was outdated or missing. This line comes on stdout |
| `brew/bundle-check-no-file-captured-7.0.20.txt` | same, with a Brewfile path that does not exist; exit 1 | Captured on the development Mac, Homebrew 7.0.20. Stands for any output the parser does not know |
| `brew/bundle-check-one-cask.txt` | same; exit 1 | Constructed: the captured unsatisfied output with one cask entry left. Homebrew 7.0.20 prints this same line for a missing cask and for an outdated one |
| `brew/bundle-check-satisfied-after-update.txt` | same, without `HOMEBREW_NO_AUTO_UPDATE`; exit 0 | Constructed from Homebrew 7.0.20's `cmd/update.sh` and `cmd/update-report.rb`: the lines Homebrew prints when it updates itself before the check, then the captured satisfied line |
| `mise/install-dry-run-code-missing-captured-2026.12.5.txt` | `mise install --dry-run-code`, run from `/` with `MISE_GLOBAL_CONFIG_FILE=~/.dotfiles/home/.config/mise/config.toml`, `MISE_YES=1` and `MISE_UPGRADE_AUTO_PRUNE=false`; exit 1 | Captured on the development Mac, mise 2026.12.5, with the sprint 5 config and no runtime installed. mise prints the report on stderr; stdout was empty |
| `mise/install-dry-run-code-installed-captured-2026.12.5.txt` | same, with `MISE_GLOBAL_CONFIG_FILE` naming a file that does not exist; exit 0 | Captured on the development Mac, mise 2026.12.5. A config that declares nothing gives the same line as one whose versions are all installed, which is why the module refuses a missing config before it runs mise. The stream was not recorded; the module reads both together |
| `mise/install-dry-run-code-broken-config-captured-2026.12.5.txt` | same, with `MISE_GLOBAL_CONFIG_FILE` naming a file that holds `[tools` only; exit 1 | Captured on the development Mac, mise 2026.12.5. The same exit code as missing versions. The file was in `/tmp`, a link on macOS, so mise hides the parse details. The stream was not recorded; the module reads both together |
| `dscl/usershell-zsh.txt` | `/usr/bin/dscl . -read /Users/<account> UserShell`, run without root | Constructed: macOS's default login shell. Replace with the captured output once it is pasted into issue 73's session |
| `dscl/usershell-bash.txt` | same | Constructed: another shell |
| `dscl/usershell-homebrew-zsh.txt` | same | Constructed: Homebrew's zsh as the login shell, which A4 does not allow |
| `dscl/usershell-unrecognized.txt` | same | Constructed: a line the parser does not know. The wording is a guess at dscl's answer for a missing attribute; the parser rejects anything but `UserShell: /path` |
| `ssh-keygen/l-ed25519-captured-26.6.2-10.3p1.txt` | `/usr/bin/ssh-keygen -l -f <key>.pub`; exit 0 | Captured on the development Mac, macOS 26.6.2, OpenSSH 10.3p1, for spike S-8's throwaway key. The key is deleted, so its fingerprint identifies nobody |
| `ssh-keygen/y-empty-passphrase-none-captured-26.6.2-10.3p1.txt` | `/usr/bin/ssh-keygen -y -P '' -f <key>`, key without a passphrase; exit 0 | Captured on the development Mac, macOS 26.6.2, OpenSSH 10.3p1, for a throwaway key made without a passphrase. Exit 0 is the verdict: the key has no passphrase |
| `ssh-keygen/y-empty-passphrase-protected-captured-26.6.2-10.3p1.txt` | same, key with a passphrase; exit 255 | Captured on the development Mac, macOS 26.6.2, OpenSSH 10.3p1. Not stdout: stdout was empty, and this line came on stderr. The per-user folder in the path is replaced by `/var/folders/xx/placeholder/T` |
| `ssh-add/l-one-key-captured-26.6.2-10.3p1.txt` | `/usr/bin/ssh-add -l`, one key loaded; exit 0 | Captured on the development Mac, macOS 26.6.2, OpenSSH 10.3p1, from a private agent holding spike S-8's throwaway key |
| `ssh-add/l-no-identities-captured-26.6.2-10.3p1.txt` | same, agent empty; exit 1 | Captured on the development Mac, macOS 26.6.2, OpenSSH 10.3p1. This line comes on stdout |
| `ssh-add/l-no-agent-captured-26.6.2-10.3p1.txt` | same, `SSH_AUTH_SOCK` unset; exit 2 | Captured on the development Mac, macOS 26.6.2, OpenSSH 10.3p1. Not stdout: stdout was empty, and this line came on stderr |
| `git/version-apple-captured-26.6.2-2.50.1.txt` | `/usr/bin/git --version`; exit 0 | Captured on the development Mac, macOS 26.6.2: Apple's git from the Command Line Tools |
| `git/version-homebrew-captured-26.6.2-2.56.1.txt` | `/opt/homebrew/bin/git --version`; exit 0 | Captured on the development Mac, macOS 26.6.2: Homebrew's git, first on `PATH` |
| `git/config-show-origin-captured-26.6.2-2.56.1.txt` | `git config --show-scope --show-origin --get user.email`, run from `/` with `GIT_CONFIG_GLOBAL` naming a probe file and `GIT_CONFIG_NOSYSTEM=1`; exit 0 | Captured on the development Mac, macOS 26.6.2, git 2.56.1. Fields are separated by tabs. The probe file held the placeholder address; the per-user folder in the path is replaced by `/var/folders/xx/placeholder/T` |
| `gh/auth-status-logged-out-2.106.1.txt` | `gh auth status --hostname github.com`, no host logged in; exit 1 | Constructed from gh 2.106.1's `pkg/cmd/auth/status/status.go`: gh is not installed on the development Mac (spike S-8). Not stdout: gh prints this line on stderr |
| `gh/auth-status-logged-in-2.106.1.txt` | same, logged in with the scopes the identity stage needs; exit 0 | Constructed from gh 2.106.1's `status.go`, with color off. The token is masked as gh masks it; a `gho_` token has 36 characters after the prefix. Scope order follows GitHub's `X-OAuth-Scopes` header, which gh prints as received |
| `gh/auth-status-missing-key-scopes-2.106.1.txt` | same, logged in with gh's minimum scopes only; exit 0 | Constructed as above. gh warns only about its own minimum scopes, so this output has no warning line |
| `gh/auth-status-json-logged-out-2.106.1.txt` | `gh auth status --hostname github.com --json hosts`, no host logged in; exit 0 | Constructed from gh 2.106.1's `status.go` and `pkg/cmdutil/json_flags.go`: compact JSON on stdout, exit 0 in machine-readable mode. gh also prints the logged-out line on stderr |
| `gh/auth-status-json-logged-in-2.106.1.txt` | same, logged in with the needed scopes; exit 0 | Constructed as above. In machine-readable mode gh drops the token field; `scopes` is the header value as received |
| `gh/auth-status-json-missing-key-scopes-2.106.1.txt` | same, logged in with gh's minimum scopes only; exit 0 | Constructed as above |
| `gh/api-user-id-login-2.106.1.txt` | `gh api user --jq '.id, .login'`; exit 0 | Constructed: one value per line, as jq prints them. The account ID is the placeholder 12345 and the login is bacon (NFR-3) |
| `gh/not-logged-in-2.106.1.txt` | `gh api user …` or `gh ssh-key list`, no host logged in; exit 4 | Constructed from gh 2.106.1's `pkg/cmd/root/help.go` and `internal/ghcmd/cmd.go`. Not stdout: gh prints these lines on stderr |
| `gh/ssh-key-list-both-2.106.1.txt` | `gh ssh-key list`, output not a terminal; exit 0 | Constructed from gh 2.106.1's `pkg/cmd/ssh-key/list/list.go`: no header, fields separated by tabs in the order title, key, added (RFC 3339), ID, type. The terminal view orders the columns differently. The key is spike S-8's deleted throwaway public key; the titles and IDs are made up |
| `gh/ssh-key-list-authentication-only-2.106.1.txt` | same | Constructed as above: the key registered for authentication only |
| `gh/ssh-key-list-empty-2.106.1.txt` | same, no keys on the account; exit 0 | Constructed as above and empty: when output is not a terminal, gh prints nothing for an empty list and exits 0 |
