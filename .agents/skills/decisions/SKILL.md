---
name: decisions
description: >
  The weighty technical decisions of context-kit (a skill that generates and upgrades a repository's project-context skills) — the reasons
  and the rejected alternatives — recorded and looked up.
  Use whenever: (1) something already decided is about to be changed or reverted — BEFORE touching
  the package layout and distribution, the marking syntax, how upgrade compares, what is fixed across languages, how the package is evaluated,
  check the table below first, even when the user never says "decision";
  (2) someone asks why it was decided that way —
  "왜 이렇게 정했지?", "왜 규칙 ID 를 안 넣어?", "why is this compared by meaning?";
  (3) alternatives were compared and one was rejected, or the user says
  "X 대신 Y 로 바꾸자", "이 결정 기록해줘".
  Recording happens only after the user approves. The current structure itself belongs to the architectures skill.
metadata:
  context-kit-baseline: "1"
  context-kit-language: "en"
---

# Decisions — the reasons behind choices that must not be reverted

Purpose: keep the "why" that cannot be learned even after reading the code, the tests and the structure documents.
The more documents there are, the harder the needed decision is to find and the more there is to read each time. So record little. Not recording is the default.

Division of roles:
- This skill: "why it was decided that way"
- architectures skill: "what is the structure now"

## Recording criteria

The question: "Without this record, would someone who has read the code, the tests, architectures and `AGENTS.md` take this for a mistake and revert it?"

Record only when **all three** conditions hold.

1. The reason cannot be read anywhere in the repository. If the code, the tests, architectures or `AGENTS.md` already carry it, do not record
2. There is a real pull to revert it. A more common or more plausible-looking alternative exists. A choice with no alternative is not a decision
3. It does not fit in a lighter place. Try the table below from the top; only what reaches the bottom is written here

| Content | Where it goes |
|---|---|
| The fact that the behaviour is this | A test (here: a fixture under `evals/fixtures/` and its expected result, or a dry-run scenario) |
| The reason for one spot in the code | A code comment |
| One to three lines of reason beside a structure | A why note in architectures |
| A rule that always holds | `AGENTS.md` |
| What fits in none of the above | decisions |

What reaches the last row: explaining the rejected alternatives with their reasons takes more than three lines, it spans several structure documents, or it is a decision about direction with no structure to attach to.

Record:
- A choice of structure or direction where a plausible alternative was rejected for a reason
- A choice whose reason is a measurement. Keep the conditions and the numbers
- A choice whose reason is an outside constraint the code does not show (how each agent discovers skills and instruction files, the limits of the Agent Skills frontmatter)

Do not record:
- The definition of how a feature behaves → a test or architectures
- Tuning values (timeouts, sizes, counts) → the constant in the code and a comment beside it. Record only when a measurement rejected an alternative, under "a choice whose reason is a measurement"
- A phenomenon that was observed → a test that reproduces it, or the invariants and constraints in architectures
- Conventions → `AGENTS.md`
- Rules for maintaining documents and skills → written directly into that SKILL.md
- The reason for a baseline rule → `skills/context-kit/references/rationale.md`; the reason for a change to one → `references/changelog.md`. Those ship with the package; this skill does not

## Recording procedure

1. Do not record on your own. At the end of the work, propose a candidate as "one line of decision, plus why it meets the three conditions", and write only what the user approves. Even when the user says "record this", if it falls short of the criteria, propose the lighter place first
2. One pull request usually has zero candidates. With two or more, first suspect that the definition of a feature's behaviour has mixed in
3. Copy `references/_template.md` to `references/yyyymmdd_<kebab-case-slug>.md`. The date is the day of the decision; confirm it with `date +%Y%m%d`
4. One document is one decision, up to 40 lines. It holds only the decision, the reasons and the rejected alternatives. No story of the review, no list of code paths, no pull request numbers. Past 40 lines, first check whether narrative or a second decision has mixed in
5. Add a row to the matching area section of the table below. Within a section, insert it in file-name order (which is decision-date order). Do not append at the end: branches that each append end up editing the same line and conflict
6. If the structure is affected, update the architectures reference in the same turn and link this document from its why note

## When a decision changes

Changing a decision is the same as recording one: only after the user approves. When proposing, show the result of the test below together with the handling it leads to. If the user picks the other handling, follow that.

The test — has the old decision document gone out in a release:

```bash
git tag --contains $(git log --diff-filter=A --format=%h -1 -- <old decision document path>)
```

No output means it is not yet in effect; a tag means it is in effect. A document that is not committed yet is also not yet in effect.

| Situation | Handling |
|---|---|
| A decision not yet in effect changes | Rewrite the same file as the new decision. If the topic or the decision date changed, rename it with `git mv` |
| A decision not yet in effect goes away | Delete the file and its row in the table |
| A decision in effect is overturned (the same when only part is overturned) | Write a new document, put a one-line marking on the old one, remove the old row from the table. The old file stays |

When rewriting a decision not yet in effect:
- It was never in force, so do not write a `Previous decision` section
- If the dropped option is a plausible alternative, keep it as one row in the `Rejected alternatives` table

When overturning a decision in effect:
- The new document holds the **whole** current decision on that topic. Move over what is still valid in the old document and the alternatives that are still rejected. Do not create partial supersedes
- In the new document's `Previous decision` section, link the old document and write in two or three lines what it was and why it changed
- Put one line at the very top of the old document: `> Superseded by [yyyymmdd_new.md](yyyymmdd_new.md)`. Leave its body as it is
- Do not hang tails such as "(… partly superseded)" on rows of the table
- Exception — when the old document holds several independent decisions in one file and cannot be replaced as a whole, keep it in the table and rewrite its row to what remains valid. At the very top of the old document put `> Superseded (partial) by [...](...) — <the part overturned>`

In every case, before renaming or deleting a file or removing its row, find the links that point at it and fix them together. Citations also live in source comments, so search the whole repository:

```bash
git grep -n "<old file name>"
```

If a why note in architectures points at the old document, point it at the new one.

## Looking up

- Pick only the related documents from the table below. Do not read them all
- The documents in the table are the decisions currently valid. If it is not in the table, no decision is recorded. Do not answer by guessing a reason from the code. Say there is none
- A file in `references/` that is not in the table is an overturned decision. Read it directly only when investigating "why was it that way then, and why did it change". Deleted documents are in git: `git log --diff-filter=D --name-only -- .agents/skills/decisions/references`

## Writing rules

- A row of the table is one line of about 60 characters stating the decision. Reasons, alternatives and change history stay in the document
- One bullet is one line. Comparing alternatives is a table
- When the table passes 40 rows, tell the user before writing a new one and ask them to confirm. It is not a limit; it is a sign that the recording criteria may be leaking

## Project adjustments

When a rule in this file is changed, write here what changed and why. What is written here overrides the rules above.

- The fixtures under `evals/` build sample repositories that have decision documents of their own, so `evals/` names many decision files that do not exist here. Leave it out of the link search (`git grep -n "<old file name>" -- . ':!evals'`) and of the check (`sh skills/context-kit/scripts/check.sh --exclude evals`)

## Decision table

One section per area: a `###` heading with the area's name, then its own table with the header below. Within a section, file-name order. When no section fits, make a new one. The empty table below is only the form; remove it when the first section is added.

| Decision | Document |
|---|---|
