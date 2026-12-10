# Fixture tests for modules/identity.zsh, the SSH key item (FR-9.1, FR-9.5,
# FR-14.2, FR-14.3, FR-15.8, FR-16.1, CR-18, CR-30, ADR-0012; issue 81
# decisions 2 and 3).
# The real lib/log.zsh, lib/converge.zsh and lib/prompt.zsh are loaded, so
# lines and counters are tested end to end. The clock, ssh-keygen and
# ssh-add are stand-ins, and HOME is a temporary folder. The stand-ins
# answer from spike S-8's fixtures, listed in tests/fixtures/README.md.
#
# Outside the pseudo-terminal tests, the stage runs with stdin from
# /dev/null, so it is run only where it asks nothing, or bails out. The
# apply is tested by calling converge with the module's three steps, the
# passphrases coming from stdin. A whole first run, typed at a terminal,
# runs in a pseudo-terminal (zsh/zpty).

Describe 'modules/identity.zsh'
  Include "$SHELLSPEC_PROJECT_ROOT/lib/log.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/converge.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/prompt.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/modules/identity.zsh"

  _log_now() { REPLY=10:41:02 }

  WORK="$SHELLSPEC_TMPBASE/identity"
  FAKE_HOME="$WORK/home"
  KEY="$FAKE_HOME/.ssh/id_ed25519"
  SHOWN='~/.ssh/id_ed25519'
  NAME="Bacon's MacBook Air"
  SECRET='correct horse battery staple'
  FIXTURES="$SHELLSPEC_PROJECT_ROOT/tests/fixtures"
  REMEDY='see the output above; if the key has no passphrase, run ssh-keygen -p -f ~/.ssh/id_ed25519, then re-run'
  BAIL='10:41:02  ACTION   [identity]        run bin/provision in a terminal window: the SSH key ~/.ssh/id_ed25519 needs its passphrase typed there.'

  # The stand-ins. Each records its arguments in calls, joined by |, and
  # keeps its state as marker files in $WORK:
  #   agent-absent   ssh-add -l finds no agent (exit 2)
  #   agent-holds    the agent holds the key
  #   stored         the Keychain holds the passphrase
  #   no-passphrase  the key on disk has no passphrase
  #   odd-key        ssh-keygen -y fails with an unexpected message
  #   keygen-fails   generation fails
  #   add-noop       ssh-add succeeds without loading the key
  # Passphrases are read without echo and kept nowhere. A stand-in about to
  # read a passphrase from a terminal fails at once instead, with exit 98,
  # unless SSH_STUB_TERMINAL=allowed: only the pseudo-terminal tests type
  # at a terminal, and anywhere else the read would wait forever.
  write_stubs() {
    mkdir -p $WORK/bin
    print -r -- '#!/bin/zsh -f
state=${0:A:h:h}
fix=$SSH_STUB_FIXTURES
print -r -- "ssh-keygen ${(j:|:)@}" >> $state/calls
# ask_hidden <prompt>: reads one line into $REPLY without echo. At a
# terminal, echo goes off before the prompt shows, as in ssh-keygen and
# ssh-add, so nothing typed after the prompt can echo.
ask_hidden() {
  if [[ -t 0 ]]; then
    stty -echo
    print -rn -- "$1"
    IFS= read -r REPLY; local rc=$?
    stty echo
    print
    return $rc
  fi
  print -rn -- "$1"
  IFS= read -r REPLY; local rc=$?
  print
  return $rc
}
refuse_terminal() {
  if [[ -t 0 && ${SSH_STUB_TERMINAL:-} != allowed ]]; then
    print -r -- "stand-in $1: stdin is a terminal, so it would wait for a passphrase; this test must give it stdin" >&2
    exit 98
  fi
}
case $1 in
  (-y)
    if [[ -e $state/odd-key ]]; then
      print -r -- "Load key \"${@[-1]}\": invalid format" >&2; exit 255
    fi
    if [[ -e $state/no-passphrase ]]; then
      cat $fix/ssh-keygen/y-empty-passphrase-none-captured-26.6.2-10.3p1.txt; exit 0
    fi
    cat $fix/ssh-keygen/y-empty-passphrase-protected-captured-26.6.2-10.3p1.txt >&2
    exit 255 ;;
  (-l)
    cat $fix/ssh-keygen/l-ed25519-captured-26.6.2-10.3p1.txt ;;
  (-q)
    file=${@[${@[(i)-f]}+1]}
    if [[ -e $state/keygen-fails ]]; then
      print -r -- "generation failed" >&2; exit 1
    fi
    if [[ ! -d ${file:h} ]]; then
      print -r -- "Saving key \"$file\" failed: No such file or directory" >&2; exit 1
    fi
    refuse_terminal ssh-keygen
    ask_hidden "Enter passphrase (empty for no passphrase): " || exit 1; p1=$REPLY
    ask_hidden "Enter same passphrase again: " || exit 1; p2=$REPLY
    [[ $p1 == $p2 ]] || { print -r -- "Passphrases do not match." >&2; exit 1 }
    [[ -z $p1 ]] && : > $state/no-passphrase
    print -r -- "stub private key" > $file
    cat $fix/ssh-keygen/y-empty-passphrase-none-captured-26.6.2-10.3p1.txt > $file.pub ;;
  (*) exit 64 ;;
esac' > $WORK/bin/ssh-keygen
    print -r -- '#!/bin/zsh -f
state=${0:A:h:h}
fix=$SSH_STUB_FIXTURES
print -r -- "ssh-add ${(j:|:)@}" >> $state/calls
# ask_hidden <prompt>: reads one line into $REPLY without echo. At a
# terminal, echo goes off before the prompt shows, as in ssh-keygen and
# ssh-add, so nothing typed after the prompt can echo.
ask_hidden() {
  if [[ -t 0 ]]; then
    stty -echo
    print -rn -- "$1"
    IFS= read -r REPLY; local rc=$?
    stty echo
    print
    return $rc
  fi
  print -rn -- "$1"
  IFS= read -r REPLY; local rc=$?
  print
  return $rc
}
refuse_terminal() {
  if [[ -t 0 && ${SSH_STUB_TERMINAL:-} != allowed ]]; then
    print -r -- "stand-in $1: stdin is a terminal, so it would wait for a passphrase; this test must give it stdin" >&2
    exit 98
  fi
}
case $1 in
  (-l)
    if [[ -e $state/agent-absent ]]; then
      cat $fix/ssh-add/l-no-agent-captured-26.6.2-10.3p1.txt >&2; exit 2
    fi
    if [[ -e $state/agent-holds ]]; then
      cat $fix/ssh-add/l-one-key-captured-26.6.2-10.3p1.txt; exit 0
    fi
    cat $fix/ssh-add/l-no-identities-captured-26.6.2-10.3p1.txt; exit 1 ;;
  (--apple-use-keychain)
    if [[ ! -e $state/stored && ! -e $state/no-passphrase ]]; then
      refuse_terminal ssh-add
      ask_hidden "Enter passphrase for $2: " || exit 1
      : > $state/stored
    fi
    print -r -- "Identity added: $2" >&2
    [[ -e $state/add-noop ]] || : > $state/agent-holds ;;
  (*) exit 64 ;;
esac' > $WORK/bin/ssh-add
    chmod +x $WORK/bin/ssh-keygen $WORK/bin/ssh-add
  }

  setup() {
    unset NO_COLOR CHECK_MODE SSH_STUB_TERMINAL
    LOG_MODULE=provision; LOG_COUNTS=()
    rm -rf $WORK
    mkdir -p $FAKE_HOME/.ssh
    chmod 700 $FAKE_HOME/.ssh
    write_stubs
    : > $WORK/calls
    export SSH_STUB_FIXTURES=$FIXTURES
    DOTFILES_SSH_KEYGEN=$WORK/bin/ssh-keygen
    DOTFILES_SSH_ADD=$WORK/bin/ssh-add
    HOME=$FAKE_HOME
    typeset -gA INPUTS=( COMPUTER_NAME "$NAME" )
  }
  BeforeEach 'setup'

  # A protected key pair on disk, as ssh-keygen would leave it.
  have_key() {
    print -r -- 'stub private key' > $KEY
    cp $FIXTURES/ssh-keygen/y-empty-passphrase-none-captured-26.6.2-10.3p1.txt $KEY.pub
  }
  # The key is in the agent and its passphrase in the Keychain.
  loaded() { : > $WORK/stored; : > $WORK/agent-holds }

  calls() { print -r -- "$(<$WORK/calls)" }

  # Every path under the temporary HOME, so a test can show what changed.
  tree() {
    local p
    for p in $FAKE_HOME/**/*(ND); do print -r -- ${p#$FAKE_HOME/}; done
  }

  counts() {
    print -r -- "ok=${LOG_COUNTS[identity:ok]:-0} changed=${LOG_COUNTS[identity:changed]:-0}" \
      "would_change=${LOG_COUNTS[identity:would_change]:-0} failed=${LOG_COUNTS[identity:failed]:-0}"
  }

  # The stage with stdin from /dev/null. ShellSpec passes its own stdin to
  # an example, and from a terminal window that is the terminal, so a plain
  # call would not be a run without a terminal.
  stage() { mod_identity_run </dev/null }

  # The key item as the stage converges it, with a computer name.
  key_item() {
    LOG_MODULE=identity
    converge --passthrough $SHOWN present $REMEDY \
      _identity_key_check _identity_key_apply _identity_key_verify \
      $DOTFILES_SSH_KEYGEN $DOTFILES_SSH_ADD $KEY $SHOWN $NAME
  }

  Describe 'a key already there'
    It 'loaded and protected: one OK; nothing is generated or written (FR-14.2)'
      have_key; loaded
      When call stage
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ▶        [identity]        start'
      The line 2 of stdout should equal '10:41:02  OK       [identity]        ~/.ssh/id_ed25519: already present — skipping'
      The line 3 of stdout should equal '10:41:02  ■        [identity]        finish — 0 changed · 1 ok · 0 failed'
      The lines of stdout should equal 3
      The stderr should equal ''
      The value "$(calls)" should not include '-q'
      The value "$(calls)" should not include 'apple-use-keychain'
      The contents of file "$KEY" should equal 'stub private key'
    End

    It 'check mode: the same OK line'
      have_key; loaded
      CHECK_MODE=1
      When call stage
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  OK       [identity]        ~/.ssh/id_ed25519: already present — skipping'
    End

    It 'the check passes an empty passphrase only (FR-9.5)'
      have_key; loaded
      When call stage
      The status should equal 0
      The line 1 of contents of file "$WORK/calls" should equal "ssh-keygen -y|-P||-f|$KEY"
      The stdout should include 'already present — skipping'
    End
  End

  Describe 'check mode (FR-16.1)'
    BeforeEach 'CHECK_MODE=1'

    It 'no key: one DIFF; nothing is generated and only the agent is asked'
      rm -rf $FAKE_HOME/.ssh
      When call stage
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  DIFF     [identity]        ~/.ssh/id_ed25519: missing — would change'
      The lines of stdout should equal 3
      The stdout should not include 'ACTION'
      The value "$(tree)" should equal ''
      The value "$(calls)" should equal $'ssh-add -l\nssh-add -l'
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=1 failed=0'
    End

    It 'a key not loaded: one DIFF; ssh-add never loads it'
      have_key
      When call stage
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  DIFF     [identity]        ~/.ssh/id_ed25519: not loaded from the Keychain — would change'
      The value "$(calls)" should not include 'apple-use-keychain'
    End
  End

  Describe 'no terminal (architecture §6)'
    It 'no key: one ACTION, returns 2; nothing is generated'
      When call stage
      The status should equal 2
      The line 2 of stdout should equal "$BAIL"
      The line 3 of stdout should equal '10:41:02  ■        [identity]        finish — 0 changed · 0 ok · 0 failed'
      The stderr should equal ''
      The value "$(tree)" should equal '.ssh'
      The value "$(calls)" should equal 'ssh-add -l'
    End

    It 'a key not loaded: the same bail-out; ssh-add never runs'
      have_key
      When call stage
      The status should equal 2
      The line 2 of stdout should equal "$BAIL"
      The value "$(calls)" should not include 'apple-use-keychain'
    End
  End

  Describe 'failures the run never repairs'
    It 'a key without a passphrase: one FAIL with the ssh-keygen -p remedy (FR-9.5)'
      have_key; : > $WORK/no-passphrase
      When call stage
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [identity]        ~/.ssh/id_ed25519: the key has no passphrase — ssh-keygen -p -f ~/.ssh/id_ed25519, then re-run'
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
      The value "$(calls)" should equal "ssh-keygen -y|-P||-f|$KEY"
    End

    It 'the same in check mode'
      have_key; : > $WORK/no-passphrase
      CHECK_MODE=1
      When call stage
      The status should equal 1
      The stderr should include 'the key has no passphrase'
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
    End

    Describe 'half a key pair'
      Parameters
        private  '~/.ssh/id_ed25519'
        public   '~/.ssh/id_ed25519.pub'
      End

      It "only $2 exists: one FAIL naming it; nothing is overwritten (FR-14.2)"
      if [[ $1 == private ]]; then print -r -- 'mine' > $KEY; else print -r -- 'mine' > $KEY.pub; fi
      When call stage
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [identity]        ~/.ssh/id_ed25519: found only $2, left untouched — restore the other file or move this one aside, then re-run"
      The value "$(tree)" should equal ".ssh
${2#\~/}"
      The value "$(calls)" should equal ''
        The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
      End
    End
  End

  Describe 'no agent reachable'
    It 'no key: one FAIL before anything is generated (issue 81 decision 3)'
      : > $WORK/agent-absent
      When call stage
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [identity]        ~/.ssh/id_ed25519: no ssh agent is reachable — run from a terminal window on the Mac, then re-run'
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
      The value "$(tree)" should equal '.ssh'
    End

    It 'a key on disk: the same FAIL'
      have_key; : > $WORK/agent-absent
      When call stage
      The status should equal 1
      The stderr should include 'no ssh agent is reachable'
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
    End
  End

  It 'an unexpected answer from ssh-keygen -y: one FAIL quoting it'
    have_key; : > $WORK/odd-key
    When call stage
    The status should equal 1
    The stderr should equal "10:41:02  FAIL     [identity]        ~/.ssh/id_ed25519: ssh-keygen -y: Load key \"$KEY\": invalid format — check the key with ssh-keygen -l -f ~/.ssh/id_ed25519.pub, then re-run"
    The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
  End

  It 'COMPUTER_NAME missing with no key: one FAIL naming the bug; nothing is generated'
    unset INPUTS
    When call stage
    The status should equal 1
    The stderr should include 'COMPUTER_NAME was not loaded, so the key would have no comment'
    The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
    The value "$(tree)" should equal '.ssh'
  End

  Describe 'the apply, passphrases from stdin'
    It 'no key: generates it with the computer name as comment, stores it, then one CHANGED (FR-9.1, CR-18)'
      Data
        #|correct horse battery staple
        #|correct horse battery staple
        #|correct horse battery staple
      End
      When call key_item
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ACTION   [identity]        ~/.ssh/id_ed25519: type a new passphrase for this key twice, then once more to store it in the Keychain.'
      The stdout should include 'Enter same passphrase again: '
      The stdout should include "Enter passphrase for $KEY: "
      The line 5 of stdout should equal '10:41:02  CHANGED  [identity]        ~/.ssh/id_ed25519: applied — verified'
      The stderr should equal "Identity added: $KEY"
      The value "$(calls)" should include "ssh-keygen -q|-t|ed25519|-C|$NAME|-f|$KEY"
      The value "$(calls)" should include "ssh-add --apple-use-keychain|$KEY"
      The value "$(counts)" should equal 'ok=0 changed=1 would_change=0 failed=0'
    End

    It 'no ~/.ssh folder: creates it, readable by the owner only (issue 81 decision 2)'
      rm -rf $FAKE_HOME/.ssh
      Data
        #|pp
        #|pp
        #|pp
      End
      folder_mode() { key_item > /dev/null 2>&1; zstat -L +mode -o $FAKE_HOME/.ssh 2>/dev/null || stat -c %a $FAKE_HOME/.ssh }
      zmodload -F zsh/stat b:zstat
      When call folder_mode
      The stdout should end with '700'
      The path "$KEY" should be file
    End

    It 'a key on disk, passphrase already stored: ssh-add loads it without asking; nothing is generated'
      have_key; : > $WORK/stored
      When call key_item
      The status should equal 0
      The line 1 of stdout should equal "10:41:02  ACTION   [identity]        ~/.ssh/id_ed25519: if asked, type this key's passphrase to store it in the Keychain."
      The line 2 of stdout should equal '10:41:02  CHANGED  [identity]        ~/.ssh/id_ed25519: applied — verified'
      The stderr should equal "Identity added: $KEY"
      The value "$(calls)" should not include '-q'
    End

    It 'a run stopped after ssh-keygen: the next run only runs ssh-add, which asks once (FR-14.3)'
      have_key
      Data 'correct horse battery staple'
      When call key_item
      The status should equal 0
      The stderr should equal "Identity added: $KEY"
      The stdout should include "Enter passphrase for $KEY: "
      The stdout should include 'applied — verified'
      The value "$(calls)" should not include '-q'
    End

    It 'an empty passphrase typed at generation: FAIL from the read-back, never CHANGED'
      Data
        #|
        #|
      End
      When call key_item
      The status should equal 1
      The stdout should not include 'CHANGED'
      The line 2 of stderr should equal "10:41:02  FAIL     [identity]        ~/.ssh/id_ed25519: expected present, found no passphrase — $REMEDY"
    End

    It 'ssh-keygen fails: one FAIL pointing at its output; ssh-add never runs'
      : > $WORK/keygen-fails
      When call key_item
      The status should equal 1
      The line 1 of stderr should equal 'generation failed'
      The line 2 of stderr should equal "10:41:02  FAIL     [identity]        ~/.ssh/id_ed25519: _identity_key_apply exited 1, see its output above — $REMEDY"
      The stdout should include 'type a new passphrase'
      The value "$(calls)" should not include 'apple-use-keychain'
    End

    It 'ssh-add succeeds without loading the key: FAIL from the read-back'
      have_key; : > $WORK/stored; : > $WORK/add-noop
      When call key_item
      The status should equal 1
      The stderr should include "expected present, found not loaded from the Keychain — $REMEDY"
      The stdout should include 'if asked'
    End

    It 'the passphrase reaches no output, no argument list and no file (FR-15.8)'
      Data
        #|correct horse battery staple
        #|correct horse battery staple
        #|correct horse battery staple
      End
      secret_anywhere() {
        key_item > $WORK/out 2>&1
        print -r -- "rc=$?"
        grep -r -l -F -- $SECRET $WORK $FAKE_HOME || print -r -- 'found nowhere'
      }
      When call secret_anywhere
      The line 1 of stdout should equal 'rc=0'
      The line 2 of stdout should equal 'found nowhere'
    End
  End

  # pty_run <passphrase>...
  # Runs the stage in a new zsh inside a pseudo-terminal, where stdin is a
  # terminal. Each passphrase is typed once a prompt for it has appeared.
  # Prints everything the terminal showed, then an rc line. zpty -e keeps
  # the terminal's echo on, as a real terminal has it, so a prompt that
  # echoed would show the passphrase here.
  # A passphrase is typed only after its prompt has appeared: typed any
  # earlier, the terminal would echo it. A prompt that has not appeared
  # within 30 s stops the typing, and a line says so, so a slow machine
  # fails the example by name instead of looking like a leak.
  pty_run() {
    emulate -L zsh; setopt EXTENDED_GLOB
    zmodload zsh/zpty zsh/zselect
    local root=$SHELLSPEC_PROJECT_ROOT out='' chunk answer
    local -i i asked=0
    local -a prompts
    local inner="source ${(q)root}/lib/log.zsh; source ${(q)root}/lib/converge.zsh
source ${(q)root}/lib/prompt.zsh; source ${(q)root}/modules/identity.zsh
_log_now() { REPLY=10:41:02 }; HOME=${(q)FAKE_HOME}; CHECK_MODE=0
DOTFILES_SSH_KEYGEN=${(q)DOTFILES_SSH_KEYGEN}; DOTFILES_SSH_ADD=${(q)DOTFILES_SSH_ADD}
typeset -A INPUTS=( COMPUTER_NAME ${(q)NAME} )
mod_identity_run; print -r -- rc=\$?"
    zpty -e idpty "NO_COLOR=1 SSH_STUB_TERMINAL=allowed /bin/zsh -f -c ${(qq)inner}"
    for answer in "$@"; do
      (( asked++ ))
      # Wait for the prompt, at most 30 s.
      for (( i = 0; i < 300; i++ )); do
        while zpty -r -t idpty chunk; do out+=$chunk; done
        # The prompts are counted into an array. ${#${(s:...:)out}} would
        # not do: when the split gives one piece, zsh hands back a plain
        # string, and ${#...} then counts its characters.
        # idiom: ${(f)out} splits at newlines; ${(M)array:#pattern} keeps
        # the elements that match.
        prompts=( ${(M)${(f)out}:#Enter *passphrase*} )
        (( $#prompts >= asked )) && break
        zselect -t 10
      done
      if (( $#prompts < asked )); then
        out+=$'\n'"pty_run: prompt $asked did not appear within 30 s; nothing more was typed"$'\n'
        break
      fi
      zpty -w -n idpty "$answer"$'\n'
    done
    # Read until the rc line appears, at most 30 s.
    for (( i = 0; i < 300; i++ )); do
      while zpty -r -t idpty chunk; do out+=$chunk; done
      [[ $out == *rc=<->* ]] && break
      zselect -t 10
    done
    zpty -d idpty
    print -r -- ${out//$'\r'/}
  }

  Describe 'a first run at a terminal'
    It 'one stop: three typings, nothing echoed, then one CHANGED (FR-9.5, FR-15.8, CR-30)'
      When call pty_run $SECRET $SECRET $SECRET
      The stdout should include '10:41:02  ACTION   [identity]        ~/.ssh/id_ed25519: type a new passphrase'
      The stdout should include '10:41:02  CHANGED  [identity]        ~/.ssh/id_ed25519: applied — verified'
      The stdout should include 'finish — 1 changed · 0 ok · 0 failed'
      The stdout should not include 'did not appear within 30 s'
      The stdout should include 'rc=0'
      The stdout should not include "$SECRET"
      The value "$(calls)" should not include "$SECRET"
    End

    It 'the second run asks nothing: one OK (M3)'
      second_run() { pty_run $SECRET $SECRET $SECRET > /dev/null; : > $WORK/calls; pty_run }
      When call second_run
      The stdout should include '10:41:02  OK       [identity]        ~/.ssh/id_ed25519: already present — skipping'
      The stdout should not include 'ACTION'
      The stdout should include 'rc=0'
      The value "$(calls)" should not include 'apple-use-keychain'
    End
  End

  Describe '_identity_fingerprint (pure)'
    It 'reads the fingerprint from the captured ssh-keygen -l line'
      When call _identity_fingerprint "$(<$FIXTURES/ssh-keygen/l-ed25519-captured-26.6.2-10.3p1.txt)"
      The status should be success
      The variable REPLY should equal 'SHA256:/Add+oUhWzRbVYSyIyVXithXPAf6VB4AzEjNT2XSJGA'
    End

    Describe 'rejects anything else'
      Parameters
        ''
        'not a key'
        '256 MD5:aa:bb comment (ED25519)'
        $'256 SHA256:abc one (ED25519)\n256 SHA256:def two (ED25519)'
      End

      It "rejects [$1]"
        When call _identity_fingerprint "$1"
        The status should be failure
        The variable REPLY should equal ''
      End
    End
  End

  Describe '_identity_agent_has (pure)'
    FP='SHA256:/Add+oUhWzRbVYSyIyVXithXPAf6VB4AzEjNT2XSJGA'

    It 'finds the key in the captured one-key list'
      When call _identity_agent_has $FP "$(<$FIXTURES/ssh-add/l-one-key-captured-26.6.2-10.3p1.txt)"
      The status should be success
    End

    It 'finds nothing in the captured empty-agent answer'
      When call _identity_agent_has $FP "$(<$FIXTURES/ssh-add/l-no-identities-captured-26.6.2-10.3p1.txt)"
      The status should be failure
    End

    It 'ignores a comment that holds the fingerprint'
      When call _identity_agent_has $FP "256 SHA256:other $FP (ED25519)"
      The status should be failure
    End
  End

  Describe 'conventions'
    It 'uses the -f shebang (DEC-18)'
      The line 1 of contents of file "$SHELLSPEC_PROJECT_ROOT/modules/identity.zsh" should equal '#!/bin/zsh -f'
    End

    It "runs Apple's ssh-keygen and ssh-add by full path by default"
      defaults() { /bin/zsh -f -c "unset DOTFILES_SSH_KEYGEN DOTFILES_SSH_ADD; source ${(q)SHELLSPEC_PROJECT_ROOT}/modules/identity.zsh; print -r -- \$DOTFILES_SSH_KEYGEN \$DOTFILES_SSH_ADD" }
      When call defaults
      The stdout should equal '/usr/bin/ssh-keygen /usr/bin/ssh-add'
    End

    # Code lines only: comments may describe what the code never does.
    code_lines() { grep -v -E '^[[:space:]]*#' $SHELLSPEC_PROJECT_ROOT/modules/identity.zsh }

    It 'never reads a passphrase or passes one: no read, no -N, and -P only with an empty value (FR-15.8)'
      secrets() { code_lines | grep -E "(^|[^_[:alnum:]])read([^_[:alnum:]]|$)| -N( |$)| -P [^']| -P '[^']" }
      When call secrets
      The stdout should equal ''
      The status should be failure
    End

    It 'needs no root: the module never calls sudo (architecture §4)'
      root_calls() { grep -c -E 'DOTFILES_SUDO|sudo_acquire' $SHELLSPEC_PROJECT_ROOT/modules/identity.zsh }
      When call root_calls
      The stdout should equal 0
      The status should be failure
    End
  End
End
