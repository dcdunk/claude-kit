# claude-kit

A repeatable system for starting and running software projects with Claude Code.

One plugin, ten skills, three subagents, three hooks, and two classifiers, covering kickoff
through retrospective and the window after it.

The value isn't the number of skills. It's that the workflow lives in a versioned repo
instead of in your head, so what you learn on one project is already loaded on the next
one, and anyone you hand it to starts from the same place you did.

## Install

```bash
/plugin marketplace add dcdunk/claude-kit
/plugin install kit@claude-kit
```

Plugins install per project, so run those two lines in each new repo. After that:

```bash
/new-project "a tool that does X for Y"
```

### Watch for trigger collisions

If your account has a `project-kickoff` skill available (it ships as a synced skill for some
Claude accounts), it claims the same triggers as `/new-project`: "starting a new project",
"greenfield", "I want to build an app". Two skills competing for one intent means you don't
control which one fires. `/new-project` covers what it covers, so disable it in your skill
settings. The same applies to any other kickoff or planning skill you already have enabled.

## The loop

```
/new-project   shape, stack, source of truth, homes, long poles,
               pipeline, guardrails, scaffold
     |
   /scope      what the agent may touch: tools, commands, egress,
               credentials, sandbox, subagent cap
     |
   /spec       make it falsifiable, force non-goals
     |
   /slice      cut into vertical slices, riskiest first
     |
   /build N    one slice, then an adversarial critic on the diff
     |
   /verify     run the real thing, break it on purpose
     |
   /ship       deploy, then watch it inside named control bands
     |
   /retro      turn this session's friction into edits to this repo
     |
     +---------> back to /build for the next slice
```

Two run across all of them rather than sitting at a step:

```
/gate         does this spend money, send something to people, or do
              something irreversible? Called from /slice, /ship, and any
              autonomous fix, and enforced by a hook at the deploy itself

/translate    anything reaching a person arrives as plain language and a
              pass/fail, never a diff or a stack trace
```

`/retro` is the one that compounds. Without it this is a checklist. With it, it's a system.

## What's in here

| Path | What |
|---|---|
| `skills/` | The stages above, one directory each |
| `skills/new-project/references/long-poles.md` | Catalog of externally-gated tracks by project type |
| `skills/new-project/references/config-audit.md` | Checklist for auditing the hooks, MCP servers, agents, and agent scope this kit generates |
| `skills/scope/references/enforcement.md` | Which permission, sandbox, and subagent settings actually enforce a scope decision, and which look like they do |
| `skills/gate/assets/hard-stop.sh` | The deterministic hard-stop classifier, written into each project and committed there |
| `skills/gate/references/hard-stop-list.md` | The list, why each item is on it, and what is deliberately left off |
| `skills/translate/references/formats.md` | Output shapes with worked before-and-after examples, and the jargon replacement table |
| `skills/new-project/assets/*.tmpl` | What `/new-project` writes into each new repo, including `AGENTS.md.tmpl` |
| `agents/critic.md` | Reviews diffs, has no write tools on purpose |
| `agents/researcher.md` | External questions, sourced answers, states what it couldn't verify |
| `agents/diagnostician.md` | Investigates a production anomaly read-only, returns a ranked hypothesis |
| `skills/ship/assets/control-band.sh` | Decides which control band a metric reading is in, written into each project |
| `hooks/guard-bash.sh` | Blocks a short list of genuinely destructive commands |
| `hooks/guard-tests.sh` | Makes test files read-only while a slice is being implemented, and logs every attempt |
| `hooks/guard-deploy.sh` | Routes deploy commands through the classifier, and denies production without a single-use token |
| `skills/new-project/assets/REVIEW.md.tmpl` | What the critic reviews, what blocks, and what it excludes |
| `skills/new-project/assets/INTENT.md.tmpl` | What was wanted and why, in the originator's own words, before it becomes requirements |
| `scripts/check-plugin.sh` | Everything that has to be true before this plugin is committed, as one command |
| `tests/run-tests.sh` | 49 behavior tests across all three guards and both classifiers. Deterministic, free, run in CI |
| `evals/` | Model-graded cases for the skills themselves. Written, not yet run: see below |
| `.github/workflows/` | `checks.yml` gates every push. `evals.yml` does not, and says so when it runs nothing |
| `AGENTS.md` | Context for agents working on this repo, including the constraints that are not preferences |

## Spec conformance

