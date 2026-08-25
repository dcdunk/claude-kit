---
name: slice
description: Cut a spec into vertical slices that each ship and each can be verified independently, and
  write them to PLAN.md. Use after /spec, or when the current plan has gone stale.
license: MIT
metadata:
  version: 0.12.1
  stage: slice
---

# /slice

**Usage:** `/slice [optional: area to re-slice]`

> **Work carefully here.** This skill's output is the foundation everything downstream
> rests on. Reason through the tradeoffs before writing, and prefer asking one more
> question to guessing.

Turn `SPEC.md` into `PLAN.md`: an ordered list of slices, each one independently
shippable and independently verifiable.

## What a slice is

A slice goes all the way through the stack and produces something a person can look at
and judge. "Set up the database" is not a slice. "A user can save one note and see it
after reload" is a slice, even though it drags schema, storage, and UI along with it.

Test every candidate slice against three questions:
1. When it's done, is there something I can *run and look at*?
2. Could I stop the project here and have something that isn't broken?
3. Can I tell it works without reading the code?

If any answer is no, it's a task, not a slice. Merge it into the slice it serves.

## Sequencing

- **Slice zero is the long poles.** Anything with an external clock (store review, domain,
  API approval, compliance) goes first and runs in parallel with everything else. Pull
  these from `DECISIONS.md` Phase 4.
- **Riskiest assumption early.** Find the slice that would kill the project if it turned
  out to be impossible, and put it near the front. Do not sequence easy-to-hard; sequence
  by what you'd most regret learning late.
- **Thin the first real slice until it's almost embarrassing.** The first slice's job is
  to prove the pipeline works end to end, not to be impressive.

## Size

Each slice should be one focused working session. If a slice needs more than that, split
it. Slices that span sessions lose context in the middle and come back subtly wrong.

## Write PLAN.md

For each slice:

```
## Slice N: <name>
Status: not started | in progress | shipped
Spec behaviors: #3, #4
Done when: <observable outcome, verifiable by /verify>
Touches: <files or areas, best guess>
Permissions: <standing scope only | the specific tool, credential, or domain this
              slice needs beyond it, and why>
Risk: <what might go sideways, or "none obvious">
```

**On the permissions line.** Read the Agent scope section of `DECISIONS.md` before writing it.
Most slices need nothing beyond the standing scope, and "standing scope only" is the answer
you should be writing most of the time. When a slice genuinely needs more, say so here rather
than letting `/build` discover it as a permission prompt mid-session and approve it in the
moment, which is how a scope decision gets made by accident. A slice that needs a new
credential or a new domain is a signal to re-run `/scope`, not a reason to widen quietly.

Keep the whole plan on one page. If it doesn't fit, the v1 scope is too big and you should
say that out loud rather than quietly writing a twenty-slice plan.

## Run the plan through the classifier

Before showing the plan, run each slice's "done when" and its permissions line through the
hard-stop classifier:

```bash
scripts/hard-stop.sh --action "<slice N: done when ...>" --profile <standard|regulated>
```

This is not a second opinion on your plan. It catches the thing plan-reading is worst at: a
twelve-item list where item nine quietly contains a delete, a migration, or an email send.
Reading for intent and checking against a rule catch different things.

Mark every slice that stops, with the rule ID, so the owner sees which parts of the plan need
a decision before `/build` reaches them rather than discovering it mid-session. A stop here
does not remove a slice from the plan; it schedules an approval.

If the script is missing, this project has not run `/gate` to install it. Say so rather than
skipping the step.

## Finish

Show the ordered slice list, name the riskiest one and why, name any slice that hit the
hard-stop list and which rule fired, and point at `/build 1` (or whichever slice is first).
