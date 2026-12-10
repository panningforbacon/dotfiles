#!/bin/zsh -f
# modules/identity.zsh: the identity stage.
# Sourced by bin/provision; not executed on its own.
#
# It manages one item: this Mac's SSH key, ~/.ssh/id_ed25519, with its
# passphrase stored in the Keychain and the key loaded in the agent. A
# missing key is generated with the computer name as its comment. The
# passphrase is typed only into the prompts of ssh-keygen and ssh-add,
# which reach the terminal as they are and do not echo. This file never
# reads it, never passes it as an argument and never writes it anywhere.
# A key file is never overwritten. Nothing here needs root.
#
# at source: defines DOTFILES_SSH_KEYGEN, DOTFILES_SSH_ADD and the
#   functions; runs nothing.
# calls:
#   mod_identity_run
#   └── _identity_ssh_key
#       ├── _identity_key_state
#       │   ├── _identity_agent_list
#       │   ├── _identity_fingerprint
#       │   └── _identity_agent_has
#       ├── _identity_computer_name
#       └── _identity_check_mode
#   passed by name to converge: _identity_key_check, _identity_key_apply
#   and _identity_key_verify; check and verify use _identity_key_state
# outside: log_start, log, log_finish, converge, bail.
# contract: mod_identity_run returns 0 when no item failed, 1 after a FAIL,
#   2 after a bail-out. Helpers answer through $REPLY.
# globals: defines and reads DOTFILES_SSH_KEYGEN and DOTFILES_SSH_ADD;
#   reads HOME, INPUTS and CHECK_MODE.

# Apple's tools, by full path. Homebrew's OpenSSH lacks the Keychain
# options. Tests point these at stand-ins.
typeset -g DOTFILES_SSH_KEYGEN=${DOTFILES_SSH_KEYGEN:-/usr/bin/ssh-keygen}
typeset -g DOTFILES_SSH_ADD=${DOTFILES_SSH_ADD:-/usr/bin/ssh-add}

mod_identity_run() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  log_start identity
  local -i rc=0
  _identity_ssh_key || rc=$?
  log_finish
  return $rc
}

# Private helpers.

# The SSH key item. Returns 0, 1 after a FAIL, or 2 after a bail-out.
_identity_ssh_key() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local keygen=$DOTFILES_SSH_KEYGEN add=$DOTFILES_SSH_ADD
  local key=$HOME/.ssh/id_ed25519 shown='~/.ssh/id_ed25519'
  local remedy="see the output above; if the key has no passphrase, run ssh-keygen -p -f $shown, then re-run"

  # Classify.
  # Done before converge, because some states are failures with their own
  # remedy, and a key that needs work needs a terminal before any prompt.
  local state
  local -i code
  # idiom: a plain assignment from $(...) has the exit status of the
  # command inside. Written as `local state=$(...)` it would have local's
  # status, which is why state is declared on the line above.
  if state=$(_identity_key_state $keygen $add $key); then
    code=0
  else
    code=$?
  fi

  # Report the failures.
  case $code in
    (3)
      log FAIL $shown "$state, left untouched — restore the other file or move this one aside, then re-run"
      return 1
      ;;
    (4)
      log FAIL $shown "the key has no passphrase — ssh-keygen -p -f $shown, then re-run"
      return 1
      ;;
    (5)
      log FAIL $shown 'no ssh agent is reachable — run from a terminal window on the Mac, then re-run'
      return 1
      ;;
    (6)
      log FAIL $shown "$state — check the key with ssh-keygen -l -f $shown.pub, then re-run"
      return 1
      ;;
  esac

  # Make sure a new key can get its comment.
  local name=''
  if (( code == 1 )); then
    if ! _identity_computer_name; then
      log FAIL $shown 'COMPUTER_NAME was not loaded, so the key would have no comment — this is a bug in bin/provision or modules/inputs.zsh'
      return 1
    fi
    name=$REPLY
  fi

  # Bail out without a terminal.
  # The tools ask for the passphrase on the terminal. Without one, nobody
  # can answer. Check mode asks nothing, so it carries on.
  # idiom: [[ -t 0 ]] is true when file descriptor 0, stdin, is a
  # terminal.
  if (( code != 0 )) && ! _identity_check_mode && [[ ! -t 0 ]]; then
    bail "run bin/provision in a terminal window: the SSH key $shown needs its passphrase typed there."
    return 2
  fi

  # Converge.
  converge --passthrough $shown present $remedy \
    _identity_key_check _identity_key_apply _identity_key_verify \
    $keygen $add $key $shown $name || return 1
}

