---
name: pr-voice
description: Write GitHub pull request titles and descriptions the way the user writes them. Use whenever drafting, writing, updating or tidying a PR title or description (including when opening a PR with gh), or a PR comment that explains a change. For Slack posts announcing a PR, use my-voice instead.
---

# Writing PRs in my voice

Distilled from ~330 of my PRs over a year, across frontend, backend and infra repos. The goal is a title and description I can use with little or no editing, in the same voice as [[my-voice]] but a notch more structured, because reviewers read PRs carefully and come back to them later.

## Before writing

1. Look for the repo's PR template (`.github/pull_request_template.md` or `.github/PULL_REQUEST_TEMPLATE/`) and use its headings. Most of my repos have one with Description, Testing, Screenshots and sometimes Post-Merge Actions.
2. Get the ticket key from the branch name (e.g. `feat/SRC-1234-some-thing`) or ask if there isn't one.
3. Read the diff and recent commits so the description matches what the PR actually does, not what was planned.

## Title

Conventional-commit format, because semantic release reads it:

```
type(TICKET-123): Short summary in sentence case
```

- Types I use: `feat`, `fix`, `chore`, `test`, `docs`, `perf`.
- No ticket: empty scope `feat(): ...`, or `(adhoc)` for small unplanned fixes.
- Several tickets: `fix(UUI-1528-UUI-1577): ...`.
- Summary starts with a capital and is usually an imperative verb: Add, Fix, Handle, Remove, Update, Replace, Support. For a bug fix it can be the ticket's problem statement instead: `fix(SRC-1583): Dev server crashes frequently during hot reload`.
- Short and specific. Mention the environment for infra changes: `Add vibe-comms-whatsapp queue in dev`.

## Description

**Size it to the change.** Most of my PRs are a sentence or two plus the testing line. Only big or subtle changes get extra sections. Don't pad a small PR with headings.

**Keep the description short and fold the rest away.** Keep `## Description` to the opening line and a sentence or two on what the PR achieves. Put anything a reviewer only needs if they want to dig in in a collapsible block straight after, in short bullets: edge cases, failure handling, limits, trade-offs, what's left for another ticket. Use an `<h3>` in the summary so it reads as a heading:
```
<details>
<summary><h3>More details</h3></summary>

- When the filters rule out calls or messages, it just downloads the other CSV on its own.
- If one of the two fails, it still downloads the one that worked and shows an error for the other.

</details>
```
Leave callouts, `## Additional Fixes`, `## Testing`, `## Screenshots` and `## Post-Merge Actions` outside the block.

`More details` is for the human reviewer, so keep it to what they'd want to know: where the PR differs from the ticket, limits, follow-up tickets. Leave out how the code works when its comments already say so. Reasoning that only an agent reviewer needs, like why a review finding isn't a problem, goes in the asides section from the `pr-review-asides` skill instead. A small change that isn't the main point of the PR, e.g. a config tweak, gets its own bullet in the description, not a line in `More details`.

**Opening line.** Almost always starts "This PR ..." and very often "This PR just ..." for small changes:
- `This PR just removes the onError handler that's no longer present on the event-client. (It was only logging anyway.)`
- `This PR adds the detail modal on the Connectivity Page with Changelog and Invites & reminders tabs.`

For several changes, "This PR:" followed by bullets that start with a verb in third person (Adds, Fixes, Replaces, Removes, Deletes, Updates):
```
This PR:

- Updates packages
- Replaces the deprecated react-scripts with vite
- Replaces jest with vitest
- Deletes a bunch of unused CSS and unused husky pre-commit scripts
```

Even two changes get this list form. When the bullets carry on the "This PR" sentence, they start lowercase, with no colon after "This PR":
```
This PR
- adds a new `CALL_PERMISSION_REQUEST` websocket message type, which the app sends when ...
- adds a `message_type` tag to the `message.accepted.count` metric so we can tell ...
```

**Bug fixes: explain the cause first, then the fix.** In plain words, with the concrete effect:
> Previously temp-media deletion was triggered after an event with status `SENT` was received. However when messages are rejected because of the 24h window, they also go through `SENT` before `REJECTED`, which meant that for templated messages the media was deleted before Twilio tried to send the template, so the send failed.
>
> This PR just triggers the media deletion after the `DELIVERED` event instead, which shouldn't really affect non-templated messages (apart from happening slightly later) and correctly deletes templated media _after_ it sends the template.

That's for a subtle bug. For a small fix, e.g. a config change, size still wins: open with "This PR just ..." and give the cause in one sentence after it. Don't paste error output or logs unless the cause isn't clear without them.

**Tone**
- First person, conversational, same voice as my Slack messages but in full sentences.
- Honest about uncertainty and limits: "Not super familiar with helm so let me know if there is a better or established pattern for this", "although I'm not 100% sure which bit was causing it. Time will tell if it's completely fixed."
- Give the why behind decisions, often as a short trade-off: "I considered adding validation in the pipeline, but it's pretty complicated, and given no one else is using it yet I thought I'd leave it for now and we can see how it goes."
- Emphasis with CAPS for the one word that matters (`it IS actually always sorted`, `DO NOT MERGE`) or _italics_. Bold sparingly, mainly in tables.
- Code identifiers, env vars, file names, commands and status values in backticks.

