# Architecture

| | |
| --- | --- |
| **Status** | Charter v1.0 — **accepted** by PO, 2026-09-29 |
| **Requirements** | `docs/prd.md` v1.11 (change requests CR-1 to CR-36 merged; CR-3 withdrawn) |
| **Decisions** | Reasoning for every choice below is in `docs/adr/`. Index in §10. |

## 1. Overview

A zsh program that takes an Apple Silicon Mac from first desktop to fully configured, and converges it back to the declared state on every re-run. It has three layers:

- **Data:** `Brewfile`, `macos/defaults.conf`, the files under `home/`, and the per-machine `.env`. Editing data is how the user changes the machine (NFR-4).
- **Modules:** one per run stage. A module knows *what* its stage manages and reads its data.
- **Library (`lib/`):** mechanism shared by all modules: logging, the converge contract, privileges, prompts. It knows nothing about what is managed.

## 2. Repository layout

The repo is `github.com/panningforbacon/dotfiles`, checked out at `~/.dotfiles` (ADR-0001).

```
dotfiles/
├── bootstrap.zsh              # target of the pasted command; loader only (ADR-0003)
├── bin/
│   └── provision              # the entry point for every run
├── lib/                       # mechanism; no knowledge of managed items
│   ├── log.zsh                # the only code that prints (ADR-0009)
│   ├── converge.zsh           # check → apply → verify (§6)
│   ├── sudo.zsh               # admin ticket keep-alive (ADR-0008)
│   └── prompt.zsh             # manual stops: typed answers and bail-out (ADR-0010)
├── modules/                   # policy; one file per stage (§4)
│   ├── preflight.zsh
│   ├── inputs.zsh
│   ├── identity.zsh           # SSH key, GitHub login and registration, git identity (ADR-0012)
│   ├── defaults.zsh           # macOS settings: compact lines, type warnings, process restarts, logout notices (ADR-0006, ADR-0013, ADR-0014, ADR-0015)
│   └── …
├── Brewfile                   # package manifest; setup notes and the iCloud reminder as comments (ADR-0005)
├── macos/
│   └── defaults.conf          # settings manifest (ADR-0006)
├── home/                      # mirrors $HOME; every file here is linked (ADR-0007)
│   ├── .zshrc
│   ├── .zprofile
│   ├── .zsh_plugins.txt       # antidote plugin list
│   └── .config/
│       ├── starship.toml
│       ├── mise/config.toml
│       ├── uv/uv.toml
│       ├── git/config         # shared git settings; includes the generated identity file
│       ├── ghostty/config.ghostty  # name read by Ghostty 1.2.3 and later; checked on 1.4.0
│       └── nvim/init.lua
├── templates/
│   └── git-identity.tmpl      # rendered with .env values into ~/.config/git/identity
├── tests/
│   ├── *_spec.zsh             # ShellSpec specs, one per script or library (ADR-0004)
│   ├── fixtures/              # captured command output
│   └── vendor/shellspec/      # ShellSpec 0.28.1, vendored and pinned (ADR-0004, S-6)
├── scripts/
│   └── check                  # DoD gate: zsh -n on every script + test suite (CR-7)
├── docs/
│   ├── prd.md
│   ├── prd-v1.4-change-requests.md
│   ├── prd-v1.5-change-requests.md
│   ├── prd-v1.6-change-requests.md
│   ├── prd-v1.7-change-requests.md
│   ├── prd-v1.8-change-requests.md
│   ├── prd-v1.9-change-requests.md
│   ├── prd-v1.10-change-requests.md
│   ├── prd-v1.11-change-requests.md
│   ├── architecture.md
│   ├── release-plan.md
│   ├── working-agreements.md
│   ├── adr/
│   ├── backlog/
│   └── spikes/                # one findings file per spike
├── .env.example               # documents every per-machine key (FR-3.1)
├── .shellspec                 # ShellSpec options; forces /bin/zsh -f (ADR-0004)
├── .gitignore                 # includes .env and .env.tmp
├── LICENSE
└── README.md
```

## 3. Entry points

**The pasted command** (FR-1.1):

```sh
/bin/zsh -f -c "$(curl -fsSL https://raw.githubusercontent.com/panningforbacon/dotfiles/main/bootstrap.zsh)"
```

`bootstrap.zsh` is a loader, not the provisioner (ADR-0003):

1. If `$DOTFILES_DIR` (default `~/.dotfiles`) contains `bin/provision`, run it as it stands. Never pull (CR-6).
2. Otherwise:
   1. with `--check`, report the missing checkout as one `DIFF` line and exit 0, changing nothing (FR-16.1);
   2. if the Xcode Command Line Tools are missing, start Apple's installer and wait until their `git` is installed (one manual stop, CR-15);
   3. `git clone` the repo into `$DOTFILES_DIR`; a directory that already holds other files is a `FAIL`, never deleted;
   4. run `bin/provision` from the new checkout.

The loader's own failures print one `FAIL` line and exit 1.

Arguments after the command are passed through, for example `… bootstrap.zsh)" bootstrap --check`.

**`bin/provision [--check] [--upgrade] [--help]`**

