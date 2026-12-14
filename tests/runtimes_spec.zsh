# Fixture tests for modules/runtimes.zsh (FR-7.1 to FR-7.3, FR-12.2, FR-14.1,
# FR-15.1, FR-15.4, FR-15.7, FR-16.1, NFR-4, CR-11, CR-18, CR-28, ADR-0011;
# issue 56 decisions 2 and 3; issue 57 decision 2).
# The real lib/log.zsh and lib/converge.zsh are loaded, so lines and counters
# are tested end to end. The clock and mise are stand-ins. Fixture origins
# are listed in tests/fixtures/README.md.

Describe 'modules/runtimes.zsh'
  Include "$SHELLSPEC_PROJECT_ROOT/lib/log.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/lib/converge.zsh"
  Include "$SHELLSPEC_PROJECT_ROOT/modules/runtimes.zsh"

  FIXTURES="$SHELLSPEC_PROJECT_ROOT/tests/fixtures/mise"
  WORK="$SHELLSPEC_TMPBASE/runtimes"
  MISE="$WORK/bin/mise"
  CONFIG="$WORK/checkout/home/.config/mise/config.toml"

  _log_now() { REPLY=10:41:02 }

  # The stand-in for mise. It records every call in mise-calls, with the
  # folder it ran in and the four mise variables it was given. It reads the
  # [tools] table of the file MISE_GLOBAL_CONFIG_FILE names, as mise does,
  # and compares each tool@version with the list in `installed`.
  # `install --dry-run-code` reports on stderr in mise 2026.12.5's wording
  # and exits 1 when anything is missing; if the file `report` exists, it
  # prints that instead and exits with report-rc. `install` prints one
  # progress line per missing version and adds them to `installed`; it fails
  # if `install-fails` exists and succeeds without effect if `install-noop`
  # exists.
  # `upgrade --dry-run-code` prints on stdout, in mise 2026.12.5's wording,
  # one line per missing version and per newer release listed in
  # `outdated`, and exits 1 when there is one. Otherwise it exits 0; if the
  # file `out-of-range` exists, it first prints mise's note on stderr about
  # a newer release outside the declared range. `upgrade --no-prune` prints
  # one progress line per release in `outdated` and empties it; it fails if
  # `upgrade-fails` exists and succeeds without effect if `upgrade-noop`
  # exists. Any other command, such as upgrade --bump, exits 64. The
  # upgrade wording was recorded from mise 2026.12.5 linux-x64 in the
  # issue 57 session. It uses builtins only, so it runs when PATH is empty.
  write_mise_stub() {
    cat > $MISE <<'STUB'
#!/bin/zsh -f
work=${0:A:h:h}
print -r -- "$* | pwd=$PWD config=${MISE_GLOBAL_CONFIG_FILE-unset} yes=${MISE_YES-unset} prune=${MISE_UPGRADE_AUTO_PRUNE-unset} color=${MISE_COLOR-unset}" >> $work/mise-calls
missing() {
  local line tool v
  local -i in_tools=0
  local -a declared have
  have=( ${(f)"$(<$work/installed)"} )
  if [[ -f ${MISE_GLOBAL_CONFIG_FILE-} ]]; then
    for line in "${(@f)$(<$MISE_GLOBAL_CONFIG_FILE)}"; do
      case $line in
        ('['*)
          in_tools=0
          [[ $line == '[tools]' ]] && in_tools=1
          ;;
        (*' = ['*)
          (( in_tools )) || continue
          tool=${line%% =*}
          for v in ${(s:,:)${${line#*\[}%%\]*}}; do
            v=${${v//\"/}// /}
            declared+=( $tool@$v )
          done
          ;;
      esac
    done
  fi
  reply=( ${declared:|have} )
}
case "$*" in
  ('install --dry-run-code')
    if [[ -e $work/report ]]; then
      print -u2 -r -- "$(<$work/report)"
      exit $(<$work/report-rc)
    fi
    missing
    if (( $#reply )); then
      for v in $reply; do print -u2 -r -- "mise $v ⇢ would install"; done
      exit 1
    fi
    print -u2 -r -- 'mise all tools are installed'
    ;;
  (install)
    missing
    for v in $reply; do print -r -- "mise $v ✓ installed"; done
    if [[ -e $work/install-fails ]]; then
      print -u2 -r -- 'mise ERROR Failed to install node@24: download failed'
      exit 1
    fi
    [[ -e $work/install-noop ]] || print -rl -- $reply >> $work/installed
    ;;
  ('upgrade --dry-run-code')
    missing
    reply+=( ${(f)"$(<$work/outdated)"} )
    if (( $#reply )); then
      for v in $reply; do print -r -- "Would install $v"; done
      exit 1
    fi
    if [[ -e $work/out-of-range ]]; then
      print -u2 -r -- 'mise Newer versions are available but do not match the configured version ranges:'
      print -u2 -r -- "  node 24.23.1 → 26.14.0 ($MISE_GLOBAL_CONFIG_FILE)"
      print -u2 -r -- 'Run `mise outdated --bump` to view all, or `mise upgrade --bump` to update the configuration and upgrade.'
    fi
    ;;
  ('upgrade --no-prune')
    for v in ${(f)"$(<$work/outdated)"}; do print -r -- "mise $v ✓ installed"; done
    if [[ -e $work/upgrade-fails ]]; then
      print -u2 -r -- 'mise ERROR Failed to install node@24.23.1: download failed'
      exit 1
    fi
    [[ -e $work/upgrade-noop ]] || : > $work/outdated
    ;;
  (*)
    exit 64
    ;;
esac
STUB
    chmod +x $MISE
  }

  # reports <fixture> <exit status>: what the next dry runs print.
  reports() {
    print -r -- "$(<$FIXTURES/install-dry-run-code-$1.txt)" > $WORK/report
    print -r -- $2 > $WORK/report-rc
  }

  mise_calls() { print -r -- "$(<$WORK/mise-calls)" }

  counts() {
    print -r -- "ok=${LOG_COUNTS[runtimes:ok]:-0} changed=${LOG_COUNTS[runtimes:changed]:-0}" \
      "would_change=${LOG_COUNTS[runtimes:would_change]:-0} failed=${LOG_COUNTS[runtimes:failed]:-0}"
  }

  REMEDY='fix the cause mise reports above, then re-run'
  DRY="install --dry-run-code"
  ENV_OFF="pwd=/ config=$CONFIG yes=1 prune=false color=false"
  MISSING_BOTH='mise node@24 ⇢ would install; mise node@22 ⇢ would install'

  # Defaults describe a config that declares two versions, neither
  # installed, and output that is not a terminal, so color is off.
  setup() {
    unset NO_COLOR CHECK_MODE MISE_COLOR MISE_GLOBAL_CONFIG_FILE MISE_YES
    unset MISE_UPGRADE_AUTO_PRUNE UPGRADE_MODE
    LOG_MODULE=provision; LOG_COUNTS=()
    rm -rf $WORK
    mkdir -p $WORK/bin ${CONFIG:h}
    write_mise_stub
    print -rl -- '[tools]' 'node = ["24", "22"]' > $CONFIG
    : > $WORK/installed
    : > $WORK/outdated
    DOTFILES_DIR=$WORK/checkout
    DOTFILES_MISE=$MISE
  }
  BeforeEach 'setup'

  installed() { print -rl -- node@24 node@22 > $WORK/installed }

  # A newer release inside the range of node@24.
  outdated() { print -r -- node@24.23.1 > $WORK/outdated }

  Describe 'every declared version installed'
    BeforeEach 'installed'

    It 'one OK line; mise install never runs (FR-14.1)'
      When call mod_runtimes_run
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ▶        [runtimes]                   start'
      The line 2 of stdout should equal '10:41:02  OK       [runtimes]                   Runtimes: already installed — skipping'
      The line 3 of stdout should equal '10:41:02  ■        [runtimes]                   finish — 0 changed · 1 ok · 0 failed'
      The lines of stdout should equal 3
      The stderr should equal ''
      The value "$(mise_calls)" should equal "$DRY | $ENV_OFF"
    End

    It 'check mode: the same OK line'
      CHECK_MODE=1
      When call mod_runtimes_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  OK       [runtimes]                   Runtimes: already installed — skipping'
    End

    It "mise's captured report of nothing missing: OK"
      reports installed-captured-2026.12.5 0
      When call mod_runtimes_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  OK       [runtimes]                   Runtimes: already installed — skipping'
    End
  End

  Describe 'versions missing'
    It "mise's output passes through, then one CHANGED after the read-back (FR-15.4, CR-28, CR-18)"
      When call mod_runtimes_run
      The status should equal 0
      The line 1 of stdout should equal '10:41:02  ▶        [runtimes]                   start'
      The line 2 of stdout should equal 'mise node@24 ✓ installed'
      The line 3 of stdout should equal 'mise node@22 ✓ installed'
      The line 4 of stdout should equal '10:41:02  CHANGED  [runtimes]                   Runtimes: applied — verified'
      The line 5 of stdout should equal '10:41:02  ■        [runtimes]                   finish — 1 changed · 0 ok · 0 failed'
      The lines of stdout should equal 5
      The stderr should equal ''
    End

    It 'checks, installs once, reads back; every call from / with the repo config, MISE_YES and pruning off (D1, D2)'
      When call mod_runtimes_run
      The stdout should include 'applied — verified'
      The value "$(mise_calls)" should equal "$DRY | $ENV_OFF
install | $ENV_OFF
$DRY | $ENV_OFF"
    End

    It 'a second consecutive run changes nothing (M3)'
      run_twice() { mod_runtimes_run > /dev/null; mod_runtimes_run }
      When call run_twice
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  OK       [runtimes]                   Runtimes: already installed — skipping'
      The value "$(counts)" should equal 'ok=1 changed=0 would_change=0 failed=0'
    End

    It 'a version added to the config is installed on the next run, with no code change (NFR-4)'
      add_version() {
        installed
        print -r -- 'python = ["3.14"]' >> $CONFIG
        mod_runtimes_run
        mod_runtimes_run
      }
      When call add_version
      The status should equal 0
      The line 2 of stdout should equal 'mise python@3.14 ✓ installed'
      The line 3 of stdout should equal '10:41:02  CHANGED  [runtimes]                   Runtimes: applied — verified'
      The line 6 of stdout should equal '10:41:02  OK       [runtimes]                   Runtimes: already installed — skipping'
    End

    It 'check mode: one DIFF quoting mise; mise install never runs (FR-16.1)'
      CHECK_MODE=1
      When call mod_runtimes_run
      The status should equal 0
      The line 2 of stdout should equal "10:41:02  DIFF     [runtimes]                   Runtimes: $MISSING_BOTH — would change"
      The line 3 of stdout should equal '10:41:02  ■        [runtimes]                   finish — 0 changed · 0 ok · 0 failed'
      The stderr should equal ''
      The value "$(mise_calls)" should equal "$DRY | $ENV_OFF"
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=1 failed=0'
    End

    It "check mode, mise's captured report of five missing versions: one DIFF quoting it"
      CHECK_MODE=1
      reports missing-captured-2026.12.5 1
      When call mod_runtimes_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  DIFF     [runtimes]                   Runtimes: mise node@26.14.0  ⇢ would install; mise python@3.12.16 ⇢ would install; mise node@22.23.5  ⇢ would install; mise node@24.23.0  ⇢ would install; mise python@3.14.10 ⇢ would install — would change'
    End
  End

  Describe 'failures (FR-15.1)'
    It "mise install fails: its error passes through, then one FAIL pointing at it; the stage returns 1"
      : > $WORK/install-fails
      When call mod_runtimes_run
      The status should equal 1
      The line 1 of stderr should equal 'mise ERROR Failed to install node@24: download failed'
      The line 2 of stderr should equal "10:41:02  FAIL     [runtimes]                   Runtimes: _runtimes_apply exited 1, see its output above — $REMEDY"
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
      The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=1'
    End

    It 'mise install succeeds without effect: FAIL from the read-back, never CHANGED (CR-18)'
      : > $WORK/install-noop
      When call mod_runtimes_run
      The status should equal 1
      The stdout should not include 'CHANGED'
      The stderr should equal "10:41:02  FAIL     [runtimes]                   Runtimes: expected installed, found $MISSING_BOTH — $REMEDY"
    End

    It "a broken config, check mode: one DIFF quoting mise's captured error (decision 2)"
      CHECK_MODE=1
      reports broken-config-captured-2026.12.5 1
      When call mod_runtimes_run
      The status should equal 0
      The line 2 of stdout should start with '10:41:02  DIFF     [runtimes]                   Runtimes: mise WARN  Error loading settings file /tmp/broken.toml'
      The line 2 of stdout should end with 'mise ERROR Run with --verbose or MISE_VERBOSE=1 for more information — would change'
    End

    Describe 'the repo config missing (decision 3)'
      Parameters
        0
        1
      End

      It "check mode $1: one FAIL before mise runs; the stage returns 1"
        CHECK_MODE=$1
        rm $CONFIG
        When call mod_runtimes_run
        The status should equal 1
        The stderr should equal '10:41:02  FAIL     [runtimes]                   Runtimes: home/.config/mise/config.toml is missing — restore it (git status shows what changed), then re-run'
        The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
        The path "$WORK/mise-calls" should not be exist
      End
    End
  End

  Describe 'upgrades (FR-12.2, CR-11, ADR-0011)'
    UDRY='upgrade --dry-run-code'
    UPGRADE='upgrade --no-prune'

    Describe 'without --upgrade'
      BeforeEach 'installed' 'outdated'

      It 'a newer release in range: OK; mise upgrade never runs (FR-12.2)'
        When call mod_runtimes_run
        The status should equal 0
        The line 2 of stdout should equal '10:41:02  OK       [runtimes]                   Runtimes: already installed — skipping'
        The value "$(mise_calls)" should equal "$DRY | $ENV_OFF"
      End

      It 'an UPGRADE_MODE other than 1 is not --upgrade'
        UPGRADE_MODE=yes
        When call mod_runtimes_run
        The line 2 of stdout should equal '10:41:02  OK       [runtimes]                   Runtimes: already installed — skipping'
        The value "$(mise_calls)" should equal "$DRY | $ENV_OFF"
      End
    End

    Describe 'with --upgrade'
      BeforeEach 'UPGRADE_MODE=1'

      It 'up to date: one OK; nothing is installed or upgraded'
        installed
        When call mod_runtimes_run
        The status should equal 0
        The line 2 of stdout should equal '10:41:02  OK       [runtimes]                   Runtimes: already installed and up to date — skipping'
        The lines of stdout should equal 3
        The stderr should equal ''
        The value "$(mise_calls)" should equal "$DRY | $ENV_OFF
$UDRY | $ENV_OFF"
      End

      It "a newer release outside the declared range: OK, and mise's note stays captured (FR-12.2)"
        installed
        : > $WORK/out-of-range
        When call mod_runtimes_run
        The status should equal 0
        The line 2 of stdout should equal '10:41:02  OK       [runtimes]                   Runtimes: already installed and up to date — skipping'
        The stderr should equal ''
      End

      It "outdated: mise's output passes through, then one CHANGED after the read-back (CR-28, CR-18)"
        installed; outdated
        When call mod_runtimes_run
        The status should equal 0
        The line 1 of stdout should equal '10:41:02  ▶        [runtimes]                   start'
        The line 2 of stdout should equal 'mise node@24.23.1 ✓ installed'
        The line 3 of stdout should equal '10:41:02  CHANGED  [runtimes]                   Runtimes: applied — verified'
        The line 4 of stdout should equal '10:41:02  ■        [runtimes]                   finish — 1 changed · 0 ok · 0 failed'
        The lines of stdout should equal 4
        The stderr should equal ''
      End

      It 'outdated: install, then upgrade with --no-prune and never --bump; every call with pruning off (ADR-0011)'
        installed; outdated
        When call mod_runtimes_run
        The stdout should include 'applied — verified'
        The value "$(mise_calls)" should equal "$DRY | $ENV_OFF
$UDRY | $ENV_OFF
install | $ENV_OFF
$UPGRADE | $ENV_OFF
$DRY | $ENV_OFF
$UDRY | $ENV_OFF"
      End

      It 'missing and outdated: installs, upgrades, one CHANGED'
        outdated
        When call mod_runtimes_run
        The status should equal 0
        The line 2 of stdout should equal 'mise node@24 ✓ installed'
        The line 3 of stdout should equal 'mise node@22 ✓ installed'
        The line 4 of stdout should equal 'mise node@24.23.1 ✓ installed'
        The line 5 of stdout should equal '10:41:02  CHANGED  [runtimes]                   Runtimes: applied — verified'
        The value "$(counts)" should equal 'ok=0 changed=1 would_change=0 failed=0'
        The value "$(mise_calls)" should equal "$DRY | $ENV_OFF
install | $ENV_OFF
$UPGRADE | $ENV_OFF
$DRY | $ENV_OFF
$UDRY | $ENV_OFF"
      End

      It 'a second consecutive --upgrade run changes nothing (M3)'
        installed; outdated
        run_twice() { mod_runtimes_run > /dev/null; mod_runtimes_run }
        When call run_twice
        The status should equal 0
        The line 2 of stdout should equal '10:41:02  OK       [runtimes]                   Runtimes: already installed and up to date — skipping'
        The value "$(counts)" should equal 'ok=1 changed=0 would_change=0 failed=0'
      End

      It 'check mode, outdated: one DIFF quoting mise; nothing is installed or upgraded (FR-16.1)'
        CHECK_MODE=1
        installed; outdated
        When call mod_runtimes_run
        The status should equal 0
        The line 2 of stdout should equal '10:41:02  DIFF     [runtimes]                   Runtimes: Would install node@24.23.1 — would change'
        The lines of stdout should equal 3
        The stderr should equal ''
        The value "$(mise_calls)" should equal "$DRY | $ENV_OFF
$UDRY | $ENV_OFF"
        The value "$(counts)" should equal 'ok=0 changed=0 would_change=1 failed=0'
      End

      It 'check mode, missing and outdated: one DIFF quoting the install report'
        CHECK_MODE=1
        outdated
        When call mod_runtimes_run
        The status should equal 0
        The line 2 of stdout should equal "10:41:02  DIFF     [runtimes]                   Runtimes: $MISSING_BOTH — would change"
        The value "$(mise_calls)" should equal "$DRY | $ENV_OFF"
      End

      It 'check mode, up to date: one OK'
        CHECK_MODE=1
        installed
        When call mod_runtimes_run
        The status should equal 0
        The line 2 of stdout should equal '10:41:02  OK       [runtimes]                   Runtimes: already installed and up to date — skipping'
      End

      It "mise upgrade fails: its error passes through, then one FAIL pointing at it; the stage returns 1 (FR-15.1)"
        installed; outdated
        : > $WORK/upgrade-fails
        When call mod_runtimes_run
        The status should equal 1
        The line 2 of stdout should equal 'mise node@24.23.1 ✓ installed'
        The line 1 of stderr should equal 'mise ERROR Failed to install node@24.23.1: download failed'
        The line 2 of stderr should equal "10:41:02  FAIL     [runtimes]                   Runtimes: _runtimes_apply exited 1, see its output above — $REMEDY"
        The value "$(counts)" should equal 'ok=0 changed=0 would_change=0 failed=1'
      End

      It 'mise install fails: the upgrade never runs'
        outdated
        : > $WORK/install-fails
        When call mod_runtimes_run
        The status should equal 1
        The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
        The stderr should include '_runtimes_apply exited 1, see its output above'
        The value "$(mise_calls)" should equal "$DRY | $ENV_OFF
install | $ENV_OFF"
      End

      It 'mise upgrade succeeds without effect: FAIL from the read-back, never CHANGED (CR-18)'
        installed; outdated
        : > $WORK/upgrade-noop
        When call mod_runtimes_run
        The status should equal 1
        The stdout should not include 'CHANGED'
        The stderr should equal "10:41:02  FAIL     [runtimes]                   Runtimes: expected installed and up to date, found Would install node@24.23.1 — $REMEDY"
      End
    End
  End

  Describe 'mise missing'
    It 'a normal run: one FAIL naming the Brewfile; the stage returns 1'
      DOTFILES_MISE=$WORK/nowhere/mise
      When call mod_runtimes_run
      The status should equal 1
      The stderr should equal "10:41:02  FAIL     [runtimes]                   Runtimes: mise not found (looked for '$WORK/nowhere/mise') — check that the Brewfile lists mise, then re-run"
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
    End

    It 'looked up by name on PATH, as by default: the same FAIL when PATH has none'
      by_name() { ( path=(); DOTFILES_MISE=mise; mod_runtimes_run ) }
      When call by_name
      The status should equal 1
      The stderr should include "mise not found (looked for 'mise')"
      The stdout should include 'finish — 0 changed · 0 ok · 1 failed'
    End

    It 'check mode: one NOTE, and the stage returns 0 (FR-16.1)'
      CHECK_MODE=1
      DOTFILES_MISE=$WORK/nowhere/mise
      When call mod_runtimes_run
      The status should equal 0
      The line 2 of stdout should equal '10:41:02  NOTE     [runtimes]                   Runtimes: checked once mise is installed'
      The lines of stdout should equal 3
      The stderr should equal ''
    End
  End

  Describe 'isolation'
    It "a project config in the caller's folder is never read: mise runs from /, and the caller stays where it was"
      in_project() {
        mkdir -p $WORK/project
        print -rl -- '[tools]' 'node = "20"' > $WORK/project/mise.toml
        cd $WORK/project
        mod_runtimes_run > /dev/null
        print -r -- "after=$PWD"
        print -r -- "$(mise_calls)"
      }
      When call in_project
      The line 1 of stdout should equal "after=$WORK/project"
      The line 2 of stdout should equal "$DRY | $ENV_OFF"
      The line 3 of stdout should equal "install | $ENV_OFF"
      The line 4 of stdout should equal "$DRY | $ENV_OFF"
    End

    It "no mise variable reaches the rest of the run"
      When call mod_runtimes_run
      The stdout should include 'applied — verified'
      The variable MISE_GLOBAL_CONFIG_FILE should be undefined
      The variable MISE_YES should be undefined
      The variable MISE_UPGRADE_AUTO_PRUNE should be undefined
      The variable MISE_COLOR should be undefined
    End

    It 'runs no command besides mise, by full path'
      run_with_empty_path() { ( path=(); mod_runtimes_run ) }
      When call run_with_empty_path
      The status should equal 0
      The stdout should include 'Runtimes: applied — verified'
      The stderr should equal ''
    End
  End

  Describe "mise's color follows ours (FR-15.7)"
    It 'color off: every call has MISE_COLOR=false'
      When call mod_runtimes_run
      The stdout should include 'applied — verified'
      The value "$(grep -c 'color=false$' $WORK/mise-calls)" should equal 3
    End

    It 'color on: MISE_COLOR is left unset'
      log_color_on() { return 0 }
      When call mod_runtimes_run
      The stdout should include 'applied — verified'
      The value "$(grep -c 'color=unset$' $WORK/mise-calls)" should equal 3
    End
  End

  Describe 'conventions'
    It 'uses the -f shebang (DEC-18)'
      The line 1 of contents of file "$SHELLSPEC_PROJECT_ROOT/modules/runtimes.zsh" should equal '#!/bin/zsh -f'
    End

    It 'looks mise up on PATH by default'
      default() { /bin/zsh -f -c "unset DOTFILES_MISE; source ${(q)SHELLSPEC_PROJECT_ROOT}/modules/runtimes.zsh; print -r -- \$DOTFILES_MISE" }
      When call default
      The stdout should equal 'mise'
    End

    It 'names no runtime: the versions live only in the mise config (NFR-4)'
      tools_named() { grep -c -i -E 'node|python' $SHELLSPEC_PROJECT_ROOT/modules/runtimes.zsh }
      When call tools_named
      The stdout should equal 0
      The status should be failure
    End
  End
End
