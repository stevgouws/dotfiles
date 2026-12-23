---
name: wait-for
description: Wait in the background for something outside this session to happen, e.g. a library release being published, then do the follow-up the user asked for, e.g. bump the dependency. Use when the user asks to keep an eye on, wait for or watch a release, publish, deploy, merge or CI run "and then" do something, e.g. "keep an eye on the vx1 release and bump it when it's out". Not for watching the user's own PR through review, which is /await.
allowed-tools: Bash(python3 -I ~/.claude/skills/wait-for/wait_for.py:*), Bash(python3 -I ~/.claude/skills/wait-for/release_check.py:*), Bash(~/.config/scripts/claude-state:*)
---

# Wait for a dependency

Asking for the watch is the user's go-ahead for the follow-up they described, so do it when the wait ends without asking again. Don't commit or push unless they asked for that too.

## 1. Work out the check

A check is a command whose exit code says where things stand: `0` it has happened, `1` not yet, anything else it won't happen. Its last line of output is passed back to you.

- **A semantic-release library release**, e.g. a vx1 components library version: use `release_check.py`, described under [Known dependencies](#known-dependencies).
- **Anything else**: write a short check, e.g. a merged PR: `sh -c 'case $(gh pr view 1203 --repo VoxSmartLtd/vs-fe-unified-ui-svc --json state -q .state) in MERGED) exit 0;; OPEN) exit 1;; *) exit 2;; esac'`. Run it once yourself first, to see that it exits `1` now and isn't already done or broken.

If it's already done, skip the wait and do the follow-up straight away.

## 2. Start watching

Start the watcher with the Bash tool and `run_in_background: true`:

```
python3 -I ~/.claude/skills/wait-for/wait_for.py --interval 120 --state <state> --note '<note>' -- <check command...>
```

It runs the check every 2 minutes and exits with one JSON line when the check passes or fails, which wakes you. It gives up after 24 hours (`--max-hours` to change that). While it waits, the tmux session picker and status bar show the state, and the picker shows the note too:

- `--state`: `w-release` for a library release or publish, `w-deploy` for a change reaching an environment, `w-review` for a PR to be reviewed, `w-changes` for a PR's author to make the changes you asked for, `w-merge` for a PR to be merged, `w` for anything else, e.g. a CI run.
- `--note`: what you're waiting for in a few words, e.g. `vx1 release` or `PR #1203 merge`. The picker is narrow, so keep it under about 30 characters.

Then reply in one line: what you're waiting for and what you'll do when it happens.

## 3. When it ends

| `state` | What to do |
|---|---|
| `done` | Do the follow-up. Then run `~/.config/scripts/claude-state clear`, or `claude-state set me-attention '<what failed>'` if the follow-up failed. |
| `failed` | Don't do the follow-up. Say why, from `output`. |
| `timeout` | Say it gave up, and what the last check said. |

The watcher already sets needs attention for `failed` and `timeout`.

Reply in one or two lines: what happened (e.g. the version that was released) and what you did, e.g. which files the bump changed.

## Known dependencies

### vx1 components library

- Repo `VoxSmartLtd/vs-fe-vx1-components-lib`, cloned at `~/projects/vx1-component-library`. Package `@voxsmartltd/vx1-components`, on GitHub Packages.
- It releases with semantic-release when a PR merges to `main`. A merge with only `chore`, `docs` and similar commits releases nothing, and the check reports that as a failure.
- **What to wait for:** the PR the user names. If they just say "the new version", use the PR they've just merged or are about to merge, e.g. the open PR in that repo they've been working on (`gh pr list --repo VoxSmartLtd/vs-fe-vx1-components-lib --author @me`). If you can't tell which, ask.
- **Check**, run with the consuming repo as the registry directory, so it also waits until the version can be installed there:

  ```
  python3 -I ~/.claude/skills/wait-for/release_check.py VoxSmartLtd/vs-fe-vx1-components-lib <pr number> --package @voxsmartltd/vx1-components --registry-dir <consuming repo root>
  ```

  On success its output is `{"version": "2.8.0", "run": "<release run url>"}`.

- **Bump**, in the consuming repo, usually fe-ui (`vs-fe-unified-ui-svc`, a pnpm workspace with the dependency in `packages/app` and `packages/user-guides`): `pnpm -r up @voxsmartltd/vx1-components@<version>` from the repo root. Stop there: no tests, no commit. Report the `package.json` files and lockfile it changed.

Other libraries released the same way, with a `release.yml` workflow and a "Semantic Release" job, can use `release_check.py` too. Check the workflow before relying on it.
