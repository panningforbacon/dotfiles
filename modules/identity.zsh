#!/bin/zsh -f
# modules/identity.zsh: the identity stage.
# Sourced by bin/provision; not executed on its own.
#
# It manages this Mac's GitHub login, its SSH key, the key's two
# registrations on GitHub and the git identity file, in that order, and
# checks that GIT_AUTHOR_EMAIL is the account's no-reply address.
#
# The key is ~/.ssh/id_ed25519, with its passphrase stored in the Keychain
# and the key loaded in the agent. A missing key is generated with the
# computer name as its comment. The passphrase is typed only into the
# prompts of ssh-keygen and ssh-add, which reach the terminal as they are
# and do not echo. This file never reads it, never passes it as an argument
# and never writes it anywhere. A key file is never overwritten.
#
# The login runs gh's browser flow, whose output reaches the terminal as it
# is. Every other gh call is captured. Nothing here needs root, and nothing
# here writes .env.
#
# The git identity file, ~/.config/git/identity, is the repo's template
# filled with the name and email from .env and the public key's path. The
# values are put in as text and never run. The file is replaced by a
# rename, and never inside the repository. Then git is asked which file
# each identity and signing setting comes from. A setting from any other
# file fails, and that file is left untouched.
#
# at source: defines DOTFILES_SSH_KEYGEN, DOTFILES_SSH_ADD, DOTFILES_GH,
#   DOTFILES_GIT, IDENTITY_LOGIN_FILTER and the functions; runs nothing.
# calls:
#   mod_identity_run
#   └── _identity_items
#       ├── _identity_login
#       ├── _identity_email
#       ├── _identity_check_mode
#       ├── _identity_ssh_key
#       ├── _identity_register
#       ├── _identity_git_file
#       └── _identity_git_values
#   passed by name to converge: the check, apply and verify steps of the
#   login, the key, the two registrations and the identity file
# outside: log_start, log, log_finish, converge, bail.
# contract: mod_identity_run returns 0 when no item failed, 1 after a FAIL,
#   2 after a bail-out. Helpers answer through $REPLY.
# globals: defines and reads DOTFILES_SSH_KEYGEN, DOTFILES_SSH_ADD,
#   DOTFILES_GH, DOTFILES_GIT and IDENTITY_LOGIN_FILTER; reads HOME, INPUTS,
#   CHECK_MODE and DOTFILES_DIR.

# Apple's tools, by full path. Homebrew's OpenSSH lacks the Keychain
# options. Tests point these at stand-ins.
typeset -g DOTFILES_SSH_KEYGEN=${DOTFILES_SSH_KEYGEN:-/usr/bin/ssh-keygen}
typeset -g DOTFILES_SSH_ADD=${DOTFILES_SSH_ADD:-/usr/bin/ssh-add}

# The gh command: a name looked up on PATH, or a full path. The brew stage
# puts Homebrew's gh on PATH. Tests point this at a stand-in.
# idiom: ${name:-word} expands to word when name is unset or empty.
typeset -g DOTFILES_GH=${DOTFILES_GH:-gh}

# The git command, looked up on PATH the same way. Tests point this at a
# stand-in when git's answer must be one git would not give.
typeset -g DOTFILES_GIT=${DOTFILES_GIT:-git}

# The jq filter gh applies to its login status. It prints one line for the
# active github.com account, its fields separated by tabs: state, token
# source, login and scopes. Logged out, it prints nothing. gh runs the
# filter itself, so this file never parses JSON.
typeset -g IDENTITY_LOGIN_FILTER='.hosts["github.com"][]? | select(.active) | [.state, .tokenSource, .login, .scopes] | @tsv'

mod_identity_run() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  log_start identity
  local -i rc=0
  _identity_items || rc=$?
  log_finish
  return $rc
}

# Private helpers.

