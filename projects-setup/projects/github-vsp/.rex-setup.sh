#!/usr/bin/env bash
set -euo pipefail
source ~/.config/rex/setup-helpers.sh "$@"

run_in "$FIRST_PANE" "cd $ROOT/wfe/app"
type_in "$FIRST_PANE" "VSP_API_TARGET=https://bleeding-edge.dev.voxsmart.ai pnpm start"
run_in "$(split "$FIRST_PANE" right)" "nvim tfe/app/local-config/jdbc.properties"
type_in "$(split "$FIRST_PANE" below "$ROOT/wfe/app")" "pnpm start"

tab test "$ROOT/wfe/app" >/dev/null
claude_pane=$(tab claude)
run_in "$claude_pane" start-claude-with-handover-support
split "$claude_pane" right >/dev/null
tab zsh >/dev/null
tab e2e >/dev/null
