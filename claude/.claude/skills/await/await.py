"""Watches a GitHub PR until it needs attention, then prints one JSON line describing why and exits.

Usage: python3 -I await.py <pr url> [interval seconds]

Shows the "w-review" state in the tmux session picker while it watches, and "me-attention" or "merged" when
it stops on one of those, with the PR number and the reason as the note - see ~/.config/scripts/claude-state.

A comment counts as new when someone other than the PR author, and not a bot, posted it after the
PR's latest commit. So once the author pushes fixes for a review, that review's comments count as
dealt with, and a re-approval with nothing new is ready to merge.

States printed:
  merged / closed      the PR was merged or closed by someone else
  comments             new comments or a changes-requested review; nothing should be done
  approved_with_note   approved on the latest commit with no new comments, but the approval
                       itself has text that needs reading before deciding to merge
  ready                approved on the latest commit, no new comments, checks green, mergeable
  checks_failed        approved, but a check failed
  conflict             approved, but the PR has merge conflicts
  timeout / error      gave up
"""

import json
import os
import re
import subprocess
import sys
import time

MAX_WAIT_SECONDS = 7 * 24 * 60 * 60
MAX_CONSECUTIVE_ERRORS = 5
CLAUDE_STATE_SCRIPT = os.path.expanduser("~/.config/scripts/claude-state")
# "ready" and "approved_with_note" keep showing "w-review": Claude still has to merge.
PICKER_STATE_ON_EXIT = {
    "merged": "merged",
    "closed": "clear",
    "comments": "me-attention",
    "checks_failed": "me-attention",
    "conflict": "me-attention",
    "timeout": "me-attention",
    "error": "me-attention",
}
FAILED_CHECK_STATES = {"FAILURE", "ERROR", "CANCELLED", "TIMED_OUT", "ACTION_REQUIRED", "STARTUP_FAILURE"}
PENDING_CHECK_STATES = {"PENDING", "QUEUED", "IN_PROGRESS", "WAITING", "REQUESTED", "EXPECTED"}

QUERY = """
query($owner: String!, $repo: String!, $number: Int!) {
  repository(owner: $owner, name: $repo) {
    pullRequest(number: $number) {
      state
      url
      mergeable
      reviewDecision
      baseRefName
      headRefName
      headRefOid
      author { login }
      commits(last: 1) {
        nodes { commit { committedDate statusCheckRollup { contexts(first: 100) { nodes {
          __typename
          ... on CheckRun { name conclusion status }
          ... on StatusContext { context state }
        } } } } }
      }
      reviews(last: 100) {
        nodes { author { login __typename } state body submittedAt url commit { oid } }
      }
      reviewThreads(first: 100) {
        nodes { id isResolved comments(first: 100) {
          nodes { author { login __typename } body createdAt url }
        } }
      }
      comments(last: 100) {
        nodes { author { login __typename } body createdAt url }
      }
    }
  }
}
"""


def main():
    url = sys.argv[1]
    interval = int(sys.argv[2]) if len(sys.argv) > 2 else 120
    owner, repo, number = parse_pr_url(url)
    started = time.time()
    errors = 0
    set_picker_state("set", "w-review", f"PR #{number}")

    while time.time() - started < MAX_WAIT_SECONDS:
        try:
            pr = fetch_pr(owner, repo, number)
            errors = 0
        except (subprocess.CalledProcessError, json.JSONDecodeError, KeyError, TypeError) as error:
            errors += 1
            if errors >= MAX_CONSECUTIVE_ERRORS:
                report("error", url, detail=str(error))
                return
            time.sleep(interval)
            continue

        result = assess(pr)
        if result:
            report(result.pop("state"), pr["url"], **result)
            return
        time.sleep(interval)

    report("timeout", url)


