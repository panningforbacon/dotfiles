# zsh login startup file: runs once in every login shell, before .zshrc.
# Startup files reference: https://zsh.sourceforge.io/Doc/Release/Files.html
#
# Puts Homebrew on PATH and sets the HOMEBREW_ variables. .zshrc runs after
# this file, so mise's Node and Python come ahead of Homebrew's on PATH.

eval "$(/opt/homebrew/bin/brew shellenv zsh)"
