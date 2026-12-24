#!/usr/bin/env bash
set -euo pipefail
source ~/.config/rex/setup-helpers.sh "$@"

tab test "$ROOT/packages/app" >/dev/null
run_in "$(tab claude)" start-claude-with-handover-support
tab zsh >/dev/null
