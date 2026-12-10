# zsh login startup file: runs once in every login shell, before .zshrc.
# Startup files reference: https://zsh.sourceforge.io/Doc/Release/Files.html
#
# Puts Homebrew on PATH and sets the HOMEBREW_ variables. .zshrc runs after
# this file, so mise's Node and Python come ahead of Homebrew's on PATH.
#
# Then loads into the ssh agent every SSH key whose passphrase is in the
# Keychain, so git can sign without asking. macOS does not do this at
# login. It asks for nothing, and skips a key that is already loaded.
# Until bin/provision has stored a passphrase, ssh-add prints "No identity
# found in the keychain." here instead.

eval "$(/opt/homebrew/bin/brew shellenv zsh)"

[[ -S ${SSH_AUTH_SOCK:-} ]] && /usr/bin/ssh-add --apple-load-keychain -q
