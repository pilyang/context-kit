# M5 — AX adapter and auto strategy

## Goal

Per-element overrides (`per_element`) remove the limits of the app-level `strategy` (dissimilar elements inside a browser, apps where only part of the vocabulary is unfit for AX), the items carried over from auto and the dogfooding are settled, and M5 is closed.

## Done

- [x] Read foundation — `AXRead` (50ms timeout, sole owner of the focused element), `FocusedTextReader` and `FocusedTextSnapshot` (lazy memo per action), `DispatchContext.processID`
- [x] Edit and motion accuracy — sequences reassembled from reads (five boundary-saturation edge cases, `iw`, `cw`→`ce`)
- [x] Keyboard Visual anchor state — `VisualAnchorTracker` with accurate re-anchoring, self-check and a stateless fallback
- [x] Paste-wise edit memory, viewport-based scroll line count (`ViewportReader`), reverse-lookup substitution of command keys on non-QWERTY layouts
- [x] AX write foundation — `AXWriter` as the single channel, failure classification and reporting (`AXWriteOutcome`, `AXWriteEffects`), `FocusedTextOffsets` caret motions, `strategy` parsing
- [x] Edits, `o`/`O` and `p`/`P` as hybrids (AX position write, command delegation, read-back check); AX Visual session path pinned
- [x] auto strategy — `AXTrustProber` (deny list, browser class, element, geometry, read/settable), runtime demotion, observation and menu bar, force-text substitution, guard before Visual delegation, auto as the default strategy

## Remaining

- [ ] `per_element` design — settle the schema and per-element verdicts for browsers, and record them through the decisions procedure
- [ ] `per_element` implementation — additive schema extension, per-element verdicts for browsers (AX back for the URL bar), re-review of resolver cache sufficiency
- [ ] value-slice fallback (Slack, Heynote) — a separate session, including review
- [ ] Close dogfooding — read the observation points and settle the two open questions

## Context in progress

- No work branch or worktree. `per_element` is still only caught by the unknown-key warn-and-ignore in `AppProfileParser` (pinned by `AppProfileParserTests`)
- Design input 1: the first case that hits the limit of app-level `strategy` is Notion. AX accuracy for edits and motions works, but AX Visual does not fit, so for now the whole app is on the deny list (keyboard)
- Design input 2: elements inside one browser pid differ. In Arc the probe signals split by focused element (URL bar, web contenteditable, web textarea); today the whole browser class is untrusted, so the URL bar loses AX too
- Design input 3: `AXWebArea` exposes `AXURL` (measured). Per-element verdicts cannot be expressed in a pid cache, so a per-element cache is needed
- The scheduled re-review of cache sufficiency is noted in the resolver section of [focus-and-dispatch-reads.md](../../architectures/references/focus-and-dispatch-reads.md)
- value-slice: why Slack and Heynote fail (windows that include the end of the document are rejected) is in the verdict layers of [auto-strategy-probe.md](../../architectures/references/auto-strategy-probe.md)
- The fallback must first settle, through the decisions procedure, where it stands against the invariant "no reads proportional to document size"
- Observation points (`.notice`, retrieved with `log show`): normal apps failing on geometry (if any, revisit the 4pt threshold), non-browser apps failing on browser class (https handler utilities; record only), how often the guard and the read-back check disagree, Claude Desktop staying trusted
- force-text has no real profile yet. Pick a sample app (one that misreports its role) and try `keyboard_family: force_text` on it
- The two open questions (reviving keyboard accuracy in Slack's woken state, AX-pinned Visual combined with demotion) are in the open questions of [strategy-dispatch.md](../../architectures/references/strategy-dispatch.md)
- The kill switch re-enable fault is outside this plan; it is tracked as a separate issue

## Related links

- architectures: [strategy-dispatch.md](../../architectures/references/strategy-dispatch.md), [auto-strategy-probe.md](../../architectures/references/auto-strategy-probe.md), [ax-adapter.md](../../architectures/references/ax-adapter.md), [focus-and-dispatch-reads.md](../../architectures/references/focus-and-dispatch-reads.md), [profiles-and-config.md](../../architectures/references/profiles-and-config.md)
- decisions: [20260818_auto-probe-layer1-deny-list-and-browser-class.md](../../decisions/references/20260818_auto-probe-layer1-deny-list-and-browser-class.md), [20260814_probe-electron-tree-wake.md](../../decisions/references/20260814_probe-electron-tree-wake.md), [20260802_ax-reads-off-main-50ms-timeout.md](../../decisions/references/20260802_ax-reads-off-main-50ms-timeout.md), [20260810_ax-visual-session-path-pinned-no-stateless-fallback.md](../../decisions/references/20260810_ax-visual-session-path-pinned-no-stateless-fallback.md), [20260802_profile-override-model-v1.md](../../decisions/references/20260802_profile-override-model-v1.md)
