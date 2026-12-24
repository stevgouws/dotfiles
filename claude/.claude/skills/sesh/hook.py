"""UserPromptSubmit hook: answers `/sesh` by opening the Rex session picker, without sending the prompt to the model."""

import json
import os
import subprocess
import sys

SESH_SCRIPT = os.path.expanduser("~/.config/scripts/sesh")


def main():
    if json.load(sys.stdin).get("prompt", "").strip() != "/sesh":
        return
    result = subprocess.run([SESH_SCRIPT], capture_output=True, text=True)
    message = result.stderr.strip() or "Opened the session picker"
    print(json.dumps({"continue": False, "stopReason": message}))


if __name__ == "__main__":
    main()