| Option | Effect | Requirement |
| --- | --- | --- |
| *(none)* | Converge the machine to the declared state | FR-1.3 |
| `--check` | Run every check, no apply, no manual stops; report `DIFF` lines | CR-5 |
| `--upgrade` | Also upgrade mise runtimes to the latest patch within each declared version | CR-11 |
| `--help` | Print usage | — |

**Exit codes**

| Code | Meaning |
| --- | --- |
| 0 | Run completed; no `FAIL` |
| 1 | At least one `FAIL` (FR-15.1), unless the run ended with code 2 |
| 2 | A stage ended the run with a preflight refusal or a bail-out (FR-2). Takes precedence over 1: a refusal prints `FAIL` lines and still exits 2 |
| 64 | Usage error |

## 4. Run stages

`bin/provision` holds the stage order as an explicit array. It does not rely on file-name ordering.

| # | Stage | Module | Requirements | May stop the run |
| --- | --- | --- | --- | --- |
| 1 | Preflight | `preflight` | FR-2.1–2.3, CR-1 | Bail-outs; admin password prompt |
| 2 | Per-machine inputs | `inputs` | FR-3 | One prompt for missing `.env` keys |
| 3 | Security baseline | `security` | FR-5 | No (FileVault is a warning) |
| 4 | Packages and apps | `brew` | FR-6, CR-8, CR-10, CR-11 | Homebrew's own password prompt, for a package installer that needs root (FR-2.3) |
| 5 | Runtimes | `runtimes` | FR-7, FR-12, CR-28, ADR-0011 | No |
| 6 | Dotfiles | `dotfiles` | FR-8, CR-14 | No |
| 7 | Identity | `identity` | FR-9, CR-29, CR-30, ADR-0012 | GitHub login, or a scope refresh; SSH passphrase (first run) |
| 8 | macOS settings | `defaults` | FR-10, CR-12, CR-16, CR-32, CR-33, CR-36, ADR-0006, ADR-0013, ADR-0014, ADR-0015 | No |
| 9 | Summary | *(provision)* | FR-10.3, FR-13, FR-15.3, ADR-0014 | No |

Any stage returning 1 or 2 ends the run. The summary still prints (FR-15.3).

**Root before Homebrew.** Homebrew resets the sudo ticket on purpose (ADR-0008, spike S-2). Up to release 7.0.7 it did so at the start of every `brew` command except fast-path ones such as `shellenv`. From 7.0.8 it does so once per `brew` process, when that process first needs root, such as for a `pkg` cask's installer (rechecked on 7.0.21, issue 128). On a fresh run `brew bundle` installs `microsoft-office`, a `pkg` cask, so the ticket is gone after the `brew` stage in either case. Every stage that needs root therefore runs before the `brew` stage. A root stage placed after it prompts for the password again and adds a manual stop (M2).

The summary is logged under the module name `summary`:

```
HH:MM:SS  NOTE     [summary]                    run: <c> changed · <o> ok · <f> failed
HH:MM:SS  NOTE     [summary]                    check: <w> would change · <o> ok · <f> failed
HH:MM:SS  NOTE     [summary]                    <label>: needs logout — log out and back in to finish applying it
HH:MM:SS  NOTE     [summary]                    stopped at <stage> — fix what it reported, then re-run
HH:MM:SS  NOTE     [summary]                    Per-package setup notes: see comments in <checkout>/Brewfile
```

The first line is replaced by the second in `--check` mode (FR-16.1). The third, the logout notice, appears once for each `[logout]` intent that printed `CHANGED` in this run, in the order the intents ran, whatever the exit code; check mode and a converged run print none (FR-10.3, ADR-0014). The fourth appears only when a stage ended the run. The fifth, the Brewfile pointer, appears only when the run exits 0, in normal and `--check` mode, and is then the last line of the run (FR-13.1, FR-15.3; sprint 4, D4). `<checkout>` is the checkout that ran, with the home folder shown as `~`. The fourth and fifth never appear together, because a stage that ends the run makes it exit 1 or 2. Every module is loaded before the first stage runs, ...

**Expected manual stops on a fresh run:** Command Line Tools installer (1), admin password (1), per-machine inputs (1), Homebrew's password prompt for a package installer that needs root, today only `microsoft-office` (1), GitHub login (1), SSH passphrase (1; typed three times, twice for the key and once for the Keychain, spike S-8). Six, against a budget of 12 (M2). Each further package whose installer needs root adds one. A GitHub login that lacks the key scopes adds one stop on a later run (ADR-0012).

## 5. Module boundaries

- Each module is `modules/<name>.zsh` and defines one public function, `mod_<name>_run`, which returns 0 (completed), 1 (failed) or 2 (bail-out).
- Modules **never print directly**; every line goes through `lib/log.zsh`.
- Modules **never call each other**. They share state only through variables set by earlier stages: `DOTFILES_DIR`, `CHECK_MODE`, `UPGRADE_MODE`, and `INPUTS`, the associative array of per-machine values that `inputs` loads from `.env`. `INPUTS` is never exported, and no later stage reads `.env` itself (ADR-0010). `DEFAULTS_LOGOUT` is the array of intent labels the `defaults` stage fills for the summary's logout notices; `bin/provision` declares it empty before the first stage (ADR-0014). The `brew` stage also sets the environment of every later stage: it evaluates `brew shellenv` for the run's own process, which puts Homebrew on `PATH` and exports the `HOMEBREW_` variables, and it exports `HOMEBREW_NO_COLOR` when color is off (sprint 4, D2; DEC-28).
- Every system change happens inside an **apply** function passed to `converge` (§6). This is what makes `--check` safe by construction.
- Modules read their data files directly. They do not interpret each other's data.

