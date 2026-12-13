---
last-verified: 2026-12-13
paths:
  - VimAction/ActionExecutor.swift
  - VimAction/KillSwitchTap.swift
  - VimAction/ExecutionAbortLatch.swift
  - VimAction/TapPortBox.swift
---

# Reentrancy and safety

Where this sits in the system: [system-overview.md](system-overview.md). How synthetic sequences are built: [keyboard-adapter.md](keyboard-adapter.md). How AX failures are classified: [ax-adapter.md](ax-adapter.md).

## Flow

```mermaid
sequenceDiagram
    participant KBD as Keyboard adapter
    participant EX as ActionExecutor
    participant TAP as CGEventTap

    KBD->>EX: CGEvent sequence
    EX->>EX: stamp the userData marker
    EX->>TAP: CGEvent.post(.cgSessionEventTap)
    TAP->>TAP: marker found → pass through without reinterpreting
    Note over TAP: without the marker, an infinite loop
```

### Kill switch

```mermaid
flowchart LR
    K["Ctrl-Opt-Cmd-Esc keyDown"] --> CB["KillSwitchTap callback<br/>(dedicated thread)"]
    CB -->|shouldSwallow| T["triggerKillSwitch"]
    T --> A["executionAbort.invalidate()<br/>(before dedupe, unconditional)"]
    A --> L["kill-request latch test-and-set<br/>(returns if already set)"]
    L --> D["① main tap port tapEnable(false)"]
    D --> H["② main.async → isInterceptionEnabled = false"]
    H --> P["③ persistInterceptionEnabled(false)"]
```

- Installed as an active `.headInsertEventTap` on `kCGHIDEventTap`; if creation fails, it falls back once to `.cgSessionEventTap`
- Its run-loop source sits on its own `CFRunLoop` on a dedicated `Thread`, so it is delivered even while main is stalled
- In the session fallback the tap inserted last receives first, so the `EventTapController.onTapInstalled` hook installs the kill tap after every (re)install of the main tap
- Firing is one-way off; the only way back is the menu bar toggle. The didSet behind ② handles engine reset, watchdog stop and the glyph; there is no kill-only off path
- Only ③ is called directly by the kill path, through the same function the didSet uses, because ② never lands while main is stalled
- ③ being last is the contract: it is an XPC call to `cfprefsd` and the only step that can block
- The kill-request latch is set just before ① and cleared only when the toggle is turned back on. Callback re-enable and watchdog ticks are gated by it
- The combo is keycode 53 plus an exact match of five intended modifiers; state bits are ignored. A partial combo leaks to the system (accepted)
- There is one predicate, `shouldSwallow` (not marked, and the combo). Every swallowed combo, auto-repeat included, goes to the trigger; the latch test-and-set makes it fire once
- The kill tap has no watchdog of its own. If either of its two activation checks (`tapIsEnabled`) fails, it is demoted to a `fault` log and `Installation.failed`
- A read-only "Kill Switch" row in Settings shows where it is installed (HID / session fallback / activation failed / not installed). There is no UI to change the combo

> **why:** The most dangerous failure of this feature is a safety mechanism that is silently absent, so the installation point is shown in the UI. Trigger semantics: [20260801_kill-switch-trigger-semantics.md](../../decisions/references/20260801_kill-switch-trigger-semantics.md). Installation, thread and checks: [20260726_kill-switch-tap-installation-lifecycle.md](../../decisions/references/20260726_kill-switch-tap-installation-lifecycle.md)

### Execution abort latch

```mermaid
flowchart LR
    U["new user input<br/>handleKeyDown"] -->|invalidate| L["ExecutionAbortLatch<br/>(generation counter)"]
    O["master toggle off<br/>start of didSet"] -->|invalidate| L
    K["kill switch<br/>start of triggerKillSwitch"] -->|invalidate| L
    S["sink: beginRun() at dispatch<br/>(tap callback thread)"] -->|takes a generation| L
    A["adapter chunk loop<br/>(post queue)"] -.->|"isCurrent(run)"| L
```

- Invalidation only raises the generation and there is no release API. A new run pushes out the previous one, so a run stuck by a missed release cannot exist
- The controller owns the latch and injects it into the post sink factory
- `beginRun()` must be called off the post queue, on the tap callback thread. On the queue, the generation would rise only after the running burst had finished
- The adapter posts in chunks of 8 keystrokes (16 events) and defers `CGEvent` creation per chunk. The first chunk goes out at once; later chunks are 2ms apart. Both values were tuned by dogfooding
- The abort is rechecked after each chunk's pacing, right before posting. Checked before the pacing, an invalidation during the sleep would be missed and the order would invert by one chunk
- What remains is only the in-flight tail already being posted at the moment of invalidation, at most one stroke (accepted)

> **why:** The delay is what makes aborting possible. `CGEvent.post` only queues delivery and returns at once, so without spacing nothing is left to cut. Why a generation counter and not a Bool latch or `DispatchWorkItem.cancel()` is in the `ExecutionAbortLatch` comment.

## Components

### Output channels

| Primitive | Single channel | Marker |
|---|---|---|
| Posting a synthetic `CGEvent` | `ActionExecutor` | Stamped with `setIntegerValueField(.eventSourceUserData, …)` before posting. Only this channel stamps it |
| Writing an AX attribute | `AXWriter` (element from `AXRead.focusedElement`; the 50ms constant applies to writes too) | None: AX writes do not come back through the tap |
| `NSPasteboard` | `PasteWiseResolver` / `Clipboard` seam | None |

