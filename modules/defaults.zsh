#!/bin/zsh -f
# modules/defaults.zsh: the macOS settings stage.
# Sourced by bin/provision; not executed on its own.
#
# For now it manages one item, the screenshot folder. The settings manifest
# can be read and checked, but the stage does not read it yet, and nothing
# in it is applied.
#
# at source: defines the functions; runs nothing.
# calls:
#   mod_defaults_run
#   └── _defaults_screenshot_dir
#   passed by name to converge:
#   ├── _defaults_dir_check
#   ├── _defaults_dir_apply
#   └── _defaults_dir_verify
#       └── _defaults_dir_check
#   _defaults_load_manifest, not called yet
#   └── _defaults_parse
#       ├── _defaults_parse_header
#       └── _defaults_parse_setting
# outside: log_start, log, log_finish, converge.
# contract: mod_defaults_run returns 0 when no item failed, 1 otherwise.
# globals: defines none. Reads HOME.

mod_defaults_run() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  log_start defaults

  # idiom: local -i declares an integer.
  local -i failed=0
  _defaults_screenshot_dir || failed=1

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
