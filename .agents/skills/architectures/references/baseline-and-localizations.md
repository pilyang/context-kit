---
last-verified: 2026-12-13
paths:
  - skills/context-kit/baseline/
  - skills/context-kit/references/localization.md
  - scripts/check-localizations.sh
---

# Baseline and localizations

What a baseline file is made of, and what has to stay equal between `baseline/en` and a localization.

## Flow

```mermaid
flowchart TD
    E["baseline/en/&lt;skill&gt;/SKILL.md"] -->|copy, translate prose,<br/>keep every marking| K["baseline/ko/&lt;skill&gt;/SKILL.md"]
    V["baseline/VERSION"] --> KV["baseline/ko/VERSION"]
    E --> G{"init: language has a<br/>localization at the<br/>same VERSION?"}
    K --> G
    G -->|yes| GK["generate from the localization,<br/>wording unchanged"]
    G -->|no| GE["generate from en,<br/>written in the language"]
    E --> P["scripts/check-localizations.sh"]
    K --> P
```

## Components

| Marking in a baseline file | Carries | Resolved by |
|---|---|---|
| `{{fill:name \| instruction}}` | A value from the project | init, from the repository's written sources |
| `{{adjust:name \| default}}` | The value of an adjustment point | init, from `references/adjustments.md` |
| `<!-- variant:point=value -->` | Alternative rule texts for one adjustment point | init keeps one; upgrade picks the one the repository uses |
| `<!-- if:condition -->` | Text that exists only under `plans`, `plan-owner`, `empty-repo` or `non-english` | init |
| `<!-- id:group -->` | The rule group's ID | Removed on generation; used by `rationale.md`, `changelog.md` and upgrade |

The syntax itself is defined in `skills/context-kit/baseline/README.md`.

## Invariants and constraints

- A localization has the same files as `en/` and, in each file, the same markings with the same names in the same order; only prose and the instruction text inside `fill` and `adjust` differ
- A localization is used for generation only when its `VERSION` equals `baseline/VERSION`; behind, it is a style reference
- A baseline file is not a usable skill until every marking is resolved; a marking left in a generated file is an error that init's own check looks for
- Inside a markdown table cell the separator of a marking is written `\|`
- The `empty-repo` condition appears in three places that are deleted together later: the note under "Project adjustments", the sentence above the Reference table, and a line in the workflow section
- `baseline/VERSION` rises only when a rule changes, and from the first release on, each rise has an entry in `references/changelog.md`

> **why:** Equal version files do not prove that a localization was updated: an edit to `en/` alone leaves both at the same number. `scripts/check-localizations.sh` compares the marking sequence for that reason, and it is run before committing a baseline change.

> **why:** Rule IDs stay out of generated files because the whole `SKILL.md` is read on every use of the skill, and upgrade finds rules by meaning and section order, which also works across languages.
