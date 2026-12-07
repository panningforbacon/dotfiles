#!/bin/zsh -f
# modules/brew.zsh: the packages and apps stage.
# Sourced by bin/provision; not executed on its own.
#
# For now it manages one item, Homebrew itself: installed when missing, then
# put on PATH for the rest of this run. Nothing in the home folder is written.
# Reading the version and printing the shell setup are the two brew commands
# that leave the sudo ticket alone. The installer ends by running brew, which
# resets the ticket, so every stage that needs root runs before this one.
#
# at source: defines DOTFILES_BREW_PREFIX, DOTFILES_BREW_INSTALL_URL and the
#   functions; runs nothing.
# calls:
#   mod_brew_run
#   ├── _brew_color
#   ├── _brew_homebrew
#   │   ├── _brew_probe
#   │   └── _brew_version_state
#   └── _brew_shellenv
#   passed by name to converge: _brew_hb_check (├── _brew_probe,
#   _brew_version_state), _brew_hb_apply, _brew_hb_verify
# outside: log_start, log, log_finish, log_color_on, converge.
# contract: mod_brew_run returns 0 when no item failed, 1 otherwise.
#   Helpers answer through $REPLY.
# globals: defines and reads DOTFILES_BREW_PREFIX and
#   DOTFILES_BREW_INSTALL_URL. Exports HOMEBREW_NO_COLOR when color is off,
#   and PATH and the HOMEBREW_ variables that brew shellenv sets.

# Where Homebrew lives on Apple Silicon. Tests point this at a stand-in.
typeset -g DOTFILES_BREW_PREFIX=${DOTFILES_BREW_PREFIX:-/opt/homebrew}

# Homebrew's installer, from the head of its repository, as Homebrew's own
# documentation gives it. Tests point this at a stand-in script.
typeset -g DOTFILES_BREW_INSTALL_URL=${DOTFILES_BREW_INSTALL_URL:-https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh}

mod_brew_run() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  log_start brew
  _brew_color

  # Install Homebrew.
  # Nothing else in this stage can run without it, so a FAIL ends the stage.
  if ! _brew_homebrew; then
    log_finish
    return 1
  fi

  # Put brew on PATH.
  # In check mode Homebrew may still be missing, and then there is nothing
  # to set up.
  # idiom: [[ -x file ]] is true when the file exists and may be executed.
  if [[ -x $DOTFILES_BREW_PREFIX/bin/brew ]] && ! _brew_shellenv; then
    log_finish
    return 1
  fi

  log_finish
  return 0
}

# --- private -----------------------------------------------------------------

# Homebrew colors its own output. When this run's output is not colored,
# Homebrew's is turned off too, so the two never disagree.
_brew_color() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  log_color_on 1 && return 0
  # idiom: export marks a parameter for child processes. In zsh it also
  # makes the parameter global, even inside a function.
  export HOMEBREW_NO_COLOR=1
}

# Returns 0, or 1 after a FAIL.
_brew_homebrew() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local brew=$DOTFILES_BREW_PREFIX/bin/brew

  # Refuse a brew that does not answer.
  # converge would take it for missing and run the installer over an
  # existing install. So a brew that is there is read once here first, and
  # one that does not answer is one FAIL that quotes it.
  # idiom: [[ -e file ]] is true when the file exists.
  if [[ -e $brew ]]; then
    local -i rc
    _brew_probe
    rc=$?
    local raw=$REPLY
    if ! _brew_version_state $rc "$raw"; then
      # idiom: ${var//pattern/repl} replaces every match; $'\n' is a newline.
      # The quoted output stays on one log line.
      log FAIL Homebrew "$brew --version did not answer as expected (got '${raw//$'\n'/; }') — run $brew doctor, fix what it reports, then re-run"
      return 1
    fi
  fi

  converge --passthrough Homebrew installed \
    'fix the cause the installer names, then re-run' \
    _brew_hb_check _brew_hb_apply _brew_hb_verify
}

# Sets REPLY to what brew --version printed, both streams, and returns its
# exit status. The only place this module reads Homebrew's state.
_brew_probe() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: a plain assignment from $(...) has the exit status of the
  # command inside, which becomes this function's status.
  REPLY=$($DOTFILES_BREW_PREFIX/bin/brew --version 2>&1)
}

