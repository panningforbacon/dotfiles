#!/bin/zsh -f
# modules/dotfiles.zsh: the dotfiles stage.
# Sourced by bin/provision; not executed on its own.
#
# Each regular file under the repo's home/ folder is one item, linked to the
# same relative path under the home folder. The link holds the file's full
# path in the checkout. The module holds no file list: a file added under
# home/ is linked on the next run. Finder's .DS_Store files and git's
# .gitkeep placeholders are not config files and are skipped.
# A file or link in the way is renamed to <name>.bak-<date-time>, never
# deleted. A folder in the way, or anything else where a parent folder
# belongs, is left untouched and fails the item. No link is ever removed, so
# a file deleted from home/ leaves its link behind. Nothing here needs root.
# The stage also reads the account's login shell. That is a check, not an
# item: the stage never changes the login shell, and anything but /bin/zsh
# fails the stage with the command that fixes it.
#
# at source: loads zsh/datetime and the zstat builtin; defines
#   DOTFILES_DSCL and the functions; runs nothing.
# calls:
#   mod_dotfiles_run
#   ├── _dotfiles_now
#   ├── _dotfiles_sources
#   ├── _dotfiles_item
#   └── _dotfiles_login_shell
#       ├── _dotfiles_probe_shell
#       └── _dotfiles_shell_state
#   passed by name to converge: _dotfiles_check, _dotfiles_apply and
#   _dotfiles_verify, which all classify the target with _dotfiles_state
# outside: log_start, log, log_finish, converge.
# contract: mod_dotfiles_run returns 0 when no item failed and the login
#   shell is /bin/zsh, 1 otherwise. Helpers answer through $REPLY or $reply.
# globals: defines and reads DOTFILES_DSCL; reads DOTFILES_DIR and HOME.

# Provides strftime and $EPOCHSECONDS, for the backup names.
zmodload zsh/datetime
# idiom: zmodload -F loads only the named features of a module. b:zstat is
# the zstat builtin, which reads a link's text without starting a process.
# Loading all of zsh/stat would also define a builtin named stat.
zmodload -F zsh/stat b:zstat

# The directory service tool, which reads the login shell from the account
# record. Tests point this at a stand-in.
# idiom: ${name:-word} expands to word when name is unset or empty.
# idiom: typeset -g declares a global, even if this file is sourced from
# inside a function, as bin/provision does.
typeset -g DOTFILES_DSCL=${DOTFILES_DSCL:-/usr/bin/dscl}

mod_dotfiles_run() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  log_start dotfiles
  local home=$DOTFILES_DIR/home
  local -i failed=0

  # Refuse a missing home/ folder.
  # Without this test a deleted folder would read as nothing to link.
  # idiom: [[ -d path ]] is true for a folder, following symlinks.
  if [[ ! -d $home ]]; then
    log FAIL Dotfiles 'home/ is missing — restore it (git status shows what changed), then re-run'
    failed=1
  else
    # Converge.
    # One stamp for the whole stage, so every backup from one run shares it.
    _dotfiles_now; local stamp=$REPLY
    _dotfiles_sources $home
    local file
    for file in $reply; do
      _dotfiles_item $home $file $stamp || failed=1
    done
  fi

  # Check the login shell.
  # Runs after a missing home/ too, so one run reports both.
  _dotfiles_login_shell || failed=1

  log_finish
  return $failed
}

# Private helpers.

# The time for backup names. Tests replace this function to fix the time.
_dotfiles_now() {
  emulate -L zsh
  # idiom: strftime -s NAME stores the formatted time in NAME instead of
  # printing it.
  strftime -s REPLY '%Y%m%d-%H%M%S' $EPOCHSECONDS
}

