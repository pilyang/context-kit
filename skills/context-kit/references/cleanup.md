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

- For decisions, a batch is one area section of the index, or two small related ones. Records on one topic must be in the same batch, because they are merged into one document. When the old index is one flat table, group the records by topic, using the areas named in the decisions skill's description, and propose those groups as the batches; each becomes an area section when its batch lands, placed above the remaining flat table. Records that fit no area form their own batch, taken last; if they turn out to share a topic, name the area then.
- Order the batches so that each can be checked on its own. Start with a small one.
- Before the first batch, deal with records that are out of scope as a whole kind, such as records about how the documents themselves are maintained. They are removed, and their content already lives in the skill files.
- Structure documents are brought to the current form in the batch whose decisions they link to; when they link decisions in several batches, in the last of those. Those that link no decision go in the last batch.

Show the batches as a list with the number of records in each. The user may reorder or resize.

## 4. Judge a batch, before editing anything

Read every record in the batch. Judge each against the three recording conditions in the repository's decisions skill. A project adjustment that names a further kind of thing to record does not replace the conditions. Present one table:

| Record | Verdict | Goes to | Why |
|---|---|---|---|

Verdicts:

- **Keep as it is.** It meets the conditions and is already close to the form. Its substance does not change; fixing its links, and removing a line that another verdict in the batch makes untrue, are part of keeping it.
- **Keep, rewrite to the form.** It meets the conditions but carries narrative, code paths or history. The decision, the reasons and the rejected alternatives stay; the rest goes.
- **Merge into `<topic>`.** Several records hold the current decision on one topic between them. They become one whole-topic document that carries the decision, the reasons that still hold and the alternatives that are still rejected. The test for merging: would overturning one of them overturn the others? If not, they are separate decisions and stay separate documents, even when they sit in the same area.
- **Move to a lighter place.** Name the place: a new test, a code comment at a named spot, a why note in a named structure document, the instruction file.
- **Delete.** It defines behaviour that tests already pin, repeats what the code shows, or records a superseded step with no remaining value. Git keeps it.

For each merged topic, give the title of the new document and the records it absorbs.

Below the table, list what a rewrite or deletion would drop that is not a reason: open questions, known worries, things still to do. They have no place in a decision document, so the user says where each goes (an issue, a plan, nowhere).

Wait for the user's verdict on the table. They will change some rows; apply their version.

## 5. Apply the batch

- Write the merged documents from the template. Each holds the whole current decision; no partial supersedes, no history of how it was reached. Up to 40 lines; if a topic does not fit, check whether it is two decisions.
- A merged document's file name carries the date of the decision as it now stands. When the substance was settled by the earliest record and later records only refined it, use the earliest date. When a later record overturned part of it, use that later date. Reuse an existing file name: the name of the record whose date the merged document carries, unless its slug no longer describes the topic. Fewer citations change that way.
- Move reasons to their lighter places. A reason moved into a code comment is written at the spot it explains, in the code's comment language. Source files change in comments only.
- Before deleting a record that was overturned, carry over what is still true of it into the document that now holds the topic: the overturned option itself becomes a rejected alternative with the reason it was dropped, and so does every alternative that record rejected and that is still rejected.
- Delete the absorbed and deleted records. Do not leave supersede markings pointing at merged documents: the old records were consolidated, not overturned.
- A document that stays may name a deleted record in its section on the previous decision. Rewrite that entry as prose without the file name ("until 2026-03, retries used a fixed interval; the record is in git"), so that it does not read as a broken link.
- Rewrite the batch's index section in the current form: two columns, one line of about 60 characters per row, file-name order.
- Fix every citation of every file that was renamed or removed: other decision documents, structure documents' why notes, the instruction file, source and test comments.
  ```bash
  git grep -n "<old file name>"
  ```
- A citation that pointed at a file that never existed is fixed in the batch its topic belongs to: find the document it meant from the slug and the history of the line (`git log -S`), and ask the user when two candidates fit. Do not guess silently.
- Before editing a structure document, check it against its code with the freshness command in the architectures skill. The edit moves its base commit, so staleness that existed before the edit would no longer show.
- Bring the linked structure documents to the current form if the batch includes them: flow diagram, tables, one-line bullets, why notes with links, `last-verified` and `paths`.

## 6. Verify and commit the batch

```bash
sh <this skill's directory>/scripts/check.sh      # no errors
git diff --stat
git diff -- . ":!<skills directory>" ":!*.md"     # must be comment-only changes
```

- No new errors from check.sh. An error that belongs to a later batch may remain; say which batch owns it.
- Non-document files differ only in comments and in tests that a verdict added. If the project has a fast build or test command, run it.
- check.sh cannot see content lost in a merge or a deletion. Reread each surviving document against the records it absorbed and the overturned records deleted on its topic: every reason that still holds and every alternative that is still rejected is there.
- One commit for the batch, following the repository's commit conventions, saying how many records became how many and where the rest went. Commit only with the user's agreement; a standing agreement for the whole cleanup is enough.

Then go to the next batch at step 4.

## 7. Finish

When every batch is done:

- Remove the transitional clause from the adjustments section.
- Add one lasting note there if the supersede boundary is the release tag: documents rewritten during cleanup were added by recent commits, so the tag test reports them as not yet in effect. Until the next release, compare the decision date written in such a document with the date of the last release tag. Remove this note after that release.
- If the repository keeps eval files or other material that names decision documents, fix the names there.
- The comment changes made source files newer than the structure documents that describe them, so the freshness check of the architectures skill now fires for those documents. Confirm for each that only comments changed and raise its `last-verified`. If such a document was already stale before cleanup, or the user kept it out of scope, leave it and say so: it needs its ordinary check with the architectures skill, which will now also show the comment-only commits.
- The note on consolidated documents and the release test (changelog, "Cautions for cleanup") applies only when a document's content was rewritten or a document was created and release tags exist. A rename alone needs none.
- Run check.sh once more and report the before and after: rows, index size, documents.

## What cleanup does not do

- It does not decide a verdict without the user.
- It does not re-open decisions. A record that is kept or merged keeps its substance; if the user wants to change a decision, that is the decisions skill's ordinary procedure, after cleanup.
- It does not touch plans on its own beyond renaming files that carry dates. A plan is compressed to its handover state the next time it is updated.

## A plan as a batch, when the user asks

A user may want a long plan brought to its handover state now. Treat that plan as one batch, with the same order: verdict table first, edits after approval, source changed in comments only.

The verdicts are per entry of the plan:

| Verdict | When |
|---|---|
| Stays in the plan | It is needed to continue this plan: how the work is run, a blocked point, something waiting for the user. Merge entries that say one thing; where a later entry overturned an earlier one, keep the later |
| Moves to its place | It stays valid after the plan ends. Name the place and give the exact text: a test, a code comment at a named symbol, a structure document, the instruction file, another document the project keeps for that kind of fact, or a decision candidate (which then follows the decisions skill's procedure) |
| Already elsewhere | Say where, with the file and line. Delete from the plan |
| Out of date | The work is done or the point no longer holds. Delete |

Check each "already elsewhere" by opening the place. Where an entry contradicts the instruction file or another document, show the pair and ask which is current. Open items that fit none of these stay in the plan's remaining work or go where the user says.
