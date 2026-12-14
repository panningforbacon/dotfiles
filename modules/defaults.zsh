#!/bin/zsh -f
# modules/defaults.zsh: the macOS settings stage.
# Sourced by bin/provision; not executed on its own.
#
# It manages the screenshot folder and every intent in macos/defaults.conf.
# Each intent prints one line in the compact settings form, under a block of
# its own per area: label, current and desired values, result. An intent
# with a key that macOS stores with another type than the line declares
# gets a WARN line instead, and none of its keys is written. After the
# areas, the Dock and Finder restart if one of their settings changed.
#
# at source: defines the tool paths, the restart map, the remedies, the
#   type words and the functions; runs nothing.
# calls:
#   mod_defaults_run
#   ├── _defaults_load_manifest
#   │   └── _defaults_parse
#   │       ├── _defaults_parse_header
#   │       └── _defaults_parse_setting
#   ├── _defaults_screenshot_dir
#   ├── _defaults_areas
#   │   └── _defaults_area
#   │       ├── _defaults_intent_args
#   │       ├── _defaults_pair
#   │       │   ├── _defaults_key
#   │       │   │   ├── _defaults_probe
#   │       │   │   ├── _defaults_clash_word
#   │       │   │   │   ├── _defaults_read_state
#   │       │   │   │   └── _defaults_type_word
#   │       │   │   ├── _defaults_key_state
#   │       │   │   │   ├── _defaults_read_state
#   │       │   │   │   ├── _defaults_type_word
#   │       │   │   │   ├── _defaults_same
#   │       │   │   │   └── _defaults_shown
#   │       │   │   └── _defaults_home_shown
#   │       │   └── _defaults_home_shown
#   │       ├── _defaults_type_result
#   │       └── _defaults_format
#   └── _defaults_restarts
#       └── _defaults_pids
#   passed by name to converge: _defaults_dir_check, _defaults_dir_apply,
#   _defaults_dir_verify, _defaults_intent_check, _defaults_intent_apply,
#   _defaults_intent_verify, _defaults_format, _defaults_restart_check,
#   _defaults_restart_apply and _defaults_restart_verify.
# outside: log_start, log, log_finish, converge.
# contract: mod_defaults_run returns 0 when no item failed, 1 otherwise.
#   Readers answer through $REPLY.
# globals: defines DOTFILES_DEFAULTS, DOTFILES_KILLALL, DOTFILES_PGREP,
#   DOTFILES_RESTART_WAIT, _DEFAULTS_RESTART_MAP, the three remedies and
#   _DEFAULTS_TYPE_WORDS. Reads HOME, DOTFILES_DIR, UID and LOG_COUNTS;
#   sets LOG_MODULE; appends to DEFAULTS_LOGOUT.

# The defaults command. Tests point this at a stand-in.
# idiom: ${name:-word} expands to word when name is unset or empty.
# idiom: typeset -g declares a global, even if this file is sourced from
# inside a function, as bin/provision does.
typeset -g DOTFILES_DEFAULTS=${DOTFILES_DEFAULTS:-/usr/bin/defaults}

# What the user should do after a FAIL on a setting.
typeset -g _DEFAULTS_READBACK_REMEDY='macOS kept another value: check the key and type in macos/defaults.conf, then re-run'
typeset -g _DEFAULTS_WRITE_REMEDY='fix what defaults reported, then re-run'

# The word defaults read-type prints for each type the manifest declares.
# idiom: typeset -gA declares a global associative array.
typeset -gA _DEFAULTS_TYPE_WORDS=(
  boolean bool
  integer int
  float   float
  string  string
)

# The tools that restart the Dock and Finder, and the seconds to wait for
# each to come back. Tests point the tools at stand-ins.
typeset -g DOTFILES_KILLALL=${DOTFILES_KILLALL:-/usr/bin/killall}
typeset -g DOTFILES_PGREP=${DOTFILES_PGREP:-/usr/bin/pgrep}
typeset -g DOTFILES_RESTART_WAIT=${DOTFILES_RESTART_WAIT:-10}

# The process a changed setting in each domain restarts, as pairs of domain
# and process, in restart order. A domain not listed restarts nothing.
# idiom: typeset -ga declares a global array. An associative array would
# not keep the order.
typeset -ga _DEFAULTS_RESTART_MAP=(
  com.apple.dock   Dock
  com.apple.finder Finder
)
typeset -g _DEFAULTS_RESTART_REMEDY='log out and back in, then re-run'

