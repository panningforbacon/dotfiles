#!/bin/zsh -f
# modules/runtimes.zsh: the language runtimes stage.
# Sourced by bin/provision; not executed on its own.
#
# It manages one item: every runtime version the repo's mise config
# declares. mise reads that file directly, so the stage works before any
# dotfile is linked. The module names no tool and no version: adding a
# version to the config and re-running installs it. mise's own install
# progress reaches the terminal. Nothing here needs root.
#
# at source: defines DOTFILES_MISE and the functions; runs nothing.
# calls:
#   mod_runtimes_run
#   └── _runtimes_color
#   passed by name to converge: _runtimes_check, _runtimes_apply and
#   _runtimes_verify, which all run mise through _runtimes_mise
# outside: log_start, log, log_finish, log_color_on, converge.
# contract: mod_runtimes_run returns 0 when no item failed, 1 otherwise.
#   Helpers answer through $REPLY.
# globals: defines and reads DOTFILES_MISE; reads DOTFILES_DIR and
#   CHECK_MODE.

# The mise command: a name looked up on PATH, or a full path. The brew stage
# puts Homebrew's mise on PATH. Tests point this at a stand-in.
# idiom: ${name:-word} expands to word when name is unset or empty.
typeset -g DOTFILES_MISE=${DOTFILES_MISE:-mise}

mod_runtimes_run() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  log_start runtimes
  local config=$DOTFILES_DIR/home/.config/mise/config.toml mise

  # Refuse a missing config.
  # mise reads a config path that does not exist as a config that declares
  # nothing, and then reports every tool installed. Without this test a
  # deleted file would print OK.
  # idiom: [[ -f file ]] is true when the file exists and is a regular file.
  if [[ ! -f $config ]]; then
    log FAIL Runtimes 'home/.config/mise/config.toml is missing — restore it (git status shows what changed), then re-run'
    log_finish
    return 1
  fi

  # Find mise.
  # In check mode on a fresh Mac, Homebrew has not installed it yet.
  # idiom: whence -p prints the path a command resolves to on PATH,
  # ignoring functions and builtins, and fails when there is none. A name
  # that contains a slash is taken as a path and must be executable.
  if ! mise=$(whence -p -- $DOTFILES_MISE); then
    # Anything but unset, empty or 0 means check mode, the rule converge
    # uses.
    if [[ -n ${CHECK_MODE:-} && $CHECK_MODE != 0 ]]; then
      log NOTE Runtimes 'checked once mise is installed'
      log_finish
      return 0
    fi
    log FAIL Runtimes "mise not found (looked for '$DOTFILES_MISE') — check that the Brewfile lists mise, then re-run"
    log_finish
    return 1
  fi

  # Converge.
  # The three steps get mise, the config and the color decision as
  # arguments: they run in subshells and cannot reach this function's
  # locals.
  _runtimes_color
  local color=$REPLY
  local -i failed=0
  converge --passthrough Runtimes installed \
    'fix the cause mise reports above, then re-run' \
    _runtimes_check _runtimes_apply _runtimes_verify \
    $mise $config $color || failed=1

  log_finish
  return $failed
}

# --- private -----------------------------------------------------------------

# Sets REPLY to on or off. mise colors its own output; when this run's
# output is not colored, mise's is turned off too, so the two never
# disagree. The decision is made here, before converge: inside a captured
# step stdout is a pipe, so log_color_on would always answer off.
_runtimes_color() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  if log_color_on 1; then
    REPLY=on
  else
    REPLY=off
  fi
}

# _runtimes_mise <mise> <config> <color> <mise argument>...
# Runs one mise command and returns its status. The only place mise runs.
# It runs from /, because mise also reads config files from the current
# folder and every folder above it, and none sits on the path to /.
# MISE_YES answers yes to anything mise would ask, so mise never waits on
# the terminal. Automatic pruning is off, so no command the run makes
# removes an installed version.
_runtimes_mise() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local mise=$1 config=$2 color=$3
  shift 3
  # idiom: ( ... ) runs its commands in a subshell, so the cd and the
  # exports end with it and never reach the rest of the run.
  (
    cd / || exit 1
    export MISE_GLOBAL_CONFIG_FILE=$config MISE_YES=1 MISE_UPGRADE_AUTO_PRUNE=false
    if [[ $color == off ]]; then
      export MISE_COLOR=false
    fi
    $mise "$@"
  )
}

# The three converge steps. Each runs in a subshell, receives
# <mise> <config> <color>, and prints one phrase.

# mise reports on stderr: one line per missing version, or one line saying
# every tool is installed. It exits 1 when a version is missing, and also
# when the config cannot be read; its report says which, and the report is
# what the DIFF or FAIL line quotes.
_runtimes_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local report
  if report=$(_runtimes_mise "$@" install --dry-run-code 2>&1); then
    print -r -- installed
  else
    local -i rc=$?
    # idiom: ${name:-word} also covers a report that is empty.
    print -r -- "${report:-mise exited $rc without a report}"
    return $rc
  fi
}

# Installs every declared version that is missing. Output is not captured:
# mise's progress reaches the terminal as it happens.
_runtimes_apply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _runtimes_mise "$@" install
}

_runtimes_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _runtimes_check "$@"
}
