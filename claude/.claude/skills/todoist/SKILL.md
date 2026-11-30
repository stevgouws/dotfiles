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
- Real deadlines go in `deadlineDate`, not the due date.

## Adding tasks

- Add tasks to the **Deep Work** project - `6hjg4vrcWrgrM22P` - unless the user names another project.
- Use the user's wording for the task name exactly as given, including capitalisation.
- Pass dates as a natural-language `dueString`, e.g. "today" or "next Monday".
- After adding, reply in one line with the task name, the project and the due date.

## Jira tickets

The user keeps one Todoist task for each Jira ticket that is In Progress or in review. Ready for Testing tickets sometimes keep their task and sometimes don't, so don't add or remove those unprompted.

"Log a ticket" or "log UUI-1234" means: add a task for it, following the defaults above.

- **Project:** Deep Work while the ticket is In Progress. Once it's in review, the task goes in **Waiting For** - `6hm34rf4Vc859xpm` - with the `review` label.
- **Name:** the Jira summary, unless the user gives a name. Don't rename a task the user has already named, even if its name differs from the Jira summary.
- **Description:** links to the Jira ticket, the Obsidian note and the PR, in that order, separated by ` • `. Leave out a link that doesn't exist yet, such as the PR before it's opened:

  ```
  [UUI-2842](<jira url>) • [Obsidian](<obsidian url>) • [PR](https://github.com/VoxSmartLtd/<repo>/pull/<n>)
  ```

- **Jira URL:** `https://voxsmart.atlassian.net/browse/<KEY>`.
- **Obsidian URL:** find the note in `~/obsidian-sync/VoxSmart/tickets/` whose name starts with the ticket key. Link it as `obsidian://open?vault=VoxSmart&file=tickets%2F<note name>`, with the note name URL-encoded and without `.md`.
- **PR:** search with `gh search prs <KEY> --owner VoxSmartLtd`, and only link a PR whose title has the key, e.g. `feat(UUI-2842): …`. The search also finds PRs that only mention the ticket in their description. If more than one PR has the key in its title, link the open one.

Example of a ticket in review - in Waiting For, labelled `review`, and named by the user:

> **Switch to the classic VSP from the settings menu, and add the VSP API client**
> [UUI-2842](…) • [Obsidian](obsidian://open?vault=VoxSmart&file=tickets%2FUUI-2842%20-%20Spike%20-%20POC%20of%20the%20two-login%20flow%20for%20the%20new%20VSP%20UI%20on%20sandbox2) • [PR](https://github.com/VoxSmartLtd/vs-fe-unified-ui-svc/pull/1188)

When comparing Jira with Todoist, the Nexus Jira project is `UUI`. Match tasks to tickets by the ticket key in the description, and check every project I can see, not only Deep Work.
