---
name: sesh
description: Open the Rex session picker. Only when the user types /sesh.
disable-model-invocation: true
allowed-tools: Bash(~/.config/scripts/sesh)
---

The UserPromptSubmit hook `sesh/hook.py` normally handles `/sesh` before it reaches you. You only see this if it didn't run.

Run `~/.config/scripts/sesh`. If it fails, reply with its error. Otherwise reply with just "Opened the session picker."
