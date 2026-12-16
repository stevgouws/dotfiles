---
name: review-replies
description: Work through the review comments on one of the user's own PRs, one at a time, then draft the replies. Use when the user says "let's look at the review comments", "go through the review", "reply to the review" or similar about a PR they opened. Not for reviewing someone else's PR (use code-review) or for recording dismissed findings in the description (use pr-review-asides).
---

# Replying to review comments

## 1. Gather the comments

Fetch everything on the PR: review bodies (`gh api repos/<owner>/<repo>/pulls/<n>/reviews`), inline comments (`.../pulls/<n>/comments`) and PR comments (`.../issues/<n>/comments`). Skip bot comments, dismissed reviews with no body, and threads the user has already answered.

A review body often lists several points. Treat each point as its own item.

## 2. Go one by one

Present one point at a time and wait for the user's decision before moving on. For each one:

- Restate the point in full, with its file and line after a dash, so it makes sense without the comment open.
- Check it against the code, the ticket and the current branch before giving a view. Reviewers are often right, but sometimes the point is stale (e.g. a rebase already fixed it), rests on a wrong assumption, or the "fix" would make things worse.
- Say what's true about it in a few plain sentences, then recommend: fix it, leave it, or a smaller alternative. Give the reason the reply would use.
- End with a short question: "Leave it, or …?"

When the user decides to fix something, make the change and leave it uncommitted until they ask. Keep a list of what was decided for each point.

## 3. Draft the reply

Once every point is decided, draft the reply in the user's voice (`my-voice`):

- Points from a review body go in one PR comment. Inline comments get a reply in their own thread.
- Quote each point word for word in a `>` block, then put the reply underneath. Don't number or bold-label them instead: the quotes are what make it readable.
- Keep each reply to one or two sentences: what was done, or why it was left.
- For a point that was fixed, end the reply with ` - <short commit hash>` (e.g. `Removed it - 1d53cfd0`). Don't open a reply with "Good catch" or similar: start with what was done. GitHub links the hash. If the fix isn't committed yet, ask to commit and push first, so the hash exists and is on the remote.
- A short opener such as "Thanks! Went through them:" is enough. No sign-off.

## 4. Hand it over

Never post it without the user's go-ahead (see "Posting to GitHub" in CLAUDE.md). Show the draft, and when the user asks, copy it to the clipboard as raw GitHub markdown with `pbcopy` (outside the sandbox), and say it's copied.

If the user dismissed points that an agent might raise again, offer to record them with `pr-review-asides`.
