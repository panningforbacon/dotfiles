# Fixture tests for the mise and uv global config files (FR-7.1 to FR-7.6,
# FR-8.6, A5, NFR-4; sprint 5 issue 2). The config files are data, so these
# tests read the real files. They fail when a required version, the default
# order, a setting or the header goes missing. They check presence only: an
# extra version passes, so adding one stays a one-line change (NFR-4).
#
# The parser below reads the subset of TOML these files use: [table]
# headers, comment lines, and one `key = value` per line. A value is
# compared as written, so `"source"` keeps its quotes.

Describe 'runtime config files'
  MISE_CONFIG="$SHELLSPEC_PROJECT_ROOT/home/.config/mise/config.toml"
  UV_CONFIG="$SHELLSPEC_PROJECT_ROOT/home/.config/uv/uv.toml"
  TREE="$SHELLSPEC_TMPBASE/runtime_config"

  # Required versions per tool, default first (FR-7.1, FR-7.2, A5).
  typeset -ga NODE_VERSIONS=( 24 22 26 )
  typeset -ga PYTHON_VERSIONS=( 3.14 3.12 )

  # toml_header <file>
  # Prints the comment lines at the top of the file, up to the first line
  # that is not a comment.
  toml_header() {
    emulate -L zsh
    local line
    # idiom: "${(@f)$(<file)}" is the file split into lines. (f) splits on
    # newlines; @ inside double quotes keeps empty lines as elements.
    for line in "${(@f)$(<$1)}"; do
      [[ $line == '#'* ]] || return 0
      print -r -- $line
    done
  }

  # toml_value <file> <table> <key>
  # Prints the value of <key> in [<table>], as written, without a trailing
  # comment. An empty <table> means the top level, before any [table]
  # header. Prints nothing if the key is not in that table.
  toml_value() {
    emulate -L zsh
    local file=$1 table=$2 key=$3 line current='' value
    for line in "${(@f)$(<$file)}"; do
      # idiom: =~ is a regex test. On a match, zsh puts the capture groups
      # in the array $match.
      if [[ $line =~ '^[[:space:]]*\[([^]]+)\][[:space:]]*$' ]]; then
        current=$match[1]
      elif [[ $current == $table && $line =~ '^[[:space:]]*([^=#[:space:]]+)[[:space:]]*=[[:space:]]*(.*)$' && $match[1] == $key ]]; then
        value=$match[2]
        # idiom: ${var%%pattern} removes the longest match from the end.
        # With EXTENDED_GLOB off, # is an ordinary character here, so this
        # drops a trailing comment and the one space before it.
        value=${value%%[[:space:]]#*}
        # idiom: ${var%?} removes the last character. The loop drops any
        # spaces left before the comment.
        while [[ $value == *[[:space:]] ]]; do value=${value%?}; done
        print -r -- $value
        return 0
      fi
    done
  }

  # toml_array <value>
  # Prints the elements of a one-line array of strings, one per line,
  # without their quotes.
  toml_array() {
    emulate -L zsh
    local value=$1 item
    # idiom: ${var#pattern} and ${var%pattern} remove the shortest match
    # from the start and the end: here the brackets.
    value=${${value#\[}%\]}
    # idiom: (s:,:) splits the string on commas into array elements.
    for item in ${(s:,:)value}; do
      # idiom: ${var//pattern} deletes every match: spaces and quotes.
      item=${${item//[[:space:]]}//\"}
      [[ -n $item ]] && print -r -- $item
    done
  }

  # versions_problems <file> <tool> <required>...
  # Prints one line per problem with the [tools] entry for <tool>: missing,
  # the wrong default, or a required version absent. Returns 1 if it
  # printed anything.
  versions_problems() {
    emulate -L zsh
    local file=$1 tool=$2 value version
    shift 2
    value=$(toml_value $file tools $tool)
    if [[ -z $value ]]; then
      print -r -- "$tool: not declared in [tools]"
      return 1
    fi
    local -a found=( ${(f)"$(toml_array $value)"} )
    local -i bad=0
    if [[ $found[1] != $1 ]]; then
      print -r -- "$tool: default is '$found[1]', expected '$1'"; bad=1
    fi
    for version in "$@"; do
      # idiom: ${array[(Ie)value]} is the index of the element equal to
      # value, or 0 if there is none.
      if (( ! ${found[(Ie)$version]} )); then
        print -r -- "$tool: lacks '$version'"; bad=1
      fi
    done
    return $bad
  }

  # header_problems <file> <tool>
  # Prints one line per problem with the header: it must name <tool> and
  # link to a web page (FR-8.6).
  header_problems() {
    emulate -L zsh
    local header=$(toml_header $1)
    local -i bad=0
    # idiom: (L) lowercases, so the name matches regardless of case.
    if [[ ${(L)header} != *${(L)2}* ]]; then
      print -r -- "header: does not name $2"; bad=1
    fi
    if [[ $header != *https://* ]]; then
      print -r -- 'header: has no https:// link'; bad=1
    fi
    return $bad
  }

  # setting_problem <file> <table> <key> <expected>
  # Prints one line if <key> in [<table>] is not <expected>, as written.
  setting_problem() {
    emulate -L zsh
    # "$2" is quoted: an unquoted empty parameter is dropped from the
    # argument list, which would shift the key into the table's place.
    local found=$(toml_value $1 "$2" $3) where='the top level'
    [[ -n $2 ]] && where="[$2]"
    if [[ -z $found ]]; then
      print -r -- "$3: not set in $where"
      return 1
    elif [[ $found != $4 ]]; then
      print -r -- "$3: is $found in $where, expected $4"
      return 1
    fi
  }

  # mise_problems <file>
  # Prints one line per problem found, nothing for a complete file. Returns
  # 1 if it printed anything.
  mise_problems() {
    emulate -L zsh
    local -i bad=0
    header_problems $1 mise || bad=1
    versions_problems $1 node $NODE_VERSIONS || bad=1
    versions_problems $1 python $PYTHON_VERSIONS || bad=1
    setting_problem $1 settings python.uv_venv_auto '"source"' || bad=1
    local value=$(toml_value $1 settings idiomatic_version_file_enable_tools)
    local -a tools=( ${(f)"$(toml_array $value)"} )
    if (( ! ${tools[(Ie)python]} )); then
      print -r -- "idiomatic_version_file_enable_tools: lacks 'python' in [settings]"
      bad=1
    fi
    return $bad
  }

  # uv_problems <file>
  # Prints one line per problem found, nothing for a complete file. Returns
  # 1 if it printed anything.
  uv_problems() {
    emulate -L zsh
    local -i bad=0
    header_problems $1 uv || bad=1
    setting_problem $1 '' python-downloads '"never"' || bad=1
    setting_problem $1 '' python-preference '"only-system"' || bad=1
    return $bad
  }

  # variant <name> <source> <pattern> <replacement>
  # Copies <source> into the throwaway tree. Every line matching the zsh
  # <pattern> is replaced by <replacement>, or dropped when it is empty.
  # Prints the copy's path.
  variant() {
    emulate -L zsh
    local out=$TREE/$1 source=$2 pattern=$3 replacement=$4 line
    local -a lines
    mkdir -p $TREE
    for line in "${(@f)$(<$source)}"; do
      # idiom: ${~var} makes the value of var act as a pattern.
      if [[ $line == ${~pattern} ]]; then
        [[ -n $replacement ]] && lines+=( $replacement )
      else
        lines+=( $line )
      fi
    done
    print -rl -- $lines > $out
    print -r -- $out
  }

  Describe 'the real files'
    It 'mise config: header, versions with the default first, both settings'
      When call mise_problems "$MISE_CONFIG"
      The output should equal ''
      The status should be success
    End

    It 'uv config: header and both settings at the top level (FR-7.4)'
      When call uv_problems "$UV_CONFIG"
      The output should equal ''
      The status should be success
    End
  End

  Describe 'the parser'
    It 'reads a value from a table, without a trailing comment'
      parse() {
        mkdir -p $TREE
        print -rl -- '# c' '[a]' 'k = "x"' '[b]' 'k = ["1", "2"]  # note' > $TREE/p
        print -r -- "$(toml_value $TREE/p a k)|$(toml_value $TREE/p b k)|$(toml_value $TREE/p '' k)"
      }
      When call parse
      The output should equal '"x"|["1", "2"]|'
    End

    It 'splits an array into elements without quotes'
      When call toml_array '[ "24","22" , "26" ]'
      The output should equal $'24\n22\n26'
    End
  End

  Describe 'the gate catches what it must'
    It 'a missing Node version'
      When call mise_problems "$(variant no-22 $MISE_CONFIG 'node = *' 'node = ["24", "26"]')"
      The output should equal "node: lacks '22'"
      The status should be failure
    End

    It 'the wrong default first (A5)'
      When call mise_problems "$(variant node-22-first $MISE_CONFIG 'node = *' 'node = ["22", "24", "26"]')"
      The output should equal "node: default is '22', expected '24'"
      The status should be failure
    End

    It 'Python not declared'
      When call mise_problems "$(variant no-python $MISE_CONFIG 'python = *' '')"
      The output should equal 'python: not declared in [tools]'
      The status should be failure
    End

    It 'the deprecated uv_venv_auto value (FR-7.5)'
      When call mise_problems "$(variant venv-true $MISE_CONFIG 'python.uv_venv_auto = *' 'python.uv_venv_auto = true')"
      The output should equal 'python.uv_venv_auto: is true in [settings], expected "source"'
      The status should be failure
    End

    It 'a setting in the wrong table'
      When call mise_problems "$(variant settings-in-tools $MISE_CONFIG '\[settings\]' '')"
      The line 1 of output should equal 'python.uv_venv_auto: not set in [settings]'
      The line 2 of output should equal "idiomatic_version_file_enable_tools: lacks 'python' in [settings]"
      The status should be failure
    End

    It 'a header without a link (FR-8.6)'
      When call mise_problems "$(variant no-link $MISE_CONFIG '*https://*' '')"
      The output should equal 'header: has no https:// link'
      The status should be failure
    End

    It 'uv downloads allowed (FR-7.4)'
      When call uv_problems "$(variant uv-manual $UV_CONFIG 'python-downloads = *' 'python-downloads = "manual"')"
      The output should equal 'python-downloads: is "manual" in the top level, expected "never"'
      The status should be failure
    End

    It 'a uv key moved under a table'
      When call uv_problems "$(variant uv-in-table $UV_CONFIG 'python-preference = *' $'[tool]\npython-preference = "only-system"')"
      The output should equal 'python-preference: not set in the top level'
      The status should be failure
    End

    It 'accepts an extra Node major (NFR-4)'
      When call mise_problems "$(variant node-20 $MISE_CONFIG 'node = *' 'node = ["24", "22", "26", "20"]')"
      The output should equal ''
      The status should be success
    End
  End
End
