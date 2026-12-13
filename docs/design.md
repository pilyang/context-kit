# context-kit design

Status: agreed design, written before implementation. This file is the shared brief for everyone (human or agent) who writes a part of the package. When the design changes, change this file in the same commit.

## 1. What context-kit is

context-kit is a management skill. It creates three project-owned skills in a repository and later raises them to a newer baseline.

| Generated skill | Holds |
|---|---|
| `architectures` | The current structure: component boundaries, flows, invariants. Kept current. |
| `decisions` | Weighty technical decisions: the reasoning and the rejected alternatives. |
| `plans` (optional) | Handover documents for work that spans sessions. |

Each generated skill has a `SKILL.md` with rules and an index table, and a `references/` directory with the documents.

Principles:

- **Generator, not library.** The generated skills belong to the repository. A repository changing its own rules is normal and must survive an upgrade.
- **Two modes: init and upgrade.** Promoting a project's improvement into the baseline is author work on this repository, not a skill feature.
- **A user has only the context-kit skill folder and their own repository.** They cannot compare against other repositories. Every rule's reason and every migration note must ship in the package.
- **Agent-neutral.** It must work in Claude Code, Codex and other agents that support Agent Skills.

Out of scope for the first version: repositories without git, monorepos with several skill roots, generating eval files for the generated skills.

## 2. Package layout and distribution

One repository is both a Claude Code plugin (with its marketplace manifest at the root) and a plain skill folder. Installers such as `npx skills add` and `gh skill install` copy only the skill folder, so everything the skill needs lives inside it.

```
.claude-plugin/            plugin.json, marketplace.json
skills/context-kit/
  SKILL.md                 mode selection and principles
  references/              init, upgrade, document cleanup, adjustment points, localization,
                           per-agent paths, changelog, per-rule rationale
  baseline/
    VERSION
    en/                    normative: architectures/, decisions/, plans/, workflow-section.md
    ko/                    localization, marked with the baseline version it matches
  examples/                a structure document, a decision document, a plan
  scripts/check.sh         links, index-to-file consistency, fixed tokens
evals/                     fixture scaffold scripts and cases (not shipped in the skill)
docs/design.md             this file
.claude/skills/            this repository's own architectures, decisions, plans
```

- **Language.** All prose in the package is English. `baseline/ko/` is the one exception and is treated as data. Other languages can be added by pull request in the same shape.
- **Rule rationale** lives in the package (`references/` rationale and changelog). This repository's own `decisions` skill holds only decisions about the kit's design.
- **Versions.** The baseline version is an integer that rises only when a baseline rule changes. The package version is semver in `plugin.json` and is independent: a fix to the management skill alone needs no upgrade in any repository.
- **Localization sync.** A check fails when a localization's version differs from `baseline/VERSION`.
- **Bundled files** are referenced by paths relative to `SKILL.md`. No path variable is portable across agents.

## 3. What gets generated

### Skill location

| Situation | Location |
|---|---|
| A skill directory already exists | Keep it |
| Claude Code only | `.claude/skills` |
| Other agents only | `.agents/skills` |
| Both | `.agents/skills` is the real directory; `.claude/skills/<name>` is a symlink |

Existing locations and skill names are never moved: instruction files and code comments cite full paths.

### Instruction file

- The workflow section goes into the file that exists (`CLAUDE.md`, `AGENTS.md`).
- If both exist and `CLAUDE.md` does not import `AGENTS.md`, write to `AGENTS.md` and propose adding `@AGENTS.md` to `CLAUDE.md`.
- If only `AGENTS.md` exists and Claude Code is used, propose a `CLAUDE.md` containing `@AGENTS.md`. This does not depend on whether Claude Code reads `AGENTS.md` natively.
- The section is wrapped in marker comments so that upgrade can find it.
- Keep the section short. Codex caps the combined instruction text at 32 KiB.

### Frontmatter

Only `name`, `description` and `metadata`, which every Agent Skills client accepts. `name` matches the directory. `description` stays under 1024 characters with the main trigger first.

```yaml
metadata:
  context-kit-baseline: "1"
  context-kit-language: ko
```

### Shape of a generated SKILL.md

1. Core rules, with the fill values filled in.
2. A project adjustments section: what was changed and why, declined baseline changes, the glossary of key terms chosen for this language.
3. The index table.

Rule IDs are not written into generated files.

### Fixed and localized

| | Items |
|---|---|
| Fixed, in English | Skill names (plural), `references/`, `_template.md`, `overview.md`, frontmatter keys (`last-verified`, `paths`, `metadata`), the marker `> Superseded by [..](..)`, decision file names `yyyymmdd_<kebab-case-slug>.md`, the workflow section markers |
| Localized | Section headings, table headers, template headings, the "planned" marker, all prose |

