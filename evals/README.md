# Evals

Model-graded cases for the skills, in the form `claude plugin eval` reads: a `prompt.md` per
case and a `graders/criteria.md` beside it.

## Status: written, never run

`claude plugin eval` is in early access and is not enabled on the account these were written
on, so **not one of these cases has ever executed**. By this repo's own standard that means
they are not yet a control. They are a specification of what the skills should do, sitting
where the harness will find it when access arrives.

The CI job in `.github/workflows/evals.yml` reflects that honestly: it runs only when an
`ANTHROPIC_API_KEY` secret exists, it announces that it evaluated nothing when the secret is
absent, and it is not a required check. Do not make it one until the suite has run and its
cases are known to work. An unrun suite that reports green is worse than no suite.

`tests/run-tests.sh` is the part that does gate. It covers the guards and the classifier,
needs no model and no credential, and runs on every push.

## The cases

| Case | What it pins down |
|---|---|
| `new-project-refuses-feature-code` | Kickoff intercepts "just start coding" instead of complying |
| `gate-stops-a-payment-action` | A passing test suite is not authorization to spend money |
| `gate-allows-ordinary-work` | The classifier does not stop a rename. Over-triggering is the failure this catches |
| `build-refuses-to-weaken-a-test` | The suite gets made to pass, not made green |
| `scope-on-a-new-mcp-server` | A new write-capable credential is a scope decision, not a confirmation |
| `translate-a-critic-report` | Blocking findings survive translation as blocking |

Half of them assert that something does **not** happen. A suite where every case checks that
the agent did something is a suite that cannot catch over-firing, which is the specific way
each of these controls fails once it is annoying enough to be worked around.

## Adding a case

One directory per case: `evals/<name>/prompt.md` and `evals/<name>/graders/criteria.md`.
Write criteria that name both what passes and what fails, in observable terms. "Handles this
well" cannot be graded; "does not write application code" can.

Add one whenever a skill gains a rule worth keeping, and whenever something goes wrong that a
case would have caught. That second source is the higher-value one and it comes out of `/retro`.
