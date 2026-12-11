# Fixture tests for modules/defaults.zsh (FR-10.1, FR-10.4, FR-14, FR-16.1,
# CR-18, ADR-0006). The manifest parser reads the small manifests in
# tests/fixtures/defaults-conf/.
# The real lib/log.zsh and lib/converge.zsh are loaded and the stage runs
# against a temporary HOME, so real folders are created and read back without
# touching the machine. Only the clock is stubbed.

Describe 'modules/defaults.zsh'
  Include "$SHELLSPEC_PROJECT_ROOT/lib/log.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/converge.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/modules/defaults.zsh"

  _log_now() { REPLY=10:41:02 }

  FAKE_HOME="$SHELLSPEC_TMPBASE/home"
  SHOTS="$FAKE_HOME/Desktop/Screenshots"

  setup() {
    unset NO_COLOR CHECK_MODE
    LOG_MODULE=provision; LOG_COUNTS=()
    rm -rf $FAKE_HOME
    mkdir -p $FAKE_HOME/Desktop
    HOME=$FAKE_HOME
  }
  BeforeEach 'setup'

  kind_of_shots() {
    if   [[ -L $SHOTS ]]; then print link
    elif [[ -d $SHOTS ]]; then print folder
    elif [[ -f $SHOTS ]]; then print file
    else                       print missing
    fi
  }

  Describe 'the screenshot folder (FR-10.4)'
    It 'missing: creates it and prints one CHANGED line (CR-18)'
      When call mod_defaults_run
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ▶        [defaults]        start'
      The line 2 of stdout should equal '10:41:02  CHANGED  [defaults]        Screenshots folder: created — verified'
      The line 3 of stdout should equal '10:41:02  ■        [defaults]        finish — 1 changed · 0 ok · 0 failed'
      The lines of stdout should equal 3
      The stderr should equal ''
      The value "$(kind_of_shots)" should equal folder
    End

    It 'existing: prints one OK line (FR-14.1)'
      mkdir $SHOTS
      When call mod_defaults_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  OK       [defaults]        Screenshots folder: already present — skipping'
      The line 3 of stdout should equal '10:41:02  ■        [defaults]        finish — 0 changed · 1 ok · 0 failed'
      The lines of stdout should equal 3
      The stderr should equal ''
    End

    It 'a second consecutive run changes nothing (M3)'
      run_twice() { mod_defaults_run > /dev/null; mod_defaults_run }
      When call run_twice
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  OK       [defaults]        Screenshots folder: already present — skipping'
      The line 3 of stdout should equal '10:41:02  ■        [defaults]        finish — 0 changed · 1 ok · 0 failed'
    End

    It 'a regular file at the path: FAIL names the path and the remedy; the file is untouched (FR-14.2, FR-15.1)'
      print -r -- 'keep me' > $SHOTS
      When call mod_defaults_run
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [defaults]        Screenshots folder: found something that is not a folder, left untouched — move aside whatever is at ~/Desktop/Screenshots, then re-run'
      The line 2 of stdout should equal '10:41:02  ■        [defaults]        finish — 0 changed · 0 ok · 1 failed'
      The lines of stdout should equal 2
      The value "$(kind_of_shots)" should equal file
      The contents of file "$SHOTS" should equal 'keep me'
    End

    It 'a symlink to a folder counts as present and stays a symlink (FR-14.2)'
      mkdir $FAKE_HOME/elsewhere
      ln -s $FAKE_HOME/elsewhere $SHOTS
      When call mod_defaults_run
      The status should equal 0
      The line 2 of stdout should end with 'Screenshots folder: already present — skipping'
      The value "$(kind_of_shots)" should equal link
    End

    It 'a dangling symlink is not a folder: FAIL, and the link is untouched'
      ln -s $FAKE_HOME/nowhere $SHOTS
      When call mod_defaults_run
      The status should equal 1
      The stderr should include 'found something that is not a folder, left untouched'
      The stdout should include '0 changed · 0 ok · 1 failed'
      The value "$(kind_of_shots)" should equal link
    End

    It "a failing mkdir: its own error becomes the one FAIL line, never raw stderr (FR-15.4)"
      # A file where ~/Desktop should be makes mkdir fail on every system.
      rmdir $FAKE_HOME/Desktop; : > $FAKE_HOME/Desktop
      When call mod_defaults_run
      The status should equal 1
      The lines of stderr should equal 1
      The stderr should start with '10:41:02  FAIL     [defaults]        Screenshots folder: mkdir'
      The stderr should end with '— move aside whatever is at ~/Desktop/Screenshots, then re-run'
      The stdout should include '0 changed · 0 ok · 1 failed'
    End
  End

  Describe 'in check mode (FR-16.1)'
    It 'missing: prints one DIFF line and creates nothing'
      CHECK_MODE=1
      When call mod_defaults_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  DIFF     [defaults]        Screenshots folder: missing — would change'
      The lines of stdout should equal 3
      The stderr should equal ''
      The value "$(kind_of_shots)" should equal missing
      The value "${LOG_COUNTS[defaults:would_change]}" should equal 1
    End

    It 'existing: prints OK, exactly as in a normal run'
      CHECK_MODE=1
      mkdir $SHOTS
      When call mod_defaults_run
      The status should equal 0
      The line 2 of stdout should end with 'Screenshots folder: already present — skipping'
    End

    # Known gap, accepted for issue 7: check has no "blocked" outcome, so an
    # obstruction reads as DIFF although a real run would FAIL. The follow-up
    # ADR changes this expectation.
    It 'a file at the path: reports DIFF and leaves the file untouched'
      CHECK_MODE=1
      print -r -- 'keep me' > $SHOTS
      When call mod_defaults_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  DIFF     [defaults]        Screenshots folder: not a folder — would change'
      The contents of file "$SHOTS" should equal 'keep me'
    End
  End

  CONF="$SHELLSPEC_PROJECT_ROOT/tests/fixtures/defaults-conf"

  # parsed <fixture>: the parser's verdict on one fixture. Line 1 is the
  # status and any error; each further line is one setting row, its eight
  # fields joined by |.
  parsed() {
    _defaults_parse "$(<$CONF/$1)" /Users/bacon
    local rc=$? i
    print -r -- "rc=$rc${REPLY:+ $REPLY}"
    for (( i = 1; i <= $#reply; i += 8 )); do
      print -r -- "${(j:|:)reply[i,i+7]}"
    done
  }

  Describe '_defaults_parse (pure; ADR-0006, DEC-22, DEC-23, DEC-25)'
    It 'reads the ADR example: headers group the lines below them'
      When call parsed adr-example.conf
      The line 1 of output should equal 'rc=0'
      The line 2 of output should equal '1|trackpad|tap-to-click|0|com.apple.AppleMultitouchTrackpad|Clicking|bool|true'
      The line 3 of output should equal '1|trackpad|tap-to-click|0|com.apple.driver.AppleBluetoothMultitouch.trackpad|Clicking|bool|true'
      The line 4 of output should equal '1|trackpad|tap-to-click|0|NSGlobalDomain|com.apple.mouse.tapBehavior|int|1'
      The line 5 of output should equal '2|trackpad|three-finger drag|1|com.apple.AppleMultitouchTrackpad|TrackpadThreeFingerDrag|bool|true'
      The line 6 of output should equal '3|screenshots|save location|0|com.apple.screencapture|location|string|/Users/bacon/Desktop/Screenshots'
      The lines of output should equal 6
    End

    It 'skips notes and blank lines, indented ones too'
      When call parsed comments.conf
      The line 1 of output should equal 'rc=0'
      The line 2 of output should equal '1|dock|auto-hide|0|com.apple.dock|autohide|bool|true'
      The line 3 of output should equal '1|dock|auto-hide|0|com.apple.dock|show-recents|bool|false'
      The lines of output should equal 3
    End

    It 'a file of notes only: no rows, no error'
      When call parsed notes-only.conf
      The output should equal 'rc=0'
    End

    It 'no text at all: no rows, no error'
      When call _defaults_parse '' /Users/bacon
      The status should be success
      The variable REPLY should equal ''
    End

    It 'reads [logout] at the end as a flag and removes it from the label'
      When call parsed logout.conf
      The line 1 of output should equal 'rc=0'
      The line 2 of output should equal '1|trackpad|three-finger drag|1|com.apple.AppleMultitouchTrackpad|TrackpadThreeFingerDrag|bool|true'
      The line 3 of output should equal '2|dock|[logout] in the middle stays in the label|0|com.apple.dock|autohide|bool|true'
    End

    It 'splits like the shell, so quotes work, and expands nothing'
      When call parsed quoting.conf
      The line 1 of output should equal 'rc=0'
      The line 2 of output should equal '1|finder|quoting|0|com.apple.finder|Key With Spaces|string|single quoted'
      The line 3 of output should equal '1|finder|quoting|0|com.apple.finder|Escaped|string|say "hi"'
      The line 4 of output should equal "1|finder|quoting|0|com.apple.finder|Joined|string|it's"
      The line 5 of output should equal '1|finder|quoting|0|com.apple.finder|Empty|string|'
      The line 6 of output should equal '1|finder|quoting|0|com.apple.finder|Dollar|string|$HOME/not-expanded'
      The line 7 of output should equal '1|finder|quoting|0|com.apple.finder|Glob|string|*'
    End

    It 'expands ~ and ~/ at the start of a value, quoted or not, and nothing else'
      When call parsed tilde.conf
      The line 1 of output should equal 'rc=0'
      The line 2 of output should equal '1|screenshots|tilde|0|com.apple.screencapture|a|string|/Users/bacon'
      The line 3 of output should equal '1|screenshots|tilde|0|com.apple.screencapture|b|string|/Users/bacon/Desktop'
      The line 4 of output should equal '1|screenshots|tilde|0|com.apple.screencapture|c|string|/Users/bacon/Desktop/Screenshots'
      The line 5 of output should equal '1|screenshots|tilde|0|com.apple.screencapture|d|string|~user/x'
      The line 6 of output should equal '1|screenshots|tilde|0|com.apple.screencapture|e|string|a~b'
      The line 7 of output should equal '1|screenshots|tilde|0|com.apple.screencapture|f|string|~x'
    End

    It 'takes the home folder from its argument, not from HOME'
      home_from_argument() { HOME=/elsewhere; parsed tilde.conf }
      When call home_from_argument
      The line 2 of output should end with '|/Users/bacon'
    End

    It 'accepts every type with a value of the right form'
      When call parsed types.conf
      The line 1 of output should equal 'rc=0'
      The line 2 of output should end with '|a|bool|false'
      The line 3 of output should end with '|b|int|-1'
      The line 4 of output should end with '|c|float|0'
      The line 5 of output should end with '|d|float|0.25'
      The line 6 of output should end with '|e|float|-1.5'
      The line 7 of output should end with '|f|string|scale'
    End

    It 'never runs a value'
      RAN="$SHELLSPEC_TMPBASE/ran"
      rm -f $RAN
      value='$(touch '"$RAN"')`touch '"$RAN"'`'
      parse_value() { _defaults_parse "# dock: x"$'\n'"a b -string '$value'" /Users/bacon; print -r -- "$reply[8]" }
      When call parse_value
      The output should equal "$value"
      The path "$RAN" should not be exist
    End

    Describe 'refuses the whole file at the first mistake, naming the line'
      Parameters
        free-comment.conf          "line 4: not a header, which reads # <area>: <intent>; a note starts with ## (got '# a free comment with one hash')"
        bad-area.conf              "line 2: the area 'Menu bar' may hold only lowercase letters, digits and hyphens (got '# Menu bar: clock shows seconds')"
        unknown-flag.conf          "line 2: unknown flag [Logout]; the only flag is [logout] (got '# trackpad: three-finger drag [Logout]')"
        no-label.conf              "line 2: the header has no intent label (got '# dock: [logout]')"
        setting-before-header.conf "line 2: a setting line comes before the first header (got 'com.apple.dock autohide -bool true')"
        empty-header.conf          "line 2: the header has no setting lines (got '# dock: auto-hide')"
        empty-header-last.conf     "line 4: the header has no setting lines (got '# dock: auto-hide')"
        unknown-type.conf          "line 3: unknown type '-boolean'; use -bool, -int, -float or -string (got 'com.apple.dock autohide -boolean true')"
        three-fields.conf          "line 3: expected 4 fields, <domain> <key> -<type> <value>, found 3 (got 'com.apple.dock autohide true')"
        five-fields.conf           "line 3: expected 4 fields, <domain> <key> -<type> <value>, found 5 (got 'com.apple.finder FXPreferredViewStyle -string list view')"
        trailing-comment.conf      "line 3: expected 4 fields, <domain> <key> -<type> <value>, found 7 (got 'com.apple.dock autohide -bool true # hide it')"
        bool-maybe.conf            "line 3: 'maybe' is not a -bool value; use true or false (got 'com.apple.dock autohide -bool maybe')"
        int-fraction.conf          "line 3: '4.5' is not an -int value; use digits, such as 48 or -1 (got 'com.apple.dock tilesize -int 4.5')"
        float-no-digit.conf        "line 3: '.25' is not a -float value; use digits with an optional decimal part, such as 0 or 0.25 (got 'com.apple.dock autohide-time-modifier -float .25')"
        unclosed-quote.conf        "line 3: a quote or bracket is not closed (got 'com.apple.screencapture location -string \"~/Desktop/Screenshots')"
      End

      It "$1"
        When call parsed $1
        The output should equal "rc=1 $2"
      End
    End
  End

  Describe '_defaults_load_manifest'
    It 'a valid file: rows in reply, and nothing printed'
      loaded() { _defaults_load_manifest $CONF/adr-example.conf macos/defaults.conf && print -r -- "$#reply ${reply[-1]}" }
      When call loaded
      The status should be success
      The output should equal "40 $FAKE_HOME/Desktop/Screenshots"
      The stderr should equal ''
    End

    It 'a mistake: one FAIL naming the file, the line and the line number; reply is empty'
      LOG_MODULE=defaults
      failed_load() { _defaults_load_manifest $CONF/bool-maybe.conf macos/defaults.conf; local rc=$?; print -r -- "rc=$rc rows=$#reply" }
      When call failed_load
      The output should equal 'rc=1 rows=0'
      The stderr should equal "10:41:02  FAIL     [defaults]        macos/defaults.conf: line 3: 'maybe' is not a -bool value; use true or false (got 'com.apple.dock autohide -bool maybe') — fix that line, then re-run"
      The value "${LOG_COUNTS[defaults:failed]}" should equal 1
    End

    It 'a missing file: one FAIL with the restore command'
      LOG_MODULE=defaults
      When call _defaults_load_manifest $CONF/no-such.conf macos/defaults.conf
      The status should equal 1
      The stdout should equal ''
      The stderr should equal '10:41:02  FAIL     [defaults]        macos/defaults.conf: missing — restore it with git checkout -- macos/defaults.conf, then re-run'
    End

    It 'a folder in its place: one FAIL that it cannot be read'
      LOG_MODULE=defaults
      When call _defaults_load_manifest $CONF macos/defaults.conf
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [defaults]        macos/defaults.conf: cannot be read — check it with ls -l macos/defaults.conf, then re-run'
    End

    is_root() { (( EUID == 0 )) }
    It 'an unreadable file: the same FAIL'
      Skip if 'root can read any file' is_root
      LOG_MODULE=defaults
      UNREADABLE="$SHELLSPEC_TMPBASE/unreadable.conf"
      cp $CONF/adr-example.conf $UNREADABLE
      chmod a-r $UNREADABLE
      When call _defaults_load_manifest $UNREADABLE macos/defaults.conf
      The status should equal 1
      The stderr should end with 'cannot be read — check it with ls -l macos/defaults.conf, then re-run'
    End
  End

  Describe 'conventions'
    It 'uses the -f shebang (DEC-18)'
      The line 1 of contents of file "$SHELLSPEC_PROJECT_ROOT/modules/defaults.zsh" should equal '#!/bin/zsh -f'
    End

    It 'never passes a manifest line to eval (DEC-25)'
      # Code lines only: comments may describe what the code never does.
      evals() { grep -v -E '^[[:space:]]*#' $SHELLSPEC_PROJECT_ROOT/modules/defaults.zsh | grep -E '(^|[^_[:alnum:]])eval([^_[:alnum:]]|$)' }
      When call evals
      The stdout should equal ''
      The status should be failure
    End
  End
End