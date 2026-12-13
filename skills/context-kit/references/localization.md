# Localization

The generated skills are written in the language the repository's documents use. The package itself is English.

## Fixed in every language

These are never translated. Checks, upgrades and links rely on them.

| Kind | Fixed form |
|---|---|
| Skill directory and `name` | `architectures`, `decisions`, `plans` |
| Directory and file names | `references/`, `_template.md`, `overview.md` |
| Frontmatter keys | `name`, `description`, `metadata`, `context-kit-baseline`, `context-kit-language`, `last-verified`, `paths` |
| Supersede marking | `> Superseded by [file](file)` and `> Superseded (partial) by [file](file) — …` |
| Decision file names | `yyyymmdd_<kebab-case-slug>.md`, ASCII lowercase |
| Structure and plan file names | `<kebab-case-slug>.md`, ASCII lowercase |
| Dates | `YYYY-MM-DD` in documents, `yyyymmdd` in file names |
| Workflow section markers | `<!-- context-kit:workflow:start -->`, `<!-- context-kit:workflow:end -->` |
| Explicit invocation word | `update` (the architectures skill's "with `update` or an area"). An area may be named in any language |
| Commands | Shell commands exactly as in the baseline. Placeholders in angle brackets, such as `<document path>`, are prose and are localized |

Everything else is localized: section headings, table headers, template headings, the "planned" marker, all prose, the description.

Type names, function names, file paths and code keep their original form in any language.

## Which source to generate from

For English, generate from `baseline/en/`. For another language:

1. If `baseline/<language>/` exists and its `VERSION` equals `baseline/VERSION`, generate from it. Its wording has been used in real work; do not rephrase it. Two things are not rephrasing: changing the register of the workflow section to match the instruction file, and filling the `glossary` with the terms the localization itself uses.
2. If it exists but its `VERSION` is lower, generate from `baseline/en/` and use the localization only as a guide to terms and style.
3. Otherwise generate from `baseline/en/`.

## Writing in a language with no localization

- Write each rule from what it means, in the way a careful technical writer in that language would state it. Do not translate sentence by sentence; translated rules read as foreign and are followed less well.
- Keep the same rules in the same order. Do not add, drop, merge or soften a rule. "Must" stays "must"; a signal stays a signal.
- Decide the terms first, then write. Fix one word each for: why note, reference, invariant, planned, rejected alternative, previous decision, in effect, not yet in effect, Done, Remaining, Context in progress, project adjustments, and any other recurring term you had to choose (decision, structure document, plan, area, freshness). Use the term the language's developers already use; keep the English word where that is what they use.
- Write the chosen terms in each generated skill's "Project adjustments" section (the `glossary` fill), so that documents written later and later upgrades use the same words. Each skill's glossary lists the terms that skill uses; the fill names the minimum, so add the others you fixed.
- Write rule text in the plain declarative register technical documentation uses in that language. The instruction file's register matters only for the workflow section.
- Punctuation follows the language. Where a fill instruction says a value "starts with a comma and a space" or "is in parentheses", use the language's own list separator and brackets.
- In a language written without spaces between words, a folded YAML description (`description: >`) turns each line break into a space. Break its lines only after sentence-final punctuation, or write it on one line.
- Limits given in characters are characters in every language: 1024 for a description, about 60 for an index row, 40 and 200 lines for documents. A language that says more per character simply fits more.
- The example phrases in the descriptions are what this user would actually type or say. Write them in the user's language and register, not as translations of the English examples.

## Checking the result

After generating, for each skill:

1. Open the baseline file beside the generated one. For each `id` group in the baseline, in order, find its rules in the generated file and confirm that none is missing and none is weaker. Outside the fill and adjust positions and the unchosen variants, the two should say the same.
2. Confirm that no fixed token was translated.
3. Confirm no marking is left. Run this on the directory that holds the real files: `grep -r` does not follow symlinked skill directories, and would report nothing.
   ```bash
   grep -rnE '\{\{(fill|adjust):|<!-- (variant|/variant|if|/if|id):?' <directory with the real skill files> <instruction file>
   ```
4. Read the description once as the user: would the phrases in it match what they say?

## Adding or updating a localization (for contributors)

- Copy `baseline/en/` to `baseline/<language code>/` and translate the prose, including the instruction text inside `fill` and `adjust` markings. Keep every marking, name and value as it is, in the same order.
- Write the baseline version it matches in `baseline/<language code>/VERSION`.
- When a baseline rule changes, each localization is updated in the same change or its `VERSION` stays behind. A localization that is behind is not used for generation.
- In the context-kit repository, `sh scripts/check-localizations.sh` confirms that a localization has the same files and the same markings in the same order as `en/`.
