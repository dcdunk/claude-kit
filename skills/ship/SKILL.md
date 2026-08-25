---
name: ship
description: Pre-deploy checklist, release, and the post-deploy monitoring window. Confirms verification,
  migrations, flags, a verified promotion gate, and a written rollback trigger before pushing to production,
  then defines what gets watched afterward and for how long, with bounded automated rollback. Use when
  a slice or set of slices is ready to go live, and for operating a release immediately after.
license: MIT
metadata:
  version: 0.11.0
  stage: ship
---


# /ship

**Usage:** `/ship [what's shipping]`

"Shipping" means whatever getting this in front of its users looks like: a deploy, a package
publish, a store submission, a tagged release, a merge to main. Read the pipeline recorded in
`DECISIONS.md` and skip the items below that don't apply to this project's shape. Skipping an
item because it's irrelevant is fine; skipping it because it's inconvenient is not.

## Gate

Do not proceed past any unchecked item. If something is unchecked, say so and stop.

- [ ] `/verify` passed for everything in this release, including step 3 (ran the real thing).
- [ ] Whole test suite green, not just the changed area.
- [ ] `git status` clean, on the right branch, rebased on latest.
- [ ] Migrations: reversible? tested on a copy with real-shaped data? Irreversible migrations
      need explicit sign-off, said out loud, before continuing.
- [ ] Secrets and env vars that the new code needs actually exist in the target environment.
      This is the most common cause of a deploy that passes CI and dies in production.
- [ ] The promotion gate was verified to actually block an unreviewed change (see
      `DECISIONS.md` > Pipeline). If it has never been tested, test it now, not after.
- [ ] Anything risky is behind a flag that can be turned off without a redeploy.

## The hard-stop classifier

Run the release itself through it before deploying:

```bash
scripts/hard-stop.sh --action "<what this release does>" --profile <standard|regulated>
```

Exit 1 or 2, no output, or a missing script all mean STOP. A green test suite is not an
answer to this question: "everything passed" and "someone should decide whether to do this"
are unrelated claims, and this release is exactly the kind of action the list exists for,
since deploys are where money gets spent, mail gets sent, and migrations run.

On a stop, escalate with the four items `/gate` specifies and wait. No answer is not a yes.

## Rollback trigger, written before deploy

Not "we'll roll back if it's bad." Write, in `DECISIONS.md`:

- The specific signal that means roll back (an error rate, a broken flow, a user report).
- Who or what watches for it, and for how long after deploy.
- The literal command or click sequence to roll back.

Deciding this before you deploy takes two minutes. Deciding it during an incident takes
twenty and produces worse answers.

## Deploy

Follow the pipeline recorded in `DECISIONS.md`. Narrate each step. If a step fails, stop
and report; do not improvise around a failing deploy step.

## After: the monitoring window

A release is not "shipped," it is "shipped and being watched." Define the window before you
walk away: 15 minutes for a low-traffic side project, up to 24 hours for anything with real
users. Say which and why.

- Confirm the thing works in the target environment, by using it. Same standard as
  `/verify` step 3.
- **Baseline and compare.** For anything request-driven, watch rate, errors, and duration.
  For anything resource-driven, watch utilization, saturation, and errors. Any metric
  diverging from its pre-deploy baseline is a signal to investigate before moving on, not
  after the window closes. If the project has no instrumentation to read, say so plainly:
  that means the window is being watched by hand or not at all, which is a finding for
  `/retro`, not a detail to skip past.
- **Watch for the rollback signal** you wrote in `DECISIONS.md`, for the window you defined.
- **Bound automated rollbacks.** If rollback is automated, it stops after N consecutive
  attempts and escalates rather than looping. A rollback that keeps re-triggering is worse
  than the original incident, and with nobody watching it will not self-correct. Trigger on
  correlated signals rather than a single metric, so it does not flap on noise.
- Update `PLAN.md`: mark slices shipped.
- Write two or three lines of release notes into `CHANGELOG.md`.
- **Log what happened with enough context to reconstruct it later**: what shipped, what was
  watched, what the numbers did, what was decided. Outcomes alone are not enough; the
  decision trail is the thing that is impossible to recover after the fact.
