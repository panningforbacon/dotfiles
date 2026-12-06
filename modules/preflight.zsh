#!/bin/zsh -f
# modules/preflight.zsh: refuses unsupported hardware and macOS versions
# before any stage changes the machine, then asks for the admin password.
# Sourced by bin/provision; not executed on its own.
#
# This stage changes nothing on the machine. A refusal is a FAIL line plus
# return 2, in check mode too: it is not a manual stop, so it never becomes
# ACTION or DIFF.
#
# at source: defines two global arrays and the functions; runs nothing.
# calls:
#   mod_preflight_run
#   ├── _preflight_check_hardware
#   │   ├── _preflight_probe_arm64
#   │   └── _preflight_is_arm64
#   ├── _preflight_check_macos
#   │   ├── _preflight_probe_product_version
#   │   ├── _preflight_macos_major
#   │   └── _preflight_macos_tier
#   └── _preflight_check_admin
# outside: log_start, log, log_finish; sudo_ticket_live, sudo_acquire,
#   sudo_keepalive_start.
# contract: mod_preflight_run returns 0 to continue, 2 to refuse. Helpers
#   answer through $REPLY.
# globals: defines and reads PREFLIGHT_VERIFIED_MAJORS and
#   PREFLIGHT_TOLERATED_MAJORS. Reads CHECK_MODE.

# The supported tiers. A major version moves to the verified tier only after
# M4 verification passes on it; that move is an edit here.
# idiom: typeset -ga declares an array (-a) that is global (-g) even if this
# file is sourced from inside a function.
typeset -ga PREFLIGHT_VERIFIED_MAJORS=( 27 )
typeset -ga PREFLIGHT_TOLERATED_MAJORS=( 26 )

mod_preflight_run() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  log_start preflight

  # Both checks always run, so a refused Mac sees every reason in one run.
  # idiom: local -i declares an integer.
  local -i refused=0
  _preflight_check_hardware || refused=1
  _preflight_check_macos    || refused=1

  # The password is asked for only on a Mac the run supports.
  # idiom: (( expr )) is an arithmetic test, true when expr is non-zero.
  if (( ! refused )); then
    _preflight_check_admin || refused=1
  fi

  log_finish
  (( refused )) && return 2
  return 0
}

# --- private -----------------------------------------------------------------

_preflight_check_hardware() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _preflight_probe_arm64
  if _preflight_is_arm64 "$REPLY"; then
    log OK 'Apple Silicon' 'arm64 — supported'
  else
    log FAIL 'Apple Silicon' 'expected arm64, found Intel — this project supports Apple Silicon only'
    return 1
  fi
}

_preflight_check_macos() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _preflight_probe_product_version
  local version=$REPLY

  # Parse the major version.
  if ! _preflight_macos_major "$version"; then
    log FAIL macOS "could not read a version from sw_vers (got '$version') — run /usr/bin/sw_vers -productVersion and check what it prints"
    return 1
  fi
  local -i major=$REPLY

  # Report by tier.
  _preflight_macos_tier $major
  # idiom: a case pattern may be written (pattern), with the opening
  # parenthesis as well as the closing one.
  case $REPLY in
    (verified)
      log OK macOS "$version — verified tier"
      ;;
    (tolerated)
      log WARN macOS "$version is in the tolerated tier — unverified, continuing"
      ;;
    (*)
      # idiom: ${(on)array} sorts (o) numerically (n); ${(j: or :)array}
      # joins the elements with " or ".
      local -a supported=( ${(on)PREFLIGHT_VERIFIED_MAJORS} ${(on)PREFLIGHT_TOLERATED_MAJORS} )
      supported=( ${(on)supported} )
      local remedy='update macOS in System Settings, then re-run'
      # idiom: $array[-1] is the last element, here the newest supported major.
      if (( major > supported[-1] )); then
        remedy='this macOS is newer than the project supports; it has to be verified first (see the README)'
      fi
      log FAIL macOS "expected ${(j: or :)supported}, found $version — $remedy"
      return 1
      ;;
  esac
}

