# Fixture tests for the shell startup files (FR-6.3, FR-7.3, FR-8.1, FR-8.6,
# FR-9.5, A5, PRD §8.3; sprint 6 issue 2; issue 73 decisions 3 to 5; issue
# 81 decision 1). The files are data, so these tests read the real files.
# They check presence and order only: a line added later passes, so each
# file stays open to extension.
#
# .zshrc is also run, in zsh -f, with mise, starship, zoxide and antidote
# replaced by stand-ins that print what they were asked. That shows the
# file runs without an error and calls the tools in order. .zprofile is
# only read: it names Homebrew and ssh-add by their full paths, which no
# test may replace.

Describe 'shell startup files'
  HOME_DIR="$SHELLSPEC_PROJECT_ROOT/home"
  ZPROFILE="$HOME_DIR/.zprofile"
  ZSHRC="$HOME_DIR/.zshrc"
  PLUGINS="$HOME_DIR/.zsh_plugins.txt"
  TREE="$SHELLSPEC_TMPBASE/shell_startup"

  # The two lines .zprofile needs (FR-6.3, FR-9.5, CR-31).
  BREW_LINE='eval "$(/opt/homebrew/bin/brew shellenv zsh)"'
  KEYCHAIN_LINE='[[ -S ${SSH_AUTH_SOCK:-} ]] && /usr/bin/ssh-add --apple-load-keychain -q'
  # The lines .zshrc needs, in the order they must run (FR-7.3, FR-8.1).
  typeset -ga ZSHRC_LINES=(
    'eval "$(mise activate zsh)"'
    'source "$HOMEBREW_PREFIX/opt/antidote/share/antidote/antidote.zsh"'
    'antidote load'
    'eval "$(starship init zsh)"'
    'eval "$(zoxide init zsh)"'
  )

  # header_of <file>
  # Prints the comment lines at the top of the file, up to the first line
  # that is not a comment.
  header_of() {
    emulate -L zsh
    local line
    # idiom: "${(@f)$(<file)}" is the file split into lines. (f) splits on
    # newlines; @ inside double quotes keeps empty lines as elements.
    for line in "${(@f)$(<$1)}"; do
      [[ $line == '#'* ]] || return 0
      print -r -- $line
    done
  }

  # active_lines <file>
  # Prints every line that is neither blank nor a comment, without its
  # leading spaces.
  active_lines() {
    emulate -L zsh; setopt EXTENDED_GLOB
    local line
    for line in "${(@f)$(<$1)}"; do
      # idiom: ${var##[[:space:]]#} removes the longest run of spaces at the
      # start. # means "zero or more" here, which needs EXTENDED_GLOB.
      line=${line##[[:space:]]#}
      [[ -z $line || $line == '#'* ]] && continue
      print -r -- $line
    done
  }

  # header_problems <file> <tool>
  # One line per problem with the header (FR-8.6). The tool is looked for
  # in the first line only, because the link may contain its name anyway.
  # Phrases match regardless of case.
  header_problems() {
    emulate -L zsh
    local header=$(header_of $1)
    if [[ -z $header ]]; then
      print -r -- 'header: missing'
      return
    fi
    # idiom: (L) lowercases. ${header%%$'\n'*} is the first line: the
    # longest match of a newline and everything after it is removed.
    [[ ${(L)${header%%$'\n'*}} == *${(L)2}* ]] ||
      print -r -- "header: first line does not name $2"
    [[ $header == *https://* ]] || print -r -- 'header: has no https:// link'
  }

  # The three checks below print one line per problem, nothing for a
  # complete file, and return 1 if they printed anything.

  zprofile_problems() {
    emulate -L zsh
    local -a active=( "${(@f)$(active_lines $1)}" )
    local out=$(header_problems $1 zsh)
    # idiom: ${array[(Ie)value]} is the index of the element exactly equal
    # to value, or 0 when there is none.
    (( ${active[(Ie)$BREW_LINE]} )) || out+=${out:+$'\n'}'brew shellenv: not evaluated'
    (( ${active[(Ie)$KEYCHAIN_LINE]} )) || out+=${out:+$'\n'}'Keychain SSH keys: not loaded'
    [[ -n $out ]] && print -r -- $out && return 1
    return 0
  }

  zshrc_problems() {
    emulate -L zsh
    local -a active=( "${(@f)$(active_lines $1)}" )
    local -a out=( "${(@f)$(header_problems $1 zsh)}" )
    local line
    local -i at previous=0
    for line in $ZSHRC_LINES; do
      # idiom: (i) gives the index of the first exact match, or one more
      # than the length when there is none. (e) makes the match exact.
      at=${active[(ie)$line]}
      if (( at > $#active )); then
        out+=( "missing: $line" )
      elif (( at < previous )); then
        out+=( "out of order: $line" )
      else
        previous=$at
      fi
    done
    # Homebrew is set up in .zprofile, before mise is activated.
    # idiom: ${(M)array:#pattern} keeps only the elements the pattern
    # matches.
    (( ${#${(M)active:#*brew shellenv*}} )) &&
      out+=( 'brew shellenv: belongs in .zprofile, which runs before mise' )
    # idiom: ${array:#} drops the empty elements.
    out=( ${out:#} )
    (( $#out )) && print -rl -- $out && return 1
    return 0
  }

  plugins_problems() {
    emulate -L zsh; setopt EXTENDED_GLOB
    local -a out=( "${(@f)$(header_problems $1 antidote)}" )
    local line
    for line in "${(@f)$(active_lines $1)}"; do
      [[ -n $line ]] && out+=( "active plugin: $line" )
    done
    # An example is a comment holding one owner/repo and nothing else.
    # idiom: ## means "one or more" of what comes before it.
    # The matches go into an array first: inside (( )), quotes in a pattern
    # are taken as literal characters.
    local -a lines=( "${(@f)$(<$1)}" )
    local -a examples=( ${(M)lines:#'# '[^[:space:]/]##/[^[:space:]/]##} )
    (( $#examples )) || out+=( 'no commented example plugin' )
    out=( ${out:#} )
    (( $#out )) && print -rl -- $out && return 1
    return 0
  }

  # variant <name> <file> <pattern> <replacement>
  # Copies the file into the throwaway tree and replaces every line the zsh
  # pattern matches. An empty replacement removes the line; a replacement
  # with newlines becomes several lines. Prints the copy's path.
  variant() {
    emulate -L zsh
    local out=$TREE/$1 file=$2 pattern=$3 replacement=$4 line
    local -a lines=( "${(@f)$(<$file)}" ) result=()
    for line in $lines; do
      # idiom: ${~var} makes the value of var act as a pattern.
      if [[ $line == ${~pattern} ]]; then
        [[ -n $replacement ]] && result+=( "${(@f)replacement}" )
      else
        result+=( "$line" )
      fi
    done
    mkdir -p $TREE
    print -rl -- $result > $out
    print -r -- $out
  }

  # run_zshrc <file>
  # Sources the file in a new zsh -f. Each tool is a function that prints
  # what it was asked, and antidote.zsh is a stand-in under a fake Homebrew
  # prefix, so nothing real runs.
  run_zshrc() {
    local antidote=$TREE/prefix/opt/antidote/share/antidote
    mkdir -p $antidote
    print -r -- 'antidote() { print -r -- "antidote $*" }' > $antidote/antidote.zsh
    HOMEBREW_PREFIX=$TREE/prefix /bin/zsh -f -c '
mise()     { print -r -- "print -r -- mise $*" }
starship() { print -r -- "print -r -- starship $*" }
zoxide()   { print -r -- "print -r -- zoxide $*" }
source $1' run-zshrc $1
  }

  Describe 'the real files'
    It '.zprofile puts Homebrew on PATH and loads the Keychain SSH keys, under its header (FR-6.3, FR-8.6, FR-9.5)'
      When call zprofile_problems "$ZPROFILE"
      The output should equal ''
      The status should be success
    End

    It '.zshrc has every required line, in order, under its header (FR-7.3, FR-8.1, FR-8.6)'
      When call zshrc_problems "$ZSHRC"
      The output should equal ''
      The status should be success
    End

    It '.zsh_plugins.txt holds commented examples only, under its header (§8.3, FR-8.6)'
      When call plugins_problems "$PLUGINS"
      The output should equal ''
      The status should be success
    End

    It '.zshrc runs without an error and calls the tools in order'
      When call run_zshrc "$ZSHRC"
      The status should be success
      The line 1 of stdout should equal 'mise activate zsh'
      The line 2 of stdout should equal 'antidote load'
      The line 3 of stdout should equal 'starship init zsh'
      The line 4 of stdout should equal 'zoxide init zsh'
      The lines of stdout should equal 4
      The stderr should equal ''
    End
  End

  Describe 'the gate catches what it must'
    It 'a header without a link (FR-8.6)'
      When call zprofile_problems "$(variant no-link $ZPROFILE '*https://*' '')"
      The output should equal 'header: has no https:// link'
      The status should be failure
    End

    It 'a header that does not name its tool (FR-8.6)'
      When call plugins_problems "$(variant no-tool $PLUGINS '# antidote plugin list*' '# Plugin list.')"
      The output should equal 'header: first line does not name antidote'
      The status should be failure
    End

    It '.zprofile without the Keychain line (FR-9.5, CR-31)'
      When call zprofile_problems "$(variant no-keychain $ZPROFILE '*apple-load-keychain*' '')"
      The output should equal 'Keychain SSH keys: not loaded'
      The status should be failure
    End

    It '.zprofile without brew shellenv (FR-6.3)'
      When call zprofile_problems "$(variant no-brew $ZPROFILE 'eval *' '')"
      The output should equal 'brew shellenv: not evaluated'
      The status should be failure
    End

    It '.zshrc without zoxide (FR-8.1)'
      When call zshrc_problems "$(variant no-zoxide $ZSHRC '*zoxide init*' '')"
      The output should equal 'missing: eval "$(zoxide init zsh)"'
      The status should be failure
    End

    It '.zshrc with mise activated after starship'
      mise_late() {
        local file=$(variant mise-gone $ZSHRC '*mise activate*' '')
        mv $(variant mise-late $file '*starship init*' $'eval "$(starship init zsh)"\neval "$(mise activate zsh)"') $TREE/mise-late.zshrc
        zshrc_problems $TREE/mise-late.zshrc
      }
      When call mise_late
      The line 1 of output should equal 'out of order: source "$HOMEBREW_PREFIX/opt/antidote/share/antidote/antidote.zsh"'
      The status should be failure
    End

    It '.zshrc that runs brew shellenv itself'
      When call zshrc_problems "$(variant brew-in-rc $ZSHRC '*mise activate*' $'eval "$(/opt/homebrew/bin/brew shellenv zsh)"\neval "$(mise activate zsh)"')"
      The output should equal 'brew shellenv: belongs in .zprofile, which runs before mise'
      The status should be failure
    End

    It 'a plugin list with an active plugin (§8.3)'
      When call plugins_problems "$(variant active $PLUGINS '# zsh-users/zsh-completions' 'zsh-users/zsh-completions')"
      The output should equal 'active plugin: zsh-users/zsh-completions'
      The status should be failure
    End

    It 'a plugin list with no example left'
      When call plugins_problems "$(variant no-example $PLUGINS '# zsh-users/*' '')"
      The output should equal 'no commented example plugin'
      The status should be failure
    End

    It 'accepts a line added to .zshrc, so the file stays open to extension'
      When call zshrc_problems "$(variant extra $ZSHRC 'antidote load' $'antidote load\nalias ll=\"ls -l\"')"
      The output should equal ''
      The status should be success
    End
  End
End