- The rule is the same for every channel: a bypass path cannot be audited. Failure reports converge at the adapters, not at the channels

### Safety mechanisms

The eight below are in dependency order, and all of them stay. Permission is checked on every launch with `AXIsProcessTrustedWithOptions`; without it the event tap is not installed.

| # | Mechanism | What it does |
|---|---|---|
| 1 | Kill switch | A fixed combo on a separate tap turns interception off, even while main is stalled (see Flow) |
| 2 | Failure-burst auto-off | Execution failures all go to `EventTapController.reportExecutionFailure`; `FailureBurstCounter` trips at 5 or more in a sliding window (default 1 second) and sets `isInterceptionEnabled = false` |
| 3 | AX placement and timeout | No AX call on the callback or main thread; one 50ms timeout on every path ([20260802_ax-reads-off-main-50ms-timeout.md](../../decisions/references/20260802_ax-reads-off-main-50ms-timeout.md)) |
| 4 | SIGTERM cleanup | Taps are removed before exit. The main tap and the kill tap each remove only their own, through their own `willTerminate` observer |
| 5 | Secure input awareness | The watchdog re-enables first and checks `IsSecureEventInputEnabled()` only after that fails ([20260726_secure-input-delivery-only-revive-first.md](../../decisions/references/20260726_secure-input-delivery-only-revive-first.md)) |
| 6 | Tap watchdog | A background timer polls `CGEventTapIsEnabled()` every 2 seconds and re-enables a tap left dead after a stop or a long stall. It holds off while a stall is still in progress |
| 7 | Execution abort latch | New input, master toggle off and the kill switch cut off the rest of a running burst (see Flow) |
| 8 | Master interception toggle | `isInterceptionEnabled` in the menu bar. Off releases the stream with `tapEnable(false)` and keeps the port |

> **why:** A buggy global key tap can lock the user out of the keyboard entirely, so the safety mechanisms are not negotiable. Detection inside the main tap would die with the bug, so the kill switch is a separate tap. A burst can be a destructive run ending in `Cmd-X`, so the abort latch (7) ranks with the kill switch.

> **why:** Counts expand into repeated actions, so a failure is reported at most once per causing key input; per action, one root cause would be counted as often as the number the user typed. An unimplemented action is a skip with a DEBUG log, not a failure, or normal fast typing would trip auto-off.

> **why:** A tap revived during a stall holds keys without processing them, so the watchdog (6) waits for the stall to end. Secure Event Input suppresses only delivery, not tap enabling (measured), which is why re-enabling comes before the check in (5).

## Invariants and constraints

- The synchronous part of the tap callback is limited to translation, a pure engine step and cached context reads. The OS tap timeout does not depend on the callback thread, so this invariant, not thread placement, keeps the tap alive ([20260725_tap-main-runloop-and-callback-light.md](../../decisions/references/20260725_tap-main-runloop-and-callback-light.md))
- Every event post goes through `ActionExecutor`. With a bypass path the marker invariant cannot be audited
- No synthetic event exists without the marker. Without it the tap reinterprets its own output in an infinite loop. The marker check is the first test in `handleKeyDown`, before any state guard
- A synthetic `CGEvent` is created in the context that calls `post` (the serial queue), because `CGEvent` is not `Sendable`. If a workaround such as `nonisolated(unsafe)` seems necessary, revisit this contract first
- `ActionExecutor` and `SyntheticEventMarker` are thread-free types (`nonisolated` at type level; `ActionExecutor` is declared `Sendable`). The post closure contract is `@Sendable (CGEvent) -> Void`
- The safety tap does not share a lifecycle with the main tap. It stays alive whatever the main tap's off, failed or reinstall state, and is removed only when the app exits
- The kill tap callback does not assume main isolation. State shared with main (the tap port, the kill-request latch) goes through a lock (`TapPortBox`, `OSAllocatedUnfairLock`)
- While the kill-request latch is set, nothing revives the tap: callback re-enable and watchdog ticks are both gated
- Invalidating the abort latch comes after the marker guard. Placed before it, our own synthetic events would cut off their own burst, a silent failure that always dies after the first chunk
- The abort applies to every kind of decision: passthrough, swallow and replace all discard the remainder. Passthrough typing during a burst was observed corrupting the document through order inversion

Chunk boundaries fall only between atomic groups:

| Group | Covers | If split |
|---|---|---|
| 1 | The whole sequence of one action | A destructive run that makes a selection but never sends `Cmd-X` |
| 2 | `.edit(_, .selection)` and the `clearSelection` that follows it (judged when the action starts) | A live selection carries into Normal |
| 3 | The prefix and the first `Cmd-V` of `.paste` | The caret moves and nothing is pasted |
| 4 | In a hybrid, the AX prefix write (with its read-back check) and the first post group | The selection written through AX stays on screen |

- Only `.paste` is split inside an action. It is the only action whose count multiplies, so the mapper (`pasteStrokeGroups`) emits its groups; for other actions the adapter wraps the flat `[KeyStroke]?` in one group

> **why:** On an escape combo in Visual, the engine passes through and enters Insert without `clearSelection`, and the leftover selection is accepted ([20260723_visual-output-contract.md](../../decisions/references/20260723_visual-output-contract.md), [20260813_normal-cancel-escape-modifier-policy.md](../../decisions/references/20260813_normal-cancel-escape-modifier-policy.md)). A live selection can therefore reach Normal, where `x` (`Shift-→, Cmd-X`) would cut all of it. Group 2 exists for this.