# _identity_key_state <ssh-keygen> <ssh-add> <key>
# Prints one phrase for the key's state and returns a code for it:
#   0 present: the pair exists, has a passphrase, and the agent holds it
#   1 missing: neither file exists, and an agent is reachable
#   2 not loaded from the Keychain: the agent does not hold the key
#   3 only one file of the pair exists
#   4 no passphrase
#   5 no agent reachable
#   6 anything the tools answered that none of the above covers
# Every probe reads from /dev/null, so none can wait for a passphrase.
_identity_key_state() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local keygen=$1 add=$2 key=$3 output list
  local -i rc

  # Look for the pair.
  # idiom: [[ -e path ]] is true when something exists at the path.
  if [[ ! -e $key && ! -e $key.pub ]]; then
    # A key is generated only where an agent can take it, so no passphrase
    # is typed for a key that then cannot be loaded.
    _identity_agent_list $add
    if (( $? == 2 )); then
      print -r -- 'no agent reachable'
      return 5
    fi
    print -r -- missing
    return 1
  fi
  if [[ ! -e $key ]]; then
    print -r -- 'found only ~/.ssh/id_ed25519.pub'
    return 3
  fi
  if [[ ! -e $key.pub ]]; then
    print -r -- 'found only ~/.ssh/id_ed25519'
    return 3
  fi

  # Test for a passphrase.
  # An empty passphrase is the only one ever passed. It opens a key that
  # has none; a protected key refuses it with this message.
  if output=$($keygen -y -P '' -f $key 2>&1 </dev/null); then
    print -r -- 'no passphrase'
    return 4
  fi
  if [[ $output != *'incorrect passphrase'* ]]; then
    # idiom: ${var//pattern/repl} replaces every match; $'\n' is a
    # newline.
    print -r -- "ssh-keygen -y: ${output//$'\n'/; }"
    return 6
  fi

  # Read the fingerprint.
  if ! output=$($keygen -l -f $key.pub 2>&1 </dev/null) || ! _identity_fingerprint $output; then
    print -r -- "ssh-keygen -l: ${output//$'\n'/; }"
    return 6
  fi
  local fingerprint=$REPLY

  # Ask the agent.
  _identity_agent_list $add
  rc=$?
  list=$REPLY
  if (( rc == 2 )); then
    print -r -- 'no agent reachable'
    return 5
  fi
  if (( rc > 2 )); then
    print -r -- "ssh-add -l: ${list//$'\n'/; }"
    return 6
  fi
  if _identity_agent_has $fingerprint $list; then
    print -r -- present
    return 0
  fi
  print -r -- 'not loaded from the Keychain'
  return 2
}

# _identity_agent_list <ssh-add>
# Puts what `ssh-add -l` printed into $REPLY and returns its status: 0 with
# keys listed, 1 when the agent holds none, 2 when no agent is reachable.
_identity_agent_list() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local output
  if output=$($1 -l 2>&1 </dev/null); then
    REPLY=$output
    return 0
  else
    local -i rc=$?
    REPLY=$output
    return $rc
  fi
}

# _identity_fingerprint <ssh-keygen -l output>
# Puts the fingerprint, the second word of the line, into $REPLY. Returns 1
# when the text is not one line of the form `<bits> SHA256:<hash> ...`.
_identity_fingerprint() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL EXTENDED_GLOB
  REPLY=''
  # idiom: [[ $x == pattern ]] matches a glob pattern. <-> is any run of
  # digits, and [^[:space:]]## one or more characters that are not blank,
  # which needs EXTENDED_GLOB.
  [[ $1 == <->' SHA256:'[^[:space:]]##(' '*|) && $1 != *$'\n'* ]] || return 1
  # idiom: ${=1} splits the value into words at blanks; [2] takes the
  # second.
  REPLY=${${=1}[2]}
}

# _identity_agent_has <fingerprint> <ssh-add -l output>
# Returns 0 when a line of the list has the fingerprint as its second word.
_identity_agent_has() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local line
  # idiom: "${(@f)name}" splits the value into lines, one element each.
  for line in "${(@f)2}"; do
    [[ ${${=line}[2]:-} == $1 ]] && return 0
  done
  return 1
}

# Puts COMPUTER_NAME into $REPLY. Returns 1 when it is unset or empty.
_identity_computer_name() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  REPLY=''
  # idiom: ${+name} is 1 when name is set and 0 when it is not. With
  # NO_UNSET, a subscript of an unset array is an error, so the array
  # itself is tested first.
  (( ${+INPUTS} )) || return 1
  (( ${+INPUTS[COMPUTER_NAME]} )) || return 1
  REPLY=${INPUTS[COMPUTER_NAME]}
  [[ -n $REPLY ]]
}

# Anything but unset, empty or 0 means check mode, the rule converge uses.
_identity_check_mode() {
  emulate -L zsh
  [[ -n ${CHECK_MODE:-} && $CHECK_MODE != 0 ]]
}

# The three converge steps. Each runs in a subshell and receives
# <ssh-keygen> <ssh-add> <key> <key as shown> [<computer name>].

# Prints the key's state. Returns 0 only when the key is present.
_identity_key_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _identity_key_state $1 $2 $3
}

# Generates the key when it is missing, then stores its passphrase in the
# Keychain and loads it into the agent. Output is not captured: the tools'
# prompts reach the terminal. A key file that exists is never regenerated,
# so a run stopped after ssh-keygen only runs ssh-add next time.
_identity_key_apply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local keygen=$1 add=$2 key=$3 shown=$4 name=${5:-}

  # Generate.
  if [[ ! -e $key ]]; then
    log ACTION $shown 'type a new passphrase for this key twice, then once more to store it in the Keychain.'
    # ssh-keygen does not create the folder.
    # idiom: ${key:h} is the folder part of the path, like dirname.
    if [[ ! -d ${key:h} ]]; then
      mkdir -m 700 -- ${key:h} || return $?
    fi
    $keygen -q -t ed25519 -C $name -f $key || return $?
  else
    log ACTION $shown "if asked, type this key's passphrase to store it in the Keychain."
  fi

  # Store and load.
  $add --apple-use-keychain $key
}

# Prints the state found. Returns 0 only when the key is present.
_identity_key_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _identity_key_state $1 $2 $3
}