# Asks for the password at most once, then keeps the ticket valid in the
# background. Returns 1 when sudo refuses.
_preflight_check_admin() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL

  # Check mode: no prompt and no loop.
  # Anything but unset, empty or 0 means check mode, the same rule the
  # converge helper uses: a mistyped flag must err toward asking nothing.
  # idiom: ${CHECK_MODE:-} is empty when CHECK_MODE is unset, so the test
  # also works under NO_UNSET.
  if [[ -n ${CHECK_MODE:-} && $CHECK_MODE != 0 ]]; then
    log NOTE 'admin password' 'not requested in check mode'
    return 0
  fi

  # Reuse a valid ticket.
  # A run started within a few minutes of another sudo in the same terminal
  # finds a ticket and needs no prompt, and no ACTION line either.
  if sudo_ticket_live; then
    log OK 'admin password' 'existing sudo ticket still valid — not asked again'
    sudo_keepalive_start
    return 0
  fi

  # Ask once.
  # sudo prints its own prompt below this line and reads the password from
  # the terminal itself.
  log ACTION 'admin password' 'type your Mac password at the prompt below.'
  if ! sudo_acquire; then
    # sudo's exit status is the same for a wrong password and for an
    # account that is not an administrator, so the remedy names both.
    log FAIL 'admin password' 'sudo refused it — check the password, and that this account is an administrator in System Settings → Users & Groups, then re-run'
    return 1
  fi
  log OK 'admin password' 'accepted — sudo ticket kept valid for this run'
  sudo_keepalive_start
}

# The two probes are the only places this module runs a command, apart from
# sudo. Tests replace them; everything below them takes text and is pure.
# Both return through $REPLY, the zsh convention, and use absolute paths, so
# the answer cannot depend on what PATH holds.

# hw.optional.arm64 describes the hardware, not the calling process: it is 1
# on Apple Silicon even when the terminal runs under Rosetta, where
# `uname -m` reports x86_64. On Intel the key does not exist, so sysctl
# prints nothing on stdout and exits non-zero.
_preflight_probe_arm64() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: a plain assignment from $(...) has the exit status of the command
  # inside, so || runs when sysctl fails.
  REPLY=$(/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null) || REPLY=''
}

_preflight_probe_product_version() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  REPLY=$(/usr/bin/sw_vers -productVersion 2>/dev/null) || REPLY=''
}

# _preflight_is_arm64 <sysctl output>
# Status 0 only for the exact answer 1.
_preflight_is_arm64() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  [[ $1 == 1 ]]
}

# _preflight_macos_major <sw_vers -productVersion output>
# Sets REPLY to the major version. Returns 1, with REPLY empty, for anything
# that is not a dotted number: a guess here would decide whether the run may
# proceed.
_preflight_macos_major() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL EXTENDED_GLOB
  REPLY=''
  # idiom: <-> is a glob for any non-negative integer; (…)# is "zero or
  # more of", which needs EXTENDED_GLOB. A [[ == ]] pattern must match the
  # whole string, so no anchors are needed.
  [[ $1 == <->(.<->)# ]] || return 1
  # idiom: ${var%%pattern} removes the longest matching suffix, here
  # everything from the first dot.
  REPLY=${1%%.*}
}

# _preflight_macos_tier <major>
# Sets REPLY to verified, tolerated or unsupported.
_preflight_macos_tier() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: ${array[(Ie)value]} is a reverse subscript: the index of the
  # element exactly (e) equal to value, or 0 if there is none (I).
  if (( ${PREFLIGHT_VERIFIED_MAJORS[(Ie)$1]} )); then
    REPLY=verified
  elif (( ${PREFLIGHT_TOLERATED_MAJORS[(Ie)$1]} )); then
    REPLY=tolerated
  else
    REPLY=unsupported
  fi
}