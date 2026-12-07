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
