---
name: review-order
description: Keep a list of which changed files the user should review next, in order, shown by their Review Order extension in VS Code. Use when the user asks for a review order, what to review next or first, or to "maintain", "keep" or "update" the review list as you work, and for the rest of the session once they have asked for it.
allowed-tools: Bash(save-review-order:*), Bash(~/.config/scripts/save-review-order:*)
---

# Review order

The user steps through your unstaged changes in VS Code, one diff at a time, and stages each file once they've reviewed it. You decide the order.

## Saving it

```sh
~/.config/scripts/save-review-order set <<'LIST'
src/routes.tsx | Start here: adds the /sessions route
src/pages/Sessions.tsx | The page it renders
src/pages/Sessions.test.tsx | Covers the empty and error states
LIST
```

- One file per line, with its path from the repo's root folder, then ` | ` and the reason.
- `set` replaces the whole list, so always pass every file, including the ones already reviewed. They stay hidden until they change again, and then come back in their place.
- It prints what's left to review, and any changed file you left out. Add those that are missing, or fix the path if it's a typo.
- `save-review-order` on its own prints the same without changing anything.

## The order

The user reviews from the outside in, following the code as it runs.

- Start where the change is triggered: a route, page, endpoint, event handler or command.
- Then follow the calls in the order they happen, and finish one path down to its helpers before starting the next. For example: route, page, the hook it calls, the API client that hook uses, then the next component on the page.
- Put a file that several paths use where it first runs.
- Put types and config just before the first file that needs them to make sense.
- Put a file's tests right after it.
- Put generated files, lock files and purely mechanical edits last.
- If the change has separate parts, finish one part before starting the next.

## The reason

A few words, since it shows next to the file name in a narrow sidebar. Say what to look for or what changed, not what kind of file it is: "Retries once on a 401", not "Updated the API client".

If a file comes back after more changes, change its reason to what's new since the user last staged it, e.g. "Changed again: handles the empty list".

## Keeping it up to date

Once the user has asked for a review order, update it each time you finish a round of changes, before you reply, without being asked again. Keep the order of the files that are already there unless it no longer makes sense, so the list doesn't jump around while they're using it.

Never stage, unstage or commit anything to change the list. Staging is how the user marks a file as reviewed.
