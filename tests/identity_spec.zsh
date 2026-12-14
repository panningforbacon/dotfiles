# Fixture tests for modules/identity.zsh: the GitHub login, the email check,
# the SSH key, its two registrations, the git identity file and git's
# effective values (FR-3.4, FR-9.1 to FR-9.5, FR-14.2, FR-14.3, FR-15.8,
# FR-16.1, NFR-3, CR-18, CR-30, ADR-0012; issue 81 decisions 2 and 3; issue
# 82 decisions 1 to 4; issue 83 decisions 1 and 2).
# The real lib/log.zsh, lib/converge.zsh and lib/prompt.zsh are loaded, so
# lines and counters are tested end to end. The clock, ssh-keygen, ssh-add
# and gh are stand-ins, and HOME is a temporary folder. The stand-ins
# answer from captured fixtures, listed in tests/fixtures/README.md:
# ssh-keygen and ssh-add from the set SSH_STUB_CAPTURE names, spike S-8's
# macOS 26 set by default (issue 90 decision 3). The gh stand-in runs the
# module's own jq filter over the JSON fixtures, so the filter is tested
# too; that needs jq on PATH.
#
# Outside the pseudo-terminal tests, the stage runs with stdin from
# /dev/null, so it is run only where it asks nothing, or bails out. The
# apply is tested by calling converge with the module's three steps, the
# passphrases coming from stdin. A whole first run, typed at a terminal,
# runs in a pseudo-terminal (zsh/zpty).
#
# git is the real one, first on PATH. It reads only the temporary HOME: no
# system file, no XDG_CONFIG_HOME and no GIT_CONFIG_GLOBAL. Each example
# starts with the repo's git config linked into that HOME and the identity
# file written, as a provisioned Mac has them.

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
  BAIL='10:41:02  ACTION   [identity]                   run bin/provision in a terminal window: the SSH key ~/.ssh/id_ed25519 needs its passphrase typed there.'
  # The placeholder account of the gh fixtures: ID 12345, login bacon.
  NOREPLY='12345+bacon@users.noreply.github.com'
  LOGIN_OK='10:41:02  OK       [identity]                   GitHub login: already logged in as bacon — skipping'
  EMAIL_OK="10:41:02  OK       [identity]                   GIT_AUTHOR_EMAIL: bacon's no-reply address — verified"
  KEY_OK='10:41:02  OK       [identity]                   ~/.ssh/id_ed25519: already present — skipping'
  AUTH_OK='10:41:02  OK       [identity]                   GitHub authentication key: already registered — skipping'
  SIGN_OK='10:41:02  OK       [identity]                   GitHub signing key: already registered — skipping'
  LOGIN_BAIL='10:41:02  ACTION   [identity]                   run bin/provision in a terminal window: the GitHub login needs Enter pressed there, then your approval in the browser.'
  LOGIN_REMEDY='fix what gh reports above, then re-run'
  REG_REMEDY='check the login with gh auth status --hostname github.com, then re-run'
  SCOPES='write:public_key,write:ssh_signing_key'
  GIT_NAME='Bacon'
  IDENTITY="$FAKE_HOME/.config/git/identity"
  SHARED="$SHELLSPEC_PROJECT_ROOT/home/.config/git/config"
  FILE_OK='10:41:02  OK       [identity]                   ~/.config/git/identity: already up to date — skipping'
  FILE_CHANGED='10:41:02  CHANGED  [identity]                   ~/.config/git/identity: written — verified'
  FILE_REMEDY='~/.config/git must be a folder outside the repository that you can write to; fix it, then re-run'
  NAME_OK='10:41:02  OK       [identity]                   user.name: ~/.config/git/identity — verified'
  EMAIL_GIT_OK='10:41:02  OK       [identity]                   user.email: ~/.config/git/identity — verified'
  SIGNINGKEY_OK='10:41:02  OK       [identity]                   user.signingkey: ~/.config/git/identity — verified'
  FORMAT_OK='10:41:02  OK       [identity]                   gpg.format: ~/.config/git/config — verified'
  GPGSIGN_OK='10:41:02  OK       [identity]                   commit.gpgsign: ~/.config/git/config — verified'
  UNSET_REMEDY='not set by any file — check that ~/.config/git/config links into the repo and includes ~/.config/git/identity, then re-run'
  # What the temporary HOME holds once git is set up, as tree() lists it.
  GIT_TREE=$'.config\n.config/git\n.config/git/config\n.config/git/identity'

  # The stand-ins. Each records its arguments in calls, joined by |, and
  # keeps its state as marker files in $WORK:
  #   agent-absent   ssh-add -l finds no agent (exit 2)
  #   agent-holds    the agent holds the key
  #   stored         the Keychain holds the passphrase
  #   no-passphrase  the key on disk has no passphrase
  #   odd-key        ssh-keygen -y fails with an unexpected message
  #   keygen-fails   generation fails
  #   add-noop       ssh-add succeeds without loading the key
  # The gh stand-in records its arguments in gh-calls, with the two gh
  # variables it was given. gh-status holds the JSON gh auth status reads,
  # and gh-keys the list gh ssh-key list prints. Its markers:
  #   gh-status-fails  gh auth status fails
  #   gh-login-fails   gh auth login and refresh fail
  #   gh-login-noop    they succeed without changing the login
  #   gh-api-fails     gh api user fails
  #   gh-list-fails    gh ssh-key list fails
  #   gh-add-fails     gh ssh-key add fails
  #   gh-add-noop      gh ssh-key add succeeds without adding the key
  # Passphrases are read without echo and kept nowhere. A stand-in about to
  # read a passphrase from a terminal fails at once instead, with exit 98,
  # unless SSH_STUB_TERMINAL=allowed: only the pseudo-terminal tests type
  # at a terminal, and anywhere else the read would wait forever.
  write_stubs() {
    mkdir -p $WORK/bin
    print -r -- '#!/bin/zsh -f
state=${0:A:h:h}
fix=$SSH_STUB_FIXTURES
cap=${SSH_STUB_CAPTURE:-26.6.2-10.3p1}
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
      cat $fix/ssh-keygen/y-empty-passphrase-none-captured-$cap.txt; exit 0
    fi
    cat $fix/ssh-keygen/y-empty-passphrase-protected-captured-$cap.txt >&2
    exit 255 ;;
  (-l)
    cat $fix/ssh-keygen/l-ed25519-captured-$cap.txt ;;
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
    cat $fix/ssh-keygen/y-empty-passphrase-none-captured-$cap.txt > $file.pub ;;
  (*) exit 64 ;;
esac' > $WORK/bin/ssh-keygen
    print -r -- '#!/bin/zsh -f
state=${0:A:h:h}
fix=$SSH_STUB_FIXTURES
cap=${SSH_STUB_CAPTURE:-26.6.2-10.3p1}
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
      cat $fix/ssh-add/l-no-agent-captured-$cap.txt >&2; exit 2
    fi
    if [[ -e $state/agent-holds ]]; then
      cat $fix/ssh-add/l-one-key-captured-$cap.txt; exit 0
    fi
    cat $fix/ssh-add/l-no-identities-captured-$cap.txt; exit 1 ;;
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
    print -r -- '#!/bin/zsh -f
state=${0:A:h:h}
fix=$SSH_STUB_FIXTURES
print -r -- "gh ${(j:|:)@} [prompt=${GH_PROMPT_DISABLED:-unset} notifier=${GH_NO_UPDATE_NOTIFIER:-unset}]" >> $state/gh-calls
case "$1 $2" in
  ("auth status")
    if [[ -e $state/gh-status-fails ]]; then
      print -r -- "error connecting to api.github.com" >&2; exit 1
    fi
    [[ $(<$state/gh-status) == *github.com* ]] || cat $fix/gh/auth-status-logged-out-2.106.1.txt >&2
    jq -r -- ${@[${@[(i)--jq]}+1]} $state/gh-status ;;
  ("auth login"|"auth refresh")
    if [[ -t 0 && ${SSH_STUB_TERMINAL:-} != allowed ]]; then
      print -r -- "stand-in gh: stdin is a terminal, so it would wait for Enter; this test must give it stdin" >&2
      exit 98
    fi
    print -r -- "! First copy your one-time code: ABCD-1234"
    print -rn -- "Press Enter to open https://github.com/login/device in your browser... "
    IFS= read -r line || exit 1
    print
    if [[ -e $state/gh-login-fails ]]; then
      print -r -- "error: authentication failed" >&2; exit 1
    fi
    [[ -e $state/gh-login-noop ]] || cp $fix/gh/auth-status-json-logged-in-2.106.1.txt $state/gh-status
    print -r -- "✓ Authentication complete." ;;
  ("api user")
    if [[ $(<$state/gh-status) != *github.com* ]]; then
      cat $fix/gh/not-logged-in-2.106.1.txt >&2; exit 4
    fi
    if [[ -e $state/gh-api-fails ]]; then
      print -r -- "HTTP 502: Bad Gateway" >&2; exit 1
    fi
    cat $fix/gh/api-user-id-login-2.106.1.txt ;;
  ("ssh-key list")
    if [[ -e $state/gh-list-fails ]]; then
      print -r -- "HTTP 502: Bad Gateway" >&2; exit 1
    fi
    cat $state/gh-keys ;;
  ("ssh-key add")
    if [[ -e $state/gh-add-fails ]]; then
      print -r -- "HTTP 422: key is already in use" >&2; exit 1
    fi
    words=( $(<$3) )
    fields=( "${@[${@[(i)--title]}+1]}" "$words[1] $words[2]" 2026-12-09T17:00:00Z 333333 "${@[${@[(i)--type]}+1]}" )
    [[ -e $state/gh-add-noop ]] || print -r -- ${(pj:\t:)fields} >> $state/gh-keys
    print -r -- "✓ Public key added to your account" ;;
  (*) exit 64 ;;
esac' > $WORK/bin/gh
    chmod +x $WORK/bin/ssh-keygen $WORK/bin/ssh-add $WORK/bin/gh
  }

  setup() {
    unset NO_COLOR CHECK_MODE SSH_STUB_TERMINAL SSH_STUB_CAPTURE GH_PROMPT_DISABLED GH_NO_UPDATE_NOTIFIER
    unset XDG_CONFIG_HOME GIT_CONFIG_GLOBAL DOTFILES_GIT
    export GIT_CONFIG_NOSYSTEM=1
    LOG_MODULE=provision; LOG_COUNTS=()
    rm -rf $WORK
    mkdir -p $FAKE_HOME/.ssh
    chmod 700 $FAKE_HOME/.ssh
    write_stubs
    : > $WORK/calls
    export SSH_STUB_FIXTURES=$FIXTURES
    DOTFILES_SSH_KEYGEN=$WORK/bin/ssh-keygen
    DOTFILES_SSH_ADD=$WORK/bin/ssh-add
    DOTFILES_GH=$WORK/bin/gh
    gh_status logged-in
    gh_keys both
    : > $WORK/gh-calls
    HOME=$FAKE_HOME
    DOTFILES_DIR=$SHELLSPEC_PROJECT_ROOT
    DOTFILES_GIT=git
    typeset -gA INPUTS=( COMPUTER_NAME "$NAME" GIT_AUTHOR_NAME "$GIT_NAME" GIT_AUTHOR_EMAIL "$NOREPLY" )
    git_ready
  }
  BeforeEach 'setup'

  # The repo's git config linked, as the dotfiles stage leaves it, and the
  # identity file written for INPUTS, as an earlier run leaves it.
  git_ready() {
    mkdir -p $FAKE_HOME/.config/git
    ln -s $SHARED $FAKE_HOME/.config/git/config
    ( LOG_MODULE=identity; _identity_git_file ) > /dev/null
  }

  # The identity item and the git values, as the stage runs them.
  git_file() { LOG_MODULE=identity; _identity_git_file }
  git_values() { LOG_MODULE=identity; _identity_git_values }

  # The identity file without its comment lines.
  identity_body() { grep -v '^#' $IDENTITY }

  # A protected key pair on disk, as ssh-keygen would leave it.
  have_key() {
    print -r -- 'stub private key' > $KEY
    cp $FIXTURES/ssh-keygen/y-empty-passphrase-none-captured-26.6.2-10.3p1.txt $KEY.pub
  }
  # The key is in the agent and its passphrase in the Keychain.
  loaded() { : > $WORK/stored; : > $WORK/agent-holds }

  calls() { print -r -- "$(<$WORK/calls)" }

  # gh_status <fixture>: logged-in, logged-out or missing-key-scopes.
  gh_status() { cp $FIXTURES/gh/auth-status-json-$1-2.106.1.txt $WORK/gh-status }
  # gh_json <state> <token source>: a logged-in status no fixture covers.
  gh_json() {
    print -r -- '{"hosts":{"github.com":[{"state":"'$1'","active":true,"host":"github.com","login":"bacon","tokenSource":"'$2'","scopes":"gist, read:org, repo, write:public_key, write:ssh_signing_key","gitProtocol":"ssh"}]}}' > $WORK/gh-status
  }
  # gh_keys <fixture>: empty, authentication-only or both.
  gh_keys() { cp $FIXTURES/gh/ssh-key-list-$1-2.106.1.txt $WORK/gh-keys }
  gh_calls() { print -r -- "$(<$WORK/gh-calls)" }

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

  # The login item as the stage converges it.
  login_item() {
    LOG_MODULE=identity
    converge --passthrough 'GitHub login' 'logged in with the key scopes' $LOGIN_REMEDY \
      _identity_login_check _identity_login_apply _identity_login_verify $DOTFILES_GH
  }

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
      The line 1 of stdout should equal '10:41:02  ▶        [identity]                   start'
      The line 2 of stdout should equal "$LOGIN_OK"
      The line 3 of stdout should equal "$EMAIL_OK"
      The line 4 of stdout should equal "$KEY_OK"
      The line 5 of stdout should equal "$AUTH_OK"
      The line 6 of stdout should equal "$SIGN_OK"
      The line 7 of stdout should equal "$FILE_OK"
      The line 8 of stdout should equal "$NAME_OK"
      The line 9 of stdout should equal "$EMAIL_GIT_OK"
      The line 10 of stdout should equal "$SIGNINGKEY_OK"
      The line 11 of stdout should equal "$FORMAT_OK"
      The line 12 of stdout should equal "$GPGSIGN_OK"
      The line 13 of stdout should equal '10:41:02  ■        [identity]                   finish — 0 changed · 11 ok · 0 failed'
      The lines of stdout should equal 13
      The stderr should equal ''
      The value "$(calls)" should not include '-q'
      The value "$(calls)" should not include 'apple-use-keychain'
      The contents of file "$KEY" should equal 'stub private key'
    End

    It 'check mode: the same OK lines'
      have_key; loaded
      CHECK_MODE=1
      When call stage
      The status should equal 0
      The line 4 of stdout should equal "$KEY_OK"
      The line 7 of stdout should equal "$FILE_OK"
      The lines of stdout should equal 13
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
      The line 4 of stdout should equal '10:41:02  DIFF     [identity]                   ~/.ssh/id_ed25519: missing — would change'
      The line 5 of stdout should equal '10:41:02  DIFF     [identity]                   GitHub authentication key: ~/.ssh/id_ed25519.pub does not exist yet — would change'
      The line 6 of stdout should equal '10:41:02  DIFF     [identity]                   GitHub signing key: ~/.ssh/id_ed25519.pub does not exist yet — would change'
      The lines of stdout should equal 13
      The stdout should not include 'ACTION'
      The value "$(tree)" should equal "$GIT_TREE"
      The value "$(calls)" should equal $'ssh-add -l\nssh-add -l'
      The value "$(counts)" should equal 'ok=8 changed=0 would_change=3 failed=0'
    End

    It 'a key not loaded: one DIFF; ssh-add never loads it'
      have_key
      When call stage
      The status should equal 0
      The line 4 of stdout should equal '10:41:02  DIFF     [identity]                   ~/.ssh/id_ed25519: not loaded from the Keychain — would change'
      The value "$(calls)" should not include 'apple-use-keychain'
    End
  End

  Describe 'no terminal (architecture §6)'
    It 'no key: one ACTION, returns 2; nothing is generated'
      When call stage
      The status should equal 2
      The line 4 of stdout should equal "$BAIL"
      The line 5 of stdout should equal '10:41:02  ■        [identity]                   finish — 0 changed · 2 ok · 0 failed'
      The stderr should equal ''
      The value "$(tree)" should equal "$GIT_TREE"$'\n.ssh'
      The value "$(calls)" should equal 'ssh-add -l'
    End

    It 'a key not loaded: the same bail-out; ssh-add never runs'
      have_key
      When call stage
      The status should equal 2
      The line 4 of stdout should equal "$BAIL"
      The value "$(calls)" should not include 'apple-use-keychain'
    End
  End

  Describe 'failures the run never repairs'
    It 'a key without a passphrase: one FAIL with the ssh-keygen -p remedy (FR-9.5)'
      have_key; : > $WORK/no-passphrase
      When call stage
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [identity]                   ~/.ssh/id_ed25519: the key has no passphrase — ssh-keygen -p -f ~/.ssh/id_ed25519, then re-run'
      The stdout should include 'finish — 0 changed · 2 ok · 1 failed'
      The value "$(calls)" should equal "ssh-keygen -y|-P||-f|$KEY"
    End

    It 'the same in check mode'
      have_key; : > $WORK/no-passphrase
      CHECK_MODE=1
      When call stage
      The status should equal 1
      The stderr should include 'the key has no passphrase'
      The stdout should include 'finish — 0 changed · 2 ok · 1 failed'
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
      The stderr should equal "10:41:02  FAIL     [identity]                   ~/.ssh/id_ed25519: found only $2, left untouched — restore the other file or move this one aside, then re-run"
      The value "$(tree)" should equal "$GIT_TREE
