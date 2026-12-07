#!/bin/zsh -f
# lib/prompt.zsh: manual stops, where the run needs the user to act.
# Sourced by bin/provision; not executed on its own.
#
#   ask <subject> <message> <validator>    ACTION line, then one answer
#   bail <message>                         ACTION line, then the run ends
#
# Nothing here prints except through log. The ACTION line says what to
# type, and read waits on the line below it with no prompt text of its own.
# Typing echoes: the answers are not secrets.
#
# at source: defines the functions; runs nothing.
# calls:
#   ask
#   ├── _prompt_check_mode
#   └── _prompt_trim
#   bail
# outside: log, and the validator named by the caller.
# contract: ask returns 0 with the answer in $REPLY, 1 after a FAIL for a
#   malformed call, 2 when stdin is not a terminal or input ended, and 3
#   in check mode. bail returns 2, or 1 after a FAIL for a malformed call.
# globals: reads CHECK_MODE.

# ask <subject> <message> <validator>
# Returns 0 with the answer in $REPLY, 1 after a FAIL for a malformed call,
# 2 when stdin is not a terminal or input ended, and 3 in check mode.
# The validator receives the answer as $1 and returns 0 to accept it. To
# refuse it, the validator sets $REPLY to a short phrase naming the problem
# and returns non-zero. The answer reaches it with blanks at both ends
# removed, and never empty.
ask() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL

  # Check the arguments.
  # Done before check mode, so a misnamed validator fails under --check
  # too, which is the first run of every live sequence.
  local usage='call ask subject message validator'
  # idiom: inside (( )), a bare # is the argument count, the same as $#.
  if (( # != 3 )); then
    log FAIL ask "expected 3 arguments, got $# — $usage"
    return 1
  fi
  local subject=$1 message=$2 validator=$3
  # idiom: $+functions[name] is 1 if a function by that name is defined.
  if (( ! $+functions[$validator] )); then
    log FAIL ask "'$validator' is not a function, for '$subject' — $usage"
    return 1
  fi
  REPLY=''

  # Check mode: never read.
  # The caller reports the DIFF. 3 tells it no answer came, and differs
  # from 2, which would end a check run.
  if _prompt_check_mode; then
    return 3
  fi

  # No terminal: never read.
  # Nobody is there to answer, and a pipe would feed in a stray line.
  # idiom: [[ -t 0 ]] is true when file descriptor 0, stdin, is a terminal.
  if [[ ! -t 0 ]]; then
    return 2
  fi

  # Ask.
  log ACTION "$subject" "$message"
  local answer
  while true; do
    # idiom: IFS= read -r. The empty IFS, set for this command only, stops
    # read from removing blanks; -r keeps backslashes as typed.
    # read fails at end of input, such as Ctrl-D on an empty line. Asking
    # again could then loop forever.
    if ! IFS= read -r answer; then
      log WARN "$subject" 'input ended before an answer'
      # log uses $REPLY for its own work.
      REPLY=''
      return 2
    fi
    _prompt_trim "$answer"; answer=$REPLY

    # Refuse an empty answer.
    if [[ -z $answer ]]; then
      log WARN "$subject" 'empty answer — type a value'
      continue
    fi

    # Validate.
    # The validator runs in this shell, not a subshell, so it can answer
    # through $REPLY.
    REPLY=''
    # idiom: $validator "$answer" calls the function whose name is in
    # $validator. zsh does not split the value into words, so the name is
    # used as it is.
    if $validator "$answer"; then
      REPLY=$answer
      return 0
    fi
    log WARN "$subject" "${REPLY:-answer refused} — type it again"
  done
}

# bail <message>
# Returns 2, which ends the run, or 1 after a FAIL for a malformed call.
# The message says what to do before re-running.
bail() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  if (( # != 1 )); then
    log FAIL bail "expected 1 argument, got $# — call bail message"
    return 1
  fi
  # An empty subject prints the message alone.
  log ACTION '' "$1"
  return 2
}

# Private helpers.

# Anything but unset, empty or 0 means check mode: a mistyped flag must err
# toward asking nothing.
_prompt_check_mode() {
  emulate -L zsh
  [[ -n ${CHECK_MODE:-} && $CHECK_MODE != 0 ]]
}

# _prompt_trim <text>
# Removes spaces and tabs at both ends, into $REPLY. A stray blank would
# otherwise become part of a name, or fail a check for a reason nobody can
# see on screen.
_prompt_trim() {
  emulate -L zsh; setopt EXTENDED_GLOB
  # idiom: [[:blank:]] matches a space or a tab. With EXTENDED_GLOB, ## after
  # a pattern means one or more of it. ${1##pat} removes the longest match
  # at the start and ${x%%pat} the longest at the end.
  REPLY=${${1##[[:blank:]]##}%%[[:blank:]]##}
}
