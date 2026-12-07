#!/bin/zsh -f
# modules/inputs.zsh: loads the per-machine values from .env, asks once
# for any that are missing, and names the Mac after COMPUTER_NAME.
# Sourced by bin/provision; not executed on its own.
#
# .env is read as text and never run. Its keys, and their order, are the
# keys of .env.example. The values load into INPUTS, which later stages
# read; nothing after this stage reads .env. INPUTS is an associative
# array, which zsh cannot export, so no child process sees the values.
# The Mac's three names are read without root, and set through sudo -n,
# which uses the ticket already held and never asks for the password.
#
# at source: defines INPUTS, the prompt, validator and answer tables,
#   DOTFILES_SCUTIL and the functions; runs nothing.
# calls:
#   mod_inputs_run
#   ├── _inputs_read_file
#   ├── _inputs_parse
#   ├── _inputs_load
#   ├── _inputs_is_blank
#   ├── _inputs_ask_missing
#   └── _inputs_names
#       ├── _inputs_hostname
#       └── _inputs_name_item
#           ├── _inputs_probe_name
#           └── _inputs_name_state
#   passed by name to converge: _inputs_key_check, _inputs_key_write
#   (├── _inputs_render), _inputs_key_verify, _inputs_name_check,
#   _inputs_name_apply, _inputs_name_verify
#   passed by name to ask: _inputs_valid_computer_name
#   (├── _inputs_hostname), _inputs_valid_email, _inputs_valid_any
# outside: log_start, log, log_finish, converge, ask, bail.
# contract: mod_inputs_run returns 0 when every key is set and every name
#   matches it, 1 after a FAIL, and 2 when a key is missing and nobody can
#   answer. Helpers answer through $REPLY or $reply.
# globals: defines INPUTS, _INPUTS_ASK, _INPUTS_VALIDATOR, _INPUTS_ANSWERS
#   and DOTFILES_SCUTIL. Reads DOTFILES_DIR, CHECK_MODE and DOTFILES_SUDO.

# The per-machine values, by key. Filled by mod_inputs_run.
typeset -gA INPUTS=()

# What the ACTION line asks for, by key. A key in .env.example with no entry
# here gets a generic message.
typeset -gA _INPUTS_ASK=(
  COMPUTER_NAME     "type a name for this Mac, such as Bacon's MacBook Air, then press Enter."
  GIT_AUTHOR_NAME   'type your name as it should appear on git commits, then press Enter.'
  GIT_AUTHOR_EMAIL  'type your GitHub no-reply address, ID+USERNAME@users.noreply.github.com, then press Enter.'
)

# The check each value must pass, by key. A key with no entry here only has
# to be non-empty.
typeset -gA _INPUTS_VALIDATOR=(
  COMPUTER_NAME     _inputs_valid_computer_name
  GIT_AUTHOR_EMAIL  _inputs_valid_email
)

# Answers typed in this run, by key. Filled by _inputs_ask_missing.
typeset -gA _INPUTS_ANSWERS=()

# The tool that reads and sets the Mac's names. Tests point this at a
# stand-in.
typeset -g DOTFILES_SCUTIL=${DOTFILES_SCUTIL:-/usr/sbin/scutil}

