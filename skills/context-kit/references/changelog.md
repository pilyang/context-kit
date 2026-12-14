# Baseline changelog

What changed in each baseline version, why, and what it means for documents that already exist. Upgrade reads this to classify and explain the differences it finds. Newest version first.

## Entry format

```markdown
### <version>-<n> <short title>
- **Rule**: <rule group ID> in <skill>, section "<English section heading>"
- **Kind**: added | changed | removed
- **Before**: <the English text before, or "—">
- **After**: <the English text after, or "—">
- **Why**: <the reason, with what went wrong under the old text>
- **Existing documents**: none | <what in the repository's documents no longer conforms, and how to bring it in line>
```

- The ID `<version>-<n>` is what a repository writes in its adjustments section when it declines a change.
- **Before** and **After** are complete enough to find the rule in a localized file by meaning.
- **Existing documents** is what triggers the offer of a cleanup stage. Write "none" when only future behaviour changes.

## Version 2

### 2-1 Lasting plan content may move to another project document
- **Rule**: `plan.move-out` and `plan.close` in plans, sections "Updating" and "Finishing or dropping"
- **Kind**: changed
- **Before**: "... to the place that fits (a test, a code comment, architectures, decisions, the instruction file)"
- **After**: "... to the place that fits (a test, a code comment, architectures, decisions, the instruction file, or another document the project keeps for that kind of fact)"
- **Why**: some lasting facts fit none of the five places. In one repository a plan held lists of behaviour that was implemented but not yet compared with the original it reproduces: not tied to one spot in the code, not structure, not a decision, and too long for a file read in every session. The project already kept a research document for such observations. With no place named, such content stays in the plan and is lost with it, or lengthens the instruction file.
- **Existing documents**: none.

## Version 1

The first baseline. There is no earlier version to change from, so it has no entries.

## Skills that predate the baseline

Repositories may hold skills with the same roles written before context-kit, with no version marker. Upgrade compares them with the current baseline as a whole. The signatures below say which differences are an older rule and not a project's deliberate choice, and what each means for existing documents. They apply to skills with no version marker. "Now" names the main rule groups; the old behaviour usually echoes in other places too (see upgrade, step 3). The reason for each current rule is under its ID in `rationale.md`.

### pre-1 Record on any technical decision, or on any one of several conditions
- **Signature**: no approval step; wording like "record whenever a decision is made" or "when one or more of the following holds".
- **Now**: `dec.criteria`, `dec.procedure`.
- **Why**: see `dec.criteria` in `rationale.md`.
- **Existing documents**: many records will not meet the three conditions. They stay valid as they are. Re-judging them is the cleanup stage and is optional.

### pre-2 Immutable decision documents
- **Signature**: "a recorded document is never edited"; a `Supersedes` section in the template; every change produces a new dated file.
- **Now**: `dec.change`, `dec.boundary`.
- **Existing documents**: none have to change. From now on a decision not yet in effect is rewritten in place.

### pre-3 Partial supersede
- **Signature**: `> Superseded (partial) by …` markings with "overturned part / valid part"; index rows with tails such as "(partly replaced on …)".
- **Now**: `dec.supersede`.
- **Existing documents**: existing partial markings stay. A topic is consolidated into one whole-topic document the next time its decision changes, or in the cleanup stage. Older markings often carry the qualifier in the repository's language (`> Superseded (부분) by …`); `check.sh` accepts any word in the parentheses, so they need no edit.

### pre-4 Decisions always rewritten in place, undated file names
- **Signature**: "every file in references/ is currently valid"; file names without a date prefix.
- **Now**: `dec.procedure` (dated names), `dec.change`, `dec.boundary`, `dec.supersede`, `dec.lookup` (a file missing from the table is an overturned decision).
- **Existing documents**: rename each decision file to `yyyymmdd_<slug>.md` using the decision date written in it, with `git mv`, and fix every link (`dec.links`). After renaming, the test for "in effect" by tag sees the rename commit; see the caution below.

### pre-5 Four-column decision index
- **Signature**: an index with `Date | Title | Summary | Reference` columns, often one flat table in date order.
- **Now**: `dec.table`, `dec.writing`.
- **Existing documents**: the index is rewritten to two columns in area sections, one line of about 60 characters per row. This can be done for the whole index at once (rows only, documents untouched) or section by section during cleanup. While both forms exist, new rows follow the form of the section they go into.

### pre-6 Link search limited to the skill directories
- **Signature**: a `grep` over the skills directory and the instruction file only.
- **Now**: `dec.links`.
- **Existing documents**: run `scripts/check.sh` once; it reports citations in source files that already dangle.

### pre-7 Structure documents updated only after a decision record
- **Signature**: the update workflow begins with "when a decision is recorded"; no `paths` or `last-verified` frontmatter.
- **Now**: `arch.updating`, `arch.reading`.
- **Existing documents**: each structure document needs `last-verified` and `paths` frontmatter added. Until a document has `paths`, the freshness check cannot run for it.

### pre-8 Reference table with status or path columns
- **Signature**: a third column for target area or implementation status; long rows.
- **Now**: `arch.table`.
- **Existing documents**: move the paths into each document's `paths` frontmatter and cut the row to one line on the topic. The table is small, so this is done when the change is applied, not left for cleanup.

### pre-9 Plans with dates, pull request numbers and per-session history
- **Signature**: dated plan file names; "Done" entries with pull request numbers or hashes.
- **Now**: `plan.record`, `plan.update`, `plan.move-out`.
- **Existing documents**: rename plan files to drop the date. Compress a plan to its handover state the next time it is updated, moving what outlives it to the place that fits first.

### pre-10 Skill named `architecture`, entry document with another name
- **Signature**: the directory and `name` are singular; the entry document is not `overview.md`.
- **Now**: fixed names.
- **Existing documents**: keep the existing names. Instruction files and source comments cite these paths, and renaming gains nothing a reader would notice. Record the names in the adjustments section.

### pre-11 Decision template with impact scope and verdict columns
- **Signature**: template sections for the affected code paths or clients ("impact scope"); an alternatives table with a verdict column ("rejected / deferred").
- **Now**: `dec.procedure` (the document holds only the decision, the reasons and the rejected alternatives).
- **Why**: lists of code paths go stale with the code, and a "deferred" alternative is an open question, which belongs in a plan or an issue.
- **Existing documents**: none have to change. New documents use the current template.

### pre-12 Documents updated after the merge
- **Signature**: a rule that has the coordinating session update the plan or the structure documents in a commit of their own after merging a worker's branch.
- **Now**: `arch.commit`, `plan.commit`.
- **Why**: see `arch.commit` in `rationale.md`.
- **Existing documents**: none. Tell the user that the routine changes: what was a commit on the main branch after the merge becomes a commit on the work branch before it.

## Cautions for cleanup

- **Consolidating breaks the release test.** A document rewritten or newly created during cleanup was added by a recent commit, so `git tag --contains` on its first commit reports it as not yet in effect. For such documents compare the decision date written in the document with the date of the last release tag, and note this in the adjustments section until the next release.
- **Source files change in comments only.** Moving a reason into a code comment must not change behaviour. Check the diff of non-document files before each batch is committed.
- **One batch, one commit.** A batch that turns out wrong can then be reverted alone.
