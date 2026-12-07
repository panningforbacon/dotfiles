# Fixture tests for modules/security.zsh (FR-5.2, FR-14, FR-15.1, FR-16.1,
# CR-5, CR-18, ADR-0004, ADR-0008).
# The real lib/log.zsh, lib/converge.zsh and lib/sudo.zsh are loaded, so
# lines and counters are tested end to end. The clock, sudo and the firewall
# tool are stubbed: the firewall stand-in keeps its state in a file and
# answers --getglobalstate from it. Fixture origins are listed in
# tests/fixtures/README.md.

Describe 'modules/security.zsh'
  Include "$SHELLSPEC_PROJECT_ROOT/tests/support/sudo_stub.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/log.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/converge.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/sudo.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/modules/security.zsh"

  FIXTURES="$SHELLSPEC_PROJECT_ROOT/tests/fixtures/socketfilterfw"
  WORK="$SHELLSPEC_TMPBASE/security"

  _log_now() { REPLY=10:41:02 }

  # The stand-in for socketfilterfw. --setglobalstate on switches the stored
  # state to the "on" fixture, unless the file `stuck` exists: then the
  # command succeeds without the effect.
  write_fw_stub() {
    print -r -- "#!/bin/zsh -f
dir=\${0:A:h}
print -r -- \"\$*\" >> \$dir/fw-calls
case \"\$*\" in
  (--getglobalstate)
    print -r -- \"\$(<\$dir/fw-state)\"
    ;;
  (--setglobalstate\\ on)
    [[ -e \$dir/stuck ]] || print -r -- \"\$(<${(q)FIXTURES}/getglobalstate-on.txt)\" > \$dir/fw-state
    print -r -- \"\$(<${(q)FIXTURES}/getglobalstate-on.txt)\"
    ;;
  (*)
    exit 64
    ;;
esac" > $WORK/socketfilterfw
    chmod +x $WORK/socketfilterfw
  }

  # firewall_shows <fixture name>: what --getglobalstate prints next.
  firewall_shows() { cp $FIXTURES/getglobalstate-$1.txt $WORK/fw-state }
  firewall_state() { print -r -- "$(<$WORK/fw-state)" }
  fixture_text() { print -r -- "$(<$FIXTURES/getglobalstate-$1.txt)" }

  counts() {
    print -r -- "ok=${LOG_COUNTS[security:ok]:-0} changed=${LOG_COUNTS[security:changed]:-0}" \
      "would_change=${LOG_COUNTS[security:would_change]:-0} failed=${LOG_COUNTS[security:failed]:-0}"
  }

  REMEDY='re-run; if it fails again, turn the firewall on in System Settings → Network → Firewall'

  # Defaults describe the development Mac as captured: firewall off, and a
  # valid sudo ticket from preflight.
  setup() {
    unset NO_COLOR CHECK_MODE
    LOG_MODULE=provision; LOG_COUNTS=()
    rm -rf $WORK
    mkdir -p $WORK
    write_sudo_stub $WORK/sudo-stub
    : > $WORK/sudo-stub/ticket
    DOTFILES_SUDO=$WORK/sudo-stub/sudo
    write_fw_stub
    DOTFILES_SOCKETFILTERFW=$WORK/socketfilterfw
    firewall_shows off-captured-26.6.2
  }
  BeforeEach 'setup'

  Describe '_security_firewall_state (pure)'
    state_of_fixture() { _security_firewall_state "$(<$FIXTURES/getglobalstate-$1.txt)" && print -r -- $REPLY }

    # Parameters apply to nested groups too, so each table has its own group.
    Describe 'reads the state from a fixture'
      Parameters
        off-captured-26.6.2  off
        on                   on
        block-all            strict
      End

      It "reads $2 from fixture $1"
        When call state_of_fixture $1
        The status should be success
        The stdout should equal $2
      End
    End

    It 'rejects the unrecognized fixture'
      When call state_of_fixture unrecognized
      The status should be failure
      The stdout should equal ''
    End

    Describe 'rejects what is not one state line'
      Parameters
        ''
        'Firewall is enabled. (State = 3)'
        'Firewall is enabled. (State = )'
        'Firewall is enabled. (State = 1) '
        'Firewall: on (State = 1)'
        $'Firewall is enabled. (State = 1)\nFirewall is enabled. (State = 1)'
      End

      It "rejects '$1'"
        When call _security_firewall_state "$1"
        The status should be failure
        The variable REPLY should equal ''
      End
    End
  End

  Describe 'mod_security_run'
    It 'off: turns it on through sudo -n, then one CHANGED line after the read-back (FR-5.2, CR-18)'
      When call mod_security_run
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ▶        [security]        start'
      The line 2 of stdout should equal '10:41:02  CHANGED  [security]        Application firewall: turned on — verified'
      The line 3 of stdout should equal '10:41:02  ■        [security]        finish — 1 changed · 0 ok · 0 failed'
      The lines of stdout should equal 3
      The stderr should equal ''
      The contents of file "$WORK/sudo-stub/calls" should equal "-n $WORK/socketfilterfw --setglobalstate on"
      The value "$(firewall_state)" should equal 'Firewall is enabled. (State = 1)'
    End

    It 'on: one OK line, and apply is never called (FR-14.1)'
      firewall_shows on
      When call mod_security_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  OK       [security]        Application firewall: already on — skipping'
      The lines of stdout should equal 3
      The path "$WORK/sudo-stub/calls" should not be exist
    End

    It 'block all incoming counts as on and is left alone (FR-14.2)'
      firewall_shows block-all
      When call mod_security_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  OK       [security]        Application firewall: already on, blocking all incoming — skipping'
      The path "$WORK/sudo-stub/calls" should not be exist
      The value "$(firewall_state)" should equal "$(fixture_text block-all)"
    End

    It 'check mode, off: one DIFF line, sudo never called, nothing changed (CR-5, FR-16.1)'
      CHECK_MODE=1
      When call mod_security_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  DIFF     [security]        Application firewall: off — would change'
      The lines of stdout should equal 3
      The stderr should equal ''
      The path "$WORK/sudo-stub/calls" should not be exist
      The value "$(firewall_state)" should equal 'Firewall is disabled. (State = 0)'
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=1 failed=0'
    End

    It 'unrecognized output: one FAIL quoting it, with a remedy; nothing applied (FR-15.1)'
      firewall_shows unrecognized
      When call mod_security_run
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [security]        Application firewall: could not read the state (got 'Firewall is enabled.') — run $WORK/socketfilterfw --getglobalstate and check what it prints"
      The line 2 of stdout should equal '10:41:02  ■        [security]        finish — 0 changed · 0 ok · 1 failed'
      The lines of stdout should equal 2
      The path "$WORK/sudo-stub/calls" should not be exist
    End

    It 'unrecognized output in check mode: the same FAIL, never a DIFF'
      CHECK_MODE=1
      firewall_shows unrecognized
      When call mod_security_run
      The status should equal 1
      The stdout should not include 'DIFF'
      The stderr should include 'could not read the state'
    End

    It 'unrecognized output over several lines stays on one FAIL line'
      print -r -- $'line one\nline two' > $WORK/fw-state
      When call mod_security_run
      The status should equal 1
      The lines of stderr should equal 1
      The stderr should include "(got 'line one; line two')"
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
    End

    It 'no sudo ticket: FAIL with sudo'"'"'s message, never a prompt; still off (ADR-0008)'
      rm $WORK/sudo-stub/ticket
      When call mod_security_run
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [security]        Application firewall: sudo: a password is required — $REMEDY"
      The contents of file "$WORK/sudo-stub/calls" should equal "-n $WORK/socketfilterfw --setglobalstate on"
      The value "$(firewall_state)" should equal 'Firewall is disabled. (State = 0)'
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
    End

    It 'apply succeeds without the effect: FAIL from the read-back, never CHANGED (CR-18)'
      : > $WORK/stuck
      When call mod_security_run
      The status should equal 1
      The stdout should not include 'CHANGED'
      The stderr should equal "10:41:02  FAIL     [security]        Application firewall: expected on, found off — $REMEDY"
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
    End

    It 'a second consecutive run changes nothing (M3)'
      run_twice() { mod_security_run > /dev/null; mod_security_run }
      When call run_twice
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  OK       [security]        Application firewall: already on — skipping'
      The line 3 of stdout should equal '10:41:02  ■        [security]        finish — 0 changed · 1 ok · 0 failed'
      The contents of file "$WORK/sudo-stub/calls" should equal "-n $WORK/socketfilterfw --setglobalstate on"
    End
  End

  Describe 'conventions'
    It 'uses the -f shebang (DEC-18)'
      The line 1 of contents of file "$SHELLSPEC_PROJECT_ROOT/modules/security.zsh" should equal '#!/bin/zsh -f'
    End

    It 'reads the real tool by default'
      default_tool() { /bin/zsh -f -c "unset DOTFILES_SOCKETFILTERFW; source ${(q)SHELLSPEC_PROJECT_ROOT}/modules/security.zsh; print -r -- \$DOTFILES_SOCKETFILTERFW" }
      When call default_tool
      The stdout should equal '/usr/libexec/ApplicationFirewall/socketfilterfw'
    End
  End
End
