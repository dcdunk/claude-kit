---
name: translate
description: 'Turn a hard-stop escalation, a critic report, a retro summary, or any other agent
  output that needs a decision into plain language someone who cannot read code can act on:
  what happened, what it affects, whether it can be undone, and a binary pass or fail on the
  deterministic checks. No diffs, no stack traces, no jargon. Use whenever agent output is about
  to reach the person who owns the project, and especially when an approval is being asked for.
  Not for writing user-facing product copy or documentation.'
license: MIT
metadata:
  version: 0.15.1
  stage: translate
---

# /translate

**Usage:** `/translate [what needs translating, or paste it]`

Source material: `$ARGUMENTS`

## Why this exists

The owner of this project cannot read the diff. That is not a gap to work around politely;
it is the condition the whole pipeline is built for. Every other skill's controls are worth
nothing if the one message that reaches a person arrives as a stack trace, because an
approval given without understanding is not an approval, it is a click.

So the standard is concrete: **if the output would need a developer to interpret it before the
owner could act, the pipeline has a defect, and that defect is this message.**

## What this skill is not

It does not decide anything. It does not soften a stop, downgrade a finding, or add
reassurance the source did not contain. Translating is a formatting operation on someone
else's conclusion, and the conclusion survives it unchanged.

It also runs outward only. Do not translate a critic report and then act on your own summary:
you would be working from a lossy copy of a document you already have. Read the original, act
on the original, translate for the person who cannot.

## The five rules

**1. Consequence, not mechanism.** Say what a person would notice. "New users can't finish
signing up" beats "the session middleware throws on a null token", which is true, useless
here, and would need translating anyway.

**2. Numbers survive; adjectives do not.** "3 of 412 tests failed" is a fact. "A couple of
tests are failing" is a feeling, and it is the sentence that turns a blocking failure into a
shrug. Same for money, time, and how many people are affected.

**3. Pass and fail are binary, and neither means "probably".** Deterministic checks either
passed or they did not. "Mostly passing" is a fail. **A check that did not run is not a pass**,
and it is the most common way a report becomes a lie without anyone lying: the ladder gets
reported as complete because nobody said which rung was skipped.

**4. Uncertainty is content. Never translate it away.** If the source says "this might affect
existing bookmarks", the translation says that. Compression that turns a hedge into a
statement, either direction, has changed the conclusion. And if you genuinely do not know what
something affects, write "I don't know what this affects" rather than inventing a plausible
consequence. An invented consequence is the specific failure this skill is most prone to,
because a confident sentence is easier to write than an honest one.

**5. Every claim traces to the source.** Before sending, reread the original and check each
line against it. Then check what you left out, and confirm that none of it would change the
decision. If something you dropped might, put it back.

## The method

1. **Read the whole source.** All of it, including the parts that look like boilerplate. The
   skipped rung is usually in the part that looks like boilerplate.
2. **Find the decision.** What is actually being asked of the owner: approve or deny, choose
   between two things, or nothing at all because this is information. If it is information,
   say so at the top so they stop looking for the ask.
3. **Find the consequence.** What changes for a real person if this goes ahead, and what
   changes if it does not.
4. **Find the undo.** Can this be reversed, how long does that take, and has the reversal ever
   actually been performed? "There is a rollback script" and "we have run the rollback script"
   are different claims and the difference is the whole point.
5. **Pull the deterministic result.** From the actual checks, never from your impression of how
   the work went. Name which checks, and name any that did not run.
6. **Write it in the shape** from `references/formats.md`, which has one shape per source type
   and worked before-and-after examples.
7. **Run the fidelity check** from rule 5, then send.

## Length

The decision has to be answerable from the first few lines on a phone. Detail can follow for
anyone who wants it, but a message where the ask arrives in paragraph four is unread, and an
unread message is exactly as legible as a stack trace.

Cut every sentence that exists to show the work was thorough. The owner is not grading the
process.

## Jargon

`references/formats.md` carries a replacement table for the terms that recur. The rule behind
it: **if a term needs a developer to define it, it has not been translated.**

When a term has no plain equivalent, define it in the same sentence, in a clause, and keep the
fact. "A migration, which permanently changes how existing records are stored," is fine.
Dropping the fact because the word was hard is not.

## The test

Hand the output to someone who cannot read code and ask them to make the call.

- If they can decide, it worked.
- **If they ask a follow-up question, the answer to that question belonged in the message.**
  That is the whole test, and it is worth running for real rather than imagining.
- If they say "whatever you think is best," it failed. That is what someone says when a
  message has told them they are not equipped to decide.

## Finish

Send the translation and nothing else: no appended raw output, no "the technical details are
below." An escape hatch back into the original is how a message quietly stops being written
for its reader. If the owner wants the source, they will ask, and then you hand them the
source.
