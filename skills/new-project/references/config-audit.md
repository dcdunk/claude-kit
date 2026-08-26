# Config audit

Run this against the agent configuration in a repo: `.claude/settings.json`, `.mcp.json`,
`.claude/agents/`, and any hook scripts. Do it at the end of `/new-project`, and again any
time a hook, MCP server, or agent is added or changed.

The point: this kit *generates* config that runs commands automatically. Nothing else checks
what it wrote. An agent setup is a supply chain, and it is the one nobody audits.

## Hooks

For every hook in `.claude/settings.json` and any plugin `hooks.json`:

- [ ] **The hooks file loads, not just parses.** Valid JSON with the wrong shape fails at
      load time and takes every hook with it, silently as far as the session is concerned. In
      a plugin's `hooks/hooks.json`, event names nest under a top-level `hooks` key. Start a
      session and confirm no load error, rather than inferring it from the file looking right.
- [ ] **The command exists and runs.** Execute it once by hand. A hook calling a nonexistent
      binary fails on every matching tool call, gets disabled out of frustration, and takes
      every other hook with it.
- [ ] **The script lives in this repo and is committed.** A hook pointing outside the repo, at
      a path in someone's home directory, or at a file that isn't in version control is not
      reproducible and not reviewable.
- [ ] **No hook pipes the network into a shell.** `curl ... | sh`, `wget ... | bash`, or any
      fetch-then-execute inside a hook means arbitrary remote code runs on every matching tool
      call, and the remote content can change after you approved it.
- [ ] **No secrets in hook commands or arguments.** They are committed and they end up in logs.
      Read them from the environment instead.
- [ ] **Timeouts are set.** A hook without one can hang a session.
- [ ] **You can state what each hook does in one sentence.** If you can't, read it or delete it.

## MCP servers

For every entry in `.mcp.json`:

- [ ] **You know what the server can reach.** Filesystem paths, network access, credentials,
      and which accounts those credentials belong to.
- [ ] **The package is pinned.** An unpinned `npx some-server@latest` executes whatever the
      publisher shipped this morning, with your credentials.
- [ ] **No credentials inline.** Use env references rather than literal keys in the file, and
      confirm the file's env values are not committed.
- [ ] **Every server earns its place.** Each one adds tools that compete for selection and
      expands what a compromised or confused agent can touch. Remove unused ones.
- [ ] **Project-scoped servers are understood before trusting the workspace.** Approving a
      workspace approves its `.mcp.json`.

## Agents

- [ ] **Read-only agents are actually read-only.** Confirm any reviewing or auditing agent
      lists no write tools. An agent that can fix what it finds has an incentive to find less.
- [ ] **No agent has broader permissions than its job needs.** Especially anything with
      `permissionMode` set to skip prompts.

## Agent scope

`/scope` writes the `permissions`, `sandbox`, and `env` keys of `.claude/settings.json`. This
block checks that what it wrote still matches what `DECISIONS.md` says, and that the parts
reported as controls are controls.

- [ ] **The Agent scope section of `DECISIONS.md` exists and has a review date.** No section
      means the decisions were never made, only the prompts answered one at a time.
- [ ] **Every tool and MCP server actually loaded appears in the Tools table.** A server added
      after the last `/scope` run is an expansion nobody decided on.
- [ ] **The deny-list in `settings.json` covers the always-denied set**: recursive deletes of a
      root, home, or cwd path, force-push without `--force-with-lease`, `git reset --hard`,
      `DROP`/`TRUNCATE`, credential file reads.
- [ ] **Every allowed command exists and runs.** Same failure as a broken hook: rules for
      commands that don't exist train you to click through prompts.
- [ ] **No rule tries to constrain a command's arguments.** A rule meant to restrict `curl` to
      one domain is defeated by flag order, a redirect, or a shell variable. Deny the network
      commands and carry the policy in domain rules instead.
- [ ] **Environment runners are named with their inner command.** `Bash(devbox run *)` or
      `Bash(npx *)` permits whatever follows, including a delete.
- [ ] **Path rules are on `Read` and `Edit` only.** A path rule on `Write`, `NotebookEdit`,
      `Glob`, or `MultiEdit` is accepted and never consulted.
- [ ] **Egress is closed by something other than a denied `WebFetch`.** If Bash is allowed,
      `curl` and `wget` still reach the internet regardless of fetch rules.
- [ ] **The sandbox is enabled, or its absence is a written accepted risk** with a reason, not
      a default arrived at by not choosing.
- [ ] **Each subagent names its own tools.** A definition that omits `tools:` inherits
      everything, so the omission is the case to look for, not a missing entry.
- [ ] **The fan-out cap is set** and the folder is trusted, since `env` values apply only after
      trust. An untrusted folder means the cap is written down and not in force.
- [ ] **At least one deny rule has been tripped on purpose**, with a date and the result. An
      untested rule is a belief about a config file.

## Review definition

- [ ] **`REVIEW.md` exists and its passes match this project.** A file left at its defaults
      means the critic is reviewing software in general rather than this codebase.
- [ ] **Every exclusion has a reason about the code, not about the review.** "Generated by the
      build" is a reason. "Too noisy" describes a review problem, and the fix is the review.
