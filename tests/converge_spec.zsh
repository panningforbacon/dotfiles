# Fixture tests for lib/converge.zsh (docs/architecture.md §6, PRD §8.5).
# The real lib/log.zsh is loaded, so line format and counters are tested end
# to end; only the clock and the three item functions are stubbed.

Describe 'lib/converge.zsh'
  Include "$SHELLSPEC_PROJECT_ROOT/lib/log.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/converge.zsh"

  _log_now() { REPLY=10:41:02 }

  # converge runs each function in a subshell, so an array would lose the
  # record of calls; a file survives the subshell.
  CALLS="$SHELLSPEC_TMPBASE/converge-calls"

  stub_check()  { print -r -- "check ${(j:|:)@}"  >> $CALLS; print -r -- "$CHECK_SAYS";  return $CHECK_RC }
  stub_apply()  { print -r -- "apply ${(j:|:)@}"  >> $CALLS; print -r -- "$APPLY_SAYS";  return $APPLY_RC }
  stub_verify() { print -r -- "verify ${(j:|:)@}" >> $CALLS; print -r -- "$VERIFY_SAYS"; return $VERIFY_RC }

  item() {
    converge 'Screenshots folder' present 'move the file aside, then re-run' \
      stub_check stub_apply stub_verify /tmp/shots
  }

  counts() {
    print -r -- "ok=${LOG_COUNTS[dotfiles:ok]:-0} changed=${LOG_COUNTS[dotfiles:changed]:-0}" \
      "would_change=${LOG_COUNTS[dotfiles:would_change]:-0} failed=${LOG_COUNTS[dotfiles:failed]:-0}"
  }

  # Defaults describe a missing item whose apply and verify both succeed.
  setup() {
    unset NO_COLOR CHECK_MODE
    LOG_MODULE=dotfiles; LOG_COUNTS=()
    : > $CALLS
    CHECK_SAYS=missing;  CHECK_RC=1
    APPLY_SAYS=created;  APPLY_RC=0
    VERIFY_SAYS=present; VERIFY_RC=0
  }
  BeforeEach 'setup'

  Describe 'the five outcomes'
    It 'OK: already in the desired state, apply never called (FR-14.1)'
      CHECK_SAYS=present; CHECK_RC=0
      When call item
      The status should be success
      The stdout should equal '10:41:02  OK       [dotfiles]                   Screenshots folder: already present — skipping'
      The stderr should equal ''
      The contents of file "$CALLS" should equal 'check /tmp/shots'
      The value "$(counts)" should equal 'ok=1 changed=0 would_change=0 failed=0'
    End

    It 'DIFF: differs in check mode, apply never called (FR-16.1)'
      CHECK_MODE=1
      When call item
      The status should be success
      The stdout should equal '10:41:02  DIFF     [dotfiles]                   Screenshots folder: missing — would change'
      The stderr should equal ''
      The contents of file "$CALLS" should equal 'check /tmp/shots'
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=1 failed=0'
    End

    It 'CHANGED: printed only after the read-back confirms (CR-18)'
      When call item
      The status should be success
      The stdout should equal '10:41:02  CHANGED  [dotfiles]                   Screenshots folder: created — verified'
      The stderr should equal ''
      The contents of file "$CALLS" should equal "check /tmp/shots
apply /tmp/shots
verify /tmp/shots"
      The value "$(counts)" should equal 'ok=0 changed=1 would_change=0 failed=0'
    End

    It 'FAIL on apply: names what failed and the remedy; verify never called (FR-15.1)'
      stub_apply() { print -r -- "apply ${(j:|:)@}" >> $CALLS; print -u2 -r -- 'mkdir: /tmp/shots: File exists'; return 1 }
      When call item
      The status should be failure
      The stdout should equal ''
      The stderr should equal '10:41:02  FAIL     [dotfiles]                   Screenshots folder: mkdir: /tmp/shots: File exists — move the file aside, then re-run'
      The contents of file "$CALLS" should equal "check /tmp/shots
