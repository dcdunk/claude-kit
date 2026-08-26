---
name: build
description: Execute exactly one slice from PLAN.md, then hand the diff to an adversarial critic subagent
  before declaring it done. Use when implementing planned work. Not for exploration or debugging.
license: MIT
metadata:
  version: 0.15.0
  stage: build
---

# /build

**Usage:** `/build [slice number]`

> **Work carefully here.** This skill's output is the foundation everything downstream
> rests on. Reason through the tradeoffs before writing, and prefer asking one more
> question to guessing.

Implement **one** slice: `$ARGUMENTS`. One. Not the next two because they're related.

## Before writing code

1. Read `PLAN.md` for this slice, and the `SPEC.md` behaviors it references.
2. Read `AGENTS.md` for the project's conventions and commands.
3. Look at how the codebase already does the thing you're about to do. Match it. A
   consistent codebase that's 80% right beats an inconsistent one that's 90% right,
   because the agent working on it next has to guess less.
4. State the plan for this slice in three or four lines and start. Do not write a design
   document for a single slice.

## Test first, then lock the tests

1. Write the test for this slice, or confirm the one that exists says what the slice's "done
   when" line says. Run it. **Watch it fail.** A test that has never failed has not been shown
   to test anything.
2. Turn on implementation mode:

   ```bash
   mkdir -p .claude && echo "slice <N> - started $(date -u +%FT%TZ)" > .claude/tdd-implementing
   ```

   While that file exists, the kit's `guard-tests.sh` hook denies edits to test files, from
   the file tools and from the shell alike, and logs every attempt to
   `.claude/tdd-blocks.log`. The point is not that you would cheat on purpose. It is that
   "I'll just relax this assertion" is a thought that arrives at hour two looking reasonable,
   and the whole value of a failing test is that you cannot move it.
3. Implement until the test passes by changing the code the test is about.
4. Turn implementation mode off when the slice is done:

   ```bash
   rm -f .claude/tdd-implementing
   ```

**If the test itself is genuinely wrong**, that happens, and it is not a thing to fix quietly.
Say what is wrong with it, end implementation mode, fix the test as its own visible step with
its own reason, and start again from a failing test. Wrong test fixed in the open is fine.
Wrong test fixed on the way past is indistinguishable from gaming the suite.

## While building

- Make the change work before making it elegant. Then make it elegant before moving on,
  because "I'll clean it up later" is a lie at agent speed.
- Write the test alongside the code, not after. A test written after the fact tends to
  assert what the code does rather than what it should do.
- When you hit an unforeseen decision that affects more than this slice, stop and ask.
  Do not quietly pick and continue. Log the answer in `DECISIONS.md`.
- **Before any action that might be irreversible, spend money, or send something to real
  people, run `scripts/hard-stop.sh`.** This includes fixing a failing test or a broken
  build: a bug in a payment or auth path is still a payment or auth change, and "just go fix
  CI" is not an exemption. It is also never a licence to weaken an assertion, delete a
  "flaky" test, or mock out the thing under test. That is gaming the suite, the classifier
  stops it, and nobody downstream will diff the test file to catch it if it gets through.
- A fix is not done when the failing test passes. Add the guard that stops the same failure
  recurring silently. "Fixed" and "fixed and guarded" are different claims.
- Stay inside the slice. Things you notice that are out of scope go into `PLAN.md` under
  a "noticed" list. They do not get fixed now.

## Before declaring done: the critic

This is not optional and it is not a formality.

1. Produce the diff for this slice (`git diff`, or `git diff --staged`).
2. Delegate to the `critic` subagent with the diff, the slice's "done when" line, and the
   relevant spec behaviors. The critic has no write tools, which is the point: it cannot
   fix anything, so it has no incentive to minimize what it finds.
3. Read what comes back. For each finding, do one of exactly three things:
   - Fix it.
   - Say why it's wrong, specifically.
   - Log it in `PLAN.md` as accepted debt with a reason.

   Which of those is permitted depends on the finding's severity in `REVIEW.md`. A blocking
   finding takes the first two only: accepted debt is not an option for wrong behavior, a
   security hole, or a written project rule that was broken. An advisory finding takes any
   of the three.

   "Noted" is not one of the three. Neither is silence.
4. If the critic found something real, fix it and run the critic again on the new diff.
   Two rounds maximum, then ship what you have and log the rest.

## Before the critic: read the block log

```bash
cat .claude/tdd-blocks.log 2>/dev/null | tail -20
```

Every line is an attempt to change a test while implementing. A slice that ends with a green
suite and entries in that log is not a clean slice, and the entries go in the report. Say what
each attempt was and why it was made, and confirm the test that now passes is the same test
that was failing at step 1.

## Reporting back

The critic writes for you. Anything that reaches the owner goes through `/translate` first,
which turns findings into what they affect and whether anything is theirs to decide. A finding
you are fixing yourself usually needs one line or none. A finding being **accepted as debt**
always needs a line, because that is a decision someone other than you should get to make.

## Then

Run `/verify`. Do not mark the slice shipped in `PLAN.md` until verify actually passes.
"The tests pass" is not the same as "the thing works," which is why `/verify` exists
separately.

Commit with a message naming the slice.
