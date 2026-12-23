"""Checks whether a semantic-release library has published the release for a PR or commit.

Usage: python3 -I release_check.py <owner/repo> <pr number or commit sha> [--package NAME --registry-dir DIR]

Exit codes follow wait_for.py: 0 published (prints the version), 1 not yet, 2 won't be published.

It expects the repo's release workflow to be .github/workflows/release.yml with a job named
"Semantic Release", which semantic-release skips when the merged commits don't call for a new
version, e.g. only chore or docs commits. semantic-release tags its own "chore(release): x.y.z"
commit, made on top of the merged one, so the version is the tag on the merged commit's child.

With --package and --registry-dir, it also waits until `pnpm view` in that directory sees the
version, so a bump run there straight afterwards can install it.
"""

import argparse
import json
import re
import subprocess
import sys

NOT_YET = 1
WONT_HAPPEN = 2
RELEASE_JOB = "Semantic Release"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("repo")
    parser.add_argument("target")
    parser.add_argument("--package")
    parser.add_argument("--registry-dir")
    args = parser.parse_args()

    sha = resolve_commit(args.repo, args.target)
    runs = gh_json("run", "list", "--repo", args.repo, "--workflow", "release.yml", "--commit", sha,
                   "--limit", "1", "--json", "databaseId,status,conclusion,url")
    if not runs:
        finish(NOT_YET, f"No release run for {sha[:7]} yet")
    run = runs[0]
    if run["status"] != "completed":
        finish(NOT_YET, f"Release run in progress: {run['url']}")
    if run["conclusion"] != "success":
        finish(WONT_HAPPEN, f"Release run ended with {run['conclusion']}: {run['url']}")

    jobs = gh_json("run", "view", str(run["databaseId"]), "--repo", args.repo, "--json", "jobs")["jobs"]
    release_job = next((job for job in jobs if job["name"] == RELEASE_JOB), None)
    if not release_job or release_job["conclusion"] != "success":
        finish(WONT_HAPPEN, f"No new version: the {RELEASE_JOB} job was skipped. Nothing in the merge called for a release. {run['url']}")

    version = tag_on_child_of(args.repo, sha)
    if not version:
        finish(NOT_YET, f"Release run done, but no tag on a commit after {sha[:7]} yet")
    if args.package and args.registry_dir:
        found = run_command(["pnpm", "view", f"{args.package}@{version}", "version"], cwd=args.registry_dir).strip()
        if found != version.lstrip("v"):
            finish(NOT_YET, f"{version} released, but the registry doesn't have it yet")
    finish(0, json.dumps({"version": version, "run": run["url"]}))


def resolve_commit(repo, target):
    if not target.isdigit():
        return target
    pr = gh_json("pr", "view", target, "--repo", repo, "--json", "state,mergeCommit,url")
    if pr["state"] == "OPEN":
        finish(NOT_YET, f"PR not merged yet: {pr['url']}")
    if pr["state"] == "CLOSED":
        finish(WONT_HAPPEN, f"PR was closed without merging: {pr['url']}")
    return pr["mergeCommit"]["oid"]


def tag_on_child_of(repo, sha):
    """The newest few tags are enough: the release we're after was only just made."""
    tags = gh_json("api", f"repos/{repo}/tags?per_page=10")
    for tag in tags:
        if not re.fullmatch(r"v?\d+\.\d+\.\d+", tag["name"]):
            continue
        commit = gh_json("api", f"repos/{repo}/commits/{tag['commit']['sha']}")
        if any(parent["sha"] == sha for parent in commit["parents"]):
            return tag["name"]
    return None


def gh_json(*args):
    return json.loads(run_command(["gh", *args]))


def run_command(command, cwd=None):
    result = subprocess.run(command, capture_output=True, text=True, cwd=cwd)
    if result.returncode != 0:
        # A network blip or rate limit shouldn't end the wait, so treat it as "not yet".
        finish(NOT_YET, f"{command[0]} failed: {result.stderr.strip()[:500]}")
    return result.stdout


def finish(code, message):
    print(message)
    sys.exit(code)


if __name__ == "__main__":
    main()