## 6. The converge contract: check → apply → verify

Every managed item goes through one helper:

```zsh
converge [--passthrough | --format <fn>] <subject> <desired> <remedy> <check_fn> <apply_fn> <verify_fn> [args...]
```

`desired` is the state the read-back must find, for example `present`. `remedy` is what the user should do after a `FAIL`, for example `move the file aside, then re-run`. Both appear only in `FAIL` lines.

| Function | Returns | Prints to stdout |
| --- | --- | --- |
| `check_fn args` | 0 = already in the desired state | the observed state, e.g. `missing` or `present` |
| `apply_fn args` | 0 = the command succeeded | the past-tense result, e.g. `created` |
| `verify_fn args` | 0 = read-back confirms the desired state | the state found, e.g. `present` |

Each function runs in a subshell, receives `args`, and has its stdout and stderr captured and joined into one line, so nothing reaches the terminal except through `log`. A function therefore cannot pass state to the next one except through `args`. An apply that fails without printing anything is reported as `<apply_fn> exited <n>`.

With `--passthrough`, apply is the exception: it still runs in a subshell, but with the terminal as its stdin, stdout and stderr, and nothing of it is captured. Check and verify are captured as above. The option is only valid as the first argument.

With `--format <fn>`, `fn` writes the item's message (ADR-0013). Once the outcome is known, `converge` calls `fn <outcome> <observed> <result> <found> [args...]`. The outcome is `ok`, `diff`, `changed`, `apply-failed` or `verify-failed`; `observed`, `result` and `found` are the outputs of check, apply and verify, each empty when its step did not run. `fn` runs captured like the other three, and `converge` logs its output with an empty subject, so the line shows the message alone. The status, the stream and the counter stay those of the table below. A formatter that fails or prints nothing leaves the standard line for that outcome. Like `--passthrough`, the option is only valid as the first argument, so the two never combine.

Each item produces **exactly one line** (CR-18):

| Outcome | Line | Counter |
| --- | --- | --- |
| check returns 0 | `OK  subject: already <state> — skipping` | ok |
| check ≠ 0, `--check` mode | `DIFF  subject: <observed> — would change` | would change |
| check ≠ 0, apply and verify succeed | `CHANGED  subject: <result> — verified` | changed |
| check ≠ 0, `--passthrough` apply and verify succeed | `CHANGED  subject: applied — verified` | changed |
| apply ≠ 0 | `FAIL  subject: <what failed> — <remedy>` | failed |
| `--passthrough` apply ≠ 0 | `FAIL  subject: <apply_fn> exited <n>, see its output above — <remedy>` | failed || verify ≠ 0 | `FAIL  subject: expected <desired>, found <observed> — <remedy>` | failed |

Rules (FR-14):

