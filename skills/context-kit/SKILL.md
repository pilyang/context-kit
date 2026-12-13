---
name: context-kit
description: >
  Sets up and upgrades a repository's own project-context skills: architectures (the current structure, kept current),
  decisions (weighty technical decisions with reasons and rejected alternatives) and plans (handover documents for
  multi-session work). Use when the user wants to add these skills to a repository ("set up context-kit",
  "init the project skills", "add architecture and decision docs for agents"), to bring existing ones up to the
  current baseline ("upgrade the context skills", "are our decision rules up to date?"), to adopt skills of this kind
  that were written by hand, or to clean up a large pile of old decision or structure documents under the current rules.
  Not for day-to-day reading or recording: the generated skills do that themselves.
---

# context-kit

context-kit generates three skills into a repository and later raises them to a newer baseline. The generated skills belong to the repository: it may change their rules, and those changes must survive an upgrade.

All paths below are relative to the directory that holds this file.

## Before anything

- The repository must be a git repository. The generated skills judge freshness and history from git. If it is not one, say so and stop.
- Work from the repository's top level (`git rev-parse --show-toplevel`).
- Monorepos with several skill roots are not supported. Set up one root, and say that this is the limit.

## Choose the mode

| What the repository has | Mode | Read |
|---|---|---|
| None of the three skills | init | [references/init.md](references/init.md) |
| Any of the three skills, with or without a `context-kit-baseline` marker | upgrade | [references/upgrade.md](references/upgrade.md) |
| The user asks to re-judge or consolidate existing documents | the cleanup stage of upgrade | [references/cleanup.md](references/cleanup.md) |

Look for the skills in `.claude/skills` and `.agents/skills`. Skills of the same kind written by hand count: a directory named `architecture`, `architectures`, `decisions` or `plans` with a `SKILL.md` and a `references/` directory. ADR directories and other documents do not count; init handles those.

## What every mode holds to

- **Nothing is overwritten without approval.** Show what will be written or changed, with the reason, and apply only what the user approves.
- **The repository's own changes are kept.** A rule the repository changed on purpose stays, recorded with its reason in that skill's "Project adjustments" section.
- **Decisions are never inferred.** The reason for a choice cannot be read from code. Decisions start empty and are filled only from what the user states or from existing records the user approves importing.
- **Rules and documents are separate stages.** Changing a rule does not rewrite the documents written under the old rule. That is a later stage with its own approval.
- **Fixed tokens stay fixed.** The names listed in [references/localization.md](references/localization.md) are the same in every language, because checks and upgrades rely on them.
- **Give the reason.** When the user asks why a rule exists or an upgrade proposes one, take the reason from [references/rationale.md](references/rationale.md) and [references/changelog.md](references/changelog.md). Do not make one up.

## What is in this package

| Path | Use |
|---|---|
| `baseline/README.md` | The markings used in the baseline files |
| `baseline/VERSION` | The current baseline version |
| `baseline/en/` | The normative rule set: three skills, their templates, the workflow section |
| `baseline/<language>/` | A localization, usable when its `VERSION` equals `baseline/VERSION` |
| `references/adjustments.md` | The adjustment points: how to detect, what to ask, defaults |
| `references/localization.md` | What is fixed, what is localized, how to write in another language |
| `references/agent-locations.md` | Where each agent looks for skills and instruction files |
| `references/rationale.md` | Why each rule exists |
| `references/changelog.md` | What changed per baseline version, and the signatures of older rule sets |
| `examples/` | One good structure document, decision document and plan |
| `scripts/check.sh` | Read-only check of links, index and fixed tokens. Run from the repository: `sh <this directory>/scripts/check.sh` |

Read a reference when the step you are on names it, not all at once.
