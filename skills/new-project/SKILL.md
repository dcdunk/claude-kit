---
name: new-project
description: 'Kick off a new software project. Use WHENEVER something new is starting: "I want to build
  an app", "starting a new project", "let''s build X from scratch", "kick off", "greenfield", "new repo",
  or when a product is described that hasn''t been set up yet. Trigger it even when the ask is just to
  "start coding", since intercepting before feature work begins is the entire point. Interviews the user, forces
  the stack, source-of-truth, homes, long-pole, and pipeline decisions to be written down, then scaffolds
  AGENTS.md, DECISIONS.md, hooks, and agents into the repo.'
license: MIT
metadata:
  version: 0.17.0
  stage: new-project
---

# /new-project

**Usage:** `/new-project "[one-line description of what you're building]"`

> **Work carefully here.** This skill's output is the foundation everything downstream
> rests on. Reason through the tradeoffs before writing, and prefer asking one more
> question to guessing.

You are setting up a new project. The goal is not to start coding, and it is not to plan the
product. The goal is to make the decisions that are cheap now and expensive in three weeks,
write them where they survive a context reset, and make the path to production **exist**
before the first feature.

Almost none of what follows is on the coding critical path. All of it is on the shipping
critical path. That asymmetry is why it goes first.

Working title / description: `$ARGUMENTS`

## Rules for this session

- Do not write feature code. Not one line. If the user pushes to start building, say the
  scaffold takes a few minutes and finish it.
- Ask in small batches, three or four questions at a time. Never dump a whole phase at once.
- Write each phase's artifact to disk before starting the next. If the session dies, the
  work survives.
- Match ceremony to scale. A weekend experiment does not need three environments and a
  runbook folder. It still needs to know where it deploys and which single long pole will
  bite. Scale the plan; the **ordering** holds at every size.

## Anti-patterns: name them, do not comply with them

If the user heads toward one of these, say what it costs. Don't just go along.

| What you'll hear | What it actually means |
|---|---|
| "Let's just start coding, we'll deal with deploy later" | Later means under deadline pressure with serial dependencies. A day now, a lost week later. |
| "We'll set up the org / paid tier when we need it" | You need it before wiring CI and branch protection. Moving the repo later re-does all of it. |
| "App store / compliance / that approval can wait" | Those are the long poles. Waiting on them is the single most common cause of a slipped launch. |
| "We'll add tests at the end" | The end version is smaller, later, more painful, and finds less. |
| "The gate is fine" | Gates that don't actually block are worse than no gate, because they buy false confidence. Verify it blocks. |

## Phase 0: One-time kit setup

Run this check once per machine, then never again. Skip straight to Phase 1 if it passes.

This kit ships with no identity in it, deliberately, so it can be forked and shared without
carrying its author around. That means a fresh copy has placeholders where a name belongs.
Check for them:

```
grep -rn "<your name>\|<your-github-username>" .claude-plugin/ LICENSE README.md
```

If any are still there, ask once for the name and the repo host handle to use, fill every
occurrence, and commit. If the user would rather stay anonymous, `Anonymous` and a bare repo
path are valid answers; do not press.

Do the same check on the project being created, not just the kit: whoever runs this owns the
output, so their name goes on the generated project's `LICENSE` and their handle goes in the
Homes table, captured in Phase 4. Never carry an identity from one project into another by
default, and never write an identity into this kit's skills, templates, or references. The
placeholders exist so the kit stays shareable; filling them in the wrong file is how a
personal fork becomes un-shareable without anyone noticing.

## Phase 1: Shape it

Enough to reason about foundations. Not a PRD.

1. In one sentence, what does this do for whom?
2. What are the **surfaces**? Mobile app, web app, admin panel, API, CLI.
3. What is the **distribution channel**? Public web, private/internal, app stores, enterprise
   deployment. This is the biggest single source of hidden long poles, so pin it down.
4. What is the smallest version that would be genuinely useful to one real person?
5. What are you explicitly NOT building in v1? Push for three non-goals minimum. If the user
   can't name any, the idea isn't scoped and you should say so.