mod_inputs_run() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  log_start inputs
  local env_file=$DOTFILES_DIR/.env example=$DOTFILES_DIR/.env.example

  # Read the known keys.
  if [[ ! -r $example ]]; then
    log FAIL .env.example "$example is missing — restore it with git checkout -- .env.example, then re-run"
    log_finish
    return 1
  fi
  _inputs_read_file $example
  if ! _inputs_parse "$REPLY"; then
    log FAIL .env.example "$REPLY — restore it with git checkout -- .env.example, then re-run"
    log_finish
    return 1
  fi
  # The keys come from the pairs in file order: every odd element.
  local -a keys
  local -i i
  for (( i = 1; i <= $#reply; i += 2 )); do
    keys+=( $reply[i] )
  done

  # Read .env.
  # A missing file is the same as a file with every key missing.
  local text=''
  if [[ -e $env_file ]]; then
    _inputs_read_file $env_file
    text=$REPLY
  fi
  if ! _inputs_parse "$text"; then
    log FAIL .env "$REPLY — fix it in $env_file, then re-run"
    log_finish
    return 1
  fi

  # Load the known keys and warn about the rest.
  _inputs_load warn $keys
  local -i failed=0
  local key validator
  for key in $keys; do
    # idiom: $+INPUTS[key] is 1 when the key is present, even with an empty
    # value.
    (( $+INPUTS[$key] )) || continue
    _inputs_is_blank "$INPUTS[$key]" && continue

    # Check a value already present.
    # It is not replaced: the user wrote it, so the user fixes it.
    validator=${_INPUTS_VALIDATOR[$key]:-_inputs_valid_any}
    REPLY=''
    if ! $validator "$INPUTS[$key]"; then
      log FAIL "$key" "'$INPUTS[$key]' is ${REPLY:-refused} — fix it in $env_file, then re-run"
      failed=1
    fi
  done
  if (( failed )); then
    log_finish
    return 1
  fi

  # Ask for the missing keys.
  # Every question comes before the first write, so the questions make one
  # stop. Check mode asks nothing; converge reports each key as DIFF.
  local -A answers
  local -i rc
  if [[ -z ${CHECK_MODE:-} || $CHECK_MODE == 0 ]]; then
    _inputs_ask_missing $env_file $keys
    rc=$?
    if (( rc != 0 )); then
      log_finish
      return $rc
    fi
    # idiom: ${(kv)assoc} expands to keys and values in pairs, which is
    # also how an associative array is assigned.
    answers=( "${(@kv)_INPUTS_ANSWERS}" )
  fi

  # Write each answer.
  # One item per key: OK when already set, DIFF in check mode, CHANGED only
  # after the value is read back from the file.
  for key in $keys; do
    converge "$key" "'${answers[$key]:-}' in .env" \
      "check that $DOTFILES_DIR is writable, then re-run" \
      _inputs_key_check _inputs_key_write _inputs_key_verify \
      "$key" "${answers[$key]:-}" "$env_file" || failed=1
  done

  # Reload.
  # converge runs each step in a subshell, so INPUTS is refreshed from the
  # file the steps wrote.
  if [[ -e $env_file ]]; then
    _inputs_read_file $env_file
    _inputs_parse "$REPLY" && _inputs_load quiet $keys
  fi

  # Name the Mac.
  # Runs even after a FAIL above: the names need only COMPUTER_NAME.
  _inputs_names || failed=1

  log_finish
  return $failed
}

# Private helpers.

# _inputs_ask_missing <env file> <key>...
# Asks for each key that has no value in INPUTS, in the order given. Leaves
# the answers in _INPUTS_ANSWERS. Returns 0, 1 after a FAIL from ask, or 2
# after a bail-out.
_inputs_ask_missing() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local env_file=$1; shift
  _INPUTS_ANSWERS=()
  local key
  local -a missing
  for key in "$@"; do
    if (( ! $+INPUTS[$key] )) || _inputs_is_blank "$INPUTS[$key]"; then
      missing+=( $key )
    fi
  done

  local -i rc
  for key in $missing; do
    ask "$key" "${_INPUTS_ASK[$key]:-type a value for $key, then press Enter.}" \
      "${_INPUTS_VALIDATOR[$key]:-_inputs_valid_any}"
    rc=$?
    case $rc in
      (0) _INPUTS_ANSWERS[$key]=$REPLY ;;
      (2)
        # No terminal, or input ended. Nothing has been written yet, so
        # every missing key is still missing.
        # idiom: ${(j:, :)array} joins the elements with ", ".
        bail "add ${(j:, :)missing} to $env_file, then re-run."
        return 2
        ;;
      (*) return 1 ;;
    esac
  done
  return 0
}

# _inputs_load <warn|quiet> <key>...
# Fills INPUTS from the pairs in $reply, keeping only the keys given. With
# warn, prints one WARN for each other key. The reload after writing passes
# quiet, so an unknown key is reported once per run.
_inputs_load() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local mode=$1; shift
  local -a known=( "$@" ) pairs=( "${reply[@]}" )
  INPUTS=()
  local -i i
  for (( i = 1; i <= $#pairs; i += 2 )); do
    # idiom: ${array[(Ie)value]} is the index of the element exactly equal
    # to value, or 0 when there is none.
    if (( ${known[(Ie)$pairs[i]]} )); then
      INPUTS[$pairs[i]]=$pairs[i+1]
    elif [[ $mode == warn ]]; then
      log WARN "$pairs[i]" 'not a known key, ignored — the known keys are in .env.example'
    fi
  done
}

# The three converge steps. Each runs in a subshell and prints one phrase.
# Arguments: <key> <answer> <env file>.

_inputs_key_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local key=$1
  if (( ! $+INPUTS[$key] )); then
    print -r -- 'missing from .env'
    return 1
  fi
  if _inputs_is_blank "$INPUTS[$key]"; then
    print -r -- 'empty in .env'
    return 1
  fi
  print -r -- "set to '$INPUTS[$key]'"
}

