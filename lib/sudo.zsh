#!/bin/zsh -f
# lib/sudo.zsh: the admin password prompt, and a loop that keeps the sudo
# ticket valid while the run lasts.
# Sourced by bin/provision; not executed on its own.
#
# The password goes from the terminal to sudo and nowhere else. Nothing here
# reads it, passes it on or prints it. Nothing here prints at all: the
# caller logs.
#
# at source: loads zsh/zselect and defines DOTFILES_SUDO,
#   DOTFILES_SUDO_REFRESH, _SUDO_KEEPALIVE_PID and the functions. Runs
#   nothing.
# calls:
#   sudo_ticket_live
#   sudo_acquire
#   sudo_keepalive_start
#   ├── sudo_keepalive_stop
#   └── _sudo_keepalive_loop
#   sudo_keepalive_stop
# contract: sudo_ticket_live and sudo_acquire return 0 when a ticket is
#   valid afterwards and non-zero otherwise. sudo_keepalive_start and
#   sudo_keepalive_stop return 0.
# globals: defines and reads DOTFILES_SUDO, DOTFILES_SUDO_REFRESH and
#   _SUDO_KEEPALIVE_PID.

# Provides zselect, which waits inside the shell. An external `sleep` would
# be a child process that survives when the loop is killed.
zmodload zsh/zselect

# Tests point these at a stand-in for sudo and a short interval. The names
# avoid the SUDO_ prefix, which sudo itself uses for the variables it sets.
# idiom: ${name:-word} expands to word when name is unset or empty.
# idiom: typeset -g declares a global, even from inside a function.
typeset -g DOTFILES_SUDO=${DOTFILES_SUDO:-/usr/bin/sudo}
typeset -g DOTFILES_SUDO_REFRESH=${DOTFILES_SUDO_REFRESH:-60}

# PID of the running loop; empty when none runs.
typeset -g _SUDO_KEEPALIVE_PID=''

# Never prompts: -n makes sudo fail instead of asking.
sudo_ticket_live() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  $DOTFILES_SUDO -n -v </dev/null >/dev/null 2>&1
}

# The one prompt. -v validates: it asks for the password unless a ticket is
# valid, and runs no command.
# stdin, stdout and stderr stay the caller's, so sudo talks to the terminal
# directly. Its prompt and its own messages, such as a wrong-password
# notice, reach the user unchanged.
sudo_acquire() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  $DOTFILES_SUDO -v
}

sudo_keepalive_start() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # A second start would otherwise leave the first loop running unowned.
  sudo_keepalive_stop

  # A function started with & runs in a forked copy of this shell. That copy
  # does not run this shell's exit trap when it ends.
  # idiom: $$ is the PID of the main shell, also inside a forked copy.
  # idiom: & runs the command in the background; $! is then its PID.
  _sudo_keepalive_loop $$ </dev/null >/dev/null 2>&1 &
  _SUDO_KEEPALIVE_PID=$!
  return 0
}

sudo_keepalive_stop() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: [[ -z string ]] is true when the string is empty.
  [[ -z $_SUDO_KEEPALIVE_PID ]] && return 0
  kill $_SUDO_KEEPALIVE_PID 2>/dev/null
  # Collects the ended loop, so no finished process is left behind.
  wait $_SUDO_KEEPALIVE_PID 2>/dev/null
  _SUDO_KEEPALIVE_PID=''
  return 0
}

# --- private -----------------------------------------------------------------

# _sudo_keepalive_loop <PID of the run>
# Ends by itself when the run is gone, even if it was killed without running
# its exit trap, and when a refresh fails. A refresh fails once something
# resets the ticket; Homebrew does so on purpose, and only a new password
# prompt could bring the ticket back.
# The wait comes first: the ticket was just validated.
_sudo_keepalive_loop() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local -i parent=$1
  while true; do
    # idiom: zselect -t waits in hundredths of a second. It returns 1 when
    # the time runs out, which is the normal case here.
    zselect -t $(( DOTFILES_SUDO_REFRESH * 100 ))
    # idiom: kill -0 sends no signal; it only tests that the PID exists.
    kill -0 $parent 2>/dev/null || return 0
    $DOTFILES_SUDO -n -v || return 0
  done
}