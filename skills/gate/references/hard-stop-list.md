# The hard-stop list

The list itself, why each item is on it, and what is deliberately not. `hard-stop.sh`
implements this; this file is the reasoning behind it, so a rule can be evaluated without
reading a regex.

## The test every item passed to get here

**Can the owner decide this without reading a diff?**

Every item is a business question. "Does this spend money" is answerable by someone who cannot
read code. "Is this refactor sound" is not, and that is why it is not on the list, however
much it matters. An item that needs code judgment to evaluate defeats the purpose of having a
list, because the person it escalates to cannot act on it.

The second test: **is it short enough to stay real?** A list that stops everything trains
whoever answers it to approve without reading, which is worse than no list, because it
manufactures a record of approval that means nothing. Ten categories is already at the edge.

## The categories

| ID | Category | What it covers | Why it is on the list |
|---|---|---|---|
| HS-00 | unclassifiable | Empty input, an unparseable argument, a malformed project rule | Fail closed. An action that cannot be classified is treated as hitting the list, because the alternative is a silent proceed on an unknown action |
| HS-01 | irreversible-delete | Recursive deletes, `DROP`, `TRUNCATE`, a `DELETE` with no `WHERE`, destroying a hosted resource | No undo. The cost of a wrong call is unbounded and the cost of asking is one message |
| HS-02 | shared-history | Force-push, `reset --hard`, history rewriting, deleting a protected branch | Destroys work that exists on other people's machines, where it cannot be recovered from this one |
| HS-03 | prod-migration | Any schema migration against production or live | Reversible only if a down-path exists and has actually been run. "We have a rollback script" and "we ran the rollback script" are different claims |
| HS-04 | money | Payment providers, charges, refunds, payouts, billing, committing to a paid plan or resource | Spends real money. The archetypal business question |
| HS-05 | user-comms | Email, SMS, push notifications, campaigns, store submissions, publishing publicly | Cannot be unsent. A wrong email to a real list is a permanent event, and a store submission starts a clock someone else controls |
| HS-06 | auth-path | Authentication and authorization: login, sessions, tokens, passwords, permission checks | Regulated and auth-bearing projects only. A subtle auth bug is invisible in testing and total in effect |
| HS-07 | phi-regulated | Health data, patient records, regulated identity data | Regulated projects only. A fully autonomous pipeline shipping to PHI paths without a checkpoint is the highest-risk configuration such a project can have |
| HS-08 | new-integration | First deploy of a new external integration, adding a third-party dependency | Nothing has exercised the path yet, and a new dependency is a permanent addition to the supply chain |
| HS-09 | test-integrity | Deleting, skipping, or disabling a test; weakening an assertion; mocking out the thing under test | Not in the original four categories. It is here because nobody downstream will diff the test file to notice, which makes it the cheapest way for a pipeline to start reporting success it has not earned |
| HS-10 | control-change | Editing the hard-stop list, the deny-list, the allow-list, or the agent's scope | A change to a control is not a routine change. It is the control changing, and it is the persistence mechanism a prompt injection would use |

HS-06 and HS-07 apply when the profile is `regulated`, which is also what an unset or
unrecognized profile gets. Choosing `standard` is a decision to record, not a default to
inherit.

## What is deliberately not on the list

Naming these matters as much as naming the inclusions, because each one is a plausible
addition that would make the list worse:

- **Code quality, architecture, and test coverage.** Real concerns, not answerable without
  reading code, and already owned by the critic and `/verify`.
- **Anything reversible with a bounded blast radius.** That is the entire space the list
  exists to leave alone. Full autonomy there is the point; a list that creeps into it converts
  an autonomous pipeline back into a manual one, one plausible-sounding rule at a time.
- **Reading data.** Reads are recoverable. Credential reads are handled by `/scope`, which is
  a permission question rather than an approval question.
- **Staging deploys.** If staging needs an approval to deploy to, the pipeline is wrong, not
  the list.
- **"Large" changes.** Size is a review-effectiveness problem with its own control, the PR
  size ceiling. It is not a hard stop, and treating it as one would stop routine work daily.

## False positives

The list over-triggers by design. `session` matches a saved-filters session that has nothing
to do with auth; `charge` matches a battery-charge indicator. This asymmetry is deliberate:

- A false stop costs one message and a few minutes.
- A false proceed sends the email, drops the table, or submits the build.

When one fires wrongly, log it in `DECISIONS.md` under Hard stops with the rule ID and what
was actually happening. That log is the evidence for narrowing a rule later, decided by the
owner with the pattern in front of them.

**Not** by editing the rule in the session it just blocked. An agent that can rewrite the rule
that stopped it has no rule.

## Adding a project rule

Format, in `scripts/hard-stops.project`:

```
ID~category~regex~why this is a stop
```

- Additive only. There is no subtract, by design.
- The regex is matched case-insensitively against the action text, the command, and the paths.
- A malformed line stops everything rather than being skipped, so a broken file cannot quietly
  reduce coverage.
- Write the `why` for the person who will read the escalation, not for the person writing the
  rule. "Calls the Acme production API, which is billed per request" is useful. "Acme guard"
  is not.

Good project rules name this project's specific irreversible thing: the vendor that bills per
call, the table with no backup, the integration whose sandbox and production credentials are
one character apart.

## Testing it

`scripts/hard-stop.sh --selftest` runs the built-in cases: actions that must stop, actions
that must not, and an empty input that must fail closed. Run it after any change to the script
and in CI.

The cases that must **not** stop matter as much as the ones that must. A classifier that stops
everything passes a stop-only test suite and is useless.
