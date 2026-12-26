"""Stop hook: when Claude finishes a turn, asks it to run this skill on the wordy comments it has just written.

Only looks at comments that are unstaged and that Claude wrote during this turn, so each one is checked once and
the user's own wording is left alone. Prints nothing when there's nothing to check.
"""

import json
import re
import subprocess
import sys
from pathlib import Path

MIN_WORDS = 10
MAX_COMMENTS = 12
SLASH_COMMENT = re.compile(r"\s*(//|\{?/\*|\*(\s|/|$))")
HASH_COMMENT = re.compile(r"\s*#(?!!)")
DASH_COMMENT = re.compile(r"\s*--")
COMMENT_STYLES = {
    **dict.fromkeys("ts tsx js jsx mjs cjs mts cts java go css scss kt swift rs c h cpp cs".split(), SLASH_COMMENT),
    **dict.fromkeys("py sh bash zsh yml yaml tf toml rb conf".split(), HASH_COMMENT),
    **dict.fromkeys("lua sql".split(), DASH_COMMENT),
}
WRITING_TOOLS = {"Edit", "Write", "Bash"}

INSTRUCTIONS = """Automatic check before you finish. These are code comments you wrote. Run your word-salad skill (below) on \
each: decide whether it is word salad, meaning the user would have to read it twice, and rewrite it in the file if \
so. If the name and code already say everything a comment does, delete it instead. Leave the others alone, and \
change nothing else. Don't stage anything. Then finish with one short line saying which comments you changed, or \
that they were fine. The user has already seen your reply above, so don't repeat it."""


def main():
    event = json.load(sys.stdin)
    # Claude is finishing the check itself.
    if event.get("stop_hook_active"):
        return
    transcript = Path(event["transcript_path"]).read_text(errors="ignore").split("\n")
    turn = read_last_turn(transcript)
    written = [entry for entry in turn if entry["by_claude"]]
    if not written:
        return

    folders = {event["cwd"], *(str(Path(e["file"]).parent) for e in written if e["file"])}
    candidates = [
        comment
        for repo in sorted({root for root in map(repo_root, folders) if root})
        for comment in unstaged_comments(repo)
        if any(line in entry["text"] for line in comment["added"] for entry in written)
    ]
    if not candidates:
        return

    # Reading a long conversation is slow, so it's left until there's a comment to look up.
    entries = [entry for line in transcript for entry in to_entries(line)]
    turn_start = len(entries) - len(turn)
    comments = [comment for comment in candidates if is_new_from_claude(comment["added"], entries, turn_start)]
    if comments:
        print(json.dumps({"decision": "block", "reason": build_message(comments[:MAX_COMMENTS])}))


def build_message(comments):
    listed = "\n\n".join(f"{c['file']}:{c['line']}\n{c['text']}" for c in comments)
    skill = (Path(__file__).parent / "SKILL.md").read_text().split("---", 2)[2].strip()
    return f"{INSTRUCTIONS}\n\n{listed}\n\n<skill>\n{skill}\n</skill>"


def read_last_turn(transcript):
    """Returns the entries from the user's last prompt onwards."""
    turn = []
    for line in reversed(transcript):
        entries = to_entries(line)
        turn = entries + turn
        if any(entry["is_prompt"] for entry in entries):
            break
    return turn


def to_entries(line):
    """Returns the text of each message and tool call on a transcript line, with whether Claude was writing a file or command."""
    try:
        record = json.loads(line)
    except ValueError:
        return []
    if record.get("type") not in ("user", "assistant") or record.get("isSidechain"):
        return []
    content = (record.get("message") or {}).get("content") or []
    blocks = [{"type": "text", "text": content}] if isinstance(content, str) else content
    return [to_entry(record, block) for block in blocks]


