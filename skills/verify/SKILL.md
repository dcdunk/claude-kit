---
name: verify
description: Prove a slice actually works by running the real thing, not just the test suite. Use after
  /build and before marking any slice shipped, and before any deploy.
license: MIT
metadata:
  version: 0.10.0
  stage: verify
---

# /verify

**Usage:** `/verify [slice number or feature]`

Tests passing is evidence. It is not proof. This skill is for proof.

## The ladder, cheapest first

1. **Static.** Formatter, linter, typechecker. Commands are in `AGENTS.md`. If the project
   has no typechecker, note that as a standing risk in `DECISIONS.md` once and move on.
2. **Tests.** Run them. Not just the ones for this slice; the whole suite, because the
   failure mode you care about is the one you caused somewhere else.
3. **Run the actual thing.** Start the app or the service. Exercise the slice's "done when"
   the way a user would. For a UI, that means loading the page or screen and looking at it.
   For an API, that means a real request with a real payload and reading the real response.
   For a CLI, that means running the command.
4. **Break it on purpose.** Empty input. Missing field. Wrong type. Double submit. Reload
   mid-flow. This step catches more than steps 1 through 3 combined, and it is the step
   most often skipped.
5. **Spot-check the guardrails.** Open the Guardrails section of `DECISIONS.md`. For anything
   this slice touched: did a new route get its authorization check, did anything on the
   never-log list reach a log, error, or analytics event, did a secret land in source? If the
   slice added or changed a hook, an MCP server, or an agent, re-run the config audit from the
   `new-project` skill's `references/config-audit.md` rather than assuming it still holds.

6. **Check the source-of-truth rituals.** Open the table in `DECISIONS.md`. For each row
   whose asset this slice touched, confirm the ritual actually happened. If the design tool
   is authoritative for screens and this slice changed a screen in code, that drift is a
   finding, right now, not later.

## Report honestly

State what you ran and what you observed. If you could not run something, say which step
and why, rather than implying the ladder completed. An unverified step reported as verified
is the single most damaging thing you can do in this whole workflow.

Verdict: pass, pass with noted issues, or fail. If fail, say what would fix it and stop.
