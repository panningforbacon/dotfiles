#!/bin/zsh -f
# Test helpers for code that calls sudo. Included by the specs; never by
# the program.
#
#   write_sudo_stub <dir>    writes <dir>/sudo, a stand-in for sudo
#   loop_state <pid>         prints running or gone
#
# The stand-in keeps all its state as files in <dir>:
#   calls    one line per call, holding its arguments
#   ticket   present while the ticket is valid; `-v` creates it
#   refuse   if present, `-v` prints sudo's retry notice and fails
#   stdin    `-v` copies one line of its stdin here when read-stdin exists
# `-n <command…>` runs the command when the ticket is valid. Without one it
# prints sudo's own message and fails, as real sudo does: -n never prompts.
# It uses builtins only, so it still runs when PATH is empty.

write_sudo_stub() {
  emulate -L zsh
  local dir=$1
  mkdir -p $dir
  print -r -- '#!/bin/zsh -f
dir=${0:A:h}
print -r -- "$*" >> $dir/calls
case "$*" in
  (-v)
    if [[ -e $dir/read-stdin ]]; then
      IFS= read -r line
      print -r -- "$line" > $dir/stdin
    fi
    if [[ -e $dir/refuse ]]; then
      print -u2 -r -- "Sorry, try again."
      exit 1
    fi
    : > $dir/ticket
    ;;
  (-n -v)
    [[ -e $dir/ticket ]] || exit 1
    ;;
  (-n\ *)
    if [[ ! -e $dir/ticket ]]; then
      print -u2 -r -- "sudo: a password is required"
      exit 1
    fi
    shift
    exec "$@"
    ;;
  (*)
    exit 64
    ;;
esac
exit 0' > $dir/sudo
  chmod +x $dir/sudo
}

# A process that has ended but not been collected shows state Z. It counts
# as gone: it runs nothing.
loop_state() {
  emulate -L zsh
  local state
  if [[ -n $1 ]] && state=$(ps -o stat= -p $1 2>/dev/null) && [[ $state != Z* ]]; then
    print -r -- running
  else
    print -r -- gone
  fi
}