# The new text goes to a temporary file first and is then renamed over
# .env. A rename replaces the file in one step, so an interrupted write
# leaves the old .env, never half a file.
_inputs_key_write() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local key=$1 value=$2 env_file=$3
  local tmp=$env_file.tmp text=''

  # Refuse an empty answer.
  # In a normal run every missing key was answered. An empty value here
  # means a bug, and writing it would hide the bug behind an empty key.
  if [[ -z $value ]]; then
    print -r -- "no answer was collected for $key"
    return 1
  fi

  # Build the new text.
  if [[ -e $env_file ]]; then
    _inputs_read_file $env_file
    text=$REPLY
  fi
  _inputs_render "$text" "$key" "$value"
  text=$REPLY

  # Write, then rename.
  # idiom: { try } always { finally }. The always block runs however the
  # try block ends, so the temporary file never outlives this function.
  {
    # idiom: print -rn prints without a trailing newline; the text already
    # ends with one.
    print -rn -- "$text" > $tmp || return 1
    mv -f -- $tmp $env_file || return 1
  } always {
    rm -f -- $tmp
  }
  print -r -- 'written to .env'
}

_inputs_key_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local key=$1 value=$2 env_file=$3
  if [[ ! -e $env_file ]]; then
    print -r -- '.env missing'
    return 1
  fi
  _inputs_read_file $env_file
  if ! _inputs_parse "$REPLY"; then
    print -r -- "$REPLY"
    return 1
  fi
  local -A found=( "${reply[@]}" )
  # Quoted, so the value is compared as text, not as a pattern.
  if (( $+found[$key] )) && [[ $found[$key] == "$value" ]]; then
    print -r -- "set to '$value'"
    return 0
  fi
  if (( $+found[$key] )); then
    print -r -- "'$found[$key]'"
  else
    print -r -- "$key missing"
  fi
  return 1
}

# _inputs_read_file <path>
# Sets REPLY to the file's exact content, trailing newlines included.
# The only place this module reads a file.
_inputs_read_file() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: the zsh/mapfile module exposes files as the associative array
  # mapfile, keyed by path. Unlike $(<file), it keeps trailing newlines,
  # which the writer must preserve.
  zmodload zsh/mapfile
  REPLY=${mapfile[$1]}
}

# _inputs_names
# Converges the computer name, the local hostname and the hostname to
# COMPUTER_NAME. Returns 0, or 1 after a FAIL.
_inputs_names() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local subject

  # Without a name there is nothing to compare.
  # In check mode the key may simply be missing. In a normal run this
  # follows a FAIL for the key, which already names the problem.
  if (( ! $+INPUTS[COMPUTER_NAME] )) || _inputs_is_blank "$INPUTS[COMPUTER_NAME]"; then
    for subject in 'Computer name' 'Local hostname' 'Hostname'; do
      log NOTE "$subject" 'checked once COMPUTER_NAME is set in .env'
    done
    return 0
  fi

  # Converge each name.
  # The computer name is used as written; both hostnames take the derived
  # form.
  local name=$INPUTS[COMPUTER_NAME]
  _inputs_hostname "$name"
  local host=$REPLY
  local -i failed=0
  _inputs_name_item 'Computer name'  ComputerName  "$name" || failed=1
  _inputs_name_item 'Local hostname' LocalHostName "$host" || failed=1
  _inputs_name_item 'Hostname'       HostName      "$host" || failed=1
  return $failed
}

