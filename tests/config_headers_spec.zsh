# Fixture tests for the headers of the config files in PRD §8.3 (FR-8.5,
# FR-8.6, NFR-4, PRD §8.3; sprint 6 issue 3; issue 74 decisions 1 and 3;
# issue 83).
# The files are data, so these tests read the real files. Every file in the
# table must exist, name its tool in the first line of its header, and link
# to a web page. A file whose §8.3 row requires no content must hold its
# header and nothing else.
#
# Only the files in the table are checked. A file the stakeholder adds under
# home/ later needs no row and no header.

Describe 'config file headers'
  HOME_DIR="$SHELLSPEC_PROJECT_ROOT/home"
  TREE="$SHELLSPEC_TMPBASE/config_headers"

  # One row per §8.3 file: the path under home/, the tool its header names,
  # the file's comment marker, and "header" when the file holds its header
  # alone. Fields are separated by |.
  typeset -ga CONFIG_FILES=(
    '.zshrc|zsh|#|'
    '.zprofile|zsh|#|'
    '.zsh_plugins.txt|antidote|#|'
    '.config/starship.toml|starship|#|header'
    '.config/ghostty/config.ghostty|Ghostty|#|header'
    '.config/nvim/init.lua|Neovim|--|header'
    '.config/mise/config.toml|mise|#|'
    '.config/uv/uv.toml|uv|#|'
    '.config/git/config|git|#|'
  )

  # header_lines <file> <marker>
  # Prints the comment lines at the top of the file, up to the first line
  # that does not start with <marker>.
  header_lines() {
    emulate -L zsh
    local line
    # idiom: "${(@f)$(<file)}" is the file split into lines. (f) splits on
    # newlines; @ inside double quotes keeps empty lines as elements.
    for line in "${(@f)$(<$1)}"; do
      # idiom: the quoted part of a pattern matches literally, so "$2"*
      # means "starts with the marker", whatever characters it holds.
      [[ $line == "$2"* ]] || return 0
      print -r -- $line
    done
  }

  # body_lines <file> <marker>
  # Prints every line that is neither blank nor a comment, without its
  # leading spaces.
  body_lines() {
    emulate -L zsh; setopt EXTENDED_GLOB
    local line
    for line in "${(@f)$(<$1)}"; do
      # idiom: ${var##[[:space:]]#} removes the longest run of spaces at the
      # start. # means "zero or more" here, which needs EXTENDED_GLOB.
      line=${line##[[:space:]]#}
      [[ -z $line || $line == "$2"* ]] && continue
      print -r -- $line
    done
  }

  # file_problems <file> <tool> <marker> <kind>
  # One line per problem with one file. Returns 1 if it printed anything.
  # Phrases match regardless of case.
  file_problems() {
    emulate -L zsh
    local file=$1 tool=$2 marker=$3 kind=$4 header line
    local -a out=()
    if [[ ! -f $file ]]; then
      print -r -- 'missing'
      return 1
    fi
    header=$(header_lines $file $marker)
    if [[ -z $header ]]; then
      out+=( "header: missing, or not in $marker comments" )
    else
      # idiom: (L) lowercases. ${header%%$'\n'*} is the first line: the
      # longest match of a newline and everything after it is removed.
      [[ ${(L)${header%%$'\n'*}} == *"${(L)tool}"* ]] ||
        out+=( "header: first line does not name $tool" )
      [[ $header == *https://* ]] || out+=( 'header: has no https:// link' )
    fi
    if [[ $kind == header ]]; then
      for line in "${(@f)$(body_lines $file $marker)}"; do
        [[ -n $line ]] && out+=( "not header only: $line" )
      done
    fi
    (( $#out )) && print -rl -- $out && return 1
    return 0
  }

  # table_problems <home>
  # Checks every row of the table against the files under <home>. Prints
  # "<path>: <problem>" once per problem, and returns 1 if it printed
  # anything.
  table_problems() {
    emulate -L zsh
    local home=$1 row problem
    local -a field out=()
    for row in $CONFIG_FILES; do
      # idiom: (s:|:) splits on |. With @ inside double quotes the empty
      # last field stays an element, so field[4] always exists.
      field=( "${(@s:|:)row}" )
      for problem in "${(@f)$(file_problems $home/$field[1] $field[2] $field[3] "$field[4]")}"; do
        [[ -n $problem ]] && out+=( "$field[1]: $problem" )
      done
    done
    (( $#out )) && print -rl -- $out && return 1
    return 0
  }

  # copy_home
  # Copies the real home/ into the throwaway tree. Prints the copy's path.
  copy_home() {
    rm -rf $TREE
    mkdir -p $TREE
    cp -R $HOME_DIR $TREE/home
    print -r -- $TREE/home
  }

  Describe 'the real files'
    It 'every §8.3 file has its header, and the header-only files nothing else (FR-8.6)'
      When call table_problems "$HOME_DIR"
      The output should equal ''
      The status should be success
    End
  End

  Describe 'the gate catches what it must'
    It 'a missing file (decision 3)'
      gone() {
        local home=$(copy_home)
        rm $home/.config/starship.toml
        table_problems $home
      }
      When call gone
      The output should equal '.config/starship.toml: missing'
      The status should be failure
    End

    It 'a header without a link (FR-8.6)'
      no_link() {
        local home=$(copy_home)
        print -r -- "# Ghostty terminal config." > $home/.config/ghostty/config.ghostty
        table_problems $home
      }
      When call no_link
      The output should equal '.config/ghostty/config.ghostty: header: has no https:// link'
      The status should be failure
    End

    It 'a header that does not name its tool on its first line (FR-8.6)'
      no_tool() {
        local home=$(copy_home)
        print -rl -- '# Prompt config.' '# starship: https://starship.rs/config/' \
          > $home/.config/starship.toml
        table_problems $home
      }
      When call no_tool
      The output should equal '.config/starship.toml: header: first line does not name starship'
      The status should be failure
    End

    It 'a Lua file commented with # has no header'
      hash_lua() {
        local home=$(copy_home)
        print -rl -- '# Neovim config.' '# https://neovim.io/doc/user/options/' \
          > $home/.config/nvim/init.lua
        table_problems $home
      }
      When call hash_lua
      The line 1 of output should equal '.config/nvim/init.lua: header: missing, or not in -- comments'
      The line 2 of output should equal '.config/nvim/init.lua: not header only: # Neovim config.'
      The status should be failure
    End

    It 'an empty file'
      empty() {
        local home=$(copy_home)
        : > $home/.zprofile
        table_problems $home
      }
      When call empty
      The output should equal '.zprofile: header: missing, or not in # comments'
      The status should be failure
    End

    It 'a setting in a header-only file (§8.3)'
      setting() {
        local home=$(copy_home)
        print -r -- 'vim.o.number = true' >> $home/.config/nvim/init.lua
        table_problems $home
      }
      When call setting
      The output should equal '.config/nvim/init.lua: not header only: vim.o.number = true'
      The status should be failure
    End

    It 'reports every file with a problem, not only the first'
      two() {
        local home=$(copy_home)
        rm $home/.zshrc $home/.config/uv/uv.toml
        table_problems $home
      }
      When call two
      The line 1 of output should equal '.zshrc: missing'
      The line 2 of output should equal '.config/uv/uv.toml: missing'
      The lines of output should equal 2
      The status should be failure
    End

    It 'accepts a setting added to a file that has required content'
      extra() {
        local home=$(copy_home)
        print -r -- 'quiet = true' >> $home/.config/uv/uv.toml
        table_problems $home
      }
      When call extra
      The output should equal ''
      The status should be success
    End

    It 'accepts a file added under home/ that is not in the table (NFR-4)'
      unlisted() {
        local home=$(copy_home)
        mkdir -p $home/.config/zsh
        print -r -- 'alias ll="ls -l"' > $home/.config/zsh/aliases.zsh
        table_problems $home
      }
      When call unlisted
      The output should equal ''
      The status should be success
    End
  End
End
