# Fixture tests for the Brewfile (ADR-0005, FR-6.1, FR-13.1, CR-8, CR-17,
# CR-29).
# The Brewfile is data, so these tests read the real file. They fail when a
# PRD §8.1 item or an FR-13.1 reminder goes missing. They check presence
# only: an extra package passes, so adding one stays a one-line change
# (NFR-4).

Describe 'Brewfile'
  BREWFILE="$SHELLSPEC_PROJECT_ROOT/Brewfile"
  TREE="$SHELLSPEC_TMPBASE/brewfile"

  # One row per PRD §8.1 item, in §8.1 order: kind, Homebrew name, then the
  # phrases its note must contain. Fields are separated by |.
  typeset -ga INVENTORY=(
    'brew|git'
    'brew|gh|log you in to GitHub|register this Mac'
    'brew|uv|Python packages|interpreters from mise'
    'brew|zsh|login shell'
    'brew|starship'
    'brew|antidote'
    'brew|zoxide'
    'brew|neovim'
    'brew|mise|Runtime manager|Node and Python interpreters'
    'cask|ghostty'
    'cask|visual-studio-code|sign in to VS Code|Settings Sync'
    'cask|docker-desktop|first launch'
    'cask|google-chrome|sign in to Chrome'
    'cask|duckduckgo'
    'cask|spotify|sign in to Spotify'
    'cask|microsoft-office|sign in to Microsoft Office|large download'
    'cask|bitwarden|sign in to Bitwarden'
    'cask|notion|sign in to Notion'
    'cask|rectangle|Accessibility'
    'cask|bartender|Accessibility|Screen Recording|license'
  )
  # Phrases the header comment must contain (FR-13.1, DEC-21R).
  typeset -ga HEADER=(
    'Sign in to iCloud' 'mas entries' 'vscode entries' 'quits a running app'
  )

  # brewfile_kind <file> <name>
  # Prints brew or cask for the entry named <name>, nothing if there is none.
  brewfile_kind() {
    emulate -L zsh
    local line
    # idiom: "${(@f)$(<file)}" is the file split into lines. (f) splits on
    # newlines; @ inside double quotes keeps empty lines as elements.
    for line in "${(@f)$(<$1)}"; do
      # idiom: =~ is a regex test. On a match, zsh puts the capture groups
      # in the array $match.
      if [[ $line =~ '^(brew|cask) "([^"]+)"' && $match[2] == $2 ]]; then
        print -r -- $match[1]
        return
      fi
    done
  }

  # brewfile_note <file> <name>
  # Prints the comment lines directly above the entry named <name>. A blank
  # line or any other line ends the note.
  brewfile_note() {
    emulate -L zsh
    local -a lines=( "${(@f)$(<$1)}" )
    local -i i j
    for (( i = 1; i <= $#lines; i++ )); do
      [[ $lines[i] =~ '^(brew|cask) "([^"]+)"' && $match[2] == $2 ]] || continue
      for (( j = i - 1; j >= 1; j-- )); do
        [[ $lines[j] == '#'* ]] || break
      done
      # idiom: $lines[j+1,i-1] is a slice: elements j+1 to i-1.
      print -rl -- $lines[j+1,i-1]
      return
    done
  }

  # brewfile_header <file>
  # Prints the comment lines at the top of the file, up to the first line
  # that is not a comment.
  brewfile_header() {
    emulate -L zsh
    local line
    for line in "${(@f)$(<$1)}"; do
      [[ $line == '#'* ]] || return 0
      print -r -- $line
    done
  }

  # brewfile_problems <file>
  # Prints one line per problem found, nothing for a complete file. Returns
  # 1 if it printed anything. Phrases match regardless of case.
  brewfile_problems() {
    emulate -L zsh
    local file=$1 row kind name note phrase found
    local -a fields
    local -i bad=0
    for row in $INVENTORY; do
      # idiom: (s:|:) splits the string on | into array elements.
      fields=( ${(s:|:)row} )
      kind=$fields[1] name=$fields[2]
      found=$(brewfile_kind $file $name)
      if [[ -z $found ]]; then
        print -r -- "$name: no $kind entry"; bad=1; continue
      elif [[ $found != $kind ]]; then
        print -r -- "$name: entry is $found, expected $kind"; bad=1
      fi
      note=$(brewfile_note $file $name)
      # idiom: $fields[3,-1] is every element from the third to the last.
      for phrase in $fields[3,-1]; do
        # idiom: (L) lowercases. The phrase is not a pattern here: with
        # GLOB_SUBST off, a substituted value matches literally.
        if [[ ${(L)note} != *${(L)phrase}* ]]; then
          print -r -- "$name: note lacks '$phrase'"; bad=1
        fi
      done
    done
    note=$(brewfile_header $file)
    for phrase in $HEADER; do
      if [[ ${(L)note} != *${(L)phrase}* ]]; then
        print -r -- "header: lacks '$phrase'"; bad=1
      fi
    done
    return $bad
  }

  # variant <name> <edit>...: copies the real Brewfile into the throwaway
  # tree, then applies each edit. An edit is a zsh pattern; every line
  # matching it is removed. Prints the copy's path.
  variant() {
    emulate -L zsh
    local out=$TREE/$1 pattern
    shift
    mkdir -p $TREE
    local -a lines=( "${(@f)$(<$BREWFILE)}" )
    for pattern in "$@"; do
      # idiom: ${array:#pattern} drops every element matching the pattern.
      # ${~pattern} makes the value of $pattern act as a pattern.
      lines=( "${(@)lines:#${~pattern}}" )
    done
    print -rl -- $lines > $out
    print -r -- $out
  }

  Describe 'the inventory table'
    It 'has the 9 formulae and 11 casks of PRD §8.1 (FR-6.1, CR-29)'
      count() { print -r -- ${#${(M)INVENTORY:#brew\|*}} ${#${(M)INVENTORY:#cask\|*}} }
      When call count
      The output should equal '9 11'
    End
  End

  Describe 'the real Brewfile'
    It 'has every §8.1 entry, every note and the header (FR-6.1, FR-13.1)'
      When call brewfile_problems "$BREWFILE"
      The output should equal ''
      The status should be success
    End
  End

  Describe 'the gate catches what it must'
    It 'a missing entry'
      When call brewfile_problems "$(variant no-entry 'cask "rectangle"')"
      The output should equal 'rectangle: no cask entry'
      The status should be failure
    End

    It 'a missing note'
      When call brewfile_problems "$(variant no-note '*grant Rectangle*' '# Security.')"
      The output should equal "rectangle: note lacks 'Accessibility'"
      The status should be failure
    End

    It 'one phrase missing from a note with several'
      When call brewfile_problems "$(variant no-license '*then enter its license.')"
      The output should equal "bartender: note lacks 'license'"
      The status should be failure
    End

    It 'a note cut off from its entry by a blank line'
      blank_above_rectangle() {
        mkdir -p $TREE
        print -rl -- '# Grant Accessibility.' '' 'cask "rectangle"' > $TREE/blank
        brewfile_note $TREE/blank rectangle
      }
      When call blank_above_rectangle
      The output should equal ''
    End

    It 'a note that sits above a different entry'
      wrong_entry() {
        mkdir -p $TREE
        print -rl -- '# Grant Accessibility.' 'cask "bartender"' 'cask "rectangle"' > $TREE/wrong
        brewfile_note $TREE/wrong rectangle
      }
      When call wrong_entry
      The output should equal ''
    End

    It 'an entry of the wrong kind'
      wrong_kind() {
        local file=$(variant wrong-kind)
        local -a lines=( "${(@f)$(<$file)}" )
        # idiom: ${array/pattern/repl} replaces in every element.
        print -rl -- "${(@)lines/#cask \"ghostty\"/brew \"ghostty\"}" > $file
        brewfile_problems $file
      }
      When call wrong_kind
      The output should equal 'ghostty: entry is brew, expected cask'
      The status should be failure
    End

    It 'the iCloud reminder missing from the header'
      When call brewfile_problems "$(variant no-icloud '*Sign in to iCloud*')"
      The output should equal "header: lacks 'Sign in to iCloud'"
      The status should be failure
    End

    It 'the quit note missing from the header'
      When call brewfile_problems "$(variant no-quit '*quits a running app*' '*then reopens it.')"
      The output should equal "header: lacks 'quits a running app'"
      The status should be failure
    End

    It 'accepts an extra package (NFR-4)'
      extra() {
        local file=$(variant extra)
        print -r -- 'brew "jq"' >> $file
        brewfile_problems $file
      }
      When call extra
      The output should equal ''
      The status should be success
    End
  End
End