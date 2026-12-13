---
name: architectures
description: >
  The current structure of {{fill:project | the project's name and a few words on what it is}} — component boundaries,
  {{fill:main-flow | the main flow in a few words, such as "the path from key input to execution"}}, invariants — kept current.
  Use whenever: (1) the structure or a flow has to be understood —
  {{fill:ask-phrases | two or three things this user actually says when asking about structure, quoted, in the user's language}} —
  read references before digging through the code;
  (2) code work that affects the structure starts or finishes —
  {{fill:components | four to eight components of this project, by the names used in its code}}: adding, moving or deleting
  types or modules, changing a contract between components, adding a dependency — read the related documents first
  and update them in the same turn, even when the user never says "architecture";
  (3) an explicit request — {{fill:explicit-phrases | one or two phrases, such as "check the structure docs", in the user's language}}.
  Reasons for decisions: the decisions skill<!-- if:plans -->. Work in progress: the plans skill<!-- /if -->.
metadata:
  context-kit-baseline: "{{adjust:baseline-version | from baseline/VERSION}}"
  context-kit-language: "{{adjust:language | language code, such as en or ko}}"
---

# Architectures — the single source for the current structure

<!-- id:arch.purpose -->
Purpose: the structure documents always reflect the current state of the code.
A stale document makes people work from a wrong premise. So record little, and keep what is recorded current.

Division of roles:
- This skill: "what is the structure now" — the current state only
- decisions skill: "why it was decided that way" — weighty decisions live there and are linked from here
<!-- if:plans -->
- plans skill: "what is being worked on now"
<!-- /if -->
- {{fill:instruction-file | the agent instruction file of this repository, such as CLAUDE.md or AGENTS.md}}: commands, conventions, rules that always hold. Do not copy them here

## What to record

<!-- id:arch.threshold -->
Test: "Can it be learned by reading one or two files for five minutes?" If so, the code is the document.

Record:
- Flows that cross several files or modules — {{fill:flow-example | this project's main flow written as a chain of its real names}}
- Component boundaries and external contact points — {{fill:boundary-example | the contracts between this project's components and the outside systems it touches}}
- Invariants that break silently when violated — {{fill:invariant-example | one real invariant of this project}}
- Why notes — one to three lines beside the structure they explain, when the structure is at risk of being reverted or the reason is a constraint the code does not show

Left to the code: function signatures, logic inside a single file, the directory tree{{fill:left-to-code | further lists that already have a single source in this project, each with that source named, such as "the full key mapping (the fixture tests are the source)". The value starts with a comma and a space; omit when there are none}}.

<!-- id:arch.overview -->
`references/overview.md` is the entry point. It shows the whole at component level; details go in the individual references.

## Writing rules

<!-- id:arch.writing -->
<!-- if:non-english -->
- {{fill:language-rule | state the document language, and that technical terms, type and function names and code stay in their original form}}
<!-- /if -->
- A flow or relationship of three or more nodes is a mermaid diagram. A list along one attribute is a table. Prose is for why notes and for explaining invariants
- What a diagram or table already says is not repeated in prose
- One bullet is one line
- Up to 200 lines per document. Past that, first check whether something from "left to the code" has mixed in; then trim or split by topic
- One reference is what one task reads as a whole. When several topics that are read separately gather in one file, split it
- Write the current state only. Earlier values, change history and how a milestone went are kept by git
- Mark a design that is not implemented yet with `(planned)`
- When a structure goes away, delete the why notes that were attached to it
- Where a decision document exists, write a why note of one to three lines and the link. Do not repeat the body of the decision document

## Reading — when the structure has to be understood

<!-- id:arch.reading -->
1. Pick only the related documents from the Reference table below. Do not read them all
2. Judge freshness by whether `paths` has commits after the commit that last changed the document. The base commit is not written in the document; it comes from git:
   ```bash
   git log --oneline $(git log -1 --format=%h -- <document path>)..HEAD -- <paths...>
   ```
   - No output: current. Use it as it is
   - Output: if those commits disagree with the document, update it first, then use it. If they do not, raise only `last-verified` in the frontmatter to today (the base commit moves forward only when the document changes)
   - The document is not committed yet: it cannot be judged, because the command prints nothing either way. Treat it as unverified and compare it with the code
3. For a question the documents do not answer, read the code to answer it, and if it meets "What to record", leave it as a new reference
4. Follow the invariants and contracts you read. If one cannot be followed, that is a change to the structure: tell the user, and first check whether a decision in the decisions skill's table applies

## Updating — when the structure has changed

<!-- id:arch.updating -->
In the same turn that work affecting the structure finishes:

1. Update the affected references. For a new area, copy `references/_template.md` to `references/<kebab-case-slug>.md` and add a row to the table below
2. Raise `last-verified` to today's date (`date +%Y-%m-%d`)
3. If the component level is affected, update `overview.md` too
4. If a weighty decision is involved, follow the decisions skill's procedure (propose, then approval) and link it from the why note. Update the structure document even when no decision is recorded

<!-- id:arch.commit -->
<!-- variant:doc-commit=same-commit -->
The document update goes in the same commit (pull request) as the code change. In the same commit, that commit becomes the base commit and the freshness check does not fire. A commit that only fixes the document, such as a typo, also moves the base commit, so check then that nothing in `paths` disagrees with it.
<!-- variant:doc-commit=after-merge -->
The document update goes in the same commit (pull request) as the code change. When the implementation is handed to a worker on its own branch or worktree, the coordinating session updates the structure documents in one commit right after merging that work. Until that commit the freshness check fires for the merged code, which is correct. A commit that only fixes the document, such as a typo, also moves the base commit, so check then that nothing in `paths` disagrees with it.
<!-- /variant -->

## Explicit invocation

<!-- id:arch.explicit -->
When the user invokes this skill by name:

- With nothing else: run the `git log` check above on every reference and report the state as a table. Update after the user confirms
- With `update` or an area: verify that document and update it directly

## Reference document format

<!-- id:arch.paths -->
Start from a copy of `references/_template.md`. `paths` lists only the code paths the document actually describes. Listed broadly, every unrelated commit triggers a check and the judgement means nothing. `overview.md` is the exception: its `paths` are the top-level source directories of the components it names, and the check there is only whether a component or the main flow changed.

## Project adjustments

<!-- id:arch.adjustments -->
When a rule in this file is changed, write here what changed and why. What is written here overrides the rules above.

<!-- if:non-english -->
- Terms: {{fill:glossary | the words chosen in this language for "why note", "reference", "invariant" and "planned", so that later documents use the same ones}}
<!-- /if -->
<!-- if:empty-repo -->
- No structure exists yet. When the first code that spans more than one file lands: copy `references/_template.md` to `references/overview.md` (the main flow as a diagram, the components as a table, only invariants verified in the code) and add its row to the Reference table; append " — <a real example from the code>" to the bullets of the "Record" list above that have none; in the template's `paths` line keep the placeholder and add "such as <a real directory>"; replace the generic wording about the flow and the components in this skill's description, and about areas in the decisions skill's description, with the real names, and show both descriptions to the user; then delete this line, the sentence above the Reference table that points here, and the matching line in the instruction file's workflow section
<!-- /if -->

## Reference table

<!-- id:arch.table -->
A row changes only when a document is added, deleted or renamed. The content is one line on the topic the document covers. Implementation status and code paths do not go here (paths are in each document's `paths` frontmatter).

<!-- if:empty-repo -->
The table is empty until the first structure exists. See the note under "Project adjustments".

<!-- /if -->
| Document | Topic |
|---|---|
| [overview.md](references/overview.md) | {{fill:overview-topic \| one line: the whole flow and the components}} |
