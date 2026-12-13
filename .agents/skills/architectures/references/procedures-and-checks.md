---
last-verified: 2026-12-13
paths:
  - skills/context-kit/SKILL.md
  - skills/context-kit/references/
  - skills/context-kit/scripts/
  - evals/dry-runs/
---

# Procedures and checks

How the three procedures hand over to each other, and what `check.sh` relies on.

## Flow

```mermaid
flowchart TD
    S["SKILL.md: which skills<br/>does the repository have?"] -->|none| I["init"]
    S -->|any, marked or not| U["upgrade"]
    I -->|finds skills of this kind| U
    I --> SUM["one summary,<br/>accepted before any write"]
    U --> REP["one report,<br/>answered before any edit"]
    U -->|something stays in<br/>the older form| TC["transitional clause in<br/>Project adjustments"]
    U -.->|documents affected| C["cleanup"]
    TC --> C
    C --> VT["verdict table per batch,<br/>approved before any edit"]
    I --> CH["check.sh"]
    U --> CH
    C -->|after every batch| CH
```

## Components

| Procedure | Writes | Never writes |
|---|---|---|
| init | Skills, the workflow section, structure documents the user approved, imports the user approved | Decisions inferred from code; anything before the summary is accepted |
| upgrade | Rule text in `SKILL.md` and `_template.md`, the workflow section, the adjustments section, the version marker, index rows only when the user chose a rewrite | Structure documents, decision documents, plans |
| cleanup | Decision and structure documents, index sections, source comments, a test a verdict asked for | Executable source lines; anything before the batch's verdict table is approved |

| `check.sh` relies on | Defined in |
|---|---|
| Skill directories named `architectures` (or `architecture`), `decisions`, `plans` under `.claude/skills` or `.agents/skills` | `references/agent-locations.md`, `references/localization.md` |
| Decision file names `yyyymmdd_<slug>.md`, plan names without a date | baseline `dec.procedure`, `plan.record` |
| `> Superseded by [x](x)` on the first line; any word allowed in a partial marking's parentheses | baseline `dec.supersede`, changelog `pre-3` |
| Frontmatter keys `name`, `metadata.context-kit-baseline`, `last-verified`, `paths` | baseline templates and frontmatter |
| Index rows as table lines that link into `references/` | baseline `*.table` |

## Invariants and constraints

- Each procedure shows everything it will change and waits; no file is written before that answer
- The version marker is raised only when every pending and missing difference has an answer
- When upgrade leaves a table or document in the older form, it writes the transitional clause itself; cleanup only checks that it is there
- A decision document that is neither in the index nor marked is shown to the user during upgrade, because the current lookup rule reads "not in the table" as overturned
- A procedure change is not verified by reading it: the scenarios in `evals/dry-runs/README.md` are run by an agent that has not seen the previous text
- `check.sh` only reads, and it excludes the context-kit package itself from the repository-wide citation search, because the package's examples cite decisions of another project

> **why:** `claude plugin eval` is not used for the procedures: its session may not write under `.claude/skills`, takes one prompt with no answers, and does not load configuration a scaffold wrote. The record is in `evals/dry-runs/README.md`.

> **why:** Signatures of older rule sets apply only to skills with no version marker. A marked skill whose rule matches an older form was changed by the repository after generation, and is shown as the repository's change.