def assess(pr):
    """Returns what needs attention, or None to keep waiting."""
    if pr["state"] == "MERGED":
        return {"state": "merged"}
    if pr["state"] == "CLOSED":
        return {"state": "closed"}

    author = pr["author"]["login"]
    head_commit = pr["commits"]["nodes"][0]["commit"]
    last_push = head_commit["committedDate"]

    def is_new(item, date_key):
        return is_human_other_than(item, author) and item[date_key] > last_push

    reviews = pr["reviews"]["nodes"]
    approvals_on_head = [
        r for r in reviews
        if r["state"] == "APPROVED" and r["commit"] and r["commit"]["oid"] == pr["headRefOid"]
        and is_human_other_than(r, author)
    ]
    approval_urls = {r["url"] for r in approvals_on_head}

    new_comments = [
        summarise(c) for thread in pr["reviewThreads"]["nodes"] for c in thread["comments"]["nodes"]
        if is_new(c, "createdAt")
    ]
    new_comments += [summarise(c) for c in pr["comments"]["nodes"] if is_new(c, "createdAt")]
    new_comments += [
        summarise(r, date_key="submittedAt") for r in reviews
        if is_new(r, "submittedAt") and r["url"] not in approval_urls
        and (r["body"].strip() or r["state"] == "CHANGES_REQUESTED")
    ]
    if new_comments:
        return {"state": "comments", "comments": new_comments}

    if not approvals_on_head or pr["reviewDecision"] not in ("APPROVED", None):
        return None

    unresolved_threads = [t["id"] for t in pr["reviewThreads"]["nodes"] if not t["isResolved"]]
    common = {
        "base": pr["baseRefName"],
        "head": pr["headRefName"],
        "unresolved_thread_ids": unresolved_threads,
    }

    checks = (head_commit["statusCheckRollup"] or {"contexts": {"nodes": []}})["contexts"]["nodes"]
    failed = [check_name(c) for c in checks if check_state(c) in FAILED_CHECK_STATES]
    if failed:
        return {"state": "checks_failed", "failed_checks": failed, **common}
    if any(check_state(c) in PENDING_CHECK_STATES for c in checks):
        return None

    if pr["mergeable"] == "CONFLICTING":
        return {"state": "conflict", **common}
    if pr["mergeable"] == "UNKNOWN":
        return None

    notes = [summarise(r, date_key="submittedAt") for r in approvals_on_head if r["body"].strip()]
    if notes:
        return {"state": "approved_with_note", "approval_notes": notes, **common}
    return {"state": "ready", **common}


def fetch_pr(owner, repo, number):
    output = subprocess.run(
        ["gh", "api", "graphql", "-f", f"query={QUERY}", "-F", f"owner={owner}", "-F", f"repo={repo}",
         "-F", f"number={number}"],
        check=True, capture_output=True, text=True,
    ).stdout
    return json.loads(output)["data"]["repository"]["pullRequest"]


def parse_pr_url(url):
    match = re.match(r"https://github\.com/([^/]+)/([^/]+)/pull/(\d+)", url)
    if not match:
        sys.exit(f"Not a GitHub PR URL: {url}")
    return match.group(1), match.group(2), int(match.group(3))


def is_human_other_than(item, author):
    who = item["author"]
    if not who:
        return False
    return who["__typename"] != "Bot" and not who["login"].endswith("[bot]") and who["login"] != author


def summarise(item, date_key="createdAt"):
    return {"author": item["author"]["login"], "at": item[date_key], "url": item["url"], "body": item["body"][:500]}


def check_state(check):
    if check["__typename"] == "CheckRun":
        return check["conclusion"] or check["status"]
    return check["state"]


def check_name(check):
    return check.get("name") or check.get("context")


def report(state, url, **details):
    _, _, number = parse_pr_url(url)
    action = PICKER_STATE_ON_EXIT.get(state)
    if action == "me-attention":
        set_picker_state("set", "me-attention", f"PR #{number} {state.replace('_', ' ')}")
    elif action == "merged":
        set_picker_state("set", "merged", f"PR #{number}")
    elif action == "clear":
        set_picker_state("clear")
    print(json.dumps({"state": state, "url": url, **details}))


def set_picker_state(*args):
    """Best effort: the picker glyph is a nice-to-have, so a missing script or tmux is ignored."""
    try:
        subprocess.run([CLAUDE_STATE_SCRIPT, *args], check=False, capture_output=True)
    except OSError:
        pass


if __name__ == "__main__":
    main()
