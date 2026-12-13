# Baseline

The rule set that context-kit generates from. `VERSION` is the baseline version: an integer that rises only when a rule here changes.

- `en/` is normative.
- Any other directory is a localization. Its `VERSION` file names the baseline version it matches. A localization that lags is used only as a style reference.

The files under `en/` are not ready-to-use skills. They carry the markings below, all of which are resolved or removed when a skill is generated.

| Marking | Meaning | On generation |
|---|---|---|
| `{{fill:name \| instruction}}` | A value that comes from the project. The instruction says what to write. | Replaced by the value, written in the project's language |
| `{{adjust:name \| default N}}` | The value of an adjustment point | Replaced by the chosen value |
| `<!-- variant:point=value -->` … `<!-- /variant -->` | Alternative texts for an adjustment point that changes the shape of a rule. Each alternative starts with its own `variant` line. | Only the chosen alternative stays; the comment lines go |
| `<!-- if:condition -->` … `<!-- /if -->` | Text that exists only under a condition (`plans`, `plan-owner`, `empty-repo`, `non-english`) | Kept or dropped; the comment lines go |
| `<!-- id:… -->` | The ID of the rule group that follows, used by `references/rationale.md` and `references/changelog.md` | Removed |

Inside a markdown table cell the separator of a `fill` or `adjust` marking is written `\|`, so that the table still renders.

A localization keeps every marking exactly as it is and translates only the prose, including the instructions inside `fill` markings.
