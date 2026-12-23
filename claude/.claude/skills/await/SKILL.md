---
name: await
description: Watch the current branch's PR in the background until it's reviewed. If it's approved with no new comments, resolve any open threads, merge it, complete its Todoist task and move its Jira tickets to Ready for Testing. If there are new comments, only tell the user. Only when the user types /await.
disable-model-invocation: true
argument-hint: "[pr number or url]"
allowed-tools: Bash(python3 -I ~/.claude/skills/await/await.py:*), Bash(~/.config/scripts/claude-state:*)
---

# Await review

Typing `/await` is the user's go-ahead to merge the PR, resolve its review threads, and update Todoist and Jira, without asking first, but only when the watcher reports it's safe to.

## 1. Start watching

- With an argument (`/await 1190` or a PR URL), use that PR. Otherwise use the PR for the current branch: `gh pr view --json url,state`. This works in a worktree too. If there's no open PR, say so and stop.
- Start the watcher with the Bash tool and `run_in_background: true`:

  ```
  python3 -I ~/.claude/skills/await/await.py <pr url> 120
  ```

  It checks the PR every 2 minutes and exits with one JSON line once something needs attention, which wakes you. It gives up after 7 days.

  It also sets the state the tmux session picker shows for this window: `w-review` while it watches, then `me-attention` or `merged` when it stops on one of those. For the ones it leaves to you, set the state yourself as described below, with `~/.config/scripts/claude-state set <state> '<note>'`. The note is the PR number and, for `me-attention`, the reason in a few words.

- Then end the turn with one line linking the PR. A Stop hook shows the state in big letters below it.

## 2. When the watcher exits

A comment is **new** when a human other than the PR author posted it after the PR's latest commit. Bots are ignored. So after the user pushes fixes for a review, the earlier comments count as dealt with.

| `state` | What to do |
|---|---|
| `comments` | Do nothing else. List the new comments: author, a one-line gist and the link for each. |
| `approved_with_note` | The approval has text. If it only says it's approved (e.g. "LGTM", "nice one", an emoji), treat it as `ready`. If it asks for anything, even an optional tweak, treat it as `comments` and run `claude-state set me-attention 'PR #<n> comments'`. |
| `ready` | Merge, as below. |
| `checks_failed` | Don't merge. Name the failed checks. |
| `conflict` | Don't merge. Say it has conflicts with the base branch. |
| `merged` / `closed` | Someone else merged or closed it. For `merged`, still do the Todoist and Jira steps. |
| `timeout` / `error` | Say so, with the `detail` if there is one. |

## 3. Merge

1. Resolve every thread in `unresolved_thread_ids` (they're all from an earlier round of review):

   ```
   gh api graphql -f query='mutation($id: ID!) { resolveReviewThread(input: {threadId: $id}) { thread { isResolved } } }' -F id=<thread id>
   ```

2. Merge without deleting the branch:
   - When `base` and `head` are `main` and `beta`, either way round: `gh pr merge <url> --merge`, so the two branches keep a shared history.
   - Otherwise: `gh pr merge <url> --squash`.

   If the merge fails, e.g. branch protection wants something else, run `claude-state set me-attention 'PR #<n> merge failed'`, then stop and tell the user why. Don't retry with `--admin`.

3. Once it's merged, run `claude-state set merged 'PR #<n>'`.

## 4. Todoist and Jira

For each ticket key in the PR title, e.g. `UUI-2842`, or both in `fix(UUI-1528-UUI-1577): …`. A `main`↔`beta` PR usually has none, so skip this step for it.

- **Todoist:** follow the `todoist` skill. Find the ticket's task by the key in its description and complete it. If the task has a `subtasks-on-merge` label or open subtasks, don't complete it: move it back to Deep Work as that skill describes under "Subtasks for later", and list the subtasks that are now due. For a PR with its own task (a part-of-ticket PR, see "Separate PRs for part of a ticket"), complete that task and leave the ticket's task and Jira status alone.
- **Jira:** follow the `jira-tickets` skill and move each ticket to **Ready for Testing**, going through In Review first when the ticket is in Ready for review. Skip a ticket that's already Ready for Testing or past it, and say so.

If the Todoist or Atlassian connector isn't available, say so and carry on.

## Reply

Short, one line per step: the PR link and how it was merged, threads resolved, the Todoist task completed or moved, and the Jira tickets moved. Use the PR's title so the user can tell which window it came from.
