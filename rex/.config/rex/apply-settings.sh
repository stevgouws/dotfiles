#!/usr/bin/env bash
# Applies my Rex app settings and themes, which live in the app's preferences instead of init.lua.
# Opens Rex if it isn't running. Safe to run again.
set -euo pipefail

REX_PREFS=com.superlogical.rex
THEME_FILE="$HOME/.config/rex/wasp-dark"

# Rex has no command for these, so they're written to its preferences directly. That only sticks
# while the app is closed, because a running Rex saves its own copy over them when it quits.
skipped_closed_settings=false
if pgrep -xq Rex; then
  skipped_closed_settings=true
else
  # The session picker and tx need it to switch sessions.
  defaults write "$REX_PREFS" rex.client.remoteControl -bool true
  # Horizontal tabs at the bottom. Rex's toolbar.layout command can't do this: its "above" puts the tabs at the top.
  defaults write "$REX_PREFS" Workspace.tabStyle -string horizontal
  defaults write "$REX_PREFS" Workspace.tabBarEdge -string bottom
fi

open -a Rex

for _ in {1..30}; do
  client=$(rex client list --json 2>/dev/null |
    jq -r 'first(.clients[] | select(.info.kind == "app" and .info.platform == "macos" and .connection_state == "connected") | .client_id) // empty')
  [[ -n "$client" ]] && break
  sleep 1
done
if [[ -z "$client" ]]; then
  echo "Rex's app didn't connect to its server within 30 seconds." >&2
  exit 1
fi

set_setting() {
  rex -C "$client" do "client.setting.$1" "value=$2"
}

# Rex has no command that lists themes, so this reads the imported ones from its preferences. The
# key's dot is escaped because plutil would otherwise read it as a nested key.
theme_is_imported() {
  defaults export "$REX_PREFS" - | plutil -extract 'Workspace\.customThemes' raw -o - - 2>/dev/null |
    base64 -d | jq -e --arg name "$1" 'any(.[]; .name == $name)' >/dev/null
}

# Sends Alt so Option+B goes back a word instead of typing ∫. Option+3 then no longer types #.
set_setting terminal.keyboard.option sends_alt
set_setting interface.animation.style off
set_setting interface.tabs.color never
set_setting terminal.cursor.blink off
set_setting terminal.typography.font Menlo
set_setting terminal.typography.size 16
set_setting themes.light.palette "Merino Light"

# Importing again would add a second copy, so it's only imported the first time. Importing also selects it.
if theme_is_imported wasp-dark; then
  set_setting themes.dark.palette wasp-dark
else
  rex -C "$client" do client.theme.import "path=$THEME_FILE"
fi

# Exits with an error so bootstrap lists it under its failures, instead of the message scrolling past.
if $skipped_closed_settings; then
  echo "Rex was open, so Remote Control and tabs at the bottom were skipped. Quit Rex and run this again to apply them." >&2
  exit 1
fi