# The three converge steps. Each runs in a subshell and prints one phrase.

_brew_hb_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  if [[ ! -e $DOTFILES_BREW_PREFIX/bin/brew ]]; then
    print -r -- missing
    return 1
  fi
  local -i rc
  _brew_probe
  rc=$?
  local raw=$REPLY
  if ! _brew_version_state $rc "$raw"; then
    print -r -- "not answering ('$raw')"
    return 1
  fi
  print -r -- "installed (Homebrew $REPLY)"
}

# Downloads the installer, then runs it. The one-line form Homebrew
# documents runs an empty script, and succeeds, when the download fails;
# two steps let a failed download fail with curl's own message.
# Full paths, so no other curl or bash on PATH is the one that runs.
# NONINTERACTIVE=1 stops the installer from asking to continue. It needs
# admin rights and uses the sudo ticket the run already holds. Without one
# it stops with its own message instead of asking for the password.
_brew_hb_apply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local script

  # Download.
  # -f makes an HTTP error a failure, -sS hides the progress bar but keeps
  # the error message, -L follows redirects.
  script=$(/usr/bin/curl -fsSL $DOTFILES_BREW_INSTALL_URL) || return $?

  # Run.
  # idiom: NAME=value before a command sets the variable for that command
  # only.
  NONINTERACTIVE=1 /bin/bash -c "$script"
}

_brew_hb_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _brew_hb_check
}

# Puts brew on PATH and sets the HOMEBREW_ variables, in this process only,
# so later steps of the run find brew by name. brew shellenv prints the
# commands that do so, and eval runs them here. The shell is named, because
# brew otherwise guesses it from the process that started it.
# Returns 0, or 1 after a FAIL.
_brew_shellenv() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local brew=$DOTFILES_BREW_PREFIX/bin/brew out found
  local remedy="run $brew doctor, fix what it reports, then re-run"

  # Read the setup.
  if ! out=$($brew shellenv zsh 2>&1); then
    log FAIL Homebrew "$brew shellenv failed (${out//$'\n'/; }) — $remedy"
    return 1
  fi

  # Apply it.
  # idiom: eval runs a string as zsh code in this shell, so what it sets
  # stays set after it returns.
  if ! eval "$out"; then
    log FAIL Homebrew "could not apply what $brew shellenv printed — $remedy"
    return 1
  fi

  # Check it.
  # brew shellenv prints nothing when PATH already starts with Homebrew's
  # folders, so the check is on the result, not on the output.
  # brew names its prefix with symlinks resolved, so both paths are
  # resolved before they are compared. On macOS, /var and /tmp are links
  # into /private, so one folder can be written two ways.
  # idiom: whence -p prints the path that a command name resolves to on
  # PATH, ignoring functions and builtins.
  found=$(whence -p brew) || found=''
  # idiom: the :A modifier makes a path absolute and resolves symlinks.
  # Quoted, so the right side is compared as text, not as a pattern.
  if [[ -n $found && ${found:A} == "${brew:A}" ]]; then
    return 0
  fi
  log FAIL Homebrew "expected brew on PATH to be $brew, found ${found:-nothing} — $remedy"
  return 1
}

# Everything below takes text and is pure.

# _brew_version_state <exit status> <brew --version output>
# Sets REPLY to the version and returns 0 when brew exited 0 and its first
# line is `Homebrew <version>`. Returns 1, with REPLY empty, for anything
# else: a guess here would decide whether the installer runs over an
# existing install. Lines after the first name the taps, if any, and are not
# read.
_brew_version_state() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  REPLY=''
  (( $1 == 0 )) || return 1
  # idiom: ${var%%pattern} removes the longest matching suffix, here
  # everything from the first newline on.
  local first=${2%%$'\n'*}
  # idiom: ? matches any one character and * any run, so 'Homebrew '?* is
  # the word and a space followed by at least one character.
  [[ $first == 'Homebrew '?* ]] || return 1
  # idiom: ${var#pattern} removes the shortest matching prefix.
  REPLY=${first#Homebrew }
}