Every skill validates against the [Agent Skills specification](https://agentskills.io/specification):

```bash
./scripts/check-plugin.sh
```

That runs spec validation along with everything else the plugin has to satisfy: the hook
manifest's shape, the behavior tests, version agreement across the manifests and all ten
skills, and that no skill references a file outside its own directory. It runs in CI on every
push, because a check that only runs by hand is a check that runs most of the time.

That means frontmatter carries only `name`, `description`, `license`, and `metadata`, skill
resources live in each skill's own `references/` and `assets/` directories, and no skill
references a file outside its own directory. Claude Code-only frontmatter fields
(`argument-hint`, `effort`) are deliberately absent: they fail validation, and what they
bought is recovered in the skill body instead, as a `Usage:` line and an explicit
work-carefully note. Adding them back works fine in Claude Code but breaks portability to
other agents that follow the spec.

## Design notes

**Few skills, sharply scoped.** Every skill's description sits in context permanently and
competes with every other one for triggering. A large collection of overlapping skills makes
the agent worse at picking the right one, not better. Ten is the ceiling, and reaching it
should take years, not weeks.

**The agent cannot edit the test it is trying to pass.** `/build` writes a mode flag before
implementation starts, and while it exists a hook denies edits to test files from the file
tools and from the shell alike, logging every attempt. Vaguer assertions, a quietly deleted
"flaky" test, a mock standing in for the thing under test: these are what a suite looks like
when it has been made green rather than made to pass, and nobody downstream diffs a test file
to catch it. The flag is writable by the agent it constrains, which is the honest limit of it.
What it buys is that going around it is visible and logged instead of silent.

**A skill can forget; a hook cannot.** `/gate` is called from three skills, which is three
places it can be skipped. `guard-deploy.sh` wires the same classifier where skipping is not
available: every deploy-shaped command is routed through it, and anything aimed at production
is denied unless a token containing that exact command is present. The token is consumed on
use, so one approval buys one deploy and an approval cannot be left switched on, which is the
failure mode of every standing exception. Routing is deliberately over-inclusive, because a
false match costs one subprocess and a miss costs a production deploy nobody authorized.

**The review is defined by the project, not by the reviewer.** `REVIEW.md` names the passes,
which findings block and which advise, and which paths are excluded. Exclusions are the
dangerous half, so the critic reports which ones applied to the diff, an exclusion needs a
reason about the code rather than about the review, and nothing on the hard-stop list can be
excluded at all.

**The response is decided before the reading exists.** "Investigate anything that looks off"
is not a monitoring plan, because at 3am every graph looks like it might be nothing. `/ship`
puts three bands around each metric with a fixed response: one sigma logs, two sigma diagnoses
read-only through a subagent with no write tools, three sigma runs a named pre-approved runbook
or opens a PR, and both of those still go through the hard-stop classifier. A band that cannot
be computed is treated as a breach, because that means the metric is not being watched.

**Intent is an artifact, not a conversation.** `INTENT.md` holds what the originator wanted
and why, in their own words, before it becomes requirements. `/spec` reads it and checks each
behavior back against it, so scope that appeared between the two files gets named instead of
shipped. `/retro` writes new ones into `intent/`, which is what makes this a loop rather than
a line: an incident diagnosis or a finding becomes the next cycle's starting artifact in the
same form as the original ask.

**Legibility is a control, not a courtesy.** Every other control in the kit is worth nothing
if the one message that reaches a person arrives as a stack trace, because an approval given
without understanding is a click, not an approval. `/translate` sets the standard: if output
would need a developer to interpret before the owner could act on it, that is a defect in the
message. Its test is not a rubric, it is an experiment. Hand the output to someone who cannot
read code and ask them to make the call. A follow-up question means the answer belonged in the
message.

**The hard-stop list is a script, not a paragraph.** `/gate` is a classifier a project runs,
committed to that project's repo, carrying its own test cases. A skill telling an agent to
think carefully about whether something is risky produces an answer correlated with how the
question was phrased and how long the session has run. A rule produces the same answer every
time, names which rule fired so a wrong call is diagnosable, and fails closed when it cannot
classify an action at all. It is called from three places, `/slice`, `/ship`, and any
autonomous fix, so there is one list rather than three that drift, and a hook runs it again at
the deploy itself, because a skill can forget and a hook cannot. Nothing in `/retro` or any
lessons file may edit it.

**Agent permissions are a decision, not a series of prompts.** `/scope` is about what the
*agent* may touch, which is a different question from what the app's users may do, and it has
a bigger blast radius: a mistake there runs with your credentials on your machine. It writes
the decision to `DECISIONS.md` and the enforceable half to `.claude/settings.json`, then makes
you trip one deny rule on purpose, because an untested rule is a belief about a config file.
Its governing rule is that if something isn't enforced outside the model, it isn't enforced,
and a line in `AGENTS.md` is never reported as a control.

**`AGENTS.md` is canonical, `CLAUDE.md` is a pointer.** `/new-project` writes `AGENTS.md` as
the real agent context file, because it is tool-agnostic and read by Claude Code, Codex CLI,
Cursor, Aider, Copilot, and Gemini CLI alike. Claude Code reads `CLAUDE.md` rather than
`AGENTS.md`, so a one-line `CLAUDE.md` containing `@AGENTS.md` is written alongside it. Two
files, one source of truth, which is the rule the kit imposes on every project it scaffolds.

**`/ship` owns the window after the deploy.** A release is not shipped, it is shipped and
being watched: a named monitoring window, rate/errors/duration or utilization/saturation/errors
compared against the pre-deploy baseline inside named control bands, bounded automated rollback
that escalates instead of looping, and a decision trail written down while it is still
recoverable.

**Foundations before features.** Homes, long poles, and the pipeline are almost never on the
coding critical path and always on the shipping critical path. That asymmetry is why
`/new-project` refuses to write feature code.

**Guardrails are decided at kickoff, then enforced downstream.** Threat model, authorization,
secrets, and logging rules get written into `DECISIONS.md` before the first commit. `/build`
conforms to them, the critic checks the diff against what the project actually wrote down
rather than against generic advice, and `/verify` spot-checks them per slice.

**The kit audits its own output.** `/new-project` writes hooks that execute commands
automatically and MCP config that grants an agent access to real systems. Nothing else in the
toolchain checks what it wrote, so the last thing kickoff does is audit it: hook commands that
exist and are committed, no fetch-piped-to-shell, pinned MCP packages, no inline credentials,
read-only agents that are actually read-only, `.gitignore` covering env files before the first
commit.

**The critic can't write.** An agent that can fix what it finds has an incentive to find
less. Removing write access removes the incentive.

**Verify is separate from test.** Tests passing is evidence, not proof. `/verify` makes you
run the actual thing and then try to break it. `/ship` makes you prove the promotion gate
actually blocks, because a gate that only looks like a gate is worse than none.

**Source of truth is a phase, not a footnote.** Two systems that both think they're
authoritative is the most common way agent-built projects rot. `/new-project` forces it into
a written table, and `/verify` checks the rituals actually happened.

**Stack choice is recorded, not defaulted.** Picking a fresh stack per project is fine.
Picking one without writing down the alternatives, the reversibility, and what would make it
wrong is how a project loses the plot after a context reset.

## Making it yours

The kit is unopinionated about stack, platform, and team shape, and deliberately opinionated
about process. Anything project-specific gets decided during `/new-project` and written into
that project's `DECISIONS.md` rather than baked in here.

After forking:

1. **Fill in the placeholders.** This kit ships with no identity in it on purpose, so it can
   be forked and passed on without carrying its author. `<your name>` appears in
   `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`, and `LICENSE`;
   `<your-github-username>` appears in the install command above. `/new-project` Phase 0
   checks for these and offers to fill them the first time you run it, so you can skip this
   step and let it prompt you. `Anonymous` is a valid answer, and is what this fork uses.

   Identity belongs in exactly two places: this kit's three manifest and license files, once,
   for your own fork; and each generated project's `LICENSE` and Homes table, captured per
   project in Phase 4. It never belongs in a skill, a template, or a reference file. That is
   what keeps a fork shareable.
2. **Put personal defaults in `~/.claude/CLAUDE.md`, not in this repo.** If you always reach
   for the same stack, host, or test runner, that belongs in user-level config where it
   applies everywhere. Baking it into the kit makes the kit unshareable and makes the
   decision invisible to whoever you hand it to.
3. **Adjust the ceremony.** The phases in `/new-project` assume a project that will actually
   ship to someone. If your work is mostly throwaway experiments, or mostly one long-lived
   codebase rather than many new ones, cut the phases that don't earn their keep. The
   ordering principle (homes and long poles and pipeline before features) survives the cut.

`references/long-poles.md` is a menu, not a checklist. Its mobile and compliance sections lean
US-centric because that's where the documented gotchas are. If you ship elsewhere, keep the
shape (who waits on whom) and swap the specifics. Pull requests welcome for regions and
platforms it misses.

## Extending

**All ten skill slots are used, and there is no eleventh.** Every description sits in context
permanently and competes with every other one for triggering, which is why the ceiling exists
and why it is a ceiling rather than a target. A new idea becomes a rule inside an existing
skill, a template, a hook, or a check. If a genuinely new stage of work turns up, something has
to be merged or removed first, and that is a case to argue rather than a gap to fill.

Let additions come from `/retro`, out of friction actually hit. An addition that comes from
reading about a practice rather than hitting a problem is the kind that accumulates.

Prior art worth reading before writing your own version of a stage:
[addyosmani/agent-skills](https://github.com/addyosmani/agent-skills) covers the same
spec-to-ship arc in more depth and across more skills.

Before adding any third-party tool, check what Claude Code already ships. `/batch` runs
changes across parallel worktrees, `/loop` handles repeatable loops, `/tasks` tracks
background work, and `/rewind` restores earlier checkpoints. A surprising number of
add-ons duplicate one of those.
