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