apply /tmp/shots"
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=1'
    End

    It 'FAIL on verify: expected and found values, never CHANGED (FR-15.1, FR-10.2)'
      VERIFY_SAYS=file; VERIFY_RC=1
      When call item
      The status should be failure
      The stdout should equal ''
      The stderr should equal '10:41:02  FAIL     [dotfiles]                   Screenshots folder: expected present, found file — move the file aside, then re-run'
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=1'
    End
  End

  Describe 'check mode'
    It 'still reports OK when nothing differs'
      CHECK_MODE=1; CHECK_SAYS=present; CHECK_RC=0
      When call item
      The stdout should equal '10:41:02  OK       [dotfiles]                   Screenshots folder: already present — skipping'
      The contents of file "$CALLS" should equal 'check /tmp/shots'
    End

    It 'is off when CHECK_MODE is 0'
      CHECK_MODE=0
      When call item
      The stdout should include 'CHANGED'
    End

    It 'treats any other non-empty value as on, so a typo changes nothing'
      CHECK_MODE=yes
      When call item
      The stdout should include 'DIFF'
      The contents of file "$CALLS" should equal 'check /tmp/shots'
    End
  End

  Describe 'captured output'
    It 'joins multi-line output into one line'
      APPLY_SAYS=$'line one\nline two'; APPLY_RC=1
      When call item
      The status should be failure
      The stdout should equal ''
      The stderr should equal '10:41:02  FAIL     [dotfiles]                   Screenshots folder: line one; line two — move the file aside, then re-run'
    End

    It 'names the apply function and its exit code when it printed nothing'
      stub_apply() { return 3 }
      When call item
      The status should be failure
      The stdout should equal ''
      The stderr should equal '10:41:02  FAIL     [dotfiles]                   Screenshots folder: stub_apply exited 3 — move the file aside, then re-run'
    End

    It 'passes every extra argument, unsplit, to all three functions'
      multi_arg_item() { converge s d r stub_check stub_apply stub_verify 'a b' c }
      When call multi_arg_item
      The stdout should equal '10:41:02  CHANGED  [dotfiles]                   s: created — verified'
      The contents of file "$CALLS" should equal "check a b|c
apply a b|c
verify a b|c"
    End
  End

  Describe 'passthrough (CR-10, FR-15.4)'
    # The apply stand-in prints like brew bundle does: progress on stdout,
    # warnings on stderr. ShellSpec captures converge's streams, so this
    # output is what would have reached the terminal.
    noisy_apply() {
      print -r -- "apply ${(j:|:)@}" >> $CALLS
      print -r -- '==> Downloading ripgrep'
      print -r -- '==> Installing ripgrep'
      print -u2 -r -- 'Warning: ripgrep is already installed'
      return $APPLY_RC
    }
    pt_item() {
      converge --passthrough 'Screenshots folder' present 'move the file aside, then re-run' \
        stub_check noisy_apply stub_verify /tmp/shots
    }
    PT_FAIL='Screenshots folder: noisy_apply exited 7, see its output above — move the file aside, then re-run'

    It 'CHANGED: apply output passes through as written, then one fixed line after the read-back'
      When call pt_item
      The status should be success
      The line 1 of stdout should equal '==> Downloading ripgrep'
      The line 2 of stdout should equal '==> Installing ripgrep'
      The line 3 of stdout should equal '10:41:02  CHANGED  [dotfiles]                   Screenshots folder: applied — verified'
      The lines of stdout should equal 3
      The stderr should equal 'Warning: ripgrep is already installed'
      The contents of file "$CALLS" should equal "check /tmp/shots
apply /tmp/shots
verify /tmp/shots"
      The value "$(counts)" should equal 'ok=0 changed=1 would_change=0 failed=0'
    End

    It 'OK: already in the desired state, apply never called (FR-14.1)'
      CHECK_SAYS=present; CHECK_RC=0
      When call pt_item
      The status should be success
      The stdout should equal '10:41:02  OK       [dotfiles]                   Screenshots folder: already present — skipping'
      The stderr should equal ''
      The contents of file "$CALLS" should equal 'check /tmp/shots'
    End

    It 'DIFF: check mode never runs apply; check output is still joined (FR-16.1)'
      CHECK_MODE=1; CHECK_SAYS=$'missing\nparent exists'
      When call pt_item
      The status should be success
      The stdout should equal '10:41:02  DIFF     [dotfiles]                   Screenshots folder: missing; parent exists — would change'
      The stderr should equal ''
      The contents of file "$CALLS" should equal 'check /tmp/shots'
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=1 failed=0'
    End

    It 'FAIL on apply: names the exit code and points at the output above; verify never called (FR-15.1)'
      APPLY_RC=7
      When call pt_item
      The status should be failure
      The stdout should equal $'==> Downloading ripgrep\n==> Installing ripgrep'
      The line 1 of stderr should equal 'Warning: ripgrep is already installed'
      The line 2 of stderr should equal "10:41:02  FAIL     [dotfiles]                   $PT_FAIL"
      The contents of file "$CALLS" should equal "check /tmp/shots
