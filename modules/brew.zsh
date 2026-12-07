#!/bin/zsh -f
# modules/brew.zsh: the packages and apps stage.
# Sourced by bin/provision; not executed on its own.
#
# It manages two items. Homebrew itself is installed when missing, then put
# on PATH for the rest of this run. The Brewfile is one item: brew bundle
# installs and upgrades everything in it and removes nothing else. Nothing
# in the home folder is written.
# Reading the version and printing the shell setup are the two brew commands
# that leave the sudo ticket alone. The installer ends by running brew, which
# resets the ticket, so every stage that needs root runs before this one.
#
# at source: defines DOTFILES_BREW_PREFIX, DOTFILES_BREW_INSTALL_URL and the
#   functions; runs nothing.
# calls:
#   mod_brew_run
#   ├── _brew_color
#   ├── _brew_homebrew (_brew_probe, _brew_version_state)
#   ├── _brew_shellenv
#   └── _brew_brewfile (_brew_bundle_probe, _brew_bundle_state)
#   passed by name to converge: _brew_hb_check, _brew_hb_apply,
#   _brew_hb_verify, _brew_bf_check, _brew_bf_apply, _brew_bf_verify
# outside: log_start, log, log_finish, log_color_on, converge.
# contract: mod_brew_run returns 0 when no item failed, 1 otherwise.
#   Helpers answer through $REPLY, or $reply for a list.
# globals: defines and reads DOTFILES_BREW_PREFIX and
#   DOTFILES_BREW_INSTALL_URL; reads DOTFILES_DIR and CHECK_MODE. Exports
#   HOMEBREW_NO_COLOR when color is off, and PATH and the HOMEBREW_
#   variables that brew shellenv sets.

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

  # Converge the Brewfile.
  # Only check mode gets here without Homebrew, and then nothing can read
  # the Brewfile.
  local -i failed=0
  if [[ -x $DOTFILES_BREW_PREFIX/bin/brew ]]; then
    _brew_brewfile || failed=1
  else
    log NOTE Brewfile 'checked once Homebrew is installed'
  fi

  log_finish
  return $failed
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

# Returns 0, or 1 after a FAIL.
_brew_brewfile() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local brew=$DOTFILES_BREW_PREFIX/bin/brew file=$DOTFILES_DIR/Brewfile

  # Refuse output the parser does not know.
  # brew bundle check exits 1 for a Brewfile that is not satisfied, and
  # also for one that is missing or broken. converge would take a broken
  # one for unsatisfied, and print DIFF in check mode. So the state is read
  # once here first, and output nobody recognizes is one FAIL that quotes
  # it.
  local -i rc
  _brew_bundle_probe
  rc=$?
  local raw=$REPLY
  _brew_bundle_state $rc "$raw"
  if (( $? == 2 )); then
    log FAIL Brewfile "brew bundle check did not answer as expected (got '${raw//$'\n'/; }') — run $brew bundle check --verbose --file $file, fix what it reports, then re-run"
    return 1
  fi

  # An app installed by hand blocks its cask, and Homebrew names the app.
  converge --passthrough Brewfile satisfied \
    'if Homebrew says an app is already installed, remove that app, then re-run; otherwise fix what Homebrew reports above, then re-run' \
    _brew_bf_check _brew_bf_apply _brew_bf_verify
}

# Sets REPLY to what brew bundle check printed, both streams, and returns
# its exit status. The only place this module reads the Brewfile's state.
# --verbose lists every entry that is not satisfied, instead of stopping at
# the first.
_brew_bundle_probe() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: $(...) runs its commands in a subshell, so what _brew_bundle_env
  # changes ends with it. The status is that of the last command inside.
  REPLY=$(
    _brew_bundle_env
    $DOTFILES_BREW_PREFIX/bin/brew bundle check --verbose \
      --file $DOTFILES_DIR/Brewfile 2>&1
  )
}

