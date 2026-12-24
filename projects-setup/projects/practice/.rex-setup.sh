#!/usr/bin/env bash
set -euo pipefail
source ~/.config/rex/setup-helpers.sh "$@"

run_in "$(tab test)" "npx vitest"
run_in "$(tab claude)" start-claude-with-handover-support
tab zsh >/dev/null
run_in "$(tab node)" node
tab glob "$ROOT/glob" >/dev/null
