# context-kit

A skill that gives a repository its own project-context skills and keeps them up to date.

| Generated skill | Holds |
|---|---|
| `architectures` | The current structure: component boundaries, flows, invariants. Read before structural work, updated in the same turn the work finishes. |
| `decisions` | Weighty technical decisions: the reasons and the rejected alternatives. Recorded only after you approve. |
| `plans` (optional) | Handover documents for work that runs across sessions. Deleted when the work is done. |

The generated skills live in your repository and belong to it. You can change their rules; context-kit keeps your changes when it upgrades them.

## Why a generator and not a shared skill

The index of documents is specific to each repository, the rules need tuning per project, and rules that live in the repository are versioned with the code they describe. What a shared skill would save is the setup and the porting of improvements between repositories. context-kit does those two things and nothing else:

- **init** creates the skills, written for your project: descriptions in your project's terms and your language, the workflow section in your agent instruction file, and first structure documents drafted from the code.
- **upgrade** compares your skills with the current baseline rule by rule, shows each difference with its reason, and applies only what you approve. It also adopts skills of this kind that were written by hand.

## Install

Claude Code, as a plugin:

```
/plugin marketplace add pilyang/context-kit
/plugin install context-kit@context-kit
```

Any agent that supports Agent Skills (Codex, Copilot, Gemini CLI, OpenCode, Amp and others): install the folder `skills/context-kit` with your agent's skill installer, or copy it into your user skills directory. For example:

```
npx skills add pilyang/context-kit --skill context-kit
```

Keep `--skill context-kit`. The repository also holds `architectures` and `decisions` skills under `.agents/skills`: they describe context-kit itself and are not meant to be installed. With one of them in your repository, context-kit would take your repository for one that already has its skills.

## Use

In a git repository, ask your agent:

- "Set up context-kit here." — runs init. It asks two questions (whether you want plans, and whether more than one person will run them), shows one summary of everything it detected, and writes nothing before you accept it.
- "Upgrade the context skills." — runs upgrade.
- "Clean up the old decision documents." — runs the cleanup stage: batch by batch, with a verdict table for you to approve before any edit.

To check a repository's skills at any time:

```
sh <path to>/skills/context-kit/scripts/check.sh
```

It only reads. It reports dangling citations of decision documents anywhere in the repository, index rows and files that disagree, renamed fixed tokens, and size signals.

## Languages

The generated skills are written in the language your repository's documents use. A few names stay in English in every language, because checks and upgrades rely on them; see [`skills/context-kit/references/localization.md`](skills/context-kit/references/localization.md).

`skills/context-kit/baseline/en` is the normative rule set. `baseline/ko` is a maintained Korean localization. For other languages the skills are written from the English rules. To contribute a localization, follow "Adding or updating a localization" in [`references/localization.md`](skills/context-kit/references/localization.md).

## An example in use

[pilyang/vim-action](https://github.com/pilyang/vim-action) is a project whose skills are kept with context-kit, in Korean: see its [`.claude/skills`](https://github.com/pilyang/vim-action/tree/main/.claude/skills) for the three skills with their documents, and the workflow section in its `CLAUDE.md`. The examples in `skills/context-kit/examples/` are English adaptations of documents from that project.

## What is in this repository

| Path | Contents |
|---|---|
| [`skills/context-kit/`](skills/context-kit/) | The skill: procedures, baseline, rationale for every rule, changelog, examples, the check script |
| [`evals/fixtures/`](evals/fixtures/) | Scripts that build sample repositories for evaluating init and upgrade |
| [`scripts/check-localizations.sh`](scripts/check-localizations.sh) | Maintainer check: every localization matches the English baseline in version, files and markings |
| [`docs/design.md`](docs/design.md) | The design of context-kit |

Limits of this version: the repository must use git, and one skill root per repository (no monorepo support).
