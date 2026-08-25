# Config audit

Run this against the agent configuration in a repo: `.claude/settings.json`, `.mcp.json`,
`.claude/agents/`, and any hook scripts. Do it at the end of `/new-project`, and again any
time a hook, MCP server, or agent is added or changed.

The point: this kit *generates* config that runs commands automatically. Nothing else checks
what it wrote. An agent setup is a supply chain, and it is the one nobody audits.

## Hooks

For every hook in `.claude/settings.json` and any plugin `hooks.json`:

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
