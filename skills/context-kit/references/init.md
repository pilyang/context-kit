# Init

Creates the skills in a repository that has none. Nine steps; do them in order.

## 1. Detect the state of the repository

```bash
git rev-parse --show-toplevel
git log --oneline | head -50
git ls-files | head -200
ls -d .claude/skills .agents/skills 2>/dev/null
```

| State | How to tell | Consequence |
|---|---|---|
| Has skills of this kind | A `SKILL.md` under `architecture`, `architectures`, `decisions` or `plans` in a skills directory | Stop init. Go to [upgrade.md](upgrade.md) |
| Empty | No source files; at most a README, licence, instruction file | Frame only: step 8 writes no structure documents, and still runs its check |
| Has code | Source files exist | Structure documents are drafted in step 8 |
| Has decision records | `docs/adr/`, `doc/adr/`, `docs/decisions/`, `adr/`, files named like `0001-*.md` or with "Status / Context / Decision" headings | Import is proposed in step 8 |

A repository can be both "has code" and "has decision records".

Also read the instruction file now for text that already says how to handle architecture or decision documents ("add an ADR with the next number"). Such text will contradict the workflow section, so it is settled in the summary of step 4, before anything is written. Note pointers to the existing records in the README or a contributing guide as well ("the reasons behind the design are in docs/adr"); they go in the summary with a proposed rewording, and are changed only if the user agrees.

## 2. Detect the adjustment points

Follow [adjustments.md](adjustments.md) and [agent-locations.md](agent-locations.md). Detect everything that can be detected before asking anything.

## 3. Ask the two questions

Whether to use plans, and if so whether more than one person will run them. No other adjustment point is asked. See [adjustments.md](adjustments.md).

## 4. Draft the descriptions and show the summary

The description decides whether a skill is loaded at the moment it is needed. A generic description ("records the architecture of this project") does not match what a user types when they are about to change the event pipeline. So each description is written from this project:

- **Components and areas** come from the code: the names used in directories, modules and types, not paraphrases. Four to eight for architectures; four to six areas for decisions.
- **Phrases** are what this user would say, in the language they use with the agent. Take them from this conversation and the instruction file where possible; otherwise propose natural ones and let the user correct them in the summary.
- Keep the shape of the baseline description: what the skill is, then "Use whenever" with the numbered cases, then what the other skills cover.
- At most 1024 characters, counted as characters. In English the fixed text of the baseline description already takes about half of that, so the fills together have roughly 400 characters (other languages differ; count the result): prefer fewer, sharper phrases and components to a complete list. The first case is the one that matters most.

For an empty repository there are no components or areas yet. Describe the project in the user's words (without a name, if they gave none), write the main flow, the component case of architectures and the areas of decisions generically, and rely on the note placed in step 5 to refine them later.

When a written source and the user disagree (a README that describes another project), use the user's words and say so in the summary.

If the instruction file has guidance that the workflow section will contradict, add it to the summary: quote the existing text and say what will happen to it (replaced by the workflow section, or removed). Accepting the summary settles it. If the user wants to keep the old text, do not write the workflow section beside it: say that the two contradict and ask which one stands.

Then show the summary in the form given in [adjustments.md](adjustments.md) and wait. Apply the user's corrections. Do not write any file before the user accepts the summary.

## 5. Generate the skills

Source directory: see "Which source to generate from" in [localization.md](localization.md). The markings are explained in `baseline/README.md`.

For `architectures`, `decisions`, and `plans` if chosen, write `<skills directory>/<name>/SKILL.md` and `<skills directory>/<name>/references/_template.md`:

1. Resolve every `variant` to the chosen value and every `if` by its condition (`plans`, `plan-owner`, `empty-repo`, `non-english`).
2. Replace every `adjust` with its value. `baseline-version` is the content of `baseline/VERSION`.
3. Replace every `fill` with a value from this project, following its instruction. A fill that says "omit when there are none" leaves nothing behind, not an empty bullet.
4. Remove every `id` comment. Replace the placeholder `<path to this skill>` in the decisions skill with the skill's real path from the repository's top level.
5. For a language without a usable localization, write the prose in that language as [localization.md](localization.md) describes.

Fill values come from the repository, not from imagination. A written source is the code and its comments, the instruction file, the README, existing decision records, the messages of commits that touched the code being described, or what the user says. Do not read through the whole history looking for reasons:
- `flow-example`, `boundary-example`, `invariant-example`: real names read from the code. If no invariant can be verified from the code yet, use a boundary example in its place and leave the invariant bullet without an example. In an empty repository leave all three bullets without examples, and in the template write `paths` as `- <a source directory of this project, ending in />`; the empty-repository note tells the later agent to fill them.
- `left-to-code`: lists that already have one source (a schema file, a fixture suite, a constants file).
- `test-location`: only if behaviour tests live in one recognisable place.
- `domain-record`, `domain-not-record`, `external-constraints`: only what a written source makes evident, such as a reference behaviour the project follows or deliberately departs from, or regulation it answers to. When nothing is evident, omit them. Do not invent domain rules.

