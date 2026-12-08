---
name: big
description: Write the text after /big in big block letters. Only when the user types /big.
disable-model-invocation: true
argument-hint: <text>
allowed-tools: Bash(python3 -I ~/.claude/skills/big/big.py:*), Read(~/.cache/big.txt)
---

Run `python3 -I ~/.claude/skills/big/big.py` with the user's text as one single-quoted argument (escape any `'` in it as `'\''`). The text is: $ARGUMENTS

The script writes the letters to a file and prints only its path. Read that file with the Read tool, not `cat`, so the letters aren't shown twice.

Then reply with the file's contents exactly as written, inside a plain code block, and nothing else: no comment before or after. Letters, digits and `! ? . , : - '` are drawn; any other character is left out.
