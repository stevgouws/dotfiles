---
name: me
description: Mark the session as the user's move, by default something to review, with an optional note, so the tmux session picker and status bar show it. Only when the user types /me.
disable-model-invocation: true
argument-hint: "[review|attention] [note]"
allowed-tools: Bash(~/.config/scripts/claude-state:*)
---

The UserPromptSubmit hook `m/hook.py` normally handles `/me` before it reaches you. You only see this if it didn't run.

What the user typed after it: $ARGUMENTS

- If the first word is `review` or `attention`, run `~/.config/scripts/claude-state set me-<word> '<the rest>'`.
- Otherwise run `~/.config/scripts/claude-state set me-review '<everything typed>'`.

Then reply with one line saying what the session is marked as.
