#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="$DOTFILES_DIR/logs"
LOG_FILE="$LOG_DIR/bootstrap-$(date '+%Y%m%d-%H%M%S').log"
PROFILE=""
FAILED_STEPS=()

mkdir -p "$LOG_DIR"
exec > >(tee -a "$LOG_FILE") 2>&1
echo "Logging this run to $LOG_FILE"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --config)
      PROFILE="${2:?Missing value for --config}"
      shift 2
      ;;
    *)
      echo "Usage: $0 --config work|personal"
      exit 1
      ;;
  esac
done

if [[ -z "$PROFILE" ]]; then
  echo "Usage: $0 --config work|personal"
  exit 1
fi

install_homebrew() {
  if ! command -v brew >/dev/null 2>&1; then
    echo "Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi
}

# So it can use brew before it's in the PATH
setup_brew_shellenv() {
  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [[ -x /usr/local/bin/brew ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
  fi
}

run_brewfile() {
  local name="$1"
  local file="$DOTFILES_DIR/Brewfile.$name"

  if [[ ! -f "$file" ]]; then
    echo "Missing Brewfile: $file"
    exit 1
  fi

  echo "Installing $name packages..."
  if ! brew bundle --file="$file"; then
    echo "WARNING: Some $name packages failed to install; continuing bootstrap."
    FAILED_STEPS+=("$name packages")
  fi
}

clone_repos() {
  local name="$1"
  local file="$DOTFILES_DIR/repos.$name"

  if [[ ! -f "$file" ]]; then
    echo "Missing repos file: $file"
    exit 1
  fi

  while read -r url folder; do
    [[ -z "$url" || "$url" == \#* ]] && continue
    if [[ -z "$folder" ]]; then
      folder=$(basename "$url" .git)
    fi
    if [[ -d ~/projects/"$folder" ]]; then
      echo "  Skipping $folder (already exists)"
    else
      echo "  Cloning $folder"
      git clone "$url" ~/projects/"$folder"
    fi
  done < "$file"
}

install_homebrew
setup_brew_shellenv

run_brewfile base
run_brewfile "$PROFILE"

echo "Linking dot files..."
stow -d "$DOTFILES_DIR" */

echo "Installing TPM (Tmux Plugin Manager)..."
if [[ ! -d ~/.tmux/plugins/tpm ]]; then
  git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
fi

echo "Installing tmux plugins..."
if ! ~/.tmux/plugins/tpm/bin/install_plugins; then
  echo "WARNING: Some tmux plugins failed to install; continuing bootstrap."
  FAILED_STEPS+=("tmux plugins")
fi

# Homebrew's nvm formula must be sourced before the nvm command is available.
export NVM_DIR="$HOME/.nvm"
mkdir -p "$NVM_DIR"
# shellcheck source=/dev/null
source "$(brew --prefix nvm)/nvm.sh"
nvm install --lts

echo "Changing Hammerspoon config path to ~/.config/hammerspoon/init.lua..."
defaults write org.hammerspoon.Hammerspoon MJConfigFile "~/.config/hammerspoon/init.lua"
# Load the config so hs.autoLaunch(true) registers Hammerspoon as a login item.
open -a Hammerspoon

echo "Setting MacOSdefaults"
defaults write com.apple.dock tilesize -int 24
defaults write com.apple.dock orientation -string right
defaults write com.apple.dock autohide -bool true
defaults write com.apple.finder AppleShowAllFiles -bool true
# This sets the default for folders that do not already have their own saved Finder view settings.
# Existing .DS_Store data can override it for specific folders.
defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"
# Prefer List view in macOS Open and Save file pickers.
defaults write NSGlobalDomain NSNavPanelFileListModeForOpenMode2 -int 1
defaults write NSGlobalDomain NSNavPanelFileLastListModeForOpenModeKey -int 1
killall Finder
# Fastest repeat rate and shortest delay available in the macOS UI.
defaults write -g KeyRepeat -int 2
defaults write -g InitialKeyRepeat -int 15
defaults write -g com.apple.mouse.scaling -float 0.875
# Hide Spotlight from the menu bar; Spotlight search remains available.
defaults write com.apple.Spotlight "NSStatusItem VisibleCC Item-0" -bool false

killall Dock 2>/dev/null || true
killall SystemUIServer 2>/dev/null || true
killall cfprefsd 2>/dev/null || true

# Disable automatic appearance switching and ensure Dark Mode is enabled.
defaults write -g AppleInterfaceStyleSwitchesAutomatically -bool false
osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'

# Make F1–F12 act as standard function keys
defaults write -g com.apple.keyboard.fnState -bool true

# Turning off a macOS shortcut in System Settings doesn't free its keys: hammerspoon still can't
# bind them. So these are moved to keys nobody presses (Cmd+Ctrl+Opt+Shift+F17/F19/F20) and turned
# off, leaving Ctrl+Left/Right/Up free for Hammerspoon's window management.
move_symbolic_hotkey_out_of_the_way() {
  local id="$1" key_code="$2"
  local hyper_modifiers=1966080
  defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add "$id" "
    <dict>
      <key>enabled</key><false/>
      <key>value</key><dict>
        <key>parameters</key><array>
          <integer>65535</integer><integer>$key_code</integer><integer>$hyper_modifiers</integer>
        </array>
        <key>type</key><string>standard</string>
      </dict>
    </dict>"
}
move_symbolic_hotkey_out_of_the_way 32 64 # Mission Control (was Ctrl+Up) -> F17
move_symbolic_hotkey_out_of_the_way 79 80 # Move left a space (was Ctrl+Left) -> F19
move_symbolic_hotkey_out_of_the_way 81 90 # Move right a space (was Ctrl+Right) -> F20
# Applies the shortcut changes now instead of after the next login.
/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u

# Press and hold for VScode
defaults write com.microsoft.VSCode ApplePressAndHoldEnabled -bool false

echo "Installing my VS Code extension..."
if ! "$DOTFILES_DIR/vscode/.config/vscode/review-order/install.sh"; then
  echo "WARNING: The Review Order extension failed to install; continuing bootstrap."
  FAILED_STEPS+=("Review Order extension")
fi

echo "Applying Rex settings and themes..."
if ! "$DOTFILES_DIR/rex/.config/rex/apply-settings.sh"; then
  echo "WARNING: Some Rex settings failed to apply; continuing bootstrap."
  FAILED_STEPS+=("Rex settings")
fi

echo "Installing Rex's terminal type..."
if ! rex terminfo setup; then
  echo "WARNING: Rex's terminal type failed to install; continuing bootstrap."
  FAILED_STEPS+=("Rex terminal type")
fi

echo "Disabling Chrome password manager in favour of Bitwarden..."
sudo mkdir -p /Library/Managed\ Preferences
sudo tee /Library/Managed\ Preferences/com.google.Chrome.plist >/dev/null <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>PasswordManagerEnabled</key>
    <false/>
    <key>PasswordManagerPasskeysEnabled</key>
    <false/>
</dict>
</plist>
EOF

# Maccy
# Shortcut Hyper + h
defaults write org.p0deje.Maccy KeyboardShortcuts_popup -string '{"carbonKeyCode":4,"carbonModifiers":6912}'
defaults write org.p0deje.Maccy popupPosition -string center
defaults write org.p0deje.Maccy ignoredApps -array "com.bitwarden.desktop"
defaults write org.p0deje.Maccy pasteByDefault -bool true
defaults write org.p0deje.Maccy popupScreen -int 0
defaults write org.p0deje.Maccy previewDelay -int 99999
defaults write org.p0deje.Maccy showFooter -bool false
defaults write org.p0deje.Maccy searchVisibility -string duringSearch
defaults write org.p0deje.Maccy searchMode -string fuzzy
defaults write org.p0deje.Maccy showTitle -bool false

killall cfprefsd
killall Maccy 2>/dev/null
open -a Maccy

# Cleanshot
defaults write pl.maketheweb.cleanshotx afterScreenshotActions -array "1"
defaults write pl.maketheweb.cleanshotx afterVideoActions -array "2"
defaults write pl.maketheweb.cleanshotx annotateLastTextSize -int 30
defaults write pl.maketheweb.cleanshotx captureWindowShadow -int 0
defaults write pl.maketheweb.cleanshotx captureWithoutDesktopIcons -int 1
defaults write pl.maketheweb.cleanshotx doNotDisturbWhileRecording -int 1
defaults write pl.maketheweb.cleanshotx exportPath -string "$HOME/Downloads"
defaults write pl.maketheweb.cleanshotx highlightClicks -int 1
defaults write pl.maketheweb.cleanshotx keyboardOverlayDisplayAll -int 1
defaults write pl.maketheweb.cleanshotx mediaNameTemplate -array "%y" "-" "%m" "-" "%d" " at " "%H" "." "%M" "." "%S"
defaults write pl.maketheweb.cleanshotx playSounds -int 0
defaults write pl.maketheweb.cleanshotx rememberRecordingArea -int 1
defaults write pl.maketheweb.cleanshotx showKeystrokes -int 1
defaults write pl.maketheweb.cleanshotx windowBackgroundPadding -int 0
defaults write pl.maketheweb.cleanshotx activationKey -string "A685DF11-23BA41C4-BF1F25B9-FB8F6C78"

killall "CleanShot X" 2>/dev/null
sleep 2
open "/Applications/CleanShot X.app"

echo "Creating Obsidian folder..."
mkdir -p ~/obsidian-sync

echo "Cloning repos..."
mkdir -p ~/projects
clone_repos base
clone_repos "$PROFILE"

echo "Bootstrap complete."

if (( ${#FAILED_STEPS[@]} > 0 )); then
  echo
  echo "Bootstrap completed with failures:"
  printf '  - %s\n' "${FAILED_STEPS[@]}"
  echo "Re-run this command later to retry them; already completed work will be skipped."
  exit 1
fi
