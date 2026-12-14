# Why each rule exists

One entry per rule group, keyed by the IDs in `baseline/en/`. Read this when a user asks why a rule is there, when an upgrade proposes a change, and before weakening a rule in a project.

The rules came out of four generations of use in real repositories. Where an entry cites numbers, they are what was measured there.

## Shared by all three skills

### `*.purpose` — record little, keep it current
Every document an agent reads is taken as true. A stale structure document or a plan that lags the work produces confident work on a wrong premise, which is worse than having no document. The cost of keeping a document current grows with every document, so the rule set is built to keep the count low rather than to make recording easy.

### `*.adjustments` — a section for the project's own changes
The generated skills belong to the repository, and a repository will change them. Without a fixed place for those changes, an upgrade cannot tell a deliberate change from an outdated rule and has to ask about every difference every time. Writing the change and its reason in one section makes it survive upgrades and explains it to the next person.

### `*.table` and `SKILL.md` holding only rules and an index
The whole `SKILL.md` is read each time the skill is used; the references are read selectively. Anything that grows with the project therefore goes in `references/`, and the index stays one line per document. In one repository the index rows had grown to a few hundred characters each, with status and history in them, and the file became too large to read in one piece.

The decisions table is split into sections by area, each a `###` heading with its own table, so that a reader opens one area and two branches that add rows to different areas do not touch the same lines.

## architectures

### `arch.threshold` — the five-minute test
Structure documents were first written for everything, and most of them restated what one file already showed. Those are the documents that go stale first, because nothing forces an update when a function changes. The test keeps only what cannot be seen from one place: flows across files, boundaries, and invariants that break silently.

### `arch.overview`
An agent that knows nothing about the project needs one document to start from. A fixed name means the instruction file and other skills can point at it without knowing the project.

### `arch.writing`
- Diagrams and tables, with prose only for reasons: prose descriptions of a flow are long, and readers cannot tell which sentence is the contract.
- 200 lines as a signal: every document that passed it had picked up content that belongs to the code. The number is a prompt to check, not a hard limit.
- One reference per unit of reading: a file that holds several independently read topics is loaded whole for each of them.
- Current state only: a document that says "previously X" leaves the reader unsure which is current. Git keeps the history.
- Why notes are deleted with their structure: an orphaned reason reads as a live constraint.
- Why note plus link, not the decision body: two copies of a reason drift apart.

### `arch.reading` — freshness from git
An earlier form stored a verified commit hash in the document. It went wrong whenever someone forgot to update it, and it could not be trusted after a rebase. Deriving the base from the document's own last commit needs no bookkeeping: if code under `paths` changed after the document last changed, the document needs a look. `last-verified` exists so that a look that finds nothing wrong still moves the base forward.

A document that is not committed yet has no base commit, and the command prints nothing for it, exactly as for a current document. Without the rule that names this case, a new document reads as verified.

Step 4 (an invariant that cannot be followed is a structural change) is there because agents otherwise work around a documented contract quietly.

### `arch.updating` — same turn, with or without a decision
In the first generation the structure document was updated only as the second half of recording a decision. Structural changes that involved no decision left the documents stale, and that was most changes.

### `arch.commit`
In the same pull request as the code, the freshness check has nothing to report afterwards and the disagreement between code and document is visible in one diff. The same holds when the implementation runs in a separate worker. Who writes the update is one question and when it is merged is another: a worker may not own the shared documents, and the coordinating session can then write the update, but on that branch before the merge. An update made after the merge costs a second, document-only commit on the main branch, a follow-up pull request where the branch is protected, a review that never shows the structural change, and a gap in which other sessions read a stale document. What remains is that two branches editing the same document conflict; in a structure document that conflict says both changed the same structure, which someone has to look at anyway.

### `arch.paths`
A document with `paths` covering the whole source tree is flagged by every commit. People then stop running the check.

The overview is the exception because it describes the whole: no narrow path set fits it, and one that is too narrow never fires. Its `paths` are the top-level source directories of the components it names, and what is checked there is narrower in turn: only whether a component or the overall flow changed.

### `arch.explicit`
A whole-project staleness report is expensive and rarely needed; making it an explicit request keeps it out of ordinary work. Updates in that mode wait for confirmation because a report over every document can be wrong about several of them at once.

## decisions

### `dec.criteria` — all three conditions
The first generation recorded every technical decision. One repository reached 229 indexed records in five months; under a later rule set that required only one of three conditions, another repository reached several hundred rows within weeks. In both, most records were definitions of how a feature behaves, which the tests already pinned. Requiring all three leaves the records that actually prevent a revert. When the first repository re-judged its 229 records against these conditions, 32 remained and the rest moved to tests, comments and why notes.