Only what a mechanical check needs is fixed. Upgrade finds sections by meaning and by order, so headings do not need to be English.

## 4. Four layers of rules

| Layer | Contents |
|---|---|
| Fixed | The fixed items above, the template section set, two-column index tables |
| Adjustment points | The nine below. Init detects or asks. |
| Fill values | Content, not policy: the components and user phrases in each description, the examples in the recording criteria, the "left to the code" list, where tests live, domain-specific items to record or not record |
| Free adjustments | Any rule a repository changes or adds on its own. Written in the adjustments section with the reason. |

### Adjustment points

| Point | Values | How it is set |
|---|---|---|
| Document language | Any | Detected, in order: the user's statement, existing documents, the instruction file, the conversation |
| Skill location | Table in section 3 | Detected |
| Instruction file | `CLAUDE.md`, `AGENTS.md` | Detected |
| Use plans | Yes, no | Asked |
| Plan owner column | Yes, no | Asked when plans are used |
| Supersede boundary | Release tag, merge into a named branch | Detected from tags and merge flow |
| Commit for document updates | Same commit as the code, or a separate commit by the coordinating session after merge | Default: same commit |
| Decisions index size signal | Row count | Default: 40 |
| Active plan limit | Number | Default: 3; per owner when the owner column is on |

A project with no tags yet, under the release-tag boundary, judges every decision as unreleased and so rewrites files in place. No separate "no boundary" value is needed.

## 5. Baseline rules

