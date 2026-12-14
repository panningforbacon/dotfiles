# Brewfile: every package and app this Mac gets, with the manual steps each
# one needs after the run.
#
# The run installs and upgrades everything here with brew bundle. Adding a
# package is one line. Nothing installed outside this file is removed.
#
# Out of scope: mas entries (Mac App Store apps) and vscode entries (VS Code
# extensions). Mac App Store apps are not managed here, and VS Code Settings
# Sync owns extensions. Nothing enforces this rule.
#
# Before the run: close the apps below. Homebrew quits a running app
# when it upgrades it, then reopens it.
#
# After the run:
#   1. Sign in to iCloud in System Settings.
#   2. Work through the note above each app below.

# Command-line tools.

brew "git"

# Used by the run to log you in to GitHub and register this Mac's SSH key.
# It keeps its login token in the Keychain.
brew "gh"

# Owns Python packages, virtual environments and Python CLI tools. It uses
# the interpreters from mise and never downloads its own.
brew "uv"

# Installed, but not made the login shell. The login shell stays macOS's
# /bin/zsh, and the scripts in this repo run /bin/zsh.
brew "zsh"
brew "starship"
brew "antidote"
brew "zoxide"
brew "neovim"

# Runtime manager. Owns the Node and Python interpreters.
brew "mise"

# Apps.

cask "ghostty"

# After the run: sign in to VS Code and turn on Settings Sync, which owns
# its settings, keybindings and extensions.
cask "visual-studio-code"

# After the run: open Docker Desktop and complete its first launch, which
# asks for your approval.
cask "docker-desktop"

# After the run: sign in to Chrome.
cask "google-chrome"
cask "duckduckgo"

# After the run: sign in to Spotify.
cask "spotify"

# After the run: sign in to Microsoft Office.
# A large download. Its installer needs root, so Homebrew asks for the admin
# password while installing it.
cask "microsoft-office"

# After the run: sign in to Bitwarden.
cask "bitwarden"

# After the run: sign in to Notion.
cask "notion"

# After the run: grant Rectangle Accessibility in System Settings, Privacy &
# Security.
cask "rectangle"

# After the run: grant Bartender Accessibility and Screen Recording in System
# Settings, Privacy & Security, then enter its license.
cask "bartender"

cask "claude-code"