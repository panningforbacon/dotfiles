# zsh interactive startup file: runs in every new interactive shell.
# Startup files reference: https://zsh.sourceforge.io/Doc/Release/Files.html
#
# Homebrew is already on PATH: .zprofile runs first. The order below
# matters. mise goes first, so its Node and Python come ahead of
# Homebrew's. Plugins load before the prompt, so none can override it.
# zoxide goes last, as its documentation asks.

eval "$(mise activate zsh)"

source "$HOMEBREW_PREFIX/opt/antidote/share/antidote/antidote.zsh"
antidote load

eval "$(starship init zsh)"

eval "$(zoxide init zsh)"
