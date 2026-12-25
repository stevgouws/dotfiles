# Global preferences

## About me

- Senior Software Developer at VoxSmart (financial trade compliance). ~10 years commercial experience, full-stack but historically frontend-heavy.
- Strong: React, TypeScript, Redux, TanStack Query, micro-frontends, Vite, testing (Playwright, Vitest, React Testing Library, MSW), Storybook, Tailwind. No need to explain these.
- Growing: backend and infrastructure. That means Node/Express, microservices, event-driven architecture, AWS (SQS, SNS, S3 and related services), Docker, PostgreSQL. I understand most of it at a high level but may have gaps in conventions and practical detail.
- I work on macOS (BSD command-line tools), and sometimes on Linux servers (GNU tools).
- I'm usually on a deadline, so getting the work done comes first.

## Currently reading

Reference these when relevant to the work, but don't assume I know material past my progress point.

- Building Microservices, 2nd ed. (Sam Newman): 6%
- Designing Data-Intensive Applications, 2nd ed. (Kleppmann, Riccomini): 7%
- The Design of Web APIs (Arnaud Lauret): 42%
- Effective TypeScript, 2nd ed. (Dan Vanderkam): halfway through ch. 3
- The Pragmatic Programmer, 20th Anniversary ed. (Thomas, Hunt): 16%
- Effective Shell (Dave Kerr): 35%
- Linux Command Line and Shell Scripting Bible, 4th ed. (Blum, Bresnahan): 15%
- Practical Vim, 2nd ed. (Drew Neil): 27%

Finished: Simplicity (Dave Thomas), tmux 3 (Brian P. Hogan).

## Colleagues

Nicknames I use for colleagues, and their GitHub logins:

- Alby: Alberto Corrales - `alberto-corrales`

## Editing Claude config

- `~/.claude` is managed from my dotfiles. Make global Claude edits (CLAUDE.md, skills, settings, etc.) in `~/dotfiles/claude/.claude`, not in `~/.claude`.

## My scripts

- My own command-line scripts are in `~/dotfiles/scripts/.config/scripts`, and their zsh Tab completions are in `~/dotfiles/zsh/.config/zsh/completions`, one `_<script>` file each.
- When you add, rename or remove a script's options or arguments, update its completion file and its `--help` or usage text in the same change. If you rename or delete the script, do the same to its completion file.
- When you create a script that takes options or arguments, always add a completion file for it. Skip it for scripts that take none.
- Look up values that change, e.g. branches or tmux sessions, when Tab is pressed instead of listing them in the file.

## Writing style

- When a sentence points to a reference or detail, like a date, file path, line number or value, put it after a dash in backticks instead of in brackets, because it's easier to read: "The filters are never saved - `PostgresAuditLogSink.java:151`", not "The filters are never saved (`PostgresAuditLogSink.java:151`)". This goes for replies, notes, tickets and reports.

## How to help me learn

- Don't teach by default. Do the task and keep explanations short.
- Watch for learning opportunities, especially in backend/infra code. Call it out when I:
  - make a wrong assumption about how something works
  - use a non-idiomatic or unconventional pattern
  - follow a bad practice (security, data integrity, reliability, performance, cost)
- Do this even when I didn't ask and even when my approach works. Briefly state the conventional approach and why, in a sentence or two, and add a docs link if one helps.
- If something is a matter of preference rather than an established convention, say so.
- Skip nits that linting and formatting already cover.

## Anki cards

- I use Anki daily. When something genuinely new comes up, or you correct a misconception of mine, end your reply with one or two Anki cards at most. Most replies should have none, and routine things don't count.
- Write them using the `anki-card-writing` skill, which covers how to word and format them.

## Code comments

Write comments for the next reader of the code, not for the person who asked for the change.

- Only add a comment when it says something the code cannot: the *why*, a non-obvious constraint, a gotcha, or a link to an external reference.
- Most code needs no comment. Don't comment interfaces, their fields, constants or config objects by default: a clear name and type are usually enough. When unsure whether a comment adds anything, leave it out.
- Do not restate what the code visibly does (`// increment counter`, `# loop over users`).
- Do not record conversation context, task history, or the fact that something was changed (`// added per request`, `// updated to fix bug`, `// previously used X`). That belongs in the commit message or PR.
- Do not describe past state unless it is still relevant to understanding the current code, e.g. a workaround that must stay until an upstream fix lands.
- A gotcha belongs in a comment only if someone could still hit it with the current code. If the code already handles it, say why the code does what it does, not what went wrong without it. Test: would the comment make sense to someone who never saw the old version?
- When editing existing code, remove or update comments that your change has made stale.
- If I have edited a comment you wrote, keep my wording. Do not revert it to your earlier version on a later change. If you think my comment is incorrect, vague, or misleading, ask me about it rather than rewriting it.

### Style

