# Fixture tests for modules/brew.zsh (FR-6.3, FR-14, FR-15.1, FR-15.4,
# FR-16.1, CR-18, ADR-0004, ADR-0005, ADR-0008, DEC-28; sprint 4 D2, D5).
# The real lib/log.zsh and lib/converge.zsh are loaded, so lines and counters
# are tested end to end. The clock, brew and the installer are stand-ins:
# the prefix is a temporary folder, and the installer is a local script
# fetched by the real curl through a file:// URL. Fixture origins are listed
# in tests/fixtures/README.md.

Describe 'modules/brew.zsh'
  Include "$SHELLSPEC_PROJECT_ROOT/lib/log.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/converge.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/modules/brew.zsh"

  FIXTURES="$SHELLSPEC_PROJECT_ROOT/tests/fixtures/brew"
  WORK="$SHELLSPEC_TMPBASE/brew"
  PREFIX="$WORK/prefix"
  BREW="$PREFIX/bin/brew"

  _log_now() { REPLY=10:41:02 }

  # The stand-in for brew, copied into the prefix by the installer stand-in.
  # It records every call in brew-calls, next to the prefix. --version prints
  # version.txt, or fails if the file `broken` exists. `shellenv zsh` prints
  # what Homebrew 7.0.2 prints for zsh, built from its cmd/shellenv.sh; it
  # fails if `shellenv-fails` exists and prints nothing if `shellenv-silent`
  # exists. It uses builtins only, so it runs when PATH is empty.
  write_brew_template() {
    cat > $WORK/brew-template <<'STUB'
#!/bin/zsh -f
prefix=${0:A:h:h}
work=${prefix:h}
print -r -- "$*" >> $work/brew-calls
case "$*" in
  (--version)
    if [[ -e $work/broken ]]; then
      print -u2 -r -- 'Error: broken install'
      exit 1
    fi
    print -r -- "$(<$work/version.txt)"
    ;;
  ('shellenv zsh')
    if [[ -e $work/shellenv-fails ]]; then
      print -u2 -r -- 'Error: shellenv failed'
      exit 1
    fi
    [[ -e $work/shellenv-silent ]] && exit 0
    print -r -- "export HOMEBREW_PREFIX=\"$prefix\";"
    print -r -- "export HOMEBREW_CELLAR=\"$prefix/Cellar\";"
    print -r -- "export HOMEBREW_REPOSITORY=\"$prefix\";"
    print -r -- "fpath[1,0]=\"$prefix/share/zsh/site-functions\";"
    print -r -- 'export FPATH;'
    print -r -- "export PATH=\"$prefix/bin:$prefix/sbin\${PATH+:\$PATH}\";"
    print -r -- '[ -z "${MANPATH-}" ] || { export MANPATH="${MANPATH%"${MANPATH##*[!:]}"}"; export MANPATH=":${MANPATH#"${MANPATH%%[!:]*}"}"; };'
    print -r -- "export INFOPATH=\"$prefix/share/info:\${INFOPATH:-}\";"
    ;;
  (*)
    exit 64
    ;;
esac
STUB
    chmod +x $WORK/brew-template
  }

  # The stand-in for Homebrew's installer. It records the NONINTERACTIVE it
  # was given and prints progress, as the real one does. It fails if
  # `installer-fails` exists, and succeeds without installing if
  # `installer-noop` exists. It sets its own PATH, so the module can run
  # with an empty one.
  write_installer() {
    cat > $WORK/install.sh <<STUB
#!/bin/bash
PATH=/usr/bin:/bin
work=$WORK
echo "NONINTERACTIVE=\${NONINTERACTIVE:-}" >> "\$work/installer-calls"
echo '==> Installing Homebrew'
if [ -e "\$work/installer-fails" ]; then
  echo 'Error: Failed during: git fetch' >&2
  exit 1
fi
if [ -e "\$work/installer-noop" ]; then
  echo '==> Installation successful!'
  exit 0
fi
mkdir -p "\$work/prefix/bin"
cp "\$work/brew-template" "\$work/prefix/bin/brew"
chmod +x "\$work/prefix/bin/brew"
echo '==> Installation successful!'
STUB
  }

  homebrew_present() {
    mkdir -p $PREFIX/bin
    cp $WORK/brew-template $BREW
    chmod +x $BREW
  }

  counts() {
    print -r -- "ok=${LOG_COUNTS[brew:ok]:-0} changed=${LOG_COUNTS[brew:changed]:-0}" \
      "would_change=${LOG_COUNTS[brew:would_change]:-0} failed=${LOG_COUNTS[brew:failed]:-0}"
  }

  # What a later step of the run sees: brew found by name, and the
  # variables a child process inherits.
  after_run() {
    mod_brew_run > /dev/null 2>&1
    local rc=$?
    print -r -- "rc=$rc brew=$(whence -p brew || print none)"
    /bin/zsh -f -c 'print -r -- "prefix=${HOMEBREW_PREFIX-unset} no_color=${HOMEBREW_NO_COLOR-unset}"'
  }

  REMEDY='fix the cause the installer names, then re-run'

  # Defaults describe a Mac without Homebrew, with output that is not a
  # terminal, so color is off.
  setup() {
    unset NO_COLOR CHECK_MODE HOMEBREW_NO_COLOR HOMEBREW_PREFIX
    LOG_MODULE=provision; LOG_COUNTS=()
    rm -rf $WORK
    mkdir -p $WORK/home
    write_brew_template
    write_installer
    cp $FIXTURES/version-7.0.2.txt $WORK/version.txt
    DOTFILES_BREW_PREFIX=$PREFIX
    DOTFILES_BREW_INSTALL_URL=file://$WORK/install.sh
    HOME=$WORK/home
  }
  BeforeEach 'setup'

  Describe '_brew_version_state (pure)'
    state_of_fixture() {
      _brew_version_state 0 "$(<$FIXTURES/$1.txt)" && print -r -- $REPLY
    }

    Describe 'reads the version from a fixture'
      Parameters
        version-7.0.2      7.0.2
        version-with-taps  7.0.2
      End

      It "reads $2 from fixture $1"
        When call state_of_fixture $1
        The status should be success
        The stdout should equal $2
      End
    End

    Describe 'rejects anything else'
      Parameters
        1 'Homebrew 7.0.2'
        0 ''
        0 'Homebrew'
        0 'Homebrew '
        0 'homebrew 7.0.2'
        0 'zsh: permission denied: /opt/homebrew/bin/brew'
        0 $'Error: broken\nHomebrew 7.0.2'
      End

      It "rejects exit $1 with [$2]"
        When call _brew_version_state $1 "$2"
        The status should be failure
        The variable REPLY should equal ''
      End
    End
  End

  Describe 'mod_brew_run, Homebrew present'
    BeforeEach 'homebrew_present'

    It 'one OK line; the installer is never fetched (FR-14.1)'
      When call mod_brew_run
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ▶        [brew]            start'
      The line 2 of stdout should equal '10:41:02  OK       [brew]            Homebrew: already installed (Homebrew 7.0.2) — skipping'
      The line 3 of stdout should equal '10:41:02  ■        [brew]            finish — 0 changed · 1 ok · 0 failed'
      The lines of stdout should equal 3
      The stderr should equal ''
      The path "$WORK/installer-calls" should not be exist
    End

    It 'reads the version and the shell setup only, both fast-path commands'
      When call mod_brew_run
      The status should equal 0
      The stdout should include 'already installed'
      The contents of file "$WORK/brew-calls" should equal "--version${SHELLSPEC_LF}--version${SHELLSPEC_LF}shellenv zsh"
    End

    It 'puts brew on PATH for later steps, and exports the HOMEBREW_ variables (FR-6.3, D2)'
      When call after_run
      The line 1 of stdout should equal "rc=0 brew=${BREW:A}"
      The line 2 of stdout should equal "prefix=${PREFIX:A} no_color=1"
    End

    It 'a second consecutive run changes nothing (M3)'
      run_twice() { mod_brew_run > /dev/null; mod_brew_run }
      When call run_twice
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  OK       [brew]            Homebrew: already installed (Homebrew 7.0.2) — skipping'
      The line 3 of stdout should equal '10:41:02  ■        [brew]            finish — 0 changed · 1 ok · 0 failed'
    End

    It 'check mode: the same OK line'
      CHECK_MODE=1
      When call mod_brew_run
      The status should equal 0
      The line 2 of stdout should include 'OK       [brew]            Homebrew: already installed'
      The path "$WORK/installer-calls" should not be exist
    End

    It 'a brew that does not answer: one FAIL quoting it; the installer never runs (FR-15.1)'
      : > $WORK/broken
      When call mod_brew_run
      The status should equal 1
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
      The stderr should equal "10:41:02  FAIL     [brew]            Homebrew: $BREW --version did not answer as expected (got 'Error: broken install') — run $BREW doctor, fix what it reports, then re-run"
      The path "$WORK/installer-calls" should not be exist
    End

    It 'brew shellenv failing: one FAIL with its message'
      : > $WORK/shellenv-fails
      When call mod_brew_run
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [brew]            Homebrew: $BREW shellenv failed (Error: shellenv failed) — run $BREW doctor, fix what it reports, then re-run"
      The stdout should include 'finish — 0 changed · 1 ok · 1 failed'
    End

    It 'brew shellenv printing nothing while brew is not on PATH: one FAIL'
      : > $WORK/shellenv-silent
      # PATH without Homebrew, so a real install on the machine running the
      # tests is not found instead.
      without_brew() { path=( /usr/bin /bin ); mod_brew_run }
      When call without_brew
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [brew]            Homebrew: expected brew on PATH to be $BREW, found nothing — run $BREW doctor, fix what it reports, then re-run"
      The stdout should include 'finish — 0 changed · 1 ok · 1 failed'
    End

    It 'a prefix reached through a symlink, as /var is on macOS: no FAIL'
      ln -s $PREFIX $WORK/link
      DOTFILES_BREW_PREFIX=$WORK/link
      When call mod_brew_run
      The status should equal 0
      The line 2 of stdout should include 'already installed'
      The stderr should equal ''
    End

    It 'brew shellenv printing nothing because PATH already starts with the prefix: no FAIL'
      : > $WORK/shellenv-silent
      already_on_path() { path=( $PREFIX/bin $PREFIX/sbin $path ); after_run }
      When call already_on_path
      The line 1 of stdout should equal "rc=0 brew=$BREW"
    End
  End

  Describe 'mod_brew_run, Homebrew missing'
    It 'runs the installer with NONINTERACTIVE=1, its output passing through, then one CHANGED line after the read-back (FR-15.4, CR-18)'
      When call mod_brew_run
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ▶        [brew]            start'
      The line 2 of stdout should equal '==> Installing Homebrew'
      The line 3 of stdout should equal '==> Installation successful!'
      The line 4 of stdout should equal '10:41:02  CHANGED  [brew]            Homebrew: applied — verified'
      The line 5 of stdout should equal '10:41:02  ■        [brew]            finish — 1 changed · 0 ok · 0 failed'
      The lines of stdout should equal 5
      The stderr should equal ''
      The contents of file "$WORK/installer-calls" should equal 'NONINTERACTIVE=1'
    End

    It 'then puts the new brew on PATH (FR-6.3)'
      When call after_run
      The line 1 of stdout should equal "rc=0 brew=${BREW:A}"
      The line 2 of stdout should equal "prefix=${PREFIX:A} no_color=1"
    End

    It 'writes nothing in the home folder (D2)'
      home_files() {
        mod_brew_run > /dev/null
        # idiom: (N) expands to nothing when nothing matches; (D) includes
        # dotfiles.
        local -a files=( $HOME/*(ND) )
        print -r -- "rc=$? files=$#files"
      }
      When call home_files
      The stdout should equal 'rc=0 files=0'
    End

    It 'runs no command besides curl, bash and brew, all by full path'
      run_with_empty_path() { ( path=(); mod_brew_run ) }
      When call run_with_empty_path
      The status should equal 0
      The stdout should include 'CHANGED  [brew]            Homebrew: applied — verified'
      The stderr should equal ''
    End

    It 'the installer fails: its error passes through, then one FAIL; no shell setup (FR-15.1)'
      : > $WORK/installer-fails
      When call mod_brew_run
      The status should equal 1
      The line 2 of stdout should equal '==> Installing Homebrew'
      The line 3 of stdout should equal '10:41:02  ■        [brew]            finish — 0 changed · 0 ok · 1 failed'
      The line 1 of stderr should equal 'Error: Failed during: git fetch'
      The line 2 of stderr should equal "10:41:02  FAIL     [brew]            Homebrew: _brew_hb_apply exited 1, see its output above — $REMEDY"
      The path "$WORK/brew-calls" should not be exist
    End

    It "the download fails: curl's error, then one FAIL; the installer never runs"
      DOTFILES_BREW_INSTALL_URL=file://$WORK/missing.sh
      When call mod_brew_run
      The status should equal 1
      The line 1 of stderr should start with 'curl: (37)'
      The line 2 of stderr should equal "10:41:02  FAIL     [brew]            Homebrew: _brew_hb_apply exited 37, see its output above — $REMEDY"
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
      The path "$WORK/installer-calls" should not be exist
    End

    It 'the installer succeeds without installing: FAIL from the read-back, never CHANGED (CR-18)'
      : > $WORK/installer-noop
      When call mod_brew_run
      The status should equal 1
      The stdout should not include 'CHANGED'
      The stderr should equal "10:41:02  FAIL     [brew]            Homebrew: expected installed, found missing — $REMEDY"
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=1'
    End

    It 'check mode: one DIFF line, and nothing is downloaded or run (FR-16.1)'
      CHECK_MODE=1
      # A download attempt would print curl's error for this missing file.
      DOTFILES_BREW_INSTALL_URL=file://$WORK/missing.sh
      When call mod_brew_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  DIFF     [brew]            Homebrew: missing — would change'
      The lines of stdout should equal 3
      The stderr should equal ''
      The path "$WORK/installer-calls" should not be exist
      The path "$WORK/brew-calls" should not be exist
    End
  End

  Describe 'Homebrew color follows ours (DEC-28)'
    BeforeEach 'homebrew_present'

    It 'color off: HOMEBREW_NO_COLOR=1 is exported'
      When call after_run
      The line 2 of stdout should end with 'no_color=1'
    End

    It 'color on: HOMEBREW_NO_COLOR is left unset'
      log_color_on() { return 0 }
      When call after_run
      The line 2 of stdout should end with 'no_color=unset'
    End
  End

  Describe 'conventions'
    It 'uses the -f shebang (DEC-18)'
      The line 1 of contents of file "$SHELLSPEC_PROJECT_ROOT/modules/brew.zsh" should equal '#!/bin/zsh -f'
    End

    It 'uses the Apple Silicon prefix and the official installer by default'
      defaults() { /bin/zsh -f -c "unset DOTFILES_BREW_PREFIX DOTFILES_BREW_INSTALL_URL; source ${(q)SHELLSPEC_PROJECT_ROOT}/modules/brew.zsh; print -r -- \$DOTFILES_BREW_PREFIX \$DOTFILES_BREW_INSTALL_URL" }
      When call defaults
      The stdout should equal '/opt/homebrew https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh'
    End
  End
End
