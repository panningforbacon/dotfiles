# dotfiles

A zsh program that takes an Apple Silicon Mac from first desktop to fully
configured: packages and apps, language runtimes, dotfiles, git and SSH
identity, and macOS settings. Every change is declared in a data file and
applied idempotently, so re-running converges the machine back to the declared
state and a second run changes nothing.

One run, in order:

1. **Preflight.** Checks for Apple Silicon and a supported macOS, then asks
   for the admin password.
2. **Inputs.** Reads this Mac's name and your git identity from `.env`, and
   asks for any value that is missing. Names the Mac.
3. **Security.** Turns on the application firewall. Warns if FileVault is
   off; it never turns FileVault on itself.
4. **Packages and apps.** Installs Homebrew, then installs and upgrades
   everything in the [`Brewfile`](Brewfile).
5. **Runtimes.** Installs the Node and Python versions in
   [`home/.config/mise/config.toml`](home/.config/mise/config.toml) with mise.
6. **Dotfiles.** Links every file under [`home/`](home/) into your home folder.
7. **Identity.** Logs in to GitHub, creates this Mac's SSH key, registers it
   for authentication and commit signing, and writes the git identity.
8. **macOS settings.** Applies [`macos/defaults.conf`](macos/defaults.conf),
   then restarts each process whose settings changed, such as the Dock and
   Finder.
9. **Summary.** Counts what changed, lists any setting that needs a logout,
   and points to the manual steps in the Brewfile.

Supported: Apple Silicon on macOS 27, the verified tier, and macOS 26, the
tolerated tier. On macOS 26 the run prints a `WARN` that the version is
unverified, then continues. Any other version, and any Intel Mac, is refused
before anything changes.

## Design principles

**A minimum, not a mirror.** The repo declares what the Mac must have. It
never removes, resets or changes anything it does not declare. Deleting a line
from the Brewfile does not uninstall the package. Deleting a file from `home/`
leaves its link in your home folder. Deleting a setting leaves macOS at the
value it last had. Uninstalling is your call, made by hand.

**Idempotent.** Every item is checked before anything is applied, and only an
item that differs from its declaration is changed. Each change is read back
before the run reports it. A second run changes nothing, apart from upgrades
Homebrew finds upstream, and asks only for the admin password. A run stopped at
any point, by a failure or by Ctrl-C, reaches the same end state when you run
it again.

## Before you run

- **Update macOS.** The program never installs macOS updates. In System
  Settings, General, Software Update, install every update for macOS 27 or 26.
  Do not upgrade to a newer major release until this project supports it:
  preflight refuses it. Supporting a new major release means adding it to the
  tier lists at the top of [`modules/preflight.zsh`](modules/preflight.zsh),
  then running until every setting converges on it.
- **Close your apps.** Homebrew quits a running app when it upgrades it, then
  reopens it. TextEdit and Activity Monitor write their own settings back when
  they quit, which can undo what the run just set.
- **On a Mac that is not freshly installed**, expect these:
  - An app from the Brewfile that you installed by hand makes the Brewfile
    item `FAIL`. Remove the app Homebrew names in its output, then run again.
  - If `~/.gitconfig` sets `user.name` or `user.email`, the identity stage
    fails and names that file. git reads `~/.gitconfig` last, so its values
    win. Delete those two lines, then run again. The run never edits the file
    itself.
  - A file already at a dotfile's place in your home folder is renamed to
    `<name>.bak-<YYYYMMDD-HHMMSS>`, never deleted. A `WARN` line names both
    paths.

## Run it

Paste into Terminal:

```sh
/bin/zsh -f -c "$(curl -fsSL https://raw.githubusercontent.com/panningforbacon/dotfiles/main/bootstrap.zsh)"
```

On a fresh Mac this installs Apple's Command Line Tools, clones this repo into
`~/.dotfiles`, and starts the run.

When `~/.dotfiles` already holds a checkout, the same command runs that
checkout as it stands, uncommitted edits included. It never pulls from GitHub.
To take the latest version, pull when you choose:

```sh
git -C ~/.dotfiles pull
```

On a provisioned Mac you can also run the program directly. Both forms accept
the same options:

```sh
~/.dotfiles/bin/provision --check
~/.dotfiles/bin/provision --upgrade
~/.dotfiles/bin/provision --help
```

```sh
/bin/zsh -f -c "$(curl -fsSL https://raw.githubusercontent.com/panningforbacon/dotfiles/main/bootstrap.zsh)" bootstrap --check
```

- `--check` runs every check and changes nothing. It never stops to ask, and
  reports each item that would change as a `DIFF` line. On a Mac with no
  checkout yet, the pasted command with `--check` reports the missing checkout
  and stops.
- `--upgrade` also upgrades the mise runtimes: Node to the latest patch within
  each declared major version, Python within each declared minor version. It
  affects runtimes only. Homebrew packages upgrade on every run, with or
  without it.
- No option: apply every difference, then verify it.

Exit codes: 0 no failure, 1 at least one `FAIL`, 2 a stage stopped the run so
you can act and run again, 64 an unknown option.

Every line the program prints has a status:

| Status | Meaning |
| --- | --- |
| `OK` | Already as declared; nothing done. |
| `CHANGED` | Changed, then read back as declared. |
| `DIFF` | Check mode: would change. |
| `FAIL` | Failed. The line names the item and what to do. |
| `WARN` | Worth knowing; the run continues. |
| `ACTION` | The run is waiting for you. The line says what to do. |
| `NOTE` | Information. |

