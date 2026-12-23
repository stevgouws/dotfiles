---
name: ready
description: Mark the current branch's PR ready for review, move its tickets' Todoist tasks to Waiting For and its Jira tickets to Ready for review, and post it to #vs-nexus-prs when the repo is a Nexus repo. Only when the user types /ready.
disable-model-invocation: true
allowed-tools: Bash(~/.config/scripts/claude-state:*)
---

# Ready for review

Typing `/ready` is the user's go-ahead for every step, including the Slack post for a Nexus repo, so don't show a preview first. With an argument (`/ready 1190` or a PR URL), use that PR. Otherwise use the PR for the current branch (`gh pr view --json number,url,title,isDraft,statusCheckRollup`).

## 1. Check, then mark it ready

- If any check has failed, stop and tell the user which, before doing anything else. Pending checks are fine.
- If the PR is a draft, `gh pr ready <n>`. If it's already ready, carry on.
- Run `~/.config/scripts/claude-state set w-review 'PR #<n>'`, so the tmux session picker and status bar show this session as awaiting review.

## 2. Todoist

Follow the `todoist` skill. For each ticket key in the PR title (e.g. `UUI-2842`, or both in `fix(UUI-1528-UUI-1577): …`), find its task in Deep Work or Waiting For by the key in the description, then:

- Move it to **Waiting For** - `6hm34rf4Vc859xpm`.
- Add the `review` label, keeping its other labels (`labels` replaces the whole list).
- Set its priority to `p4`, which is no priority.
- Add the PR link to the description if it's missing, in the format the `todoist` skill gives.
- Leave the name and due date as they are.

If a ticket has no task, log one in Waiting For as the `todoist` skill describes. If the Todoist connector isn't available, say so and carry on.

If the PR carries only part of a ticket's work, e.g. a prep PR split out ahead of the main one, don't touch the ticket's task. Move the PR's own task instead, or add one, as described under "Separate PRs for part of a ticket" in the `todoist` skill. Skip that ticket in the Jira step too, and say why.

If the PR title has no ticket key, e.g. `fix(adhoc): …` or `feat(): …`, the PR still gets a task. Look in Deep Work and Waiting For for one that links the PR or is clearly for the same work, and update it as above. If there isn't one, add it to Waiting For:

- **Name:** the PR title without its `type(scope):` prefix.
- **Description:** the PR link, e.g. `[#1225](<pr url>)`.
- **Label:** `review`. **Priority:** `p4`. **Due:** today.

## 3. Jira

If the PR title has no ticket key, skip this step and say so.

For each ticket key in the PR title, move the ticket to **Ready for review**, following the `jira-tickets` skill: get the transitions with `listJiraIssueTransitions` (through `executeRead`) and use the one whose target status is "Ready for review" (on UUI it's id `121`, named "Ready for Review"). Skip a ticket that's already in a review status or past it, e.g. Ready for Testing or Done, and say so.

## 4. Slack

Only post when the repo belongs to the Nexus team. These are the Nexus repos:

- `vs-fe-unified-ui-svc` (`fe-ui`)
- `vs-fe-speech-ui-svc` (`speech-ui`)
- `vs-fe-vx1-components-lib` (`vx1`)
- `vs-fe-utils-library` (`fe-utils`)

For any other repo, e.g. `vsp`, don't post: reply with the message in a code block, ready to paste, as the `slack-formatting` skill describes, and say it wasn't posted because the repo isn't a Nexus repo. If the user says a repo belongs to Nexus, add it to the list above.

Post to `#vs-nexus-prs` - channel `C0C8V12TUAC` - as the user, following `slack-formatting`. The message is the repo's short name in backticks, " - ", and the PR title without its `type(TICKET):` prefix, linked to the PR, nothing else:

```
`fe-ui` - [Make the agent instructions easier for agents to find and follow](https://github.com/VoxSmartLtd/vs-fe-unified-ui-svc/pull/1190)
```

Use the name the user calls the repo by (`fe-ui` for `vs-fe-unified-ui-svc`), or the GitHub name if you don't know it. Don't post twice: if the channel's recent history already has a post for this PR, skip it and say so.

## Reply

One line per step: the PR link, which Todoist tasks moved or were added, which Jira tickets moved, and the Slack message link, or the message to paste for a non-Nexus repo.
