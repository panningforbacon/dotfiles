#!/bin/zsh -f
# modules/security.zsh: the security baseline stage.
# Sourced by bin/provision; not executed on its own.
#
# For now it manages one item, the application firewall (FR-5.2). Turning it
# on needs root, so this stage runs before the first `brew` command, while
# the sudo ticket from preflight is still valid (ADR-0008).
#
# at source: defines DOTFILES_SOCKETFILTERFW and the functions; runs nothing.
# calls:
#   mod_security_run
#   └── _security_firewall
#       ├── _security_probe_firewall
#       └── _security_firewall_state
#   passed by name to converge:
#   ├── _security_fw_check
#   │   ├── _security_probe_firewall
#   │   └── _security_firewall_state
#   ├── _security_fw_apply
#   └── _security_fw_verify
#       └── _security_fw_check
# outside: log_start, log, log_finish, converge.
# contract: mod_security_run returns 0 when no item failed, 1 otherwise.
#   Helpers answer through $REPLY.
# globals: defines and reads DOTFILES_SOCKETFILTERFW. Reads DOTFILES_SUDO.

# The firewall's command-line tool. Tests point this at a stand-in.
# idiom: ${name:-word} expands to word when name is unset or empty.
# idiom: typeset -g declares a global, even if this file is sourced from
# inside a function, as bin/provision does.
typeset -g DOTFILES_SOCKETFILTERFW=${DOTFILES_SOCKETFILTERFW:-/usr/libexec/ApplicationFirewall/socketfilterfw}

mod_security_run() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  log_start security

  # idiom: local -i declares an integer.
  local -i failed=0
  _security_firewall || failed=1

  log_finish
  return $failed
}

# --- private -----------------------------------------------------------------

_security_firewall() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local subject='Application firewall'

  # Refuse output the parser does not know.
  # converge has no "cannot tell" outcome: a failing check becomes DIFF, or
  # an apply on a state nobody understood. So the state is read once here
  # first, and anything unrecognized is one FAIL that quotes it.
  _security_probe_firewall
  local raw=$REPLY
  if ! _security_firewall_state "$raw"; then
    # idiom: ${var//pattern/repl} replaces every match; $'\n' is a newline.
    # The quoted output stays on one log line.
    log FAIL $subject "could not read the state (got '${raw//$'\n'/; }') — run $DOTFILES_SOCKETFILTERFW --getglobalstate and check what it prints"
    return 1
  fi

  converge $subject on \
    're-run; if it fails again, turn the firewall on in System Settings → Network → Firewall' \
    _security_fw_check _security_fw_apply _security_fw_verify
}

# Prints the observed state. Returns 0 for on and for the stricter
# block-all state: nothing undeclared is modified (FR-14.2).
_security_fw_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _security_probe_firewall
  local raw=$REPLY
  if ! _security_firewall_state "$raw"; then
    print -r -- "unreadable ('$raw')"
    return 1
  fi
  # idiom: a case pattern may be written (pattern), with the opening
  # parenthesis as well as the closing one.
  case $REPLY in
    (on)     print -r -- on ;;
    (strict) print -r -- 'on, blocking all incoming' ;;
    (*)      print -r -- off; return 1 ;;
  esac
}

# -n makes sudo fail instead of prompting, so this uses the ticket from
# preflight or fails with sudo's own message. It never asks for the
# password (FR-2.3).
_security_fw_apply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local out
  # idiom: a plain assignment from $(...) has the exit status of the command
  # inside. `local out=$(...)` would have local's status, which is why out
  # is declared on the line above.
  if ! out=$($DOTFILES_SUDO -n $DOTFILES_SOCKETFILTERFW --setglobalstate on 2>&1); then
    print -r -- $out
    return 1
  fi
  print -r -- 'turned on'
}

_security_fw_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _security_fw_check
}

# The only place this module runs a command to read state. Tests replace the
# tool it runs; everything below it takes text and is pure.
# Reading the state needs no root: captured on the development Mac as a
# normal user (issue #28).
_security_probe_firewall() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: || runs when the assignment's command substitution fails.
  REPLY=$($DOTFILES_SOCKETFILTERFW --getglobalstate 2>/dev/null) || REPLY=''
}

# _security_firewall_state <socketfilterfw --getglobalstate output>
# Sets REPLY to off (State = 0), on (State = 1) or strict (State = 2, block
# all incoming). Returns 1, with REPLY empty, for anything else: a guess
# here would decide whether the run changes a security setting.
# Only the state number is trusted. The sentence before it is checked for
# shape, not wording, because Apple words each state differently.
_security_firewall_state() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL EXTENDED_GLOB
  REPLY=''
  # One line only: the command prints exactly one.
  [[ $1 == *$'\n'* ]] && return 1
  # idiom: (#b) turns on backreferences: the text matched by each pair of
  # unquoted parentheses lands in $match. <-> matches any non-negative
  # integer. Quoted parentheses are literal. A [[ == ]] pattern must match
  # the whole string, so no anchors are needed.
  # idiom: local match keeps the backreference arrays out of the caller.
  local -a match mbegin mend
  [[ $1 == (#b)'Firewall is '*'. (State = '(<->)')' ]] || return 1
  case $match[1] in
    (0) REPLY=off ;;
    (1) REPLY=on ;;
    (2) REPLY=strict ;;
    (*) return 1 ;;
  esac
}
