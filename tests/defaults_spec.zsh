# Fixture tests for modules/defaults.zsh (FR-10.1, FR-10.2, FR-10.3,
# FR-10.4, FR-14, FR-15.1, FR-16.1, CR-18, ADR-0006, ADR-0013, ADR-0014,
# ADR-0015; issue 94 decisions 1 to 3; issue 95 decisions 1 to 3; issue 116
# decisions 1 to 3; issue 114).
# The manifest parser reads the small manifests in
# tests/fixtures/defaults-conf/.
# The real lib/log.zsh and lib/converge.zsh are loaded and the stage runs
# against a temporary HOME and a temporary checkout, so real folders are
# created and read back without touching the machine. The clock, defaults,
# killall and pgrep are stand-ins, in every example, so no test ever stops
# the real Dock or Finder. The defaults stand-in keeps each key in two
# files, its type and its value. The read parsers are also tested against
# spike S-7's captures from macOS 27, listed in tests/fixtures/README.md.

Describe 'modules/defaults.zsh'
  Include "$SHELLSPEC_PROJECT_ROOT/lib/log.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/converge.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/modules/defaults.zsh"

  _log_now() { REPLY=10:41:02 }

  FAKE_HOME="$SHELLSPEC_TMPBASE/home"
  SHOTS="$FAKE_HOME/Desktop/Screenshots"
  WORK="$SHELLSPEC_TMPBASE/defaults"
  MANIFESTS="$SHELLSPEC_PROJECT_ROOT/tests/fixtures/defaults-conf"

  # The stand-in for defaults. It records every call in defaults-calls and
  # keeps each key under state/<domain>/<key>, as a .type file holding
  # the word read-type prints and a .value file holding what read prints.
  # A missing key answers as macOS 27 does: exit 1, nothing on stdout.
  # Control files change its answers: read-broken makes every read fail
  # with exit 2; write-fails makes every write fail with a message;
  # write-noop makes writes succeed without effect; write-as-integer stores
  # every write with the integer type. It uses builtins only, apart from
  # mkdir.
  write_defaults_stub() {
    print -r -- '#!/bin/zsh -f
dir=${0:A:h}
print -r -- "$*" >> $dir/defaults-calls
f=$dir/state/$2/$3
case $1 in
  (read|read-type)
    [[ -e $dir/read-broken ]] && { print -u2 -r -- "read broken"; exit 2 }
    if [[ ! -e $f.value ]]; then
      print -u2 -r -- "Error: Could not find key '"'"'$3'"'"' in domain '"'"'$2'"'"'."
      exit 1
    fi
    if [[ $1 == read ]]; then
      print -r -- "$(<$f.value)"
    else
      print -r -- "Type is $(<$f.type)"
    fi
    ;;
  (write)
    [[ -e $dir/write-fails ]] && { print -u2 -r -- "Could not write domain $2; exiting"; exit 1 }
    [[ -e $dir/write-noop ]] && exit 0
    value=$5
    case $4 in
      (-bool)   word=boolean; if [[ $value == true ]]; then value=1; else value=0; fi ;;
      (-int)    word=integer ;;
      (-float)  word=float ;;
      (-string) word=string ;;
      (*)       exit 64 ;;
    esac
    [[ -e $dir/write-as-integer ]] && word=integer
    mkdir -p $dir/state/$2
    print -r -- "$value" > $f.value
    print -r -- "$word" > $f.type
    ;;
  (*)
    exit 64
    ;;
esac' > $WORK/defaults
    chmod +x $WORK/defaults
  }

  # The stand-ins for killall and pgrep. They share pids/<process>, the ID
  # of this user's process: pgrep prints it, or exits 1 when the file is
  # missing. killall gives the process a new ID, 1000 higher, as launchd
  # does when it starts the process again. Both record every call, in
  # killall-calls and pgrep-calls. Control files change killall's answer:
  # killall-fails-<process> makes it fail with the message macOS prints;
  # old-stays leaves the old ID in place; none-returns removes the ID, so
  # no process comes back. They use builtins only, apart from rm.
  write_restart_stubs() {
    print -r -- '#!/bin/zsh -f
dir=${0:A:h}
print -r -- "$*" >> $dir/killall-calls
if [[ -e $dir/killall-fails-$1 ]]; then
  print -u2 -r -- "No matching processes belonging to you were found"
  exit 1
fi
[[ -e $dir/old-stays ]] && exit 0
if [[ -e $dir/none-returns ]]; then
  rm -f $dir/pids/$1
  exit 0
fi
print -r -- $(( $(<$dir/pids/$1) + 1000 )) > $dir/pids/$1' > $WORK/killall
    print -r -- '#!/bin/zsh -f
dir=${0:A:h}
print -r -- "$*" >> $dir/pgrep-calls
[[ -e $dir/pids/${@[-1]} ]] || exit 1
print -r -- "$(<$dir/pids/${@[-1]})"' > $WORK/pgrep
    chmod +x $WORK/killall $WORK/pgrep
    mkdir -p $WORK/pids
    print -r -- 411 > $WORK/pids/Dock
    print -r -- 412 > $WORK/pids/Finder
  }

  # killalls: the processes killall was asked to stop, one per line.
  killalls() { [[ -e $WORK/killall-calls ]] && print -r -- "$(<$WORK/killall-calls)" }

  # holds <domain> <key> <type word> <value>: what the Mac holds before the run.
  holds() {
    mkdir -p $WORK/state/$1
    print -r -- "$4" > $WORK/state/$1/$2.value
    print -r -- "$3" > $WORK/state/$1/$2.type
  }

  # state_of <domain> <key>: what the stand-in holds, as "<type word> <value>".
  state_of() {
    if [[ -e $WORK/state/$1/$2.value ]]; then
      print -r -- "$(<$WORK/state/$1/$2.type) $(<$WORK/state/$1/$2.value)"
    else
      print -r -- unset
    fi
  }

  # writes: the write calls the stand-in received, one per line.
  writes() { [[ -e $WORK/defaults-calls ]] && print -rl -- ${(M)${(f)"$(<$WORK/defaults-calls)"}:#write *} }

  # use <fixture>: the manifest the stage reads.
  use() { cp $MANIFESTS/$1 $WORK/checkout/macos/defaults.conf }

  # Every example starts from the manifest of notes only, so the screenshot
  # folder examples see exactly the lines they saw before the manifest was
  # read.
  setup() {
    unset NO_COLOR CHECK_MODE
    LOG_MODULE=provision; LOG_COUNTS=()
    # bin/provision declares it empty before any stage runs.
    DEFAULTS_LOGOUT=()
    rm -rf $FAKE_HOME $WORK
    mkdir -p $FAKE_HOME/Desktop $WORK/checkout/macos
    HOME=$FAKE_HOME
    write_defaults_stub
    use notes-only.conf
    DOTFILES_DIR=$WORK/checkout
    DOTFILES_DEFAULTS=$WORK/defaults
    write_restart_stubs
    DOTFILES_KILLALL=$WORK/killall
    DOTFILES_PGREP=$WORK/pgrep
    DOTFILES_RESTART_WAIT=10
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
      The line 1 of stdout should equal '10:41:02  ▶        [defaults]                   start'
      The line 2 of stdout should equal '10:41:02  CHANGED  [defaults]                   Screenshots folder: created — verified'
      The line 3 of stdout should equal '10:41:02  ■        [defaults]                   finish — 1 changed · 0 ok · 0 failed'
      The lines of stdout should equal 3
      The stderr should equal ''
      The value "$(kind_of_shots)" should equal folder
    End

    It 'existing: prints one OK line (FR-14.1)'
      mkdir $SHOTS
      When call mod_defaults_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  OK       [defaults]                   Screenshots folder: already present — skipping'
      The line 3 of stdout should equal '10:41:02  ■        [defaults]                   finish — 0 changed · 1 ok · 0 failed'
      The lines of stdout should equal 3
      The stderr should equal ''
    End

    It 'a second consecutive run changes nothing (M3)'
      run_twice() { mod_defaults_run > /dev/null; mod_defaults_run }
      When call run_twice
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  OK       [defaults]                   Screenshots folder: already present — skipping'
      The line 3 of stdout should equal '10:41:02  ■        [defaults]                   finish — 0 changed · 1 ok · 0 failed'
    End

    It 'a regular file at the path: FAIL names the path and the remedy; the file is untouched (FR-14.2, FR-15.1)'
      print -r -- 'keep me' > $SHOTS
      When call mod_defaults_run
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [defaults]                   Screenshots folder: found something that is not a folder, left untouched — move aside whatever is at ~/Desktop/Screenshots, then re-run'
      The line 2 of stdout should equal '10:41:02  ■        [defaults]                   finish — 0 changed · 0 ok · 1 failed'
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
      The stderr should start with '10:41:02  FAIL     [defaults]                   Screenshots folder: mkdir'
      The stderr should end with '— move aside whatever is at ~/Desktop/Screenshots, then re-run'
      The stdout should include '0 changed · 0 ok · 1 failed'
    End
  End

  Describe 'in check mode (FR-16.1)'
    It 'missing: prints one DIFF line and creates nothing'
      CHECK_MODE=1
      When call mod_defaults_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  DIFF     [defaults]                   Screenshots folder: missing — would change'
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
      The line 2 of stdout should equal '10:41:02  DIFF     [defaults]                   Screenshots folder: not a folder — would change'
      The contents of file "$SHOTS" should equal 'keep me'
    End
  End

  # engine.conf on a Mac that holds none of its keys. Labels are padded to
  # the area's longest label plus 4, values to its longest pair plus 4.
  DOCK_ICON='icon size ..........  (unset) → 48       verified'
  DOCK_RECENTS='hide recent apps ...  (unset) → false    verified'
  DOCK_DELAY='auto-hide delay ....  (unset) → 0        verified'
  READBACK='macOS kept another value: check the key and type in macos/defaults.conf, then re-run'

  Describe 'the settings intents (ADR-0013)'
    BeforeEach 'use engine.conf'

    It 'a first run: one block per area in file order, one compact line per intent, then the restarts and the stage finish'
      When call mod_defaults_run
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ▶        [defaults]                   start'
      The line 2 of stdout should equal '10:41:02  CHANGED  [defaults]                   Screenshots folder: created — verified'
      The line 3 of stdout should equal '10:41:02  ▶        [defaults.dock]              start'
      The line 4 of stdout should equal "10:41:02  CHANGED  [defaults.dock]              $DOCK_ICON"
      The line 5 of stdout should equal "10:41:02  CHANGED  [defaults.dock]              $DOCK_RECENTS"
      The line 6 of stdout should equal "10:41:02  CHANGED  [defaults.dock]              $DOCK_DELAY"
      The line 7 of stdout should equal '10:41:02  ■        [defaults.dock]              finish — 3 changed · 0 ok · 0 failed'
      The line 8 of stdout should equal '10:41:02  ▶        [defaults.finder]            start'
      The line 9 of stdout should equal '10:41:02  CHANGED  [defaults.finder]            list view default ...  (unset) → Nlsv    verified · needs logout'
      The line 10 of stdout should equal '10:41:02  ■        [defaults.finder]            finish — 1 changed · 0 ok · 0 failed'
      The line 11 of stdout should equal '10:41:02  ▶        [defaults.trackpad]          start'
      The line 12 of stdout should equal '10:41:02  CHANGED  [defaults.trackpad]          tap to click ...  (unset) → true    verified'
      The line 13 of stdout should equal '10:41:02  ■        [defaults.trackpad]          finish — 1 changed · 0 ok · 0 failed'
      The line 14 of stdout should equal '10:41:02  CHANGED  [defaults]                   Dock: restarted — verified'
      The line 15 of stdout should equal '10:41:02  CHANGED  [defaults]                   Finder: restarted — verified'
      The line 16 of stdout should equal '10:41:02  ■        [defaults]                   finish — 3 changed · 0 ok · 0 failed'
      The lines of stdout should equal 16
      The stderr should equal ''
    End

    It 'writes every key with its declared type, as the stand-in shows'
      run_and_show() {
        mod_defaults_run > /dev/null
        state_of com.apple.dock tilesize
        state_of com.apple.dock show-recents
        state_of com.apple.finder FXPreferredViewStyle
        state_of com.apple.dock autohide-delay
        state_of com.apple.AppleMultitouchTrackpad Clicking
        state_of NSGlobalDomain com.apple.mouse.tapBehavior
      }
      When call run_and_show
      The output should equal "integer 48
boolean 0
string Nlsv
float 0
boolean 1
integer 1"
    End

    It 'a second consecutive run: OK and no change on every line, and nothing written (FR-14.1, M3)'
      run_twice() { mod_defaults_run > /dev/null; : > $WORK/defaults-calls; mod_defaults_run }
      When call run_twice
      The status should equal 0
      The line 4 of stdout should equal '10:41:02  OK       [defaults.dock]              icon size ..........  48 → 48          no change'
      The line 5 of stdout should equal '10:41:02  OK       [defaults.dock]              hide recent apps ...  false → false    no change'
      The line 6 of stdout should equal '10:41:02  OK       [defaults.dock]              auto-hide delay ....  0 → 0            no change'
      The line 9 of stdout should equal '10:41:02  OK       [defaults.finder]            list view default ...  Nlsv → Nlsv    no change'
      The line 12 of stdout should equal '10:41:02  OK       [defaults.trackpad]          tap to click ...  true → true    no change'
      The line 14 of stdout should equal '10:41:02  ■        [defaults]                   finish — 0 changed · 1 ok · 0 failed'
      The value "$(writes)" should equal ''
    End

    It 'check mode: DIFF and would change; nothing is written (FR-16.1)'
      CHECK_MODE=1
      When call mod_defaults_run
      The status should equal 0
      The line 4 of stdout should equal '10:41:02  DIFF     [defaults.dock]              icon size ..........  (unset) → 48       would change'
      The line 9 of stdout should equal '10:41:02  DIFF     [defaults.finder]            list view default ...  (unset) → Nlsv    would change'
      The value "$(writes)" should equal ''
      The value "$(state_of com.apple.dock tilesize)" should equal unset
      The value "${LOG_COUNTS[defaults.dock:would_change]}" should equal 3
    End

    It 'compares by type: 0.0 equals a declared 0, and only the differing intent is written'
      holds com.apple.dock tilesize integer 48
      holds com.apple.dock show-recents boolean 0
      holds com.apple.dock autohide-delay float 0.0
      holds com.apple.finder FXPreferredViewStyle string icnv
      When call mod_defaults_run
      The line 4 of stdout should equal '10:41:02  OK       [defaults.dock]              icon size ..........  48 → 48          no change'
      The line 5 of stdout should equal '10:41:02  OK       [defaults.dock]              hide recent apps ...  false → false    no change'
      The line 6 of stdout should equal '10:41:02  OK       [defaults.dock]              auto-hide delay ....  0.0 → 0          no change'
      The line 9 of stdout should equal '10:41:02  CHANGED  [defaults.finder]            list view default ...  icnv → Nlsv    verified · needs logout'
      The value "$(writes | grep -c com.apple.dock)" should equal 0
    End

    It 'an intent with several keys shows the first that differs, and writes every key'
      holds com.apple.AppleMultitouchTrackpad Clicking boolean 1
      When call mod_defaults_run
      The line 12 of stdout should equal '10:41:02  CHANGED  [defaults.trackpad]          tap to click ...  (unset) → 1    verified'
      The value "$(writes | grep -c -E 'Clicking|tapBehavior')" should equal 2
    End

    It 'a write without effect: one FAIL with the read-back and the remedy; the stage goes on and returns 1 (FR-10.2)'
      : > $WORK/write-noop
      When call mod_defaults_run
      The status should equal 1
      The line 1 of stderr should equal "10:41:02  FAIL     [defaults.dock]              icon size ..........  (unset) → 48       read-back: (unset) — $READBACK"
      The lines of stderr should equal 5
      The line 4 of stdout should equal '10:41:02  ■        [defaults.dock]              finish — 0 changed · 0 ok · 3 failed'
      The line 8 of stdout should equal '10:41:02  ■        [defaults.trackpad]          finish — 0 changed · 0 ok · 1 failed'
      The line 9 of stdout should equal '10:41:02  ■        [defaults]                   finish — 1 changed · 0 ok · 0 failed'
      The lines of stdout should equal 9
    End

    It 'a read-back with the wrong type: FAIL shows the value and its type'
      : > $WORK/write-as-integer
      When call mod_defaults_run
      The status should equal 1
      The line 4 of stdout should equal "10:41:02  CHANGED  [defaults.dock]              $DOCK_ICON"
      The line 1 of stderr should equal "10:41:02  FAIL     [defaults.dock]              hide recent apps ...  (unset) → false    read-back: 0 (integer) — $READBACK"
    End

    It 'a failed write: FAIL quotes defaults and stops that intent at its first key'
      : > $WORK/write-fails
      When call mod_defaults_run
      The status should equal 1
      The line 1 of stderr should equal '10:41:02  FAIL     [defaults.dock]              icon size ..........  (unset) → 48       write failed: Could not write domain com.apple.dock; exiting — fix what defaults reported, then re-run'
      The stdout should include '[defaults.dock]              finish — 0 changed · 0 ok · 3 failed'
      The value "$(writes | grep -c -E 'Clicking|tapBehavior')" should equal 1
    End

    It 'a key that cannot be read shows (unreadable) and counts as different'
      CHECK_MODE=1
      : > $WORK/read-broken
      When call mod_defaults_run
      The status should equal 0
      The line 4 of stdout should equal '10:41:02  DIFF     [defaults.dock]              icon size ..........  (unreadable) → 48       would change'
    End

    It 'a mistake in the manifest: one FAIL, nothing written, no folder created, returns 1 (issue 94 decision 3)'
      use bool-maybe.conf
      When call mod_defaults_run
      The status should equal 1
      The line 1 of stdout should equal '10:41:02  ▶        [defaults]                   start'
      The line 2 of stdout should equal '10:41:02  ■        [defaults]                   finish — 0 changed · 0 ok · 1 failed'
      The lines of stdout should equal 2
      The stderr should start with '10:41:02  FAIL     [defaults]                   macos/defaults.conf: line 3:'
      The value "$(kind_of_shots)" should equal missing
      The path "$WORK/defaults-calls" should not be exist
    End

    It 'a missing manifest: one FAIL, and the stage stops'
      rm $WORK/checkout/macos/defaults.conf
      When call mod_defaults_run
      The status should equal 1
      The stdout should equal '10:41:02  ▶        [defaults]                   start
10:41:02  ■        [defaults]                   finish — 0 changed · 0 ok · 1 failed'
      The stderr should equal '10:41:02  FAIL     [defaults]                   macos/defaults.conf: missing — restore it with git checkout -- macos/defaults.conf, then re-run'
      The value "$(kind_of_shots)" should equal missing
    End
  End

  # The fix every warning names, after the key's domain and name.
  type_fix() { print -r -- "fix the type in macos/defaults.conf, or delete the key with defaults delete $1, then re-run" }

  Describe 'a key stored with another type (ADR-0015; issue 116 decisions 1 to 3)'
    BeforeEach 'use engine.conf'

    It 'one WARN line naming both types and the fix; the intent is not written; the others are'
      holds com.apple.dock show-recents integer 0
      When call mod_defaults_run
      The status should equal 0
      The line 5 of stdout should equal "10:41:02  WARN     [defaults.dock]              hide recent apps ...  0 (integer) → false    kept: stored as integer, declared bool — $(type_fix 'com.apple.dock show-recents')"
      The line 7 of stdout should equal '10:41:02  ■        [defaults.dock]              finish — 2 changed · 0 ok · 0 failed'
      The stderr should equal ''
      The value "$(state_of com.apple.dock show-recents)" should equal 'integer 0'
      The value "$(writes | grep -c show-recents)" should equal 0
      The value "$(writes | grep -c tilesize)" should equal 1
    End

    It 'the values line up with the area: the other lines are padded to the warned pair'
      holds com.apple.dock show-recents integer 0
      When call mod_defaults_run
      The line 4 of stdout should equal '10:41:02  CHANGED  [defaults.dock]              icon size ..........  (unset) → 48           verified'
      The line 6 of stdout should equal '10:41:02  CHANGED  [defaults.dock]              auto-hide delay ....  (unset) → 0            verified'
    End

    It 'check mode: the same WARN line, and it is not counted as would change (FR-16.1)'
      CHECK_MODE=1
      holds com.apple.dock show-recents integer 0
      When call mod_defaults_run
      The status should equal 0
      The line 5 of stdout should equal "10:41:02  WARN     [defaults.dock]              hide recent apps ...  0 (integer) → false    kept: stored as integer, declared bool — $(type_fix 'com.apple.dock show-recents')"
      The value "${LOG_COUNTS[defaults.dock:would_change]}" should equal 2
      The value "$(writes)" should equal ''
    End

    It 'a second run warns again and still writes nothing to that key'
      holds com.apple.dock show-recents integer 0
      run_twice() { mod_defaults_run > /dev/null; : > $WORK/defaults-calls; mod_defaults_run }
      When call run_twice
      The line 5 of stdout should start with '10:41:02  WARN     [defaults.dock]              hide recent apps ...  0 (integer) → false'
      The value "$(writes)" should equal ''
    End

    It 'an intent with several keys: the line shows the key of another type, and no key of the intent is written'
      holds NSGlobalDomain com.apple.mouse.tapBehavior string 1
      When call mod_defaults_run
      The status should equal 0
      The line 12 of stdout should equal "10:41:02  WARN     [defaults.trackpad]          tap to click ...  1 (string) → 1    kept: stored as string, declared int — $(type_fix 'NSGlobalDomain com.apple.mouse.tapBehavior')"
      The value "$(writes | grep -c -E 'Clicking|tapBehavior')" should equal 0
      The value "$(state_of com.apple.AppleMultitouchTrackpad Clicking)" should equal unset
    End

    It 'a type outside the four the manifest knows is another type too'
      holds com.apple.dock tilesize data 48
      When call mod_defaults_run
      The line 4 of stdout should include 'icon size ..........  48 (data) → 48'
      The line 4 of stdout should include 'kept: stored as data, declared int'
      The value "$(state_of com.apple.dock tilesize)" should equal 'data 48'
    End

    It 'a missing key still shows (unset) and is written'
      When call mod_defaults_run
      The line 5 of stdout should equal "10:41:02  CHANGED  [defaults.dock]              $DOCK_RECENTS"
      The value "$(state_of com.apple.dock show-recents)" should equal 'boolean 0'
    End

    It 'a type that cannot be parsed is unreadable, not another type: the key is written'
      holds com.apple.dock show-recents 'two words' 0
      When call mod_defaults_run
      The line 5 of stdout should equal '10:41:02  CHANGED  [defaults.dock]              hide recent apps ...  (unreadable) → false    verified'
      The value "$(state_of com.apple.dock show-recents)" should equal 'boolean 0'
    End

    It 'a key that cannot be read at all is no warning: the write and the read-back decide'
      : > $WORK/read-broken
      When call mod_defaults_run
      The status should equal 1
      The stdout should not include 'WARN'
      The lines of stderr should equal 5
      The line 1 of stderr should end with "read-back: (unreadable) — $READBACK"
      The value "$(writes | grep -c tilesize)" should equal 1
    End

    It 'a warned Dock intent restarts nothing'
      use restarts.conf
      holds com.apple.dock mru-spaces integer 0
      holds com.apple.finder ShowPathbar boolean 1
      holds com.apple.desktopservices DSDontWriteUSBStores boolean 1
      When call mod_defaults_run
      The status should equal 0
      The stdout should include "kept: stored as integer, declared bool — $(type_fix 'com.apple.dock mru-spaces')"
      The stdout should not include 'restarted'
      The path "$WORK/killall-calls" should not be exist
    End

    It 'a warned [logout] intent records no label'
      holds com.apple.finder FXPreferredViewStyle integer 1
      warned_labels() { mod_defaults_run > /dev/null 2>&1; print -r -- "[${(j:|:)DEFAULTS_LOGOUT}]" }
      When call warned_labels
      The output should equal '[]'
    End
  End

  RESTART_REMEDY='log out and back in, then re-run'

  Describe 'restarting the Dock and Finder (FR-10.3, ADR-0013; issue 95 decisions 1 to 3)'
    It 'Dock and Finder settings changed: each restarts once, the Dock first, after every area'
      use engine.conf
      When call mod_defaults_run
      The status should equal 0
      The line 13 of stdout should equal '10:41:02  ■        [defaults.trackpad]          finish — 1 changed · 0 ok · 0 failed'
      The line 14 of stdout should equal '10:41:02  CHANGED  [defaults]                   Dock: restarted — verified'
      The line 15 of stdout should equal '10:41:02  CHANGED  [defaults]                   Finder: restarted — verified'
      The value "$(killalls)" should equal $'Dock\nFinder'
      The value "$(<$WORK/pids/Dock)" should equal 1411
    End

    It 'a Spaces setting lives in the Dock'"'"'s domain: the Dock restarts, Finder does not'
      use restarts.conf
      holds com.apple.finder ShowPathbar boolean 1
      holds com.apple.desktopservices DSDontWriteUSBStores boolean 1
      When call mod_defaults_run
      The status should equal 0
      The stdout should include '[defaults.spaces]            don'"'"'t reorder spaces by use'
      The line 10 of stdout should equal '10:41:02  CHANGED  [defaults]                   Dock: restarted — verified'
      The line 11 of stdout should equal '10:41:02  ■        [defaults]                   finish — 2 changed · 0 ok · 0 failed'
      The lines of stdout should equal 11
      The value "$(killalls)" should equal Dock
    End

    It 'a Finder setting changed alone: Finder restarts, the Dock does not'
      use restarts.conf
      holds com.apple.dock mru-spaces boolean 0
      holds com.apple.desktopservices DSDontWriteUSBStores boolean 1
      When call mod_defaults_run
      The status should equal 0
      The line 10 of stdout should equal '10:41:02  CHANGED  [defaults]                   Finder: restarted — verified'
      The value "$(killalls)" should equal Finder
    End

    It 'a com.apple.desktopservices change restarts nothing, though its area is finder'
      use restarts.conf
      holds com.apple.dock mru-spaces boolean 0
      holds com.apple.finder ShowPathbar boolean 1
      When call mod_defaults_run
      The status should equal 0
      The stdout should include 'no .DS_Store on USB volumes ...  (unset) → true'
      The stdout should not include 'restarted'
      The line 10 of stdout should equal '10:41:02  ■        [defaults]                   finish — 1 changed · 0 ok · 0 failed'
      The path "$WORK/killall-calls" should not be exist
      The path "$WORK/pgrep-calls" should not be exist
    End

    It 'nothing changed: no restart and no line'
      use engine.conf
      run_twice() { mod_defaults_run > /dev/null; rm $WORK/killall-calls $WORK/pgrep-calls; mod_defaults_run }
      When call run_twice
      The status should equal 0
      The stdout should not include 'restarted'
      The line 14 of stdout should equal '10:41:02  ■        [defaults]                   finish — 0 changed · 1 ok · 0 failed'
      The path "$WORK/killall-calls" should not be exist
      The path "$WORK/pgrep-calls" should not be exist
    End

    It 'a Dock intent that failed is not a change: no restart'
      use engine.conf
      : > $WORK/write-noop
      When call mod_defaults_run
      The status should equal 1
      The lines of stderr should equal 5
      The stdout should not include 'restarted'
      The path "$WORK/killall-calls" should not be exist
    End

    It 'check mode: nothing restarts and no restart line is printed (FR-16.1)'
      use engine.conf
      CHECK_MODE=1
      When call mod_defaults_run
      The status should equal 0
      The stdout should not include 'Dock:'
      The stdout should not include 'Finder:'
      The line 14 of stdout should equal '10:41:02  ■        [defaults]                   finish — 0 changed · 0 ok · 0 failed'
      The path "$WORK/killall-calls" should not be exist
      The path "$WORK/pgrep-calls" should not be exist
    End

    It 'pgrep looks only at this user'"'"'s process with that exact name (decision 2)'
      use engine.conf
      When call mod_defaults_run
      The stdout should include 'Dock: restarted — verified'
      The line 1 of contents of file "$WORK/pgrep-calls" should equal "-x -U $UID Dock"
    End

    It 'a failed killall: one FAIL with its message and the remedy; Finder still restarts; returns 1'
      use engine.conf
      : > $WORK/killall-fails-Dock
      When call mod_defaults_run
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [defaults]                   Dock: No matching processes belonging to you were found — $RESTART_REMEDY"
      The line 14 of stdout should equal '10:41:02  CHANGED  [defaults]                   Finder: restarted — verified'
      The line 15 of stdout should equal '10:41:02  ■        [defaults]                   finish — 2 changed · 0 ok · 1 failed'
    End

    Describe 'no new process within the wait: one FAIL with the remedy (decision 3)'
      Parameters
        old-stays     'the old process keeps running'
        none-returns  'no process comes back'
      End

      It "$2"
        use engine.conf
        DOTFILES_RESTART_WAIT=1
        : > $WORK/$1
        When call mod_defaults_run
        The status should equal 1
        The line 1 of stderr should equal "10:41:02  FAIL     [defaults]                   Dock: expected running, found no new process — $RESTART_REMEDY"
        The lines of stderr should equal 2
        The line 14 of stdout should equal '10:41:02  ■        [defaults]                   finish — 1 changed · 0 ok · 2 failed'
        # One read before the restart, then one every half second for 1 s.
        The value "$(grep -c -x -- "-x -U $UID Dock" $WORK/pgrep-calls)" should equal 3
      End
    End
  End

  # engine.conf has one [logout] intent, finder's "list view default", and
  # changed intents without the flag in the dock and trackpad areas.
  Describe 'the labels recorded for the logout notices (FR-10.3, FR-16.1, ADR-0014)'
    BeforeEach 'use engine.conf'

    # recorded: runs the stage, then prints its status and the array, the
    # labels joined by |.
    recorded() {
      mod_defaults_run > /dev/null 2>&1
      print -r -- "rc=$? [${(j:|:)DEFAULTS_LOGOUT}]"
    }

    It 'a [logout] intent that printed CHANGED: its label, without the flag, and no other'
      When call recorded
      The output should equal 'rc=0 [list view default]'
    End

    It 'appends, so labels already recorded stay first'
      DEFAULTS_LOGOUT=( 'earlier label' )
      When call recorded
      The output should equal 'rc=0 [earlier label|list view default]'
    End

    It 'a second consecutive run: none (M3)'
      second_run() { mod_defaults_run > /dev/null; DEFAULTS_LOGOUT=(); recorded }
      When call second_run
      The output should equal 'rc=0 []'
    End

    It 'already as declared, so OK: none'
      holds com.apple.finder FXPreferredViewStyle string Nlsv
      When call recorded
      The output should equal 'rc=0 []'
    End

    It 'check mode, so DIFF: none'
      CHECK_MODE=1
      When call recorded
      The output should equal 'rc=0 []'
    End

    Describe 'FAIL: none'
      Parameters
        write-noop   'a write without effect'
        write-fails  'a failed write'
      End

      It "$2"
        : > $WORK/$1
        When call recorded
        The output should equal 'rc=1 []'
      End
    End

    It 'a FAIL later in the stage, at a restart: the label stays'
      : > $WORK/killall-fails-Dock
      When call recorded
      The output should equal 'rc=1 [list view default]'
    End
  End

  # screenshots.conf on a Mac that holds none of its keys. The location
  # line shows ~ on both sides; the key holds the full path.
  SHOTS_LABEL='save to ~/Desktop/Screenshots ...'
  SHOTS_MODULE='[defaults.screenshots]       '

  Describe 'a value under the home folder shows as ~ (ADR-0014 §3, NFR-3; issue 114)'
    BeforeEach 'use screenshots.conf'

    It 'a first run: ~ on the line, the full path in the key, and no restart'
      When call mod_defaults_run
      The status should equal 0
      The line 3 of stdout should equal "10:41:02  ▶        ${SHOTS_MODULE}start"
      The line 4 of stdout should equal "10:41:02  CHANGED  ${SHOTS_MODULE}$SHOTS_LABEL  (unset) → ~/Desktop/Screenshots    verified"
      The line 5 of stdout should equal "10:41:02  CHANGED  ${SHOTS_MODULE}PNG format ......................  (unset) → png                      verified"
      The line 6 of stdout should equal "10:41:02  CHANGED  ${SHOTS_MODULE}no floating thumbnail ...........  (unset) → false                    verified"
      The line 7 of stdout should equal "10:41:02  ■        ${SHOTS_MODULE}finish — 3 changed · 0 ok · 0 failed"
      The line 8 of stdout should equal '10:41:02  ■        [defaults]                   finish — 1 changed · 0 ok · 0 failed'
      The lines of stdout should equal 8
      The stdout should not include "$FAKE_HOME"
      The value "$(state_of com.apple.screencapture location)" should equal "string $FAKE_HOME/Desktop/Screenshots"
      The path "$WORK/killall-calls" should not be exist
    End

    It 'a second consecutive run: ~ on both sides of the arrow, OK, nothing written (M3)'
      run_twice() { mod_defaults_run > /dev/null; : > $WORK/defaults-calls; mod_defaults_run }
      When call run_twice
      The status should equal 0
      The line 4 of stdout should equal "10:41:02  OK       ${SHOTS_MODULE}$SHOTS_LABEL  ~/Desktop/Screenshots → ~/Desktop/Screenshots    no change"
      The stdout should not include "$FAKE_HOME"
      The value "$(writes)" should equal ''
    End

    It 'check mode: the DIFF line shows ~ too (FR-16.1)'
      CHECK_MODE=1
      When call mod_defaults_run
      The line 4 of stdout should equal "10:41:02  DIFF     ${SHOTS_MODULE}$SHOTS_LABEL  (unset) → ~/Desktop/Screenshots    would change"
      The stdout should not include "$FAKE_HOME"
    End

    It 'a FAIL shows ~ in the current value and after read-back'
      holds com.apple.screencapture location string "$FAKE_HOME/Pictures"
      : > $WORK/write-noop
      When call mod_defaults_run
      The status should equal 1
      The line 1 of stderr should equal "10:41:02  FAIL     ${SHOTS_MODULE}$SHOTS_LABEL  ~/Pictures → ~/Desktop/Screenshots    read-back: ~/Pictures — $READBACK"
      The stderr should not include "$FAKE_HOME"
      The stdout should include "${SHOTS_MODULE}finish — 0 changed · 0 ok · 3 failed"
    End

    It 'a path that only shares the home folder'"'"'s name is shown in full'
      holds com.apple.screencapture location string "${FAKE_HOME}2/Pictures"
      CHECK_MODE=1
      When call mod_defaults_run
      The line 4 of stdout should include "${FAKE_HOME}2/Pictures → ~/Desktop/Screenshots"
    End

    It 'a WARN line shows ~ too'
      holds com.apple.screencapture location data "$FAKE_HOME/Pictures"
      When call mod_defaults_run
      The line 4 of stdout should start with "10:41:02  WARN     ${SHOTS_MODULE}$SHOTS_LABEL  ~/Pictures (data) → ~/Desktop/Screenshots"
      The stdout should not include "$FAKE_HOME"
    End
  End

  Describe 'reading defaults output (pure; spike S-7 captures from macOS 27)'
    S7="$SHELLSPEC_PROJECT_ROOT/tests/fixtures/defaults"
    # The stdout of a capture; the exit codes are listed in the README.
    out_of() { print -r -- "$(<$S7/$1-captured-27.2.1.stdout.txt)" }

    Describe '_defaults_read_state'
      Parameters
        read-bool         0  'rc=0 reply=[1]'
        read-int          0  'rc=0 reply=[2]'
        read-float        0  'rc=0 reply=[0.25]'
        read-string       0  'rc=0 reply=[scale]'
        read-missing-key  1  'rc=1 reply=[]'
      End

      It "reads $1 (exit $2)"
        read_capture() { _defaults_read_state $2 "$(out_of $1)"; print -r -- "rc=$? reply=[$REPLY]" }
        When call read_capture $1 $2
        The output should equal "$3"
      End
    End

    Describe '_defaults_type_word'
      Parameters
        read-type-bool         0  'rc=0 reply=[boolean]'
        read-type-int          0  'rc=0 reply=[integer]'
        read-type-float        0  'rc=0 reply=[float]'
        read-type-string       0  'rc=0 reply=[string]'
        read-type-missing-key  1  'rc=1 reply=[]'
      End

      It "reads $1 (exit $2)"
        type_capture() { _defaults_type_word $2 "$(out_of $1)"; print -r -- "rc=$? reply=[$REPLY]" }
        When call type_capture $1 $2
        The output should equal "$3"
      End
    End

    Describe 'anything else is unreadable, never a missing key'
      Parameters
        _defaults_read_state  1    'some output'
        _defaults_read_state  2    ''
        _defaults_type_word   0    'Type is'
        _defaults_type_word   0    $'Type is boolean\nType is string'
        _defaults_type_word   0    'type is boolean'
        _defaults_type_word   1    'some output'
      End

      It "$1 refuses exit $2 with [$3]"
        verdict() { $1 $2 "$3"; print -r -- "rc=$?" }
        When call verdict "$1" "$2" "$3"
        The output should equal 'rc=2'
      End
    End

    Describe '_defaults_key_state'
      Parameters
        bool    true   0 '1'      0 'Type is boolean'  'rc=0 reply=[true]'
        bool    true   0 '0'      0 'Type is boolean'  'rc=1 reply=[false]'
        bool    false  0 '1'      0 'Type is integer'  'rc=1 reply=[1 (integer)]'
        int     48     0 '48'     0 'Type is integer'  'rc=0 reply=[48]'
        int     48     0 '48.0'   0 'Type is float'    'rc=1 reply=[48.0 (float)]'
        float   0      0 '0.0'    0 'Type is float'    'rc=0 reply=[0.0]'
        float   0.25   0 '0.5'    0 'Type is float'    'rc=1 reply=[0.5]'
        string  Nlsv   0 'Nlsv'   0 'Type is string'   'rc=0 reply=[Nlsv]'
        string  '*'    0 'Nlsv'   0 'Type is string'   'rc=1 reply=[Nlsv]'
        string  a      0 'a'      0 'Type is data'     'rc=1 reply=[a (data)]'
        int     48     1 ''       1 ''                 'rc=1 reply=[(unset)]'
        int     48     2 ''       2 ''                 'rc=1 reply=[(unreadable)]'
        int     48     0 '48'     1 ''                 'rc=1 reply=[(unreadable)]'
      End

      It "$1 $2, read [$4], typed [$6]: $7"
        key_state() { _defaults_key_state "$@"; print -r -- "rc=$? reply=[$REPLY]" }
        When call key_state "$1" "$2" "$3" "$4" "$5" "$6"
        The output should equal "$7"
      End
    End
  End

  Describe '_defaults_clash_word (pure; ADR-0015)'
    Parameters
      bool    0 '1'     0 'Type is integer'          'rc=0 reply=[integer]'
      int     0 '48'    0 'Type is float'            'rc=0 reply=[float]'
      string  0 'a'     0 'Type is data'             'rc=0 reply=[data]'
      bool    0 '1'     0 'Type is boolean'          'rc=1 reply=[]'
      int     1 ''      1 ''                         'rc=1 reply=[]'
      int     2 ''      2 ''                         'rc=1 reply=[]'
      int     0 '48'    1 ''                         'rc=1 reply=[]'
      int     0 '48'    0 'type is float'            'rc=1 reply=[]'
      int     0 '48'    0 'Type is'                  'rc=1 reply=[]'
    End

    It "declared $1, read [$3], typed [$5]: $6"
      clash() { _defaults_clash_word "$@"; print -r -- "rc=$? reply=[$REPLY]" }
      When call clash "$1" "$2" "$3" "$4" "$5"
      The output should equal "$6"
    End
  End

  Describe '_defaults_type_result (pure; ADR-0015)'
    It 'quotes a domain or key only when the shell needs it'
      When call _defaults_type_result string bool com.apple.finder 'Key With Spaces'
      The variable REPLY should equal "kept: stored as string, declared bool — fix the type in macos/defaults.conf, or delete the key with defaults delete com.apple.finder 'Key With Spaces', then re-run"
    End
  End

  Describe '_defaults_home_shown (pure; ADR-0014 §3)'
    Parameters
      '/Users/bacon'                         '/Users/bacon'  '~'
      '/Users/bacon/Desktop/Screenshots'     '/Users/bacon'  '~/Desktop/Screenshots'
      '/Users/bacon/'                        '/Users/bacon'  '~/'
      '/Users/bacon2/x'                      '/Users/bacon'  '/Users/bacon2/x'
      '/tmp/Users/bacon/x'                   '/Users/bacon'  '/tmp/Users/bacon/x'
      '(unset)'                              '/Users/bacon'  '(unset)'
      '/Users/bacon/a b (data)'              '/Users/bacon'  '~/a b (data)'
      '/Users/a*b/x'                         '/Users/a*b'    '~/x'
      '/Users/aXb/x'                         '/Users/a*b'    '/Users/aXb/x'
      '/Users/bacon/x'                       ''              '/Users/bacon/x'
      '/Users/bacon/x'                       '/'             '/Users/bacon/x'
    End

    It "[$1] with home [$2] shows as [$3]"
      When call _defaults_home_shown "$1" "$2"
      The variable REPLY should equal "$3"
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
      The stderr should equal "10:41:02  FAIL     [defaults]                   macos/defaults.conf: line 3: 'maybe' is not a -bool value; use true or false (got 'com.apple.dock autohide -bool maybe') — fix that line, then re-run"
      The value "${LOG_COUNTS[defaults:failed]}" should equal 1
    End

    It 'a missing file: one FAIL with the restore command'
      LOG_MODULE=defaults
      When call _defaults_load_manifest $CONF/no-such.conf macos/defaults.conf
      The status should equal 1
      The stdout should equal ''
      The stderr should equal '10:41:02  FAIL     [defaults]                   macos/defaults.conf: missing — restore it with git checkout -- macos/defaults.conf, then re-run'
    End

    It 'a folder in its place: one FAIL that it cannot be read'
      LOG_MODULE=defaults
      When call _defaults_load_manifest $CONF macos/defaults.conf
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [defaults]                   macos/defaults.conf: cannot be read — check it with ls -l macos/defaults.conf, then re-run'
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

    It 'reads the real defaults by default'
      default_defaults() { /bin/zsh -f -c "unset DOTFILES_DEFAULTS; source ${(q)SHELLSPEC_PROJECT_ROOT}/modules/defaults.zsh; print -r -- \$DOTFILES_DEFAULTS" }
      When call default_defaults
      The stdout should equal '/usr/bin/defaults'
    End

    It 'restarts with the real killall and pgrep, and waits 10 seconds, by default'
      default_tools() { /bin/zsh -f -c "unset DOTFILES_KILLALL DOTFILES_PGREP DOTFILES_RESTART_WAIT; source ${(q)SHELLSPEC_PROJECT_ROOT}/modules/defaults.zsh; print -r -- \$DOTFILES_KILLALL \$DOTFILES_PGREP \$DOTFILES_RESTART_WAIT" }
      When call default_tools
      The stdout should equal '/usr/bin/killall /usr/bin/pgrep 10'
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