# Prepares the environment for one brew bundle command. Call it only in a
# subshell: it changes the environment of the shell that calls it.
# Three Homebrew Bundle settings in the user's environment would change what
# the run does. Two make brew bundle remove everything the Brewfile does not
# list, and one stops it from upgrading.
# brew bundle updates Homebrew and its package data before it runs, at most
# once a day. A normal run lets it, so the check sees new releases. Check
# mode stops it, because updating Homebrew is a change.
_brew_bundle_env() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  unset HOMEBREW_BUNDLE_INSTALL_CLEANUP HOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP \
    HOMEBREW_BUNDLE_NO_UPGRADE
  # idiom: ${CHECK_MODE:-} is empty when CHECK_MODE is unset, so the test
  # also works under NO_UNSET.
  # Anything but unset, empty or 0 means check mode, the rule converge uses.
  if [[ -n ${CHECK_MODE:-} && $CHECK_MODE != 0 ]]; then
    export HOMEBREW_NO_AUTO_UPDATE=1
  fi
}

# The three converge steps for the Brewfile. Each runs in a subshell and
# prints one phrase.

_brew_bf_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local -i rc
  _brew_bundle_probe
  rc=$?
  local raw=$REPLY
  _brew_bundle_state $rc "$raw"
  # idiom: a case pattern may be written (pattern), with the opening
  # parenthesis as well as the closing one.
  case $? in
    (0)
      print -r -- satisfied
      ;;
    (1)
      _brew_bundle_phrase $reply
      print -r -- $REPLY
      return 1
      ;;
    (*)
      print -r -- "unreadable ('$raw')"
      return 1
      ;;
  esac
}

# Installs what is missing and upgrades what is outdated. Never cleanup,
# which would remove what the Brewfile does not list.
# A cask whose installer needs root makes Homebrew ask for the password
# itself. The terminal is this command's input, so the prompt reaches the
# user.
_brew_bf_apply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: ( ... ) runs its commands in a subshell, so what
  # _brew_bundle_env changes ends with it.
  (
    _brew_bundle_env
    $DOTFILES_BREW_PREFIX/bin/brew bundle install --file $DOTFILES_DIR/Brewfile
  )
}

_brew_bf_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _brew_bf_check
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

# _brew_bundle_state <exit status> <brew bundle check --verbose output>
# Returns 0 when the Brewfile is satisfied. Returns 1 when it is not, with
# reply set to the entries Homebrew lists, in its order. Returns 2, with
# reply empty, for anything else: a guess here would decide whether brew
# bundle runs.
# Homebrew prints the same line for a missing entry and an outdated one, so
# the two are not told apart. Lines before the verdict, such as the report
# of an update Homebrew just made, are not read.
_brew_bundle_state() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL EXTENDED_GLOB
  reply=()
  # idiom: "${(@f)var}" splits the value into lines; @ inside double quotes
  # keeps empty lines as elements.
  local -a lines=( "${(@f)2}" )
  local line
  local satisfied="The Brewfile's dependencies are satisfied."
  local unsatisfied="brew bundle can't satisfy your Brewfile's dependencies."
  local -i verdict

  # Satisfied.
  # idiom: ${array[(Ie)value]} is the index of the last element exactly
  # equal to value, or 0 when there is none.
  if (( $1 == 0 )); then
    verdict=${lines[(Ie)$satisfied]}
    (( verdict )) && return 0
    return 2
  fi

  # Not satisfied.
  # Each entry is one line starting with an arrow. The name is taken from
  # the usual wording; any other wording is kept whole.
  (( $1 == 1 )) || return 2
  verdict=${lines[(Ie)$unsatisfied]}
  (( verdict )) || return 2
  # idiom: local match keeps the backreference arrays out of the caller.
  local -a match mbegin mend
  # idiom: $lines[verdict+1,-1] is a slice: from the element after the
  # verdict to the last.
  for line in $lines[verdict+1,-1]; do
    [[ $line == '→ '* ]] || continue
    # idiom: (#b) turns on backreferences: the text matched by each pair of
    # unquoted parentheses lands in $match. Quoted text is literal.
    if [[ $line == (#b)'→ '(Formula|Cask|Tap)' '(*)' needs to be installed or updated.' ]]; then
      reply+=( $match[2] )
    else
      reply+=( ${line#'→ '} )
    fi
  done
  (( $#reply )) && return 1
  return 2
}

# _brew_bundle_phrase <entry>...
# Sets REPLY to the observed state for the entries brew bundle check
# listed: how many, then the first five by name.
_brew_bundle_phrase() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local names
  # idiom: ${(j:, :)array} joins the elements with a comma and a space.
  # ${@[1,5]} is the first five arguments.
  names=${(j:, :)${@[1,5]}}
  (( $# > 5 )) && names+=" and $(( $# - 5 )) more"
  REPLY="$# to install or update ($names)"
}