Homebrew, mise, gh and the SSH tools print their own output between the start
and finish lines of their stage.

## What it will ask you

A fresh run stops six times for you, against a budget of 12:

| Stop | What you do |
| --- | --- |
| Command Line Tools installer | Click Install in Apple's dialog. If you dismissed it, press Ctrl-C and paste the command again. |
| Admin password | Type your Mac password at the prompt. |
| Per-machine inputs | Type the values below, one after another. |
| Homebrew's password prompt | Type your Mac password again when Homebrew asks, while it installs Microsoft Office. |
| GitHub login | Press Enter when gh asks, then type the code it shows in your browser and approve. |
| SSH passphrase | Choose a passphrase for this Mac's key and type it three times: twice to create the key, once to store it in the Keychain. |

Each stop is announced by an `ACTION` line that says what to do, except
Homebrew's: its `Password:` prompt appears inside Homebrew's own output.
Homebrew asks again for each package whose installer needs root; today only
Microsoft Office does. Each such package added to the Brewfile adds one stop.
If a later run finds the GitHub login without the permissions it needs to add
keys, it adds one stop to approve them in the browser.

The inputs are kept in `~/.dotfiles/.env`, which git ignores. A run asks only
for a value that is missing or empty:

- `COMPUTER_NAME`: this Mac's name. The local hostname and the hostname are
  derived from it.
- `GIT_AUTHOR_NAME`: your name as it appears on commits.
- `GIT_AUTHOR_EMAIL`: your GitHub no-reply address,
  `ID+USERNAME@users.noreply.github.com`. The run checks it against your
  GitHub account.

The passphrase and gh's login token live in the macOS Keychain, never in a
file. A second run stops only for the admin password.

## After the run

- A run that ends without a failure ends with this line:
  `Per-package setup notes: see comments in ~/.dotfiles/Brewfile`. The
  Brewfile's header reminds you to sign in to iCloud, and the comment above
  each app says what that app still needs: a sign-in, a license or a
  permission in System Settings.
- If a setting that needs a logout changed, the summary names it, one line
  each. Log out and back in to finish applying it.
- Each `WARN` from the dotfiles stage names a file that was moved aside. Copy
  anything you want from the backup into the linked file.

## How to change it

Edit one file, then run again. Commit the change so every Mac gets it.

- **A package or app.** Add a `brew "name"` or `cask "name"` line to the
  [`Brewfile`](Brewfile). If it needs anything by hand after the run, write
  that as a comment on the line directly above it; the end-of-run pointer
  sends you there. Mac App Store apps and VS Code extensions are out of scope.
- **A runtime version.** Add the version to its list in
  [`home/.config/mise/config.toml`](home/.config/mise/config.toml). The first
  version in each list is the default that `node` or `python3` runs.
- **A dotfile.** Put the file under [`home/`](home/) at its path relative to
  your home folder, for example `home/.config/tool/config`. The run links it,
  one link per file. Because the live file is the repo file, an edit to it
  shows up in `git -C ~/.dotfiles status`.
- **A macOS setting.** Add a header and its lines to
  [`macos/defaults.conf`](macos/defaults.conf). A header reads
  `# <area>: <intent>`, and each line below it reads
  `<domain> <key> -<type> <value>`, as with `defaults write`. End the header
  with `[logout]` if the setting only takes effect after a logout; the summary
  then reminds you. The file's own header notes give the full rules. One
  exception to the one-file rule: if the setting's app must restart to pick it
  up, add one line for its domain to the restart map, `_DEFAULTS_RESTART_MAP`,
  in [`modules/defaults.zsh`](modules/defaults.zsh).
- **This Mac's name or your git identity.** Edit the value in
  `~/.dotfiles/.env`. Changing `COMPUTER_NAME` renames the Mac.

## A second Mac

Run the same command on the new Mac. Its run creates a key for that Mac,
`~/.ssh/id_ed25519` with the computer name as its comment, and registers it
on GitHub twice, as an authentication key and as a signing key, each titled
with the computer name.

The program never removes a key from GitHub. When a Mac is retired, or wiped
and provisioned again, its old key stays registered. Remove it yourself in
GitHub, under Settings, SSH and GPG keys: delete both entries titled with the
old computer name, the authentication key and the signing key.

## Development

Run the quality gate before every commit:

```sh
scripts/check
```

It needs nothing installed: the test framework
([ShellSpec](https://github.com/shellspec/shellspec) 0.28.1) is vendored under
`tests/vendor/`. The gate has two steps, and both always run:

1. **Syntax.** `zsh -n` on `bootstrap.zsh`, every file in `bin/`, `lib/`,
   `modules/` and `scripts/`, and the zsh files under `home/` (the startup
   files such as `.zshrc`, plus any `*.zsh`). One `OK` or `FAIL` line per file.
2. **Tests.** The whole suite in `tests/*_spec.zsh`. ShellSpec prints its own
   report, which names any failing example with its file and line.

It exits 0 when both steps pass and 1 otherwise. Every file in the four script
directories is checked as zsh, so keep other kinds of file out of them.

To run one spec file, or one example by line number, while working on it:

```sh
tests/vendor/shellspec/shellspec tests/log_spec.zsh
tests/vendor/shellspec/shellspec tests/log_spec.zsh:42
```

## License

[MIT](LICENSE)
