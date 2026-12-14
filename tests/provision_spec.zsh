# Fixture tests for bin/provision (docs/architecture.md §3, §4; FR-13.1, FR-15.3, FR-16.1;
# ADR-0008; sprint 4, D4).
# The real script and the real lib/ are copied into a temporary checkout whose
# modules/ holds stubs, so stage order, stopping, the summary and the exit
# code are tested end to end without touching the machine.

Describe 'bin/provision'
  Include "$SHELLSPEC_PROJECT_ROOT/tests/support/sudo_stub.zsh"

  TREE="$SHELLSPEC_TMPBASE/checkout"

  # Each stub freezes the clock, reports the modes it sees, optionally logs
  # one line, appends labels for the logout notices, starts the sudo
  # keep-alive and records its PID, waits to be interrupted or reads an
  # unset parameter, and returns the status the test set. An exported
  # variable cannot hold an array, so STUB_<stage>_LOGOUT holds the labels
  # one per line.
  write_stub() {
    print -r -- "
_log_now() { REPLY=10:41:02 }
mod_$1_run() {
  emulate -L zsh
  log_start $1
  log NOTE '' \"check=\$CHECK_MODE upgrade=\$UPGRADE_MODE\"
  [[ -n \${STUB_${1}_LOG:-} ]] && log \$STUB_${1}_LOG item 'stub line'
  [[ -n \${STUB_${1}_LOGOUT:-} ]] && DEFAULTS_LOGOUT+=( \"\${(@f)STUB_${1}_LOGOUT}\" )
  if [[ -n \${STUB_${1}_KEEPALIVE:-} ]]; then
    sudo_keepalive_start
    print -r -- \$_SUDO_KEEPALIVE_PID > \$STUB_${1}_KEEPALIVE
  fi
  if [[ -n \${STUB_${1}_HANG:-} ]]; then
    zselect -t 3000
  fi
  if [[ -n \${STUB_${1}_CRASH:-} ]]; then
    setopt NO_UNSET
    : \$never_set
  fi
  log_finish
  return \${STUB_${1}_RC:-0}
}" > $TREE/modules/$1.zsh
  }

  setup() {
    rm -rf $TREE
    mkdir -p $TREE/bin $TREE/modules
    cp $SHELLSPEC_PROJECT_ROOT/bin/provision $TREE/bin/provision
    cp -R $SHELLSPEC_PROJECT_ROOT/lib $TREE/lib
    write_stub preflight
    write_stub inputs
    write_stub security
    write_stub brew
    write_stub runtimes
    write_stub dotfiles
    write_stub identity
    write_stub defaults
    write_sudo_stub $TREE/sudo-stub
    : > $TREE/sudo-stub/ticket
    unset NO_COLOR CHECK_MODE UPGRADE_MODE
    unset STUB_preflight_LOG STUB_preflight_RC STUB_preflight_CRASH
    unset STUB_preflight_KEEPALIVE STUB_preflight_HANG STUB_preflight_LOGOUT
    unset STUB_inputs_LOG STUB_inputs_RC STUB_inputs_CRASH
    unset STUB_inputs_KEEPALIVE STUB_inputs_HANG STUB_inputs_LOGOUT
    unset STUB_security_LOG STUB_security_RC STUB_security_CRASH
    unset STUB_security_KEEPALIVE STUB_security_HANG STUB_security_LOGOUT
    unset STUB_brew_LOG STUB_brew_RC STUB_brew_CRASH
    unset STUB_brew_KEEPALIVE STUB_brew_HANG STUB_brew_LOGOUT
    unset STUB_runtimes_LOG STUB_runtimes_RC STUB_runtimes_CRASH
    unset STUB_runtimes_KEEPALIVE STUB_runtimes_HANG STUB_runtimes_LOGOUT
    unset STUB_dotfiles_LOG STUB_dotfiles_RC STUB_dotfiles_CRASH
    unset STUB_dotfiles_KEEPALIVE STUB_dotfiles_HANG STUB_dotfiles_LOGOUT
    unset STUB_identity_LOG STUB_identity_RC STUB_identity_CRASH
    unset STUB_identity_KEEPALIVE STUB_identity_HANG STUB_identity_LOGOUT
    unset STUB_defaults_LOG STUB_defaults_RC STUB_defaults_CRASH
    unset STUB_defaults_KEEPALIVE STUB_defaults_HANG STUB_defaults_LOGOUT
    export DOTFILES_SUDO=$TREE/sudo-stub/sudo DOTFILES_SUDO_REFRESH=1
  }
  BeforeEach 'setup'

  provision() { $TREE/bin/provision "$@" }

  Describe 'options'
    It '--help prints usage and exits 0 without running a stage'
      When run provision --help
      The status should equal 0
      The line 1 of stdout should equal 'usage: bin/provision [--check] [--upgrade] [--help]'
      The stdout should include 'Affects runtimes only'
      The stdout should not include '[preflight]'
    End

    It 'an unknown option prints one FAIL and usage on stderr, and exits 64'
      When run provision --nope
      The status should equal 64
      The stdout should equal ''
      The line 1 of stderr should end with 'FAIL     [provision]                  --nope: unknown option — see the usage below'
      The line 2 of stderr should equal 'usage: bin/provision [--check] [--upgrade] [--help]'
    End

    It 'a bare word is a usage error too'
      When run provision check
      The status should equal 64
      The stderr should include 'check: unknown option'
    End

    It 'no option: check and upgrade modes are off in every stage'
      When run provision
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  NOTE     [preflight]                  check=0 upgrade=0'
      The line 5 of stdout should equal '10:41:02  NOTE     [inputs]                     check=0 upgrade=0'
      The line 8 of stdout should equal '10:41:02  NOTE     [security]                   check=0 upgrade=0'
      The line 11 of stdout should equal '10:41:02  NOTE     [brew]                       check=0 upgrade=0'
      The line 14 of stdout should equal '10:41:02  NOTE     [runtimes]                   check=0 upgrade=0'
      The line 17 of stdout should equal '10:41:02  NOTE     [dotfiles]                   check=0 upgrade=0'
      The line 20 of stdout should equal '10:41:02  NOTE     [identity]                   check=0 upgrade=0'
      The line 23 of stdout should equal '10:41:02  NOTE     [defaults]                   check=0 upgrade=0'
    End

    It '--check and --upgrade reach every stage (FR-16.1, CR-11)'
      When run provision --check --upgrade
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  NOTE     [preflight]                  check=1 upgrade=1'
      The line 5 of stdout should equal '10:41:02  NOTE     [inputs]                     check=1 upgrade=1'
      The line 8 of stdout should equal '10:41:02  NOTE     [security]                   check=1 upgrade=1'
      The line 11 of stdout should equal '10:41:02  NOTE     [brew]                       check=1 upgrade=1'
      The line 14 of stdout should equal '10:41:02  NOTE     [runtimes]                   check=1 upgrade=1'
      The line 17 of stdout should equal '10:41:02  NOTE     [dotfiles]                   check=1 upgrade=1'
      The line 20 of stdout should equal '10:41:02  NOTE     [identity]                   check=1 upgrade=1'
      The line 23 of stdout should equal '10:41:02  NOTE     [defaults]                   check=1 upgrade=1'
    End
  End

  Describe 'stages and summary'
    # HOME is moved off the temporary folder in the exit-0 examples, so the
    # pointer shows the checkout's full path wherever that folder is.
    It 'runs stages in array order, totals the counts, and ends with the Brewfile pointer (FR-15.3, FR-13.1)'
      export STUB_preflight_LOG=OK STUB_defaults_LOG=CHANGED HOME=$TREE/home
      When run provision
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ▶        [preflight]                  start'
      The line 5 of stdout should equal '10:41:02  ▶        [inputs]                     start'
      The line 8 of stdout should equal '10:41:02  ▶        [security]                   start'
      The line 11 of stdout should equal '10:41:02  ▶        [brew]                       start'
      The line 14 of stdout should equal '10:41:02  ▶        [runtimes]                   start'
      The line 17 of stdout should equal '10:41:02  ▶        [dotfiles]                   start'
      The line 20 of stdout should equal '10:41:02  ▶        [identity]                   start'
      The line 23 of stdout should equal '10:41:02  ▶        [defaults]                   start'
      The line 27 of stdout should equal '10:41:02  NOTE     [summary]                    run: 1 changed · 1 ok · 0 failed'
      The line 28 of stdout should equal "10:41:02  NOTE     [summary]                    Per-package setup notes: see comments in ${TREE:A}/Brewfile"
      The lines of stdout should equal 28
      The stderr should equal ''
    End

    It 'check mode: the would-change count, then the Brewfile pointer (FR-16.1, D4)'
      export STUB_preflight_LOG=OK STUB_defaults_LOG=DIFF HOME=$TREE/home
      When run provision --check
      The status should equal 0
      The line 27 of stdout should equal '10:41:02  NOTE     [summary]                    check: 1 would change · 1 ok · 0 failed'
      The line 28 of stdout should equal "10:41:02  NOTE     [summary]                    Per-package setup notes: see comments in ${TREE:A}/Brewfile"
      The lines of stdout should equal 28
    End

    It 'a security FAIL stops the run before defaults; exit 1'
      export STUB_security_LOG=FAIL STUB_security_RC=1
      When run provision
      The status should equal 1
      The stdout should not include '[defaults]'
      The stdout should include 'stopped at security'
      The stderr should equal '10:41:02  FAIL     [security]                   item: stub line'
    End

    It 'a brew FAIL stops the run before defaults; exit 1'
      export STUB_brew_LOG=FAIL STUB_brew_RC=1
      When run provision
      The status should equal 1
      The stdout should not include '[defaults]'
      The stdout should include 'stopped at brew'
      The stderr should equal '10:41:02  FAIL     [brew]                       item: stub line'
    End

    It 'a stage returning 1 stops the run; the summary still prints; exit 1'
      export STUB_preflight_LOG=FAIL STUB_preflight_RC=1
      When run provision
      The status should equal 1
      The stdout should not include '[defaults]'
      The line 4 of stdout should equal '10:41:02  NOTE     [summary]                    run: 0 changed · 0 ok · 1 failed'
      The line 5 of stdout should equal '10:41:02  NOTE     [summary]                    stopped at preflight — fix what it reported, then re-run'
      The lines of stdout should equal 5
      The stderr should equal '10:41:02  FAIL     [preflight]                  item: stub line'
    End

    It 'a stage returning 2 stops the run; the summary still prints; exit 2'
      export STUB_preflight_RC=2
      When run provision
      The status should equal 2
      The stdout should not include '[defaults]'
      The line 4 of stdout should equal '10:41:02  NOTE     [summary]                    run: 0 changed · 0 ok · 0 failed'
      The line 5 of stdout should equal '10:41:02  NOTE     [summary]                    stopped at preflight — fix what it reported, then re-run'
      The lines of stdout should equal 5
      The stderr should equal ''
    End

    It 'a FAIL in a stage that returns 0 does not stop the run, but exits 1 (FR-15.1)'
      export STUB_preflight_LOG=FAIL
      When run provision
      The status should equal 1
      The stdout should include '[defaults]'
      The stdout should include 'run: 0 changed · 0 ok · 1 failed'
      The stdout should not include 'stopped at'
      The stderr should include 'FAIL     [preflight]'
    End
  End

  # The pointer belongs to a clean run only: after exit 1 or 2 there is
  # something to fix first, and the count line or the "stopped at" line
  # stays last. Check mode follows the same rule.
  Describe 'no Brewfile pointer unless the run exits 0 (FR-13.1, D4)'
    run_in() { if [[ $1 == check ]]; then provision --check; else provision; fi }

    Parameters
      normal  FAIL  0  1  'ok · 1 failed'
      check   FAIL  0  1  'ok · 1 failed'
      normal  FAIL  1  1  'fix what it reported, then re-run'
      check   FAIL  1  1  'fix what it reported, then re-run'
      normal  ''    2  2  'fix what it reported, then re-run'
      check   ''    2  2  'fix what it reported, then re-run'
    End

    It "$1 mode, preflight ${2:+logs $2 and }returns $3: exit $4, no pointer"
      [[ -n $2 ]] && export STUB_preflight_LOG=$2
      export STUB_preflight_RC=$3
      When run run_in $1
      The status should equal $4
      The stdout should not include 'Per-package setup notes'
      The stdout should end with "$5"
      # FAIL lines go to stderr; a stage returning 2 here logs none.
      if [[ -n $2 ]]; then
        The stderr should equal '10:41:02  FAIL     [preflight]                  item: stub line'
      else
        The stderr should equal ''
      fi
    End

    It 'a zsh error inside a stage: exit 1, no pointer'
      export STUB_preflight_CRASH=1
      When run provision
      The status should equal 1
      The stdout should not include 'Per-package setup notes'
      The stdout should end with 'run: 0 changed · 0 ok · 1 failed'
      The stderr should include 'stopped by the zsh error above'
    End
  End

  Describe 'the Brewfile pointer path (FR-13.1)'
    It 'shows the checkout under HOME as ~, like the §8.5 example'
      export HOME=${TREE:A:h}
      When run provision
      The status should equal 0
      The line 26 of stdout should equal '10:41:02  NOTE     [summary]                    Per-package setup notes: see comments in ~/checkout/Brewfile'
      The lines of stdout should equal 26
    End
  End

  # The defaults stub records two labels, as the defaults stage would for
  # two [logout] intents that changed. Each stage prints three lines, so
  # the totals line is line 25 when no stub logs an item.
  NOTICE='needs logout — log out and back in to finish applying it'

  Describe 'logout notices in the summary (FR-10.3, FR-15.3, ADR-0014)'
    It 'one NOTE per label, in order, after the totals and before the Brewfile pointer'
      export STUB_defaults_LOGOUT=$'three-finger drag\nlist view default' HOME=$TREE/home
      When run provision
      The status should equal 0
      The line 25 of stdout should equal '10:41:02  NOTE     [summary]                    run: 0 changed · 0 ok · 0 failed'
      The line 26 of stdout should equal "10:41:02  NOTE     [summary]                    three-finger drag: $NOTICE"
      The line 27 of stdout should equal "10:41:02  NOTE     [summary]                    list view default: $NOTICE"
      The line 28 of stdout should equal "10:41:02  NOTE     [summary]                    Per-package setup notes: see comments in ${TREE:A}/Brewfile"
      The lines of stdout should equal 28
      The stderr should equal ''
    End

    It 'a NOTE has no counter: the totals are unchanged'
      export STUB_defaults_LOGOUT='list view default'
      When run provision
      The status should equal 0
      The line 25 of stdout should equal '10:41:02  NOTE     [summary]                    run: 0 changed · 0 ok · 0 failed'
    End

    It 'a later FAIL in a stage that returns 0: the notice still prints, and the run ends on it (exit 1)'
      export STUB_defaults_LOGOUT='list view default' STUB_defaults_LOG=FAIL
      When run provision
      The status should equal 1
      The line 25 of stdout should equal '10:41:02  NOTE     [summary]                    run: 0 changed · 0 ok · 1 failed'
      The line 26 of stdout should equal "10:41:02  NOTE     [summary]                    list view default: $NOTICE"
      The lines of stdout should equal 26
      The stdout should not include 'Per-package setup notes'
      The stderr should equal '10:41:02  FAIL     [defaults]                   item: stub line'
    End

    Describe 'a stop: the notice comes before the "stopped at" line'
      Parameters
        1  FAIL  'run: 0 changed · 0 ok · 1 failed'
        2  ''    'run: 0 changed · 0 ok · 0 failed'
      End

      It "the stage returns $1: exit $1"
        export STUB_defaults_LOGOUT='list view default' STUB_defaults_RC=$1
        [[ -n $2 ]] && export STUB_defaults_LOG=$2
        When run provision
        The status should equal $1
        The line 25 of stdout should equal "10:41:02  NOTE     [summary]                    $3"
        The line 26 of stdout should equal "10:41:02  NOTE     [summary]                    list view default: $NOTICE"
        The line 27 of stdout should equal '10:41:02  NOTE     [summary]                    stopped at defaults — fix what it reported, then re-run'
        The lines of stdout should equal 27
        if [[ -n $2 ]]; then
          The stderr should equal '10:41:02  FAIL     [defaults]                   item: stub line'
        else
          The stderr should equal ''
        fi
      End
    End

    It 'a zsh error after the label was recorded: the notice still prints (exit 1)'
      export STUB_defaults_LOGOUT='list view default' STUB_defaults_CRASH=1
      When run provision
      The status should equal 1
      The stdout should end with "10:41:02  NOTE     [summary]                    list view default: $NOTICE"
      The stdout should include 'run: 0 changed · 0 ok · 1 failed'
      The stderr should include 'stopped by the zsh error above'
    End

    It 'a stage that stops the run before defaults: no notice, and the array was readable'
      export STUB_preflight_RC=2 STUB_defaults_LOGOUT='list view default'
      When run provision
      The status should equal 2
      The stdout should not include 'needs logout'
    End
  End

  Describe 'failures that would otherwise be silent'
    It 'a stage returning 1 without a FAIL line gets one from the runner'
      export STUB_preflight_RC=1
      When run provision
      The status should equal 1
      The stderr should equal '10:41:02  FAIL     [provision]                  preflight: mod_preflight_run returned 1 without a FAIL line — this is a bug in modules/preflight.zsh'
      The stdout should include 'run: 0 changed · 0 ok · 1 failed'
    End

    It 'a stage returning anything but 0, 1 or 2 is a FAIL and exits 1'
      export STUB_preflight_RC=7
      When run provision
      The status should equal 1
      The stderr should include 'mod_preflight_run returned 7, but a module returns 0, 1 or 2'
      The stdout should include 'stopped at preflight'
    End

    It 'a missing module fails before any stage runs'
      rm $TREE/modules/defaults.zsh
      When run provision
      The status should equal 1
      The stdout should not include '▶'
      The stderr should include 'defaults: modules/defaults.zsh is missing'
      The stdout should include 'run: 0 changed · 0 ok · 1 failed'
    End

    It 'a missing module: one FAIL, the summary, exit 1, no pointer (FR-15.1)'
      rm $TREE/modules/defaults.zsh
      export HOME=$TREE/home
      When run provision
      The status should equal 1
      The stdout should not include '▶'
      The stderr should equal '10:41:02  FAIL     [provision]                  defaults: modules/defaults.zsh is missing — restore it (git status shows what changed), then re-run'
      The stdout should end with 'run: 0 changed · 0 ok · 1 failed'
      The stdout should not include 'Per-package setup notes'
    End

    # Root may read a file without read permission, so this example only
    # means something when the suite runs as another user.
    is_root() { (( EUID == 0 )) }

    It 'an unreadable module: one FAIL naming its permissions, the summary, exit 1, no pointer (FR-15.1, D4)'
      Skip if 'root can read any file' is_root
      chmod a-r $TREE/modules/defaults.zsh
      export HOME=$TREE/home
      When run provision
      The status should equal 1
      The stdout should not include '▶'
      The stderr should equal '10:41:02  FAIL     [provision]                  defaults: modules/defaults.zsh cannot be read — check its permissions with ls -l modules/defaults.zsh, then re-run'
      The stdout should end with 'run: 0 changed · 0 ok · 1 failed'
      The stdout should not include 'Per-package setup notes'
    End

    It 'a module without its run function fails before any stage runs'
      print -r -- '_log_now() { REPLY=10:41:02 }' > $TREE/modules/defaults.zsh
      When run provision
      The status should equal 1
      The stdout should not include '▶'
      The stderr should include 'does not define mod_defaults_run'
    End

    It 'a zsh error inside a stage still ends with a FAIL, the summary and exit 1'
      export STUB_preflight_CRASH=1
      When run provision
      The status should equal 1
      The stderr should include 'never_set: parameter not set'
      The stderr should include 'FAIL     [provision]                  provision: stopped by the zsh error above'
      The stdout should include 'run: 0 changed · 0 ok · 1 failed'
      The stdout should not include '[defaults]'
    End
  End

  Describe 'the sudo keep-alive ends with the run (ADR-0008)'
    loop_pid() { print -r -- "$(<$TREE/loop.pid)" }

    Describe 'whatever the exit code'
      Parameters
        0  ''     ''
        2  ''     ''
        1  ''     'mod_defaults_run returned 1 without a FAIL line'
        1  crash  'stopped by the zsh error above'
      End

      It "exit $1${2:+ after a zsh error}: no keep-alive process remains"
        export STUB_preflight_KEEPALIVE=$TREE/loop.pid STUB_defaults_RC=$1
        [[ -n $2 ]] && export STUB_defaults_CRASH=1
        When run provision
        The status should equal $1
        The stdout should include '[summary]'
        The value "$(loop_state $(loop_pid))" should equal gone
        if [[ -z $3 ]]; then
          The stderr should equal ''
        else
          The stderr should include "$3"
        fi
      End
    End

    # Ctrl-C reaches every process attached to the terminal, so the run is
    # started in a pseudo-terminal (zsh/zpty) and sent a real Ctrl-C there.
    # The wrapper shell survives it, to report the exit code.
    interrupted() {
      emulate -L zsh; setopt EXTENDED_GLOB
      zmodload zsh/zpty zsh/zselect
      local out='' chunk pidfile=$TREE/loop.pid
      local -i i
      export STUB_preflight_KEEPALIVE=$pidfile STUB_defaults_HANG=1
      zpty provpty "/bin/zsh -f -c 'TRAPINT() { return 0 }; ${(q)TREE}/bin/provision; print -r -- rc=\$?'"
      # Wait for the loop to start, at most 5 s.
      for (( i = 0; i < 50; i++ )); do
        [[ -s $pidfile ]] && break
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

    It 'Ctrl-C: exit 130, and no keep-alive process remains'
      When call interrupted
      The line 1 of stdout should equal 'before=running'
      The line 2 of stdout should equal 'rc=130'
      The line 3 of stdout should equal 'after=gone'
    End
  End

  Describe 'conventions'
    It 'uses the -f shebang (DEC-18)'
      The line 1 of contents of file "$SHELLSPEC_PROJECT_ROOT/bin/provision" should equal '#!/bin/zsh -f'
    End

    It 'runs the checkout it lives in, whatever DOTFILES_DIR says (CR-6)'
      export DOTFILES_DIR=/nonexistent
      When run provision --help
      The status should equal 0
      The stdout should include "declared in ${TREE:A}."
    End

    # brew resets the sudo ticket, so a stage that needs root after it would
    # ask for the password again. A stage needs root when its module calls
    # $DOTFILES_SUDO or sudo_acquire. The stage list is read from
    # bin/provision as text, so no run is needed.
    stages_and_root() {
      emulate -L zsh; setopt EXTENDED_GLOB
      local root=$SHELLSPEC_PROJECT_ROOT stage module
      local text=$(<$root/bin/provision)
      local -a stages before after
      local -i brew_seen=0
      # idiom: (#b) turns on backreferences, so the text between the
      # array's parentheses lands in $match[1]. [^\)]# is any run of
      # characters other than a closing parenthesis.
      [[ $text == (#b)*'PROVISION_STAGES=('([^\)]#)')'* ]] || return 1
      # idiom: ${=name} splits the value into words, here at spaces and
      # newlines.
      stages=( ${=match[1]} )
      for stage in $stages; do
        [[ $stage == brew ]] && brew_seen=1
        module=$(<$root/modules/$stage.zsh)
        # The quotes make $DOTFILES_SUDO literal text in the pattern.
        if [[ $module == *('$DOTFILES_SUDO'|sudo_acquire)* ]]; then
          if (( brew_seen )); then after+=( $stage ); else before+=( $stage ); fi
        fi
      done
      print -r -- "brew in stages: $brew_seen"
      print -r -- "needs root, at or after brew: [${after}]"
      (( $#before )) && print -r -- 'needs root, before brew: found'
    }

    It 'every stage that needs root runs before brew (ADR-0008, architecture §4)'
      When call stages_and_root
      The line 1 of stdout should equal 'brew in stages: 1'
      The line 2 of stdout should equal 'needs root, at or after brew: []'
      The line 3 of stdout should equal 'needs root, before brew: found'
    End
  End
End
