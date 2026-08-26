# AGENTS.md

Context for agents working **on this repo**. This is a Claude Code plugin, not an
application. Nothing here ships to end users; it ships to other repos.

## Start here

Read this file, then `README.md` for the reasoning behind the design, then the `SKILL.md` of
whichever skill you are changing. The skills are prose instructions, not code: they are read
by an agent at the moment a stage of work begins, so they are written in second person and say
why a rule exists next to the rule. Match that voice.

There is no application to run and no test suite in the usual sense. The checks under
**Commands** are the test suite, and they are cheap, so run them often.

## What this is

`claude-kit` is one plugin (`kit`) distributed from its own marketplace repo. It carries the
project lifecycle as skills: `new-project → scope → spec → slice → build → verify → gate →
ship → retro`, with `translate` running across all of them wherever output reaches a person.
Plus two subagents and a bash guard hook. The unit of replication is the repo, not any
individual skill.

**All ten slots are used. There is no eleventh.** A new idea becomes a rule inside an existing
skill, or it does not get added. If a genuinely new stage of work appears, something has to be
merged or removed first, and that is a decision to argue for explicitly rather than a gap to
fill.

## Layout

| Path | What |
|---|---|
| `.claude-plugin/plugin.json` | Plugin manifest. Version lives here |
| `.claude-plugin/marketplace.json` | Marketplace manifest. Version must match plugin.json |
| `skills/<name>/SKILL.md` | One skill per directory. `name` must equal the directory name |
| `skills/<name>/references/` | Loaded on demand, keeps SKILL.md short |
| `skills/<name>/assets/` | `*.tmpl` files `/new-project` writes into a generated repo |
| `agents/` | Subagent definitions (`critic`, `researcher`, `diagnostician`) |
| `hooks/` | `hooks.json` plus the scripts it calls |
| `tests/run-tests.sh` | Behavior tests for the three guards and both classifiers |
| `evals/` | Model-graded cases for the skills. Written, never run |
| `scripts/check-plugin.sh` | Every check, as one command. Runs in CI |
| `.github/workflows/` | `checks.yml` gates; `evals.yml` does not, and should not until the suite has run |

## Commands

One command, before every commit. There is no test suite; this is the test suite.

```bash
./scripts/check-plugin.sh
```

It runs spec validation on all ten skills, skill structure and the ten-skill ceiling, relative
reference resolution, JSON and workflow YAML parsing, the hook manifest **shape**, shell syntax
and exec bits, the behavior tests in `tests/run-tests.sh`, version agreement, identity
containment, and that `CLAUDE.md` still holds nothing. It also runs in CI on every push.

`tests/run-tests.sh` covers the executable parts: 49 cases across both classifiers and all
three guards, including every fail-closed path. No model, no network, no cost. Add a case there
whenever a guard gains behavior.

`evals/` holds model-graded cases for the skills themselves. **They have never been run**:
`claude plugin eval` is in early access and not enabled here. They are a specification, not a
control, and `.github/workflows/evals.yml` is deliberately not a required check. See
`evals/README.md` before changing that.

This script exists because those checks used to be a list here that a person ran by hand, and
a `hooks.json` with valid JSON and the wrong shape shipped anyway: every check passed, and none
of them was "does this actually load". Add a check to the script rather than to a list.

## Constraints that are not preferences

Violating any of these breaks spec conformance or the security posture the kit exists to
enforce. They are not style calls and should not be relitigated in a session.

1. **Every skill passes `skills-ref validate`.** Before every commit, not before every release.
2. **Frontmatter carries only `name`, `description`, `license`, `metadata`, `allowed-tools`.**
   `argument-hint` and `effort` are Claude Code extensions that fail spec validation. What
   they bought is recovered in the body as a `**Usage:**` line and a work-carefully note.
   Do not add them back.
3. **`name` matches the parent directory name.** 1-64 chars, lowercase alphanumerics and
   hyphens, no leading, trailing, or consecutive hyphens.
