# Fixture tests for modules/dotfiles.zsh (FR-8.2, FR-8.3, FR-14.1, FR-14.2,
# FR-16.1, NFR-4, CR-18, CR-19, M3, ADR-0007; sprint 6 D1 to D3; issue 72
# decisions 2 and 3; issue 73 decisions 1 and 2).
# The real lib/log.zsh and lib/converge.zsh are loaded and the stage runs
# against a temporary checkout and a temporary HOME, so real links are made
# and read back without touching the machine. The clock and the backup stamp
# are fixed, and dscl is a stand-in that answers from a fixture. Fixture
# origins are listed in tests/fixtures/README.md.

Describe 'modules/dotfiles.zsh'
  Include "$SHELLSPEC_PROJECT_ROOT/lib/log.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/converge.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/modules/dotfiles.zsh"

  _log_now() { REPLY=10:41:02 }
  _dotfiles_now() { REPLY=20261209-104102 }

  WORK="$SHELLSPEC_TMPBASE/dotfiles"
  REPO="$WORK/checkout/home"
  FAKE_HOME="$WORK/home"
  UV="$FAKE_HOME/.config/uv/uv.toml"
  ZSHRC="$FAKE_HOME/.zshrc"
  STAMP='bak-20261209-104102'
  REMEDY='move aside what is in the way, then re-run'
  DSCL_FIXTURES="$SHELLSPEC_PROJECT_ROOT/tests/fixtures/dscl"
  SHELL_OK='10:41:02  OK       [dotfiles]                   login shell: /bin/zsh — as required'

  # The stand-in for dscl. It records every call and prints the stored
  # answer. If the file dscl-broken exists, it fails with no output.
  write_dscl_stub() {
    print -r -- "#!/bin/zsh -f
dir=\${0:A:h}
print -r -- \"\$*\" >> \$dir/dscl-calls
[[ -e \$dir/dscl-broken ]] && exit 1
print -r -- \"\$(<\$dir/dscl-state)\"" > $WORK/dscl
    chmod +x $WORK/dscl
  }

  # shell_shows <fixture name>: what dscl prints next.
  shell_shows() { cp $DSCL_FIXTURES/usershell-$1.txt $WORK/dscl-state }

  # Two repo files: one at the top of home/, one two folders down. The
  # login shell is /bin/zsh, as captured on macOS 27.
  setup() {
    unset NO_COLOR CHECK_MODE
    LOG_MODULE=provision; LOG_COUNTS=()
    rm -rf $WORK
    mkdir -p $REPO/.config/uv $FAKE_HOME
    print -r -- 'python-downloads = "never"' > $REPO/.config/uv/uv.toml
    print -r -- '# zshrc' > $REPO/.zshrc
    write_dscl_stub
    shell_shows zsh-captured-27.2.1
    DOTFILES_DSCL=$WORK/dscl
    DOTFILES_DIR=$WORK/checkout
    HOME=$FAKE_HOME
  }
  BeforeEach 'setup'

  # kind_of <path>: what is at the path, as ls -la would show it.
  kind_of() {
    if   [[ -L $1 ]]; then print -r -- "link -> $(zstat_link $1)"
    elif [[ -d $1 ]]; then print -r -- folder
    elif [[ -f $1 ]]; then print -r -- "file: $(<$1)"
    else                   print -r -- missing
    fi
  }
  zstat_link() { local -a t; zstat -L -A t +link -- $1; print -r -- $t[1] }

  counts() {
    print -r -- "ok=${LOG_COUNTS[dotfiles:ok]:-0} changed=${LOG_COUNTS[dotfiles:changed]:-0}" \
      "would_change=${LOG_COUNTS[dotfiles:would_change]:-0} failed=${LOG_COUNTS[dotfiles:failed]:-0}"
  }

  # Every path under the temporary HOME, with its kind, so a test can show
  # that nothing changed.
  snapshot() {
    local p
    for p in $FAKE_HOME/**/*(ND); do print -r -- "${p#$FAKE_HOME/} $(kind_of $p)"; done
  }

  Describe 'nothing there'
    It 'links every file, at any depth, and prints one CHANGED per file after the read-back (FR-8.2, CR-18)'
      When call mod_dotfiles_run
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ▶        [dotfiles]                   start'
      The line 2 of stdout should equal '10:41:02  CHANGED  [dotfiles]                   ~/.config/uv/uv.toml: linked — verified'
      The line 3 of stdout should equal '10:41:02  CHANGED  [dotfiles]                   ~/.zshrc: linked — verified'
      The line 4 of stdout should equal "$SHELL_OK"
      The line 5 of stdout should equal '10:41:02  ■        [dotfiles]                   finish — 2 changed · 1 ok · 0 failed'
      The lines of stdout should equal 5
      The stderr should equal ''
    End

    It 'each link holds the full path of the repo file (ADR-0007)'
      links() { mod_dotfiles_run > /dev/null; kind_of $UV; kind_of $ZSHRC }
      When call links
      The line 1 of stdout should equal "link -> $REPO/.config/uv/uv.toml"
      The line 2 of stdout should equal "link -> $REPO/.zshrc"
    End

    It 'creates a missing parent as a real folder, never a link (ADR-0007)'
      parents() { mod_dotfiles_run > /dev/null; kind_of $FAKE_HOME/.config; kind_of $FAKE_HOME/.config/uv }
      When call parents
      The line 1 of stdout should equal folder
      The line 2 of stdout should equal folder
    End
  End

  Describe 'already linked'
    It 'one OK per file; nothing is touched (FR-14.1)'
      mkdir -p ${UV:h}
      ln -s $REPO/.config/uv/uv.toml $UV
      ln -s $REPO/.zshrc $ZSHRC
      When call mod_dotfiles_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  OK       [dotfiles]                   ~/.config/uv/uv.toml: already linked — skipping'
      The line 3 of stdout should equal '10:41:02  OK       [dotfiles]                   ~/.zshrc: already linked — skipping'
      The value "$(counts)" should equal 'ok=3 changed=0 would_change=0 failed=0'
    End

    It 'a second consecutive run changes nothing (M3)'
      run_twice() { mod_dotfiles_run > /dev/null; mod_dotfiles_run }
      When call run_twice
      The status should equal 0
      The stdout should include 'finish — 0 changed · 3 ok · 0 failed'
      The stdout should not include 'WARN'
      The value "$(counts)" should equal 'ok=3 changed=0 would_change=0 failed=0'
    End
  End

  Describe 'something in the way is backed up, never deleted (FR-8.3, D1)'
    It 'a regular file: renamed with the stamp, then linked; CHANGED, then one WARN naming both paths'
      print -r -- 'my own rc' > $ZSHRC
      When call mod_dotfiles_run
      The status should equal 0
      The line 3 of stdout should equal '10:41:02  CHANGED  [dotfiles]                   ~/.zshrc: linked — verified'
      The line 4 of stdout should equal "10:41:02  WARN     [dotfiles]                   ~/.zshrc: existing file backed up to ~/.zshrc.$STAMP"
      The lines of stdout should equal 6
      The value "$(kind_of $ZSHRC.$STAMP)" should equal 'file: my own rc'
      The value "$(kind_of $ZSHRC)" should equal "link -> $REPO/.zshrc"
    End

    It 'a link pointing elsewhere: the link itself is renamed; its target is untouched'
      print -r -- 'elsewhere' > $WORK/other
      ln -s $WORK/other $ZSHRC
      When call mod_dotfiles_run
      The status should equal 0
      The line 3 of stdout should equal '10:41:02  CHANGED  [dotfiles]                   ~/.zshrc: linked — verified'
      The line 4 of stdout should equal "10:41:02  WARN     [dotfiles]                   ~/.zshrc: existing link backed up to ~/.zshrc.$STAMP"
      The value "$(kind_of $ZSHRC.$STAMP)" should equal "link -> $WORK/other"
      The value "$(kind_of $WORK/other)" should equal 'file: elsewhere'
    End

    It 'a dangling link: renamed as it is'
      ln -s $WORK/nowhere $ZSHRC
      When call mod_dotfiles_run
      The status should equal 0
      The line 4 of stdout should equal "10:41:02  WARN     [dotfiles]                   ~/.zshrc: existing link backed up to ~/.zshrc.$STAMP"
      The value "$(kind_of $ZSHRC.$STAMP)" should equal "link -> $WORK/nowhere"
      The value "$(kind_of $ZSHRC)" should equal "link -> $REPO/.zshrc"
    End

    It 'a link to a folder: the link is renamed, and nothing lands inside the folder'
      mkdir $WORK/somedir
      ln -s $WORK/somedir $ZSHRC
      When call mod_dotfiles_run
      The status should equal 0
      The value "$(kind_of $ZSHRC.$STAMP)" should equal "link -> $WORK/somedir"
      The value "$(kind_of $ZSHRC)" should equal "link -> $REPO/.zshrc"
      The value "$(print -r -- $WORK/somedir/*(ND))" should equal ''
      The line 4 of stdout should equal "10:41:02  WARN     [dotfiles]                   ~/.zshrc: existing link backed up to ~/.zshrc.$STAMP"
    End

    It 'a relative link to the repo file is a different link text: backed up and replaced'
      ln -s ../checkout/home/.zshrc $ZSHRC
      When call mod_dotfiles_run
      The line 4 of stdout should include 'existing link backed up'
      The value "$(kind_of $ZSHRC)" should equal "link -> $REPO/.zshrc"
    End

    It 'the backup name already taken: one FAIL, nothing moved, no WARN'
      print -r -- 'my own rc' > $ZSHRC
      print -r -- 'older backup' > $ZSHRC.$STAMP
      When call mod_dotfiles_run
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   ~/.zshrc: ~/.zshrc.$STAMP already exists, nothing moved — $REMEDY"
      The stdout should not include 'WARN'
      The value "$(kind_of $ZSHRC)" should equal 'file: my own rc'
      The value "$(kind_of $ZSHRC.$STAMP)" should equal 'file: older backup'
    End

    It 'linking fails after the rename: the FAIL, then the WARN, so the move is never silent'
      mkdir -p $WORK/bin
      print -r -- $'#!/bin/zsh -f\nprint -u2 -r -- "ln: permission denied"\nexit 1' > $WORK/bin/ln
      chmod +x $WORK/bin/ln
      print -r -- 'my own rc' > $ZSHRC
      broken_ln() { path=( $WORK/bin $path ); mod_dotfiles_run }
      When call broken_ln
      The status should equal 1
      The stderr should include "~/.config/uv/uv.toml: ln: permission denied — $REMEDY"
      The stderr should include "~/.zshrc: ln: permission denied — $REMEDY"
      The line 2 of stdout should equal "10:41:02  WARN     [dotfiles]                   ~/.zshrc: existing file backed up to ~/.zshrc.$STAMP"
      The value "$(kind_of $ZSHRC.$STAMP)" should equal 'file: my own rc'
    End
  End

  Describe 'obstructions are left untouched (D2)'
    It 'a folder at the target: one FAIL naming it; the other files are still linked; the stage returns 1'
      mkdir -p $ZSHRC/inside
      When call mod_dotfiles_run
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   ~/.zshrc: found a folder, left untouched — $REMEDY"
      The line 2 of stdout should equal '10:41:02  CHANGED  [dotfiles]                   ~/.config/uv/uv.toml: linked — verified'
      The line 3 of stdout should equal "$SHELL_OK"
      The line 4 of stdout should equal '10:41:02  ■        [dotfiles]                   finish — 1 changed · 1 ok · 1 failed'
      The value "$(kind_of $ZSHRC/inside)" should equal folder
    End

    It 'a file in place of a parent folder: one FAIL naming that path'
      print -r -- 'not a folder' > $FAKE_HOME/.config
      When call mod_dotfiles_run
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   ~/.config/uv/uv.toml: ~/.config is not a folder, left untouched — $REMEDY"
      The value "$(kind_of $FAKE_HOME/.config)" should equal 'file: not a folder'
      The stdout should include 'finish — 1 changed · 1 ok · 1 failed'
      The value "$(kind_of $ZSHRC)" should equal "link -> $REPO/.zshrc"
    End

    It 'a dangling link in place of a parent folder: the same FAIL'
      ln -s $WORK/nowhere $FAKE_HOME/.config
      When call mod_dotfiles_run
      The status should equal 1
      The stderr should include '~/.config is not a folder, left untouched'
      The stdout should include 'finish — 1 changed · 1 ok · 1 failed'
      The value "$(kind_of $FAKE_HOME/.config)" should equal "link -> $WORK/nowhere"
    End

    It 'a parent that is a symlink to a folder is followed: the link lands in the real folder'
      mkdir -p $WORK/real-config
      ln -s $WORK/real-config $FAKE_HOME/.config
      When call mod_dotfiles_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  CHANGED  [dotfiles]                   ~/.config/uv/uv.toml: linked — verified'
      The value "$(kind_of $FAKE_HOME/.config)" should equal "link -> $WORK/real-config"
      The value "$(kind_of $WORK/real-config/uv/uv.toml)" should equal "link -> $REPO/.config/uv/uv.toml"
    End

    It 'a parent that leads into the checkout: one FAIL; the repo file is untouched (decision 3)'
      ln -s $REPO/.config $FAKE_HOME/.config
      When call mod_dotfiles_run
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   ~/.config/uv/uv.toml: ~/.config leads into the repository, left untouched — $REMEDY"
      The value "$(kind_of $REPO/.config/uv/uv.toml)" should equal 'file: python-downloads = "never"'
      The value "$(print -r -- $REPO/.config/uv/*(ND))" should equal "$REPO/.config/uv/uv.toml"
      The stdout should include 'finish — 1 changed · 1 ok · 1 failed'
    End
  End

  Describe 'check mode (FR-16.1, D2)'
    It 'one DIFF per item that differs, naming what is there; nothing is created, renamed or linked'
      CHECK_MODE=1
      mkdir -p $FAKE_HOME/.config/uv/uv.toml
      print -r -- 'my own rc' > $ZSHRC
      before=$(snapshot)
      When call mod_dotfiles_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  DIFF     [dotfiles]                   ~/.config/uv/uv.toml: folder in the way — would change'
      The line 3 of stdout should equal '10:41:02  DIFF     [dotfiles]                   ~/.zshrc: file in the way — would change'
      The line 4 of stdout should equal "$SHELL_OK"
      The lines of stdout should equal 5
      The stderr should equal ''
      The value "$(snapshot)" should equal "$before"
      The value "$(counts)" should equal 'ok=1 changed=0 would_change=2 failed=0'
    End

    Describe 'what the DIFF names'
    Parameters
      missing   ''                          'missing'
      wrong     "$SHELLSPEC_TMPBASE/x"      "link to $SHELLSPEC_TMPBASE/x"
      dangling  "$SHELLSPEC_TMPBASE/none"   "dangling link to $SHELLSPEC_TMPBASE/none"
    End

    It "$1: the DIFF names it"
      CHECK_MODE=1
      : > $SHELLSPEC_TMPBASE/x
      rm -f $SHELLSPEC_TMPBASE/none
      [[ -n $2 ]] && ln -s $2 $ZSHRC
      When call mod_dotfiles_run
      The line 3 of stdout should equal "10:41:02  DIFF     [dotfiles]                   ~/.zshrc: $3 — would change"
      The value "$(kind_of $ZSHRC)" should equal "$(if [[ -n $2 ]]; then print -r -- "link -> $2"; else print missing; fi)"
    End
    End

    It 'a file in place of a parent: the DIFF names the parent'
      CHECK_MODE=1
      print -r -- 'x' > $FAKE_HOME/.config
      When call mod_dotfiles_run
      The line 2 of stdout should equal '10:41:02  DIFF     [dotfiles]                   ~/.config/uv/uv.toml: ~/.config is not a folder — would change'
    End

    It 'already linked: OK, as in a normal run'
      CHECK_MODE=1
      ln -s $REPO/.zshrc $ZSHRC
      When call mod_dotfiles_run
      The line 3 of stdout should equal '10:41:02  OK       [dotfiles]                   ~/.zshrc: already linked — skipping'
    End
  End

  Describe 'the file list is home/ itself (NFR-4, ADR-0007, decision 2)'
    It 'a file added under home/ is linked on the next run, with no code change'
      add_file() {
        mod_dotfiles_run > /dev/null
        mkdir -p $REPO/.config/nvim
        print -r -- '-- nvim' > $REPO/.config/nvim/init.lua
        mod_dotfiles_run
      }
      When call add_file
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  CHANGED  [dotfiles]                   ~/.config/nvim/init.lua: linked — verified'
      The stdout should include 'finish — 1 changed · 3 ok · 0 failed'
    End

    It 'a file removed from home/ leaves its link in place, and no line about it (FR-14.2)'
      remove_file() {
        mod_dotfiles_run > /dev/null
        rm $REPO/.zshrc
        mod_dotfiles_run
      }
      When call remove_file
      The status should equal 0
      The stdout should not include '~/.zshrc'
      The lines of stdout should equal 4
      The value "$(kind_of $ZSHRC)" should equal "link -> $REPO/.zshrc"
    End

    It 'skips .DS_Store and .gitkeep at any depth'
      : > $REPO/.DS_Store
      : > $REPO/.config/.gitkeep
      : > $REPO/.config/uv/.DS_Store
      When call mod_dotfiles_run
      The status should equal 0
      The stdout should not include '.DS_Store'
      The stdout should not include '.gitkeep'
      The value "$(kind_of $FAKE_HOME/.DS_Store)" should equal missing
    End

    It 'skips symlinks inside home/: only regular files are items'
      ln -s $REPO/.zshrc $REPO/.zshrc-alias
      When call mod_dotfiles_run
      The stdout should not include 'zshrc-alias'
      The lines of stdout should equal 5
    End

    It 'home/ missing: one FAIL, nothing is linked, the login shell is still checked; the stage returns 1'
      rm -rf $REPO
      When call mod_dotfiles_run
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [dotfiles]                   Dotfiles: home/ is missing — restore it (git status shows what changed), then re-run'
      The line 2 of stdout should equal "$SHELL_OK"
      The stdout should include 'finish — 0 changed · 1 ok · 1 failed'
      The value "$(snapshot)" should equal ''
    End
  End

  Describe 'the login shell (FR-8.1, CR-19, D3)'
    It '/bin/zsh: one OK in the form <value> — <verdict>, after the links'
      When call mod_dotfiles_run
      The status should equal 0
      The line 4 of stdout should equal "$SHELL_OK"
      The stderr should equal ''
      The value "$(counts)" should equal 'ok=1 changed=2 would_change=0 failed=0'
    End

    Describe 'any other shell: one FAIL with the chsh remedy; the links are still made; the stage returns 1'
      Parameters
        bash           /bin/bash
        homebrew-zsh   /opt/homebrew/bin/zsh
      End

      It "$2"
        shell_shows $1
        When call mod_dotfiles_run
        The status should equal 1
        The stderr should equal "10:41:02  FAIL     [dotfiles]                   login shell: $2, expected /bin/zsh — chsh -s /bin/zsh, then re-run"
        The stdout should include 'finish — 2 changed · 0 ok · 1 failed'
        The value "$(kind_of $ZSHRC)" should equal "link -> $REPO/.zshrc"
      End
    End

    It 'output it does not know: one FAIL quoting it, never OK'
      shell_shows unrecognized
      When call mod_dotfiles_run
      The status should equal 1
      The stdout should not include 'login shell'
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   login shell: could not read it (got 'No such key: UserShell') — run dscl . -read /Users/\$USER UserShell, check what it prints, then re-run"
    End

    It 'dscl fails with no output: one FAIL; the line never shows the account name'
      : > $WORK/dscl-broken
      When call mod_dotfiles_run
      The status should equal 1
      The stderr should include "login shell: could not read it (got '')"
      The stderr should not include "/Users/$USERNAME"
      The stdout should include 'finish — 2 changed · 0 ok · 1 failed'
    End

    It 'reads only the UserShell of the account running the stage'
      dscl_calls() { mod_dotfiles_run > /dev/null; print -r -- "$(<$WORK/dscl-calls)" }
      When call dscl_calls
      The stdout should equal ". -read /Users/$USERNAME UserShell"
    End

    It 'check mode, /bin/zsh: the same OK line, because the check only reads'
      CHECK_MODE=1
      When call mod_dotfiles_run
      The status should equal 0
      The line 4 of stdout should equal "$SHELL_OK"
      The value "$(counts)" should equal 'ok=1 changed=0 would_change=2 failed=0'
    End

    It 'check mode, another shell: the same FAIL as a normal run, never DIFF'
      CHECK_MODE=1
      shell_shows bash
      When call mod_dotfiles_run
      The status should equal 1
      The stdout should not include 'login shell'
      The stderr should equal '10:41:02  FAIL     [dotfiles]                   login shell: /bin/bash, expected /bin/zsh — chsh -s /bin/zsh, then re-run'
    End
  End

  Describe '_dotfiles_shell_state (pure)'
    state_of_fixture() { _dotfiles_shell_state "$(<$DSCL_FIXTURES/usershell-$1.txt)" && print -r -- $REPLY }

    Describe 'reads the path from a fixture'
      Parameters
        zsh-captured-27.2.1  /bin/zsh
        bash                 /bin/bash
        homebrew-zsh         /opt/homebrew/bin/zsh
      End

      It "reads $2 from fixture $1"
        When call state_of_fixture $1
        The status should be success
        The stdout should equal $2
      End
    End

    Describe 'rejects anything else'
      Parameters
        ''
        'UserShell:'
        'UserShell: '
        'UserShell: bin/zsh'
        'UserShell:/bin/zsh'
        'UserShell: /bin/zsh extra'
        $'UserShell: /bin/zsh\nUserShell: /bin/bash'
        $'UserShell:\n /bin/zsh'
        'No such key: UserShell'
      End

      It "rejects [$1]"
        When call _dotfiles_shell_state "$1"
        The status should be failure
        The variable REPLY should equal ''
      End
    End
  End

  Describe 'conventions'
    It 'uses the -f shebang (DEC-18)'
      The line 1 of contents of file "$SHELLSPEC_PROJECT_ROOT/modules/dotfiles.zsh" should equal '#!/bin/zsh -f'
    End

    It 'reads the real dscl by default'
      default_dscl() { /bin/zsh -f -c "unset DOTFILES_DSCL; source ${(q)SHELLSPEC_PROJECT_ROOT}/modules/dotfiles.zsh; print -r -- \$DOTFILES_DSCL" }
      When call default_dscl
      The stdout should equal '/usr/bin/dscl'
    End

    It 'needs no root: the module never calls sudo (architecture §4)'
      root_calls() { grep -c -E 'DOTFILES_SUDO|sudo_acquire' $SHELLSPEC_PROJECT_ROOT/modules/dotfiles.zsh }
      When call root_calls
      The stdout should equal 0
      The status should be failure
    End

    It 'names no dotfile: the list lives only in home/ (NFR-4)'
      files_named() { grep -c -E 'zshrc|uv\.toml|mise' $SHELLSPEC_PROJECT_ROOT/modules/dotfiles.zsh }
      When call files_named
      The stdout should equal 0
      The status should be failure
    End
  End
End
