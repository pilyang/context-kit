---
name: plans
description: >
  Handover documents for work in {{fill:project | the project's name and a few words on what it is}} that runs across
  several sessions — recorded, resumed and cleaned up.
  Use whenever: (1) a plan for work that will span sessions is settled —
  {{fill:record-phrases | two or three things this user actually says, quoted, in the user's language, such as "let's go with this plan"}},
  or a planning result is to be continued in a later session;
  (2) work is picked up again — {{fill:resume-phrases | three or four phrases, quoted, in the user's language, such as "where were we?" or "what's next?"}};
  (3) work stops midway — {{fill:stop-phrases | two phrases, quoted, in the user's language, such as "that's it for today"}};
  (4) BEFORE starting any work that is not trivial — check whether it belongs to a plan already in progress.
  How to make a plan is not covered here. The reasons behind decisions belong to the decisions skill, the current structure to the architectures skill.
metadata:
  context-kit-baseline: "{{adjust:baseline-version | from baseline/VERSION}}"
  context-kit-language: "{{adjust:language | language code, such as en or ko}}"
---

# Plans — handover documents for work in progress

<!-- id:plan.purpose -->
Purpose: the next session picks the work up without having to find out again how far it got and what comes next.

A stale plan is worse than none. It makes people redo finished work or work in a direction that was dropped. So most of the rules in this skill are about lifetime.

Division of roles:
- This skill: "what is being worked on and what remains" — short-term memory that is deleted when the work is done
- decisions skill: "why it was decided that way". A plan only links to it
- architectures skill: "what is the structure now"

## Recording — when a plan is settled

<!-- id:plan.record -->
<!-- variant:plan-owner=off -->
1. If {{adjust:active-plan-limit | default 3}} plans are already active, confirm with the user which existing plans to close (finished or dropped) before making a new one. Plans that are scheduled but not started count too
<!-- variant:plan-owner=on -->
1. If the owner already has {{adjust:active-plan-limit | default 3}} active plans, confirm with the user which of them to close (finished or dropped) before making a new one. Plans that are scheduled but not started count too
<!-- /variant -->
2. Copy `references/_template.md` to `references/<kebab-case-slug>.md`. No date in the file name or in the document. Git knows when it was created and updated
3. Write at handover level: the goal, what is done, what remains, what the next session must know. Do not write todos that only mean something inside one session, such as a checklist per function
4. Add a row to the table below

## Resuming — when work is picked up again

<!-- id:plan.resume -->
<!-- variant:plan-owner=off -->
1. Find the related plan in the table below and read only that document
<!-- variant:plan-owner=on -->
1. Find the related plan in the table below and read only that document. Look first at the rows owned by the current git user (`git config user.name`)
<!-- /variant -->
2. Check whether the plan has fallen behind the real progress. Look at the commits after the one that last changed the plan:
   ```bash
   git log --oneline $(git log -1 --format=%h -- <plan path>)..HEAD
   ```
   If there is output and it disagrees with the plan's "Remaining", fix the plan first or tell the user, then go on
3. Do not redo "Done". Take in the blocked points and cautions in "Context in progress" first, then start from the top of "Remaining"

## Updating — when work advances or stops

<!-- id:plan.update -->
- Move finished items to "Done" and bring "Remaining" and "Context in progress" to the current state
- "Done" is one line of result per step. No per-session story, no review process, no account of measurements
<!-- id:plan.commit -->
<!-- variant:doc-commit=same-commit -->
- The plan update goes in the code commit of that work. A commit that changes only the plan is made only when there is no code change, as when stopping ("that's it for today")
<!-- variant:doc-commit=after-merge -->
- The plan update goes in the code commit of that work. When the implementation is handed to a worker on its own branch or worktree, the coordinating session updates the plan and the structure documents in one commit after merging that work. A commit that changes only the plan is made only in that case and when there is no code change, as when stopping ("that's it for today")
<!-- /variant -->
- Do not write pull request numbers, the fact of a merge, commit hashes or a day-by-day account. Git and the hosting service know. Write in "Context in progress" only the temporary state git's log cannot show, such as a work branch or worktree not merged yet
<!-- id:plan.move-out -->
- Decisions made along the way do not pile up in the plan. Send them through the decisions skill's procedure (propose, then approval) and leave only the link. What falls short of the recording criteria goes to a code comment or a why note in architectures. A plan is a document that will be deleted, so a reason written here disappears with it
- "Context in progress" holds only what the next session needs to pick the work up. What will still be true after the plan ends (something the user settled, a constraint learned by measurement, a trap in the tests or tools) moves, in the turn it is learned, to the place that fits (a test, a code comment, architectures, decisions, {{fill:instruction-file | the agent instruction file of this repository}}) and is deleted from the plan. When this section passes 20 lines, that is a sign that things to move have piled up
- Do not link to a plan document from other documents (decisions, architectures, code comments). Plans are deleted, so the link breaks

## Finishing or dropping

<!-- id:plan.close -->
1. When nothing seems to remain, ask the user whether it is finished
2. Before deleting, move anything worth keeping that exists only in the plan to the place that fits (a test, a code comment, architectures, decisions, {{fill:instruction-file}})
3. Once confirmed, delete the plan document and remove its row from the table. There is no archive of finished plans. If needed, recover it from git

Dropping a plan because the direction was abandoned works the same way.

## Writing rules

<!-- id:plan.writing -->
<!-- if:non-english -->
- {{fill:language-rule | state the document language, and that technical terms, type and function names and code stay in their original form}}
<!-- /if -->
- One bullet is one line
- A row of the table changes only when a plan is added or deleted. Progress does not go in the row

## Project adjustments

<!-- id:plan.adjustments -->
When a rule in this file is changed, write here what changed and why. What is written here overrides the rules above.

<!-- variant:plan-owner=off -->
- When several people come to run plans at once, add an owner column to the table below, count the active limit per owner, and when resuming look first at the rows of the current git user. Note that change here
<!-- /variant -->
<!-- if:non-english -->
- Terms: {{fill:glossary | the words chosen in this language for "Done", "Remaining" and "Context in progress", so that later plans use the same ones}}
<!-- /if -->

## Active plan table

<!-- id:plan.table -->
<!-- variant:plan-owner=off -->
| Plan | Goal in one line |
|---|---|
<!-- variant:plan-owner=on -->
| Plan | Owner | Goal in one line |
|---|---|---|
<!-- /variant -->
