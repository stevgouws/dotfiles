"""Runs a check command on an interval until it passes or fails, then prints one JSON line and exits.

Usage: python3 -I wait_for.py [--interval SECONDS] [--max-hours HOURS] [--state STATE] [--note NOTE] -- <check command...>

The check command's exit code says what happened:
  0      done: what we were waiting for has happened
  1      not yet: check again after the interval
  other  failed: it won't happen, e.g. the release run failed

The JSON line has "state" ("done", "failed" or "timeout") and "output", the check's last output.

Shows --state and --note in the tmux session picker while it waits, and "me-attention" with the same
note if it fails or times out - see ~/.config/scripts/claude-state. On "done" the state stays, because Claude still has the follow-up
to do and clears it afterwards.
"""

import argparse
import json
import os
import subprocess
import time

CLAUDE_STATE_SCRIPT = os.path.expanduser("~/.config/scripts/claude-state")
NOT_YET = 1


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--interval", type=int, default=120)
    parser.add_argument("--max-hours", type=float, default=24)
    parser.add_argument("--state", choices=["w-review", "w-changes", "w-reply", "w-deploy", "w-release", "w-merge", "w"], default="w")
    parser.add_argument("--note", default="")
    parser.add_argument("check", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    check = args.check[1:] if args.check[:1] == ["--"] else args.check
    if not check:
        parser.error("give the check command after --")

    set_picker_state("set", args.state, args.note)
    deadline = time.time() + args.max_hours * 60 * 60
    output = ""

    while time.time() < deadline:
        result = subprocess.run(check, capture_output=True, text=True)
        output = (result.stdout.strip() or result.stderr.strip())[-2000:]
        if result.returncode == 0:
            report("done", output)
            return
        if result.returncode != NOT_YET:
            set_picker_state("set", "me-attention", f"{args.note} failed".strip())
            report("failed", output)
            return
        time.sleep(args.interval)

    set_picker_state("set", "me-attention", f"{args.note} timed out".strip())
    report("timeout", output)


def report(state, output):
    print(json.dumps({"state": state, "output": output}))


def set_picker_state(*args):
    """Best effort: the picker glyph is a nice-to-have, so a missing script or tmux is ignored."""
    try:
        subprocess.run([CLAUDE_STATE_SCRIPT, *args], check=False, capture_output=True)
    except OSError:
        pass


if __name__ == "__main__":
    main()
