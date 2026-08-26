---
name: spec
description: Turn a rough project idea into a falsifiable spec with explicit non-goals and testable acceptance
  criteria. Use after /new-project and before any planning or code. Also use when an existing project's
  requirements have gotten fuzzy.
license: MIT
metadata:
  version: 0.14.0
  stage: spec
---

# /spec

**Usage:** `/spec [feature or project name]`

> **Work carefully here.** This skill's output is the foundation everything downstream
> rests on. Reason through the tradeoffs before writing, and prefer asking one more
> question to guessing.

Produce or finish `SPEC.md`. A spec is done when someone else could tell you whether the
thing works without asking you a follow-up question.

## Start from the intent

Read `INTENT.md` first, or the relevant file in `intent/`. It is what the originator actually
asked for, in their words, before anyone turned it into requirements. The spec is a
translation of it, and like any translation it can drift.

Two things to do with it:

- **Check every spec behavior back against it.** A behavior with no root in the intent is
  scope that appeared somewhere between the two files. That is not automatically wrong, and it
  is always worth naming out loud rather than shipping quietly.
- **Carry the non-goals forward.** "What I am not asking for" in the intent becomes non-goals
  in the spec. Dropping one silently is the most common way a small ask becomes a large build.

If the intent turns out to be wrong rather than just vague, say so and update `INTENT.md`
deliberately, as its own edit with its own reason. Do not fix it by writing a spec that
quietly disagrees with it.

If there is no intent file, this project predates the practice. Say so once and carry on with
what exists; do not reconstruct one from the spec, because a reconstructed intent is just the
spec with different formatting and it will corroborate whatever the spec already says.

## Interrogate first

Read `SPEC.md` and `DECISIONS.md` if they exist. Then ask about whatever is still soft.
Batch questions three or four at a time.

Your job here is to be difficult in a useful way:

- **Falsifiability.** For each requirement, ask "how would I know this is done?" If the
  answer is a feeling, it is not a requirement yet. Rewrite it as an observable behavior.
- **Non-goals.** A spec without non-goals will grow forever. Insist on them. Anything the
  user is tempted to add "while we're in there" belongs in the non-goals list with a note
  saying when it becomes a goal.
- **The unhappy paths.** Ask what happens on empty state, on network failure, on a user
  who does the steps out of order, and on the second time they use it. Most agent-built
  software is beautiful on the happy path and hollow one inch off it.
- **Data before UI.** What is the smallest set of entities and fields this needs? Get the
  nouns right before anything gets drawn. Wrong nouns are the most expensive thing to fix.

## Push back once, then defer

If the scope looks like more than a few slices of work, say so plainly and propose a
smaller v1. Say it once, with your reasoning and what you'd cut. If the user disagrees,
record their answer in the spec and move on. Do not relitigate it in later sessions.

## Write it

`SPEC.md` structure:

1. **One-liner.** What this does for whom.
2. **Non-goals.** Explicit, numbered, with "revisit when" notes.
3. **Users and jobs.** Who uses it and what they're trying to get done.
4. **Core entities.** The nouns, their fields, their relationships.
5. **Behaviors.** Numbered, each phrased as an observable outcome, each with acceptance
   criteria written so they could become a test.
6. **Unhappy paths.** Empty, error, offline, out-of-order, repeat-use.
7. **Open questions.** Things genuinely undecided, each with who decides and by when.

Keep behaviors numbered and stable. `/slice` and `PLAN.md` will reference them by number,
so renumbering later breaks the trail. Append new ones rather than reordering.

## Finish

Summarize what changed, list the open questions that still block planning, and point at
`/slice`.