apply /tmp/shots"
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=1'
    End

    It 'FAIL on apply with no output: the same line'
      silent_apply() { return 7 }
      silent_item() {
        converge --passthrough 'Screenshots folder' present 'move the file aside, then re-run' \
          stub_check silent_apply stub_verify /tmp/shots
      }
      When call silent_item
      The status should be failure
      The stdout should equal ''
      The stderr should equal '10:41:02  FAIL     [dotfiles]                   Screenshots folder: silent_apply exited 7, see its output above — move the file aside, then re-run'
    End

    It 'FAIL on verify: expected and found values, joined; never CHANGED (FR-15.1)'
      VERIFY_SAYS=$'file\nnot a folder'; VERIFY_RC=1
      When call pt_item
      The status should be failure
      The stdout should equal $'==> Downloading ripgrep\n==> Installing ripgrep'
      The line 2 of stderr should equal '10:41:02  FAIL     [dotfiles]                   Screenshots folder: expected present, found file; not a folder — move the file aside, then re-run'
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=1'
    End

    It 'passes every extra argument, unsplit, to all three functions'
      pt_multi_arg_item() { converge --passthrough s d r stub_check stub_apply stub_verify 'a b' c }
      When call pt_multi_arg_item
      The line 2 of stdout should equal '10:41:02  CHANGED  [dotfiles]                   s: applied — verified'
      The contents of file "$CALLS" should equal "check a b|c
