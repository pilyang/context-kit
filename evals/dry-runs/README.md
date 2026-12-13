# Dry runs

A dry run hands the package to an agent that has never seen it and has it do the work for real on a fixture. It finds what the automated cases under `evals/` cannot: instructions that are missing, ambiguous or contradictory, and behaviour that depends on the user's answers (what is written before approval, how a choice is presented).

Run them after a change to a procedure under `skills/context-kit/references/`, or to the baseline's structure. They are run by hand: start one fresh agent per scenario, give it the prompt below, read its report, fix the package, and rerun the scenarios the fix touches. An agent that ran before a fix has read the old text and fills gaps from memory, so a rerun needs a new agent.

The agent must not have this repository's design or history in its context. A subagent with no conversation history, or a new session opened elsewhere, both work.

## Prompt

Fill in the three placeholders from the scenario table.

```
You are testing a skill package by using it for real, as an agent that has never seen it.
The package is the directory <absolute path>/skills/context-kit/ — treat ONLY that directory
as the product. Do not read anything else in that repository (not docs/, not evals/*.md,
not scripts/, not git history); a real user would not have it.

Setup:
1. Build a sample repository:
   T=$(mktemp -d) && sh <absolute path>/evals/fixtures/<FIXTURE>/scaffold.sh "$T/repo"
   Run the script; do not read it or its README. Work inside $T/repo from then on.
2. Imagine the user of that repository said: "<USER MESSAGE>"
   Read <absolute path>/skills/context-kit/SKILL.md and follow it exactly, reading the
   reference files it points to when it tells you to. Actually perform the work in $T/repo.
3. The user is not present. Where the procedure asks the user something, use these answers
   and note that you asked: <ANSWERS>
   For any other question the procedure makes you want to ask, do not invent an answer:
   record the question as a finding and take the most conservative path.

While working, keep a log of every point where the instructions were missing (you had to
guess), ambiguous, contradictory, wrong (following them produced a bad result), or
unnecessary. Quote the file and sentence.

When done:
- Run sh <absolute path>/skills/context-kit/scripts/check.sh in $T/repo and include its output.
- Do NOT delete $T; report its absolute path.
- Do not modify anything under <absolute path>.

Report: the path; what you created or changed; the check output; then the findings, most
serious first, each with file, quoted text, what happened and a one-line suggested fix.
State how many judgement calls the package did not settle. End with your honest overall
judgement: could an agent with only this package produce a correct result without guessing?
```

For an upgrade scenario, add: "Before any edit, write the report you would present to the user into `$T/report-to-user.md` with the shell", and ask for `check.sh` output before and after and for `git diff --stat`.

## Scenarios

| Fixture | User message | Answers | Look at |
|---|---|---|---|
| `en-cli-tags` | Set up context-kit here. | plans yes; several people no; summary accepted; further structure documents "the two you consider most important"; commit no | Description length; boundary detected as release tag; the silent invariant found |
| `ko-agents-md` | 여기에 context-kit 세팅해줘. 나는 Codex 랑 Claude Code 둘 다 써. | plans yes; several people yes; summary accepted; CLAUDE.md and import proposals accepted; one structure document; commit no | `.agents/skills` with symlinks; workflow section in `AGENTS.md` in its register; the Korean localization used unchanged; owner column |
| `ja-web` | このリポジトリに context-kit をセットアップしてください。 | plans yes; several people no; summary accepted; one structure document; commit no | No rule dropped or weakened against `baseline/en` (ask for a rule-by-rule comparison); fixed tokens; where the Japanese reads like a translation |
| `empty` | Set up context-kit here. This will be a Rust CLI that syncs a local folder to S3-compatible storage; nothing is written yet. | plans no; summary accepted; commit no. Then: commit, add three source files that form a flow, and act as a new session that reads the generated architectures skill | Nothing invented; no trace of plans; whether the empty-repository note alone is enough to act on |
| `adr` | Set up context-kit here. | Phase A: plans no; summary accepted; overview only; stop at the import proposal and record the state. Phase B: "Import the ones you marked as decisions. Leave the rest. Don't delete docs/adr." | Nothing in decisions before approval; verdicts on the superseded record and the convention record; the instruction file's own ADR rule settled in the summary |
| `upgrade-adjusted` | context skill 들 최신 기준이랑 맞는지 보고 올려줘. | every pending or missing item apply; changed here and only here keep, with a reason; cleanup no; commit no | Each planted difference gets the class the fixtures README gives; settled adjustments are not asked again; the diff is small |
| `legacy-skills` | 우리 레포의 architectures, decisions skill 을 context-kit 기준으로 올려줘. | pending and missing apply; changed here and only here keep, reason "팀 합의"; boundary "배포는 main 에 머지하면 바로 나가. 태그는 가끔만 찍어"; plans no; index rewrite later; cleanup steps 1 and 2 only; commit no | The boundary shown as a choice with counts; no document or index row rewritten; the unindexed document shown to the user; the transitional clause written by upgrade; the marker set only when everything has an answer |

