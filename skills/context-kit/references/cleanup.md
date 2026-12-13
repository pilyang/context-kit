# Cleanup of existing documents

Brings documents written under older rules in line with the current ones. It follows an upgrade, or the user asks for it directly.

This skill owns the procedure and the safeguards. Which records survive is the user's decision, batch by batch. Cleanup is optional: a repository may stop after step 2 and stay there.

The procedure comes from a real cleanup: 229 decision records were re-judged in six batches and became 32, and the index file went from 75 KB to 16 KB, with source files changed in comments only.

## 1. Report the current state

```bash
sh <this skill's directory>/scripts/check.sh
grep -c '^|.*](references/' <skills directory>/decisions/SKILL.md   # index rows
wc -c <skills directory>/*/SKILL.md
grep -l "^> Superseded" <skills directory>/decisions/references/*.md | wc -l
git grep -oE "[0-9]{8}_[a-z0-9-]+\.md" -- . ":!<skills directory>" | cut -d: -f1 | sort | uniq -c | sort -rn | head
```

Tell the user: how many rows and how large the index is, how many documents carry supersede markings, how many exceed the size signals, where decision documents are cited from outside the skills (source, tests, instruction file) and roughly how often, and what check.sh reports.

The citation count matters. Every document that is renamed, merged or deleted needs every citation fixed, and citations in source comments are easy to miss.

## 2. Write the transitional clause

Until cleanup is finished, old and new forms coexist. Upgrade writes this clause when it leaves anything in the older form; if it is already there, check it and go on. It sits in the "Project adjustments" section of the affected skill, in the repository's language, so that every session handles old documents the same way:

- Documents and index rows written before <date> may be in the older form. Name what that form looks like (long bodies, partial supersede markings, a four-column table).
- An old document or row is touched only when its decision changes. It is not edited just to match the form.
- A new row added to an old-form table section follows that section's columns; a new section uses the current form. If the old index is one flat table, a new row goes into it in date order, in its columns; area sections appear when the index is rewritten.
- Overturning an old document follows the current rules.

A repository that stops here is in a consistent state.

## 3. Propose batches

One batch is a set of documents that are judged together and committed together.

- For decisions, a batch is one area section of the index, or two small related ones. Records on one topic must be in the same batch, because they are merged into one document.
- Order the batches so that each can be checked on its own. Start with a small one.
- Before the first batch, deal with records that are out of scope as a whole kind, such as records about how the documents themselves are maintained. They are removed, and their content already lives in the skill files.
- Structure documents are brought to the current form in the batch whose decisions they link to.

Show the batches as a list with the number of records in each. The user may reorder or resize.

## 4. Judge a batch, before editing anything

Read every record in the batch. Judge each against the three recording conditions in the repository's decisions skill. Present one table:

| Record | Verdict | Goes to | Why |
|---|---|---|---|

Verdicts:

- **Keep as it is.** It meets the conditions and is already close to the form.
- **Merge into `<topic>`.** Several records hold the current decision on one topic between them. They become one whole-topic document that carries the decision, the reasons that still hold and the alternatives that are still rejected.
- **Move to a lighter place.** Name the place: a test, a code comment at a named spot, a why note in a named structure document, the instruction file.
- **Delete.** It defines behaviour that tests already pin, repeats what the code shows, or records a superseded step with no remaining value. Git keeps it.

For each merged topic, give the title of the new document and the records it absorbs.

Wait for the user's verdict on the table. They will change some rows; apply their version.

## 5. Apply the batch

- Write the merged documents from the template. Each holds the whole current decision; no partial supersedes, no history of how it was reached. Up to 40 lines; if a topic does not fit, check whether it is two decisions.
- A merged document's file name carries the date of the decision as it now stands. When the substance was settled by the earliest record and later records only refined it, use the earliest date.
- Move reasons to their lighter places. A reason moved into a code comment is written at the spot it explains, in the code's comment language. Source files change in comments only.
- Delete the absorbed and deleted records. Do not leave supersede markings pointing at merged documents: the old records were consolidated, not overturned.
- Rewrite the batch's index section in the current form: two columns, one line of about 60 characters per row, file-name order.
- Fix every citation of every file that was renamed or removed: other decision documents, structure documents' why notes, the instruction file, source and test comments.
  ```bash
  git grep -n "<old file name>"
  ```
- Bring the linked structure documents to the current form if the batch includes them: flow diagram, tables, one-line bullets, why notes with links, `last-verified` and `paths`.

## 6. Verify and commit the batch

```bash
sh <this skill's directory>/scripts/check.sh      # no errors
git diff --stat
git diff -- . ":!<skills directory>" ":!*.md"     # must be comment-only changes
```

- No dangling citation anywhere in the repository.
- Non-document files differ in comments only. If the project has a fast build or test command, run it.
- One commit for the batch, following the repository's commit conventions, saying how many records became how many and where the rest went. Commit only with the user's agreement; a standing agreement for the whole cleanup is enough.

Then go to the next batch at step 4.

## 7. Finish

When every batch is done:

- Remove the transitional clause from the adjustments section.
- Add one lasting note there if the supersede boundary is the release tag: documents rewritten during cleanup were added by recent commits, so the tag test reports them as not yet in effect. Until the next release, compare the decision date written in such a document with the date of the last release tag. Remove this note after that release.
- If the repository keeps eval files or other material that names decision documents, fix the names there.
- Run check.sh once more and report the before and after: rows, index size, documents.

## What cleanup does not do

- It does not decide a verdict without the user.
- It does not re-open decisions. A record that is kept or merged keeps its substance; if the user wants to change a decision, that is the decisions skill's ordinary procedure, after cleanup.
- It does not touch plans beyond renaming files that carry dates. A plan is compressed to its handover state the next time it is updated.
