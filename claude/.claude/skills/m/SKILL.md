---
name: m
description: Mark the session as merged, with an optional note, or clear its state, in the tmux session picker and status bar. Only when the user types /m (or /mark). For waiting use /w, and for the user's move use /me.
disable-model-invocation: true
argument-hint: "[merged] [note]"
allowed-tools: Bash(~/.config/scripts/claude-state:*)
---

The UserPromptSubmit hook `m/hook.py` normally handles `/m` before it reaches you. You only see this if it didn't run.

What the user typed after it: $ARGUMENTS

- With `merged`, run `~/.config/scripts/claude-state set merged '<note>'`.
- With nothing, run `~/.config/scripts/claude-state clear`.
- With anything else, say that `/w` marks what the session is waiting for and `/me` marks the user's move.

Then reply with one line saying what the session is marked as, or that the mark is cleared.