4. **Skill resources live inside the skill directory**, in `references/` and `assets/`,
   referenced by relative path. No `${CLAUDE_PLUGIN_ROOT}` inside a skill, no `../` escaping
   it. Both are Claude Code-specific and mean nothing to another runtime. (`hooks.json` is
   plugin-level, not a skill, and may use `${CLAUDE_PLUGIN_ROOT}`.)
5. **Each `SKILL.md` stays under 500 lines.** Move detail into `references/`.
6. **Ten skills is the hard ceiling**, and all ten are used. Every description sits in context permanently and
   competes with every other one for triggering. If an eleventh feels necessary, add a rule
   to an existing skill instead.
7. **No `curl ... | sh` anywhere** — install path, hook, or generated template. Enforcement
   that lives on the other end of a URL is not enforcement.
8. **Anything the plugin generates gets audited by the plugin.** Adding generated config
   means extending `skills/new-project/references/config-audit.md` in the same change.
9. **`AGENTS.md` is canonical; `CLAUDE.md` is one line pointing at it and holds no content.**
   True for generated projects and for this repo. Two files, one source of truth.
10. **No `operate` skill.** Post-deploy monitoring lives in `/ship`, because a release is not
    shipped until its window has been watched. Splitting it invites the window to be skipped.
11. **The distributed plugin ships identity-free.** No author name, handle, email, or repo URL
    in any skill, template, reference, or generated artifact. Identity is resolved in exactly
    two places: a fork's own manifest and license files, and each generated project's own
    `LICENSE` and Homes table. A real name found anywhere else is a build failure.
12. **The hard-stop classifier's base rules are not editable to make an action pass.**
    `skills/gate/assets/hard-stop.sh` is additive only: projects add rules, nothing subtracts
    one. Changing that block is a control change, and `--selftest` must pass after any edit.

13. **A control that routes must over-match, and one that fires must under-match.**
    `guard-deploy.sh` routes broadly because a false match costs a subprocess and a miss costs
    an unauthorized production deploy. `guard-tests.sh` matches narrowly and lets a project
    replace its patterns, because a guard that fires on safe edits gets switched off. Getting
    these backwards produces a control nobody trusts or one nobody notices.

14. **`hooks/hooks.json` nests event names under a top-level `hooks` key.** Event names at
    the top level are valid JSON and fail to load, with `expected record, received undefined
    at path ["hooks"]`. `check-plugin.sh` asserts the shape, because parsing and loading are
    different claims. Quote the plugin root, `"${CLAUDE_PLUGIN_ROOT}"/hooks/...`, so an install
    path containing a space still resolves.

15. **A hook that cannot run blocks, rather than passing.** Only exit code 2 blocks a tool
    call; exit 1 lets it through. Any error path in a guard that exits non-2 fails open, which
    is the single failure this kit spends most of its length arguing against. `guard-tests.sh`
    checks its mode flag before it parses anything, so the strict-failure behavior applies only
    while a slice is being implemented.

16. **The `critic` and `diagnostician` subagents have no write tools.** Both carry
    `tools: Read, Grep, Glob, Bash` and `disallowedTools: Write, Edit, NotebookEdit`. An agent
    that can fix what it finds has an incentive to find less, and an agent that can act on its
    own hypothesis acts on it before the hypothesis is good.

## Conventions

- **Versions move together.** `plugin.json`, `marketplace.json`, and every skill's
  `metadata.version` must agree. Bump all of them in the same commit.
- **Prose over bullets for reasoning, bullets for checklists.** Match the voice already in
  the skills: direct, second person, no hedging, states why a rule exists next to the rule.
- **Anti-rationalization sits next to the rule it protects.** Agents talk themselves out of
  steps. A documented counter closes the loophole before the agent finds it.
- **A skill body says what to do, not what the skill is.** The description field handles
  triggering; the body is instructions.

## Non-goals

- No stack, host, or test-runner defaults baked in. Those get decided per project during
  `/new-project` and written to that project's `DECISIONS.md`.
- No automatic installs at first run.
- No dependency added without recording it in the project's `DECISIONS.md`.
- No skill added by reflex. Additions come out of `/retro`, from friction actually hit.