.ssh
${2#\~/}"
      The value "$(calls)" should equal ''
        The stdout should include 'finish — 0 changed · 2 ok · 1 failed'
      End
    End
  End

  Describe 'no agent reachable'
    It 'no key: one FAIL before anything is generated (issue 81 decision 3)'
      : > $WORK/agent-absent
      When call stage
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [identity]                   ~/.ssh/id_ed25519: no ssh agent is reachable — run from a terminal window on the Mac, then re-run'
      The stdout should include 'finish — 0 changed · 2 ok · 1 failed'
      The value "$(tree)" should equal "$GIT_TREE"$'\n.ssh'
    End

    It 'a key on disk: the same FAIL'
      have_key; : > $WORK/agent-absent
      When call stage
      The status should equal 1
      The stderr should include 'no ssh agent is reachable'
      The stdout should include 'finish — 0 changed · 2 ok · 1 failed'
    End
  End

  It 'an unexpected answer from ssh-keygen -y: one FAIL quoting it'
    have_key; : > $WORK/odd-key
    When call stage
    The status should equal 1
    The stderr should equal "10:41:02  FAIL     [identity]                   ~/.ssh/id_ed25519: ssh-keygen -y: Load key \"$KEY\": invalid format — check the key with ssh-keygen -l -f ~/.ssh/id_ed25519.pub, then re-run"
    The stdout should include 'finish — 0 changed · 2 ok · 1 failed'
  End

  It 'COMPUTER_NAME missing with no key: one FAIL naming the bug; nothing is generated'
    INPUTS=( GIT_AUTHOR_EMAIL "$NOREPLY" )
    When call stage
    The status should equal 1
    The stderr should include 'COMPUTER_NAME was not loaded, so the key would have no comment'
    The stdout should include 'finish — 0 changed · 2 ok · 1 failed'
    The value "$(tree)" should equal "$GIT_TREE"$'\n.ssh'
  End

  # Every key state the stage reads from ssh-keygen and ssh-add, once per
  # captured set, so a change in OpenSSH's wording fails here by name.
  Describe 'the key state from each captured OpenSSH (issue 90 decision 3)'
    Parameters
      26.6.2-10.3p1
      27.2.1-10.5p1
    End

    It "$1, loaded and protected: one OK"
      export SSH_STUB_CAPTURE=$1
      have_key; loaded
      When call stage
      The status should equal 0
      The line 4 of stdout should equal "$KEY_OK"
    End

    It "$1, not loaded: one DIFF in check mode"
      export SSH_STUB_CAPTURE=$1
      have_key; CHECK_MODE=1
      When call stage
      The status should equal 0
      The line 4 of stdout should equal '10:41:02  DIFF     [identity]                   ~/.ssh/id_ed25519: not loaded from the Keychain — would change'
    End

    It "$1, no passphrase: one FAIL"
      export SSH_STUB_CAPTURE=$1
      have_key; : > $WORK/no-passphrase
      When call stage
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [identity]                   ~/.ssh/id_ed25519: the key has no passphrase — ssh-keygen -p -f ~/.ssh/id_ed25519, then re-run'
      The stdout should include 'finish — 0 changed · 2 ok · 1 failed'
    End

    It "$1, no agent: one FAIL"
      export SSH_STUB_CAPTURE=$1
      have_key; : > $WORK/agent-absent
      When call stage
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [identity]                   ~/.ssh/id_ed25519: no ssh agent is reachable — run from a terminal window on the Mac, then re-run'
      The stdout should include 'finish — 0 changed · 2 ok · 1 failed'
    End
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
      The line 1 of stdout should equal '10:41:02  ACTION   [identity]                   ~/.ssh/id_ed25519: type a new passphrase for this key twice, then once more to store it in the Keychain.'
      The stdout should include 'Enter same passphrase again: '
      The stdout should include "Enter passphrase for $KEY: "
      The line 5 of stdout should equal '10:41:02  CHANGED  [identity]                   ~/.ssh/id_ed25519: applied — verified'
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
      The line 1 of stdout should equal "10:41:02  ACTION   [identity]                   ~/.ssh/id_ed25519: if asked, type this key's passphrase to store it in the Keychain."
      The line 2 of stdout should equal '10:41:02  CHANGED  [identity]                   ~/.ssh/id_ed25519: applied — verified'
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
      The line 2 of stderr should equal "10:41:02  FAIL     [identity]                   ~/.ssh/id_ed25519: expected present, found no passphrase — $REMEDY"
    End

    It 'ssh-keygen fails: one FAIL pointing at its output; ssh-add never runs'
      : > $WORK/keygen-fails
      When call key_item
      The status should equal 1
      The line 1 of stderr should equal 'generation failed'
      The line 2 of stderr should equal "10:41:02  FAIL     [identity]                   ~/.ssh/id_ed25519: _identity_key_apply exited 1, see its output above — $REMEDY"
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

  Describe 'the GitHub login (FR-9.2, CR-30)'
    BeforeEach 'have_key; loaded'

    It 'logged in with the key scopes: one OK; no browser opens'
      When call stage
      The status should equal 0
      The line 2 of stdout should equal "$LOGIN_OK"
      The value "$(gh_calls)" should include "gh auth|status|--hostname|github.com|--json|hosts|--jq|$IDENTITY_LOGIN_FILTER [prompt=1 notifier=1]"
      The value "$(gh_calls)" should not include 'auth|login'
      The value "$(gh_calls)" should not include 'auth|refresh'
    End

    It 'every captured gh call runs with prompts and the release notice off'
      gh_keys empty
      not_quiet() { stage > /dev/null 2>&1; grep -c -v -F '[prompt=1 notifier=1]' $WORK/gh-calls }
      When call not_quiet
      The stdout should equal 0
      The status should be failure
    End

    It "logged out: one ACTION, gh's output with the ADR-0012 flags, then one CHANGED after the read-back (CR-18)"
      gh_status logged-out
      Data
        #|
      End
      When call login_item
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ACTION   [identity]                   GitHub login: press Enter when gh asks, then type the code it shows in your browser and approve.'
      The line 2 of stdout should equal '! First copy your one-time code: ABCD-1234'
      The line 3 of stdout should start with 'Press Enter to open https://github.com/login/device'
      The line 4 of stdout should equal '✓ Authentication complete.'
      The line 5 of stdout should equal '10:41:02  CHANGED  [identity]                   GitHub login: applied — verified'
      The stderr should equal ''
      The value "$(gh_calls)" should include "gh auth|login|--hostname|github.com|--git-protocol|ssh|--web|--skip-ssh-key|--scopes|$SCOPES [prompt=unset notifier=1]"
      The value "$(counts)" should equal 'ok=0 changed=1 would_change=0 failed=0'
    End

    It 'logged in without the key scopes: one ACTION, gh auth refresh, then one CHANGED'
      gh_status missing-key-scopes
      Data
        #|
      End
      When call login_item
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ACTION   [identity]                   GitHub login: press Enter when gh asks, then approve the new key permissions in your browser.'
      The line 5 of stdout should equal '10:41:02  CHANGED  [identity]                   GitHub login: applied — verified'
      The value "$(gh_calls)" should include "gh auth|refresh|--hostname|github.com|--scopes|$SCOPES [prompt=unset notifier=1]"
      The value "$(gh_calls)" should not include 'auth|login'
    End

    Describe 'no terminal (architecture §6)'
      Parameters
        logged-out
        missing-key-scopes
      End

      It "$1: one ACTION, returns 2; no browser opens and nothing later runs"
        gh_status $1
        When call stage
        The status should equal 2
        The line 2 of stdout should equal "$LOGIN_BAIL"
        The line 3 of stdout should equal '10:41:02  ■        [identity]                   finish — 0 changed · 0 ok · 0 failed'
        The stderr should equal ''
        The value "$(gh_calls)" should not include 'auth|login'
        The value "$(gh_calls)" should not include 'auth|refresh'
        The value "$(calls)" should equal ''
      End
    End

    It 'gh fails: one FAIL pointing at its output; never CHANGED'
      gh_status logged-out; : > $WORK/gh-login-fails
      Data
        #|
      End
      When call login_item
      The status should equal 1
      The stdout should not include 'CHANGED'
      The line 1 of stderr should equal 'error: authentication failed'
      The line 2 of stderr should equal "10:41:02  FAIL     [identity]                   GitHub login: _identity_login_apply exited 1, see its output above — $LOGIN_REMEDY"
    End

    It 'gh succeeds without logging in: FAIL from the read-back, never CHANGED (CR-18)'
      gh_status logged-out; : > $WORK/gh-login-noop
      Data
        #|
      End
      When call login_item
      The status should equal 1
      The stdout should not include 'CHANGED'
      The stderr should equal "10:41:02  FAIL     [identity]                   GitHub login: expected logged in with the key scopes, found logged out — $LOGIN_REMEDY"
    End

    Describe 'states the run never repairs: one FAIL; nothing after the login runs (issue 82 decision 2)'
      Parameters
        'a token outside the Keychain' success GH_TOKEN 'the token for bacon is kept in GH_TOKEN, not the Keychain — run gh auth logout, check that the login Keychain is unlocked, then re-run'
        'a token GitHub refuses'       error   keyring  'the token for bacon is no longer accepted (gh reports error) — run gh auth logout --hostname github.com, then re-run'
        'github.com not answering'     timeout keyring  'github.com did not answer — check the network connection, then re-run'
      End

      It "$1"
        gh_json $2 $3
        When call stage
        The status should equal 1
        The stderr should equal "10:41:02  FAIL     [identity]                   GitHub login: $4"
        The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
        The value "$(calls)" should equal ''
        The value "$(gh_calls)" should not include 'api|user'
      End

      It "$1, in check mode: the same FAIL"
        gh_json $2 $3
        CHECK_MODE=1
        When call stage
        The status should equal 1
        The stderr should equal "10:41:02  FAIL     [identity]                   GitHub login: $4"
        The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
      End
    End

    It 'gh auth status fails: one FAIL naming its exit code'
      : > $WORK/gh-status-fails
      When call stage
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [identity]                   GitHub login: gh auth status exited 1 — run gh auth status --hostname github.com to see why, then re-run'
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
    End

    It 'two accounts: only the active one counts'
      print -r -- '{"hosts":{"github.com":[{"state":"success","active":true,"host":"github.com","login":"bacon","tokenSource":"keyring","scopes":"gist, read:org, repo","gitProtocol":"ssh"},{"state":"success","active":false,"host":"github.com","login":"other","tokenSource":"keyring","scopes":"gist, read:org, repo, write:public_key, write:ssh_signing_key","gitProtocol":"ssh"}]}}' > $WORK/gh-status
      CHECK_MODE=1
      When call stage
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  DIFF     [identity]                   GitHub login: logged in as bacon without write:public_key, write:ssh_signing_key — would change'
    End
  End

  Describe 'gh missing'
    BeforeEach 'DOTFILES_GH=$WORK/nowhere/gh'

    It 'a normal run: one FAIL naming the Brewfile; nothing else runs'
      have_key; loaded
      When call stage
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [identity]                   GitHub: gh not found (looked for '$WORK/nowhere/gh') — check that the Brewfile lists gh, then re-run"
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
      The value "$(calls)" should equal ''
    End

    It 'check mode: one NOTE; the key is still checked; no other GitHub line'
      have_key; loaded
      CHECK_MODE=1
      When call stage
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  NOTE     [identity]                   GitHub: checked once gh is installed'
      The line 3 of stdout should equal "$KEY_OK"
      The line 4 of stdout should equal "$FILE_OK"
      The line 9 of stdout should equal "$GPGSIGN_OK"
      The lines of stdout should equal 10
      The stderr should equal ''
    End
  End

  Describe 'the email check (D5, issue 82 decision 1)'
    BeforeEach 'have_key; loaded'

    It "the account's no-reply address: one OK naming the account, not the address"
      When call stage
      The status should equal 0
      The line 3 of stdout should equal "$EMAIL_OK"
      The stdout should not include '12345'
      The value "$(gh_calls)" should include "gh api|user|--jq|.id, .login [prompt=1 notifier=1]"
    End

    It 'another address: one FAIL showing the expected one; the stage stops; .env is not written'
      INPUTS[GIT_AUTHOR_EMAIL]='12345+bacom@users.noreply.github.com'
      mkdir -p $WORK/checkout
      print -r -- 'GIT_AUTHOR_EMAIL=12345+bacom@users.noreply.github.com' > $WORK/checkout/.env
      DOTFILES_DIR=$WORK/checkout
      When call stage
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [identity]                   GIT_AUTHOR_EMAIL: is not bacon's no-reply address, which is $NOREPLY — set GIT_AUTHOR_EMAIL in .env to it, then re-run"
      The stdout should include 'finish — 0 changed · 1 ok · 1 failed'
      The contents of file "$WORK/checkout/.env" should equal 'GIT_AUTHOR_EMAIL=12345+bacom@users.noreply.github.com'
      The value "$(calls)" should equal ''
    End

    It 'GIT_AUTHOR_EMAIL not loaded: one FAIL naming the bug'
      INPUTS=( COMPUTER_NAME "$NAME" )
      When call stage
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [identity]                   GIT_AUTHOR_EMAIL: was not loaded — this is a bug in bin/provision or modules/inputs.zsh'
      The stdout should include 'finish — 0 changed · 1 ok · 1 failed'
    End

    It 'gh api user fails: one FAIL quoting gh'
      : > $WORK/gh-api-fails
      When call stage
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [identity]                   GIT_AUTHOR_EMAIL: could not look up the GitHub account (gh api user: HTTP 502: Bad Gateway) — check the network connection and gh auth status, then re-run'
      The stdout should include 'finish — 0 changed · 1 ok · 1 failed'
      The value "$(calls)" should equal ''
    End
  End

  Describe 'the key registrations (FR-9.3)'
    BeforeEach 'have_key; loaded'

    It 'both registered: one OK each; nothing is added'
      When call stage
      The status should equal 0
      The line 5 of stdout should equal "$AUTH_OK"
      The line 6 of stdout should equal "$SIGN_OK"
      The value "$(gh_calls)" should not include 'ssh-key|add'
    End

    It 'none registered: each type is added once, titled with the computer name, then read back (CR-18)'
      gh_keys empty
      add_calls() { stage; grep -F 'gh ssh-key' $WORK/gh-calls | paste -s -d / - }
      When call add_calls
      The status should equal 0
      The line 5 of stdout should equal '10:41:02  CHANGED  [identity]                   GitHub authentication key: registered — verified'
      The line 6 of stdout should equal '10:41:02  CHANGED  [identity]                   GitHub signing key: registered — verified'
      The line 7 of stdout should equal "$FILE_OK"
      The line 13 of stdout should equal '10:41:02  ■        [identity]                   finish — 2 changed · 9 ok · 0 failed'
      The line 14 of stdout should equal "gh ssh-key|list [prompt=1 notifier=1]/gh ssh-key|list [prompt=1 notifier=1]/gh ssh-key|add|$KEY.pub|--type|authentication|--title|$NAME [prompt=1 notifier=1]/gh ssh-key|list [prompt=1 notifier=1]/gh ssh-key|list [prompt=1 notifier=1]/gh ssh-key|list [prompt=1 notifier=1]/gh ssh-key|add|$KEY.pub|--type|signing|--title|$NAME [prompt=1 notifier=1]/gh ssh-key|list [prompt=1 notifier=1]"
      The stderr should equal ''
    End

    It 'registered for authentication only: only the signing key is added'
      gh_keys authentication-only
      When call stage
      The status should equal 0
      The line 5 of stdout should equal "$AUTH_OK"
      The line 6 of stdout should equal '10:41:02  CHANGED  [identity]                   GitHub signing key: registered — verified'
      The value "$(gh_calls)" should not include '--type|authentication'
    End

    It 'matching is by key content: another title and another comment still match'
      print -rl -- "Old Mac"$'\t'"ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIN11RZgEq+PT6bjTXclXW2V7P87+uqqgammfk9mnmOm/"$'\t'"2025-01-01T00:00:00Z"$'\t'"1"$'\t'"authentication" \
        "Old Mac"$'\t'"ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIN11RZgEq+PT6bjTXclXW2V7P87+uqqgammfk9mnmOm/"$'\t'"2025-01-01T00:00:00Z"$'\t'"2"$'\t'"signing" > $WORK/gh-keys
      When call stage
      The status should equal 0
      The line 5 of stdout should equal "$AUTH_OK"
      The line 6 of stdout should equal "$SIGN_OK"
    End

    It "the computer name as title on another key does not match"
      print -rl -- "$NAME"$'\t'"ssh-ed25519 AAAAotherkey"$'\t'"2025-01-01T00:00:00Z"$'\t'"1"$'\t'"authentication" \
        "$NAME"$'\t'"ssh-ed25519 AAAAotherkey"$'\t'"2025-01-01T00:00:00Z"$'\t'"2"$'\t'"signing" > $WORK/gh-keys
      When call stage
      The status should equal 0
      The line 5 of stdout should include 'GitHub authentication key: registered — verified'
      The line 6 of stdout should include 'GitHub signing key: registered — verified'
    End

    It 'gh adds nothing: FAIL from the read-back, never CHANGED (CR-18)'
      gh_keys empty; : > $WORK/gh-add-noop
      When call stage
      The status should equal 1
      The stdout should not include 'CHANGED'
      The line 1 of stderr should equal "10:41:02  FAIL     [identity]                   GitHub authentication key: expected registered, found not registered — $REG_REMEDY"
      The line 2 of stderr should equal "10:41:02  FAIL     [identity]                   GitHub signing key: expected registered, found not registered — $REG_REMEDY"
      The stdout should include 'finish — 0 changed · 9 ok · 2 failed'
    End

    It 'gh ssh-key add fails: one FAIL quoting gh'
      gh_keys empty; : > $WORK/gh-add-fails
      When call stage
      The status should equal 1
      The line 1 of stderr should equal "10:41:02  FAIL     [identity]                   GitHub authentication key: gh ssh-key add: HTTP 422: key is already in use — $REG_REMEDY"
      The stdout should include 'finish — 0 changed · 9 ok · 2 failed'
    End

    It 'gh ssh-key list fails: one FAIL quoting gh; nothing is added'
      : > $WORK/gh-list-fails
      When call stage
      The status should equal 1
      The line 1 of stderr should equal "10:41:02  FAIL     [identity]                   GitHub authentication key: gh ssh-key list: HTTP 502: Bad Gateway — $REG_REMEDY"
      The stdout should include 'finish — 0 changed · 9 ok · 2 failed'
      The value "$(gh_calls)" should not include 'ssh-key|add'
    End

    It 'a key FAIL ends the stage: nothing is listed or added (issue 82 decision 3)'
      gh_keys empty; : > $WORK/no-passphrase
      When call stage
      The status should equal 1
      The stderr should include 'the key has no passphrase'
      The stdout should include 'finish — 0 changed · 2 ok · 1 failed'
      The value "$(gh_calls)" should not include 'ssh-key'
    End

    It 'COMPUTER_NAME missing with a key: one FAIL per registration naming the bug; nothing is added'
      gh_keys empty
      INPUTS=( GIT_AUTHOR_NAME "$GIT_NAME" GIT_AUTHOR_EMAIL "$NOREPLY" )
      When call stage
      The status should equal 1
      The line 1 of stderr should equal '10:41:02  FAIL     [identity]                   GitHub authentication key: COMPUTER_NAME was not loaded, so the key would have no title — this is a bug in bin/provision or modules/inputs.zsh'
      The stdout should include 'finish — 0 changed · 9 ok · 2 failed'
      The value "$(gh_calls)" should not include 'ssh-key|add'
    End
  End

  Describe 'check mode on GitHub (FR-16.1)'
    BeforeEach 'have_key; loaded; CHECK_MODE=1'

    It 'logged out: one DIFF for the login, a NOTE for the email, one DIFF per registration; no browser opens'
      gh_status logged-out
      When call stage
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  DIFF     [identity]                   GitHub login: logged out — would change'
      The line 3 of stdout should equal '10:41:02  NOTE     [identity]                   GIT_AUTHOR_EMAIL: checked once gh is logged in'
      The line 4 of stdout should equal "$KEY_OK"
      The line 5 of stdout should equal '10:41:02  DIFF     [identity]                   GitHub authentication key: cannot be confirmed until the GitHub login is done — would change'
      The line 6 of stdout should equal '10:41:02  DIFF     [identity]                   GitHub signing key: cannot be confirmed until the GitHub login is done — would change'
      The line 7 of stdout should equal "$FILE_OK"
      The lines of stdout should equal 13
      The stderr should equal ''
      The value "$(counts)" should equal 'ok=7 changed=0 would_change=3 failed=0'
      The value "$(gh_calls)" should not include 'auth|login'
      The value "$(gh_calls)" should not include 'api|user'
      The value "$(gh_calls)" should not include 'ssh-key'
    End

    It 'without the key scopes: DIFF for the login and both registrations; the email is still checked; no refresh'
      gh_status missing-key-scopes
      When call stage
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  DIFF     [identity]                   GitHub login: logged in as bacon without write:public_key, write:ssh_signing_key — would change'
      The line 3 of stdout should equal "$EMAIL_OK"
      The line 5 of stdout should include 'GitHub authentication key: cannot be confirmed'
      The line 6 of stdout should include 'GitHub signing key: cannot be confirmed'
      The value "$(gh_calls)" should not include 'auth|refresh'
    End

    It 'logged in, nothing registered: one DIFF per registration; nothing is added'
      gh_keys empty
      When call stage
      The status should equal 0
      The line 5 of stdout should equal '10:41:02  DIFF     [identity]                   GitHub authentication key: not registered — would change'
      The line 6 of stdout should equal '10:41:02  DIFF     [identity]                   GitHub signing key: not registered — would change'
      The value "$(gh_calls)" should not include 'ssh-key|add'
    End
  End

  Describe 'the account ID and the token (NFR-3, FR-15.8)'
    It 'no line contains the account ID or a token, except the email FAIL'
      id_anywhere() {
        {
          have_key; loaded; gh_keys empty
          stage
          gh_status logged-out
          CHECK_MODE=1; stage; unset CHECK_MODE
          print | login_item
        } > $WORK/out 2>&1
        grep -c -E '12345|gho_' $WORK/out
      }
      When call id_anywhere
      The stdout should equal 0
      The status should be failure
    End

    It 'gh is never asked to print the token'
      have_key; loaded
      When call stage
      The status should equal 0
      The stdout should include 'finish — 0 changed · 11 ok · 0 failed'
      The value "$(gh_calls)" should not include 'show-token'
    End
  End

  Describe 'the shared git config (FR-9.4, FR-8.6)'
    # shared <key>: the value the repo's file sets, read by git itself.
    shared() { git config --file $SHARED --get $1 }

    Parameters
      gpg.format      ssh
      commit.gpgsign  true
      include.path    '~/.config/git/identity'
    End

    It "sets $1 to $2"
      When call shared $1
      The stdout should equal "$2"
    End
  End

  Describe 'the git identity file (FR-9.4, FR-3.4, ADR-0012)'
    BeforeEach 'have_key; loaded'

    It 'missing: written, then one CHANGED after the read-back (CR-18)'
      rm $IDENTITY
      When call git_file
      The status should equal 0
      The stdout should equal "$FILE_CHANGED"
      The value "$(identity_body)" should equal "[user]
	name = \"$GIT_NAME\"
	email = \"$NOREPLY\"
	signingkey = \"$FAKE_HOME/.ssh/id_ed25519.pub\""
      The path "$IDENTITY.tmp" should not be exist
      The value "$(counts)" should equal 'ok=0 changed=1 would_change=0 failed=0'
    End

    It 'the same content: one OK; the file is not rewritten'
      # The file is dated 2020 first; a rewrite would date it now.
      stamp() {
        zmodload -F zsh/stat b:zstat
        touch -t 202001010000 $IDENTITY
        local before=$(zstat +mtime $IDENTITY)
        git_file
        [[ $(zstat +mtime $IDENTITY) == $before ]] && print -r -- 'not rewritten'
      }
      When call stamp
      The line 1 of stdout should equal "$FILE_OK"
      The line 2 of stdout should equal 'not rewritten'
    End

    It 'a new GIT_AUTHOR_NAME in .env: rewritten with it (FR-3.4)'
      INPUTS[GIT_AUTHOR_NAME]='Bacon Two'
      When call git_file
      The stdout should equal "$FILE_CHANGED"
      The value "$(identity_body)" should include $'\tname = "Bacon Two"'
    End

    It 'an edited file: rewritten from the template'
      print -r -- '[user] name = Someone' >> $IDENTITY
      When call git_file
      The stdout should equal "$FILE_CHANGED"
      The contents of file "$IDENTITY" should not include 'Someone'
    End

    Describe 'check mode (FR-16.1)'
      BeforeEach 'CHECK_MODE=1'

      It 'missing: one DIFF; nothing is written'
        rm $IDENTITY
        When call git_file
        The stdout should equal '10:41:02  DIFF     [identity]                   ~/.config/git/identity: missing — would change'
        The path "$IDENTITY" should not be exist
      End

      It 'different: one DIFF; the file is untouched'
        INPUTS[GIT_AUTHOR_NAME]='Bacon Two'
        before() { print -r -- "$(<$IDENTITY)" }
        kept=$(before)
        When call git_file
        The stdout should equal '10:41:02  DIFF     [identity]                   ~/.config/git/identity: out of date — would change'
        The contents of file "$IDENTITY" should equal "$kept"
      End

      It 'GIT_AUTHOR_NAME not in .env yet: one NOTE'
        unset 'INPUTS[GIT_AUTHOR_NAME]'
        When call git_file
        The stdout should equal '10:41:02  NOTE     [identity]                   ~/.config/git/identity: checked once GIT_AUTHOR_NAME is set in .env'
      End
    End

    It 'GIT_AUTHOR_NAME not loaded in a normal run: one FAIL naming the bug; nothing is written'
      rm $IDENTITY
      unset 'INPUTS[GIT_AUTHOR_NAME]'
      When call git_file
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [identity]                   ~/.config/git/identity: GIT_AUTHOR_NAME was not loaded — this is a bug in bin/provision or modules/inputs.zsh'
      The path "$IDENTITY" should not be exist
    End

    Describe 'values are put in as text, never run (ADR-0012)'
      It 'a name with a backslash, quotes, # and ; is quoted, and git reads it back whole'
        INPUTS[GIT_AUTHOR_NAME]='Ba\con "B" #1; x'
        read_back() { git_file > /dev/null; git -C / config --get user.name }
        When call read_back
        The stdout should equal 'Ba\con "B" #1; x'
        The value "$(identity_body)" should include $'\tname = "Ba\\\\con \\"B\\" #1; x"'
      End

      It 'command substitution and parameters in a name stay text'
        INPUTS[GIT_AUTHOR_NAME]='$(touch '$WORK'/ran) `touch '$WORK'/ran` ${HOME}'
        read_back() { git_file > /dev/null; git -C / config --get user.name }
        When call read_back
        The stdout should equal "\$(touch $WORK/ran) \`touch $WORK/ran\` \${HOME}"
        The path "$WORK/ran" should not be exist
      End
    End

    Describe 'a placeholder left over: one FAIL naming it; nothing is written'
      It 'an unknown placeholder in the template'
        mkdir -p $WORK/checkout/templates
        print -r -- $'[user]\n\tname = {{GIT_AUTHOR_NAME}}\n\tother = {{OTHER}}' > $WORK/checkout/templates/git-identity.tmpl
        DOTFILES_DIR=$WORK/checkout
        rm $IDENTITY
        When call git_file
        The status should equal 1
        The stderr should start with '10:41:02  FAIL     [identity]                   ~/.config/git/identity: {{OTHER}} is left after filling templates/git-identity.tmpl'
        The path "$IDENTITY" should not be exist
      End

      It 'a placeholder inside a name is never filled'
        INPUTS[GIT_AUTHOR_NAME]='{{SIGNING_KEY}}'
        When call git_file
        The status should equal 1
        The stderr should include '{{SIGNING_KEY}} is left after filling'
        The contents of file "$IDENTITY" should include "name = \"$GIT_NAME\""
      End
    End

    It 'the template missing: one FAIL'
      mkdir -p $WORK/checkout
      DOTFILES_DIR=$WORK/checkout
      When call git_file
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [identity]                   ~/.config/git/identity: templates/git-identity.tmpl is missing — restore it with git checkout -- templates/git-identity.tmpl, then re-run'
    End

    It 'a folder where the file belongs: one FAIL; the folder is untouched'
      rm $IDENTITY; mkdir -p $IDENTITY/inside
      When call git_file
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [identity]                   ~/.config/git/identity: found a folder, left untouched — $FILE_REMEDY"
      The path "$IDENTITY/inside" should be directory
    End

    Describe '~/.config/git leading into the checkout (issue 83 decision 2)'
      inrepo() {
        mkdir -p $WORK/checkout/templates $WORK/checkout/home/.config/git
        cp $SHELLSPEC_PROJECT_ROOT/templates/git-identity.tmpl $WORK/checkout/templates/
        DOTFILES_DIR=$WORK/checkout
        rm -rf $FAKE_HOME/.config/git
        ln -s $WORK/checkout/home/.config/git $FAKE_HOME/.config/git
      }
      BeforeEach 'inrepo'

      It 'a normal run: one FAIL; nothing is written into the checkout'
        When call git_file
        The status should equal 1
        The stderr should equal "10:41:02  FAIL     [identity]                   ~/.config/git/identity: ~/.config/git leads into the repository, left untouched — $FILE_REMEDY"
        The path "$WORK/checkout/home/.config/git/identity" should not be exist
      End

      It 'check mode: one DIFF naming it'
        CHECK_MODE=1
        When call git_file
        The stdout should equal '10:41:02  DIFF     [identity]                   ~/.config/git/identity: ~/.config/git leads into the repository — would change'
      End
    End

    It 'a first run: the stage writes the file, then every setting is OK'
      rm $IDENTITY
      When call stage
      The status should equal 0
      The line 7 of stdout should equal "$FILE_CHANGED"
      The line 8 of stdout should equal "$NAME_OK"
      The line 13 of stdout should equal '10:41:02  ■        [identity]                   finish — 1 changed · 10 ok · 0 failed'
    End

    It 'gh missing in check mode: the file is still checked'
      DOTFILES_GH=$WORK/nowhere/gh
      CHECK_MODE=1
      rm $IDENTITY
      When call stage
      The status should equal 0
      The line 4 of stdout should equal '10:41:02  DIFF     [identity]                   ~/.config/git/identity: missing — would change'
    End

    It 'a registration FAIL does not stop it'
      gh_keys empty; : > $WORK/gh-add-fails
      rm $IDENTITY
      When call stage
      The status should equal 1
      The stdout should include "$FILE_CHANGED"
      The stderr should include 'GitHub signing key: gh ssh-key add'
    End
  End

  Describe "git's effective values (D4; issue 83 decision 1)"
    It 'each owned setting from its file: one OK naming the file'
      When call git_values
      The status should equal 0
      The line 1 of stdout should equal "$NAME_OK"
      The line 2 of stdout should equal "$EMAIL_GIT_OK"
      The line 3 of stdout should equal "$SIGNINGKEY_OK"
      The line 4 of stdout should equal "$FORMAT_OK"
      The line 5 of stdout should equal "$GPGSIGN_OK"
      The lines of stdout should equal 5
      The stdout should not include "$NOREPLY"
    End

    It '~/.gitconfig overrides the name and email: one FAIL each naming the value and the file; ~/.gitconfig is untouched (FR-14.2)'
      print -r -- $'[user]\n\tname = Old Name\n\temail = old@example.com' > $FAKE_HOME/.gitconfig
      When call git_values
      The status should equal 1
      The line 1 of stderr should equal "10:41:02  FAIL     [identity]                   user.name: 'Old Name' from ~/.gitconfig overrides ~/.config/git/identity — remove it from that file, then re-run"
      The line 2 of stderr should equal "10:41:02  FAIL     [identity]                   user.email: 'old@example.com' from ~/.gitconfig overrides ~/.config/git/identity — remove it from that file, then re-run"
      The lines of stderr should equal 2
      The line 1 of stdout should equal "$SIGNINGKEY_OK"
      The contents of file "$FAKE_HOME/.gitconfig" should equal $'[user]\n\tname = Old Name\n\temail = old@example.com'
    End

    It '~/.gitconfig turns signing off: one FAIL'
      print -r -- $'[commit]\n\tgpgsign = false' > $FAKE_HOME/.gitconfig
      When call git_values
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [identity]                   commit.gpgsign: 'false' from ~/.gitconfig overrides ~/.config/git/config — remove it from that file, then re-run"
      The line 4 of stdout should equal "$FORMAT_OK"
      The lines of stdout should equal 4
    End

    It "a repository's own config does not take part: git is asked from /"
      mkdir -p $WORK/project
      in_project() {
        git -C $WORK/project init -q
        git -C $WORK/project config user.name 'Project Name'
        cd $WORK/project && git_values
      }
      When call in_project
      The line 1 of stdout should equal "$NAME_OK"
    End

    Describe 'nothing sets them'
      BeforeEach 'rm $FAKE_HOME/.config/git/config'

      It 'a normal run: one FAIL per setting'
        When call git_values
        The status should equal 1
        The line 1 of stderr should equal "10:41:02  FAIL     [identity]                   user.name: $UNSET_REMEDY"
        The line 5 of stderr should equal "10:41:02  FAIL     [identity]                   commit.gpgsign: $UNSET_REMEDY"
        The lines of stderr should equal 5
      End

      It 'check mode: one NOTE per setting'
        CHECK_MODE=1
        When call git_values
        The status should equal 0
        The line 1 of stdout should equal '10:41:02  NOTE     [identity]                   user.name: checked once the run has written it'
        The lines of stdout should equal 5
        The stderr should equal ''
      End
    End

    It 'git missing: one FAIL'
      DOTFILES_GIT=$WORK/nowhere/git
      When call git_values
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [identity]                   git: not found (looked for '$WORK/nowhere/git') — check that the Brewfile lists git, then re-run"
    End

    Describe 'git answers something else: one FAIL quoting it'
      # fake_git <script body>: a stand-in for git.
      fake_git() {
        print -r -- $'#!/bin/zsh -f\n'"$1" > $WORK/bin/git
        chmod +x $WORK/bin/git
        DOTFILES_GIT=$WORK/bin/git
      }

      It 'an answer without a scope, an origin and a value'
        fake_git 'print -r -- weird'
        When call _identity_git_value $WORK/bin/git user.name $IDENTITY
        The status should equal 1
        The stderr should equal "10:41:02  FAIL     [provision]                  user.name: git config answered 'weird', not a scope, an origin and a value — run git config --show-scope --show-origin --get user.name, check what it prints, then re-run"
      End

      It 'an error'
        fake_git 'print -u2 -r -- "fatal: bad config line 3"; exit 128'
        When call _identity_git_value $WORK/bin/git user.name $IDENTITY
        The status should equal 1
        The stderr should equal '10:41:02  FAIL     [provision]                  user.name: git config: fatal: bad config line 3 — fix what git reports, then re-run'
      End
    End
  End

  Describe '_identity_render and _identity_quote (pure)'
    It 'fills every placeholder, each value quoted'
      When call _identity_render $'{{GIT_AUTHOR_NAME}}|{{GIT_AUTHOR_EMAIL}}|{{SIGNING_KEY}}\n' 'A "b"' 'e@x' '/k.pub'
      The status should be success
      The variable REPLY should equal $'"A \\"b\\""|"e@x"|"/k.pub"\n'
    End

    It 'names the first placeholder left over'
      When call _identity_render $'{{ONE}} {{TWO}}\n' n e k
      The status should equal 1
      The variable REPLY should equal '{{ONE}}'
    End

    It 'names an unclosed placeholder up to the end of its line'
      When call _identity_render $'x {{open\nnext }}\n' n e k
      The status should equal 1
      The variable REPLY should equal '{{open}}'
    End

    Parameters
      'plain'    '"plain"'
      'a\b'      '"a\\b"'
      'say "hi"' '"say \"hi\""'
      '# ; ok'   '"# ; ok"'
    End

    It "quotes [$1] as [$2]"
      When call _identity_quote "$1"
      The variable REPLY should equal "$2"
    End
  End

  # pty_run <answer>...
  # Runs the stage in a new zsh inside a pseudo-terminal, where stdin is a
  # terminal. Each answer, a passphrase or an empty line for gh's Enter, is
  # typed once a prompt for it has appeared.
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
DOTFILES_GH=${(q)DOTFILES_GH}; DOTFILES_DIR=${(q)SHELLSPEC_PROJECT_ROOT}
typeset -A INPUTS=( COMPUTER_NAME ${(q)NAME} GIT_AUTHOR_NAME ${(q)GIT_NAME} GIT_AUTHOR_EMAIL ${(q)NOREPLY} )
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
        prompts=( ${(M)${(f)out}:#(Enter *passphrase*|Press Enter*)} )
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
      The stdout should include '10:41:02  ACTION   [identity]                   ~/.ssh/id_ed25519: type a new passphrase'
      The stdout should include '10:41:02  CHANGED  [identity]                   ~/.ssh/id_ed25519: applied — verified'
      The stdout should include 'finish — 1 changed · 10 ok · 0 failed'
      The stdout should not include 'did not appear within 30 s'
      The stdout should include 'rc=0'
      The stdout should not include "$SECRET"
      The value "$(calls)" should not include "$SECRET"
    End

    It 'the second run asks nothing: one OK (M3)'
      second_run() { pty_run $SECRET $SECRET $SECRET > /dev/null; : > $WORK/calls; pty_run }
      When call second_run
      The stdout should include '10:41:02  OK       [identity]                   ~/.ssh/id_ed25519: already present — skipping'
      The stdout should not include 'ACTION'
      The stdout should include 'rc=0'
      The value "$(calls)" should not include 'apple-use-keychain'
    End

    It 'logged out, no key: two stops, the GitHub login, then the passphrase (FR-9.2, CR-30)'
      gh_status logged-out
      When call pty_run '' $SECRET $SECRET $SECRET
      The stdout should include '10:41:02  ACTION   [identity]                   GitHub login: press Enter when gh asks'
      The stdout should include '! First copy your one-time code: ABCD-1234'
      The stdout should include '10:41:02  CHANGED  [identity]                   GitHub login: applied — verified'
      The stdout should include "$EMAIL_OK"
      The stdout should include '10:41:02  CHANGED  [identity]                   ~/.ssh/id_ed25519: applied — verified'
      The stdout should include 'finish — 2 changed · 9 ok · 0 failed'
      The stdout should not include 'did not appear within 30 s'
      The stdout should include 'rc=0'
      The stdout should not include "$SECRET"
    End
  End

  Describe 'the login filter and _identity_login_parse (pure, through jq; issue 82 decision 4)'
    # parse <fixture>: runs the module's filter over a gh fixture with jq,
    # as gh's --jq does, then parses what it printed.
    parse() {
      _identity_login_parse "$(jq -r -- $IDENTITY_LOGIN_FILTER $FIXTURES/gh/auth-status-json-$1-2.106.1.txt)"
      print -r -- "$? $REPLY"
    }

    Parameters
      logged-in           '0 logged in as bacon'
      logged-out          '1 logged out'
      missing-key-scopes  '2 logged in as bacon without write:public_key, write:ssh_signing_key'
    End

    It "reads the $1 fixture as [$2]"
      When call parse $1
      The stdout should equal "$2"
    End
  End

  Describe '_identity_login_parse (pure)'
    It 'names the one scope that is missing'
      When call _identity_login_parse $'success\tkeyring\tbacon\tgist, write:public_key'
      The status should equal 2
      The variable REPLY should equal 'logged in as bacon without write:ssh_signing_key'
    End

    It 'treats a login with no scopes as missing both'
      When call _identity_login_parse $'success\tkeyring\tbacon\t'
      The status should equal 2
      The variable REPLY should equal 'logged in as bacon without write:public_key, write:ssh_signing_key'
    End

    Describe 'rejects anything else'
      Parameters
        $'success\tkeyring\tbacon'
        $'success\tkeyring\tbacon\trepo\n success\tkeyring\tother\trepo'
      End

      It "rejects [$1]"
        When call _identity_login_parse "$1"
        The status should equal 6
        The variable REPLY should start with 'gh auth status: '
      End
    End
  End

  Describe '_identity_noreply (pure)'
    It 'builds the address from the captured gh api user answer'
      When call _identity_noreply "$(<$FIXTURES/gh/api-user-id-login-2.106.1.txt)"
      The status should be success
      The variable REPLY should equal "$NOREPLY"
    End

    Describe 'rejects anything else'
      Parameters
        ''
        '12345'
        $'bacon\n12345'
        $'12345\nbacon\nextra'
        $'12345\nba con'
      End

      It "rejects [$1]"
        When call _identity_noreply "$1"
        The status should be failure
        The variable REPLY should equal ''
      End
    End
  End

  Describe '_identity_key_listed (pure)'
    PUB="$(<$FIXTURES/ssh-keygen/y-empty-passphrase-none-captured-26.6.2-10.3p1.txt)"

    It 'finds both types in the list with both'
      both() {
        local list="$(<$FIXTURES/gh/ssh-key-list-both-2.106.1.txt)"
        _identity_key_listed authentication $PUB $list && _identity_key_listed signing $PUB $list
      }
      When call both
      The status should be success
    End

    It 'finds no signing key in the list with authentication only'
      When call _identity_key_listed signing "$PUB" "$(<$FIXTURES/gh/ssh-key-list-authentication-only-2.106.1.txt)"
      The status should be failure
    End

    It 'finds nothing in the empty list'
      When call _identity_key_listed authentication "$PUB" ''
      The status should be failure
    End

    It 'ignores a line with fields missing'
      When call _identity_key_listed authentication "$PUB" $'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIN11RZgEq+PT6bjTXclXW2V7P87+uqqgammfk9mnmOm/\tauthentication'
      The status should be failure
    End
  End

  Describe '_identity_fingerprint (pure)'
    It 'reads the fingerprint from the captured ssh-keygen -l line'
      When call _identity_fingerprint "$(<$FIXTURES/ssh-keygen/l-ed25519-captured-26.6.2-10.3p1.txt)"
      The status should be success
      The variable REPLY should equal 'SHA256:/Add+oUhWzRbVYSyIyVXithXPAf6VB4AzEjNT2XSJGA'
    End

    It 'reads the fingerprint from the macOS 27 capture'
      When call _identity_fingerprint "$(<$FIXTURES/ssh-keygen/l-ed25519-captured-27.2.1-10.5p1.txt)"
      The status should be success
      The variable REPLY should equal 'SHA256:s8PIxppJ/TPg0BwLE4TsexZsnJj6tH9KAYLgQBb7eTM'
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

    It 'finds the key in the macOS 27 one-key list'
      When call _identity_agent_has 'SHA256:s8PIxppJ/TPg0BwLE4TsexZsnJj6tH9KAYLgQBb7eTM' "$(<$FIXTURES/ssh-add/l-one-key-captured-27.2.1-10.5p1.txt)"
      The status should be success
    End

    It 'finds nothing in the macOS 27 empty-agent answer'
      When call _identity_agent_has 'SHA256:s8PIxppJ/TPg0BwLE4TsexZsnJj6tH9KAYLgQBb7eTM' "$(<$FIXTURES/ssh-add/l-no-identities-captured-27.2.1-10.5p1.txt)"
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

    It 'looks gh up on PATH by default'
      default_gh() { /bin/zsh -f -c "unset DOTFILES_GH; source ${(q)SHELLSPEC_PROJECT_ROOT}/modules/identity.zsh; print -r -- \$DOTFILES_GH" }
      When call default_gh
      The stdout should equal 'gh'
    End

    It 'looks git up on PATH by default'
      default_git() { /bin/zsh -f -c "unset DOTFILES_GIT; source ${(q)SHELLSPEC_PROJECT_ROOT}/modules/identity.zsh; print -r -- \$DOTFILES_GIT" }
      When call default_git
      The stdout should equal 'git'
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