- [ ] **No exclusion covers an auth path, a payment path, a migration, or regulated data.**
      Those are reviewed every time. Adding one is a control change.
- [ ] **Exclusions have revisit dates that have not passed.** An exclusion nobody revisits is
      permanent, whatever the table says.
- [ ] **The critic names the exclusions that applied** in its reports. If it does not, nobody
      knows what the review covered.

## Test-first guard

- [ ] **`guard-tests.sh` runs and its selftest passes.** It ships with the plugin and matches
      test paths by pattern; a project whose layout it gets wrong needs `.claude/test-paths`,
      or the guard will fire on safe edits and get switched off, which leaves nothing guarded.
- [ ] **`.claude/test-paths` matches this project's real layout**, if it exists. Note that it
      replaces the defaults rather than adding to them.
- [ ] **`.claude/tdd-implementing` is not committed and not left behind.** It is a mode flag
      for the length of one slice. A stale one blocks test edits in every later session and
      teaches whoever hits it to delete the guard rather than the flag.
- [ ] **`.claude/tdd-blocks.log` has been read, not just collected.** Entries are attempts to
      change a test during implementation. A log nobody reads is a log that records nothing.
- [ ] **The guard is understood as a layer, not a wall.** The mode file is writable by the
      agent it constrains. What it buys is that tampering becomes visible and logged instead of
      silent; `gate` covers the same ground at the action level.

## Deploy gate and environment tiers

- [ ] **`guard-deploy.sh --selftest` passes.** Its routing decides which commands are checked
      at all, and a command it does not recognize is a deploy nobody authorized.
- [ ] **This project's deploy commands are recognized.** Run the real deploy command through
      the selftest's matcher, or add it to `.claude/deploy-commands`. Some CLIs deploy with no
      deploy word in the command, so this cannot be assumed from reading the list.
- [ ] **`.claude/deploy-approved` is not committed and is not present between deploys.** It is
      a single-use token. One left lying around is a standing approval nobody granted.
- [ ] **`.gitignore` covers the approval token and the approval log.**
- [ ] **Staging and production use different credentials.** One credential across both means
      the tier boundary is a naming convention.
- [ ] **Production credentials are read-only, or the operation that needs write is named.**
      "Deploys need it" is not the name of an operation.
- [ ] **`.claude/deploy-approvals.log` has been read.** Every line is a production deploy
      somebody authorized. If a line surprises you, that is the finding.

## Control bands

- [ ] **Every metric in the bands table has a baseline, a sigma, and a stated direction.** A
      row without a direction treats a healthy move as a breach, which teaches everyone to
      ignore the output.
- [ ] **The baseline was measured recently.** A baseline from before the last three releases
      describes a system that no longer exists.
- [ ] **`scripts/control-band.sh --selftest` passes**, if the project has one.
- [ ] **Each 3 sigma response names a real runbook** in `docs/runbooks/`, or says explicitly
      that there is none and the band escalates to a person instead.
- [ ] **The 2 sigma response has no write path.** Confirm the diagnosing agent lists no write
      tools. "Read-only" as an instruction is not read-only.
- [ ] **Exit code 4 is treated as a breach** wherever the script is called. A band that cannot
      be computed is a metric nobody is watching.

## Hard stops

- [ ] **`scripts/hard-stop.sh` exists, is executable, and is committed.** It is called from
      three places; a missing copy fails quietly in all three.
- [ ] **`--selftest` passes**, and the date is recorded in `DECISIONS.md`. The cases that must
      NOT stop matter as much as the ones that must: a classifier that stops everything passes
      a stop-only test and is useless.
- [ ] **The base rules block matches the version the kit ships.** A diff there is a control
      change, not a routine edit, and it is what a persisted injection would target.
- [ ] **Callers treat a non-zero exit, an empty output, and a missing script as STOP.** Read
      the call sites in `/slice`, `/ship`, and `/build` and confirm none of them proceeds on
      an error.
- [ ] **`scripts/hard-stops.project` is additive and well-formed**, if it exists. A malformed
      line makes the classifier stop everything, which is the fail-closed behavior, but it
      also means nobody is getting real classification until it is fixed.
- [ ] **The escalation channel is recorded and has been tested once end to end.** An approval
      path nobody has ever sent a message through is a diagram.
- [ ] **The no-answer default is "the action does not happen."** Any other default converts
      the whole list into a delay.
- [ ] **The profile is set deliberately.** `standard` is a decision to record; unset defaults
      to `regulated`, which is stricter on purpose.

## Secrets and ignores

- [ ] **`.gitignore` covers env files** before the first commit: `.env`, `.env.*`,
      `*.local`, credential files, and whatever the chosen stack uses.
- [ ] **`git log -p` has no secrets in it.** Check before the repo goes anywhere. A secret
      committed once stays in history until the history is rewritten, and must be rotated
      regardless.
- [ ] **`AGENTS.md` and `DECISIONS.md` contain no live credentials.** They are read by the
      agent every session and are committed. Reference where a secret lives, never its value.
- [ ] **A secret-scanning step exists** in CI or as a pre-commit hook, and it has been tested
      against a deliberately planted fake secret. An untested scanner is a decoration.

## Reporting

List what failed, what you fixed, and what you deliberately accepted with a reason. An audit
that returns "all clear" without naming what was checked is not an audit.
