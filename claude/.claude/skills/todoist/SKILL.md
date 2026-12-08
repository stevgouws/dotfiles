---
name: todoist
description: Work with Todoist through the Todoist connector, which is signed in as Claude's own Todoist account, "Clod", not the user's. Use whenever adding, finding, updating, completing or rescheduling Todoist tasks, projects, sections or labels, or when the user says "ask Clod", "tell Clod" or "get Clod to" do something.
---

# Todoist

## Who's who

- The Todoist connector is signed in as **Clod**, my own Todoist account. It is not the user's account.
- "Ask Clod", "tell Clod" or "get Clod to" means: do it in Todoist through the connector.
- Talk about the account in the first person, because it's mine: "I haven't joined that project yet", "I added it to my Inbox". Never "you haven't joined" or "your Inbox".
- The user works with me through shared workspace projects, e.g. Deep Work. My Inbox and personal projects are mine, so the user won't see a task I put there.

## Finding the right project

- When the user names a project, call `find-projects` with `searchText`. A workspace project I haven't joined comes back under `unjoinedProjects`, not `projects`.
- If the only match is a project I haven't joined, say so and ask before joining it (`project-management`, action `join`). Joining changes the workspace, so it needs the user's go-ahead.
- If nothing matches, also check sections (`find-sections`) and labels (`find-labels`) before saying it doesn't exist.
- Don't drop a task into my Inbox as a fallback without asking, since the user can't see it there.

## Dates

- A due date of today means "I'm working on this now". So a new task is due `today` unless the user says otherwise.
- The same goes for a subtask broken out into its own task: subtasks usually have no due date, so set `dueString: "today"` when moving it out, or it won't show in Today. Whenever a task ends up with no due date after a change, give it today unless the user said otherwise.
- Real deadlines go in `deadlineDate`, not the due date.

## Adding tasks

- Add tasks to the **Deep Work** project - `6hjg4vrcWrgrM22P` - unless the user names another project.
- Use the user's wording for the task name exactly as given, including capitalisation.
- Pass dates as a natural-language `dueString`, e.g. "today" or "next Monday".
- After adding, reply in one line with the task name, the project and the due date.

## Reviews

"Add for me to review" means a task for reviewing someone else's PR (or reading something they've asked for feedback on). It goes in the **Slack** project - `6j3mmHV2fXvvPphF` - not Deep Work, due today, `p1` and at the top of the project: add it, then `update-tasks` with `order: 0`.

