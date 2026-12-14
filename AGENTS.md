# context-kit

A skill that gives a repository its own project-context skills (architectures, decisions, plans) and keeps them up to date. The package is `skills/context-kit/`; the design is in `docs/design.md`.

<!-- context-kit:workflow:start -->
## Project skills (required workflow)

- To understand the structure or a flow, or before starting work that affects the structure, read the current structure with the **architectures skill** first. When that work finishes, update the structure documents in the same turn. Update them even when no decision is recorded.
- Before changing something already decided, or when the reason is in question, look at the table of the **decisions skill** first. Do not record decisions on your own: at the end of the work propose candidates, and record only what is approved. Not recording is the default.
- Not recorded in decisions: how init, upgrade and cleanup behave (the fixtures and dry-run scenarios under `evals/`), the reasons for baseline rules (`skills/context-kit/references/rationale.md` and `changelog.md`), conventions and rules that always hold (this file).
<!-- context-kit:workflow:end -->

## Conventions

- Everything in the package is written in English. `skills/context-kit/baseline/ko/` is the one exception.
- A change to `skills/context-kit/baseline/en/` is mirrored in every localization in the same commit, or that localization's `VERSION` stays behind. Run `sh scripts/check-localizations.sh` before committing.
- A change to a baseline rule raises `skills/context-kit/baseline/VERSION` (and each localization's `VERSION` that was mirrored) and gets an entry in `skills/context-kit/references/changelog.md`. Repositories already carry the marker `1`, and upgrade proposes a change as pending only when a changelog entry newer than the marker describes it. A change to a procedure, the rationale or a script changes no rule and raises nothing.
- Commit messages are lower-case English in the form `type(scope): summary`.
- After a change to a procedure under `skills/context-kit/references/`, run the dry-run scenarios it touches (`evals/dry-runs/README.md`).
