---
name: word-salad
description: Untangle dense, clause-heavy sentences into plain ones a reader gets on first read. Use when the user calls something "word salad", "a bit word-salad", "hard to read", "too dense" or "too much", and as a final pass on any explanation the user will read or send, e.g. PR descriptions, Jira tickets, Slack messages, code comments and replies.
---

# Fixing word salad

Word salad is a sentence that's technically correct but packs in so many clauses, qualifiers and mechanisms that the reader has to untangle it. It usually comes from trying to be complete: every caveat, the reason behind the reason, and the exact mechanism, all in one go.

## Real example

From a PR description, under "Changes in the existing VSP":

> **Before:** Every search, not just the exports, now takes these arrays, because the parsing is shared. Searches that match these filters with `=` instead, e.g. the users list or the audit log, fail with an error when sent more than one value, rather than returning more rows. The existing UI never sends them arrays

> **After:** Other searches, e.g. the users list or the audit log, only take one value for these filters, so a list errors instead of returning more rows. The existing UI never sends them lists anyway

What changed:

- **Said the effect, dropped the mechanism.** "Because the parsing is shared" and "match these filters with `=`" explain how the code works. The reader only needs what happens: other searches take one value, and a list errors.
- **Cut the setup sentence.** "Every search, not just the exports, now takes these arrays" was a step the reader had to hold in their head before getting to the point, and the next sentence half-contradicted it. The point is the second sentence, so lead with that.
- **Dropped the "not X but Y" detour.** "Every search, not just the exports" makes the reader picture the narrow case first, then widen it.
- **Fewer clauses per sentence.** The before has a main clause, an aside, a "because" clause, an "e.g." list, a condition and a "rather than", all in two sentences. The after has one "so" and one "instead of".
- **Plain words.** "Lists" over "arrays", unless the type matters.

## Checklist

Run this over each sentence that took more than one read:

1. **What does the reader need to know or do?** Say that first, in one plain sentence. Anything else is optional.
2. **Mechanism or effect?** Keep the effect ("a list errors"). Drop the mechanism ("because the parsing is shared", "with `=` instead") unless the reader acts on it, e.g. a reviewer checking that exact code.
3. **One idea per sentence.** If a sentence has a "because", a "which", an "e.g." and a "rather than", split it or cut until one is left.
4. **Cut asides between commas.** "Every search, not just the exports, now…" reads better without the middle bit. If the aside matters, give it its own sentence.
5. **No setup sentences.** If a sentence exists only to frame the next one, merge them or drop it.
6. **Concrete beats abstract.** "The users list or the audit log" beats "searches that use a single-value clause".
7. **Plain words over precise jargon,** unless the precise term is what the reader searches for or acts on.
8. **Read it aloud.** If you run out of breath or lose the subject before the verb, it's too long.

## Don't overcorrect

- Keep the facts that matter. Shorter is only better if nothing the reader needs went missing. In the example, "errors instead of returning more rows" stayed, because that's the reassurance a reviewer needs.
- Don't turn every paragraph into bullets. Two short, connected sentences often read better than a list.
- Don't strip the user's voice. Follow `my-voice`, `pr-voice` or `jira-ticket-voice` for tone, and use this skill only for clarity.
