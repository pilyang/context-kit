# Adjustment points

The nine choices a repository makes when the skills are generated. Detect what can be detected, ask only the two that cannot, and show every value in the summary so the user can correct it.

A repository may also change any other rule. That is a free adjustment: it is not asked about, and it is written in the skill's "Project adjustments" section when it happens.

| Point | Marking in the baseline | Values | Set by |
|---|---|---|---|
| Document language | `adjust:language`, `if:non-english`, the language of all prose | Any | Detected |
| Skill location | The directory the skills are written to | See `agent-locations.md` | Detected |
| Instruction file | `fill:instruction-file` | `CLAUDE.md`, `AGENTS.md` | Detected |
| Use plans | `if:plans` | Yes, no | Asked |
| Plan owner column | `variant:plan-owner`, `if:plan-owner` | `on`, `off` | Asked, when plans are used |
| Supersede boundary | `variant:supersede-boundary`, `adjust:boundary-branches` | `release-tag`, `branch-merge` | Detected |
| Commit for document updates | `variant:doc-commit` | `same-commit`, `after-merge` | Default `same-commit` |
| Decisions index size signal | `adjust:decisions-index-signal` | A row count | Default 40 |
| Active plan limit | `adjust:active-plan-limit` | A number | Default 3 |

## Detecting

### Document language
Take the first that gives an answer:
1. What the user said in this conversation about the language of the documents.
2. The language of existing skills of this kind or of ADRs in the repository.
3. The language of the prose in the instruction file.
4. The language the user is writing in now.

When the signals disagree (an English instruction file, a user writing in Korean), say which was chosen and why in the summary. Code comments and commit messages are weak signals; use them only to break a tie.

### Skill location and instruction file
Follow `agent-locations.md`.

### Supersede boundary
The boundary is the event after which a decision counts as "in effect": others have lived with it, so overturning it leaves a record.

```bash
git tag --list | head -20            # are there release tags?
git branch -a --format='%(refname:short)'
git log --merges --oneline -20        # is work merged into shared branches?
```

| What git shows | Value |
|---|---|
| Tags that mark releases (`v1.2.0`, `1.2.0`, date-based versions) | `release-tag` |
| No release tags; work reaches a shared branch through merges or pull requests | `branch-merge`, with `boundary-branches` set to the default branch plus a long-lived integration branch (`dev`, `develop`) if one exists |
| No release tags, no merge flow (a single author committing to one branch) | `release-tag` |

With `release-tag` and no tags yet, every decision tests as not yet in effect and is rewritten in place. That is the intended behaviour before a first release, so no third value exists.

A deployed service that tags nothing but ships on every merge belongs to `branch-merge`.

### Commit for document updates
Default `same-commit`. Choose `after-merge` only when the user says, or the instruction file shows, that implementation is handed to workers on their own branches or worktrees while a coordinating session keeps the shared documents.

### Size signal and plan limit
Use the defaults. They are shown in the summary; the user changes them there if they want.

## Asking

Ask these two, in the user's language, and nothing else:

1. "Do you want a plans skill for work that runs across several sessions?" State that it is optional and can be added later: upgrade offers any baseline skill the repository does not have.
2. If yes: "Will more than one person run plans in this repository?" If yes, the owner column is `on`. Do not decide this from the commit history alone: a project set up by one person often gains others later.

With the owner column `off`, the generated plans skill carries a line in its adjustments section saying how to turn it on later.

## The summary

One screen, before anything is written, with the labels in the user's language. The user corrects it in their reply.

```
Language            Korean (from AGENTS.md and this conversation)
Skills              .agents/skills/{architectures,decisions,plans}
                    .claude/skills/* symlinks (CLAUDE.md is present)
Instruction file    AGENTS.md  (workflow section; CLAUDE.md gets @AGENTS.md)
Supersede boundary  release tag (v0.1.0 … v0.2.0 found)
Document commits    same commit as the code
Plans               yes, owner column off, up to 3 active
Decisions signal    40 rows
Replaces            <existing guidance about architecture or decision documents, quoted,
                     with what happens to it; pointers elsewhere, with the proposed wording;
                     "nothing" when there is none>
Descriptions        <the draft description of each skill, in full>
Project rules       <the project-specific values that become rules: what is left to the code,
                     where behaviour tests live, outside constraints, domain items to record
                     or not record; "none" when nothing was evident>
Glossary            <for a non-English language: the chosen terms>
```

The descriptions are part of the summary because they decide whether the skills are ever loaded, and only the user knows what they actually say when they ask. The project rules are there because they are written into the skills as rules and the user has not otherwise seen them.