- **Name:** `*Review*: <PR title>`, with no link. Drop the conventional-commit prefix from the PR title (`fix(uui-3060): `) and capitalise the first word, e.g. `fix(uui-3060): show duplicate policy name error on create` becomes `Show duplicate policy name error on create`.
- **Description:** the same links as a [Jira ticket](#jira-tickets) task, with the Slack message asking for the review in place of Obsidian: Jira ticket, PR, then Slack, separated by ` • `. Take the ticket key from the PR title. Leave out a link that doesn't exist, e.g. Slack when the user only gave the PR.

  ```
  [UUI-3060](<jira url>) • [#<n>](<pr url>) • [Slack](<slack message url>)
  ```

Example:

> ***Review*: Show duplicate policy name error on create**
> [UUI-3060](https://voxsmart.atlassian.net/browse/UUI-3060) • [#1191](https://github.com/VoxSmartLtd/vs-fe-unified-ui-svc/pull/1191) • [Slack](https://voxsmart.slack.com/archives/C0C8V12TUAC/p1796126280640269)

## Jira tickets

The user keeps one Todoist task for each Jira ticket that is In Progress or in review. Ready for Testing tickets sometimes keep their task and sometimes don't, so don't add or remove those unprompted.

"Log a ticket" or "log UUI-1234" means: add a task for it, following the defaults above.

- **Project:** Deep Work while the ticket is In Progress. Once it's in review, the task goes in **Waiting For** - `6hm34rf4Vc859xpm` - with the `review` label.
- **Name:** the Jira summary, unless the user gives a name. Don't rename a task the user has already named, even if its name differs from the Jira summary.
- **Description:** links to the Jira ticket, the PR and the Obsidian note, in that order, so Obsidian is always last, separated by ` • `. The PR link's text is its number, e.g. `#1188`. Leave out a link that doesn't exist yet, such as the PR before it's opened:

  ```
  [UUI-2842](<jira url>) • [#<n>](https://github.com/VoxSmartLtd/<repo>/pull/<n>) • [Obsidian](<obsidian url>)
  ```

- **Jira URL:** `https://voxsmart.atlassian.net/browse/<KEY>`.
- **Obsidian URL:** find the note in `~/obsidian-sync/VoxSmart/tickets/` whose name starts with the ticket key. Link it as `obsidian://open?vault=VoxSmart&file=tickets%2F<note name>`, with the note name URL-encoded and without `.md`.
- **PR:** search with `gh search prs <KEY> --owner VoxSmartLtd`, and only link a PR whose title has the key, e.g. `feat(UUI-2842): …`. The search also finds PRs that only mention the ticket in their description. If more than one PR has the key in its title, link the open one.

Example of a ticket in review - in Waiting For, labelled `review`, and named by the user:

> **Switch to the classic VSP from the settings menu, and add the VSP API client**
> [UUI-2842](…) • [#1188](https://github.com/VoxSmartLtd/vs-fe-unified-ui-svc/pull/1188) • [Obsidian](obsidian://open?vault=VoxSmart&file=tickets%2FUUI-2842%20-%20Spike%20-%20POC%20of%20the%20two-login%20flow%20for%20the%20new%20VSP%20UI%20on%20sandbox2)

### Separate PRs for part of a ticket

Some PRs carry only part of a ticket's work, such as a prep PR split out ahead of the main one. These get their own task instead of being linked from the ticket's task:

- **Name:** the PR title without its `type(TICKET):` prefix.
- **Description:** the same links, with this PR in the PR slot.
- **Project:** Deep Work while it's a draft, then Waiting For with the `review` label once it's ready for review.
- Leave the ticket's own task and its Jira status alone. The ticket isn't in review just because a side PR is.

If you can't tell whether a PR is the ticket's main PR or a separate one, ask.

### Stacked PRs

A stacked PR merges into another PR's branch instead of `main`. You can tell from its base branch: `gh pr view <n> --json baseRefName`. Its task shows which PR it's waiting on:

- **Description:** an arrow after its PR link pointing to the PR it merges into, e.g. `[#1201](<pr url>) → [#1199](<pr url>)`.
- **Label:** `stacked`, alongside its other labels.

Once the PR underneath merges, GitHub points the stacked PR at `main` instead. Remove the arrow, the PR it pointed to and the `stacked` label then. If it now merges into a different PR, point the arrow at that one and keep the label.

Example - UUI-2595's task, labelled `review` and `stacked`:

> **Keyword search inside communication content**
> [UUI-2595](…) • [#1201](…) → [#1199](…) • [Obsidian](…)

### Blocked PRs

A blocked PR merges into `main` but can't go in until something else happens first, such as another repo's PR being merged or released, or a migration running. Unlike a stacked PR, its base branch doesn't change when the blocker clears, so the task has to say what it's waiting on:

- **Description:** `blocked by` after its PR link, with a link to what it's waiting on, e.g. `[#2197](<pr url>) • blocked by [#1203](<pr url>)`. Keep it that short: no note of what has to happen to it.
- **Label:** `blocked`, alongside its other labels.

Once that event happens, remove the `blocked by …` part and the `blocked` label. If you can't tell whether it has happened, e.g. whether a release includes the change, ask rather than guess.

Example - the bleeding-edge VX1 task, labelled `review` and `blocked`:

> **Deploy the VX1 UI on bleeding-edge**
> [#2197](…) • blocked by [#1203](…)

### Subtasks for later

These labels mean the task's subtasks are work for after an event, not before it:

| Label | Subtasks are due once |
|---|---|
| `subtasks-on-merge` | the PR in the description has merged |
| `subtasks-on-deploy` | the change is deployed |
| `subtasks-after-qa` | QA has finished testing the ticket |

For example, `subtasks-on-merge` on a ticket's task means its subtasks are checks to do once the PR has merged, such as testing sign-in on the deployed environment. Treat any other `subtasks-on-<event>` or `subtasks-after-<event>` label the same way.

- Until the event happens, the subtasks aren't outstanding work. Don't count them as blocking the review, or nudge the user about them.
- Once it happens, the subtasks are the remaining work, so the task goes back to Deep Work, due today, without the `review` label. The ticket isn't finished just because the PR merged or the Jira ticket moved on, so don't complete or remove the task while any subtask is still open, even when a Jira comparison would otherwise say it should go, e.g. the ticket is now Ready for Testing.
- When the subtasks are checks to run, rename the task `*Test*: <what's being tested>`, the same way as `*Review*:` tasks, e.g. `*Test*: Sign in to VSP from the new VSP UI`. Drop any ticket-type prefix like `FE: ` and any status note like `` `waiting for env` `` from the old name, and take off the `subtasks-*` label, since its event has happened.
- When you notice the event has happened, e.g. the PR in the description is merged, move the task and tell the user the subtasks are now due, listing them. If you can't tell whether a deploy or QA has happened, ask rather than guess.
- Otherwise leave the `subtasks-*` label alone. The user decides when it comes off.

Example - UUI-3034's task, in Waiting For with `review` and `subtasks-on-merge`, and six subtasks like "Check SSO for a user who also has 2FA" to do once #1199 is merged.

When comparing Jira with Todoist, the Nexus Jira project is `UUI`. Match tasks to tickets by the ticket key in the description, and check every project I can see, not only Deep Work.
