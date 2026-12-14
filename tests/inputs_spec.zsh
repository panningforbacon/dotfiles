# Fixture tests for modules/inputs.zsh (ADR-0010; FR-2.3, FR-3.1 to FR-3.5,
# FR-14.1, FR-16.1; CR-18, CR-24, CR-25).
# The parser, the writer, the hostname rule, the scutil reader and the
# validators are pure and are called directly. The stage runs against a
# temporary checkout that holds only .env.example and, per test, a .env.
# sudo and scutil are stand-ins in every test, so no test reads or renames
# the machine it runs on. Cases where an answer is typed run in a
# pseudo-terminal (zsh/zpty), where stdin is a terminal.

Describe 'modules/inputs.zsh'
  Include "$SHELLSPEC_PROJECT_ROOT/tests/support/sudo_stub.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/log.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/converge.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/sudo.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/prompt.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/modules/inputs.zsh"

  _log_now() { REPLY=10:41:02 }

  FIXTURES="$SHELLSPEC_PROJECT_ROOT/tests/fixtures/env"
  SCUTIL_FIXTURES="$SHELLSPEC_PROJECT_ROOT/tests/fixtures/scutil"
  TREE="$SHELLSPEC_TMPBASE/inputs-checkout"
  WORK="$SHELLSPEC_TMPBASE/inputs-names"

  # The stand-in for scutil. Each name is a file in names/, holding the
  # name; a missing file is a name that is not set. Every call is recorded.
  # --set writes the name, unless the file `stuck` exists: then the command
  # succeeds without the effect. If the file `garbled` exists, --get prints
  # something no parser knows.
  write_scutil_stub() {
    mkdir -p $WORK/names
    print -r -- '#!/bin/zsh -f
dir=${0:A:h}
print -r -- "$*" >> $dir/scutil-calls
case $1 in
  (--get)
    if [[ -e $dir/garbled ]]; then
      print -r -- "SCDynamicStore: no connection"
      exit 3
    fi
    if [[ -e $dir/names/$2 ]]; then
      print -r -- "$(<$dir/names/$2)"
      exit 0
    fi
    print -u2 -r -- "$2: not set"
    exit 1
    ;;
  (--set)
    [[ -e $dir/stuck ]] || print -r -- "$3" > $dir/names/$2
    ;;
  (*)
    exit 64
    ;;
esac' > $WORK/scutil
    chmod +x $WORK/scutil
  }

  # mac_names <computer name> <local hostname> [<hostname>]
  # What the stand-in reports next. No hostname means not set.
  mac_names() {
    # idiom: (N) makes a pattern that matches nothing expand to nothing,
    # where zsh would otherwise stop with an error.
    rm -f $WORK/names/*(N)
    print -r -- "$1" > $WORK/names/ComputerName
    print -r -- "$2" > $WORK/names/LocalHostName
    (( # > 2 )) && print -r -- "$3" > $WORK/names/HostName
    return 0
  }
  mac_name() { [[ -e $WORK/names/$1 ]] && print -r -- "$(<$WORK/names/$1)" || print -r -- 'not set' }

  # set_calls: how many times scutil --set was called.
  set_calls() {
    local text=''
    [[ -e $WORK/scutil-calls ]] && text=$(<$WORK/scutil-calls)
    print -r -- ${#${(M)${(f)text}:#--set *}}
  }

  # Defaults describe a Mac whose three names already match all-set.env,
  # and a valid sudo ticket.
  setup() {
    unset NO_COLOR
    CHECK_MODE=0 LOG_MODULE=provision LOG_COUNTS=() INPUTS=()
    rm -rf $TREE $WORK
    mkdir -p $TREE $WORK
    cp $SHELLSPEC_PROJECT_ROOT/.env.example $TREE/.env.example
    DOTFILES_DIR=$TREE
    write_sudo_stub $WORK/sudo-stub
    : > $WORK/sudo-stub/ticket
    DOTFILES_SUDO=$WORK/sudo-stub/sudo
    write_scutil_stub
    DOTFILES_SCUTIL=$WORK/scutil
    mac_names BaconAir BaconAir BaconAir
  }
  BeforeEach 'setup'

  # parsed <fixture>: the parser's status and pairs, on one line.
  parsed() {
    local text=''
    [[ -n $1 ]] && text=$(<$FIXTURES/$1)
    _inputs_parse "$text"
    local rc=$? pair out=''
    local -i i
    for (( i = 1; i <= $#reply; i += 2 )); do
      out+="${out:+|}$reply[i]=[$reply[i+1]]"
    done
    print -r -- "rc=$rc $out${REPLY:+ error=$REPLY}"
  }

  Describe '_inputs_parse (pure)'
    It 'no file: no pairs'
      When call parsed ''
      The stdout should equal 'rc=0 '
    End

    It 'all keys set'
      When call parsed all-set.env
      The stdout should equal 'rc=0 COMPUTER_NAME=[BaconAir]|GIT_AUTHOR_NAME=[Bacon]|GIT_AUTHOR_EMAIL=[12345+bacon@users.noreply.github.com]'
    End

    It 'empty values, with and without quotes'
      When call parsed empty-values.env
      The stdout should equal 'rc=0 COMPUTER_NAME=[BaconAir]|GIT_AUTHOR_NAME=[]|GIT_AUTHOR_EMAIL=[]'
    End

    It 'quoted values lose matching outer quotes only'
      When call parsed quoted.env
      The stdout should equal "rc=0 COMPUTER_NAME=[Bacon Air]|GIT_AUTHOR_NAME=[Bacon]|GIT_AUTHOR_EMAIL=['12345+bacon@users.noreply.github.com\"]"
    End

    It 'a value with spaces and an apostrophe needs no escape'
      When call parsed apostrophe.env
      The stdout should equal "rc=0 COMPUTER_NAME=[Bacon's MacBook Air]|GIT_AUTHOR_NAME=[Bacon O'Brien]|GIT_AUTHOR_EMAIL=[12345+bacon@users.noreply.github.com]"
    End

    It 'skips comments and blank lines, splits at the first =, interprets nothing else'
      When call parsed comments.env
      The stdout should equal 'rc=0 COMPUTER_NAME=[BaconAir   ]|GIT_AUTHOR_NAME=[a=b=c]'
    End

    It 'returns an unknown key like any other; the stage decides'
      When call parsed unknown-key.env
      The stdout should equal 'rc=0 COMPUTER_NAME=[BaconAir]|EDITOR=[nvim]'
    End

    It 'a malformed line: returns 1 and names the line'
      When call parsed malformed.env
      The stdout should equal "rc=1  error=line 3 is not KEY=value (got 'GIT_AUTHOR_NAME 'Bacon'')"
    End

    It 'shell syntax is malformed too'
      When call parsed export.env
      The stdout should include 'error=line 2 is not KEY=value'
    End

    It 'a key set twice: returns 1 and names both lines'
      When call parsed duplicate.env
      The stdout should equal 'rc=1  error=line 3 sets COMPUTER_NAME again, after line 2'
    End

    It 'never runs a value'
      value='$(touch '"$TREE"'/ran)`touch '"$TREE"'/ran`'
      parse_value() { _inputs_parse "COMPUTER_NAME=$value"; print -r -- "$reply[2]" }
      When call parse_value
      The stdout should equal "$value"
      The path "$TREE/ran" should not be exist
    End
  End

  Describe '_inputs_render (pure)'
    # Newlines are shown as \n, so a trailing one is visible.
    rendered() { _inputs_render "$1" "$2" "$3"; print -r -- "${REPLY//$'\n'/\\n}" }

    It 'no file: one line, single-quoted, ending in a newline'
      When call rendered '' COMPUTER_NAME 'BaconAir'
      The stdout should equal "COMPUTER_NAME='BaconAir'\\n"
    End

    It 'replaces an empty value on its own line and keeps every other line'
      text=$'# keep me\nCOMPUTER_NAME=\n\n# and me\nGIT_AUTHOR_NAME=Bacon\n'
      When call rendered "$text" COMPUTER_NAME "Bacon's MacBook Air"
      The stdout should equal "# keep me\\nCOMPUTER_NAME='Bacon's MacBook Air'\\n\\n# and me\\nGIT_AUTHOR_NAME=Bacon\\n"
    End

    It 'appends a missing key without adding a blank line'
      When call rendered $'# head\nCOMPUTER_NAME=x\n' GIT_AUTHOR_NAME 'Bacon'
      The stdout should equal "# head\\nCOMPUTER_NAME=x\\nGIT_AUTHOR_NAME='Bacon'\\n"
    End

    It 'appends after a last line that has no newline'
      When call rendered 'COMPUTER_NAME=x' GIT_AUTHOR_NAME 'Bacon'
      The stdout should equal "COMPUTER_NAME=x\\nGIT_AUTHOR_NAME='Bacon'\\n"
    End

    It 'keeps a blank line at the end of the file'
      When call rendered $'COMPUTER_NAME=x\n\n' GIT_AUTHOR_NAME 'Bacon'
      The stdout should equal "COMPUTER_NAME=x\\n\\nGIT_AUTHOR_NAME='Bacon'\\n"
    End

    It 'does not touch a key whose name only starts the same'
      When call rendered $'GIT_AUTHOR_NAME_OLD=x\n' GIT_AUTHOR_NAME 'Bacon'
      The stdout should equal "GIT_AUTHOR_NAME_OLD=x\\nGIT_AUTHOR_NAME='Bacon'\\n"
    End

    Parameters:value "Bacon's MacBook Air" "'leading" "trailing'" 'a "b" c' 'x=y' '$HOME `id` *'
    It "round-trips [$1] through the parser"
      round_trip() { _inputs_render '' GIT_AUTHOR_NAME "$1"; _inputs_parse "$REPLY"; print -r -- "$reply[2]" }
      When call round_trip "$1"
      The stdout should equal "$1"
    End
  End

  Describe '_inputs_hostname (pure)'
    Parameters
      "Bacon's MacBook Air"  'Bacons-MacBook-Air'
      'BaconAir'             'BaconAir'
      ' -Mac mini- '         'Mac-mini'
      'Café Ünï 9'           'Caf-n-9'
      'a_b.c'                'abc'
      '!!!'                  ''
      '   '                  ''
      'Bacon’s MacBook Pro'  'Bacons-MacBook-Pro'
      'Mac  mini'            'Mac--mini'
    End
    It "derives [$2] from [$1]"
      When call _inputs_hostname "$1"
      The variable REPLY should equal "$2"
    End
  End

  Describe 'validators (pure)'
    Parameters
      _inputs_valid_computer_name "Bacon's MacBook Air"                  0
      _inputs_valid_computer_name '!!!'                                  1
      _inputs_valid_computer_name 'ü'                                    1
      _inputs_valid_email         '12345+bacon@users.noreply.github.com' 0
      _inputs_valid_email         'bacon@users.noreply.github.com'       0
      _inputs_valid_email         'bacon@gmail.com'                      1
      _inputs_valid_email         '@users.noreply.github.com'            1
      _inputs_valid_email         'a b@users.noreply.github.com'         1
      _inputs_valid_email         'a@users.noreply.github.com.evil.com'  1
      _inputs_valid_email         'a@usersXnoreplyXgithubXcom'           1
      _inputs_valid_any           'Bacon'                                0
      _inputs_valid_any           ' '                                    1
    End
    It "$1 [$2] returns $3"
      When call $1 "$2"
      The status should equal $3
    End
  End

  It 'a refusal names the problem in REPLY'
    When call _inputs_valid_email 'bacon@gmail.com'
    The status should equal 1
    The variable REPLY should equal 'not a GitHub no-reply address (ID+USERNAME@users.noreply.github.com)'
  End

  Describe '_inputs_name_state (pure)'
    state_of() {
      _inputs_name_state $1 "$2" $3
      print -r -- "rc=$? reply=[$REPLY]"
    }
    state_of_fixture() { state_of $1 "$(<$SCUTIL_FIXTURES/$2)" $3 }

    Describe 'reads the captured fixtures'
      Parameters
        0 get-ComputerName-captured-26.6.2.txt     ComputerName  "rc=0 reply=[Bacon’s MacBook Pro]"
        0 get-LocalHostName-captured-26.6.2.txt    LocalHostName 'rc=0 reply=[Bacons-MacBook-Pro]'
        1 get-HostName-not-set-captured-26.6.2.txt HostName      'rc=1 reply=[]'
        0 get-ComputerName-captured-27.2.1.txt     ComputerName  "rc=0 reply=[Bacon's MacBook Pro]"
        0 get-LocalHostName-captured-27.2.1.txt    LocalHostName 'rc=0 reply=[Bacons-MacBook-Pro]'
        0 get-HostName-captured-27.2.1.txt         HostName      'rc=0 reply=[Bacons-MacBook-Pro]'
      End
      It "reads $2 (exit $1)"
        When call state_of_fixture $1 $2 $3
        The stdout should equal "$4"
      End
    End

    Describe 'refuses anything else'
      Parameters
        0   ''                         HostName
        0   $'a\nb'                    HostName
        1   'LocalHostName: not set'   HostName
        1   'HostName: not set '       HostName
        2   'HostName: not set'        HostName
        127 'zsh: command not found'   HostName
      End
      It "refuses exit $1 with [$2]"
        When call state_of $1 "$2" $3
        The stdout should equal 'rc=2 reply=[]'
      End
    End
  End

  Describe 'mod_inputs_run without typing'
    use() { cp $FIXTURES/$1 $TREE/.env }
    # ShellSpec passes its own stdin through, which is the terminal when
    # scripts/check runs from one. ask would then wait for typing, so
    # stdin here is never a terminal.
    run_stage() { mod_inputs_run </dev/null }

    It 'all keys set: one OK line per key, no prompt, INPUTS loaded'
      use all-set.env
      When call run_stage
      The status should equal 0
      The line 2 of stdout should equal "10:41:02  OK       [inputs]                     COMPUTER_NAME: already set to 'BaconAir' — skipping"
      The line 3 of stdout should equal "10:41:02  OK       [inputs]                     GIT_AUTHOR_NAME: already set to 'Bacon' — skipping"
      The line 4 of stdout should equal "10:41:02  OK       [inputs]                     GIT_AUTHOR_EMAIL: already set to '12345+bacon@users.noreply.github.com' — skipping"
      The lines of stdout should equal 8
      The stdout should not include 'ACTION'
      The value "$INPUTS[GIT_AUTHOR_EMAIL]" should equal '12345+bacon@users.noreply.github.com'
    End

    It 'INPUTS is not exported: a child process sees none of the values'
      use all-set.env
      child_env() { run_stage >/dev/null; env }
      When call child_env
      The stdout should not include 'GIT_AUTHOR'
      The stdout should not include 'BaconAir'
    End

    It 'check mode: one DIFF per missing or empty key, no prompt, .env untouched'
      use empty-values.env
      CHECK_MODE=1
      When call run_stage
      The status should equal 0
      The line 2 of stdout should include 'OK       [inputs]                     COMPUTER_NAME'
      The line 3 of stdout should equal '10:41:02  DIFF     [inputs]                     GIT_AUTHOR_NAME: empty in .env — would change'
      The line 4 of stdout should equal '10:41:02  DIFF     [inputs]                     GIT_AUTHOR_EMAIL: empty in .env — would change'
      The stdout should not include 'ACTION'
      The contents of file "$TREE/.env" should equal "$(<$FIXTURES/empty-values.env)"
    End

    It 'check mode with no .env: three DIFF lines, and no .env is created'
      CHECK_MODE=1
      When call run_stage
      The status should equal 0
      The stdout should include 'COMPUTER_NAME: missing from .env — would change'
      The stdout should include 'GIT_AUTHOR_NAME: missing from .env — would change'
      The stdout should include 'GIT_AUTHOR_EMAIL: missing from .env — would change'
      The path "$TREE/.env" should not be exist
    End

    It 'no terminal and keys missing: one ACTION naming them and the file, returns 2'
      use empty-values.env
      When call run_stage
      The status should equal 2
      The line 2 of stdout should equal "10:41:02  ACTION   [inputs]                     add GIT_AUTHOR_NAME, GIT_AUTHOR_EMAIL to $TREE/.env, then re-run."
      The lines of stdout should equal 3
      The contents of file "$TREE/.env" should equal "$(<$FIXTURES/empty-values.env)"
    End

    It 'an unknown key: one WARN naming it, and the run continues'
      use unknown-key.env
      CHECK_MODE=1
      When call run_stage
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  WARN     [inputs]                     EDITOR: not a known key, ignored — the known keys are in .env.example'
      The stdout should include 'GIT_AUTHOR_NAME: missing from .env — would change'
      The value "${+INPUTS[EDITOR]}" should equal 0
    End

    It 'a malformed line: one FAIL naming it, returns 1, asks nothing'
      use malformed.env
      When call run_stage
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [inputs]                     .env: line 3 is not KEY=value (got 'GIT_AUTHOR_NAME 'Bacon'') — fix it in $TREE/.env, then re-run"
      The stdout should not include 'ACTION'
    End

    It 'a value in .env that its validator refuses: one FAIL, returns 1, .env untouched'
      print -r -- $'COMPUTER_NAME=BaconAir\nGIT_AUTHOR_NAME=Bacon\nGIT_AUTHOR_EMAIL=bacon@gmail.com' > $TREE/.env
      When call run_stage
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [inputs]                     GIT_AUTHOR_EMAIL: 'bacon@gmail.com' is not a GitHub no-reply address (ID+USERNAME@users.noreply.github.com) — fix it in $TREE/.env, then re-run"
      The stdout should not include 'ACTION'
      The contents of file "$TREE/.env" should equal $'COMPUTER_NAME=BaconAir\nGIT_AUTHOR_NAME=Bacon\nGIT_AUTHOR_EMAIL=bacon@gmail.com'
    End

    It 'a missing .env.example: one FAIL, returns 1'
      rm $TREE/.env.example
      When call run_stage
      The status should equal 1
      The stderr should include '.env.example: '
      The stderr should include 'is missing — restore it with git checkout -- .env.example, then re-run'
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
    End

    Describe 'mod_inputs_run names the Mac (FR-3.3, FR-3.4)'
      It 'every name matches: three OK lines, scutil --set never called (FR-14.1)'
        use all-set.env
        When call run_stage
        The status should equal 0
        The line 5 of stdout should equal "10:41:02  OK       [inputs]                     Computer name: already set to 'BaconAir' — skipping"
        The line 6 of stdout should equal "10:41:02  OK       [inputs]                     Local hostname: already set to 'BaconAir' — skipping"
        The line 7 of stdout should equal "10:41:02  OK       [inputs]                     Hostname: already set to 'BaconAir' — skipping"
        The line 8 of stdout should equal '10:41:02  ■        [inputs]                     finish — 0 changed · 6 ok · 0 failed'
        The value "$(set_calls)" should equal 0
        The path "$WORK/sudo-stub/calls" should not be exist
      End

      It 'the captured Mac: a curly apostrophe differs, the hostname is unset (CR-18)'
        print -r -- $'COMPUTER_NAME=\'Bacon\'s MacBook Pro\'\nGIT_AUTHOR_NAME=Bacon\nGIT_AUTHOR_EMAIL=12345+bacon@users.noreply.github.com' > $TREE/.env
        mac_names 'Bacon’s MacBook Pro' 'Bacons-MacBook-Pro'
        When call run_stage
        The status should equal 0
        The line 5 of stdout should equal "10:41:02  CHANGED  [inputs]                     Computer name: set to 'Bacon's MacBook Pro' — verified"
        The line 6 of stdout should equal "10:41:02  OK       [inputs]                     Local hostname: already set to 'Bacons-MacBook-Pro' — skipping"
        The line 7 of stdout should equal "10:41:02  CHANGED  [inputs]                     Hostname: set to 'Bacons-MacBook-Pro' — verified"
        The value "$(mac_name ComputerName)" should equal "Bacon's MacBook Pro"
        The value "$(mac_name HostName)" should equal 'Bacons-MacBook-Pro'
      End

      It 'writes through sudo -n with the existing ticket, and never asks (FR-2.3)'
        use all-set.env
        mac_names Old Old
        When call run_stage
        The status should equal 0
        The stdout should not include 'ACTION'
        The line 1 of contents of file "$WORK/sudo-stub/calls" should equal "-n $WORK/scutil --set ComputerName BaconAir"
        The line 2 of contents of file "$WORK/sudo-stub/calls" should equal "-n $WORK/scutil --set LocalHostName BaconAir"
        The line 3 of contents of file "$WORK/sudo-stub/calls" should equal "-n $WORK/scutil --set HostName BaconAir"
        The lines of contents of file "$WORK/sudo-stub/calls" should equal 3
      End

      It 'no ticket: one FAIL with sudo'"'"'s message, no prompt, nothing renamed'
        use all-set.env
        mac_names Old Old Old
        rm $WORK/sudo-stub/ticket
        When call run_stage
        The status should equal 1
        The stdout should not include 'ACTION'
        The line 1 of stderr should equal '10:41:02  FAIL     [inputs]                     Computer name: sudo: a password is required — re-run; if it fails again, shorten or simplify COMPUTER_NAME in .env'
        The lines of stderr should equal 3
        The value "$(mac_name ComputerName)" should equal 'Old'
      End

      It 'a command that succeeds without the effect: FAIL with expected and found, never CHANGED'
        use all-set.env
        mac_names BaconAir BaconAir
        : > $WORK/stuck
        When call run_stage
        The status should equal 1
        The stdout should not include 'CHANGED'
        The stderr should equal "10:41:02  FAIL     [inputs]                     Hostname: expected set to 'BaconAir', found not set — re-run; if it fails again, shorten or simplify COMPUTER_NAME in .env"
      End

      It 'output nobody recognizes: one FAIL quoting it per name, scutil --set never called'
        use all-set.env
        : > $WORK/garbled
        When call run_stage
        The status should equal 1
        The line 1 of stderr should equal "10:41:02  FAIL     [inputs]                     Computer name: could not read the name (got 'SCDynamicStore: no connection') — run $WORK/scutil --get ComputerName and check what it prints"
        The lines of stderr should equal 3
        The line 5 of stdout should equal '10:41:02  ■        [inputs]                     finish — 0 changed · 3 ok · 3 failed'
        The value "$(set_calls)" should equal 0
      End

      It 'check mode: one DIFF per name that differs, only --get called, no sudo (FR-16.1)'
        use all-set.env
        mac_names 'Bacon’s MacBook Pro' 'BaconAir'
        CHECK_MODE=1
        When call run_stage
        The status should equal 0
        The line 5 of stdout should equal "10:41:02  DIFF     [inputs]                     Computer name: set to 'Bacon’s MacBook Pro' — would change"
        The line 6 of stdout should equal "10:41:02  OK       [inputs]                     Local hostname: already set to 'BaconAir' — skipping"
        The line 7 of stdout should equal '10:41:02  DIFF     [inputs]                     Hostname: not set — would change'
        The value "$(set_calls)" should equal 0
        The path "$WORK/sudo-stub/calls" should not be exist
      End

      It 'check mode without COMPUTER_NAME: one NOTE per name, scutil never called'
        CHECK_MODE=1
        When call run_stage
        The status should equal 0
        The line 5 of stdout should equal '10:41:02  NOTE     [inputs]                     Computer name: checked once COMPUTER_NAME is set in .env'
        The line 6 of stdout should equal '10:41:02  NOTE     [inputs]                     Local hostname: checked once COMPUTER_NAME is set in .env'
        The line 7 of stdout should equal '10:41:02  NOTE     [inputs]                     Hostname: checked once COMPUTER_NAME is set in .env'
        The path "$WORK/scutil-calls" should not be exist
      End

      It 'editing COMPUTER_NAME renames the Mac, and the next run changes nothing (FR-3.4, M3)'
        rename_twice() {
          use all-set.env
          run_stage >/dev/null
          _inputs_render "$(<$TREE/.env)" COMPUTER_NAME 'Mac  mini'
          print -rn -- "$REPLY" > $TREE/.env
          run_stage
          run_stage
        }
        When call rename_twice
        The status should equal 0
        The line 5 of stdout should equal "10:41:02  CHANGED  [inputs]                     Computer name: set to 'Mac  mini' — verified"
        The line 6 of stdout should equal "10:41:02  CHANGED  [inputs]                     Local hostname: set to 'Mac--mini' — verified"
        The line 7 of stdout should equal "10:41:02  CHANGED  [inputs]                     Hostname: set to 'Mac--mini' — verified"
        The line 16 of stdout should equal '10:41:02  ■        [inputs]                     finish — 0 changed · 6 ok · 0 failed'
      End

    End
  End

  Describe 'writing one key (the converge steps)'
    It 'a failed write leaves .env as it was and no temporary file'
      cp $FIXTURES/empty-values.env $TREE/.env
      # A directory in the temporary file's place makes the write fail.
      mkdir $TREE/.env.tmp
      INPUTS=( COMPUTER_NAME BaconAir GIT_AUTHOR_NAME '' GIT_AUTHOR_EMAIL '' )
      When call converge GIT_AUTHOR_NAME "'Bacon' in .env" 'fix it' \
        _inputs_key_check _inputs_key_write _inputs_key_verify GIT_AUTHOR_NAME Bacon $TREE/.env
      The status should equal 1
      The stderr should include 'FAIL     [provision]                  GIT_AUTHOR_NAME:'
      The contents of file "$TREE/.env" should equal "$(<$FIXTURES/empty-values.env)"
    End

    It 'refuses to write an empty answer'
      When call converge GIT_AUTHOR_NAME "'' in .env" 'fix it' \
        _inputs_key_check _inputs_key_write _inputs_key_verify GIT_AUTHOR_NAME '' $TREE/.env
      The status should equal 1
      The stderr should include 'no answer was collected for GIT_AUTHOR_NAME — fix it'
      The path "$TREE/.env" should not be exist
    End
  End

  # pty_run <answer>...
  # Runs the stage in a new zsh inside a pseudo-terminal, against $TREE.
  # Each answer is typed once the line asking for it has appeared: an
  # ACTION for the first question of each key, a WARN after a refusal.
  # Prints the stage's log lines and an rc line, leaving out the terminal's
  # echo of what was typed.
  pty_run() {
    emulate -L zsh; setopt EXTENDED_GLOB
    zmodload zsh/zpty zsh/zselect
    local root=$SHELLSPEC_PROJECT_ROOT out='' chunk answer
    local -i i asked=0
    local inner="source ${(q)root}/lib/log.zsh; source ${(q)root}/lib/converge.zsh
source ${(q)root}/lib/prompt.zsh; source ${(q)root}/modules/inputs.zsh
_log_now() { REPLY=10:41:02 }; DOTFILES_DIR=${(q)TREE}; CHECK_MODE=0
DOTFILES_SUDO=${(q)DOTFILES_SUDO}; DOTFILES_SCUTIL=${(q)DOTFILES_SCUTIL}
mod_inputs_run; print -r -- rc=\$?"
    zpty inpty "NO_COLOR=1 /bin/zsh -f -c ${(qq)inner}"
    for answer in "$@"; do
      (( asked++ ))
      # Wait for the line that asks, at most 5 s.
      for (( i = 0; i < 50; i++ )); do
        while zpty -r -t inpty chunk; do out+=$chunk; done
        (( ${#${(M)${(f)out}:#*(ACTION|WARN)*}} >= asked )) && break
        zselect -t 10
      done
      zpty -w -n inpty "$answer"$'\n'
    done
    # Read until the rc line appears, at most 10 s.
    for (( i = 0; i < 100; i++ )); do
      while zpty -r -t inpty chunk; do out+=$chunk; done
      [[ $out == *rc=<->* ]] && break
      zselect -t 10
    done
    zpty -d inpty
    local -a lines=( ${(f)out//$'\r'/} )
    print -rl -- ${(M)lines:#(*\[inputs\]*|rc=*)}
  }

  Describe 'mod_inputs_run at a terminal'
    EMAIL='12345+bacon@users.noreply.github.com'

    It 'no .env: asks for every key in .env.example order, then writes and verifies each'
      When call pty_run "Bacon's MacBook Air" 'Bacon' "$EMAIL"
      The line 1 of stdout should equal '10:41:02  ▶        [inputs]                     start'
      The line 2 of stdout should equal "10:41:02  ACTION   [inputs]                     COMPUTER_NAME: type a name for this Mac, such as Bacon's MacBook Air, then press Enter."
      The line 3 of stdout should equal '10:41:02  ACTION   [inputs]                     GIT_AUTHOR_NAME: type your name as it should appear on git commits, then press Enter.'
      The line 4 of stdout should equal '10:41:02  ACTION   [inputs]                     GIT_AUTHOR_EMAIL: type your GitHub no-reply address, ID+USERNAME@users.noreply.github.com, then press Enter.'
      The line 5 of stdout should equal '10:41:02  CHANGED  [inputs]                     COMPUTER_NAME: written to .env — verified'
      The line 6 of stdout should equal '10:41:02  CHANGED  [inputs]                     GIT_AUTHOR_NAME: written to .env — verified'
      The line 7 of stdout should equal '10:41:02  CHANGED  [inputs]                     GIT_AUTHOR_EMAIL: written to .env — verified'
      The line 8 of stdout should equal "10:41:02  CHANGED  [inputs]                     Computer name: set to 'Bacon's MacBook Air' — verified"
      The line 9 of stdout should equal "10:41:02  CHANGED  [inputs]                     Local hostname: set to 'Bacons-MacBook-Air' — verified"
      The line 10 of stdout should equal "10:41:02  CHANGED  [inputs]                     Hostname: set to 'Bacons-MacBook-Air' — verified"
      The line 11 of stdout should equal '10:41:02  ■        [inputs]                     finish — 6 changed · 0 ok · 0 failed'
      The line 12 of stdout should equal 'rc=0'
      The contents of file "$TREE/.env" should equal $'COMPUTER_NAME=\'Bacon\'s MacBook Air\'\nGIT_AUTHOR_NAME=\'Bacon\'\nGIT_AUTHOR_EMAIL=\''"$EMAIL"\'
      The path "$TREE/.env.tmp" should not be exist
    End

    It 'empty values: asks only for those, keeps every other line, replaces in place'
      cp $FIXTURES/empty-values.env $TREE/.env
      When call pty_run 'Bacon' "$EMAIL"
      The line 2 of stdout should include 'ACTION   [inputs]                     GIT_AUTHOR_NAME:'
      The line 3 of stdout should include 'ACTION   [inputs]                     GIT_AUTHOR_EMAIL:'
      The line 4 of stdout should equal "10:41:02  OK       [inputs]                     COMPUTER_NAME: already set to 'BaconAir' — skipping"
      The line 5 of stdout should include 'CHANGED  [inputs]                     GIT_AUTHOR_NAME'
      The line 6 of stdout should include 'CHANGED  [inputs]                     GIT_AUTHOR_EMAIL'
      The contents of file "$TREE/.env" should equal $'# Constructed fixture: every key present, two of them empty.\nCOMPUTER_NAME=BaconAir\nGIT_AUTHOR_NAME=\'Bacon\'\nGIT_AUTHOR_EMAIL=\''"$EMAIL"\'
    End

    It 'refuses a computer name with no hostname characters, then asks again'
      print -r -- $'GIT_AUTHOR_NAME=Bacon\nGIT_AUTHOR_EMAIL='"$EMAIL" > $TREE/.env
      When call pty_run '!!!' 'BaconAir'
      The line 3 of stdout should equal '10:41:02  WARN     [inputs]                     COMPUTER_NAME: a name with no letters or digits, so no hostname can be made from it — type it again'
      The line 4 of stdout should include 'CHANGED  [inputs]                     COMPUTER_NAME'
      The stdout should include 'rc=0'
    End

    It 'refuses an email that is not a no-reply address, then asks again'
      print -r -- $'COMPUTER_NAME=BaconAir\nGIT_AUTHOR_NAME=Bacon' > $TREE/.env
      When call pty_run 'bacon@gmail.com' "$EMAIL"
      The line 3 of stdout should equal '10:41:02  WARN     [inputs]                     GIT_AUTHOR_EMAIL: not a GitHub no-reply address (ID+USERNAME@users.noreply.github.com) — type it again'
      The line 6 of stdout should include 'CHANGED  [inputs]                     GIT_AUTHOR_EMAIL'
      The contents of file "$TREE/.env" should equal $'COMPUTER_NAME=BaconAir\nGIT_AUTHOR_NAME=Bacon\nGIT_AUTHOR_EMAIL=\''"$EMAIL"\'
    End

    It 'the second run asks nothing and changes nothing (M3)'
      second_run() {
        pty_run "Bacon's MacBook Air" 'Bacon' "$EMAIL" >/dev/null
        cp $TREE/.env $TREE/.env.first
        pty_run
        cmp -s $TREE/.env $TREE/.env.first && print -r -- unchanged
      }
      When call second_run
      The stdout should not include 'ACTION'
      The stdout should include 'finish — 0 changed · 6 ok · 0 failed'
      The stdout should include 'rc=0'
      The line 10 of stdout should equal 'unchanged'
      The value "$(set_calls)" should equal 3
    End
  End

  Describe 'conventions'
    It 'uses the -f shebang (DEC-18)'
      The line 1 of contents of file "$SHELLSPEC_PROJECT_ROOT/modules/inputs.zsh" should equal '#!/bin/zsh -f'
    End

  It 'reads the real scutil by default'
    default_scutil() { /bin/zsh -f -c "unset DOTFILES_SCUTIL; source ${(q)SHELLSPEC_PROJECT_ROOT}/modules/inputs.zsh; print -r -- \$DOTFILES_SCUTIL" }
    When call default_scutil
    The stdout should equal '/usr/sbin/scutil'
  End

    It '.gitignore lists .env and the temporary file (FR-3.1)'
      The contents of file "$SHELLSPEC_PROJECT_ROOT/.gitignore" should include $'\n.env\n'
      The contents of file "$SHELLSPEC_PROJECT_ROOT/.gitignore" should include $'\n.env.tmp\n'
    End
  End
End
