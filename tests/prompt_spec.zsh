# Fixture tests for lib/prompt.zsh (ADR-0010; docs/architecture.md §6, §7).
# ShellSpec never gives a function a terminal, so the no-terminal and
# misuse cases call the functions directly. Every case where an answer is
# typed runs in a pseudo-terminal (zsh/zpty), where stdin is a terminal.

Describe 'lib/prompt.zsh'
  Include "$SHELLSPEC_PROJECT_ROOT/lib/log.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/prompt.zsh"

  _log_now() { REPLY=10:41:02 }
  setup() { unset NO_COLOR CHECK_MODE; LOG_MODULE=inputs; LOG_COUNTS=() }
  BeforeEach 'setup'

  # A validator that knows nothing about the program's keys: whole numbers.
  # Its text is shared with the pseudo-terminal sessions below.
  VALIDATOR='digits_only() {
    [[ $1 == <-> ]] && return 0
    REPLY="not a whole number"
    return 1
  }'
  eval "$VALIDATOR"

  # ask, then read one more line: shows whether ask left the input unread.
  ask_then_read() {
    local rc left
    ask Count 'type a whole number, then press Enter.' digits_only
    rc=$?
    IFS= read -r left
    print -r -- "rc=$rc reply=[$REPLY] left=[$left]"
  }

  counts() {
    print -r -- "ok=${LOG_COUNTS[inputs:ok]:-0} changed=${LOG_COUNTS[inputs:changed]:-0}" \
      "would_change=${LOG_COUNTS[inputs:would_change]:-0} failed=${LOG_COUNTS[inputs:failed]:-0}"
  }

  Describe 'ask without a terminal'
    It 'returns 2, prints nothing and reads nothing'
      Data '42'
      When call ask_then_read
      The stdout should equal 'rc=2 reply=[] left=[42]'
      The stderr should equal ''
    End

    It 'check mode: returns 3, prints nothing and reads nothing'
      CHECK_MODE=1
      Data '42'
      When call ask_then_read
      The stdout should equal 'rc=3 reply=[] left=[42]'
      The stderr should equal ''
    End

    It 'treats any other non-empty CHECK_MODE as check mode, so a typo asks nothing'
      CHECK_MODE=yes
      Data '42'
      When call ask_then_read
      The stdout should equal 'rc=3 reply=[] left=[42]'
    End
  End

  Describe 'ask, malformed calls'
    It 'a validator that is not a function: one FAIL, before any ACTION, returns 1'
      When call ask Count 'type a number.' no_such_fn
      The status should equal 1
      The stdout should equal ''
      The stderr should equal "10:41:02  FAIL     [inputs]                     ask: 'no_such_fn' is not a function, for 'Count' — call ask subject message validator"
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=1'
    End

    It 'fails a misnamed validator in check mode too'
      CHECK_MODE=1
      When call ask Count 'type a number.' no_such_fn
      The status should equal 1
      The stderr should include "'no_such_fn' is not a function"
    End

    It 'a wrong argument count: one FAIL, returns 1'
      When call ask Count digits_only
      The status should equal 1
      The stdout should equal ''
      The stderr should equal '10:41:02  FAIL     [inputs]                     ask: expected 3 arguments, got 2 — call ask subject message validator'
    End
  End

  Describe 'bail'
    It 'prints one ACTION line with the message alone and returns 2'
      When call bail 'add the missing keys to .env, then re-run.'
      The status should equal 2
      The stdout should equal '10:41:02  ACTION   [inputs]                     add the missing keys to .env, then re-run.'
      The stderr should equal ''
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=0'
    End

    It 'a wrong argument count: one FAIL, returns 1'
      When call bail one two
      The status should equal 1
      The stdout should equal ''
      The stderr should equal '10:41:02  FAIL     [inputs]                     bail: expected 1 argument, got 2 — call bail message'
    End
  End

  Describe '_prompt_trim (pure)'
    Parameters
      'Bacon'                 'Bacon'
      "  Bacon's MacBook Air  " "Bacon's MacBook Air"
      $'\tx y\t'              'x y'
      '   '                   ''
      ''                      ''
    End

    It "turns [$1] into [$2]"
      When call _prompt_trim "$1"
      The variable REPLY should equal "$2"
    End
  End

  # pty_ask <script> <answer>...
  # Runs script in a new zsh inside a pseudo-terminal, after sourcing both
  # libraries, freezing the clock and defining digits_only. Color is off, so
  # lines compare as plain text. Each answer is typed only once the line
  # asking for it has appeared: the first after ACTION, each later one after
  # a WARN, or after a READY line the script prints itself. Ctrl-D is sent
  # as it is, without Enter; any other answer is followed by Enter. Prints
  # the log lines and the script's rc line, leaving out the terminal's echo
  # of what was typed.
  pty_ask() {
    emulate -L zsh; setopt EXTENDED_GLOB
    zmodload zsh/zpty zsh/zselect
    local script=$1; shift
    local lib=$SHELLSPEC_PROJECT_ROOT/lib out='' chunk answer
    local -i i asked=0
    local inner="source ${(q)lib}/log.zsh; source ${(q)lib}/prompt.zsh
_log_now() { REPLY=10:41:02 }; LOG_MODULE=inputs
$VALIDATOR
$script"
    zpty askpty "NO_COLOR=1 /bin/zsh -f -c ${(qq)inner}"
    for answer in "$@"; do
      (( asked++ ))
      # Wait for the line that asks, at most 5 s.
      for (( i = 0; i < 50; i++ )); do
        while zpty -r -t askpty chunk; do out+=$chunk; done
        (( ${#${(M)${(f)out}:#*(ACTION|WARN|READY)*}} >= asked )) && break
        zselect -t 10
      done
      # -n: the newline is written explicitly, because zpty -w with an
      # empty string writes nothing at all, not even Enter.
      if [[ $answer == $'\C-d' ]]; then
        zpty -w -n askpty $answer
      else
        zpty -w -n askpty "$answer"$'\n'
      fi
    done
    # Read until the rc line appears, at most 10 s.
    for (( i = 0; i < 100; i++ )); do
      while zpty -r -t askpty chunk; do out+=$chunk; done
      [[ $out == *rc=<->* ]] && break
      zselect -t 10
    done
    zpty -d askpty
    local -a lines=( ${(f)out//$'\r'/} )
    print -rl -- ${(M)lines:#(*\[inputs\]*|rc=*)}
  }

  ASK='ask Count "type a whole number, then press Enter." digits_only
print -r -- "rc=$? reply=[$REPLY]"'

  Describe 'ask at a terminal'
    It 'a valid answer: one ACTION line, the answer in REPLY, returns 0'
      When call pty_ask "$ASK" '42'
      The line 1 of stdout should equal '10:41:02  ACTION   [inputs]                     Count: type a whole number, then press Enter.'
      The line 2 of stdout should equal 'rc=0 reply=[42]'
      The lines of stdout should equal 2
    End

    It 'keeps inner spaces and an apostrophe, and trims the ends'
      any='any_answer() { return 0 }
ask Name "type a name." any_answer
print -r -- "rc=$? reply=[$REPLY]"'
      When call pty_ask "$any" "  Bacon's MacBook Air  "
      The line 2 of stdout should equal "rc=0 reply=[Bacon's MacBook Air]"
      The lines of stdout should equal 2
    End

    It 'an empty answer: one WARN, asked again without a second ACTION'
      When call pty_ask "$ASK" '' '42'
      The line 1 of stdout should include 'ACTION'
      The line 2 of stdout should equal '10:41:02  WARN     [inputs]                     Count: empty answer — type a value'
      The line 3 of stdout should equal 'rc=0 reply=[42]'
      The lines of stdout should equal 3
    End

    It 'blanks only count as empty'
      When call pty_ask "$ASK" $'  \t ' '42'
      The line 2 of stdout should include 'empty answer — type a value'
      The line 3 of stdout should equal 'rc=0 reply=[42]'
    End

    It "a refused answer: one WARN with the validator's text, then asked again"
      When call pty_ask "$ASK" 'forty-two' '42'
      The line 2 of stdout should equal '10:41:02  WARN     [inputs]                     Count: not a whole number — type it again'
      The line 3 of stdout should equal 'rc=0 reply=[42]'
      The lines of stdout should equal 3
    End

    It 'end of input: one WARN, returns 2'
      When call pty_ask "$ASK" $'\C-d'
      The line 2 of stdout should equal '10:41:02  WARN     [inputs]                     Count: input ended before an answer'
      The line 3 of stdout should equal 'rc=2 reply=[]'
    End

    It 'check mode: no line printed, the typed line left unread, returns 3'
      checked='CHECK_MODE=1
ask Count "type a whole number." digits_only; rc=$? got=$REPLY
print -r -- READY
IFS= read -r left
print -r -- "rc=$rc reply=[$got] left=[$left]"'
      When call pty_ask "$checked" '42'
      The stdout should equal 'rc=3 reply=[] left=[42]'
    End
  End

  # Ctrl-C at the prompt is tested through the real bin/provision, whose
  # traps end the run. The checkout is temporary; its stage modules are
  # stubs: preflight starts the sudo keep-alive, and security asks.
  Describe 'Ctrl-C at the prompt (bin/provision traps)'
    Include "$SHELLSPEC_PROJECT_ROOT/tests/support/sudo_stub.zsh"

    TREE="$SHELLSPEC_TMPBASE/prompt-checkout"

    make_checkout() {
      rm -rf $TREE
      mkdir -p $TREE/bin $TREE/modules
      cp $SHELLSPEC_PROJECT_ROOT/bin/provision $TREE/bin/provision
      cp -R $SHELLSPEC_PROJECT_ROOT/lib $TREE/lib
      print -r -- '_log_now() { REPLY=10:41:02 }
mod_preflight_run() {
  log_start preflight
  sudo_keepalive_start
  print -r -- $_SUDO_KEEPALIVE_PID > $STUB_LOOP_PIDFILE
  log_finish
}' > $TREE/modules/preflight.zsh
      print -r -- 'any_answer() { return 0 }
mod_security_run() {
  log_start security
  ask Name "type a name, then press Enter." any_answer || return $?
  log_finish
}' > $TREE/modules/security.zsh
      print -r -- 'mod_inputs_run() { return 0 }' > $TREE/modules/inputs.zsh
      print -r -- 'mod_brew_run() { return 0 }' > $TREE/modules/brew.zsh
      print -r -- 'mod_runtimes_run() { return 0 }' > $TREE/modules/runtimes.zsh
      print -r -- 'mod_dotfiles_run() { return 0 }' > $TREE/modules/dotfiles.zsh
      print -r -- 'mod_identity_run() { return 0 }' > $TREE/modules/identity.zsh
      print -r -- 'mod_defaults_run() { return 0 }' > $TREE/modules/defaults.zsh
      write_sudo_stub $TREE/sudo-stub
      : > $TREE/sudo-stub/ticket
    }

    # The wrapper shell ignores Ctrl-C, so it survives to report the code.
    interrupted() {
      emulate -L zsh; setopt EXTENDED_GLOB
      zmodload zsh/zpty zsh/zselect
      make_checkout
      local out='' chunk pidfile=$TREE/loop.pid
      local -i i
      export STUB_LOOP_PIDFILE=$pidfile NO_COLOR=1
      export DOTFILES_SUDO=$TREE/sudo-stub/sudo DOTFILES_SUDO_REFRESH=1
      zpty provpty "/bin/zsh -f -c 'TRAPINT() { return 0 }; ${(q)TREE}/bin/provision; print -r -- rc=\$?'"
      # Wait for the prompt, at most 5 s.
      for (( i = 0; i < 50; i++ )); do
        while zpty -r -t provpty chunk; do out+=$chunk; done
        [[ $out == *ACTION* ]] && break
        zselect -t 10
      done
      print -r -- "before=$(loop_state $(<$pidfile))"
      zpty -w -n provpty $'\C-c'
      # Read until the exit code appears, at most 10 s.
      for (( i = 0; i < 100; i++ )); do
        while zpty -r -t provpty chunk; do out+=$chunk; done
        [[ $out == *rc=<->* ]] && break
        zselect -t 10
      done
      zpty -d provpty
      # idiom: (#b) turns on backreferences; the parenthesised part of the
      # match lands in $match[1].
      [[ $out == (#b)*rc=(<->)* ]] && print -r -- "rc=$match[1]"
      print -r -- "after=$(loop_state $(<$pidfile))"
    }

    It 'exit 130, and no keep-alive process remains'
      When call interrupted
      The line 1 of stdout should equal 'before=running'
      The line 2 of stdout should equal 'rc=130'
      The line 3 of stdout should equal 'after=gone'
    End
  End

  Describe 'conventions'
    It 'uses the -f shebang (DEC-18)'
      The line 1 of contents of file "$SHELLSPEC_PROJECT_ROOT/lib/prompt.zsh" should equal '#!/bin/zsh -f'
    End
  End
End
