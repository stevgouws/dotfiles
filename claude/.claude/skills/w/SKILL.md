---
name: w
description: Mark the session as waiting for something, e.g. a review, a reply or a deploy, with an optional note, so the tmux session picker and status bar show it. Only when the user types /w.
disable-model-invocation: true
argument-hint: "[review|reply|deploy|release|merge] [note]"
allowed-tools: Bash(~/.config/scripts/claude-state:*)
---

The UserPromptSubmit hook `m/hook.py` normally handles `/w` before it reaches you. You only see this if it didn't run.

What the user typed after it: $ARGUMENTS

- If the first word is `review`, `reply`, `deploy`, `release` or `merge`, run `~/.config/scripts/claude-state set w-<word> '<the rest>'`.
- Otherwise run `~/.config/scripts/claude-state set w '<everything typed>'`.

Then reply with one line saying what the session is marked as.
