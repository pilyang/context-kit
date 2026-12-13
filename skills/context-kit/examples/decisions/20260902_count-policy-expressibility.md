# A count is handled by whether the output can express its Vim meaning

- **Decided**: 2026-09-02

## Decision

| Situation | Handling | Examples |
|---|---|---|
| Expressible as one edit unit | Carried as the action's count value (two counts multiply) | `3x`, `2d3w`=6, `dj`, `3p`, `3s`, `3S` |
| A discrete repetition of the same non-destructive action | The action is output repeatedly | `3w`, Visual `3w`, `3u`, `3 Ctrl-r`, `3 Ctrl-d` |
| Not expressible, and safe to ignore | The count is dropped and the action runs once | `3i`, `3v`, `3gg`, `3o` |
| A destructive edit that cannot be expressed | invalid: the pending command and the key are discarded together | `d3G`, `3dgg`, `d2i(`, `3diw`, `3D`, `3C` |

- `3Y` is invalid too. The buffer does not change, but copying only to the end of the line would overwrite the clipboard with something other than what was meant
- `3G` accepts repeated output. It differs from Vim's meaning (line 3), but repeating a move to the end of the document is idempotent
- In Visual, `3d` drops the count and runs. The operand is the selection already made, so the count cannot change the result
- Charwise Visual `S` is output as `[.switchSelectionWise(linewise: true), .edit(.change, .selection)]`. Same principle: mapping it to `c`, which deletes only the selection, would be a misreading
- When a means of expression appears, such as `lineTarget(Int)` or a count on text objects, the matching invalid case is lifted

## Reasons

- The criterion is expressibility, not the shape of the key. `3D` (to the end of the line plus the next two lines) is not in the output vocabulary; `3s` (= `c3l`) is
- Edits are hard to undo. Doing nothing is safer than silently deleting a range different from Vim's
- An edit must be carried as one unit so that the adapter runs it at once and the app's undo can group it as one step
- No adapter can skip N units of a motion at once, so motions end up repeated anyway. The loop is kept in one place, the engine

## Rejected alternatives

| Alternative | Why rejected |
|---|---|
| Add a count slot to `.move` | Every path that consumes motions changes signature, and execution is still a repetition |
| Drop an inexpressible count and run the edit (`d2i(` as one level) | It deletes a range other than the one meant |
| Read `d3G` as three repetitions | "Delete three lines" is not "delete to line 3" |
| `3o` as three `openLine` | Three empty lines are not Vim's meaning, which repeats the typed text |
| Ignore the count of `3p` and `3u` | It throws away a meaning that can be expressed. Ignoring is only for what cannot be |
| Make `3s` and `3S` invalid to match `D`, `C` and `Y` | Dropping an expressible count misapplies the criterion |
| Make a Visual count with an operator invalid (the first implementation) | Where a misreading is impossible, the selection stays and nothing happens |
