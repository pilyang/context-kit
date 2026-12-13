# Examples

One document of each kind, to show what a finished one looks like. Use them as a reference for shape and density, not as text to copy.

They come from a real project: a macOS menu-bar app that provides system-wide Vim key bindings. They were translated from Korean and trimmed. Their links point at other documents of that project, which are not included here, so they do not resolve inside the package.

## architectures/reentrancy-and-safety.md

- Records what reading one file cannot show: a flow across the keyboard adapter, `ActionExecutor` and the event tap, and invariants that break silently, such as the marker that prevents an infinite loop (`arch.threshold`)
- Flows of three or more nodes are mermaid diagrams, lists along one attribute are tables, and prose appears only in why notes and invariants (`arch.writing`)
- Each why note gives the reason in one to three lines and links the decision document instead of repeating it (`arch.writing`)
- A reason that belongs to one spot in the code stays in that code comment and is only pointed to, as with the generation counter in `ExecutionAbortLatch` (`arch.threshold`, `dec.lighter-place`)
- `paths` lists only the files the document describes, so unrelated commits do not trigger a freshness check (`arch.paths`)

## decisions/20260902_count-policy-expressibility.md

- Passes all three conditions: the reasons cannot be read from the code, and a reader who finds `3D` invalid would take it for a bug and "fix" it (`dec.criteria`)
- The reasons are the context the repository does not hold: why doing nothing beats a silent wrong edit, why edits must be one unit for undo (`dec.criteria`)
- The rejected alternatives are a table, one line each, including the option first implemented and then dropped (`dec.writing`, `dec.change`)
- Holds only the decision, reasons and rejected alternatives; no story of the review, no code paths, no pull request numbers, under 40 lines (`dec.procedure`)
- The decision itself is a table, because it is a list of situations along one attribute (`dec.writing`)

## plans/m5-ax-adapter.md

- "Done" is one line of result per step, with no dates, pull request numbers or account of how it went (`plan.update`)
- "Remaining" is at session or milestone level, with the next step on top, so a new session knows where to start (`plan.record`, `plan.resume`)
- "Context in progress" holds only what the next session needs: design inputs for the next step, where open questions are recorded, what to observe (`plan.move-out`)
- Decisions still to be made go to the decisions procedure, and decisions already made appear only as links, so nothing lasting is lost when the plan is deleted (`plan.move-out`)