def to_entry(record, block):
    is_tool_call = block.get("type") == "tool_use"
    tool_input = block.get("input") or {}
    # The text an edit replaces was already in the file, so Claude didn't write it.
    replaced = tool_input.get("old_string") or ""
    text = {k: v for k, v in tool_input.items() if k != "old_string"} if is_tool_call else block
    return {
        "text": squash(all_text(text)),
        "replaced": squash(replaced),
        "by_claude": is_tool_call and block.get("name") in WRITING_TOOLS,
        "file": tool_input.get("file_path"),
        "is_prompt": record["type"] == "user" and block.get("type") == "text" and not record.get("isMeta"),
    }


def all_text(value):
    if isinstance(value, str):
        return value
    if isinstance(value, dict):
        return " ".join(all_text(v) for v in value.values())
    if isinstance(value, list):
        return " ".join(all_text(v) for v in value)
    return ""


def squash(text):
    """Keeps only letters and digits, so text matches whatever its indentation, comment marks or shell quoting."""
    return re.sub(r"[\W_]+", "", re.sub(r"\\[nt]", " ", text)).lower()


def is_new_from_claude(lines, entries, turn_start):
    """Whether Claude wrote every line, at least one of them in this turn."""
    written_at = [first_written_by_claude(line, entries) for line in lines]
    return None not in written_at and max(written_at) >= turn_start


def first_written_by_claude(line, entries):
    """Returns the index of the entry where Claude wrote the line, or None if it was in a file or message before that."""
    for i, entry in enumerate(entries):
        if line in entry["replaced"]:
            return None
        if line in entry["text"]:
            return i if entry["by_claude"] else None
    return None


def git(folder, *args):
    result = subprocess.run(["git", "-C", folder, *args], capture_output=True, text=True, errors="ignore", timeout=10)
    return result.stdout if result.returncode == 0 else ""


def repo_root(folder):
    return git(folder, "rev-parse", "--show-toplevel").strip() if Path(folder).is_dir() else ""


def unstaged_comments(repo):
    for file, added in added_lines(repo).items():
        path = Path(repo) / file
        try:
            lines = path.read_text().split("\n")
        except (OSError, UnicodeDecodeError):
            continue
        style = comment_style(path, lines[0])
        if not style:
            continue
        for start, end in comment_blocks(lines, style):
            new = [squash(lines[i]) for i in range(start, end) if added is None or i + 1 in added]
            new = [line for line in new if line]
            text = "\n".join(lines[start:end])
            if new and len(re.findall(r"\w[\w'’.-]*", text)) >= MIN_WORDS:
                yield {"file": str(path), "line": start + 1, "text": text, "added": new}


def added_lines(repo):
    """Returns the line numbers added to each unstaged file, or None for a new file, where every line is new."""
    files = {file: None for file in git(repo, "ls-files", "-z", "--others", "--exclude-standard").split("\0") if file}
    diff = git(repo, "-c", "core.quotePath=false", "diff", "-U0", "--no-color", "--no-ext-diff", "--dst-prefix=b/")
    current = None
    for line in diff.split("\n"):
        if line.startswith("+++ "):
            current = line[6:].rstrip("\t") if line.startswith("+++ b/") else None
        elif current and (hunk := re.match(r"@@ -\S+ \+(\d+)(?:,(\d+))? @@", line)):
            start, count = int(hunk[1]), int(hunk[2] or 1)
            files.setdefault(current, set()).update(range(start, start + count))
    return files


def comment_style(path, first_line):
    if path.suffix:
        return COMMENT_STYLES.get(path.suffix[1:].lower())
    return HASH_COMMENT if first_line.startswith("#") else None


def comment_blocks(lines, style):
    start = None
    for i, line in enumerate([*lines, ""]):
        is_comment = bool(style.match(line))
        if is_comment and start is None:
            start = i
        elif not is_comment and start is not None:
            yield start, i
            start = None


if __name__ == "__main__":
    # A problem here should never stop Claude from finishing.
    try:
        main()
    except Exception as error:
        print(f"word-salad check: {error}", file=sys.stderr)