mod_defaults_run() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  log_start defaults

  # Read the manifest.
  # First, so a mistake in it stops the stage before anything is written,
  # the screenshot folder included.
  if ! _defaults_load_manifest $DOTFILES_DIR/macos/defaults.conf macos/defaults.conf; then
    log_finish
    return 1
  fi
  local -a rows=( "${reply[@]}" )

  # Converge.
  # A failed item does not stop the stage, so one run reports every
  # setting that needs attention.
  # idiom: local -i declares an integer.
  local -i failed=0
  _defaults_screenshot_dir || failed=1
  _defaults_areas "${rows[@]}" || failed=1
  local -a changed=( "${reply[@]}" )

  # Restart, then finish the stage's own block.
  # LOG_MODULE is set directly: log_start would zero the counts of the
  # screenshot folder. The restarts are counted in this block too.
  LOG_MODULE=defaults
  _defaults_restarts "${changed[@]}" || failed=1
  log_finish
  return $failed
}

# --- private -----------------------------------------------------------------

_defaults_screenshot_dir() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local dir=$HOME/Desktop/Screenshots
  # Log lines show ~/… and never the account name.
  # idiom: ${var/#pattern/repl} replaces a match anchored at the start. \~ is
  # a literal tilde.
  local shown=${dir/#$HOME/\~}

  # The path travels as an argument: converge runs each function in a
  # subshell, so arguments are the only state the three can share.
  # idiom: zsh does not word-split an unquoted $dir, so a path with spaces
  # stays one argument.
  converge 'Screenshots folder' present \
    "move aside whatever is at $shown, then re-run" \
    _defaults_dir_check _defaults_dir_apply _defaults_dir_verify $dir
}

# Prints the observed state; returns 0 only for a folder. A link to a folder
# counts as present: the user chose it, and nothing undeclared is modified.
_defaults_dir_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: -d is true for a directory, and follows symlinks.
  if [[ -d $1 ]]; then
  # idiom: print -r disables backslash escapes; -- ends the options.
    print -r -- present
  elif [[ -e $1 || -L $1 ]]; then
    # idiom: -e follows symlinks and so misses a dangling one; -L catches it.
    print -r -- 'not a folder'
    return 1
  else
    print -r -- missing
    return 1
  fi
}

# Refuses in its own words instead of leaning on mkdir's error, which differs
# between systems and would not say that the path was left alone.
_defaults_dir_apply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # Refuse.
  # idiom: inside [[ ]], parentheses group conditions.
  if [[ ! -d $1 && ( -e $1 || -L $1 ) ]]; then
    print -r -- 'found something that is not a folder, left untouched'
    return 1
  fi
  # Create.
  # -p: no error if the folder appeared since the check, so an interrupted
  # run can be repeated.
  mkdir -p -- $1 || return 1
  print -r -- created
}

_defaults_dir_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _defaults_dir_check $1
}