# _inputs_name_item <subject> <scutil key> <desired name>
# Returns 0, or 1 after a FAIL.
# converge has no "cannot tell" outcome: a check that cannot read the name
# would become DIFF, or an apply on a state nobody understood. So the name
# is read once here first, and output nobody recognizes is one FAIL that
# quotes it.
_inputs_name_item() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local subject=$1 key=$2 desired=$3

  # Refuse output the parser does not know.
  local -i rc
  _inputs_probe_name $key
  rc=$?
  local raw=$REPLY
  _inputs_name_state $rc "$raw" $key
  if (( $? == 2 )); then
    # idiom: ${var//pattern/repl} replaces every match; $'\n' is a newline.
    # The quoted output stays on one log line.
    log FAIL "$subject" "could not read the name (got '${raw//$'\n'/; }') — run $DOTFILES_SCUTIL --get $key and check what it prints"
    return 1
  fi

  converge "$subject" "set to '$desired'" \
    "re-run; if it fails again, shorten or simplify COMPUTER_NAME in .env" \
    _inputs_name_check _inputs_name_apply _inputs_name_verify $key "$desired"
}

# _inputs_probe_name <scutil key>
# Sets REPLY to what scutil printed and returns its exit status. The only
# place this module reads a name. Reading needs no root: captured on the
# development Mac as a normal user.
# A name that is not set is reported on stderr, so both streams are kept.
_inputs_probe_name() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: a plain assignment from $(...) has the exit status of the
  # command inside, which becomes this function's status.
  REPLY=$($DOTFILES_SCUTIL --get $1 2>&1)
}

# The three converge steps for one name. Each runs in a subshell and prints
# one phrase. Arguments: <scutil key> <desired name>.

_inputs_name_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local key=$1 desired=$2
  local -i rc
  _inputs_probe_name $key
  rc=$?
  local raw=$REPLY
  _inputs_name_state $rc "$raw" $key
  case $? in
    (0)
      print -r -- "set to '$REPLY'"
      # Quoted, so the name is compared as text, not as a pattern.
      [[ $REPLY == "$desired" ]]
      ;;
    (1)
      print -r -- 'not set'
      return 1
      ;;
    (*)
      print -r -- "unreadable ('$raw')"
      return 1
      ;;
  esac
}

# -n makes sudo fail instead of prompting, so this uses the ticket already
# held or fails with sudo's own message. It never asks for the password.
_inputs_name_apply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local key=$1 desired=$2 out
  # `local out=$(...)` would have local's status, which is why out is
  # declared on the line above.
  if ! out=$($DOTFILES_SUDO -n $DOTFILES_SCUTIL --set $key "$desired" 2>&1); then
    print -r -- $out
    return 1
  fi
  print -r -- "set to '$desired'"
}

_inputs_name_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _inputs_name_check "$@"
}

# Everything below takes text and is pure.