# Runs the items in order. Returns 0, 1 after a FAIL, or 2 after a
# bail-out. A FAIL from the login, the email check or the key ends the
# stage: every later item depends on it.
_identity_items() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local gh='' login=''

  # Find gh.
  # In check mode on a fresh Mac, Homebrew has not installed it yet.
  # idiom: whence -p prints the path a command resolves to on PATH,
  # ignoring functions and builtins, and fails when there is none. A name
  # that contains a slash is taken as a path and must be executable.
  if gh=$(whence -p -- $DOTFILES_GH); then
    # Log in.
    _identity_login $gh || return $?
    login=$REPLY

    # Check the email address.
    # Logged out, only check mode gets here, and the account is unknown.
    if [[ $login == 'logged out' ]]; then
      log NOTE GIT_AUTHOR_EMAIL 'checked once gh is logged in'
    else
      _identity_email $gh || return $?
    fi
  elif _identity_check_mode; then
    log NOTE GitHub 'checked once gh is installed'
  else
    log FAIL GitHub "gh not found (looked for '$DOTFILES_GH') — check that the Brewfile lists gh, then re-run"
    return 1
  fi

  # The key.
  _identity_ssh_key || return $?

  # Register the key.
  # Without gh, only check mode gets here, and nothing can be listed.
  local -i failed=0
  if [[ -n $gh ]]; then
    local type
    for type in authentication signing; do
      _identity_register $gh $login $type || failed=1
    done
  fi

  # Write the git identity, then ask git where its values come from.
  _identity_git_file || failed=1
  _identity_git_values || failed=1
  return $failed
}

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

# The GitHub login item. Returns 0, 1 after a FAIL, or 2 after a bail-out.
# On 0, $REPLY is the state the rest of the stage works from: present,
# logged out or missing scopes. Only check mode leaves anything but present.
_identity_login() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local gh=$1 subject='GitHub login'

  # Classify.
  # Done before converge, because some states are failures with their own
  # remedy, and a login that needs work needs a terminal first.
  local state
  local -i code
  if state=$(_identity_login_state $gh); then
    code=0
  else
    code=$?
  fi

  # Report the failures.
  case $code in
    (3)
      log FAIL $subject "$state — run gh auth logout, check that the login Keychain is unlocked, then re-run"
      return 1
      ;;
    (4)
      log FAIL $subject "$state — run gh auth logout --hostname github.com, then re-run"
      return 1
      ;;
    (5)
      log FAIL $subject "$state — check the network connection, then re-run"
      return 1
      ;;
    (6)
      log FAIL $subject "$state — run gh auth status --hostname github.com to see why, then re-run"
      return 1
      ;;
  esac

  # Bail out without a terminal.
  # gh waits for Enter before it opens the browser. Without a terminal,
  # nobody can press it. Check mode asks nothing, so it carries on.
  if (( code != 0 )) && ! _identity_check_mode && [[ ! -t 0 ]]; then
    bail 'run bin/provision in a terminal window: the GitHub login needs Enter pressed there, then your approval in the browser.'
    return 2
  fi

  # Converge.
  converge --passthrough $subject 'logged in with the key scopes' \
    "fix what gh reports above, then re-run" \
    _identity_login_check _identity_login_apply _identity_login_verify \
    $gh || return 1

  # Report the state.
  # Outside check mode, converge has just confirmed the login.
  REPLY=present
  if _identity_check_mode; then
    case $code in
      (1) REPLY='logged out' ;;
      (2) REPLY='missing scopes' ;;
    esac
  fi
  return 0
}

# _identity_login_state <gh>
# Prints one phrase for the login's state and returns a code for it:
#   0 logged in with both key scopes
#   1 logged out
#   2 logged in without a key scope
#   3 the token is kept outside the Keychain
#   4 gh holds a token GitHub no longer accepts
#   5 github.com did not answer
#   6 anything gh answered that none of the above covers
_identity_login_state() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local output

  # Ask gh.
  # Logged out, gh also prints a sentence on stderr, and still exits 0.
  # Only stdout is parsed, so that sentence is dropped.
  if output=$(_identity_gh $1 auth status --hostname github.com --json hosts --jq $IDENTITY_LOGIN_FILTER 2>/dev/null); then
    _identity_login_parse "$output"
    local -i code=$?
    print -r -- $REPLY
    return $code
  else
    local -i rc=$?
    print -r -- "gh auth status exited $rc"
    return 6
  fi
}