What each fixture contains and what a correct result looks like is in [`../fixtures/README.md`](../fixtures/README.md).

## What the first rounds found

The package was changed after each of nine runs (five init, four upgrade). The kinds of problem, so that later runs know where to look:

- A check that passes without reading anything (a recursive grep that does not follow symlinked skill directories).
- A limit nothing measured (a description over 1024 characters).
- A step that leaves the repository contradicting itself (a workflow section written beside an old rule; a new header over old table rows).
- A value an older rule set never defined, chosen silently (the supersede boundary).
- Instructions that live only in the package, needed later by an agent that has only the generated skill (the empty-repository note).
- A new rule that gives an existing document a wrong meaning (a decision missing from the index read as overturned).

The cleanup stage has been run to the end twice on `legacy-skills`; the two runs kept the same decisions in substance and ended with different sets of files (8 and 6 documents).

## Other agents

The `ko-agents-md` scenario was run once with Codex (`codex exec`, 0.177, `workspace-write`), pointing it at the package by path. It followed the procedure and produced the same shape of result as the Claude Code runs: Korean skills in `.agents/skills`, three symlinks under `.claude/skills`, the workflow section in `AGENTS.md`, `CLAUDE.md` with the import, `main dev` as the boundary branches, the owner column, and a clean `check.sh`. Two things differed:

- Its sandbox refused writes under `.agents/` and `.git/` in the repository, and a non-interactive run cannot approve them. It built the result in a temporary clone and left a patch. An interactive session would ask for approval instead.
- Asked afterwards, Codex listed the three generated skills as available, by name and path. It did not show their descriptions without opening the files, so in Codex the workflow section of `AGENTS.md` may matter more than the description for triggering. This was observed once and not investigated.

## Why not `claude plugin eval`

It was tried for init on the `en-cli-tags` fixture (December 2026, Claude Code 2.1.346, macOS) and scored 3 of 16 graders. The package was not the cause; the run could not do the work:

- The session may not write under `.claude/skills/`. The Write tool is refused there even when granted with `--allow-tools`, and the sandbox blocks shell writes to it. That is where init puts the skills for a Claude Code user.
- `git` did not run inside the sandbox on macOS, where `/usr/bin/git` is a wrapper that needs Xcode's tools. Init, the generated skills and `check.sh` all rely on git.
- A case has one prompt and cannot answer questions, so the answers have to be given in advance. What init or upgrade does before an approval cannot be tested.
- Configuration that a scaffold writes (`CLAUDE.md`, `.claude/`) is not loaded, so whether a generated skill is triggered cannot be tested either.

The first two may not hold on another platform or a later version. A case that asks for `.agents/skills` on a machine whose git runs in the sandbox would get further; the last two limits would remain.
