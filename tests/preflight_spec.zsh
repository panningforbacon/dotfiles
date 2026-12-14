# Fixture tests for modules/preflight.zsh (FR-2.1, FR-2.2, FR-2.3, NFR-5, CR-1).
# The real lib/log.zsh and lib/sudo.zsh are loaded, so lines and counters
# are tested end to end; only the clock, the two probes and sudo are
# stubbed. Fixture origins are listed in tests/fixtures/README.md.

Describe 'modules/preflight.zsh'
  Include "$SHELLSPEC_PROJECT_ROOT/tests/support/sudo_stub.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/log.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/sudo.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/modules/preflight.zsh"

  FIXTURES="$SHELLSPEC_PROJECT_ROOT/tests/fixtures"
  STUB_DIR="$SHELLSPEC_TMPBASE/preflight-sudo"

  _log_now() { REPLY=10:41:02 }
  # $(<file) reads a file without spawning cat and, like any command
  # substitution, drops the trailing newline, as the real probes do.
  _preflight_probe_arm64()           { REPLY=$(<$FIXTURES/sysctl/$SYSCTL_FIXTURE.txt) }
  _preflight_probe_product_version() { REPLY=$(<$FIXTURES/sw_vers/$SW_VERS_FIXTURE.txt) }

  counts() {
    print -r -- "ok=${LOG_COUNTS[preflight:ok]:-0} changed=${LOG_COUNTS[preflight:changed]:-0}" \
      "would_change=${LOG_COUNTS[preflight:would_change]:-0} failed=${LOG_COUNTS[preflight:failed]:-0}"
  }

  # Defaults describe Apple Silicon on the verified tier, no sudo ticket yet,
  # and sudo accepts the password. The tolerated tier has its own examples.
  setup() {
    unset NO_COLOR CHECK_MODE
    LOG_MODULE=provision; LOG_COUNTS=()
    SYSCTL_FIXTURE=arm64-apple-silicon
    SW_VERS_FIXTURE=27.0
    rm -rf $STUB_DIR
    write_sudo_stub $STUB_DIR
    DOTFILES_SUDO=$STUB_DIR/sudo
    DOTFILES_SUDO_REFRESH=60
    _SUDO_KEEPALIVE_PID=''
  }
  BeforeEach 'setup'
  AfterEach 'sudo_keepalive_stop'

  Describe '_preflight_macos_major (pure)'
    major_of_fixture() { _preflight_macos_major "$(<$FIXTURES/sw_vers/$1.txt)" && print -r -- $REPLY }

    # Parameters apply to nested groups too, so each table has its own group.
    Describe 'reads the major version from a fixture'
      Parameters
        27.0              27
        27.0.1            27
        26.3.1            26
        15.7.1            15
        28.0              28
        captured-dev-mac  26
        captured-27.2.1   27
      End

      It "reads major $2 from fixture $1"
        When call major_of_fixture $1
        The status should be success
        The stdout should equal $2
      End
    End

    Describe 'rejects what is not a dotted number'
      Parameters
        ''
        'macOS 27.0'
        '27.'
        '.5'
        '27.0 beta'
        '27,0'
        $'27.0\n28.0'
      End

      It "rejects '$1'"
        When call _preflight_macos_major "$1"
        The status should be failure
        The variable REPLY should equal ''
      End
    End
  End

  Describe '_preflight_macos_tier (pure)'
    tier_of() { _preflight_macos_tier $1; print -r -- $REPLY }

    Parameters
      27  verified
      26  tolerated
      15  unsupported
      28  unsupported
      2   unsupported
      270 unsupported
    End

    It "puts major $1 in tier $2"
      When call tier_of $1
      The stdout should equal $2
    End
  End

  Describe '_preflight_is_arm64 (pure)'
    is_arm64_fixture() { _preflight_is_arm64 "$(<$FIXTURES/sysctl/$1.txt)" }

    It 'accepts Apple Silicon'
      When call is_arm64_fixture arm64-apple-silicon
      The status should be success
    End

    It 'accepts the capture from the development Mac'
      When call is_arm64_fixture arm64-captured-dev-mac
      The status should be success
    End

    It 'accepts the macOS 27 capture'
      When call is_arm64_fixture arm64-captured-27.2.1
      The status should be success
    End

    It 'rejects Intel, where the key is absent and stdout is empty'
      When call is_arm64_fixture arm64-intel
      The status should be failure
    End

    It 'rejects any answer other than 1'
      When call _preflight_is_arm64 0
      The status should be failure
    End
  End

  Describe 'mod_preflight_run'
    It 'macOS 27 on Apple Silicon: two OK lines, the password prompt, returns 0 (FR-2.1 to FR-2.3)'
      When call mod_preflight_run
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ▶        [preflight]                  start'
      The line 2 of stdout should equal '10:41:02  OK       [preflight]                  Apple Silicon: arm64 — supported'
      The line 3 of stdout should equal '10:41:02  OK       [preflight]                  macOS: 27.0 — verified tier'
      The line 4 of stdout should equal '10:41:02  ACTION   [preflight]                  admin password: type your Mac password at the prompt below.'
      The line 5 of stdout should equal '10:41:02  OK       [preflight]                  admin password: accepted — sudo ticket kept valid for this run'
      The line 6 of stdout should equal '10:41:02  ■        [preflight]                  finish — 0 changed · 3 ok · 0 failed'
      The stderr should equal ''
      The value "$(counts)" should equal 'ok=3 changed=0 would_change=0 failed=0'
    End

    It 'macOS 26: WARN that the version is unverified, then continues (CR-1)'
      SW_VERS_FIXTURE=26.3.1
      When call mod_preflight_run
      The status should equal 0
      The line 3 of stdout should equal '10:41:02  WARN     [preflight]                  macOS: 26.3.1 is in the tolerated tier — unverified, continuing'
      The stderr should equal ''
      The value "$(counts)" should equal 'ok=2 changed=0 would_change=0 failed=0'
    End

    It 'macOS 15: FAIL with the update remedy, returns 2 (FR-2.2)'
      SW_VERS_FIXTURE=15.7.1
      When call mod_preflight_run
      The status should equal 2
      The stderr should equal '10:41:02  FAIL     [preflight]                  macOS: expected 26 or 27, found 15.7.1 — update macOS in System Settings, then re-run'
      The stdout should include 'Apple Silicon: arm64 — supported'
      The stdout should include 'finish — 0 changed · 1 ok · 1 failed'
    End

    It 'macOS 28: FAIL without the update remedy, returns 2 (FR-2.2)'
      SW_VERS_FIXTURE=28.0
      When call mod_preflight_run
      The status should equal 2
      The stderr should equal '10:41:02  FAIL     [preflight]                  macOS: expected 26 or 27, found 28.0 — this macOS is newer than the project supports; it has to be verified first (see the README)'
      The stdout should include 'finish — 0 changed · 1 ok · 1 failed'
    End

    It 'unreadable sw_vers output: FAIL naming what was read, returns 2'
      _preflight_probe_product_version() { REPLY='' }
      When call mod_preflight_run
      The status should equal 2
      The stderr should include "macOS: could not read a version from sw_vers (got '') — run /usr/bin/sw_vers -productVersion"
      The stdout should include 'finish — 0 changed · 1 ok · 1 failed'
    End

    It 'Intel: FAIL naming the hardware, returns 2 (FR-2.1)'
      SYSCTL_FIXTURE=arm64-intel
      When call mod_preflight_run
      The status should equal 2
      The stderr should equal '10:41:02  FAIL     [preflight]                  Apple Silicon: expected arm64, found Intel — this project supports Apple Silicon only'
      The stdout should include 'macOS: 27.0 — verified tier'
    End

    It 'Intel on macOS 15: reports both reasons in one run'
      SYSCTL_FIXTURE=arm64-intel; SW_VERS_FIXTURE=15.7.1
      When call mod_preflight_run
      The status should equal 2
      The line 1 of stderr should include 'Apple Silicon: expected arm64, found Intel'
      The line 2 of stderr should include 'macOS: expected 26 or 27, found 15.7.1'
      The stdout should include 'finish — 0 changed · 0 ok · 2 failed'
    End

    Describe 'in check mode: a refusal stays a FAIL, never a DIFF (architecture §6)'
      It 'Intel still fails and returns 2'
        CHECK_MODE=1; SYSCTL_FIXTURE=arm64-intel
        When call mod_preflight_run
        The status should equal 2
        The stderr should include 'FAIL     [preflight]                  Apple Silicon: expected arm64, found Intel'
        The stdout should not include 'DIFF'
      End

      It 'an unsupported macOS still fails and returns 2'
        CHECK_MODE=1; SW_VERS_FIXTURE=15.7.1
        When call mod_preflight_run
        The status should equal 2
        The stderr should include 'FAIL     [preflight]                  macOS: expected 26 or 27, found 15.7.1'
        The stdout should not include 'DIFF'
      End

      It 'a supported Mac passes both checks as in a normal run'
        CHECK_MODE=1
        When call mod_preflight_run
        The status should equal 0
        The stdout should include 'finish — 0 changed · 2 ok · 0 failed'
      End
    End

    Describe 'admin password (FR-2.3, ADR-0008)'
      It 'asks sudo once, after both checks pass, and starts the keep-alive'
        started() { mod_preflight_run; print -r -- "loop=$(loop_state $_SUDO_KEEPALIVE_PID)" }
        When call started
        The status should equal 0
        The line 4 of stdout should include 'ACTION   [preflight]                  admin password:'
        The line 7 of stdout should equal 'loop=running'
        The contents of file "$STUB_DIR/calls" should equal "-n -v${SHELLSPEC_LF}-v"
      End

      It 'reuses a valid ticket: no ACTION line and no prompt'
        : > $STUB_DIR/ticket
        When call mod_preflight_run
        The status should equal 0
        The line 4 of stdout should equal '10:41:02  OK       [preflight]                  admin password: existing sudo ticket still valid — not asked again'
        The stdout should not include 'ACTION'
        The stdout should include 'finish — 0 changed · 3 ok · 0 failed'
        The contents of file "$STUB_DIR/calls" should equal '-n -v'
        The variable _SUDO_KEEPALIVE_PID should be present
      End

      It "refused: one FAIL with the remedy after sudo's own message, returns 2, no keep-alive"
        : > $STUB_DIR/refuse
        When call mod_preflight_run
        The status should equal 2
        The line 1 of stderr should equal 'Sorry, try again.'
        The line 2 of stderr should equal '10:41:02  FAIL     [preflight]                  admin password: sudo refused it — check the password, and that this account is an administrator in System Settings → Users & Groups, then re-run'
        The lines of stderr should equal 2
        The stdout should include 'finish — 0 changed · 2 ok · 1 failed'
        The variable _SUDO_KEEPALIVE_PID should equal ''
      End

      Describe 'an unsupported Mac is never asked'
        Parameters
          arm64-intel          27.0
          arm64-apple-silicon  15.7.1
          arm64-apple-silicon  28.0
        End

        It "sysctl $1, macOS $2: sudo is not called"
          SYSCTL_FIXTURE=$1; SW_VERS_FIXTURE=$2
          When call mod_preflight_run
          The status should equal 2
          The stdout should not include 'admin password'
          The stderr should not include 'admin password'
          The path "$STUB_DIR/calls" should not be exist
        End
      End

      It 'check mode: one NOTE, sudo is not called, no keep-alive'
        CHECK_MODE=1
        When call mod_preflight_run
        The status should equal 0
        The line 4 of stdout should equal '10:41:02  NOTE     [preflight]                  admin password: not requested in check mode'
        The lines of stdout should equal 5
        The path "$STUB_DIR/calls" should not be exist
        The variable _SUDO_KEEPALIVE_PID should equal ''
      End
    End

    Describe 'changes nothing (FR-2)'
      # With an empty PATH and both probes stubbed, any command the stage
      # tried to run, other than a builtin or sudo, would fail and show up
      # in stderr. The stage runs in a subshell, so it stops its own loop.
      run_with_empty_path() { ( path=(); mod_preflight_run; local rc=$?; sudo_keepalive_stop; return $rc ) }

      It 'runs no command besides its two probes and sudo'
        When call run_with_empty_path
        The status should equal 0
        The stdout should include 'finish — 0 changed · 3 ok · 0 failed'
        The stderr should equal ''
      End
    End
  End

  Describe 'conventions'
    It 'uses the -f shebang (DEC-18)'
      The line 1 of contents of file "$SHELLSPEC_PROJECT_ROOT/modules/preflight.zsh" should equal '#!/bin/zsh -f'
    End
  End
End