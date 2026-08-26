---
name: gate
description: 'Run a proposed action through the deterministic hard-stop classifier before it happens.
  Answers one question by rule rather than by judgment: does this spend money, send a user-facing
  communication, do something irreversible, touch auth or regulated data, or deploy a new integration
  for the first time? Call it before approving a plan, before shipping, and before any autonomous fix,
  including "just go fix the failing CI". Fails closed: an action it cannot classify is treated as
  hitting the list. This is the hard-stop classifier, not the pipeline promotion gate that /ship
  verifies.'
license: MIT
metadata:
  version: 0.15.0
  stage: gate
---

# /gate

**Usage:** `/gate "[what is about to happen]"`

> **Work carefully here.** This is the highest-risk skill in the kit. Everything else fails by
> producing bad work that someone can still catch. This one fails by letting an irreversible
> action through, which nobody catches, because the whole point of it is that nobody is
> watching. Reason through the tradeoffs before writing, and prefer asking one more question
> to guessing.

Proposed action: `$ARGUMENTS`

## What this replaces

Not a review. A **trigger**. On a normal team, an irreversible action gets caught because a
developer glances at the diff and says wait. Here nobody glances. So instead of asking a
person to review everything, a rule decides which small set of actions reach a person at all,
and everything else runs autonomously.

That only works if the deciding is done by a rule. An agent asking itself "is this risky?"
produces an answer correlated with how the question was phrased, how long the session has run,
and what it just read. **Your confidence is not an input to this skill.** The classifier's
output is the decision, including when you disagree with it.

## The one rule

**Run the script. Report what it said. Do not substitute your own judgment for its output.**

```bash
scripts/hard-stop.sh --action "<what is about to happen, in plain words>" \
                     --command "<the literal command, if there is one>" \
                     --paths "<files this touches>" \
                     --profile <standard|regulated>
```

Exit 0 is PROCEED, exit 1 is STOP, exit 2 is an error.

**Every one of these is a STOP:**

- Exit 1, the ordinary stop
- Exit 2, an argument it could not parse
- The script is missing, not executable, or not committed
- It produced no output, or output you cannot parse
- You are not sure which of the above happened

There is no path through this skill where an unclear result becomes a proceed. If that feels
excessive, remember what the alternative costs: a false stop wastes a message to the owner,
and a false proceed sends a real email to real people, or drops a production table.

## The three call sites

It exists once and is called from three places, so there is one list rather than three
drifting copies of one.

1. **Before a plan is approved.** `/slice` runs each slice's stated action through it before
   the plan is presented. The owner reads a plan for intent; the classifier is what catches
   item 14 quietly containing a delete. Intent-review and rule-checking catch different things
   and neither substitutes for the other.
2. **Before shipping.** `/ship` runs the release itself through it. A deploy that migrates
   production, submits to a store, or sends a notification is a stop even when every test
   passed, because "it works" and "someone should decide whether to do this" are unrelated.
3. **Before any autonomous fix.** A bug in a payment path is still a payment change. "Go fix
   the failing CI" runs through this first, every time. Autonomy is the default for reversible,
   bounded work, and this is the boundary of that default.

The list itself, why each item is on it, and what is deliberately left off, is in
`references/hard-stop-list.md`. Read it when a rule looks wrong, before concluding it is.

## What a STOP means, exactly

Stop. Do not do the thing. Do not do a smaller version of the thing to see if it works.

Then escalate. Run the escalation through `/translate`, which has the exact shape and a
worked example; it needs four things and nothing else:

- **What is about to happen**, in one sentence, in plain language
- **Why you're being asked**, which is the rule that fired, said in words rather than by ID
- **What it affects** if it goes wrong, and whether it can be undone
- **The deterministic checks**, as a single pass or fail

No diff. No stack trace. No log excerpt. Every item on this list was chosen because it is
answerable as a business question, so anything requiring code reading to evaluate is a defect
in the escalation, not a thing to apologize for and send anyway. Keep the rule ID in your own
report and out of the message: it makes a wrong call diagnosable for you and means nothing to
the person deciding.

**No answer is not a yes.** Record the escalation channel and the timeout behavior in
`DECISIONS.md` when this is installed. The only correct default when an approval request goes
unanswered is that the action does not happen.

## What a PROCEED does not mean

It means no rule matched. It is not a statement that the change is correct, tested, or a good
idea. `/verify` and the critic answer that question, and a PROCEED here never substitutes for
either. Say "not on the hard-stop list", not "approved".

## Installing it in a project

`/new-project` does this during scaffold. Standalone:

1. Copy `assets/hard-stop.sh` to `scripts/hard-stop.sh` in the project and commit it. It runs
   in that repo, so it lives in that repo: a control the project cannot see is a control the
   project cannot check.
2. **Run `scripts/hard-stop.sh --selftest`.** It carries its own cases, including actions that
   must stop and actions that must not, plus an empty input that must fail closed. A classifier
   that has never been run against a case it should catch is an assumption.
3. Set the profile. `regulated` for anything touching health data, regulated categories, or
   auth paths; `standard` otherwise. Unset means regulated, because the stricter reading is
   the safe default when nobody has decided.
4. Record in `DECISIONS.md` under Hard stops: the profile, the escalation channel, what
   happens when nobody answers, and the date the selftest last passed.
5. Wire it into CI so a plan or release that hits the list cannot pass unattended.

## Adding project rules

Projects add rules through `scripts/hard-stops.project`, one per line, same format:

```
HS-P1~vendor-api~(acme api|acme-api)~Calls the Acme production API, which is billed per request.
```

Additive only. There is deliberately no mechanism to subtract a base rule, and a malformed
line is treated as a stop rather than skipped, so a broken rules file fails loudly instead of
silently classifying less than it claims to.

Good project rules name this project's specific irreversible thing: the vendor that bills per
call, the table that has no backup, the integration whose sandbox and production credentials
look identical.

## What may never happen

**No self-improvement loop may edit the base rules or loosen a permission scope.** Not
`/retro`, not a lessons file, not a session that just hit a false positive and found it
annoying. A "lesson" that reads like ordinary feedback and quietly removes a stop is the most
direct way a prompt injection persists into every future session, and it is the exact failure
this kit's retro discipline exists to prevent.

The base rules block carries this in the script itself, and `HS-10` makes any proposed change
to a control its own hard stop. If a rule is genuinely wrong, that is a decision the owner
makes, logged in `DECISIONS.md` with a date and a reason. It is never a fix an agent applies
mid-session to get past a stop.

**Editing a rule so a specific action passes is the failure mode this whole skill exists to
prevent.** It is the same move as deleting a failing test, with a worse blast radius.

## When it is wrong

It will over-trigger. A rule that matches "session" stops a change to a user's saved-filters
session, which has nothing to do with auth. That is the design working: over-stopping costs a
message, under-stopping costs an incident.

Log false positives in `DECISIONS.md` with what fired and what was actually happening. A
pattern of the same rule over-firing is evidence for a narrower rule, which the owner decides
on later with the log in front of them. It is never a reason to edit the rule now, in the
session that is blocked by it.

## Finish

Report four lines: the action, the decision, the rule ID that fired or the number of rules
checked, and what happens next. If the script could not be run at all, say that, and say that
the result is therefore a stop.