# _inputs_parse <text>
# Sets reply to the pairs key, value, key, value, … in file order, every
# key included. Returns 1, with reply empty and REPLY naming the line, for
# a line that is not KEY=value or a key that appears twice.
# One KEY=value per line, split at the first =. Blank lines and lines whose
# first non-blank character is # are comments. A value wrapped in matching
# single or double quotes loses them. Nothing else is interpreted.
_inputs_parse() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL EXTENDED_GLOB
  reply=()
  REPLY=''
  # idiom: (f) splits on newlines; (@) inside double quotes keeps each line,
  # empty ones too, as its own element.
  local -a lines=( "${(@f)1}" )
  local -A seen
  local -a match mbegin mend
  local line key value
  local -i n=0
  for line in "${lines[@]}"; do
    (( ++n ))
    # idiom: [[:blank:]] is a space or a tab; ## after a pattern means one
    # or more of it, and # zero or more. Both need EXTENDED_GLOB.
    [[ $line == [[:blank:]]# || $line == [[:blank:]]#'#'* ]] && continue

    # Split at the first =.
    # idiom: (#b) turns on backreferences: what each pair of parentheses
    # matched lands in $match. A [[ == ]] pattern must match the whole
    # string, and * in the second group takes the rest of the line,
    # further = signs included.
    if [[ $line != (#b)([A-Za-z_][A-Za-z0-9_]#)=(*) ]]; then
      REPLY="line $n is not KEY=value (got '$line')"
      reply=()
      return 1
    fi
    key=$match[1] value=$match[2]
    if (( $+seen[$key] )); then
      REPLY="line $n sets $key again, after line $seen[$key]"
      reply=()
      return 1
    fi
    seen[$key]=$n

    # Remove matching outer quotes.
    # idiom: $value[1] and $value[-1] are the first and last characters.
    if (( $#value >= 2 )) && [[ $value[1] == [\'\"] && $value[-1] == $value[1] ]]; then
      # idiom: $value[2,-2] is the slice from the second to the second-last
      # character.
      value=$value[2,-2]
    fi
    reply+=( $key "$value" )
  done
  return 0
}

# _inputs_render <text> <key> <value>
# Sets REPLY to text with key set to value, written single-quoted. The
# key's line is replaced where it exists; otherwise a line is appended.
# Every other line is kept as it was, and the result ends with a newline.
# The reader removes only the outer quotes, so an apostrophe inside the
# value needs no escape.
_inputs_render() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local text=$1 key=$2 new="$2='$3'"
  local -a lines
  [[ -n $text ]] && lines=( "${(@f)text}" )

  # Replace the key's line.
  local -i i
  for (( i = 1; i <= $#lines; i++ )); do
    # A key holds only letters, digits and _, so it matches literally.
    if [[ $lines[i] == ${key}=* ]]; then
      lines[i]=$new
      # idiom: (F) joins the elements with newlines, the reverse of (f).
      REPLY=${(F)lines}
      return 0
    fi
  done

  # Append.
  # Text that ends with a newline splits into a last, empty element; the
  # new line takes its place, so no blank line is added.
  if (( $#lines )) && [[ -z $lines[-1] ]]; then
    lines[-1]=$new
  else
    lines+=( $new )
  fi
  lines+=( '' )
  REPLY=${(F)lines}
}

# _inputs_is_blank <text>
# Status 0 when text is empty or holds only spaces and tabs. Such a value
# counts as missing, because it would be refused if typed at the prompt.
_inputs_is_blank() {
  emulate -L zsh; setopt EXTENDED_GLOB
  [[ $1 == [[:blank:]]# ]]
}

# _inputs_hostname <computer name>
# Sets REPLY to the hostname derived from a computer name: spaces become
# hyphens, every other character outside ASCII letters, digits and hyphens
# is dropped, and leading and trailing hyphens are dropped.
# The allowed characters are spelled out. A range such as A-Z can match
# accented letters in some locales.
_inputs_hostname() {
  emulate -L zsh; setopt EXTENDED_GLOB
  local name=${1// /-}
  # idiom: ${name//pattern/} deletes every match. [^…] matches any one
  # character not listed.
  name=${name//[^abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-]/}
  # idiom: ${x##-##} removes the longest run of hyphens at the start, and
  # ${x%%-##} the longest at the end.
  REPLY=${${name##-##}%%-##}
}

# _inputs_name_state <exit status> <output> <scutil key>
# Reads what scutil --get printed. Status 0 with REPLY set to the name, for
# a name that is set. Status 1 with REPLY empty, for a name that is not
# set. Status 2 with REPLY empty, for anything else.
# A name is one non-empty line after exit 0. A name that is not set is
# exit 1 and exactly "<key>: not set".
_inputs_name_state() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  REPLY=''
  local -i rc=$1
  local text=$2 key=$3
  if (( rc == 0 )) && [[ -n $text && $text != *$'\n'* ]]; then
    REPLY=$text
    return 0
  fi
  # Quoted, so the line is compared as text, not as a pattern.
  if (( rc == 1 )) && [[ $text == "$key: not set" ]]; then
    return 1
  fi
  return 2
}

# Validators. Each takes one value. To refuse it, a validator sets REPLY to
# a phrase naming the problem and returns 1.

# _inputs_valid_computer_name <name>
_inputs_valid_computer_name() {
  emulate -L zsh
  _inputs_hostname "$1"
  if [[ -z $REPLY ]]; then
    REPLY='a name with no letters or digits, so no hostname can be made from it'
    return 1
  fi
  REPLY=''
}

# _inputs_valid_email <address>
# Only GitHub's no-reply form is accepted: something before the @, no
# blanks, and the no-reply domain after it.
_inputs_valid_email() {
  emulate -L zsh; setopt EXTENDED_GLOB
  if [[ $1 == [^[:blank:]@]##@users.noreply.github.com ]]; then
    REPLY=''
    return 0
  fi
  REPLY='not a GitHub no-reply address (ID+USERNAME@users.noreply.github.com)'
  return 1
}

# _inputs_valid_any <value>
_inputs_valid_any() {
  emulate -L zsh
  if _inputs_is_blank "$1"; then
    REPLY='empty'
    return 1
  fi
  REPLY=''
}