# _dotfiles_sources <home>
# Every regular file under home, at any depth, sorted, into $reply.
_dotfiles_sources() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: **/ matches any depth of folders, without following symlinked
  # folders. Glob qualifiers: (N) no error when nothing matches, (D) also
  # match names that start with a dot, (.) regular files only, which leaves
  # out symlinks.
  local -a files=( $1/**/*(ND.) )
  # idiom: ${array:#pattern} drops every element the pattern matches.
  # (a|b) inside a pattern matches either name.
  reply=( ${files:#*/(.DS_Store|.gitkeep)} )
}

# _dotfiles_item <home> <file> <stamp>
# Converges one link, then logs the WARN for a backup it made. Returns
# converge's status.
_dotfiles_item() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local home=$1 source=$2 stamp=$3
  # idiom: ${name#pattern} removes the shortest match at the start.
  local rel=${source#$home/}
  local target=$HOME/$rel
  local backup=$target.bak-$stamp
  # Log lines show ~/… and never the account name.
  # idiom: ${(D)name} rewrites a leading $HOME as ~.
  local shown=${(D)target}

  # Note a backup that already exists.
  # A backup that appears during converge was made by this item. The apply
  # runs in a subshell and cannot log, so the WARN is logged here, after the
  # item's own line. It is logged after a FAIL too: a renamed file is never
  # left unreported.
  local -i had_backup=0
  # idiom: -e follows symlinks and so misses a dangling one; -L catches it.
  [[ -e $backup || -L $backup ]] && had_backup=1

  # Converge.
  local -i rc=0
  converge $shown linked 'move aside what is in the way, then re-run' \
    _dotfiles_check _dotfiles_apply _dotfiles_verify $source $target $backup \
    || rc=1

  # Report the backup.
  if (( ! had_backup )) && [[ -e $backup || -L $backup ]]; then
    local what=file
    [[ -L $backup ]] && what=link
    log WARN $shown "existing $what backed up to ${(D)backup}"
  fi
  return $rc
}

# _dotfiles_state <source> <target>
# Classifies the target, into $reply: a kind, then a detail.
#   linked    a link whose text is the source path
#   missing   nothing there
#   file      anything but a folder or a link; it is backed up
#   link      a link to anything else, detail its text; it is backed up
#   dangling  a link to nothing, detail its text; it is backed up
#   folder    a folder; left untouched
#   parent    detail is a parent path that is not a folder; left untouched
#   inrepo    detail is a parent path that leads into the checkout; left
#             untouched, or the apply would move the repo's own file
# Parents are tested from the top down, before the target itself.
_dotfiles_state() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local source=$1 target=$2 parent=$HOME part
  local rel=${target#$HOME/}
  # idiom: :A makes a path absolute and resolves every symlink in it.
  local repo=${DOTFILES_DIR:A}

  # Parents.
  # idiom: :h drops the last path component, like dirname, and gives . for
  # a bare name. (s:/:) then splits the value at each slash.
  local -a parts=( ${(s:/:)rel:h} )
  for part in ${parts:#.}; do
    parent=$parent/$part
    if [[ -L $parent ]]; then
      # A symlink to a folder is followed, unless it leads into the
      # checkout.
      if [[ ! -d $parent ]]; then
        reply=( parent ${(D)parent} ); return
      fi
      if [[ ${parent:A} == $repo || ${parent:A} == $repo/* ]]; then
        reply=( inrepo ${(D)parent} ); return
      fi
    elif [[ -e $parent ]]; then
      if [[ ! -d $parent ]]; then
        reply=( parent ${(D)parent} ); return
      fi
    else
      # The rest is missing and the apply creates it.
      break
    fi
  done

  # The target.
  if [[ -L $target ]]; then
    local -a text
    # idiom: zstat -L reads the link itself, not what it points to. +link
    # selects the link's text; -A puts it in an array.
    zstat -L -A text +link -- $target
    if [[ $text[1] == $source ]]; then
      reply=( linked '' )
    elif [[ -e $target ]]; then
      reply=( link ${(D)text[1]} )
    else
      reply=( dangling ${(D)text[1]} )
    fi
  elif [[ -d $target ]]; then
    reply=( folder '' )
  elif [[ -e $target ]]; then
    reply=( file '' )
  else
    reply=( missing '' )
  fi
}

# _dotfiles_check <source> <target> <backup>
# Prints the observed state; returns 0 only when the target is linked.
_dotfiles_check() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _dotfiles_state $1 $2
  # idiom: (pattern) with both parentheses is the full form of a case label.
  case $reply[1] in
    (linked)   print -r -- linked; return 0 ;;
    (missing)  print -r -- missing ;;
    (file)     print -r -- 'file in the way' ;;
    (link)     print -r -- "link to $reply[2]" ;;
    (dangling) print -r -- "dangling link to $reply[2]" ;;
    (folder)   print -r -- 'folder in the way' ;;
    (parent)   print -r -- "$reply[2] is not a folder" ;;
    (inrepo)   print -r -- "$reply[2] leads into the repository" ;;
  esac
  return 1
}

# _dotfiles_apply <source> <target> <backup>
# Refuses in its own words what it leaves untouched. Otherwise creates the
# parent folders, renames what is in the way, and links.
_dotfiles_apply() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local source=$1 target=$2 backup=$3

  # Refuse.
  # The check's state does not reach this subshell, so it is read again.
  _dotfiles_state $source $target
  local kind=$reply[1] detail=$reply[2]
  case $kind in
    (folder) print -r -- 'found a folder, left untouched'; return 1 ;;
    (parent) print -r -- "$detail is not a folder, left untouched"; return 1 ;;
    (inrepo) print -r -- "$detail leads into the repository, left untouched"; return 1 ;;
    (linked) print -r -- linked; return 0 ;;
  esac

  # Create the parent folders.
  # -p: real folders, created only where missing; a symlinked parent is
  # followed.
  mkdir -p -- ${target:h} || return 1

  # Back up.
  # Moved before linking: ln given a link to a folder would put the new
  # link inside that folder.
  # idiom: in [[ ]], the right side of == is a pattern; (a|b|c) matches any
  # of the three.
  if [[ $kind == (file|link|dangling) ]]; then
    if [[ -e $backup || -L $backup ]]; then
      print -r -- "${(D)backup} already exists, nothing moved"
      return 1
    fi
    mv -- $target $backup || return 1
  fi

  # Link.
  ln -s -- $source $target || return 1
  print -r -- linked
}

_dotfiles_verify() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  _dotfiles_check "$@"
}

# Logs one line. Returns 0 when the login shell is /bin/zsh, 1 after a FAIL.
# Check mode prints the same line, because this only reads. The shell is
# never changed here: chsh asks for the account password, and a new Mac
# already uses /bin/zsh.
_dotfiles_login_shell() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  local want=/bin/zsh subject='login shell'

  # Refuse output the parser does not know.
  # A guess here would report a shell nobody read.
  _dotfiles_probe_shell
  local raw=$REPLY
  if ! _dotfiles_shell_state "$raw"; then
    # idiom: ${var//pattern/repl} replaces every match; $'\n' is a newline.
    # The quoted output stays on one log line. $USER is printed as written,
    # so the line never shows the account name.
    log FAIL $subject "could not read it (got '${raw//$'\n'/; }') — run dscl . -read /Users/\$USER UserShell, check what it prints, then re-run"
    return 1
  fi

  # Compare.
  # Quoted, so the right side is compared as text, not as a pattern.
  if [[ $REPLY == "$want" ]]; then
    log OK $subject "$want — as required"
    return 0
  fi
  log FAIL $subject "$REPLY, expected $want — chsh -s $want, then re-run"
  return 1
}

# Sets REPLY to what dscl printed on stdout, or to nothing when it fails.
# The only place this module runs a command to read state. Reading the
# account record needs no root.
_dotfiles_probe_shell() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL
  # idiom: $USERNAME is set by zsh itself from the process's user ID, so it
  # does not depend on the environment the run was started from.
  # idiom: || runs when the assignment's command substitution fails.
  REPLY=$($DOTFILES_DSCL . -read /Users/$USERNAME UserShell 2>/dev/null) || REPLY=''
}

# _dotfiles_shell_state <dscl output>
# Sets REPLY to the login shell's path. Returns 1, with REPLY empty, for
# anything but one line of the form "UserShell: /path".
_dotfiles_shell_state() {
  emulate -L zsh; setopt NO_UNSET PIPE_FAIL EXTENDED_GLOB
  REPLY=''
  # idiom: local match keeps the backreference arrays out of the caller.
  local -a match mbegin mend
  # idiom: (#b) turns on backreferences: the text matched by each pair of
  # unquoted parentheses lands in $match. [^[:space:]]# matches any run of
  # characters that are not spaces or newlines, so a second line fails the
  # match. A [[ == ]] pattern must match the whole string.
  [[ $1 == (#b)'UserShell: '(/[^[:space:]]#) ]] || return 1
  REPLY=$match[1]
}
