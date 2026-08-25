---
name: retro
description: End-of-session review that turns friction into permanent improvements to the kit itself.
  Use at the end of a working session, after shipping a slice, or any time you catch yourself re-explaining
  something you've explained before.
license: MIT
metadata:
  version: 0.8.0
  stage: retro
---

# /retro

**Usage:** `/retro`

This is the skill that makes the other six get better. Everything else executes the
system; this one edits it.

## The question

Not "how did that go." The question is:

> What did I explain this session that I have explained before, or will have to explain again?

Every yes is a defect in the kit, not a defect in the session.

## Gather

Look back over this session for:

- **Corrections.** Where did the user redirect you? Each redirect is a default that was wrong.
- **Repeated context.** What did you have to be told that `AGENTS.md` should have said?
- **Critic findings that recurred.** If the critic catches the same class of thing twice,
  that belongs in `AGENTS.md` conventions or in a hook, so it stops being catchable.
- **Steps that were skipped.** Which parts of the workflow got quietly bypassed under
  pressure? A step that always gets skipped is either wrong or badly placed. Say which
  you think it is.
- **Manual rituals that drifted.** Check the source-of-truth table. Did any sync ritual
  not happen? A ritual that gets skipped twice needs to become a hook or be deleted
  honestly, not left in the table as decoration.

## Sort

Each finding goes in exactly one place:

| Finding type | Goes to |
|---|---|
| Project-specific fact or convention | this project's `AGENTS.md` |
| Decision with a rationale | this project's `DECISIONS.md` |
| Something the agent should do differently in every project | a skill in `claude-kit` |
| Something that should be enforced, not remembered | a hook in `.claude/settings.json` |
| A one-off | nowhere. Say so and drop it. |

That last row matters. The failure mode of retro skills is that everything becomes a
permanent rule, and after ten sessions the kit is bloated with rules that fired once.
Be willing to write "not worth encoding" and move on.

## Apply

For project-scoped findings, edit the project files now.

For kit-scoped findings, edit the files in the `claude-kit` repo and commit. Keep the diffs
small and specific. If you're adding a rule, add it to an existing skill rather than
creating a new one. **New skills are expensive**: every skill's description sits in context
permanently and competes for triggering with the others. Seven focused skills beat fifteen
overlapping ones. Only create a new skill when a genuinely new stage of work exists.

Before adding to a skill, re-read it: if the rule is already in there and was ignored, the
fix is to make it more prominent or more concrete, not to say it twice.

## Report

List what changed, in the project and in the kit, and what you deliberately chose not to
encode. Commit the kit changes.
