#!/bin/zsh -f
# lib/converge.zsh: check → apply → verify for one managed item.
# Sourced after lib/log.zsh; not executed on its own.
#
#   converge [--passthrough | --format <fn>] <subject> <desired> <remedy> <check_fn> <apply_fn> <verify_fn> [args...]
#
# check_fn, apply_fn and verify_fn receive [args...] and print one short
# phrase: the observed state, the past-tense result, the state found.
# Whether a FAIL stops the module is the module's call.
#
# --passthrough is for an apply_fn whose command shows its own progress,
# such as brew bundle (CR-10). Its output is not captured: it reaches the
# terminal as it happens, and the CHANGED line reads "applied — verified".
# Check and verify are captured either way.
#
# --format <fn> is for an item whose line has its own layout. Once the
# outcome is known, converge calls fn with the outcome (ok, diff, changed,
# apply-failed or verify-failed), the outputs of check, apply and verify,
# each empty when its step did not run, and [args...]. fn runs captured like
# the other three, and its output becomes the whole message, with an empty
# subject. The status, the stream and the counter do not change. If fn
# fails or prints nothing, the standard line is logged instead.
#
# at source: defines the functions; runs nothing.
# calls:
#   converge
#   ├── _converge_run
#   ├── _converge_run_passthrough
#   ├── _converge_check_mode
#   └── _converge_say
#       └── _converge_run
# outside: log, and the check_fn, apply_fn, verify_fn and formatter named
#   by the caller.
# contract: converge logs exactly one line per item; with --passthrough,
#   apply_fn's own output comes before that line. It returns 0 for OK,
#   DIFF or CHANGED, and 1 for FAIL. It overwrites $REPLY.
# globals: reads CHECK_MODE.