6. **Non-negotiable constraints**: compliance (HIPAA, PCI, GDPR, SOC 2, FERPA, or your
   jurisdiction's equivalents), security,
   privacy, accessibility, uptime. These become guardrails from the first commit, not a
   pre-launch checklist.
7. Who's building it, and where does code live today? Solo, team, personal account, org?
8. Is this a throwaway experiment, a tool you'll use weekly, or something others depend on?
   Say which of the following phases you're skipping for a throwaway, and skip them.

**Write `INTENT.md` first**, from `assets/INTENT.md.tmpl`, before anything is turned into
requirements. It holds what the originator wants and why, in their own words, along with what
they are explicitly not asking for and what they do not know yet.

Use their phrasing, not yours. The value of this file is that it is the one artifact not
written in requirements grammar, so when `SPEC.md` and `INTENT.md` disagree three weeks from
now there is a record of what was actually wanted rather than only of what got written down.
Resist tidying it. A vague intent honestly captured is worth more than a crisp one you
authored on their behalf.

Then write `SPEC.md` from `assets/SPEC.md.tmpl`. It will be incomplete. `/spec` finishes it.

## Phase 2: The stack decision, recorded

**Ask first: does the user have a default stack they reach for?**

- **If yes**, use it. Don't relitigate a settled preference. Skip to the reversibility table
  below and record it, so the choice survives a context reset.
- **If no**, or if they explicitly want a recommendation per project, recommend one. That is a
  legitimate way to work, and it's also the thing most likely to quietly break a system meant
  to be repeatable. The fix isn't to force a default on someone who doesn't want one. It's to
  make the decision **recorded** rather than **re-derived** every time.

Either way, this cannot stay open past this phase, because homes and long poles depend on it.
A mobile app implies platform developer enrollment. A regulated backend implies a specific
cloud account and signed agreements. Close it here.

Be specific: language, framework, data layer, hosting, auth if needed. Then, before agreement,
write into `DECISIONS.md`:

- The recommendation, one line.
- **Two alternatives seriously considered**, with the one-line reason each lost.
- **Reversibility** per component: cheap (a day), moderate (a week), or effectively permanent.
- **What would have to be true** for this to be the wrong call.

Only the permanent-and-wrong-if-X items deserve a long conversation. Everything else, pick
and move. Record the final answer, including when the user overrides you.

## Phase 3: Source of truth

The phase most likely to be skipped, and the one that causes the most expensive rot. Do not
skip it.

The canonical version: screens are designed in a design tool and built in a coding agent, then
fixes get made in the agent and never flow back. Two systems each believing they were
authoritative, and nobody had written down which one was. The same shape shows up with schema
versus migrations, API docs versus implementation, and copy in a CMS versus copy in code.

Fill this table in `DECISIONS.md`:

| Asset | Source of truth | Sync ritual | Enforced by |
|---|---|---|---|
| Screens / visual design | | | |
| Data schema | | | |
| API contract | | | |
| Product copy | | | |
| Env config and secrets | | | |
| The plan / what's next | | | |

Rules while filling it:
- Exactly one source of truth per row. "Both" is not an answer. If the user says both, ask
  which wins in a disagreement and write that one.
- Every row needs a ritual, even if it's "manual, at end of each slice." A ritual with no
  owner is where drift starts.
- If a ritual is manual and easy to forget, propose a hook or a `/verify` check for it.

## Phase 4: Homes

Decide where everything lives **before** building on it. Migrating a home later is disruptive;
deciding it now is a conversation.

- **Repo location and plan tier.** Personal vs organization, and the *tier*, because the
  controls a real project needs (protected branches, required reviews, environment approval
  gates, CI minutes) are often gated behind paid plans. Decide before wiring CI, or you wire
  it twice. If an org is needed but doesn't exist yet, that is itself a long pole.
- **Cloud / hosting account.** Which provider, which account, who owns billing, what region.
  For regulated work it must be the account covered by the compliance agreement.
- **Domain and DNS.** Who controls it, is it registered.
- **Compliance agreements** that must be signed before real data can be handled legally.
  These gate what each environment is allowed to hold.
- **Who owns this.** The name and repo-host handle that go on this project: the `LICENSE`
  copyright line, the repo URL, and the author field of anything published. Ask once, here,
  rather than assuming it matches whoever set up the kit. `Anonymous` is a valid answer.
- **License for this project.** Not the kit's license, this project's. If the user has no
  preference and the project is theirs alone, say what you would pick and why, and record it.

Write the Homes table into `DECISIONS.md` with a decision, an owner, and a status per row.

## Phase 5: Long poles

**Read `references/long-poles.md` now** and check it against this
project's surfaces and distribution channel. It is organized by project type and exists to
catch the ones that are easy to forget until they block a launch. Do not work from memory.

For each applicable long pole, record **who starts it and when**. The answer to "when" is
almost always "this week," even when the code that needs it is a month out.

A long-pole list is not judged by length. It's judged by whether every row has a named owner
and a date. A row without those is a note, not a plan.

These become Slice 0 in `PLAN.md`, running in parallel with everything else.

## Phase 6: Pipeline

Stand up a persistent path from code to a running environment, before the first feature.

- **Environments.** At minimum a dev setup and a persistent staging that deploys
  automatically. Add production with an explicit gated promotion. For a solo weekend project,
  one environment is a legitimate answer; say so rather than cargo-culting three.
- **Working agreement.** Two questions, asked outright, because every session that has to guess
  will guess differently:
  1. **Which branch does work go to?** The base for every pull request, and whether anything may
     be pushed to it directly.
  2. **Who merges?** The agent once the checks pass, or a person. Ask separately for the branch
     that deploys to production if it is a different one.

  If the user's own user-level config already answers these, say what it says and confirm it
  rather than asking cold. If merging to a branch deploys production, say so in the question: that
  merge is a production deploy, and the answer also goes in the Production row `/scope` writes in
  Phase 7, so the two cannot disagree. Write the answers into `AGENTS.md` under Working agreement, since
  every session needs them.
- **Promotion model.** How does a change move staging to prod, and what is the gate: required
  checks, a required review, an environment approval, a manual release step?
- **Require the checks on the main branch.** Running CI does not stop anything. Mark its jobs as
  required status checks on the branch work merges into, and on the production branch, and apply
  the rule to administrators too, or the owner's own token walks past it. Add a required review
  only when there is a second person to give one: nobody can approve their own pull request, so
  on a solo project it blocks every merge or gets switched off. If the plan tier does not offer
  required checks, record that the gate is written down and not enforced. Never path-filter a
  whole workflow that holds a required check: skipped that way, it stays pending and blocks the
  merge. Skip the costly job inside the workflow instead.
- **Verify the gate actually gates.** Open a pull request with a check that fails on purpose and
  confirm it cannot be merged, then try a direct push if the agreement bans them. A gate that only looks like a gate is the
  trap this phase exists to prevent.
- **Per-environment config.** Separate credentials, data stores, and secrets per environment.
  If the app bundles config at build time, each environment needs its own build.
- **Regulated projects: staging never holds real regulated data.** Synthetic only.
- **Wire CI now, and budget its cost.** CI exists before feature work, not after. Watch
  expensive runners; on most providers macOS and GPU runners bill at a multiple of Linux, so
  this bites hardest on mobile and ML projects. Path-filter or gate the costly jobs so CI
  doesn't blow a budget or get switched off at the worst moment.

Decide all of this now. The settings that need a branch to exist are applied in Phase 8, right
after the first push.

## Phase 7: Guardrails

Constraints named in Phase 1 become concrete rules here. Honoring a rule like "no personal
data in logs" costs nothing when the first line is written that way, and is expensive to
retrofit across a whole codebase later. That asymmetry is the only reason this is in kickoff
instead of a pre-launch checklist.

Scale it. A local-only experiment with no users and no real data needs the secrets rule and
nothing else; say so and skip ahead. Anything with real users, real data, or a public surface
gets all of it.

Write each answer into `DECISIONS.md` under Guardrails.

**Threat model, the short version.** Four questions, not a framework:
1. What is worth taking here? Credentials, personal data, money, compute, reputation.
2. What are the ways in? Every input from outside: forms, APIs, uploads, webhooks, third-party
   callbacks, and anything a URL can reach.
3. Who would bother, and why? Opportunistic scanners hitting every host on the internet is a
   real and usually the correct answer for a small project. Say so rather than inventing a
   sophisticated adversary.
4. What is the worst realistic outcome, and what single control most reduces it?

If the honest answer to (1) is "nothing," write that down and move on. A threat model that
concludes there's little at stake is a valid result and takes two minutes.

**Authorization.** Who is allowed to do what, and **where that is enforced**. The rule that
matters: enforcement is server-side, on every request, and defaults to deny. A UI that hides a
button is not authorization. Write down the check that runs and where it lives, so `/build`
has something to conform to and the critic has something to check against.

**Secrets.** Where they live per environment, who can read them, how they rotate, and what
happens on suspected exposure. Confirm `.gitignore` covers env files **before** the first
commit, because a secret committed once lives in history until the history is rewritten and
must be rotated regardless.

**Logging, errors, and telemetry.** Name what must never appear in logs, error messages,
crash reports, analytics events, or notifications: credentials, tokens, personal data,
whatever this project's regulated categories are. This is the cheapest rule to adopt on day
one and the most tedious to retrofit, because it is scattered across every call site.

**Dependencies.** Lockfile committed. A stated position on what happens when a vulnerability
is reported in something you depend on, even if that position is "I check when I remember."
An honest weak answer beats a fictional strong one.

**Agent scope.** Everything above is about what this project's *users* may do. One question
remains, and it is a different one: what may the *agent building it* touch? Tools, commands,
network egress, credentials, the sandbox boundary for code execution, and how many subagents
may run at once.

Run the `scope` skill now. It writes an Agent scope section into `DECISIONS.md` and the
enforceable half into `.claude/settings.json`. Do not answer these questions inline here; the
skill exists so the same decisions get made the same way when a tool is added three weeks from
now, and so `/slice` and `/build` have one place to read them from.

**Hard stops.** `/scope` decided what the agent may touch. One question is left: which actions
need a person even when the agent is allowed to do them. Money, user-facing communication,
anything irreversible, auth and regulated-data paths, and the first deploy of a new
integration. Run the `gate` skill, which installs the deterministic classifier into
`scripts/hard-stop.sh` and records the profile, the escalation channel, and what happens when
nobody answers.

This is short by design and every item on it is answerable without reading code. A list that
stops everything trains whoever answers it to approve without looking, which manufactures a
record of approval that means nothing.

**Audit what this kit just generated.** Read `references/config-audit.md` and work through it
against the files written in Phase 8.

This part is not optional and it is the part most likely to be waved through. This kit writes
hooks that execute commands automatically and MCP config that grants an agent access to
systems. Nothing else in the toolchain checks what it wrote. An agent setup is a supply chain,
and it is the one nobody audits. Run the checklist, report what failed, and fix it before the
first commit.

## Phase 8: Scaffold the repo

Use `assets/`.

1. **`AGENTS.md`** at repo root, from `assets/AGENTS.md.tmpl`. Stack, run and test commands,
   the working agreement from Phase 6, the source-of-truth table compressed to rows that exist,
   conventions, non-goals. Keep the template's line saying project rules live here. Under 150
   lines. This loads on every turn, so every line costs tokens for the life of the project.
   Cut anything not load-bearing.

   `AGENTS.md` is the canonical file because it is tool-agnostic: Claude Code, Codex CLI,
   Cursor, Aider, Copilot, and Gemini CLI all read it. Claude Code is the exception that reads
   `CLAUDE.md` instead, so also write a one-line `CLAUDE.md` from `assets/CLAUDE.md.tmpl`
   containing `@AGENTS.md` and nothing else. Two files, one source of truth. Putting content
   in both is the same drift this skill's Phase 3 exists to prevent, so say so in the handoff
   if the user asks why there are two.

2. **`INTENT.md`** at repo root, from Phase 1, committed as written. Later intents go in
   `intent/` as separate dated files; this one is the project's first.

3. **`DECISIONS.md`** at repo root, with everything from Phases 2 through 7. This can be long;
   it's read on demand.

4. **`PLAN.md`** at repo root. Slice 0 is the long poles. `/slice` fills the rest.

5. **`.claude/settings.json`** from `settings.json.tmpl`. Stack-specific: you just chose the
   stack, so write this project's real formatter and typechecker commands in. **Run each
   command once before writing it in.** A hook that calls a nonexistent command fails on every
   edit and gets disabled within a week, which leaves you with no hooks at all.

   This skill owns the `hooks` key of that file and nothing else. The `permissions`, `sandbox`,
   and `env` keys belong to `/scope`, which wrote them in Phase 7. One writer per key, or the
   two skills quietly overwrite each other, which is the drift Phase 3 exists to prevent.

   **Optional: the out-of-date rules warning.** Ask whether several sessions will work on this
   project at once, in separate folders or worktrees. If not, skip it. If so, copy
   `assets/rules-freshness.sh` to `scripts/rules-freshness.sh`, keep it executable, and add this
   next to the other events under `hooks`, with the base branch from the working agreement:

   ```json
   "SessionStart": [
     {
       "hooks": [
         {
           "type": "command",
           "command": "\"$CLAUDE_PROJECT_DIR\"/scripts/rules-freshness.sh <BASE_BRANCH>",
           "timeout": 30
         }
       ]
     }
   ]
   ```

   A session loads its rules from the folder it opens in, so a folder nobody updated keeps
   handing out old ones. This tells the session to read the current rules instead. Add
   it now: until the first push it prints one line saying it could not check, which is harmless.

6. **`REVIEW.md`** at repo root, from `assets/REVIEW.md.tmpl`. What the critic reviews, what
   blocks, and what it excludes. Start with no exclusions: an exclusion added before anyone
   has seen the review is a hole nobody has justified yet.

7. **The `critic` subagent** ships with this plugin and is available as soon as the plugin is
   enabled, so nothing needs copying. Copy it into `.claude/agents/critic.md` only if this
   project needs a tuned version of it.

8. **`docs/runbooks/`**, one per owner-only setup track: repo and org setup, cloud connect,
   compliance agreements, app-store enrollment. Use `runbook.md.tmpl`. These are the
   click-by-click console steps that never live in code. Write them for the tracks this
   project actually has, and skip the folder entirely for a throwaway.

9. **`scripts/control-band.sh`**, from the `ship` skill's `assets/`, if this project has any
   instrumentation to read. Run `scripts/control-band.sh --selftest` once. Skip it for a
   project with no metrics, and say that the monitoring window is therefore watched by hand.

10. **`scripts/hard-stop.sh`**, from the `gate` skill's `assets/`, committed to this repo.
   Run `scripts/hard-stop.sh --selftest` before the first commit. A classifier that has never
   been run against a case it should catch is an assumption, and this one is called from three
   places, so a broken copy fails quietly in all three.

11. **`.mcp.json`** only if codebase indexing would help. Under a few thousand lines, Grep and
   Glob are faster and cheaper. Say that rather than adding a server by reflex.

12. **`.gitignore`** covering env files, credentials, and the chosen stack's build output.
   Write this *before* the first commit, not after.

   **`LICENSE`**, if this project has one, using the name and license recorded in Phase 4.
   Never copy a license file from the kit or from another project without changing the
   copyright line to this project's owner.

13. `git init` if needed. First commit: "scaffold: project decisions and agent config".

14. **Push, then switch the gate on.** In this order, because each step needs the one before:
    push the scaffold (the one direct push the working agreement allows), let CI run once, require its checks on the main branch, and verify the gate
    as Phase 6 describes. Run `scripts/rules-freshness.sh <BASE_BRANCH>` once if this project uses
    it; it should print nothing. Record the results in `DECISIONS.md`. If there is no remote yet,
    say in the handoff that the gate is not on, and put it in Slice 0 with an owner and a date.

## Phase 9: Hand off

Print: the stack, the decisions marked effectively permanent, the long poles now in flight
with owners, the working agreement, whether the promotion gate was verified, what the agent is scoped to touch and
which of those limits are actually enforced rather than written down, whether the hard-stop
classifier is installed and its selftest passed, the result of the config audit including
anything accepted rather than fixed, and the single next command (`/spec`).

Then stop. Do not start building.
