---
last-verified: 2026-12-13
paths:
  - skills/context-kit/
  - scripts/
  - evals/
---

# Overview

context-kit is a set of documents that an agent follows, plus two shell scripts. Nothing is compiled or run as a program. "Structure" here means which file expects what of which other file.

## Flow

```mermaid
flowchart LR
    B["baseline/en<br/>(normative rules + markings)"] --> L["baseline/&lt;language&gt;<br/>(same markings, translated prose)"]
    B --> I["init<br/>(references/init.md)"]
    L --> I
    I -->|resolves markings,<br/>fills from the project| R["a repository's skills<br/>(SKILL.md, _template.md,<br/>workflow section)"]
    R --> U["upgrade<br/>(references/upgrade.md)"]
    B --> U
    C["changelog.md<br/>rationale.md"] --> U
    U -->|approved rule changes only| R
    U -.->|offers| K["cleanup<br/>(references/cleanup.md)"]
    K -->|approved verdicts,<br/>batch by batch| D["the repository's<br/>documents"]
    R --> S["scripts/check.sh"]
    D --> S
```

## Components

| Part | Responsibility |
|---|---|
| `skills/context-kit/SKILL.md` | Chooses the mode from what the repository has; states what every mode holds to |
| `baseline/en/` | The rules a generated skill carries, with markings for what varies per project |
| `baseline/<language>/` | A localization: the same markings in the same order, prose translated |
| `references/init.md`, `upgrade.md`, `cleanup.md` | The three procedures, each read only when its step is reached |
| `references/adjustments.md`, `agent-locations.md`, `localization.md` | What init detects or asks, where agents look, what stays fixed across languages |
| `references/rationale.md`, `changelog.md` | Why each rule exists; what changed per baseline version and the signatures of older rule sets |
| `scripts/check.sh` | Read-only check of a repository's skills: citations, links, index, fixed tokens, size signals |
| `examples/` | One document of each kind, cited by init as the level of detail to aim for |
| `scripts/check-localizations.sh` (repository root) | Maintainer check that every localization mirrors `baseline/en` |
| `evals/fixtures/`, `evals/dry-runs/` | Sample repositories and the scenarios for running the procedures on them |

Only `skills/context-kit/` reaches a user. Skill installers copy that folder alone, so nothing in it may depend on a file outside it.

## Invariants and constraints

- Every file the procedures name exists inside `skills/context-kit/`, and is referenced by a path relative to `SKILL.md`
- A rule group in the baseline, its entry in `rationale.md` and the changelog refer to each other by the same `id`
- The fixed tokens listed in `references/localization.md` are the ones `check.sh` tests and the ones the baseline uses; a token changed in one place and not the others passes unnoticed until a user's check fails
- Upgrade never edits a repository's documents; only cleanup does, and only after a verdict table is approved

> **why:** The package is a generator, not a shared library: a repository owns its generated skills and may change them, so upgrade compares by meaning and keeps what the repository changed. The reasoning is in `docs/design.md`, sections 1 and 7.

Details: [baseline-and-localizations.md](baseline-and-localizations.md), [procedures-and-checks.md](procedures-and-checks.md).