Every index table starts with its header row only. Leave out the `overview.md` row that the architectures baseline shows: it is added in step 8, when that file is written, and in an empty repository later, with the file. Area sections of the decisions table appear with the first decision.

If symlinks are part of the chosen location, create them now ([agent-locations.md](agent-locations.md)).

## 6. Check what was generated

Do the four checks in "Checking the result" in [localization.md](localization.md). Fix what they find before going on.

## 7. Write the workflow section

Resolve `baseline/<source>/workflow-section.md` the same way and put it in the instruction file chosen in [agent-locations.md](agent-locations.md):

- Keep the two marker comments. Upgrade finds the section by them.
- Match the register of the instruction file: if its prose is in a polite or formal style, write the section in that style.
- Place it near the top, after the project's one-paragraph introduction or, when there is none, right after the title, because it governs how every task starts.
- Guidance in the file that contradicts the section was settled in the summary: apply what was agreed there.
- If the file does not exist, create it with this section alone.

## 8. Fill what can be filled

### Structure documents (when the repository has code)

1. Read enough of the code to see the whole: entry points, the main flow, the outside systems.
2. Write `architectures/references/overview.md` from the template: the main flow as a diagram, the components as a table, the invariants you verified in the code.
3. Propose further references as a table and let the user choose. Do not write them all.

   | Candidate | Why it passes the five-minute test | `paths` |
   |---|---|---|

   A candidate passes only if it is a flow across files, a boundary, or a silent invariant. A large repository may yield many; propose the five to eight that a newcomer would need first, and say that the rest are added as work touches them.
4. Write the approved ones. Add a row to the Reference table for each.

Hold to these while writing:
- State only what the code shows. An invariant is written only if you found the code that depends on it.
- A why note needs a reason from a written source (the same list as in step 5). Where the reason is unknown, leave the why note out. Do not guess. A why note whose reason comes from an existing decision record is written only after the user has answered the import proposal below, because that record may be imported, or its verdict may be exactly this why note.
- `paths` is narrow: the directories or files the document actually describes. `overview.md` is the exception, as the generated skill says: its `paths` are the top-level source directories of the components it names.
- `last-verified` is today (`date +%Y-%m-%d`).
- The example in `examples/architectures/` shows the level of detail to aim for.

### Decisions

Leave them empty. Say so, and say why: reasons cannot be read from code, and the first decisions will be proposed as work happens.

A commit message you came across that states a reason and a rejected alternative is a written record. Use it for a why note. If it looks like it meets the three conditions, mention it to the user as a candidate decision, with the commit, and record it only if they approve. Do not search the history for such commits.

If the repository has decision records, first write one line in the decisions skill's "Project adjustments" section, because the skill says that a decision missing from its table is not recorded: "Earlier decision records are in `<path>`. Until they have been reviewed, look there too when the table has no answer." Then propose importing, as a table:

| Record | Verdict | Why |
|---|---|---|

- Verdicts: import as a decision; belongs in a lighter place; replaced by these skills (a record about how records are kept); skip (superseded, or no longer true).
- A lighter-place verdict names the place and gives the exact text that would be written there, or says that the place already has it. Writing it needs the user's approval like an import.
- Judge each against the three conditions in the generated decisions skill.
- Import only what the user approves. An imported record becomes `yyyymmdd_<slug>.md` dated by the record's own decision date, rewritten into the template: the decision, the reasons, the rejected alternatives. Keep the record's own slug, shortened if it is long. Keep only what the record states: do not add alternatives or reasons it does not give. When an imported record superseded an earlier one that is not imported, there is no `Previous decision` section; the earlier option goes into the rejected alternatives with the reason the record gives. A consequence the record states as a constraint ("requires Python 3.11") goes into the decision; other consequences are left in the original. Alternatives that an earlier, superseded record rejected are carried over only if the imported record still rejects them. Link each imported decision from the why note of the structure document it explains, as the decisions skill's own procedure requires. The original files are left where they are unless the user asks to remove them.
- When the proposal has been answered and applied, replace the line in the adjustments section with: "Earlier records in `<path>` were reviewed on <date>. Those that are decisions are in the table; the rest are kept there for history and are not current decisions."

### Plans

Nothing to fill. The table starts empty.

### Check

When the files of this step are written, run the check from the repository's top level and fix every error:

```bash
sh <this skill's directory>/scripts/check.sh
```

If the errors are citations inside test fixtures or sample data that name decision files of their own, they are not errors of this repository. Run the check with `--exclude <path>` for that directory, and write one line in the decisions skill's "Project adjustments" section saying that the directory is left out of the check and of the link search, and why.

## 9. Close

Tell the user, in their language:

- What was created, as a short list of paths.
- That the freshness check of the structure documents works from git, so the documents need to be committed. Offer to commit; commit only if the user agrees, following the repository's commit conventions.
- For an empty repository: that the architectures skill carries a note to write the overview and refine the description once structure exists.
- What happens next without any action from them: structure documents are read before and updated after structural work; decision candidates are proposed at the end of work and recorded only on approval.
