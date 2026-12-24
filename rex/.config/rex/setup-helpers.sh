# Helpers for the .rex-setup.sh scripts, which `tx` runs to add tabs and panes to a new Rex session.
# Usage: source it with the script's own arguments, "$@": the session, the project root and the first pane.
# Nothing here takes focus, so the first tab stays selected.
SESSION="$1"
ROOT="$2"
FIRST_PANE="$3"

# tab <name> [folder]: adds a tab and prints its pane.
tab() {
  rex window new "$1" -s "$SESSION" -c "${2:-$ROOT}" --focus=false --json | jq -r '.block_ids[0]'
}

# split <pane> right|below [folder]: adds a pane next to another one and prints it.
split() {
  rex split -s "$SESSION" -b "$1" --split="$2" -c "${3:-$ROOT}" --focus=false --json | jq -r '.block_ids[0]'
}

# type_in <pane> <text>: types text at the pane's prompt without running it.
type_in() {
  rex send -s "$SESSION" -b "$1" "$2"
}

# run_in <pane> <command>
run_in() {
  type_in "$1" "$2"
  rex send-key -s "$SESSION" -b "$1" enter
}