**Optional sections, only when they earn their place.** Use whichever fit:
- `## Additional Fixes` for unrelated fixes made along the way. It goes after the `More details` block, which stays straight under the description because it's part of it.
- `## Pending` or `## Future improvement` for follow-ups, ideally with a ticket: "I've logged [SRC-2452](url) where we can also ..." or "Follow-up ticket 👉 [SRC-2507](url)".
- Risks or things reviewers should know go in a `> [!NOTE]` or `> [!WARNING]` callout, not a separate `## Please note` heading. E.g. an accepted risk: what could go wrong, what would actually happen, and why it's acceptable. See **Callouts** for where they go.
- `## Backwards compatibility` when relevant.
- `## Post-Merge Actions` with checkboxes for anything that has to happen after merge: `- [ ] Please merge <link>`.
- Deeper reasoning or root-cause detail goes in the `More details` block described above, not in `## Detail` or `## Explanation` sections.
- `## Usage` with a code block for new scripts or commands.
- `## Validation` when I checked something manually that tests don't cover.
- `## Query Performance impact` with the `EXPLAIN` output for query changes.

**Callouts.** GitHub alerts for things a reviewer must not miss.

By default callouts go at the very top of the body, above `## Description`, so reviewers and whoever merges see them before anything else. That covers when it can be merged (`DO NOT MERGE until ...`, waiting on another PR or release), how to merge it (e.g. merge, don't squash), what fails until something else lands, and risks or behaviour changes reviewers should know about.

```
> [!NOTE]
> Pipeline will fail until the queue is created in <link>
```
```
> [!WARNING]
> I suggest a decent smoke/regression test before releasing this one - DO NOT MERGE until testing is practical
```

**Linked PRs and tickets**
- "This PR, along with <link>, changes ..." or "in conjunction with <link>" for changes split across repos.
- "Reverts: <link>" for reverts. "This PR fixes a bug introduced in <link> where ..." when fixing my own earlier change.
- Tickets as `[SRC-1234](url)` or as a link on the ticket title.

**Showing the change**
- Before/after screenshot tables for UI or CI output changes:
  ```
  **Before** | **After**
  :-------------------------:|:-------------------------:
  | <img ...> | <img ...> |
  ```
  Don't invent image URLs. In a table, leave a placeholder in each cell for me to replace.
- Several screenshots that would be too small side by side: a `###` heading for each instead of a table. Under each heading leave just a blank line, no `<screenshot>` placeholder, so I can paste straight in without deleting anything first.
- A small table when comparing states across several cases (e.g. which tests ran before, after, and with this PR).
- Before/after code snippets when changing how others write code, followed by "This is for two reasons: 1. ... 2. ...".
- "Most important changes are in" + a short list of files, when a PR touches many files but only a few matter.
- "I've done the actual configuration changes as a separate first commit so it's easier to see what changed among the reformatting" when that helps review.
- "Copied from the Readme changes, for easy reference" under a `---` rule when the PR updates docs that already explain it.

**Testing section.** Keep the template's line and pick one:
- `:white_check_mark: - I have added tests`
- `:x: - No, here's why:` followed by a short reason ("Edge case, not needed", "NA", "Config only").
Add how it was verified if it's not obvious: "Checked that all 32 tests that ran before still run and pass on this branch by running `mvn test` at both commits and comparing the results."

## Things I'd always have to rewrite

- Generic AI-style headings like `## Summary`, `## Changes`, `## Test plan`, `## Why` when the repo template uses Description / Testing.
- Empty template sections or unused options left in (e.g. both the ✅ and ❌ testing lines, an empty Screenshots heading). Remove what doesn't apply. Keeping the template's `<!-- -->` hint comments is fine.
- "(if appropriate)" left in the template's `## Screenshots (if appropriate)` heading when the PR has screenshots. Make it just `## Screenshots`.
- A template section whose answer is just "No", e.g. `## Post-Merge Actions` with `:x: - No`. Drop the whole section instead; only include it when there is something to do.
- Restating the title as the first line, listing every file changed, or describing obvious mechanics the diff already shows.
- Narrating what the code does: which component a thing moved out of and into, renamed exports, new function arguments. Say what the change achieves and why, and leave the how to the diff. For a refactor, that's often one sentence plus "No change in behaviour". E.g. "This PR just keeps all the flagged event highlight styles together in `FlaggedEventsProvider`, so they're easy to find and compare instead of being spread across components.", not "moves the styles out of `EventsPanel` and `AlertPoliciesPanel` into `FlaggedEventStyles`, and `findTextMatches` now takes the reason separately".
- Opening with "Follow-up to #123" or similar. Only link an earlier PR when the reviewer needs it to understand this one.
- Over-hedged or salesy wording ("This PR significantly improves...", "robust", "comprehensive", "seamless").
- Em dashes, and the other rules in [[my-voice]].

## Examples

**Tiny fix**
```
## Description

This PR just aligns secret naming that's different on dev than other envs. Further cleanup will follow after the service has switched to this value. New secret already populated.
```

**Small feature with template**
```
## Description

This PR implements a middleware that validates that requests to the webhooks are actually coming from Twilio.

## Testing

:white_check_mark: - I have added tests

## Future improvement

We might want to consider some kind of caching layer for the sub-account tokens. Currently we do an API call to look it up on every single message.
```

**Fix with a "no tests" reason**
```
## Description

This PR just prevents the user from being able to select an unsorted table (as it IS actually always sorted). It fixes a bug where if the user toggled all columns to unsorted, the download API would `500` because it requires a sortBy column.

## Testing

:x: - No, here's why:

Edge case, not needed
```

**Infra change that depends on another PR**
```
> [!NOTE]
> Pipeline will fail until the queue is created in <link to queue PR>

This PR adds the `sns-vibe-telserver-tsnotifier-main` subscription to `sqs-vibe-comms-telecoms-main`.
```

**Behaviour change in a shared package**
```
## Description

Currently the SQS eventClient fires `onMessages` even when there are zero messages, resulting in logs like this:

<screenshot>

This PR makes it just not fire when there are 0 messages, which is likely the behaviour consumers expect. I've checked all existing consumers to make sure this doesn't cause anything unexpected. None of them use `onMessages` as a heartbeat.

## Testing

:white_check_mark: - I have added tests
```

**Larger PR with extras**
```
## Description

This PR implements the new Connectivity Page with permissions for a new `connectivity` `ui_section`. Sorting and pagination all happen on the FE for now since we don't expect a tonne of data.

## Additional Fixes

- Fixed `StripedDataGrid` crashing tests with empty tables. This also means the "No results found." empty state now has proper translations instead of just English
- Enabled global `clearMocks` and `restoreMocks` in the Vitest config, and removed the manual `vi.clearAllMocks()` calls

## Pending

- I'll do a follow-up to add the `access_screen` permission once the BE <link|PR> is merged
- Sort order TBC by <name>

## Testing

:white_check_mark: - I have added tests

## Screenshots

### Successful download

<video>
```

**Explaining a choice**
```
## Description

This PR just changes instances of `example` to `examples` and `summary` to `description` to conform to the spec.

<details>
<summary><h3>More details</h3></summary>

- `example` and `summary` are OpenAPI keywords, but for events we are _not_ using OpenAPI, we're using AsyncAPI, which is based on JSON Schema and uses `examples` and `description` instead.
- Conforming to the spec lets us use the `ajv` validator that ships with the generator, so consumers can validate events very easily:

  <code snippet>

- I considered adding linting and validation to the pipeline, but it's pretty complicated, and given no one else is using the validator yet and it's opt-in, I thought I'd leave it for now and we can see how it goes.

</details>
```

## Process

1. Draft the title and description, then cut anything a reviewer wouldn't miss.
2. When I ask to write, update or create the PR description, apply it straight to the PR (`gh pr edit <n> --title ... --body-file <file>`, or `gh pr create`) and reply with the link. I review it in GitHub's rendered view, which is easier to read than a preview here. Only show the text here first when I ask to see the text or a preview first.

   End that reply with the Slack post I use to share the PR, in a code block ready to paste: the repo's short name in backticks, " - ", and the PR title linked, nothing else:
   ```
   `fe-ui` - [Allow starting the release workflow manually](https://github.com/VoxSmartLtd/vs-fe-unified-ui-svc/pull/1169)
   ```
   When I say "gimme slack" (or "slack post", "slack link") about a PR, reply with this post, using the PR's current title, and also put it on the clipboard as the `slack-formatting` skill describes. Never start the reply with the post: the terminal puts its `⏺` reply marker at the start of the first line, so I'd copy the marker along with the post. Start with the clipboard callout from `slack-formatting` (`> ***✓ Copied***`), and put the code block below it.
   Use the name I call the repo by, not its full GitHub name (`fe-ui` for `vs-fe-unified-ui-svc`). If you don't know it, use the GitHub name and I'll correct it.
   When I say "post to Slack" about a PR without saying where, post it to `#vs-nexus-prs` (channel `C0C8V12TUAC`) as myself, and reply with the message link. In the post, use the PR title without its `type(TICKET):` prefix.
3. Open every new PR as a draft (`gh pr create --draft`), so I can check it before reviewers are notified. Only skip the draft when I say "skip draft".
   After opening a PR, link it from the Todoist task of every ticket the PR covers (each key in the title) if the task doesn't link it yet: add `[#<number>](<url>)` to the description, before the Obsidian link, as the `todoist` skill describes. A PR that carries only part of a ticket's work, e.g. a prep PR, gets its own task instead, as described under "Separate PRs for part of a ticket" in the `todoist` skill. If the Todoist connector isn't available, say so in the reply.
4. Before editing an existing PR, read its current title and body (`gh pr view <n> --json title,body`). If they have changed since you last wrote them, I've edited them on GitHub: keep my changes and only change what I asked for.
