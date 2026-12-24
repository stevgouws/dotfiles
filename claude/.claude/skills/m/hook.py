"""Shows the session's state in big letters, in the state's colour, when it changes. Runs for two hooks:

UserPromptSubmit: answers these commands without sending the prompt to the model. Sets the state with
~/.config/scripts/claude-state, so the session pickers and the tmux status bar show its glyph too.
  /w [what] [note]    waiting for something, e.g. `/w deploy` or `/w reply Alby`
  /me [what] [note]   the user's move: `/me` is something to review
  /m merged [note]    merged
  /m                  clears the state
`/mark` works like `/m`.

Stop: shows a state that was set some other way since the last time, e.g. by Claude or a background watcher.
"""

import importlib.util
import json
import os
import subprocess
import sys
from pathlib import Path

CLAUDE_STATE_SCRIPT = os.path.expanduser("~/.config/scripts/claude-state")
BIG_SCRIPT = Path(__file__).parent.parent / "big" / "big.py"
LIGHT_BLUE = "175;215;255"
# The state a command sets when the first word after it isn't one of its states.
DEFAULT_STATES = {"/w": "w", "/me": "me-review"}
RESET = "\033[0m"
# Braille blank: the terminal keeps lines holding it, where it would collapse truly empty ones.
PADDING = "\n".join(["⠀"] * 20)


def main():
    event = json.load(sys.stdin)
    if event.get("hook_event_name") == "Stop":
        announce_new_state()
    else:
        answer_command(event.get("prompt", ""))


def announce_new_state():
    announcement = take_announcement()
    if announcement:
        print(json.dumps({"systemMessage": big_letters(*announcement)}))


def answer_command(prompt):
    command, _, typed = prompt.strip().partition(" ")
    typed = typed.strip()
    if command in DEFAULT_STATES:
        set_state(*waiting_or_my_move(command, typed))
    elif command in ("/m", "/mark"):
        mark(typed)


def waiting_or_my_move(command, typed):
    """Returns the state and note, e.g. "/w reply Alby" is ("w-reply", "Alby") and "/w Alby" is ("w", "Alby")."""
    what, _, note = typed.partition(" ")
    state = f"{command[1:]}-{what}"
    if state in state_names():
        return state, note.strip()
    return DEFAULT_STATES[command], typed


def mark(typed):
    state, _, note = typed.partition(" ")
    if not state:
        subprocess.run([CLAUDE_STATE_SCRIPT, "clear"], check=False)
        stop_with(big_letters("cleared", LIGHT_BLUE) + PADDING)
        return
    if state != "merged":
        stop_with(f"\nUnknown state: {state}. Use /m merged, /m on its own to clear, /w for waiting or /me for your move.")
        return
    set_state(state, note.strip())


def state_names():
    return subprocess.run([CLAUDE_STATE_SCRIPT, "names"], capture_output=True, text=True).stdout.split()


def set_state(state, note):
    subprocess.run([CLAUDE_STATE_SCRIPT, "set", state, note], check=False)
    # There's no announcement outside tmux and Rex.
    announcement = take_announcement() or (state, LIGHT_BLUE, note)
    stop_with(big_letters(*announcement) + PADDING)


def take_announcement():
    """Returns the newly set state's label, colour and note, or None if it hasn't been set since the last call."""
    output = subprocess.run([CLAUDE_STATE_SCRIPT, "take-announcement"], capture_output=True, text=True).stdout
    return tuple(output.rstrip("\n").split("\t")) if output else None


def big_letters(text, rgb, note=""):
    spec = importlib.util.spec_from_file_location("big", BIG_SCRIPT)
    big = importlib.util.module_from_spec(spec)
    sys.dont_write_bytecode = True
    spec.loader.exec_module(big)
    blocks = ["\n".join(big.render(line)) for line in big.wrap(text.upper().split())]
    note_line = f"\n\n{note}" if note else ""
    # Starts the letters a blank line below the label Claude Code puts before a hook's message.
    return f"\n⠀\n\033[38;2;{rgb}m{'\n\n'.join(blocks)}{RESET}{note_line}\n"


def stop_with(message):
    print(json.dumps({"continue": False, "stopReason": message}))


if __name__ == "__main__":
    main()