converge() {
  emulate -L zsh
  # Check the arguments.
  local usage='call converge subject desired remedy check_fn apply_fn verify_fn [args...]'
  local usage_option='call converge [--passthrough | --format fn] subject desired remedy check_fn apply_fn verify_fn [args...]'
  local -i passthrough=0
  local format_fn='' option

  # Read the option.
  # Only the first argument may be an option, so a subject cannot start
  # with --. The two options therefore never combine. [args...] are data
  # for the functions and are never read as options.
  if [[ $1 == --passthrough ]]; then
    passthrough=1
    usage=$usage_option
    shift
  elif [[ $1 == --format ]]; then
    usage=$usage_option
    # idiom: ${2-} expands to nothing when there is no second argument,
    # instead of an error under NO_UNSET.
    if [[ -z ${2-} ]]; then
      log FAIL converge "'--format' needs a function name — $usage_option"
      return 1
    fi
    format_fn=$2
    shift 2
  elif [[ $1 == --* ]]; then
    log FAIL converge "unknown option '$1' — $usage_option"
    return 1
  fi
  # idiom: "${@[1,6]}" is the first six arguments, each kept whole.
  # ${array[(Ie)value]} is the index of the element exactly equal to value,
  # or 0 when there is none.
  local -a fixed=( "${@[1,6]}" )
  for option in --passthrough --format; do
    if (( ${fixed[(Ie)$option]} )); then
      log FAIL converge "'$option' must come first, for '$1' — $usage_option"
      return 1
    fi
  done

  # idiom: inside (( )), a bare # is the argument count, the same as $#.
  if (( # < 6 )); then
    log FAIL converge "expected at least 6 arguments, got $# — $usage"
    return 1
  fi
  local subject=$1 desired=$2 remedy=$3 check_fn=$4 apply_fn=$5 verify_fn=$6
  shift 6

  # Validate the function names.
  # Done before anything runs, so a typo fails even under --check, which is
  # the first run of every live sequence.
  # The formatter is checked with the others when there is one.
  # idiom: ${name:+word} expands to word only when name is set and not
  # empty, so without --format the list has three names.
  local fn
  for fn in "$check_fn" "$apply_fn" "$verify_fn" ${format_fn:+"$format_fn"}; do
    # idiom: $+functions[name] is 1 if a function by that name is defined.
    if (( ! $+functions[$fn] )); then
      log FAIL converge "'$fn' is not a function, for '$subject' — $usage"
      return 1
    fi
  done

  # Check.
  # Every status below is read through `if`, never `x=$(f); rc=$?`, so the
  # helper stays correct if functions ever run with ERR_RETURN.
  local observed
  if _converge_run "$check_fn" "$@"; then
    observed=$REPLY
    _converge_say "$format_fn" OK "$subject" "already $observed — skipping" \
      ok "$observed" '' '' "$@"
    return 0
  fi
  observed=$REPLY

  # Check mode: report and leave.
  if _converge_check_mode; then
    _converge_say "$format_fn" DIFF "$subject" "$observed — would change" \
      diff "$observed" '' '' "$@"
    return 0
  fi

  # Apply.
  # With --passthrough the output went to the terminal, so there is no
  # result to quote, and a FAIL points the user at that output.
  local result rc
  if (( passthrough )); then
    if _converge_run_passthrough "$apply_fn" "$@"; then
      result=applied
    else
      rc=$?
      log FAIL "$subject" "$apply_fn exited $rc, see its output above — $remedy"
      return 1
    fi
  elif _converge_run "$apply_fn" "$@"; then
    result=$REPLY
  else
    rc=$?    # idiom: in an else branch, $? is still the status of the last condition tested
    # idiom: ${name:-word} expands to word when name is unset or empty. An
    # apply_fn that fails without output is described by its exit status.
    result=${REPLY:-$apply_fn exited $rc}
    _converge_say "$format_fn" FAIL "$subject" "$result — $remedy" \
      apply-failed "$observed" "$result" '' "$@"
    return 1
  fi

  # Verify.
  # A command can succeed without its effect, so only the read-back may print CHANGED.
  local found
  if _converge_run "$verify_fn" "$@"; then
    found=$REPLY
    _converge_say "$format_fn" CHANGED "$subject" "$result — verified" \
      changed "$observed" "$result" "$found" "$@"
  else
    found=$REPLY
    _converge_say "$format_fn" FAIL "$subject" "expected $desired, found $found — $remedy" \
      verify-failed "$observed" "$result" "$found" "$@"
    return 1
  fi
}

# --- private -----------------------------------------------------------------

# _converge_run <fn> [args...]
# Runs fn, returns its status, and sets REPLY to its output on one line.
# stderr is captured too: nothing may reach the terminal except through log,
# or from an apply run with --passthrough, and a failing command's own
# error is the best description of what failed.
# fn runs in a subshell (command substitution), so it cannot leave state
# behind for the next step; state is passed through [args...].
_converge_run() {
  emulate -L zsh
  local fn=$1 output
  shift
  # idiom: a plain assignment from $(...) has the exit status of the command
  # inside. Written as `local output=$(...)` it would have local's status,
  # which is why output is declared on the line above.
  if output=$("$fn" "$@" 2>&1); then
    # idiom: ${var//pattern/repl} replaces every match; $'\n' is a newline.
    REPLY=${output//$'\n'/; }    # idiom: ${var//pattern/repl} replaces every match
    return 0
  else
    local rc=$?
    REPLY=${output//$'\n'/; }
    return $rc
  fi
}

# _converge_run_passthrough <fn> [args...]
# Runs fn and returns its status. Nothing is captured: fn reads and writes
# converge's own stdin, stdout and stderr, which in a run are the terminal.
# fn still runs in a subshell, so it cannot leave state behind for the next
# step.
_converge_run_passthrough() {
  emulate -L zsh
  local fn=$1
  shift
  # idiom: ( ... ) runs its commands in a subshell that inherits file
  # descriptors 0, 1 and 2. $( ... ) would replace stdout with a pipe.
  ( "$fn" "$@" )
}

# _converge_say <format_fn> <status> <subject> <message> <outcome> <observed> <result> <found> [args...]
# Logs the item's one line. Without a formatter, or when it fails or prints
# nothing, the line is subject and message. Otherwise it is the formatter's
# output alone. The status, and so the stream and the counter, is the same
# either way.
_converge_say() {
  emulate -L zsh
  local format_fn=$1 log_status=$2 subject=$3 message=$4
  shift 4
  if [[ -n $format_fn ]] && _converge_run "$format_fn" "$@" && [[ -n $REPLY ]]; then
    log $log_status '' "$REPLY"
  else
    log $log_status "$subject" "$message"
  fi
}

# Anything but unset, empty or 0 means check mode: a mistyped flag must err
# toward changing nothing.
_converge_check_mode() {
  emulate -L zsh
  [[ -n ${CHECK_MODE:-} && $CHECK_MODE != 0 ]]
}
