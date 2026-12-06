
# Fixture tests for lib/sudo.zsh (ADR-0008; FR-2.3, FR-15.8).
# sudo is replaced by the stand-in from tests/support/sudo_stub.zsh, with a
# one-second refresh, so every path runs in seconds and touches nothing.

Describe 'lib/sudo.zsh'
  Include "$SHELLSPEC_PROJECT_ROOT/tests/support/sudo_stub.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/sudo.zsh"

  STUB_DIR="$SHELLSPEC_TMPBASE/sudo-stub"

  setup() {
    rm -rf $STUB_DIR
    write_sudo_stub $STUB_DIR
    DOTFILES_SUDO=$STUB_DIR/sudo
    DOTFILES_SUDO_REFRESH=1
    _SUDO_KEEPALIVE_PID=''
  }
  BeforeEach 'setup'
  AfterEach 'sudo_keepalive_stop'

  # Waits a little over the given number of refresh intervals.
  wait_intervals() { sleep $(( $1 + 0.5 )) }
  refreshes() { grep -c -x -- '-n -v' $STUB_DIR/calls 2>/dev/null || print 0 }

  Describe 'defaults'
    It 'uses /usr/bin/sudo and a 60-second refresh when nothing overrides them'
      defaults() { /bin/zsh -f -c "unset DOTFILES_SUDO DOTFILES_SUDO_REFRESH; source ${(q)SHELLSPEC_PROJECT_ROOT}/lib/sudo.zsh; print -r -- \$DOTFILES_SUDO \$DOTFILES_SUDO_REFRESH" }
      When call defaults
      The stdout should equal '/usr/bin/sudo 60'
    End
  End

  Describe 'sudo_ticket_live'
    It 'succeeds when a ticket is valid, without prompting'
      : > $STUB_DIR/ticket
      When call sudo_ticket_live
      The status should be success
      The contents of file "$STUB_DIR/calls" should equal '-n -v'
    End

    It 'fails when no ticket is valid, and prints nothing'
      When call sudo_ticket_live
      The status should be failure
      The stdout should equal ''
      The stderr should equal ''
    End
  End

  Describe 'sudo_acquire (FR-2.3, FR-15.8)'
    It 'ticket granted: calls sudo -v once and nothing else'
      When call sudo_acquire
      The status should be success
      The contents of file "$STUB_DIR/calls" should equal '-v'
      The path "$STUB_DIR/ticket" should be file
    End

    It "ticket refused: fails, and sudo's own message reaches the terminal unchanged"
      : > $STUB_DIR/refuse
      When call sudo_acquire
      The status should be failure
      The stdout should equal ''
      The stderr should equal 'Sorry, try again.'
    End

    It 'leaves stdin to sudo: what the user types never passes through our code'
      : > $STUB_DIR/read-stdin
      Data 'typed-at-the-prompt'
      When call sudo_acquire
      The status should be success
      The contents of file "$STUB_DIR/stdin" should equal 'typed-at-the-prompt'
      The stdout should equal ''
      The stderr should equal ''
    End
  End

  Describe 'keep-alive loop (ADR-0008)'
    It 'refreshes the ticket without prompting, once per interval'
      : > $STUB_DIR/ticket
      started() { sudo_keepalive_start; wait_intervals 2; refreshes }
      When call started
      The stdout should equal 2
      The contents of file "$STUB_DIR/calls" should equal "-n -v${SHELLSPEC_LF}-n -v"
    End

    It 'stops at sudo_keepalive_stop and leaves no process behind'
      : > $STUB_DIR/ticket
      stopped() {
        sudo_keepalive_start
        local pid=$_SUDO_KEEPALIVE_PID
        print -r -- "before=$(loop_state $pid)"
        sudo_keepalive_stop
        print -r -- "after=$(loop_state $pid) pid=[$_SUDO_KEEPALIVE_PID]"
      }
      When call stopped
      The line 1 of stdout should equal 'before=running'
      The line 2 of stdout should equal 'after=gone pid=[]'
    End

    It 'ends by itself when a refresh fails, as after Homebrew resets the ticket'
      ended() {
        sudo_keepalive_start
        local pid=$_SUDO_KEEPALIVE_PID
        wait_intervals 1
        print -r -- "$(loop_state $pid) refreshes=$(refreshes)"
      }
      When call ended
      The stdout should equal 'gone refreshes=1'
    End

    It 'ends by itself when the run is gone without stopping it'
      : > $STUB_DIR/ticket
      orphaned() {
        local lib=$SHELLSPEC_PROJECT_ROOT/lib/sudo.zsh pid
        # The inner shell starts the loop and exits at once, with no trap.
        pid=$(DOTFILES_SUDO=$DOTFILES_SUDO DOTFILES_SUDO_REFRESH=1 \
          /bin/zsh -f -c "source ${(q)lib}; sudo_keepalive_start; print -r -- \$_SUDO_KEEPALIVE_PID")
        print -r -- "start=$(loop_state $pid)"
        wait_intervals 1
        print -r -- "later=$(loop_state $pid)"
      }
      When call orphaned
      The line 1 of stdout should equal 'start=running'
      The line 2 of stdout should equal 'later=gone'
    End

    It 'a second start replaces the first loop'
      : > $STUB_DIR/ticket
      restarted() {
        sudo_keepalive_start
        local first=$_SUDO_KEEPALIVE_PID
        sudo_keepalive_start
        print -r -- "first=$(loop_state $first) second=$(loop_state $_SUDO_KEEPALIVE_PID)"
      }
      When call restarted
      The stdout should equal 'first=gone second=running'
    End

    It 'stop without a loop does nothing'
      When call sudo_keepalive_stop
      The status should be success
      The stderr should equal ''
    End
  End

  Describe 'conventions'
    It 'uses the -f shebang (DEC-18)'
      The line 1 of contents of file "$SHELLSPEC_PROJECT_ROOT/lib/sudo.zsh" should equal '#!/bin/zsh -f'
    End
  End
End