### `dec.lighter-place`
A reason kept next to what it explains is read at the moment it matters and is deleted with the code. A decision document is read only if someone thinks to look. So the document is the last resort, used when the reason needs space to explain rejected alternatives or has nothing to sit beside.

### `dec.record-list`
The lists turn the three conditions into quick calls. "Tuning values" and "observed phenomena" are named because they were the largest groups of records that should not have been written.

"Rules for maintaining documents and skills" is on the do-not-record list because such records were written, and they duplicated what the skill files themselves said.

### `dec.procedure`
- Propose, then approval: an agent that records on its own records too much, because at the end of a task everything it did feels like a decision.
- "Usually zero per pull request": gives the agent a base rate to check itself against.
- Dated file names: the date orders files and index rows, and it tells a reader at a glance how old a decision is. Undated names were tried with rewrite-in-place and lost that.
- 40 lines: the documents that ran long (several times the limit in one repository) carried the story of the review. Long documents bring stale detail into context when read. It is a signal to check for narrative, not a hard limit; consolidated topic documents sit close to it.
- File-name order in the table: appending at the end made every branch that recorded a decision conflict with every other.

### `dec.change`, `dec.boundary` — rewrite before it is in effect, supersede after
Two earlier rules both failed. "Every document is immutable" kept each false start of a design as a file and a row. "Always rewrite in place" lost the record of decisions that had shipped and that users or other developers had lived with. The boundary separates them: a decision nobody outside the work has relied on has no history worth keeping.

Which event marks "in effect" differs by project. A released application uses release tags. A service with continuous deployment uses the merge into the branch others work from. A project with no tags yet judges everything as not yet in effect, which is the right behaviour before a first release.

### `dec.supersede` — whole topic, no partial supersede
With partial supersedes, the valid decision on a topic is spread over several files, each with a note about which part still holds. One repository had a couple of hundred such markers. The reader has to open them all. A new document that carries the whole current decision makes the table row the single place to look.

The marking on the old document and the removal of its row happen in the same change. Done apart, the table shows two rows for one topic, or a document that is neither in the table nor marked, which the rules read as overturned.

The exception for an old file that holds several independent decisions exists for imported or older documents; new documents are one decision each.

### `dec.links` — search the whole repository
Source comments cite decision files by name. In one repository more than half of the citations were in source and test files, not in the skill directories. A search limited to the documentation leaves those dangling.

### `dec.lookup` — say there is none
An agent asked "why" will produce a plausible reason from the code. That invented reason is then treated as recorded. The table is defined as the complete list of valid decisions so that absence is an answer.

### `dec.writing`, `dec.size-signal`
A row of about 60 characters keeps the table scannable and keeps reasons from leaking into it. The row-count signal is not a limit, because the right number depends on the age and kind of project; it is the point at which a person should look at whether the criteria are still being applied.

## plans

### `plan.record`
The active limit exists because plans that are not being worked on go stale without anyone noticing. Three suits one person; a team raises it or counts per owner. Dates are left out of file names and bodies because a date in a living document is wrong the day after it is written.

Handover level, not session todos: a per-function checklist is useless to the next session and buries what it needs.

### `plan.resume`
The git check catches the common case where work continued and the plan was not updated. Without it the next session redoes merged work.

### `plan.update`, `plan.move-out`
One plan grew to 100 KB of per-session history, pull request numbers and hashes, and was last updated before the remaining work stalled. Nothing in it could be found. Everything git already knows is excluded, and "Done" is one line per step.

Lasting content moves out as soon as it is learned because the plan will be deleted. Decisions and constraints that were written only in a plan have been lost that way. The 20-line signal on "Context in progress" is the prompt to move things.

The places include a document the project already keeps for a kind of fact (research notes, an operations guide, API documentation). Some lasting content is neither tied to one spot in the code, nor structure, nor a decision, and the instruction file is read in every session, so it should not take what is only sometimes needed.

No links into plans: every such link breaks when the plan is deleted.

### `plan.commit`
The same reasoning as `arch.commit`.

### `plan.close`
No archive: an archive of finished plans is read by search and treated as current. Git keeps them for the rare case they are needed.

## Workflow section in the instruction file
A skill is loaded when its description matches the task. The moments that matter most (about to change something decided, about to start structural work) often do not look like a request for those skills. A short section in the instruction file, which is always loaded, covers those moments. It is kept to a few lines because that file is loaded into every session.