# _identity_login_parse <filtered status>
# Puts one phrase for the state into $REPLY and returns its code, as
# _identity_login_state lists them. The input is what the filter printed.
_identity_login_parse() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  REPLY=''

  # Logged out.
  if [[ -z $1 ]]; then
    REPLY='logged out'
    return 1
  fi

  # Split the fields.
  # idiom: (ps:\t:) splits at tabs; p lets the s flag read \t as a tab.
  # Inside double quotes with @, an empty field stays an element.
  local -a fields=( "${(@ps:\t:)1}" )
  if [[ $1 == *$'\n'* ]] || (( $#fields != 4 )); then
    # idiom: ${var//pattern/repl} replaces every match; $'\t' is a tab.
    REPLY="gh auth status: ${${1//$'\n'/; }//$'\t'/ }"
    return 6
  fi
  local state=$fields[1] source=$fields[2] login=$fields[3]
  # idiom: (s:, :) splits at each ", ", the way gh joins the scopes.
  local -a scopes=( ${(s:, :)fields[4]} ) missing
  local scope

  # Check the token.
  case $state in
    (success) ;;
    (timeout)
      REPLY='github.com did not answer'
      return 5
      ;;
    (*)
      REPLY="the token for $login is no longer accepted (gh reports $state)"
      return 4
      ;;
  esac
  if [[ $source != keyring ]]; then
    REPLY="the token for $login is kept in $source, not the Keychain"
    return 3
  fi

  # Check the scopes.
  for scope in write:public_key write:ssh_signing_key; do
    # idiom: ${array[(Ie)value]} is the index of the element exactly equal
    # to value, or 0 when there is none.
    (( ${scopes[(Ie)$scope]} )) || missing+=( $scope )
  done
  if (( $#missing )); then
    # idiom: ${(j:, :)array} joins the elements with ", ".
    REPLY="logged in as $login without ${(j:, :)missing}"
    return 2
  fi
  REPLY="logged in as $login"
  return 0
}

# The three login steps. Each runs in a subshell and receives <gh>.

# Prints the login's state. Returns 0 only when it is present.
_identity_login_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _identity_login_state $1
}

# Logs in through the browser, or adds the missing scopes to a login that
# lacks them. Output is not captured: gh's one-time code and its wait for
# Enter reach the terminal. gh is not told to stay silent here, because
# that would also stop it waiting for Enter.
_identity_login_apply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local gh=$1 scopes=write:public_key,write:ssh_signing_key
  local -i code=0
  _identity_login_state $gh > /dev/null || code=$?

  # Add the scopes.
  if (( code == 2 )); then
    log ACTION 'GitHub login' 'press Enter when gh asks, then approve the new key permissions in your browser.'
    GH_NO_UPDATE_NOTIFIER=1 $gh auth refresh --hostname github.com --scopes $scopes
    return $?
  fi

  # Log in.
  log ACTION 'GitHub login' 'press Enter when gh asks, then type the code it shows in your browser and approve.'
  GH_NO_UPDATE_NOTIFIER=1 $gh auth login --hostname github.com --git-protocol ssh --web --skip-ssh-key --scopes $scopes
}

# Prints the state found. Returns 0 only when the login is present.
_identity_login_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _identity_login_state $1
}

