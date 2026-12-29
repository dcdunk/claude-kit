# Formats

One shape per source type, a worked example of each, and the jargon table. The shapes exist so
that messages look the same every time: a reader who has seen three of these knows where the
ask is without hunting for it.

## Shape 1: hard-stop escalation

The four items `/gate` requires, plus the ask. Nothing else.

```
Approval needed: <the action, in one line>

What this does: <what changes for a real person>
Can it be undone: <yes, by <how>, taking <how long> | no>
Checks: PASS | FAIL (<which checks; name any that did not run>)
Why you're being asked: <the rule that fired, in plain words>

Reply "go" to approve or "stop" to decline. If I don't hear back, I don't do it.
```

**Before** (the raw source):

```
DECISION: STOP
RULE: HS-05 user-comms
MATCHED: (send|dispatch|blast|broadcast).*(email|sms|text|notification|message)
WHY: Sends a communication to real people. Cannot be unsent.
Slice 7: wire the welcome email to the signup handler. Tests 412/412. Staging verified.
```

**After:**

```
Approval needed: turn on the welcome email for new signups

What this does: everyone who signs up from now on gets an automatic welcome email.
  Nobody who already signed up gets one.
Can it be undone: the feature can be switched off in about a minute, but any email
  already sent cannot be recalled.
Checks: PASS (all 412 automated tests, plus a real signup on the test site)
Why you're being asked: this sends mail to real people, which is on the short list of
  things I don't do without a yes.

Reply "go" to approve or "stop" to decline. If I don't hear back, I don't do it.
```

Note what survived: the count, the irreversibility, the fact that existing users are
unaffected, and the standing default. Note what was cut: the rule ID, the regex, the slice
number. None of those change the decision.

## Shape 2: critic report

The critic writes for the agent that has to fix things. This shape is for the owner, and it
answers a different question: is anything here mine to decide?

```
<Slice or feature name>: <one line on what it does>

Working: <what was checked and holds>
Not working: <each real problem, one line each, in consequence terms>
Decisions for you: <anything genuinely a judgment call, or "none">
Checks: PASS | FAIL (<which; name any that did not run>)

<What happens next, and whether it needs you.>
```

**Before:**

```
CRITIC FINDINGS
1. [blocking] Race condition in save handler: concurrent PATCH requests to /notes/:id can
   interleave, last-write-wins clobbers the earlier body. No optimistic locking.
2. [blocking] N+1 query in list view: 1 + N queries where N = note count.
3. [minor] Inconsistent error shape vs the rest of the API.
Tests: 88/88 pass. Coverage 71%. No integration test for concurrent edit.
```

**After:**

```
Notes editing: you can write a note and it saves.

Working: saving, loading, and deleting a note all behave correctly when one person is
  using it. All 88 automated tests pass.
Not working: if the same note is open in two places at once, the second save silently
  overwrites the first, with no warning to either one. And the list page gets slower the
  more notes you have, noticeably so past a few hundred.
Decisions for you: none. Both are mine to fix.
Checks: PASS on the automated tests, but nothing tests the two-places-at-once case, so
  those tests passing is not evidence that problem is fixed.

I'm fixing both before this ships. Nothing needed from you.
```

The third finding did not survive, correctly: an inconsistent error shape is real, gets fixed,
and is not something the owner has any way to weigh in on. **Dropping a finding from the
message is not the same as dropping it from the work.** If it were being accepted as debt
rather than fixed, it would need a line, because that is a decision.

## Shape 3: retro summary

```
Session: <what got done, one line>

Changed in the project: <edits made, in plain terms>
Changed in the kit: <rules added, and what each one prevents happening again>
Deliberately not changed: <what was considered and dropped, with why>
Old copies of a changed rule: <where, and which are fixed or waiting on you, or "none">
Last rule drift check: <date>
Needs you: <anything requiring a decision, or "nothing">
```

The "deliberately not changed" line is not padding. A retro that only ever adds rules produces
a kit nobody can read within a few months, and showing the restraint is what makes the
additions credible.

## Jargon

Replace on sight. If a term is missing from this table, the test still applies: would the
owner need someone to define it?

| Instead of | Write |
|---|---|
| regression | something that used to work and now doesn't |
| race condition | two things happening at once, and the result depends on which finishes first |
| null pointer / undefined error | the code expected something to be there and it wasn't, so it stopped |
| migration | a permanent change to how existing records are stored |
| refactor | reorganizing the code without changing what it does |
| endpoint | the address the app calls to get or save something |
| dependency | an outside piece of software this project relies on |
| breaking change | a change that stops something that used to work |
| rollback | putting the previous version back |
| flaky test | a test that sometimes passes and sometimes fails without anything changing |
| coverage | how much of the code the automated tests actually exercise |
| N+1 query | asking the database once per item instead of once for all of them, so it gets slower as items are added |
| optimistic locking | a check that stops two people's edits from overwriting each other |
| idempotent | safe to do twice without doing it twice |
| stateless / stateful | forgets between requests / remembers between requests |
| CI | the automatic checks that run on every change |
| staging | the practice copy of the site, with fake data |
| feature flag | a switch that turns a feature on or off without a new release |

## What a bad translation looks like

The same critic report, translated badly:

```
Notes editing is in good shape! All tests are passing and the core flows work well.
There are a couple of minor edge cases around concurrent access and some performance
tuning opportunities on the list view, which I'll clean up. Nothing blocking.
```

Every sentence is defensible and the message is false. "A couple of minor edge cases" is a
data-loss bug that the critic marked blocking. "Performance tuning opportunities" is a page
that gets slower forever. "All tests are passing" is true and, placed there, implies the
problems are covered by tests when neither is. "Nothing blocking" contradicts the source
outright.

This is the failure mode to watch for, and it is not usually deliberate. It comes from writing
to reassure rather than to inform, one word at a time: **minor**, **opportunity**,
**cleanup**, **should be fine**. A translation is finished when it is boring and exact, not
when it sounds calm.