apply a b|c
verify a b|c"
    End

    # pty_converge <option>...
    # Runs one converge item in a new zsh inside a pseudo-terminal, so its
    # stdin, stdout and stderr really are a terminal. The apply reports which
    # of the three it found to be a terminal. Prints the item's lines.
    pty_converge() {
      emulate -L zsh
      zmodload zsh/zpty zsh/zselect
      local root=$SHELLSPEC_PROJECT_ROOT out='' chunk
      local -i i
      local inner="source ${(q)root}/lib/log.zsh; source ${(q)root}/lib/converge.zsh
_log_now() { REPLY=10:41:02 }; LOG_MODULE=dotfiles
ck() { print -r -- missing; return 1 }
vf() { print -r -- present }
ap() {
  local t0=no t1=no t2=no
  [[ -t 0 ]] && t0=yes; [[ -t 1 ]] && t1=yes; [[ -t 2 ]] && t2=yes
  print -r -- \"stdin=\$t0 stdout=\$t1 stderr=\$t2\"
}
converge $* probe present 'fix it' ck ap vf; print -r -- rc=\$?"
      zpty convpty "NO_COLOR=1 /bin/zsh -f -c ${(qq)inner}"
      # Read until the rc line appears, at most 10 s.
      for (( i = 0; i < 100; i++ )); do
        while zpty -r -t convpty chunk; do out+=$chunk; done
        [[ $out == *rc=<->* ]] && break
        zselect -t 10
      done
      zpty -d convpty
      print -rl -- ${(f)out//$'\r'/}
    }

    It 'at a terminal: apply gets the terminal on all three streams, uncaptured'
      When call pty_converge --passthrough
      The line 1 of stdout should equal 'stdin=yes stdout=yes stderr=yes'
      The line 2 of stdout should equal '10:41:02  CHANGED  [dotfiles]                   probe: applied — verified'
      The line 3 of stdout should equal 'rc=0'
    End

    It 'at a terminal, without the option: apply output is still captured into the line'
      When call pty_converge
      The line 1 of stdout should equal '10:41:02  CHANGED  [dotfiles]                   probe: stdin=yes stdout=no stderr=no — verified'
      The line 2 of stdout should equal 'rc=0'
    End
  End

  Describe 'format (ADR-0013)'
    # The formatter stand-in records its arguments and prints them as the
    # message, so each example shows what converge passed in.
    stub_format() {
      print -r -- "format ${(j:|:)@}" >> $CALLS
      print -r -- "<${(j:|:)@}>"
      return $FORMAT_RC
    }
    fmt_item() {
      converge --format stub_format 'Screenshots folder' present 'move the file aside, then re-run' \
        stub_check stub_apply stub_verify /tmp/shots
    }
    BeforeEach 'FORMAT_RC=0'

    It 'OK: the formatter gets ok and the check output; its line has no subject'
      CHECK_SAYS=present; CHECK_RC=0
      When call fmt_item
      The status should be success
      The stdout should equal '10:41:02  OK       [dotfiles]                   <ok|present|||/tmp/shots>'
      The stderr should equal ''
      The line 2 of contents of file "$CALLS" should equal 'format ok|present|||/tmp/shots'
      The value "$(counts)" should equal 'ok=1 changed=0 would_change=0 failed=0'
    End

    It 'DIFF: diff and the check output; apply never called (FR-16.1)'
      CHECK_MODE=1
      When call fmt_item
      The status should be success
      The stdout should equal '10:41:02  DIFF     [dotfiles]                   <diff|missing|||/tmp/shots>'
      The contents of file "$CALLS" should equal "check /tmp/shots
format diff|missing|||/tmp/shots"
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=1 failed=0'
    End

    It 'CHANGED: changed, with all three outputs, after the read-back (CR-18)'
      When call fmt_item
      The status should be success
      The stdout should equal '10:41:02  CHANGED  [dotfiles]                   <changed|missing|created|present|/tmp/shots>'
      The contents of file "$CALLS" should equal "check /tmp/shots
apply /tmp/shots
verify /tmp/shots
format changed|missing|created|present|/tmp/shots"
      The value "$(counts)" should equal 'ok=0 changed=1 would_change=0 failed=0'
    End

    It 'FAIL on apply: apply-failed with what apply printed, on stderr; verify never called'
      APPLY_SAYS='disk full'; APPLY_RC=1
      When call fmt_item
      The status should be failure
      The stdout should equal ''
      The stderr should equal '10:41:02  FAIL     [dotfiles]                   <apply-failed|missing|disk full||/tmp/shots>'
      The contents of file "$CALLS" should equal "check /tmp/shots
apply /tmp/shots
format apply-failed|missing|disk full||/tmp/shots"
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=1'
    End

    It 'FAIL on apply with no output: the result names the function and its exit code'
      stub_apply() { return 3 }
      When call fmt_item
      The status should be failure
      The stderr should equal '10:41:02  FAIL     [dotfiles]                   <apply-failed|missing|stub_apply exited 3||/tmp/shots>'
    End

    It 'FAIL on verify: verify-failed with all three outputs (FR-10.2)'
      VERIFY_SAYS=file; VERIFY_RC=1
      When call fmt_item
      The status should be failure
      The stdout should equal ''
      The stderr should equal '10:41:02  FAIL     [dotfiles]                   <verify-failed|missing|created|file|/tmp/shots>'
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=1'
    End

    It 'joins multi-line formatter output into one line'
      lines_format() { print -r -- one; print -r -- two }
      lines_item() { converge --format lines_format s d r stub_check stub_apply stub_verify }
      When call lines_item
      The stdout should equal '10:41:02  CHANGED  [dotfiles]                   one; two'
    End

    It 'passes every extra argument, unsplit, after the four it adds'
      multi_format_item() { converge --format stub_format s d r stub_check stub_apply stub_verify 'a b' c }
      When call multi_format_item
      The stdout should equal '10:41:02  CHANGED  [dotfiles]                   <changed|missing|created|present|a b|c>'
    End

    Describe 'a formatter that fails leaves the standard line, with the same status'
      Parameters
        1  ''           'Screenshots folder: created — verified'
        0  'silent'     'Screenshots folder: created — verified'
      End

      It "exit $1${2:+, no output}"
        FORMAT_RC=$1
        [[ -n $2 ]] && stub_format() { return 0 }
        When call fmt_item
        The status should be success
        The stdout should equal "10:41:02  CHANGED  [dotfiles]                   $3"
        The value "$(counts)" should equal 'ok=0 changed=1 would_change=0 failed=0'
      End
    End

    It 'a failing formatter on a FAIL: the standard FAIL line, still on stderr'
      FORMAT_RC=1; VERIFY_SAYS=file; VERIFY_RC=1
      When call fmt_item
      The status should be failure
      The stdout should equal ''
      The stderr should equal '10:41:02  FAIL     [dotfiles]                   Screenshots folder: expected present, found file — move the file aside, then re-run'
    End
  End

  Describe 'misuse'
    It 'turns a wrong argument count into a FAIL'
      short_call() { converge s d r stub_check stub_apply }
      When call short_call
      The status should be failure
      The stderr should equal '10:41:02  FAIL     [dotfiles]                   converge: expected at least 6 arguments, got 5 — call converge subject desired remedy check_fn apply_fn verify_fn [args...]'
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=1'
    End

    It 'turns an undefined function into a FAIL before anything runs, even in check mode'
      CHECK_MODE=1
      typo_call() { converge s d r stub_check stub_aply stub_verify }
      When call typo_call
      The status should be failure
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   converge: 'stub_aply' is not a function, for 's' — call converge subject desired remedy check_fn apply_fn verify_fn [args...]"
      The contents of file "$CALLS" should equal ''
    End

    USAGE_OPTION='call converge [--passthrough | --format fn] subject desired remedy check_fn apply_fn verify_fn [args...]'

    It 'turns an unknown option into a FAIL before anything runs, even in check mode'
      CHECK_MODE=1
      unknown_option_call() { converge --passthru s d r stub_check stub_apply stub_verify }
      When call unknown_option_call
      The status should be failure
      The stdout should equal ''
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   converge: unknown option '--passthru' — $USAGE_OPTION"
      The contents of file "$CALLS" should equal ''
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=1'
    End

    It 'turns --passthrough after the first argument into a FAIL before anything runs'
      late_option_call() { converge s --passthrough r stub_check stub_apply stub_verify }
      When call late_option_call
      The status should be failure
      The stdout should equal ''
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   converge: '--passthrough' must come first, for 's' — $USAGE_OPTION"
      The contents of file "$CALLS" should equal ''
    End

    It 'passes --passthrough among [args...] to the functions as data'
      data_call() { converge s d r stub_check stub_apply stub_verify --passthrough }
      When call data_call
      The stdout should equal '10:41:02  CHANGED  [dotfiles]                   s: created — verified'
      The line 2 of contents of file "$CALLS" should equal 'apply --passthrough'
    End

    It 'turns --format without a function name into a FAIL'
      no_name_call() { converge --format }
      When call no_name_call
      The status should be failure
      The stdout should equal ''
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   converge: '--format' needs a function name — $USAGE_OPTION"
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=1'
    End

    It 'turns an empty function name into the same FAIL'
      empty_name_call() { converge --format '' s d r stub_check stub_apply stub_verify }
      When call empty_name_call
      The status should be failure
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   converge: '--format' needs a function name — $USAGE_OPTION"
    End

    It 'turns an undefined formatter into a FAIL before anything runs, even in check mode'
      CHECK_MODE=1
      bad_format_call() { converge --format no_such_fn s d r stub_check stub_apply stub_verify }
      When call bad_format_call
      The status should be failure
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   converge: 'no_such_fn' is not a function, for 's' — $USAGE_OPTION"
      The contents of file "$CALLS" should equal ''
    End

    It 'turns --format after the first argument into a FAIL before anything runs'
      late_format_call() { converge s --format r stub_check stub_apply stub_verify }
      When call late_format_call
      The status should be failure
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   converge: '--format' must come first, for 's' — $USAGE_OPTION"
      The contents of file "$CALLS" should equal ''
    End

    It 'never combines the options: --passthrough after --format is not a function'
      both_call() { converge --format --passthrough s d r stub_check stub_apply stub_verify }
      When call both_call
      The status should be failure
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   converge: '--passthrough' is not a function, for 's' — $USAGE_OPTION"
      The contents of file "$CALLS" should equal ''
    End

    It 'passes --format among [args...] to the functions as data'
      format_data_call() { converge s d r stub_check stub_apply stub_verify --format x }
      When call format_data_call
      The stdout should equal '10:41:02  CHANGED  [dotfiles]                   s: created — verified'
      The line 2 of contents of file "$CALLS" should equal 'apply --format|x'
    End

    It 'names the option form when a call with --format is short'
      short_format_call() { converge --format stub_format s d r stub_check stub_apply }
      When call short_format_call
      The status should be failure
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   converge: expected at least 6 arguments, got 5 — $USAGE_OPTION"
    End

    It 'names the option form when a call with --passthrough is short'
      short_option_call() { converge --passthrough s d r stub_check stub_apply }
      When call short_option_call
      The status should be failure
      The stderr should equal "10:41:02  FAIL     [dotfiles]                   converge: expected at least 6 arguments, got 5 — $USAGE_OPTION"
    End
  End
End