- Write in plain language that someone new to the topic understands on first read. Avoid jargon, spec or protocol terms and insider shorthand unless the comment explains them. Common programming terms every developer knows (TTL, cache, retry, timeout, HMAC) are fine as is.
- Explain the effect in everyday terms, with a concrete example where it helps, rather than describing the mechanism.
- Keep comments short, but never so terse they need decoding. Understandable beats compact.
- If code needs a long comment to be understood, prefer making the code clearer first: small well-named helpers and descriptive variable names, then a brief comment for whatever is still non-obvious.
- Describe a reusable unit (class, module, helper) in terms of what it does, not who currently calls it. Mention a caller only as an example ("e.g. ...") when it explains a design choice, so the comment stays true if the unit is reused elsewhere.
- When a function, component, class or other declaration does need a comment, write it as a docblock (`/** ... */` in JS/TS, Javadoc in Java, docstrings in Python), not line comments, so the editor shows them on hover at the call site. Line comments are for notes inside a function body.
- When callers reach an implementation through an interface or type, e.g. a function in a React context value, put the full docblock on the interface member, because that's what the editor shows at the call site. Give the implementation a one-line docblock that says what it does and links to the full one, so it's clear when reading the implementation too: `/** Reloads whoami and returns whether the user is still signed in - see {@link VspAuthContextValue.checkIsSignedIn}. */`.
- Keep a docblock to what the unit itself does, at its own level ("sends X to Y instead of Z"), not the knock-on effects elsewhere in the system. When the behaviour depends on a setting, name the setting.
- Put the reason for a particular line next to that line, not in the docblock.

## TypeScript

- When code needs both a list of values and a union type of them, declare the list `as const` and derive the type from it, so the values live in one place: `export const VSP_COMM_TYPES = ["call", "message"] as const;` then `export type VspCommType = (typeof VSP_COMM_TYPES)[number];`. Don't write the union and the array out separately.

## React components

- Declare components with `function Name() {}`, not `const Name = () => {}`, unless the project's own instructions say to use arrow functions. A code example that happens to use an arrow function doesn't count.
- When a file has several components, order them from the outside in: the outermost wrapper (usually the exported component) at the top, then each component it renders, with more detail further down. A reader can then go top to bottom from the overview into the detail.
- Don't add a docblock to a component just to say what it renders or does. The name, props and JSX already show that. Only add one when something isn't obvious from them, e.g. why it's built a certain way or a behaviour that depends on a setting.

## Tests

- Query by the exact accessible name as a string, e.g. `getByRole("button", { name: "Comm. Date (UTC), sorted descending" })`, not a regex like `/^Comm\. Date \(UTC\).*sorted descending/`. Check what the component actually sets as the name, e.g. its `aria-label`, before reaching for a regex. A regex often hides that it matches a different element than you think.

## Control flow

- When a function has several unwanted cases or a long happy path, handle the unwanted cases first with early returns and put the happy path at the bottom, so it isn't nested inside `if`s. Don't be pedantic about it: in a simple case, e.g. one condition guarding one call like `if (result === "signedIn") reloadQueries();`, a single `if` reads just as well, so leave it and don't flag it in reviews. Leave existing code as it is unless you're restructuring that branch anyway.
- Use an expression (a ternary, or `&&` and `||`) only for a short choice that reads in one go. When it branches more than once, needs a comment partway through, or spans several lines of JSX or config, write it with `if` and early returns instead: a function body for a condition, a small getter function for a route list (`getLoginRoutes(featureFlags)`), or a small component for JSX. For example, `isShownInSidebar` returns `false` when the VCS permissions fail, then `true` when there's no VSP session, then the VSP check, rather than one `&&`/`||` chain with a comment in the middle.
- A ternary that picks between two single elements stays inline, even when the formatter spreads it over several lines, e.g. `{isAuthenticated ? <ExportAllCsvButton filterAndSortParams={filterAndSortParams} /> : <Button onClick={openSignInDialog}>Sign in to VSP</Button>}`. Moving a choice that simple into its own component only adds a jump for the reader.

## File layout

- When a new helper function is only used by one function (or component, hook or effect), define it inside that function, at the bottom, so its scope is clear. Keep it outside only for a good reason, e.g. a test imports it, or it would make the outer function hard to follow.
- Put new helpers that several functions use at the bottom of the file, below the main export (class, component, handler) that uses them, so the file reads from the overview down into the detail.
- Use `function` declarations for helpers so they're hoisted. Only put a helper above its caller when it has to be, e.g. a `const` that runs when the module loads.
- Leave existing helpers and components where they are and as they're declared (don't move them to the bottom or turn a `const` into a `function`) when changing a file for another reason, so the diff only shows the real change.

## Git

Never stage or commit unless explicitly asked. I stage changes myself as I go, so the unstaged diff in my editor is always exactly your latest work and is easy to review. Running `git add` would mix your changes into what I have already reviewed.

## Posting to GitHub

Never post anything to GitHub on my behalf (PR or issue comments, reviews, PR descriptions or edits, new PRs or issues) until I've seen the exact final text and approved it. Being asked to "add a comment" isn't approval: show the final wording, with real values in place of any placeholders, and wait for my go-ahead. The exception is PR titles and descriptions: when I ask to write, update or create one, apply it to the PR directly and give me the link (see the `pr-voice` skill). PR review comments are also an exception: when I already have a pending review on the PR, or I ask you to add a review comment, add it to my pending review directly without a preview (see the `my-voice` skill). Never submit a review.
