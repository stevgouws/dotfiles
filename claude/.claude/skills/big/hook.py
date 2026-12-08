"""UserPromptSubmit hook: answers `/big <text>`, and the commands in FIXED_TEXT, with big letters, without sending the prompt to the model."""

import importlib.util
import json
import sys
from pathlib import Path

BIG_SCRIPT = Path(__file__).with_name("big.py")
LIGHT_BLUE = "\033[38;5;153m"
RESET = "\033[0m"
# Braille blank: the terminal keeps lines holding it, where it would collapse truly empty ones.
PADDING = "\n".join(["⠀"] * 20)
FIXED_TEXT = {"/done": "done"}


def main():
    text = text_to_draw(json.load(sys.stdin).get("prompt", "").strip())
    if not text:
        return
    big = load_big()
    blocks = ["\n".join(big.render(line)) for line in big.wrap(text.upper().split())]
    letters = "\n\n".join(blocks)
    # Starts the letters a blank line below Claude Code's "Operation stopped by hook:" label.
    print(json.dumps({"continue": False, "stopReason": f"\n\u2800\n{LIGHT_BLUE}{letters}{RESET}\n{PADDING}"}))


def text_to_draw(prompt):
    command, _, typed_text = prompt.partition(" ")
    if command in FIXED_TEXT:
        return FIXED_TEXT[command]
    if command != "/big":
        return ""
    return typed_text.strip()


def load_big():
    spec = importlib.util.spec_from_file_location("big", BIG_SCRIPT)
    module = importlib.util.module_from_spec(spec)
    sys.dont_write_bytecode = True
    spec.loader.exec_module(module)
    return module


if __name__ == "__main__":
    main()