# The email check. It has nothing to apply: a wrong address is fixed in
# .env by the user, never here. Returns 0, or 1 after a FAIL.
# The OK line names the account rather than the address, which holds the
# account ID; only the FAIL line shows it, because the user needs it there.
_identity_email() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local gh=$1 subject=GIT_AUTHOR_EMAIL output

  # Read the address from .env, as loaded.
  # idiom: ${+name} is 1 when name is set and 0 when it is not.
  if ! (( ${+INPUTS} )) || ! (( ${+INPUTS[GIT_AUTHOR_EMAIL]} )) || [[ -z ${INPUTS[GIT_AUTHOR_EMAIL]} ]]; then
    log FAIL $subject 'was not loaded — this is a bug in bin/provision or modules/inputs.zsh'
    return 1
  fi
  local actual=${INPUTS[GIT_AUTHOR_EMAIL]}

  # Build the account's address.
  if ! output=$(_identity_gh $gh api user --jq '.id, .login' 2>&1); then
    log FAIL $subject "could not look up the GitHub account (gh api user: ${output//$'\n'/; }) — check the network connection and gh auth status, then re-run"
    return 1
  fi
  if ! _identity_noreply "$output"; then
    log FAIL $subject "gh api user answered '${output//$'\n'/; }', not an ID and a login — run gh api user --jq '.id, .login', check what it prints, then re-run"
    return 1
  fi
  local expected=$REPLY
  # idiom: ${${x#*+}%@*} removes everything up to the + and everything
  # from the @, leaving the login.
  local login=${${expected#*+}%@*}

  # Compare.
  # idiom: a quoted right-hand side of == is a plain string, not a pattern.
  if [[ $actual == "$expected" ]]; then
    log OK $subject "$login's no-reply address — verified"
    return 0
  fi
  log FAIL $subject "is not $login's no-reply address, which is $expected — set GIT_AUTHOR_EMAIL in .env to it, then re-run"
  return 1
}

# _identity_noreply <gh api user output>
# Puts <id>+<login>@users.noreply.github.com into $REPLY. Returns 1 when the
# text is not two lines, an ID and a login.
_identity_noreply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL EXTENDED_GLOB
  REPLY=''
  # idiom: "${(@f)1}" splits the value into lines, one element each.
  local -a lines=( "${(@f)1}" )
  (( $#lines == 2 )) || return 1
  # idiom: [[:digit:]]## is one or more digits, which needs EXTENDED_GLOB.
  [[ $lines[1] == [[:digit:]]## && $lines[2] == [[:alnum:]-]## ]] || return 1
  REPLY="$lines[1]+$lines[2]@users.noreply.github.com"
}

# _identity_register <gh> <login state> <authentication|signing>
# The registration item for one key type. Returns 0, or 1 after a FAIL.
_identity_register() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local gh=$1 login=$2 type=$3 subject="GitHub $3 key"
  local pub=$HOME/.ssh/id_ed25519.pub

  # Without a full login, the key list cannot be read.
  # Only check mode gets here in that state.
  if [[ $login != present ]]; then
    log DIFF $subject 'cannot be confirmed until the GitHub login is done — would change'
    return 0
  fi

  # The key's title is the computer name.
  # Check mode needs no title, because it never adds a key.
  local name=''
  if _identity_computer_name; then
    name=$REPLY
  elif ! _identity_check_mode; then
    log FAIL $subject 'COMPUTER_NAME was not loaded, so the key would have no title — this is a bug in bin/provision or modules/inputs.zsh'
    return 1
  fi

  # Report a list gh could not give.
  # Adding a key without knowing what is there could add it twice.
  local remedy='check the login with gh auth status --hostname github.com, then re-run'
  local state
  local -i code=0
  # idiom: in `a || b`, $? is still a's status when b runs, and a plain
  # assignment from $(...) has the status of the command inside.
  state=$(_identity_register_check $gh $type $pub) || code=$?
  if (( code == 2 )); then
    log FAIL $subject "$state — $remedy"
    return 1
  fi

  # Converge.
  converge $subject registered $remedy \
    _identity_register_check _identity_register_apply _identity_register_verify \
    $gh $type $pub $name
}

# The three registration steps. Each runs in a subshell and receives
# <gh> <type> <public key file> <title>.

# Prints the registration's state. Returns 0 when GitHub lists the key with
# this type, 1 when it does not, and 2 when gh could not list the keys.
_identity_register_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local gh=$1 type=$2 pub=$3 list
  if [[ ! -f $pub ]]; then
    print -r -- '~/.ssh/id_ed25519.pub does not exist yet'
    return 1
  fi
  if ! list=$(_identity_gh $gh ssh-key list 2>&1); then
    print -r -- "gh ssh-key list: ${list//$'\n'/; }"
    return 2
  fi
  # idiom: $(<file) is the file's contents, without a trailing newline.
  if _identity_key_listed $type "$(<$pub)" "$list"; then
    print -r -- registered
    return 0
  fi
  print -r -- 'not registered'
  return 1
}

# Adds the key with this type and the computer name as its title. gh asks
# nothing here, so its output is captured, and quoted only on failure.
_identity_register_apply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local gh=$1 type=$2 pub=$3 name=${4:-} output
  if output=$(_identity_gh $gh ssh-key add $pub --type $type --title $name 2>&1); then
    print -r -- registered
  else
    local -i rc=$?
    print -r -- "gh ssh-key add: ${output:-exited $rc}"
    return $rc
  fi
}

# Prints the state found. Returns 0 only when GitHub lists the key.
_identity_register_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _identity_register_check "$@"
}

