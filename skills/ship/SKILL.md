---
name: ship
description: Pre-deploy checklist, release, and the post-deploy monitoring window. Confirms verification,
  migrations, flags, a verified promotion gate, and a written rollback trigger before pushing to production,
  then defines what gets watched afterward and for how long, with bounded automated rollback. Use when
  a slice or set of slices is ready to go live, and for operating a release immediately after.
license: MIT
metadata:
  version: 0.17.0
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
- [ ] The promotion gate was verified to actually block a change that should not pass (see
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
- **Baseline and compare, against named bands.** For anything request-driven, watch rate,
  errors, and duration. For anything resource-driven, watch utilization, saturation, and
  errors. Which band each reading falls in, and what that band permits, is the next section.
  If the project has no instrumentation to read, say so plainly: that means the window is
  being watched by hand or not at all, which is a finding for `/retro`, not a detail to skip
  past.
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


## Control bands

"Investigate anything that looks off" is not a monitoring plan, because at 3am, alone, with a
graph that looks slightly wrong, every reading looks like it might be nothing. The fix is to
decide the response before the reading exists.

Three bands per metric, each with a fixed response:

| Band | Distance from baseline | What may happen |
|---|---|---|
| 1 sigma | Ordinary variation | **Log only.** Record it and move on. Acting here is how a band stops meaning anything, because a band that fires constantly gets ignored exactly like a guard that does |
| 2 sigma | Worth understanding | **Diagnose, read-only.** Form a hypothesis and gather the evidence for it. No writes, no deploys, no config changes, no "quick fix while I'm in here" |
| 3 sigma | Worth acting on | **Act.** Run the pre-approved runbook for this metric, or open a PR. Both go through the hard-stop classifier first, because a fix at 3am is still a change |

Classify with the script, rather than by eye:

```bash
scripts/control-band.sh --metric error_rate --baseline 0.4 --stddev 0.15 --observed 1.1
```

Exit codes are the band: 0 within, 1, 2, 3, and **4 meaning it could not be computed**. Exit 4
is not "probably fine". A band that cannot be computed is a metric nobody is actually
watching, and that is a finding in itself.

**Set `--direction`.** A metric that only matters when it rises, like latency or error rate,
takes `high`; one that only matters when it falls, like checkout completions, takes `low`.
Treating a healthy move as a breach is the fastest way to teach yourself to ignore the output.

**The 2 sigma tier is read-only, and that is enforced rather than promised.** Run the
diagnosis through the `diagnostician` subagent, which ships with this plugin and has no write
tools. An agent that can act on its own hypothesis will, and a hypothesis acted on at 2 sigma
is a change made on a guess, during a window, with nobody reviewing it.

**At 3 sigma, a fix is still a change.** The pre-approved runbook is pre-approved because
somebody decided in advance, wrote it into `docs/runbooks/`, and it does exactly what it says.
Anything outside it goes through `/gate` like any other action, and opening a PR is where it
ends, not merging one.

**Bands do not replace the rollback trigger.** They cover metrics with a baseline. The
rollback trigger covers the thing you already know would be bad, and it fires on correlated
signals rather than one metric alone. Both are written in `DECISIONS.md` before the deploy.

**A diagnosis becomes an intent.** When the window closes, anything that needs building goes
into `intent/` as a dated file, in the same form as an original ask, so `/spec` can pick it up
cold. That is what makes this a loop rather than an incident that ends when the graph recovers.