- Check always runs first. Apply runs only when check says the state differs (FR-14.1).
- A module only ever converges items it declares. Nothing undeclared is removed or reset (FR-14.2).
- Every apply is safe to repeat, so interrupting and re-running converges (FR-14.3).
- `CHANGED` is only printed after the read-back confirms the desired state. A command that succeeded but left the state unchanged is a `FAIL` (CR-18). For a macOS setting, the read-back confirms the stored value, not its effect (FR-10.2, ADR-0014).
- `converge` returns 0 for `OK`, `DIFF` and `CHANGED`, and 1 for `FAIL`. Whether to continue with the next item is the module's decision.
- Check mode is on when `CHECK_MODE` is set to anything other than empty or `0`, so a mistyped value errs toward changing nothing.
- **Known gap in check mode.** Check has no "blocked" outcome. An obstruction that a real run refuses with a `FAIL`, such as a file where a folder should be, is reported as `DIFF`. The `dotfiles` module names the obstruction in its phrase (sprint 6, D2). A "blocked" outcome needs its own ADR and is not in v1.
- A wrong argument count, a name that is not a defined function (the formatter's included), an unknown option, `--format` without a function name, or `--passthrough` or `--format` among the six fixed arguments is itself a `FAIL`, checked before anything runs, including in check mode. `[args...]` are never read as options.

Five documented exceptions keep the same contract but change the output:

- **Homebrew** (CR-10, ADR-0005): the whole Brewfile is one item. Check is `brew bundle check`; apply is `brew bundle`, run with `--passthrough` so its output reaches the terminal unmodified; verify is `brew bundle check` again. `brew bundle check` updates Homebrew and its package data first, as `brew bundle` does. A normal run lets it, so the check sees new releases; `--check` sets `HOMEBREW_NO_AUTO_UPDATE=1`, so its `DIFF` can miss a release Homebrew has not fetched yet. Every `brew bundle` command runs with `HOMEBREW_BUNDLE_INSTALL_CLEANUP`, `HOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP` and `HOMEBREW_BUNDLE_NO_UPGRADE` cleared (FR-14.2, CR-11).
- **mise** (CR-28, ADR-0011): the whole mise config is one item. Check is `mise install --dry-run-code`, with `mise upgrade --dry-run-code` added under `--upgrade`; apply is `mise install`, then `mise upgrade --no-prune` under `--upgrade`, run with `--passthrough` so mise's output reaches the terminal unmodified; verify is the check again. Every mise call runs from `/`, with `MISE_GLOBAL_CONFIG_FILE` set to the repo's mise config, `MISE_YES=1` and `MISE_UPGRADE_AUTO_PRUNE=false`. A run therefore reads only the repo's config, never waits for an answer from mise, and never removes a runtime version.
- **Identity** (CR-30, ADR-0012): the GitHub login and the SSH key are items whose apply runs with `--passthrough`, after one `ACTION` line that says what will be asked. The output of `gh auth login` or `gh auth refresh`, and the passphrase prompts of `ssh-keygen` and `ssh-add`, reach the terminal unmodified. Each manual stop is one item. The key registrations, the identity file and every check stay captured.
- **macOS settings** (§8.5 compact form, ADR-0006, ADR-0013): one dot-padded line per intent, with current and desired values. Each intent runs through `converge --format`: the `defaults` module's formatter writes the compact message, and `converge` logs it and keeps the status (`OK`, `CHANGED`, `DIFF` or `FAIL`), the stream and the counters. The process restarts after the areas, one per domain in the module's restart map, are ordinary items under `[defaults]` (ADR-0014). An intent with a key stored with another type than its line declares never reaches `converge`: the module logs one `WARN` line in the compact form and writes nothing, in check mode too (ADR-0015).
- **Manual stops**: `lib/prompt.zsh` offers `ask <subject> <message> <validator>` (print `ACTION`, read one typed line into `$REPLY`, and ask again after a `WARN` when the answer is empty or the validator refuses it; return 2 without reading when stdin is not a terminal; ADR-0010) and `bail <message>` (print `ACTION`, return 2). In `--check` mode, stops are reported as `DIFF` and never wait.

**Preflight refusals** (FR-2.1, FR-2.2) are outside this contract: they are not managed items, because there is nothing to apply, and not manual stops, because the run cannot continue. The `preflight` module calls `log` directly: `OK` or `WARN` when a check passes, `FAIL` plus return 2 when it refuses, in `--check` mode too. A refusal never becomes `ACTION` or `DIFF`.

## 7. Logging implementation

`lib/log.zsh` is the only code that writes to the terminal (FR-15.4, ADR-0009). It exposes four functions:

```zsh
log_start <module>                     # ▶ header; sets the current module
log <STATUS> <subject> <message>       # every other line; an empty subject prints the message alone
log_finish                             # ■ header with this module's counts
log_color_on <fd>                      # 0 when lines on fd are colored; prints nothing
```

- **Status table.** One associative array maps each status to its stream, color and counter. Adding a status means adding one row. An unknown status is itself a `FAIL`, so typos fail loudly.

  | Status | Stream | Color | Counter |
  | --- | --- | --- | --- |
  | `OK` | stdout | dim | ok |
  | `CHANGED` | stdout | green | changed |
  | `DIFF` | stdout | cyan | would change |
  | `FAIL` | stderr | red | failed |
  | `WARN` | stdout | yellow | — |
  | `ACTION` | stdout | bold magenta | — |
  | `NOTE` | stdout | none | — |

- **Line anatomy:** `HH:MM:SS  STATUS   [module]  subject: message`. STATUS is padded to 7 columns and `[module]` to 27, each followed by two spaces; a longer module name is never truncated. 27 fits `[defaults.<area>]` for an area name of up to 16 characters (ADR-0014). The time comes from zsh's `strftime` (the `zsh/datetime` module), so no `date` process is spawned per line.
- **Current module:** `LOG_MODULE`, default `provision`. `log_start` sets it; lines outside any module, such as the run summary, set it directly.
- **Misuse:** an unknown status or a wrong argument count prints one `FAIL`, counts as failed, and returns 1.
- **Color** (FR-15.7): enabled per stream only if that stream is a terminal and `NO_COLOR` is unset or empty. Color covers the whole line; headers are bold. When `log_color_on 1` says color is off, the `brew` module also exports `HOMEBREW_NO_COLOR=1` (DEC-28), and the `runtimes` module runs mise with `MISE_COLOR=false` (ADR-0011).
- - **Counters:** `LOG_COUNTS`, keyed `module:counter` (`ok`, `changed`, `would_change`, `failed`); `log_start` zeroes the module's counters. Module finish lines and the run summary read the same array, so they cannot disagree.
- **Secrets:** no secret is ever passed to `log`. Passphrase prompts use non-echoing input (FR-15.8).
- **Usage text** is an exception: `bin/provision` prints it directly, to stdout for `--help` and to stderr after the `FAIL` line for a usage error. It is help, not run output.
- **Test-runner output** is another exception: `scripts/check` passes ShellSpec's report through unmodified, between its own `log` lines, because only that report can name a failing example. It is a developer tool's output, not run output.
- **Homebrew's, mise's and the identity tools' output** is the third exception: the `brew`, `runtimes` and `identity` modules run their applies through `converge --passthrough` (§6). Homebrew's progress and its own password prompt, mise's install and upgrade progress, the output of `gh auth login` and `gh auth refresh`, and the passphrase prompts of `ssh-keygen` and `ssh-add` reach the terminal unmodified (CR-10, ADR-0005; CR-28, ADR-0011; CR-30, ADR-0012).
- **No log files** (FR-15.2). Users who want a record can pipe through `tee`.

## 8. Configuration and state

| What | Where | Tracked in git | Requirement |
| --- | --- | --- | --- |
| Packages and apps | `Brewfile` | yes | FR-6, CR-8 |
| Manual setup reminders, incl. iCloud | comments in `Brewfile` | yes | FR-13.1, CR-17 |
| macOS settings | `macos/defaults.conf` | yes | FR-10 |
| Dotfiles | `home/` → linked into `$HOME` | yes | FR-8 |
| Runtime versions | `home/.config/mise/config.toml` | yes | FR-7.3 |
| Per-machine values | `.env` (repo root) | **no** | FR-3 |
| Git identity | `~/.config/git/identity`, rendered from `templates/` + `.env` | no (generated) | FR-9.4 |
| SSH passphrase | macOS Keychain | no | FR-9.5 |
| GitHub CLI login token | macOS Keychain, kept by `gh` | no | FR-3.5, CR-29 |

## 9. Privileges

Preflight asks for the admin password once (`sudo -v`). A background loop refreshes the sudo ticket about every 60 seconds and stops when the run ends. The ticket lasts until Homebrew resets it, which on a fresh run happens during the `brew` stage (§4, "Root before Homebrew"). After that, our code never asks for the password; a package installer that needs root makes Homebrew ask (FR-2.3). Only commands that need root use `sudo`; the program itself never runs as root, because Homebrew refuses to. Details and rejected alternatives: ADR-0008.

## 10. ADR index

| ADR | Title | Status |
| --- | --- | --- |
| 0001 | Repository name and layout | Accepted |
| 0002 | Implementation language: zsh | Accepted (PO override) |
| 0003 | Bootstrap loader and entry point | Accepted |
| 0004 | Test environment and strategy | Accepted; framework: ShellSpec (S-6) |
| 0005 | Homebrew integration via Brewfile | Accepted (PO override) |
| 0006 | macOS settings manifest format | Accepted (PO override) |
| 0007 | Dotfile linking mechanism | Accepted |
| 0008 | Admin privileges for the whole run | Accepted |
| 0009 | Logging library structure | Accepted |
| 0010 | Per-machine inputs: the `.env` format and the prompt | Accepted |
| 0011 | Runtimes through mise | Accepted |
| 0012 | Identity stage: SSH key, GitHub login and git identity | Accepted |
| 0013 | The settings engine, restarts and M4 evidence | Accepted; partly superseded by ADR-0014 and ADR-0015 |
| 0014 | Settings display, logout notices, restarts and the end of M4 evidence | Accepted |
| 0015 | A key stored with another type is left alone | Accepted |

## 11. Charter decision log

`DEC` IDs are referenced by the ADRs and change requests. "PO" means a Product Owner decision or override; "TL" means tech lead.

| ID | Decision | By | Recorded in |
| --- | --- | --- | --- |
| DEC-1 | Supported macOS: 26 and 27; 15 dropped | PO | CR-1 |
| DEC-2 | The daily Mac is upgraded before any project code runs on it | PO | — |
| DEC-3 | No VMs; the daily Mac is the only test environment; gaps accepted | PO | CR-2, ADR-0004 |
| DEC-4 | The stakeholder owns exactly one Mac | PO | CR-2 |
| DEC-5 | *Withdrawn with CR-3* (multi-major bail rule) | PO | CR-13 |
| DEC-6 | Two tiers: 27 verified, 26 tolerated with a warning | PO | CR-1 |
| DEC-7 | Fresh-run evidence from one planned wipe at release | PO | CR-4 |
| DEC-8 | Check mode in v1 as a SHOULD | PO | CR-5 |
| DEC-9 | *Superseded by DEC-37* (upgrade the Mac to 27 before sprint 1 starts) | PO | — |
| DEC-10R | zsh 5.9 for all code (overrides DEC-10, bash 3.2) | PO | ADR-0002 |
| DEC-11 | The bootstrap is a loader, not the provisioner | TL | ADR-0003 |
| DEC-12 | *Withdrawn* (ShellCheck scope) | PO | CR-7 |
| DEC-13 | A re-run executes the local checkout as it stands; never pulls | PO | CR-6, ADR-0003 |
| DEC-14 | Repo `panningforbacon/dotfiles` | PO | ADR-0001 |
| DEC-15 | Checkout at `~/.dotfiles` | PO | ADR-0001 |
| DEC-16R | Brewfile is the package manifest; notes are comments (overrides DEC-16) | PO | CR-8, ADR-0005 |
| DEC-17R | Settings file mimics `defaults write` syntax (overrides DEC-17) | PO | ADR-0006 |
| DEC-18 | Scripts use `#!/bin/zsh -f`; functions start with `emulate -L zsh` | TL | ADR-0002 |
| DEC-19 | Strict-mode options, confirmed against the zsh 5.9 manual | TL | ADR-0002 |
| DEC-20R | Homebrew's own behavior and output; Brewfile is one logged item (overrides DEC-20) | PO/TL | CR-10, ADR-0005 |
| DEC-21R | No filtering of Brewfile entry types; rule stated in a Brewfile comment (overrides DEC-21) | PO/TL | ADR-0005 |
| DEC-22 | `# area: intent` headers group settings lines; free comments use `##` | TL | ADR-0006 |
| DEC-23 | `[logout]` flag on the header (the `[fda]` flag was removed with CR-12) | TL | ADR-0006 |
| DEC-24 | *Withdrawn:* `@function` escape hatch; no remaining row needs it | TL | ADR-0006 |
| DEC-25 | Settings lines are parsed, never `eval`ed | TL | ADR-0006 |
| DEC-26 | sudo keep-alive | TL | ADR-0008 |
| DEC-27 | Single logging library | TL | ADR-0009 |
| DEC-28 | `HOMEBREW_NO_COLOR` follows our color decision | TL | ADR-0005 |
| Q16 | Homebrew upgrades on every run | PO | CR-11 |
| DEC-29 | Logging API is one table-driven `log STATUS subject message` function, plus start and finish headers | PO/TL | ADR-0009 |
| DEC-30 | Reduced status vocabulary: one line per item | PO | CR-18, ADR-0009 |
| DEC-31 | Scope cuts: Safari/FDA, macOS updates, template defaults, tarball path, three ⚠ settings, iCloud stop | PO | CR-12 to CR-17 |
| DEC-32 | GitHub Issues are created and processed by hand, no automation | PO | `docs/working-agreements.md` §4 |
| DEC-33 | Only `type/…` labels up front; an `epic/…` label is created the first time an issue needs it | TL | `docs/working-agreements.md` §4 |
| DEC-34 | mise runtimes upgrade only with `--upgrade`; Homebrew upgrades every run | PO | CR-11 |
| DEC-35 | Dotfile linking per ADR-0007: own code, one symlink per file, git config split | PO | ADR-0007 |
| DEC-36 | License: MIT | PO | `LICENSE` (sprint 1, issue 1) |
| DEC-37 | The Mac stays on macOS 26 through sprint 7 and is upgraded to 27 before sprint 8. Supersedes DEC-9. Fixtures and live checks from sprints 2 to 7 are repeated on 27 after the upgrade | PO | `docs/release-plan.md`, ADR-0004 |

## 12. Code comments

The scripts are read by someone learning zsh from them. Comments serve that reader. This section applies to every zsh file the project owns: `bootstrap.zsh`, `bin/`, `lib/`, `modules/` and `scripts/`. It does not apply to `tests/vendor/`.

A file contains four kinds of comment and nothing else:

| Kind | Where | Form | Says |
| --- | --- | --- | --- |
| Header notes | End of the file header | Labelled lines and a call tree | How the file is put together |
| Event heading | Above a block | A few words ending in a period | What stage comes next |
| Aside | Under a heading, or above a line | One or two plain sentences | What the code cannot say for itself |
| Idiom note | Above the line it explains | Starts `# idiom:` | What a piece of zsh syntax means |

Two things look like comments and are not covered: lines a tool reads (the shebang, `# shellcheck` directives) are code, and function signature lines (§12.2, §12.6) are kept as they are.

### 12.1 Rules for every comment

- **No citations.** A comment never points at a document or an ID: no ADR numbers, section numbers (§), requirement or change-request IDs (FR-, NFR-, CR-), decision IDs (DEC-), metric IDs (M2, M4), spike IDs (S-), sprint or issue numbers. If a fact needs its citation to make sense, state the fact plainly. The reasoning stays in `docs/`; the code says what is true.
- **No restating.** A comment that says what the code already says is deleted. Header notes are the one exception (§12.2).
- **Tone.** Quiet and factual, as if said to a new colleague. No jokes, no metaphors, no addressing the reader as "you".
- **Width.** Comments wrap at 78 columns, indentation included. The usage line in a file header is not wrapped.
- **Trailing comments.** A comment may follow code on the same line only if the whole line fits in 78 columns. Otherwise it goes above the line.

### 12.2 File header

The header is one comment block, in this order:

1. The shebang.
2. The purpose line: `# <path>: <what the file is for>.`
3. How the file is used: `# Sourced by bin/provision; not executed on its own.`
4. One usage line per public function, indented three spaces.
5. Header asides: facts about the file as a whole.
6. An empty comment line, then the header notes.

**Header notes** teach how a zsh file is structured and how it reaches other files. They use these labels, in this order. A label with nothing to say is left out.

| Label | Content |
| --- | --- |
| `# at source:` | What executes when the file is sourced (`zmodload`, `typeset`, top-level calls), as opposed to what is only defined. In a file that is executed, the label is `# at run:`. |
| `# calls:` | A call tree in the style of the Unix `tree` command, drawn with box-drawing characters (`├──`, `└──`, `│`). One tree per public function, children in call order. Only functions defined in this file. A function that appears twice is expanded the first time only. |
| `# outside:` | Functions this file calls but does not define. Names only. |
| `# contract:` | For the public functions: return codes, what is left in `$REPLY`, what is printed. |
| `# globals:` | Global parameters this file defines, reads or writes. |

Rules for header notes:

- **Only what the file shows.** A note states nothing that cannot be checked against the file it sits in. It does not name the file an outside function lives in, and it does not describe load order. The sourcing line (item 3) is the one cross-file statement a header makes.
- **In every file.** Header notes are written even where they repeat a pattern found across the repo, such as the `mod_<name>_run` skeleton.
- **About 15 lines.** When the notes run longer, collapse the deepest level of the tree first, then drop `globals:`, then drop `outside:`. The contract is never cut.
- **The tree shows who calls whom, not when.** A function that runs only on one branch appears next to its siblings without a condition.
- **Contracts appear twice.** A public function's contract is stated in the header and next to the function. The two must agree. A private function's contract is stated next to the function only.

Example:

```zsh
#!/bin/zsh -f
# modules/preflight.zsh: refuses unsupported hardware and macOS versions
# before any stage changes the machine.
# Sourced by bin/provision; not executed on its own.
#
# This stage only reads. A refusal is a FAIL line plus return 2, in check
# mode too: it is not a manual stop, so it never becomes ACTION or DIFF.
#
# at source: defines two global arrays and the functions; runs nothing.
# calls:
#   mod_preflight_run
#   ├── _preflight_check_hardware
#   │   ├── _preflight_probe_arm64
#   │   └── _preflight_is_arm64
#   └── _preflight_check_macos
#       ├── _preflight_probe_product_version
#       ├── _preflight_macos_major
#       └── _preflight_macos_tier
# outside: log_start, log, log_finish.
# contract: mod_preflight_run returns 0 to continue, 2 to refuse. Helpers
#   answer through $REPLY.
# globals: reads PREFLIGHT_VERIFIED_MAJORS and PREFLIGHT_TOLERATED_MAJORS.
```

### 12.3 Event headings

A short line announcing what the next block does, like a stage in a sequence: `# Clone.` `# Verify.` `# Check mode: report and leave.`

- Used only where a function has distinct stages. A function that does one thing has none.
- Placed directly above the block, at the block's indentation.

### 12.4 Asides

An aside carries what the code cannot say: why it is done this way, what is deliberately not done, what would go wrong otherwise.

- Placed directly under an event heading, or directly above the line it concerns.
- Short and plain. One fact per sentence.
- An aside is never dropped for being inconvenient to word. If a rewrite changes its wording, the fact survives.

### 12.5 Idiom notes

An idiom note names and explains zsh syntax a learner would not guess: parameter expansion flags, glob qualifiers, subscript flags, test operators, `exec`, quoting forms.

- Starts `# idiom:` and sits directly above the line that uses the syntax.
- Written at the first occurrence in each file. Files are read on their own, so a note in one file does not excuse another.
- When a comment mixes syntax with a reason, it is split: the reason becomes an aside, the syntax an idiom note.
- Traps get a note even when the syntax looks ordinary. Example: `output=$(cmd)` carries the status of `cmd`, and `local output=$(cmd)` does not.

**Excluded idioms.** These appear in nearly every file and are taken as known. They get no idiom note:

| Syntax | Meaning |
| --- | --- |
| `emulate -L zsh`, with any `setopt` on the same line | Resets options to zsh defaults for the length of the function, then sets the listed ones, also for that function only |
| `print -r --` | Prints without interpreting backslash escapes; `--` ends the options |
| `local -i` | Declares an integer |
| `typeset -g`, `-ga`, `-gA` | Declares a global parameter, array or associative array, even when the file is sourced from inside a function |
| `${name:-word}` | Expands to `word` when `name` is unset or empty |

An idiom joins this list when it both recurs across the repo and is familiar to the reader. Recurrence alone is not enough: a rare-looking form such as `<->` or a bare `#` inside `(( ))` keeps its note.

### 12.6 Function comments

- A function that takes arguments has a signature line directly above it: `# _name <arg> <arg>`. The description starts on the next line.
- One line, `# Private helpers.`, separates the public functions from the private ones.
- A function that needs no signature and no aside has no comment.

Example of a function body:

```zsh
  # Clone.
  # Output captured, so git's message fits inside one FAIL line.
  # GIT_TERMINAL_PROMPT=0: git answers a wrong URL with a username prompt,
  # which with output hidden would look like a hang. This makes it a failure.
  if ! output=$(GIT_TERMINAL_PROMPT=0 $git clone --quiet -- $url $dir 2>&1); then
  ...
  # Verify.
  # CHANGED is only logged for a change that was read back.
  if [[ ! -f $dir/bin/provision ]]; then
```

### 12.7 Comment-only changes

- A change that rewrites comments leaves the code byte-for-byte identical. The check is mechanical: with comment lines removed, the old and new files do not differ, and `zsh -n` passes.
- A comment found to contradict the code is not fixed in a comment-only change. Neither side is edited; the contradiction is reported, and the fix is a change of its own.

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-09-28 | First draft from charter rounds 1–5. |
| 0.2 | 2026-09-28 | Applied CR-12 to CR-18 and DEC-29 to DEC-33: fewer stages, one-line-per-item converge, table-driven logging, clone-based bootstrap. |
| 1.0 | 2026-09-29 | Resolved the last open items: DEC-34 to DEC-36; ADR-0007 accepted. Charter accepted by PO. |
| 1.1 | 2026-10-01 | §4: summary lines, modules loaded before the first stage, runner `FAIL`s. §7: usage-text exception (sprint 1, issue 5). |
| 1.2 | 2026-10-02 | §3: exit code 2 covers preflight refusals and takes precedence over 1. §6: preflight refusals are `FAIL` lines, never `ACTION` or `DIFF` (sprint 1, preflight story). |
| 1.3 | 2026-10-03 | §3: loader steps updated for check mode without a checkout, the Command Line Tools completion check, and the occupied-directory `FAIL` (sprint 1, issue 8; ADR-0003 v0.3). |
| 1.4 | 2026-10-04 | §12 added: code comment standard (four comment kinds, header notes with call tree, idiom exclusions). |
| 1.5 | 2026-12-06 | Requirements now PRD v1.5. §2: v1.5 change-request file. §4: root stages run before the first non-fast-path `brew` command; Homebrew's prompt makes six expected stops (CR-20, spike S-2). §7: `log_start <module>`, no item count (CR-22). §9: the ticket lasts until Homebrew resets it. §11: DEC-37 added; DEC-9 superseded. |
| 1.6 | 2026-12-06 | Requirements now PRD v1.6. §2: v1.6 change-request file; `lib/prompt.zsh` also takes typed answers. §5: `INPUTS` is the shared state from `inputs`, in place of "the `.env` values". §6: `ask` joins the manual-stop helpers. §10: ADR-0010 added (sprint 3, issue 1). |
| 1.7 | 2026-12-07 | §2: `.gitignore` also lists `.env.tmp` (issue 37). |
| 1.8 | 2026-12-07 | §6: `converge --passthrough`; its outcome rows and misuse rule; the Homebrew exception names it. §7: Homebrew's output listed as an exception (issue 44). |
| 1.8 | 2026-12-07 | §5: the Homebrew environment set by the `brew` stage is shared state. §7: `log_color_on` (issue 46). |
| 1.9 | 2026-12-07 | §4: the Brewfile pointer ends the summary of a run that exits 0, in both modes (sprint 4, D4; issue 48). |
| 1.10 | 2026-12-07 | §4: the runtimes row cites CR-28 and ADR-0011. §6: mise joins the documented exceptions. §7: mise's output joins Homebrew's exception; `MISE_COLOR` follows our color. §10: ADR-0011 added (sprint 5, issue 54). |
| 1.11 | 2026-12-08 | Requirements now PRD v1.7. §2: v1.7 change-request file. |
| 1.12 | 2026-12-09 | §2: the Ghostty config file is `config.ghostty`, checked against Ghostty 1.4.0 (issue 74). |
| 1.13 | 2026-12-09 | Requirements now PRD v1.8. §2: v1.8 change-request file and `modules/identity.zsh`. §4: the identity row cites CR-29, CR-30 and ADR-0012; the SSH passphrase stop is typed three times and the count stays six (spike S-8). §6: the identity stage joins the documented exceptions. §7: the identity tools' output joins the third exception. §8: the GitHub CLI's login token. §10: ADR-0012 added (sprint 7, issue 80). |
| 1.14 | 2026-12-11 | Requirements now PRD v1.9. §2: v1.9 change-request file, `modules/defaults.zsh` and `docs/m4-evidence.md`. §4: the settings row cites CR-32, ADR-0006 and ADR-0013. §6: `converge --format` and its misuse rule; in the settings exception, the module's formatter writes the message and `converge` logs it. §10: ADR-0013 added (sprint 8, issue 92). |
| 1.15 | 2026-12-13 | Requirements now PRD v1.10. §2: v1.10 change-request file; `defaults.zsh` cites ADR-0014; `m4-evidence.md` marked retired. §4: the settings and summary rows cite ADR-0014; the summary gains the logout notice; its lines use the 27-wide module column. §5: `DEFAULTS_LOGOUT`. §6: `CHANGED` confirms the desired state, and for a setting not its effect; the settings exception names the restart map. §7: the module column is 27 wide. §10: ADR-0014 added; ADR-0013 partly superseded (sprint 9, issue 109). |
| 1.16 | 2026-12-13 | Requirements now PRD v1.11. §2: v1.11 change-request file; `defaults.zsh` cites ADR-0015; `m4-evidence.md` removed, as #117 deleted it. §4: the settings row cites CR-36 and ADR-0015. §6: the settings exception names the type warning. §10: ADR-0015 added; ADR-0013 partly superseded by it too (sprint 9, issue 116). |
| 1.17 | 2026-12-13 | §2 and §6: `wait_for_user` removed; it was never written. §6: the check-mode known gap, which the spec for the `defaults` module now cites (sprint 10, D1; issue #ISSUE_NO). |
| 1.18 | 2026-12-13 | §4: "Root before Homebrew" gives Homebrew's sudo reset as of release 7.0.8, rechecked on 7.0.21. §9: the ticket lasts until that reset, during the `brew` stage. The rule and the six expected stops are unchanged (issue 128). |