# _identity_key_listed <type> <public key line> <gh ssh-key list output>
# Returns 0 when a line of the list has this type and the same key type and
# key text as the public key. Titles and key comments are ignored.
_identity_key_listed() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: ${=2} splits the value into words at blanks.
  local -a want=( ${=2} ) fields words
  local line
  (( $#want >= 2 )) || return 1
  for line in "${(@f)3}"; do
    # The fields are title, key, added, ID and type.
    fields=( "${(@ps:\t:)line}" )
    (( $#fields == 5 )) || continue
    [[ $fields[5] == "$1" ]] || continue
    words=( ${=fields[2]} )
    (( $#words >= 2 )) || continue
    [[ $words[1] == "$want[1]" && $words[2] == "$want[2]" ]] && return 0
  done
  return 1
}

# _identity_gh <gh> <gh argument>...
# Runs one gh command that is captured and returns its status. gh reads
# nothing from the terminal, asks nothing, and adds no notice about a new
# release to the output.
# idiom: NAME=value before a command sets the variable for that command
# only.
_identity_gh() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local gh=$1
  shift
  GH_PROMPT_DISABLED=1 GH_NO_UPDATE_NOTIFIER=1 $gh "$@" </dev/null
}

# The git identity file item. Returns 0, or 1 after a FAIL.
# The text is filled in before converge, so a template that cannot be
# filled writes nothing, in check mode too.
_identity_git_file() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local subject='~/.config/git/identity' file=$HOME/.config/git/identity
  local template=$DOTFILES_DIR/templates/git-identity.tmpl
  local remedy='~/.config/git must be a folder outside the repository that you can write to; fix it, then re-run'
  local key

  # Make sure the values were loaded.
  # In check mode a key may simply be missing from .env. In a normal run
  # the inputs stage has set both, so a missing one is a bug.
  for key in GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL; do
    # idiom: ${+name} is 1 when name is set and 0 when it is not. The array
    # is tested before its subscript, which NO_UNSET would refuse.
    if ! (( ${+INPUTS} )) || ! (( ${+INPUTS[$key]} )) || [[ -z ${INPUTS[$key]} ]]; then
      if _identity_check_mode; then
        log NOTE $subject "checked once $key is set in .env"
        return 0
      fi
      log FAIL $subject "$key was not loaded — this is a bug in bin/provision or modules/inputs.zsh"
      return 1
    fi
  done

  # Read the template.
  # idiom: the zsh/mapfile module exposes files as the associative array
  # mapfile, keyed by path. Unlike $(<file), it keeps the final newline.
  if [[ ! -f $template || ! -r $template ]]; then
    log FAIL $subject 'templates/git-identity.tmpl is missing — restore it with git checkout -- templates/git-identity.tmpl, then re-run'
    return 1
  fi
  zmodload zsh/mapfile
  local text=${mapfile[$template]}

  # Fill it in.
  if ! _identity_render "$text" ${INPUTS[GIT_AUTHOR_NAME]} ${INPUTS[GIT_AUTHOR_EMAIL]} $HOME/.ssh/id_ed25519.pub; then
    log FAIL $subject "$REPLY is left after filling templates/git-identity.tmpl, which may hold only {{GIT_AUTHOR_NAME}}, {{GIT_AUTHOR_EMAIL}} and {{SIGNING_KEY}} — fix the template, or the value in .env, then re-run"
    return 1
  fi
  text=$REPLY

  # Converge.
  converge $subject 'up to date' $remedy \
    _identity_git_file_check _identity_git_file_apply _identity_git_file_verify \
    $file $text $DOTFILES_DIR
}

# _identity_render <template> <name> <email> <signing key path>
# Puts the filled template into $REPLY and returns 0. Returns 1 with the
# first placeholder left over in $REPLY. The name goes in last, so a {{ in
# a name is left over rather than filled.
_identity_render() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local text=$1

  # Fill in each placeholder.
  # idiom: ${var//pattern/repl} replaces every match. The braces are
  # escaped so the pattern matches them as characters. A value from a
  # parameter is put in as it is: nothing inside it is expanded or run.
  _identity_quote $4
  text=${text//\{\{SIGNING_KEY\}\}/$REPLY}
  _identity_quote $3
  text=${text//\{\{GIT_AUTHOR_EMAIL\}\}/$REPLY}
  _identity_quote $2
  text=${text//\{\{GIT_AUTHOR_NAME\}\}/$REPLY}

  # Refuse anything left over.
  # The FAIL names the first one, cut at its }} or at the end of its line.
  # idiom: ${text#*'{{'} removes the shortest start that ends in {{, and
  # ${rest%%'}}'*} the longest end that starts with }}.
  if [[ $text == *'{{'* ]]; then
    local rest=${text#*'{{'}
    rest=${rest%%'}}'*}
    REPLY="{{${rest%%$'\n'*}}}"
    return 1
  fi
  REPLY=$text
}

# _identity_quote <value>
# Puts the value into $REPLY as a git config quoted string: inside double
# quotes, with a backslash before every backslash and every double quote.
# Unquoted, a # or ; in a name would start a comment and cut the name off.
_identity_quote() {
  emulate -L zsh
  # idiom: in ${v//\\/\\\\}, the pattern \\ is one backslash and the
  # replacement \\\\ is two.
  local value=${1//\\/\\\\}
  REPLY="\"${value//\"/\\\"}\""
}

# The three identity file steps. Each runs in a subshell and receives
# <file> <text> <checkout>.

# Prints the file's state. Returns 0 only when it holds exactly the text.
_identity_git_file_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local file=$1 text=$2 repo=$3
  if _identity_in_repo ${file:h} $repo; then
    print -r -- '~/.config/git leads into the repository'
    return 1
  fi
  # idiom: -e follows symlinks and so misses a dangling one; -L catches it.
  if [[ ! -e $file && ! -L $file ]]; then
    print -r -- missing
    return 1
  fi
  if [[ -d $file ]]; then
    print -r -- 'a folder'
    return 1
  fi
  zmodload zsh/mapfile
  # Quoted, so the content is compared as text, not as a pattern.
  if [[ -f $file && ${mapfile[$file]} == "$text" ]]; then
    print -r -- 'up to date'
    return 0
  fi
  print -r -- 'out of date'
  return 1
}

# Writes the text to a temporary file beside the target, then renames it
# over the target. A rename replaces the file in one step, so an
# interrupted write leaves the old file, never half a file.
_identity_git_file_apply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local file=$1 text=$2 repo=$3
  local tmp=$file.tmp

  # Refuse.
  # Written into the repository, the file would show in git status. A
  # rename onto a folder would put the file inside it.
  if _identity_in_repo ${file:h} $repo; then
    print -r -- '~/.config/git leads into the repository, left untouched'
    return 1
  fi
  if [[ -d $file ]]; then
    print -r -- 'found a folder, left untouched'
    return 1
  fi

  # Create the folder.
  mkdir -p -- ${file:h} || return 1

  # Write, then rename.
  # idiom: { try } always { finally }. The always block runs however the
  # try block ends, so the temporary file never outlives this function.
  {
    # idiom: print -rn prints without a trailing newline; the text already
    # ends with one.
    print -rn -- "$text" > $tmp || return 1
    mv -f -- $tmp $file || return 1
  } always {
    rm -f -- $tmp
  }
  print -r -- written
}

# Prints the state found. Returns 0 only when the file holds the text.
_identity_git_file_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _identity_git_file_check "$@"
}

# _identity_in_repo <path> <checkout>
# Returns 0 when the path, with every symlink resolved, is the checkout or
# lies inside it.
_identity_in_repo() {
  emulate -L zsh
  # idiom: :A makes a path absolute and resolves every symlink in it.
  local target=${1:A} repo=${2:A}
  # Quoted, so the checkout's path is matched as text, not as a pattern.
  [[ $target == "$repo" || $target == "$repo"/* ]]
}

# The effective git values: for each setting the run owns, the file git
# takes it from. Returns 0, or 1 after a FAIL.
_identity_git_values() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local git identity=$HOME/.config/git/identity shared=$HOME/.config/git/config

  # Find git.
  if ! git=$(whence -p -- $DOTFILES_GIT); then
    log FAIL git "not found (looked for '$DOTFILES_GIT') — check that the Brewfile lists git, then re-run"
    return 1
  fi

  # Ask git, one setting at a time.
  local key
  local -i failed=0
  for key in user.name user.email user.signingkey; do
    _identity_git_value $git $key $identity || failed=1
  done
  for key in gpg.format commit.gpgsign; do
    _identity_git_value $git $key $shared || failed=1
  done
  return $failed
}

# _identity_git_value <git> <key> <owning file>
# One line for one setting: OK when git takes it from the owning file, a
# FAIL when another file sets it, and a FAIL when nothing does. In check
# mode an unset setting is a NOTE instead, because the run has not written
# it yet. Returns 0, or 1 after a FAIL.
# The OK line names the file, not the value. The FAIL line shows the value,
# because the user needs it to find the line to remove.
_identity_git_value() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local git=$1 key=$2 owner=$3 output
  local -i rc=0

  # Ask git.
  # -C / runs git as if started in /, so no repository's own config takes
  # part. git prints scope, origin and value, separated by tabs, and exits
  # 1 with nothing printed when no file sets the key.
  output=$($git -C / config --show-scope --show-origin --get $key 2>&1) || rc=$?

  # Report a setting no file sets.
  if (( rc == 1 )) && [[ -z $output ]]; then
    if _identity_check_mode; then
      log NOTE $key 'checked once the run has written it'
      return 0
    fi
    log FAIL $key 'not set by any file — check that ~/.config/git/config links into the repo and includes ~/.config/git/identity, then re-run'
    return 1
  fi
  if (( rc != 0 )); then
    log FAIL $key "git config: ${output//$'\n'/; } — fix what git reports, then re-run"
    return 1
  fi

  # Split the answer.
  # idiom: (ps:\t:) splits at tabs. A value that holds a tab is joined back
  # by (pj:\t:), which joins with a tab.
  local -a fields=( "${(@ps:\t:)output}" )
  if (( $#fields < 3 )); then
    log FAIL $key "git config answered '${output//$'\n'/; }', not a scope, an origin and a value — run git config --show-scope --show-origin --get $key, check what it prints, then re-run"
    return 1
  fi
  local origin=$fields[2] value=${(pj:\t:)fields[3,-1]}

  # Compare the origin.
  # idiom: ${(D)name} rewrites a leading $HOME as ~.
  if [[ $origin == "file:$owner" ]]; then
    log OK $key "${(D)owner} — verified"
    return 0
  fi
  local where=${origin#file:}
  log FAIL $key "'${value//$'\n'/; }' from ${(D)where} overrides ${(D)owner} — remove it from that file, then re-run"
  return 1
}
