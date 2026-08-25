# Enforcement

How each decision in `/scope` becomes a control rather than a note. Everything here was
checked against the Claude Code permission, sandbox, and subagent documentation rather than
recalled. Where a behavior is version-gated it says so; confirm against the version you run.

Three sections: **what enforces what**, **the settings block**, and **what none of this
enforces**, which is the section to read if you only read one.

## Precedence, once, so it isn't re-derived

- `deny` beats `ask` beats `allow`. A matching deny rule blocks the call, full stop.
- A `PreToolUse` hook **cannot override a deny rule**. Hooks add enforcement; they don't
  subtract it. A matching ask rule still prompts even when a hook returned `allow`.
- `deny` and `ask` rules take effect immediately. `allow` rules, `permissions.additionalDirectories`,
  and most `env` values apply only **after the folder is trusted**. A fan-out cap set through
  `env` in an untrusted folder is not yet in force.
- Settings precedence, highest first: managed settings, command line, `.claude/settings.local.json`,
  `.claude/settings.json`, `~/.claude/settings.json`.

## What enforces what

| Decision from `/scope` | Enforced by | Notes |
|---|---|---|
| Tool allow-list | `permissions.deny` on tool names | A bare tool name or a bare-name glob deny removes the tool from context entirely |
| MCP server scope | `mcp__<server>` or `mcp__<server>__<tool>` rules | Allow globs must be anchored after a literal `mcp__<server>__`; an unanchored allow glob is skipped with a warning |
| Command allow-list | `permissions.allow` with `Bash(cmd *)` | Verify each command runs before writing the rule in |
| Command deny-list | `permissions.deny` with `Bash(...)` | Deny matches past a leading env assignment; allow does not |
| Credential file reads | `Read(...)` deny rules, plus `sandbox.credentials.files` | `Read` deny also blocks Edit and Write on that path, but not NotebookEdit |
| Credential env vars | `sandbox.credentials.envVars` with `mode: deny` or `mask` | `deny` unsets it and breaks tools that need it; `mask` keeps them working |
| Network egress | `WebFetch(domain:...)` rules plus `sandbox.network.allowedDomains` | The two combine into the final boundary |
| Sandbox boundary | `sandbox.filesystem` and `sandbox.network` | OS-level, applies to Bash and every child process |
| Subagent tool inheritance | the subagent's own `tools:` / `disallowedTools:` frontmatter | **Omitting `tools:` inherits everything.** The omission is the dangerous case |
| Which subagents can run | `Agent(<name>)` deny rules | e.g. `"deny": ["Agent(Explore)"]` |
| Fan-out cap | `env.CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS` | Runtime default is 20; spawning past the cap fails rather than queueing |

## Rule syntax that bites

**Bash wildcards.** `*` matches any sequence including spaces. A trailing `* ` with a space
before it enforces a word boundary: `Bash(ls *)` matches `ls -la` but not `lsof`, while
`Bash(ls*)` matches both. The `:*` suffix is an equivalent trailing wildcard, recognized only
at the end of a pattern; a colon anywhere else is a literal character.

**Compound commands are split.** A rule must match each subcommand independently, so
`Bash(safe-cmd *)` does not permit `safe-cmd && other-cmd`. Separators recognized: `&&`,
`||`, `;`, `|`, `|&`, `&`, and newlines.

**Wrappers stripped before matching:** `timeout`, `time`, `nice`, `nohup`, `stdbuf`, the
builtins `command` and `builtin`, zsh's `noglob`, and bare `xargs` with no flags. This list is
built in and not configurable.

**Environment runners are NOT stripped**, and this is the sharp edge: `npx`, `docker exec`,
`devbox run`, `mise exec`, and `direnv exec` execute whatever follows them, so `Bash(devbox run *)`
also permits `devbox run rm -rf .`. Write the runner and the inner command together, one rule
per inner command: `Bash(devbox run npm test)`.

**Exec wrappers can't be prefix-approved.** `watch`, `setsid`, `ionice`, `flock`, and `find`
with `-exec` or `-delete` always prompt in Manual mode unless an exact-match rule names the
full command string.

**You cannot match a tool's primary content field by parameter.** `Bash(command:rm *)` is
ignored with a startup warning, because a compound command would bypass it. Use `Bash(rm *)`,
`Read(./path)`, or `WebFetch(domain:host)`. Other scalar parameters do match:
`Agent(model:opus)`, `Bash(run_in_background:true)`.

**Redirection targets are checked as file writes** against your `Edit` rules, so
`Bash(git commit *)` allows the command, not its `>` target. A target starting with `~` or
containing a glob needs approval; `/dev/null` is not checked.

**Path rules only work on `Read` and `Edit`.** A path rule written for `Write`,
`NotebookEdit`, `Glob`, or `MultiEdit` is accepted and then never consulted, with a startup
warning. Use `Edit(docs/**)` and `Read(docs/**)` instead. Add an explicit `Edit` deny for
paths no tool may change, since a `Read` deny doesn't cover NotebookEdit.