The baseline starts from the most recent field-tested rule set (the 2026-12-13 revision in the author's macOS app repository), with these changes:

- **Agent-neutral wording.** The instruction file name is a fill value. Explicit invocation and "plan mode" are worded without one tool's syntax.
- **Link check covers the whole repository** (`git grep`), not only the skill directories and the instruction file. In the source repository more than half of the citations of decision files are in source comments.
- **Size rules are signals, not caps.** When the decisions index passes 40 rows, tell the user that the recording criteria may be leaking and ask them to confirm before adding. When a decision document passes 40 lines or a structure document passes 200 lines, first check whether narrative or a second topic has mixed in.
- **Index rows** are one line of about 60 characters, inserted in file-name order. The reason (appending at the end makes branches conflict on the same line) is stated in the rule.
- **Plans.** The active limit is adjustable. An owner column variant exists; with it, the limit counts per owner and resuming looks up the current git user's plans first.
- **New rule.** When a rule of this skill is changed, write what changed and why in the adjustments section.
- **Left out.** Dated transitional notes that belong to one repository; the "impact scope" section and "deferred" verdict of the older decision template.

Lineage, for the rationale and migration notes:

| Generation | Traits | What went wrong |
|---|---|---|
| G0 | Record every technical decision, always a new immutable document, four-column index, structure documents updated only after a decision record | 229 rows, 75 KB index file |
| G1 | Recording criteria (any one of three), git-based staleness with `paths`, why notes, partial supersede, exception for unmerged decisions | 322 rows in seven weeks, 258 KB index file, 211 supersede markers |
| G2 | All three conditions, propose then approve, "lighter place" table, 40 lines, 60-character rows, two-column table, rewrite in place, plans added | Over-corrected: no history even for decisions that had shipped |
| G3 | G2 plus release boundary, whole-topic supersede, link check, moving lasting content out of plans | Baseline starting point |

### Template representation

- Each baseline skill is a readable English `SKILL.md` with markings, not a template-engine file.
- A fill value carries an instruction, for example "four to eight components of this project, by the names used in its code".
- An adjustment point that changes rule structure has its variants side by side.
- Rule IDs exist only in the baseline, as comments, and are stripped on generation.

### Changelog entry

Change ID, section, English before and after, the reason, and the effect on existing documents. Cautions go in the migration note, for example: rewriting documents into consolidated ones breaks `git tag --contains` as a release test, so compare the decision date with the last release tag instead.

## 6. Init

1. Detect the repository state: empty, has code, has similar documents (ADRs), has skills from an older rule set.
2. If older skills exist, hand over to upgrade.
3. Detect the adjustment points. Ask only whether to use plans and, if yes, whether to add the owner column.
4. Show one summary: the detected values, the draft descriptions, the glossary. The user corrects it there.
5. Generate the skills. Use the localization when one exists for the language and matches the baseline version; otherwise write in that language from the English baseline, from each rule's intent and not sentence by sentence.
6. Compare the result against the baseline rule list: no rule dropped or weakened. Run `check.sh`.
7. Write the workflow section into the instruction file.
8. If there is code, write `overview.md` and a table of candidate areas, and fill only the areas the user approves.
9. Tell the user to commit. Staleness judgement works only on committed documents.

State-specific behaviour:

- **Empty repository.** Only the frame. The architectures skill gets a note, "when the first structure exists, write the overview and refine the description", which is deleted when that is done.
- **Decisions start empty**: `SKILL.md` with rules and a table header, `references/_template.md` only. Reasons cannot be read from code, so nothing is inferred. Importing is proposed only when ADRs exist.

## 7. Upgrade

1. Compare the rule files with the current baseline, rule by rule, by meaning. Rule files are each `SKILL.md`, each `references/_template.md`, and the workflow section of the instruction file. Structure documents, decision documents and plans are not compared.
2. Classify each difference using the changelog and the version marker:

| Difference | Handling |
|---|---|
| A baseline change not yet applied | Propose it with its reason |
| The repository already made the same change | Mark as applied |
| The repository changed it in another direction | Show both; the default is to keep the repository's |
| A rule only the repository has | Leave it; check only for conflict with new rules |

3. Apply only what the user approves. Differences kept and changes declined are written in the adjustments section with the reason, so they are not asked again.
4. Raise the version marker. Run `check.sh`.
5. If an applied change has a note that existing documents are affected, offer the document cleanup stage. It needs its own approval.

Skills with no version marker go through the same procedure. The marker is a hint that separates "not yet applied" from "deliberately different".

## 8. Cleanup of existing documents

The skill owns the procedure and the safeguards. Which records survive is the user's call.

1. Report the current state: row count, size, supersede markers, where documents are cited from.
2. Write a transitional clause in the adjustments section: older documents are touched only when their decision changes. A repository may stop here.
3. Propose batches by area.
4. For each batch, before any edit, present a verdict table (keep, merge, move to a lighter place, delete) and get approval.
5. Apply, then run `check.sh`: no dangling links. Source files change in comments only.
6. One commit per batch.
7. When all batches are done, remove the transitional clause.

## 9. Evals

Fixtures are built by scaffold scripts, because a git repository cannot be committed inside another. `claude plugin eval` is the first candidate for the runner.

| Fixture | Verifies |
|---|---|
| Empty repository | Frame only; the refine-description note |
| Small English code repository with release tags | Structure documents filled, decisions empty, boundary detected |
| Korean README and `AGENTS.md` only | Korean output in `.agents/skills`, fixed tokens kept, no rule missing |
| Japanese repository | Output quality in a language with no localization |
| Repository with ADRs | Import is proposed, not performed |
| Older-format skills (synthetic) | Full comparison, documents untouched, transitional clause, link check |
| Baseline N with one adjustment and one hand-edited core rule | The four classes, adjustment kept, decline recorded, marker raised |
| Repository with several commit authors | Owner column question |

Fixtures and examples are synthetic or come from the author's own open project. No company code.

## 10. Verified before implementation

Checked on 2026-12-13 with Claude Code 2.1.346.

| Question | Result |
|---|---|
| Does Claude Code discover a project skill reached through a symlink? | Yes, for both a per-skill symlink (`.claude/skills/<name>` to `.agents/skills/<name>`) and a symlink of the whole `.claude/skills` directory |
| Does a repository with `plugin.json` and `marketplace.json` at the root, `source: "./"`, validate? | Yes (`claude plugin validate`), with a warning about a missing icon |
| Does Claude Code read `AGENTS.md` natively? | Not settled: the headless probe loaded no project instruction file at all. The design in section 3 does not depend on it. |
| How does `claude plugin eval` treat instruction files in the workspace? | Open. Settle when writing the first eval case. |

Note for `check.sh`: row length is counted in characters, not bytes.

## 11. Working method

- The main session writes the parts that need the whole design: the English baseline, the rationale, the management skill, upgrade and cleanup.
- Independent units go to subagents once the baseline is fixed: the Korean localization, `check.sh`, fixture scripts, example documents. One review is done by an agent without this design's conversation, reading the skill folder as a new user would.
- No worktrees. Agents write files in separate directories; the main session commits unit by unit.
- A commit names the model that wrote its content as co-author. Corrections to a subagent's unit are folded into that unit's commit.
- Commits go directly to `main`. Nothing is pushed without a request.

| Stage | Work |
|---|---|
| 1 | English baseline for the three skills, the workflow section, per-rule rationale, changelog format. Reviewed by the author before stage 2. |
| 2 | In parallel: Korean localization, `check.sh`, the first five fixtures, example documents. Main session: management `SKILL.md`, init, adjustment points, localization, per-agent paths. |
| 3 | Upgrade and document cleanup; the remaining fixtures |
| 4 | Fresh-eyes review |
| 5 | Run evals and fix; README; plugin manifests |