# _defaults_areas <row fields...>
# Converges each area, in the order its first header appears. Sets reply to
# the domains of the intents that changed, each once. Returns 0, or 1 when
# any intent failed.
_defaults_areas() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local -a rows=( "$@" ) areas changed
  local area
  local -i i failed=0
  # A row is eight fields, the area second.
  for (( i = 2; i <= $#rows; i += 8 )); do
    areas+=( $rows[i] )
  done
  # idiom: (u) keeps the first of each repeated element, in order.
  for area in ${(u)areas}; do
    _defaults_area $area "${rows[@]}" || failed=1
    changed+=( "${reply[@]}" )
  done
  reply=( ${(u)changed} )
  return $failed
}

# _defaults_area <area> <row fields...>
# One block for the area: a start line, one line per intent, a finish line.
# Sets reply to the domain of every key of each intent that changed, and
# appends to DEFAULTS_LOGOUT the label of each changed intent that needs a
# logout. Returns 0, or 1 when any intent failed.
_defaults_area() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local area=$1
  shift
  local -a rows=( "$@" ) intents args changed
  local n pair
  local -i i failed=0 label_width=0 value_width=0 before

  # Collect the area's intents.
  for (( i = 1; i <= $#rows; i += 8 )); do
    [[ $rows[i+1] == $area ]] && intents+=( $rows[i] )
  done
  intents=( ${(u)intents} )

  log_start defaults.$area

  # Measure the columns.
  # The lines align only if both widths are known before the first line,
  # so every key of the area is read once here. This reads and never
  # writes, in check mode too. An intent with a key of another type shows
  # that key, so its values are the ones measured.
  # idiom: ${#name} is the length of the value, in characters.
  for n in $intents; do
    _defaults_intent_args $n "${rows[@]}"
    (( ${#reply[1]} > label_width )) && label_width=${#reply[1]}
    # idiom: "${(@)reply[3,-1]}" is the elements from the third to the
    # last, each kept whole, empty ones too.
    _defaults_pair "${(@)reply[3,-1]}"
    (( $#reply )) && REPLY=$reply[1]
    (( ${#REPLY} > value_width )) && value_width=${#REPLY}
  done
  (( label_width += 4, value_width += 4 ))

  # Converge each intent.
  # Everything the steps and the formatter need travels in the arguments,
  # because converge runs each of them in a subshell.
  # converge returns 0 for OK, DIFF and CHANGED alike, so an intent counts
  # as changed when the area's changed count goes up.
  # idiom: ${area}:changed is braced: zsh reads an unbraced $area:c… as a
  # history modifier.
  for n in $intents; do
    _defaults_intent_args $n "${rows[@]}"
    args=( "${reply[@]}" )

    # Leave alone an intent with a key of another type.
    # The keys are read again here, live, in check mode too. A key that
    # works with its stored type stays as it is, so a wrong type in the
    # manifest cannot break it. Nothing is written, so the intent is not
    # counted, restarts nothing and needs no logout.
    _defaults_pair "${(@)args[3,-1]}"
    if (( $#reply )); then
      pair=$reply[1]
      _defaults_type_result "${(@)reply[2,5]}"
      # The formatter prints, so its line is captured and passed to log.
      log WARN '' "$(_defaults_format warn "$pair" "$REPLY" '' \
        $label_width $value_width "${args[@]}")"
      continue
    fi

    before=${LOG_COUNTS[defaults.${area}:changed]:-0}
    converge --format _defaults_format "$args[1]" 'the declared value' \
      "$_DEFAULTS_READBACK_REMEDY" \
      _defaults_intent_check _defaults_intent_apply _defaults_intent_verify \
      $label_width $value_width "${args[@]}" || failed=1
    if (( ${LOG_COUNTS[defaults.${area}:changed]:-0} > before )); then
      # The label and the flag come first, then four fields per key, the
      # domain first.
      for (( i = 3; i <= $#args; i += 4 )); do
        changed+=( $args[i] )
      done
      # The summary names the setting again at the end of the run.
      # idiom: inside (( )), args[2] is read as a number, so the flag 1 is
      # true and 0 is false.
      (( args[2] )) && DEFAULTS_LOGOUT+=( "$args[1]" )
    fi
  done

  log_finish
  reply=( "${changed[@]}" )
  return $failed
}

# _defaults_intent_args <intent number> <row fields...>
# Sets reply to the intent's label, its logout flag, then domain, key, type
# and value for each of its keys, in file order.
_defaults_intent_args() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local n=$1
  shift
  local -a rows=( "$@" ) out
  local -i i
  for (( i = 1; i <= $#rows; i += 8 )); do
    [[ $rows[i] == $n ]] || continue
    # idiom: $#out is the number of elements; (( )) is true when it is not 0.
    (( $#out )) || out=( "$rows[i+2]" $rows[i+3] )
    out+=( "${(@)rows[i+4,i+7]}" )
  done
  reply=( "${out[@]}" )
}

# The three steps and the formatter receive the same arguments: label
# width, value width, label, logout flag, then four fields per key. The
# steps skip the first four.

# Prints current and desired values of the key the line shows; returns 0
# only when every key holds its declared value and type.
_defaults_intent_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  shift 4
  if _defaults_pair "$@"; then
    print -r -- "$REPLY"
  else
    print -r -- "$REPLY"
    return 1
  fi
}

# Writes every key in file order, and stops at the first write that fails,
# printing what defaults reported.
_defaults_intent_apply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  shift 4
  local out
  local -i i rc
  for (( i = 1; i <= $#; i += 4 )); do
    # idiom: ${@[i]} is the i-th argument. Each value stays one argument and
    # is never run, so a value cannot become a command.
    if ! out=$($DOTFILES_DEFAULTS write "${@[i]}" "${@[i+1]}" -${@[i+2]} "${@[i+3]}" < /dev/null 2>&1); then
      rc=$?
      print -r -- "${out:-defaults write exited $rc}"
      return 1
    fi
  done
  print -r -- written
}

# Reads every key back. Prints the first value that is not the declared
# one, with its type when that differs too.
_defaults_intent_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  shift 4
  local -i i
  for (( i = 1; i <= $#; i += 4 )); do
    if ! _defaults_key "${@[i]}" "${@[i+1]}" "${@[i+2]}" "${@[i+3]}"; then
      print -r -- "$REPLY"
      return 1
    fi
  done
  print -r -- 'as declared'
}

# _defaults_format <outcome> <observed> <result> <found> <label width> <value width> <label> <logout> [keys...]
# Prints the compact line: the label and its dots, the values padded to the
# area's value column, then the result. Besides converge's outcomes, it
# takes warn, whose result is printed as given.
_defaults_format() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local outcome=$1 observed=$2 result=$3 found=$4 label=$7 none='' dots pair
  local -i label_width=$5 value_width=$6 logout=$8 count

  # Pad the label.
  # One space, then dots up to the label column, never fewer than three.
  # idiom: ${(l:n::.:)none} pads the empty value on the left with dots to n
  # characters.
  count=$(( label_width - ${#label} - 1 ))
  (( count < 3 )) && count=3
  dots=${(l:$count::.:)none}

  # Pad the values.
  # idiom: ${(r:n:)var} pads on the right with spaces to n characters, and
  # cuts a longer value, so it is used only when the value is shorter. A
  # value that grew since the columns were measured keeps two spaces.
  if (( ${#observed} < value_width )); then
    pair=${(r:$value_width:)observed}
  else
    pair="$observed  "
  fi

  # Name the result.
  # A warning arrives with its result already written.
  case $outcome in
    (warn)          ;;
    (ok)            result='no change' ;;
    (diff)          result='would change' ;;
    (changed)       result=verified
                    (( logout )) && result+=' · needs logout' ;;
    (verify-failed) result="read-back: $found — $_DEFAULTS_READBACK_REMEDY" ;;
    (apply-failed)  result="write failed: $result — $_DEFAULTS_WRITE_REMEDY" ;;
    (*)             return 1 ;;
  esac
  print -r -- "$label $dots  $pair$result"
}

# _defaults_pair <domain> <key> <type> <value> [...]
# Sets REPLY to "<current> → <desired>" for the first key that is not as
# declared, or for the first key when all are. Returns 0 only when all are.
# Sets reply to the same pair, the stored type, the declared type, the
# domain and the key of the first key stored with another type, or to
# nothing when no key is. Every key is read once.
# Both values show a leading home folder as ~ (ADR-0014 §3), so the widths
# measured from this pair are those of the text as shown.
_defaults_pair() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local first='' differs='' pair current
  local -a clash
  local -i i rc
  for (( i = 1; i <= $#; i += 4 )); do
    _defaults_key "${@[i]}" "${@[i+1]}" "${@[i+2]}" "${@[i+3]}"
    rc=$? current=$REPLY
    _defaults_home_shown "${@[i+3]}" "$HOME"
    pair="$current → $REPLY"
    (( i == 1 )) && first=$pair
    (( rc )) && [[ -z $differs ]] && differs=$pair
    if (( $#reply && ! $#clash )); then
      clash=( "$pair" "$reply[1]" "${@[i+2]}" "${@[i]}" "${@[i+1]}" )
    fi
  done
  reply=( "${clash[@]}" )
  REPLY=${differs:-$first}
  [[ -z $differs ]]
}

# _defaults_key <domain> <key> <type> <value>
# Reads one key. Sets REPLY to its value as shown on the line, a leading
# home folder as ~; returns 0 when it holds the declared value with the
# declared type. The comparison uses the value as read. Sets reply to
# the stored type when the key exists with another type, or to nothing.
_defaults_key() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local read_out type_out word=''
  local -i read_rc type_rc rc
  _defaults_probe read "$1" "$2"
  read_rc=$? read_out=$REPLY
  _defaults_probe read-type "$1" "$2"
  type_rc=$? type_out=$REPLY
  _defaults_clash_word "$3" $read_rc "$read_out" $type_rc "$type_out" && word=$REPLY
  _defaults_key_state "$3" "$4" $read_rc "$read_out" $type_rc "$type_out"
  rc=$?
  # Display only: the verdict in rc is already decided.
  _defaults_home_shown "$REPLY" "$HOME"
  # idiom: ${word:+"$word"} is the word when it is set and not empty, and
  # nothing at all otherwise, so reply gets one element or none.
  reply=( ${word:+"$word"} )
  return $rc
}

# _defaults_probe <read or read-type> <domain> <key>
# Sets REPLY to the command's stdout and returns its status. stdin is
# empty, so defaults never waits for input. stderr is dropped: a missing
# key is told apart by its status and its empty stdout, never by the
# wording, which can change between macOS versions.
_defaults_probe() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local out
  # idiom: a plain assignment from $(...) has the exit status of the
  # command inside.
  if out=$($DOTFILES_DEFAULTS $1 "$2" "$3" < /dev/null 2> /dev/null); then
    REPLY=$out
  else
    local -i rc=$?
    REPLY=$out
    return $rc
  fi
}

# _defaults_restarts <domain...>
# Restarts, once each and in the map's order, every process whose domain is
# listed. Returns 0, or 1 when a restart failed.
# Check mode lists no domain, because no intent changes in check mode.
_defaults_restarts() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local -a changed=( "$@" )
  local domain process
  local -i i failed=0
  for (( i = 1; i <= $#_DEFAULTS_RESTART_MAP; i += 2 )); do
    domain=$_DEFAULTS_RESTART_MAP[i] process=$_DEFAULTS_RESTART_MAP[i+1]
    # idiom: ${array[(Ie)value]} is the index of the element exactly equal
    # to value, or 0 when there is none.
    (( ${changed[(Ie)$domain]} )) || continue
    # The IDs are read before the item, so verify can tell the new process
    # from the old one.
    # TODO: when the process is not running, killall fails and the run
    # prints a FAIL. Skip the restart when no process exists.
    _defaults_pids $process
    converge $process running "$_DEFAULTS_RESTART_REMEDY" \
      _defaults_restart_check _defaults_restart_apply _defaults_restart_verify \
      $process "$REPLY" || failed=1
  done
  return $failed
}

# _defaults_pids <process>
# Sets REPLY to the IDs of this user's processes with exactly that name, or
# to nothing when none runs.
# Other users' processes are left out: killall leaves them running, so they
# would hide whether this user's process came back.
_defaults_pids() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # pgrep exits 1 when nothing matches. That is an answer, not a failure.
  # idiom: $UID is the user ID of this shell, set by zsh itself.
  REPLY=$($DOTFILES_PGREP -x -U $UID $1 < /dev/null 2> /dev/null)
  return 0
}

# The three restart steps receive the process name and its IDs before the
# restart.

# The item exists only when a restart is due, so the state always differs.
_defaults_restart_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  print -r -- 'restart pending'
  return 1
}

# Prints what killall reported when it fails.
_defaults_restart_apply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local out
  if out=$($DOTFILES_KILLALL $1 < /dev/null 2>&1); then
    print -r -- restarted
  else
    local -i rc=$?
    print -r -- "${out:-killall exited $rc}"
    return 1
  fi
}

# _defaults_restart_verify <process> <IDs before>
# Prints running once the process runs with an ID it did not have before.
# launchd starts the process again by itself, so this only waits for it,
# checking every half second.
_defaults_restart_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local process=$1 before=$2
  local -i i tries=$(( DOTFILES_RESTART_WAIT * 2 ))
  # idiom: zselect -t n waits n hundredths of a second without starting a
  # process. It returns 1 when the time runs out, the expected case here.
  zmodload zsh/zselect
  for (( i = 1; i <= tries; i++ )); do
    _defaults_pids $process
    if [[ -n $REPLY && $REPLY != "$before" ]]; then
      print -r -- running
      return 0
    fi
    zselect -t 50
  done
  print -r -- 'no new process'
  return 1
}

# The settings manifest is read as text. Its lines are split into words the
# way the shell would split them, so quotes work, but nothing in a line is
# ever run or expanded.

# _defaults_load_manifest <file> <name>
# Sets reply as _defaults_parse does. Returns 0, or 1 after one FAIL. name
# is the path the user edits, shown as the subject of that FAIL.
# The whole file is checked before anything uses it, so a mistake on any
# line stops the stage before a single setting is written.
_defaults_load_manifest() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local file=$1 name=$2
  reply=()

  # Read the file.
  if [[ ! -e $file ]]; then
    log FAIL "$name" "missing — restore it with git checkout -- $name, then re-run"
    return 1
  fi
  # idiom: -f is true for a regular file, -r when this process may read it.
  if [[ ! -f $file || ! -r $file ]]; then
    log FAIL "$name" "cannot be read — check it with ls -l $name, then re-run"
    return 1
  fi
  # idiom: the zsh/mapfile module exposes files as the associative array
  # mapfile, keyed by path.
  zmodload zsh/mapfile

  # Parse.
  # HOME is read here and passed in, so the parser reads no global.
  if ! _defaults_parse "${mapfile[$file]}" "$HOME"; then
    log FAIL "$name" "$REPLY — fix that line, then re-run"
    return 1
  fi
}

# Everything below takes text and is pure.

# _defaults_key_state <type> <declared value> <read status> <read stdout> <read-type status> <read-type stdout>
# Sets REPLY to the value as shown: as read, a bool as true or false,
# (unset), (unreadable), or the value with its stored type when that type is
# not the declared one, such as "1 (integer)". Returns 0 only for the
# declared value with the declared type.
_defaults_key_state() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local type=$1 declared=$2 current word

  # Read the value.
  _defaults_read_state $3 "$4"
  case $? in
    (1) REPLY='(unset)';      return 1 ;;
    (2) REPLY='(unreadable)'; return 1 ;;
  esac
  current=$REPLY

  # Read the type.
  # A key whose value reads but whose type does not is unreadable too.
  if ! _defaults_type_word $5 "$6"; then
    REPLY='(unreadable)'
    return 1
  fi
  word=$REPLY
  # idiom: ${assoc[key]-} expands to nothing when the key is absent.
  if [[ ${_DEFAULTS_TYPE_WORDS[$word]-} != $type ]]; then
    REPLY="$current ($word)"
    return 1
  fi

  # Compare.
  _defaults_shown $type "$current"
  local shown=$REPLY
  if _defaults_same $type "$current" "$declared"; then
    REPLY=$shown
  else
    REPLY=$shown
    return 1
  fi
}

# _defaults_clash_word <type> <read status> <read stdout> <read-type status> <read-type stdout>
# Sets REPLY to the type word read-type printed, and returns 0, only when
# the key exists, both reads can be parsed, and the word is not the
# declared type. A missing or unreadable key returns 1.
_defaults_clash_word() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local type=$1 word
  _defaults_read_state $2 "$3" || { REPLY=''; return 1 }
  _defaults_type_word $4 "$5" || { REPLY=''; return 1 }
  word=$REPLY
  if [[ ${_DEFAULTS_TYPE_WORDS[$word]-} == $type ]]; then
    REPLY=''
    return 1
  fi
  REPLY=$word
}

# _defaults_type_result <stored word> <declared type> <domain> <key>
# Sets REPLY to the result of a warning line: both types, then what to do.
_defaults_type_result() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: (q-) quotes a word only when the shell would need it, with
  # single quotes, so the command can be pasted as shown.
  REPLY="kept: stored as $1, declared $2 — fix the type in macos/defaults.conf, or delete the key with defaults delete ${(q-)3} ${(q-)4}, then re-run"
}

# _defaults_read_state <status> <stdout>
# What defaults read printed. Sets REPLY to the value and returns 0; returns
# 1 for a missing key, which exits 1 with nothing on stdout; returns 2 for
# anything else.
_defaults_read_state() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  REPLY=''
  if (( $1 == 0 )); then
    REPLY=$2
  elif (( $1 == 1 )) && [[ -z $2 ]]; then
    return 1
  else
    return 2
  fi
}

# _defaults_type_word <status> <stdout>
# What defaults read-type printed, which reads "Type is <word>". Sets REPLY
# to the word and returns 0; returns 1 for a missing key, 2 for anything
# else.
_defaults_type_word() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL EXTENDED_GLOB
  REPLY=''
  # idiom: [^ ...]## is one or more characters that are not in the
  # brackets, so the word is a single word on a single line.
  if (( $1 == 0 )) && [[ $2 == 'Type is '[^[:space:]]## ]]; then
    REPLY=${2#'Type is '}
  elif (( $1 == 1 )) && [[ -z $2 ]]; then
    return 1
  else
    return 2
  fi
}

# _defaults_same <type> <current> <declared>
# Returns 0 when a value read back equals the declared one. A bool reads
# back as 1 or 0. Numbers compare as numbers, so 0 equals 0.0, and only text
# that is a number counts as one.
_defaults_same() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL EXTENDED_GLOB
  local type=$1 current=$2 declared=$3
  case $type in
    (bool)
      [[ $current == ${${declared/true/1}/false/0} ]]
      ;;
    (int)
      # idiom: inside (( )), a parameter name stands for its value.
      [[ $current == (|-)[0-9]## ]] && (( current == declared ))
      ;;
    (float)
      [[ $current == (|-)[0-9]##(|.[0-9]##) ]] && (( current == declared ))
      ;;
    (*)
      # idiom: the quoted right side of == matches as text, not as a pattern.
      [[ $current == "$declared" ]]
      ;;
  esac
}

# _defaults_shown <type> <value read>
# Sets REPLY to the value as the line shows it: a bool as true or false,
# anything else as read.
_defaults_shown() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  REPLY=$2
  if [[ $1 == bool ]]; then
    case $2 in
      (1) REPLY=true ;;
      (0) REPLY=false ;;
    esac
  fi
}

# _defaults_home_shown <value> <home>
# Sets REPLY to the value with a leading home folder shown as ~, only at a
# whole path component: /Users/bacon2 stays as it is (ADR-0014 §3). Every
# other value, such as (unset), comes back unchanged.
# Not ${(D)value}: that flag also quotes the result for the shell, so
# (unset) would show as \(unset\) and a space as "\ ".
_defaults_home_shown() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local value=$1 home=$2
  REPLY=$value
  # An empty home or / would make every path match.
  [[ -z $home || $home == / ]] && return 0
  # idiom: in a pattern, an unquoted $home matches as text, never as a
  # pattern, unless GLOB_SUBST is set, which emulate -L zsh leaves off. So a
  # home that holds * or [ still matches only itself; only the /* written
  # here is a pattern.
  if [[ $value == $home ]]; then
    REPLY='~'
  elif [[ $value == $home/* ]]; then
    # idiom: ${value#prefix} removes prefix from the start.
    REPLY="~/${value#$home/}"
  fi
}

# _defaults_parse <text> <home>
# Sets reply to one row of eight fields per setting, in file order: intent
# number, area, label, logout (1 or 0), domain, key, type, value. The type
# is bool, int, float or string. Returns 1 at the first line it refuses,
# with reply empty and REPLY reading "line <n>: <problem> (got '<line>')".
# Blank lines and lines starting with ## are skipped. A line starting with
# a single # is a header, and every other line is a setting of the header
# above it.
_defaults_parse() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL EXTENDED_GLOB
  reply=()
  REPLY=''
  local home=$2 line trimmed header='' area='' label=''
  # idiom: (f) splits on newlines; (@) inside double quotes keeps each line,
  # empty ones too, as its own element.
  local -a lines=( "${(@f)1}" ) rows
  local -i n=0 intent=0 header_n=0 count=0 logout=0

  for line in "${lines[@]}"; do
    (( ++n ))
    # idiom: [[:blank:]] is a space or a tab, and # after a pattern means
    # zero or more of it, which needs EXTENDED_GLOB. ${var##pattern}
    # removes the longest match at the start.
    trimmed=${line##[[:blank:]]#}

    # Skip blank lines and notes.
    [[ -z $trimmed || $trimmed == '##'* ]] && continue

    # Start an intent.
    if [[ $trimmed == '#'* ]]; then
      if (( intent && ! count )); then
        REPLY="line $header_n: the header has no setting lines (got '$header')"
        reply=()
        return 1
      fi
      if ! _defaults_parse_header "$trimmed"; then
        REPLY="line $n: $REPLY (got '$line')"
        reply=()
        return 1
      fi
      area=$reply[1] label=$reply[2] logout=$reply[3]
      (( ++intent ))
      header=$line header_n=$n count=0
      continue
    fi

    # Add a setting to the current intent.
    if (( ! intent )); then
      REPLY="line $n: a setting line comes before the first header (got '$line')"
      reply=()
      return 1
    fi
    if ! _defaults_parse_setting "$line" "$home"; then
      REPLY="line $n: $REPLY (got '$line')"
      reply=()
      return 1
    fi
    # idiom: "${reply[@]}" keeps an empty value as its own element.
    rows+=( $intent "$area" "$label" $logout "${reply[@]}" )
    (( ++count ))
  done

  # The last header needs a setting too.
  if (( intent && ! count )); then
    REPLY="line $header_n: the header has no setting lines (got '$header')"
    reply=()
    return 1
  fi
  reply=( "${rows[@]}" )
}

# _defaults_parse_header <line>
# Sets reply to area, label and logout (1 or 0). Returns 1 with REPLY naming
# the problem.
# A free comment written with one # lands here too and is refused: a note
# starts with ##.
_defaults_parse_header() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL EXTENDED_GLOB
  reply=()
  REPLY=''
  local -a match mbegin mend
  local area label
  local -i logout=0

  # Split at the first ": ".
  # idiom: (#b) turns on backreferences: what each pair of parentheses
  # matched lands in $match. [^:]# is any run of characters other than a
  # colon, so the first ": " ends the area.
  if [[ $1 != (#b)'# '([^:]#)': '(*) ]]; then
    REPLY='not a header, which reads # <area>: <intent>; a note starts with ##'
    return 1
  fi
  area=$match[1] label=$match[2]

  # Check the area.
  # It becomes part of a log module name, so it stays one plain word.
  if [[ $area != [a-z0-9][a-z0-9-]# ]]; then
    REPLY="the area '$area' may hold only lowercase letters, digits and hyphens"
    return 1
  fi

  # Read the flag.
  # A bracketed word at the end is always read as a flag, so a misspelled
  # [logout] is refused instead of becoming part of the label.
  # idiom: ${var%%pattern} removes the longest match at the end.
  label=${${label##[[:blank:]]#}%%[[:blank:]]#}
  if [[ $label == (#b)(*)'['([^\]]#)']' ]]; then
    if [[ $match[2] != logout ]]; then
      REPLY="unknown flag [$match[2]]; the only flag is [logout]"
      return 1
    fi
    logout=1
    label=${match[1]%%[[:blank:]]#}
  fi
  if [[ -z $label ]]; then
    REPLY='the header has no intent label'
    return 1
  fi
  reply=( $area "$label" $logout )
}

# _defaults_parse_setting <line> <home>
# Sets reply to domain, key, type and value, the type without its leading
# hyphen. Returns 1 with REPLY naming the problem.
_defaults_parse_setting() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL EXTENDED_GLOB
  reply=()
  REPLY=''
  local line=$1 home=$2 probe="$1 x"
  local -a words

  # Refuse an unclosed quote.
  # The split does not report one: it takes the rest of the line as a single
  # word. So a word is added after the line, and if the split does not end
  # with that word, a quote or bracket swallowed it.
  # idiom: (z) splits a string into words as the shell's parser would,
  # keeping the quotes and expanding or running nothing. $words[-1] is the
  # last element.
  words=( ${(z)probe} )
  if [[ $words[-1] != x ]]; then
    REPLY='a quote or bracket is not closed'
    return 1
  fi

  # Split into fields.
  # An unquoted ; | > or # is a word of its own, so it shows up as an extra
  # field.
  # idiom: (Q) removes one level of quotes from each word. "${(@Q)...}"
  # keeps an empty word, such as "", as its own element.
  words=( "${(@Q)${(z)line}}" )
  if (( $#words != 4 )); then
    REPLY="expected 4 fields, <domain> <key> -<type> <value>, found $#words"
    return 1
  fi
  local domain=$words[1] key=$words[2] type=$words[3] value=$words[4]
  if [[ -z $domain || -z $key ]]; then
    REPLY='the domain and the key must not be empty'
    return 1
  fi

  # Check the type and the value.
  # One spelling per value, so the file reads the same everywhere.
  # idiom: (|-) is an optional minus: an empty alternative or a hyphen. ##
  # after a pattern means one or more of it.
  case $type in
    (-bool)
      [[ $value == (true|false) ]] ||
        REPLY="'$value' is not a -bool value; use true or false"
      ;;
    (-int)
      [[ $value == (|-)[0-9]## ]] ||
        REPLY="'$value' is not an -int value; use digits, such as 48 or -1"
      ;;
    (-float)
      [[ $value == (|-)[0-9]##(|.[0-9]##) ]] ||
        REPLY="'$value' is not a -float value; use digits with an optional decimal part, such as 0 or 0.25"
      ;;
    (-string) ;;
    (*)
      REPLY="unknown type '$type'; use -bool, -int, -float or -string"
      ;;
  esac
  [[ -n $REPLY ]] && return 1

  # Expand a leading ~.
  # Only ~ alone or followed by /. ~user and every other expansion stay as
  # written. A quoted ~ is expanded too, since the quotes are already gone.
  if [[ $type == -string ]]; then
    if [[ $value == '~' ]]; then
      value=$home
    elif [[ $value == '~/'* ]]; then
      value=$home/${value#'~/'}
    fi
  fi
  reply=( "$domain" "$key" "${type#-}" "$value" )
}