**Domain wildcards don't cross dots except as a leading `*.`.** `WebFetch(domain:*.example.com)`
matches any subdomain but not `example.com` itself; `WebFetch(domain:example.*)` matches
`example.org` but not `example.evil.com`. A bare `WebFetch` deny removes the tool but changes
nothing about what sandboxed commands can reach; `WebFetch(domain:*)` in deny keeps the tool,
refuses each fetch, and closes the sandbox's domain list too.

## The settings block

Adapt, don't paste blind: every command here has to be one this project actually runs.
`/scope` owns `permissions`, `sandbox`, and `env` in `.claude/settings.json`; `/new-project`
owns `hooks`.

```json
{
  "permissions": {
    "allow": [
      "Bash(npm test *)",
      "Bash(npm run lint *)",
      "Bash(npm run build *)",
      "Bash(git commit *)",
      "WebFetch(domain:registry.npmjs.org)",
      "WebFetch(domain:*.github.com)"
    ],
    "deny": [
      "Bash(rm -rf /*)",
      "Bash(rm -rf ~*)",
      "Bash(git push --force *)",
      "Bash(git reset --hard *)",
      "Bash(curl *)",
      "Bash(wget *)",
      "Read(./.env)",
      "Read(./.env.*)",
      "Read(//~/.ssh/**)",
      "Edit(./.github/workflows/**)"
    ]
  },
  "sandbox": {
    "enabled": true,
    "filesystem": {
      "allowWrite": ["./", "/tmp/build"],
      "denyRead": ["~/"],
      "allowRead": ["."]
    },
    "network": {
      "allowedDomains": ["registry.npmjs.org", "*.github.com"]
    },
    "credentials": {
      "files": [
        { "path": "~/.aws/credentials", "mode": "deny" },
        { "path": "~/.ssh", "mode": "deny" }
      ],
      "envVars": [
        { "name": "GITHUB_TOKEN", "mode": "mask" },
        { "name": "NPM_TOKEN", "mode": "mask" }
      ]
    }
  },
  "env": {
    "CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS": "6"
  }
}
```

Notes on that block:

- **Sandbox paths use different anchors from permission paths.** Sandbox filesystem paths are
  ordinary: `/tmp/build` is absolute, `~/` is home, and a bare or `./` path resolves against
  the project root in project settings but against `~/.claude` in user settings. Permission
  `Read`/`Edit` rules use `//` for absolute and `/` for project-relative. Mixing them up
  silently writes a rule that points somewhere you didn't mean.
- **Narrower wins on overlapping sandbox read rules**, in both directions: `denyRead: ["~/"]`
  with `allowRead: ["~/projects"]` opens just that subtree, and `allowRead: ["~/"]` with
  `denyRead: ["~/**/.env"]` keeps every `.env` closed inside the wider allow.
- **The sandbox has two independent layers.** `filesystem.disabled: true` keeps network
  isolation while dropping path isolation, which is the right shape when you sandbox to
  control where commands connect rather than what they write.
- **`autoAllowBashIfSandboxed` defaults to `true`**, so sandboxed commands run without
  prompting. Content-scoped ask rules, explicit deny rules, and `rm` against a critical path
  still go through the normal flow. Set it to `false` to prompt anyway.
- **`excludedCommands`** takes a command out of the sandbox entirely. Prefer widening
  `filesystem.allowWrite` for the specific path a tool needs; an exclusion is a hole, and
  `allowUnsandboxedCommands: false` exists to stop the per-call escape hatch being used to
  make more of them.
- **Platforms:** the sandbox runs on macOS (Seatbelt, nothing to install), Linux, and WSL2.
  Native Windows is not supported, so on Windows the boundary is a container or nothing, and
  "nothing" needs to be written down as an accepted risk rather than assumed.

## What none of this enforces

Read this part twice. Every item here is a place where a control that looks real isn't.

- **`Read` and `Edit` deny rules don't stop subprocesses.** They cover the built-in file tools
  and the file commands Claude Code recognizes in Bash, such as `cat`, `head`, `tail`, `sed`.
  A Python or Node script that opens a file itself is not covered. Only the OS-level sandbox
  blocks every process. If a denied path matters, the sandbox is the control and the deny rule
  is defense in depth.
- **Denying `WebFetch` does not stop network access.** If Bash is allowed, `curl`, `wget`, and
  anything else with a socket still reach the internet. Egress policy needs the sandbox's
  domain list, or deny rules on the network commands themselves, or both.
- **Argument-constraining Bash rules are defeated by ordinary usage**: flags before the URL, a
  different protocol, a redirect, a shell variable, an extra space. Don't build policy on them.
- **A hook is not a boundary if the hook can fail open.** A guard script that parses its input
  through a helper and continues when the helper errors blocks nothing on a machine missing
  that helper. Test a guard by running it, not by reading it.
- **An untested rule is a belief.** Trip one deny rule on purpose after writing the file. This
  is the only step in the whole skill that produces evidence.
- **`AGENTS.md` enforces nothing.** It shapes what the agent tries, which is worth having, and
  it is not a control. Anything load-bearing belongs in this file too.
