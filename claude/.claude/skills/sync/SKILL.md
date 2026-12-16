---
name: sync
description: Bring the user's Obsidian ticket notes (which drive the Hammerspoon epic widget) and their Todoist tasks in line with Jira statuses, and ask about anything else that differs. Only when the user types /sync.
disable-model-invocation: true
---

# Sync Jira → Obsidian and Todoist

Jira is the source of truth. Apply **status** changes without asking. Collect every other difference and ask about it at the end. Don't write anything to Jira unless the user agrees to a change suggested in step 3.

The epic widget (`hammerspoon/.config/hammerspoon/widgets/epic.lua`) redraws itself whenever a note in the vault changes, so it needs no step of its own.

Follow [[todoist]] for Todoist conventions and [[epic-tracking]] / [[ticket-notes]] for the notes.

## 1. Gather

Run these in parallel:

- **Jira:** `searchJiraIssuesUsingJql` with `assignee = currentUser() AND statusCategory != Done`, plus each tracked epic's tickets (`parent = <EPIC>`, see the epic list in [[epic-tracking]]). Fields: `summary`, `status`, `assignee`, `parent`, `customfield_10004`.
- **Obsidian:** the frontmatter of every note in `~/obsidian-sync/VoxSmart/tickets/` whose name starts with a ticket key.
- **Todoist:** active tasks in Deep Work - `6hjg4vrcWrgrM22P` - and Waiting For - `6hm34rf4Vc859xpm` - with `responsibleUserFiltering: "all"`. Match them to tickets by the key in the description.

Once you have the Jira keys, fetch any key that has a note or a Todoist task but wasn't in either search, so you know its status. It may be Done, or no longer assigned to the user.

## 2. Apply without asking

**Obsidian:**

- Set `status` to Jira's status, spelled exactly as Jira spells it.
- If that's a status the epic's Base doesn't list in `groupOrder`, add it, or the ticket drops out of the grouped views.

**Todoist**, going by the ticket's Jira status:

| Jira status | Todoist |
|---|---|
| In Progress | Task in Deep Work, due today. Log one if it's missing. If it's in Waiting For with the `review` label, leave it there and ask instead (see step 3). |
| Ready for review (or another review status) | Task in Waiting For with the `review` label. Log one there if it's missing. |
| Ready for Testing | Leave as is. |
| Done | Complete the task. |

Move tasks with `update-tasks` and `projectId`, and send only the fields that change.

## 3. Ask about everything else

Don't change these. List them and ask:

- The Jira summary differs from the note's title or the task's name. Don't rename user-named tasks, per [[todoist]].
- Points or assignee differ between Jira and the note.
- An In Progress or in-review ticket assigned to the user has no note. The user only creates a note once a ticket goes In Progress, so don't flag tickets in other statuses that have no note. When the user agrees to a new note, create it following [[ticket-notes]], with `status`, `assignee` and `points` in the frontmatter, and add the Obsidian link to the ticket's Todoist task.
- A ticket has left its epic, or a ticket is on an epic and has no note.
- A Todoist task's ticket is no longer assigned to the user.
- An In Progress ticket whose task is in Waiting For with the `review` label. The user often moves the task before the ticket, so Jira is probably behind. Suggest moving the ticket to Ready for review in Jira, and do it if the user agrees.
- A ticket in a status not covered by the table above.

## 4. Report

Keep the reply short:

1. **Applied:** one line per change - `KEY` old → new status, and what moved in Todoist or Obsidian.
2. **Needs your call:** numbered, so the user can answer "1 yes, 2 no". Give each a suggested action. Leave this section out when there's nothing to ask, rather than saying there's nothing.

If nothing differs, say so in one line.
