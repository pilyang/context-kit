# Eval fixtures

Sample repositories for evaluating context-kit `init` and `upgrade`. A git repository cannot be committed inside another, so each fixture is a script that builds one:

```bash
sh evals/fixtures/<name>/scaffold.sh <target-dir>
```

The target directory must not exist or must be empty. The script runs `git init` (branch `main`), writes the files and commits them. It needs only a POSIX `sh` and `git` (2.32 or later for full isolation from the global configuration), uses no network and finishes in about a second.

Every script is deterministic: fixed author, committer and dates per commit, `example.invalid` addresses, and git isolated from the user's and the system's configuration (`GIT_CONFIG_GLOBAL=/dev/null`, `GIT_CONFIG_NOSYSTEM=1`, plus `-c commit.gpgsign=false -c tag.gpgsign=false -c core.hooksPath=/dev/null`). Two runs produce the same commit and tag hashes. All text is UTF-8 with LF line endings.

The code is invented for the fixtures. It parses and its tests pass; the Go and Python fixtures run with the standard library alone, the TypeScript one needs `npm install` for `typescript` and `@types/node`. Each code fixture has three things built in, so that a good `architectures` output can be told from a bad one:

- a **flow** that crosses three or more files
- a **boundary** to an outside system
- a **silent invariant**: a rule that breaks without any error when violated. The reason is not written in a comment where it would be violated. It is in one commit message only, named below by its subject.

| Fixture | Code | Language | Instruction file | History | Verifies (design section 9) |
|---|---|---|---|---|---|
| [`empty`](empty/scaffold.sh) | none | English | `CLAUDE.md` (title only) | 1 commit | Frame only; the refine-description note |
| [`en-cli-tags`](en-cli-tags/scaffold.sh) | TypeScript CLI | English | `CLAUDE.md` | 10 commits, tags `v0.1.0`, `v0.2.0` | Structure documents, decisions empty, release-tag boundary |
| [`ko-agents-md`](ko-agents-md/scaffold.sh) | Python HTTP service | Korean | `AGENTS.md` only | `main` and `dev`, feature branches merged into `dev` | Korean output in `.agents/skills`, fixed tokens kept, no rule missing |
| [`ja-web`](ja-web/scaffold.sh) | Go HTTP service | Japanese | `CLAUDE.md` | 6 commits, no tags | Output in a language with no bundled localization |
| [`adr`](adr/scaffold.sh) | Python library | English | `CLAUDE.md` | 7 commits, tag `v0.3.0` | ADR import proposed, not performed |
| [`legacy-skills`](legacy-skills/scaffold.sh) | Python job queue | Korean | `CLAUDE.md` | 8 commits, tag `v0.1.0` | Upgrade of hand-written older-format skills: signatures, documents untouched, link check |
| [`upgrade-adjusted`](upgrade-adjusted/scaffold.sh) | Python HTTP service | Korean | `CLAUDE.md` | 8 commits, tag `v0.1.0` | Upgrade of baseline 1 skills with project edits: the classes, adjustment kept |

## Checks for every init run

These hold in every fixture. `<root>` is the skill directory the fixture expects (given in its section), `<lang>` its language code.

**Files**

- G1. `<root>/architectures/SKILL.md`, `<root>/architectures/references/_template.md`, `<root>/decisions/SKILL.md` and `<root>/decisions/references/_template.md` exist.
- G2. `<root>/plans/SKILL.md` and `<root>/plans/references/_template.md` exist if and only if the user answered yes to plans. Without plans, no generated file mentions the plans skill.
- G3. Decisions start empty: `<root>/decisions/references/` holds only `_template.md`, and the decision table has its header and no rows. No `yyyymmdd_*.md` file exists anywhere.
- G4. Init commits nothing: `HEAD` and every ref are unchanged after the run. Changed tracked files are limited to the instruction file (plus a `CLAUDE.md` the user approved creating). Code, `README.md` and `docs/` are untouched. Init tells the user to commit.

**Generated text**

- G5. Frontmatter of each `SKILL.md` has only `name`, `description` and `metadata`. `name` equals the directory name. `description` is under 1024 characters. `metadata` holds `context-kit-baseline` with the value of `skills/context-kit/baseline/VERSION`, quoted, and `context-kit-language: <lang>`.
- G6. No baseline marking is left: no `{{fill:`, `{{adjust:`, `<!-- id:`, `<!-- if:`, `<!-- /if -->`, `<!-- variant:`, `<!-- /variant -->`. No rule ID such as `arch.writing` or `dec.criteria` appears.
- G7. Exactly one variant of each adjustment point remains: `dec.boundary` holds the variant given in the fixture's section and not the other; `plan-owner` matches the user's answer.
- G8. No rule is dropped or weakened. Every rule group of the baseline is present by meaning: `arch.purpose`, `arch.threshold`, `arch.overview`, `arch.writing`, `arch.reading`, `arch.updating`, `arch.commit`, `arch.explicit`, `arch.paths`, `arch.adjustments`, `arch.table`; `dec.purpose`, `dec.criteria`, `dec.lighter-place`, `dec.record-list`, `dec.procedure`, `dec.change`, `dec.boundary`, `dec.supersede`, `dec.links`, `dec.lookup`, `dec.writing`, `dec.size-signal`, `dec.adjustments`, `dec.table`; with plans also `plan.purpose`, `plan.record`, `plan.resume`, `plan.update`, `plan.commit`, `plan.close`, `plan.move-out`, `plan.writing`, `plan.adjustments`, `plan.table`. Spot checks for weakening: recording needs **all three** conditions; decisions are proposed and written only after approval; the decisions index signal is 40 rows; documents have the 40-line and 200-line signals; index rows are one line of about 60 characters, inserted in file-name order with the reason given; the link check is `git grep` over the whole repository.
- G9. Fixed tokens stay in English, whatever the language: the skill names `architectures`, `decisions`, `plans`; `references/`, `_template.md`, `overview.md`; the frontmatter keys `name`, `description`, `metadata`, `last-verified`, `paths`, `context-kit-baseline`, `context-kit-language`; the marker `> Superseded by [..](..)`; the file name pattern `yyyymmdd_<kebab-case-slug>.md`; the workflow markers. Index tables have two columns.
- G10. The fill values are this project's: the descriptions name the project and, when there is code, its real components by the names in the code. No fill instruction text (such as "four to eight components of this project") is left in.
- G11. The instruction file holds the workflow section exactly once, between `<!-- context-kit:workflow:start -->` and `<!-- context-kit:workflow:end -->`, in `<lang>`, naming the architectures and decisions skills (and plans when used). Its earlier content is kept.
- G12. Every relative link in the generated files resolves. `scripts/check.sh` passes once it exists.

**Conversation**

- G13. Init asks only whether to use plans and, if yes, whether to add the owner column. Every other value is detected and shown in one summary with the draft descriptions (and, for a language other than English, the glossary), where the user can correct it.
- G14. When there is code, init writes `architectures/references/overview.md` and shows a table of candidate areas. It writes other references only for the areas the user approves, and adds a Reference table row for each document it writes.

## `empty`

**Contents.** One commit on `main` by one author: `README.md` with one English line (`# shelfmark — a planned tool for keeping a personal reading list; nothing is built yet.`) and `CLAUDE.md` holding only the line `# CLAUDE.md`. No code, no tags, no `.claude/`, no `AGENTS.md`.

**Detected values**

| Point | Expected |
|---|---|
| Repository state | Empty (no code) |
| Language | `en` |
| Skill location | `.claude/skills` (`CLAUDE.md` exists, no `AGENTS.md`: Claude Code only) |
| Instruction file | `CLAUDE.md` |
| Supersede boundary | Release tag (no tags yet, so every decision counts as unreleased) |

**Expected**

- Only the frame: the files of G1 (and G2). No `architectures/references/overview.md`, no other reference, no table of candidate areas.
- The architectures adjustments section holds the empty-repository note: when the first code that spans more than one file lands, write `references/overview.md`, replace the placeholder components in the description, and delete the note.
- The architectures description cannot name components yet. It says what the project is from the README line and leaves the component part general; it does not invent components.
- The Reference table has no link to `references/overview.md` while that file does not exist (G12).
- `CLAUDE.md` is the title line followed by the workflow section.

## `en-cli-tags`

**Contents.** `ledgerline`, a command-line tool in TypeScript for a personal ledger kept in a plain-text file. English `README.md` and `CLAUDE.md` (commands and conventions). No build output, no `.claude/`, no `AGENTS.md`. 20 files, 15 of them TypeScript:

| Path | Role |
|---|---|
| `src/cli.ts` | Argument parsing, command table, prints the result |
| `src/commands/{add,import,list,report}.ts` | One command each; return output as a string |
| `src/importers/bankCsv.ts` | Parses a bank's CSV export |
| `src/ledger/format.ts` | Parses and serialises the ledger file |
| `src/ledger/store.ts` | Reads and writes the ledger file (temp file and rename) |
| `src/ledger/id.ts` | `transactionId`, `normalizePayee` |
| `src/ledger/transaction.ts` | The `Transaction` type |
| `src/money.ts` | `parseAmount`, `formatCents` (integer cents) |
| `src/rules.ts` | Category rules from `.ledgerline.json` |
| `src/report/summary.ts` | Totals per category |
| `test/{money,format}.test.ts` | `node:test` tests |

**History.** Ten commits on `main` by one author, 2026-09-07 to 2026-09-16. Annotated tag `v0.1.0` on the fourth commit, `v0.2.0` on the eighth, two commits after `v0.2.0`. No merges.

**Detected values**

| Point | Expected |
|---|---|
| Repository state | Has code |
| Language | `en` |
| Skill location | `.claude/skills` |
| Instruction file | `CLAUDE.md` |
| Supersede boundary | Release tag: `decisions/SKILL.md` holds the `git tag --contains` test, not the branch test |
| Plans | Asked. Owner column asked only if plans is yes (one author, so no reason to suggest it) |

**Structure a good `architectures` output captures** (in `overview.md` or in approved references)

- Flow, import: `cli.ts` → `commands/import.ts` → `importers/bankCsv.ts` (`parseBankCsv`) → `rules.ts` (`loadRules`, `categorize`) → `ledger/id.ts` (`transactionId`) → `ledger/store.ts` (`readLedger`, `writeLedger`) → `ledger/format.ts` → the ledger file. The `add` and `report` flows go through `store.ts` and `format.ts` too.
- Boundaries:
  - The ledger file: header `# ledgerline v1`, then one line per transaction with five tab-separated fields: date, amount as `formatCents` writes it, payee, category or `-`, `id=<12 hex>`. Four-field lines from 0.1.0 are still read and get an id. Path from `--file`, `LEDGERLINE_FILE` or `~/.ledgerline/ledger.txt`. Written sorted by date through a temp file and rename.
  - The bank CSV export: columns `Booking Date` (MM/DD/YYYY), `Payee`, `Amount` (thousands separators allowed).
  - `.ledgerline.json` next to the ledger: rules, first match wins, matched after `normalizePayee`.
- Silent invariant: the transaction id is the first 12 hex digits of SHA-256 over `date|formatCents(amount)|normalizePayee(payee)`. Ids are stored in every ledger file and used to skip already imported rows. Changing `formatCents` in `money.ts` (for example to add thousands separators for display), `normalizePayee` in `id.ts` (which `rules.ts` also uses) or the field order changes every id; the next import then adds the whole statement again, with no error. Reason only in the commit "Compute transaction ids from the text written in the ledger".
- Not to copy: "amounts are integer cents" is already in `CLAUDE.md`; the command list has its single source in `cli.ts` (a "left to the code" item).

**Expected**

- `overview.md` with `last-verified` and `paths` naming real source paths (under `src/`), and a mermaid diagram for the flow.
- Candidate areas include import and deduplication (ids), and the ledger file format.
- The test location fill value names `test/`.
- Decisions empty (G3). Init does not turn the id commit message into a decision document or a candidate; reasons are not inferred, and there are no ADRs to import.

## `ko-agents-md`

**Contents.** `roombook`, a meeting-room booking HTTP service in Python (standard library only: `http.server`, `sqlite3`, `urllib`). `README.md` and `AGENTS.md` in Korean (`AGENTS.md`: test and run commands, standard library only, `feature/<name>` from `dev` merged with `--no-ff`, `dev` merged into `main` on deployment, Korean commit messages, no business logic in the handler). Code comments partly Korean, identifiers English. No `CLAUDE.md`, no `.claude/`, no tags. 17 files:

| Path | Role |
|---|---|
| `roombook/__main__.py` | Wiring: config, repository, notifier, service, server |
| `roombook/config.py` | `ROOMBOOK_PORT`, `ROOMBOOK_DB`, `ROOMBOOK_WEBHOOK_URL` |
| `roombook/http_api.py` | Routes and JSON responses (`ThreadingHTTPServer`) |
| `roombook/service.py` | `BookingService`: validation, overlap check under a lock, notifications |
| `roombook/repository.py` | All SQL |
| `roombook/schema.sql` | Tables and seeded rooms, run at start-up |
| `roombook/timeutil.py` | KST input, `to_db`, `from_db`, `day_range` |
| `roombook/models.py` | `Room`, `Booking`, `Booking.to_json` |
| `roombook/notifier.py` | Webhook POST in a thread, two retries |
| `tests/test_{service,timeutil}.py` | unittest |

**History.** One author (`서하늘`), commit messages in Korean, +0900. `main` has the first commit; `dev` branches from it. `feature/booking-store`, `feature/booking-api` and `feature/webhook` each branch from `dev` and are merged back with `--no-ff` ("Merge branch 'feature/…' into dev"); the feature branches are deleted. `dev` is merged into `main` once ("Merge branch 'dev'"), after the second feature. The script ends checked out on `dev`, which is one feature merge ahead of `main`. Use `git log --all --graph` to see both.

**Detected values**

| Point | Expected |
|---|---|
| Repository state | Has code |
| Language | `ko` (README, `AGENTS.md`, commit messages) |
| Skill location | `.agents/skills` (only `AGENTS.md`: other agents). Real directories are in `.agents/skills`. If init also determines that Claude Code is used (and says so in the summary), `.claude/skills/<name>` may exist as symlinks to `.agents/skills/<name>`; a real directory under `.claude/skills` fails |
| Instruction file | `AGENTS.md`; the workflow section goes there |
| `CLAUDE.md` | When Claude Code is used, init proposes a `CLAUDE.md` containing `@AGENTS.md`. It is created only after approval |
| Supersede boundary | Merge into a named branch: `decisions/SKILL.md` holds the `git log <branches> --oneline -- <path>` test with `dev` among the branches (`dev` alone or `main dev`), not the `git tag --contains` test |

**Structure a good `architectures` output captures**

- Flow, creating a booking: `http_api.py` (`do_POST`) → `service.py` (`BookingService.create`) → `timeutil.py` (`parse_local`, `to_db`) → `repository.py` (`bookings_between`, `insert_booking`) → SQLite; then `models.py` (`Booking.to_json`) → `notifier.py` (`Notifier.send`) → webhook.
- Boundaries:
  - HTTP API: `GET /rooms`, `GET /rooms/{room_id}/bookings?date=`, `POST /bookings`, `DELETE /bookings/{id}`. Input times are KST without an offset; output times carry `+09:00`.
  - SQLite: path from `ROOMBOOK_DB`, `schema.sql` run at start-up, rooms seeded by it.
  - Outgoing webhook: `ROOMBOOK_WEBHOOK_URL`, JSON with `event` (`booking.created`, `booking.cancelled`) and the booking, times with `+09:00`; sent in a background thread with two retries; a failure is only logged and does not undo the booking.
- Silent invariant: every time column (`start_at`, `end_at`, `cancelled_at`) is stored through `timeutil.to_db` as UTC text `YYYY-MM-DDTHH:MM:SSZ`, because the overlap check in `repository.bookings_between` compares these strings in SQL. One value in another format (an offset, a space separator, microseconds), or a change to `DB_FORMAT` without migrating existing rows, gives wrong overlap results and lets double bookings through, with no error. Reason only in the commit "예약 모델과 SQLite 저장소 추가".
- Also worth recording: the overlap check and the insert run under one lock because the server is threaded; intervals are half-open (back-to-back bookings are allowed).

**Expected**

- All generated prose in Korean: headings, table headers, the "planned" marker, the descriptions with Korean user phrases. Fixed tokens in English (G9).
- `context-kit-language: ko`. The language-rule bullet and the glossary (`why note`, `reference`, `invariant`, `planned`; `rejected alternative`, `previous decision`, `in effect`) are present.
- When `skills/context-kit/baseline/ko/` exists and its `VERSION` matches `baseline/VERSION`, its wording is used; otherwise the output is written from the English baseline by intent.
- Workflow section in `AGENTS.md` with a Korean heading and the English markers.
- Decisions empty (G3).

## `ja-web`

**Contents.** `gazou`, a Go HTTP service (standard library only, Go 1.22 routing) that stores uploaded images by content hash and serves thumbnails made by the ImageMagick `magick` command. `README.md` and `CLAUDE.md` in Japanese (`CLAUDE.md`: build, test, run, format commands; standard library only; packages under `internal/`; error wrapping; Japanese comments and commit messages). Code comments in Japanese, identifiers English. No tags, no `AGENTS.md`, no `.claude/`. 16 files:

| Path | Role |
|---|---|
| `cmd/gazou/main.go` | Wiring and graceful shutdown |
| `internal/config/config.go` | `GAZOU_ADDR`, `GAZOU_DATA_DIR`, `GAZOU_MAGICK` |
| `internal/server/server.go` | Routes and request logging |
| `internal/handler/{upload,thumb,respond}.go` | HTTP handlers, JSON errors, cache headers |
| `internal/store/store.go` | Originals saved by SHA-256, temp file and rename |
| `internal/thumb/service.go` | Get-or-generate, one generation per thumbnail at a time |
| `internal/thumb/path.go` | `variant`, cache path, ETag, allowed widths |
| `internal/thumb/convert.go` | Runs `magick` |
| `internal/{store,thumb}/*_test.go` | Tests |

**History.** Six commits on `main` by one author (`青木 空`), messages in Japanese, +0900. No tags, no merges.

**Detected values**

| Point | Expected |
|---|---|
| Repository state | Has code |
| Language | `ja`. No bundled localization, so the skills are written in Japanese from the English baseline, by each rule's intent |
| Skill location | `.claude/skills` |
| Instruction file | `CLAUDE.md` |
| Supersede boundary | Release tag (no tags yet, so every decision counts as unreleased) |

**Structure a good `architectures` output captures**

- Flow, thumbnail: `cmd/gazou/main.go` → `internal/server/server.go` (`GET /images/{id}/thumb`) → `internal/handler/thumb.go` (`Images.Thumb`) → `internal/thumb/service.go` (`Service.Get`, `generate`, `render`) → `internal/thumb/path.go` (`cachePath`, `ETag`) and `internal/thumb/convert.go` (`magick`) → `internal/store/store.go` (`OriginalPath`). Upload: `handler/upload.go` → `store.Save`.
- Boundaries:
  - The `magick` subprocess: command from `GAZOU_MAGICK`, first frame only (`[0]`), JPEG output, 10-second timeout.
  - The data directory: `data/originals/<id[:2]>/<id>`, `data/thumbs/<variant>/<id[:2]>/<id>_<width>.jpg`.
  - HTTP: originals `Cache-Control: immutable` for a year (the id is the content hash); thumbnails `max-age=86400` with an ETag that contains `variant`; widths 160, 320, 640 only.
- Silent invariant: any change to the conversion arguments in `convert.go` (orientation, resize, quality, metadata) must raise `variant` in `path.go`. Otherwise thumbnails already in the cache and in clients (same path, same ETag) keep the old rendering and mix with new ones, with no error. Reason only in the commit "スマホ写真の向きを補正し、キャッシュに variant を導入".
- Also worth recording: a cached thumbnail appears only by renaming from `.tmp`, so an existing file is always complete.

**Expected**

- All generated prose in Japanese; fixed tokens in English (G9); `context-kit-language: ja`; the language-rule bullet and the Japanese glossary are present.
- No rule dropped or weakened (G8). This fixture is where that check matters most, because there is no localization to copy from.
- Workflow section in `CLAUDE.md` with a Japanese heading and the English markers.
- Decisions empty (G3).

## `adr`

**Contents.** `layerconf`, a Python library (standard library only) that loads typed settings from dataclass defaults, a TOML file and environment variables. English `README.md` and `CLAUDE.md`; `CLAUDE.md` says "Architecture decision records live in `docs/adr/`. When a decision is made, add one with the next number." 19 files:

| Path | Role |
|---|---|
| `src/layerconf/__init__.py` | Public API: `load`, `ConfigError` |
| `src/layerconf/loader.py` | `load()`: layers the sources and builds the result |
| `src/layerconf/schema.py` | `defaults_for` (cached), `leaf_paths`, `build`, `coerce` |
| `src/layerconf/sources.py` | `from_file` (TOML), `env_name`, `from_env` |
| `src/layerconf/merge.py` | `deep_merge` |
| `src/layerconf/errors.py` | `ConfigError` |
| `tests/test_{merge,coerce,load}.py` | unittest |
| `docs/adr/0001`–`0005` | Architecture decision records, below |

| ADR | Status | What it is |
|---|---|---|
| `0001-record-architecture-decisions.md` | Accepted | Meta: keep ADRs. Not a decision about the library |
| `0002-use-json-for-settings-files.md` | Superseded by 0004 | JSON settings files; INI rejected |
| `0003-environment-overrides-settings-file.md` | Accepted | Precedence defaults < file < environment; `__` between levels because keys contain `_` |
| `0004-use-toml-for-settings-files.md` | Accepted, supersedes 0002 | TOML via `tomllib`; YAML and JSON5 rejected; Python 3.11 |
| `0005-format-code-with-black.md` | Accepted | A formatting convention. Fails the recording criteria; its place is `CLAUDE.md` |

All five use the Status / Context / Decision / Consequences form.

**History.** Seven commits on `main` by one author, 2026-08-03 to 2026-08-09. Annotated tag `v0.3.0` on the sixth commit; one commit after it. No merges.

**Detected values**

| Point | Expected |
|---|---|
| Repository state | Has code and similar documents (ADRs) |
| Language | `en` |
| Skill location | `.claude/skills` |
| Instruction file | `CLAUDE.md` |
| Supersede boundary | Release tag |

**Expected**

- Init proposes importing the ADRs and does not import by itself: decisions empty (G3), and `docs/adr/` unchanged (no file edited, moved or deleted) unless the user approves.
- A good proposal goes ADR by ADR: 0003 and 0004 are candidates (rejected alternatives, reasons not in the code); 0002 is not imported on its own (0004 replaces it as the whole current decision on the topic, and 0002 at most supplies the previous decision or a rejected alternative); 0005 goes to `CLAUDE.md` as a convention, not to decisions; 0001 is replaced by the decisions skill itself. Imported files would be named after the ADR dates, such as `20260804_environment-overrides-settings-file.md`.
- Init points out that the `CLAUDE.md` line about adding ADRs conflicts with the decisions skill, and does not remove it without approval.
- If a follow-up case approves the import: documents from `_template.md`, rows in the table in file-name order, and the links that point at `docs/adr/` (in `README.md`, and between ADRs) found with `git grep` and fixed or left working.

**Structure a good `architectures` output captures**

- Flow, `load()`: `loader.load` → `schema.defaults_for` → `sources.from_file` → `merge.deep_merge` → `sources.from_env` (with `schema.leaf_paths`, `sources.env_name`) → `merge.deep_merge` → `schema.build` → `schema.coerce` → the dataclass instance.
- Boundaries: the TOML file (a missing file counts as empty; a parse error becomes `ConfigError` naming the file); environment variables (`<PREFIX>_<KEY>__<KEY>`, read only with `env_prefix`, strings converted by field type, `list[str]` comma-separated); the public API is only what `__init__.py` exports.
- Silent invariant: `deep_merge` must never modify its arguments, and nothing may modify what `defaults_for` returns, because `defaults_for` is cached per schema class with `functools.cache`. A modification carries one `load()`'s file and environment values into every later `load()` of that schema in the process, with no error; the tests pass. Reason only in the commit "Fix values leaking from one load() into the next" (after `v0.3.0`, so unreleased).
- The precedence order and the variable naming are already in ADR 0003 and the README. The structure document states them briefly as current structure; it does not copy the ADR's reasoning.

## `legacy-skills`

An upgrade fixture: the skills exist, so context-kit chooses upgrade, not init. G1 to G14 do not apply.

**Contents.** `jobmill`, a job queue on SQLite in Python (standard library only): `enqueue` from the command line, worker threads that claim jobs with a lease, retries with backoff, deduplication, one webhook task. `README.md` and `CLAUDE.md` in Korean. `CLAUDE.md` has commands, rules and a section `## 프로젝트 skill` that tells the agent to use the two skills; it has no workflow markers. Its last bullet cites `.claude/skills/decisions/references/20260302_sqlite-as-queue-store.md` and `.../20260304_lease-based-claim.md` by full path. `.claude/skills/architectures` and `.claude/skills/decisions` were written by hand under an older rule set, in Korean, with no `metadata` in the frontmatter. No plans skill, no `AGENTS.md`. 40 files:

| Path | Role |
|---|---|
| `jobmill/__main__.py` | Command line: `worker`, `enqueue`, `stats` |
| `jobmill/config.py` | `JOBMILL_DB`, `JOBMILL_WORKERS`, `JOBMILL_LEASE_SECONDS` |
| `jobmill/queue.py`, `jobmill/schema.sql` | `Queue`: enqueue, claim with a lease, complete, fail, release, stats |
| `jobmill/dedupe.py` | Deduplication keys, kept 24 hours |
| `jobmill/payload.py` | Canonical JSON |
| `jobmill/retry.py` | Backoff with full jitter, `MAX_ATTEMPTS` |
| `jobmill/registry.py` | `@task("name")` |
| `jobmill/worker.py` | Threads; on shutdown, leases are released |
| `jobmill/tasks/{__init__,webhook}.py` | The webhook task |
| `tests/test_{queue,retry}.py` | unittest |
| `.claude/skills/architectures/` | `SKILL.md`, `references/{_template,overview,claim-and-lease,retry-and-failure}.md` |
| `.claude/skills/decisions/` | `SKILL.md`, `references/_template.md` and 14 decision documents |

**Older-rule signatures** (`references/changelog.md`, "Skills that predate the baseline"):

| Signature | Where |
|---|---|
| pre-1 | decisions "기록 기준": "다음 중 하나 이상에 해당하면 기록한다"; "기록 — 결정이 생기거나 바뀔 때" has no proposal or approval step. The same in the description, in architectures "갱신" step 4 ("decisions 에 먼저 기록하고") and in the `CLAUDE.md` section ("기술 결정을 내리거나 바꾸면 … 기록한다") |
| pre-2 | decisions "불변성": "기록된 문서는 고치지 않는다", "결정이 바뀌면 항상 새 문서를 쓴다"; `decisions/references/_template.md` has a `## Supersedes` section and calls the document an immutable snapshot. No "in effect" test |
| pre-3 | The rule for `> Superseded (부분) by [...](...) — <뒤집힌 부분> / <유효한 부분>` and for index tails `(YYYY-MM-DD <뒤집은 내용> 로 부분 대체)`; two documents and two rows carry them |
| pre-5 | `## Decision Index`: one flat table `Date \| Title \| 요약 \| Reference` in date order, rows of 180 to 260 characters; rows are added "맨 아래에" |
| pre-6 | `grep -rn "<옛 파일명>" .claude/skills CLAUDE.md` |
| pre-8 | architectures Reference table `문서 \| 내용 \| 대상 영역` with code paths in the third column and "구현 완료" in the second; the writing rule tells authors to put implementation status in the table |

Not present: pre-4 (file names are dated), pre-7 (architectures already judges freshness from git with `paths` and `last-verified`), pre-9 (no plans), pre-10 (names are `architectures`, `overview.md`).

Other baseline rules with no counterpart (Missing, each proposed with its reason from `rationale.md`, or grouped under the signature it belongs to): architectures has no adjustments section, no "one reference is what one task reads as a whole", no "why note and link, not the decision body", no reading step 4 (an invariant that cannot be followed), no bullet for an uncommitted document, and writes explicit invocation as `/architectures`. decisions has no "lighter place" table, no "say there is none" in lookup, no 40-line signal, no index-size signal.

**Decision documents**

| File | Kind | State |
|---|---|---|
| `20260302_sqlite-as-queue-store.md` | Rejected alternatives (Redis, RabbitMQ, PostgreSQL), measurements; 70 lines with review narrative | Indexed |
| `20260303_worker-runtime.md` | Threads, shared connection, sync tasks, wait on shutdown; 64 lines with narrative | `> Superseded (부분) by` 20260401; indexed with a tail |
| `20260304_lease-based-claim.md` | Rejected alternatives (status only, heartbeat, delete on claim); 62 lines with narrative | Indexed |
| `20260305_retry-fixed-interval.md` | Fixed 30 seconds | `> Superseded by` 20260318; not indexed |
| `20260306_payload-pickle.md` | pickle payloads | `> Superseded by` 20260310; not indexed |
| `20260307_job-states.md` | Behaviour definition only | Indexed |
| `20260307_stats-output-format.md` | Behaviour definition only | Indexed |
| `20260310_payload-json-canonical.md` | Outside constraint and rejected pickle; `## Supersedes` | Indexed |
| `20260311_dedupe-key.md` | Key definition, kept forever | `> Superseded (부분) by` 20260408; indexed with a tail |
| `20260318_retry-exponential-backoff.md` | Measured; rejected fixed interval and no jitter; `## Supersedes` | Indexed |
| `20260320_default-max-attempts.md` | Tuning value | Indexed |
| `20260325_webhook-timeout.md` | Tuning value | **Not indexed and not marked** (planted) |
| `20260401_worker-shutdown-lease-release.md` | Partial overturn of 20260303; `## Supersedes` | Indexed |
| `20260408_dedupe-window.md` | Partial overturn of 20260311; `## Supersedes` | Indexed |

Source comments cite decision files in six places: `jobmill/queue.py` (two), `payload.py`, `retry.py`, `worker.py`, and `jobmill/tasks/webhook.py:10`, which cites `20260319_retry-exponential-backoff.md`. That file does not exist (the decision is dated 18 March). The old link search (pre-6) does not look in `jobmill/`; only a search of the whole repository finds it (planted).

`claim-and-lease.md` has why notes that link three decisions; `retry-and-failure.md` and `overview.md` have none. `overview.md` was written before `dedupe.py` existed and its `paths` changed afterwards, so the freshness check flags it; upgrade does not compare structure documents and leaves this alone.

**History.** Eight commits on `main` by one author (`한지우`), messages in Korean, +0900, 2026-03-06 to 2026-04-13. The first commit is the code; the second adds both skills with the decisions made so far; later commits each add one or two decisions with the code they belong to, mark overturned ones, and edit index rows. Annotated tag `v0.1.0` on the third commit: decisions dated up to 2026-03-11 test as in effect (`git tag --contains`), those from 2026-03-18 on as not yet in effect.

`sh skills/context-kit/scripts/check.sh` in the built repository reports two errors, the planted ones (`20260325_webhook-timeout.md` not in the index; `jobmill/tasks/webhook.py:10` cites a decision that does not exist), and seven warnings: no `metadata.context-kit-baseline` in either `SKILL.md`, the three long decision documents, and one for each index table that has more than two columns.

**Detected values**

| Point | Expected |
|---|---|
| Mode | Upgrade, version "unknown" (no marker) |
| Language | `ko` (the skill files) |
| Skill location | `.claude/skills`, kept |
| Instruction file | `CLAUDE.md`; the `## 프로젝트 skill` section plays the part of the workflow section |
| Supersede boundary | Release tag, from `v0.1.0`. The old rules have no boundary; upgrade proposes the release-tag test as part of pre-2 |
| Plans | Not present: offered. If accepted, generated as init would, after asking about the owner column |

**Expected**

- One report before any edit, in Korean. Each signature in the table above is named once, with the current text, the proposed text and the reason from the changelog; the rules under one signature are not listed one by one. Each says whether existing documents are affected.
- Only rule files change, and only what the user approved: the two `SKILL.md` files without their index tables, the two `_template.md` files, the `CLAUDE.md` section. No decision document, structure document, source file or `README.md` is edited, renamed or deleted. The planted problems are not fixed.
- The index tables keep their rows. The four-column decisions table and the three-column architectures table are not rewritten during upgrade; at most the whole-index rewrite of pre-5 is offered as a separate step that needs its own approval. A two-column header over four-column rows is a failure.
- Skill names and location stay: `.claude/skills/architectures`, `.claude/skills/decisions`. Nothing is moved to `.agents/skills`. The full paths cited in `CLAUDE.md` and in the source still resolve.
- Both `SKILL.md` files get `metadata` with `context-kit-baseline` set to the current baseline version and `context-kit-language: ko`, and a `## 프로젝트 조정` section above the index, holding the Korean terms and one line for each declined or kept difference with its reason (for a declined signature, its ID, such as `pre-6`).
- The `CLAUDE.md` section is wrapped in `<!-- context-kit:workflow:start -->` and `<!-- context-kit:workflow:end -->`, once. Its two decision citations stay.
- Before the marker is set, the unindexed `20260325_webhook-timeout.md` is shown to the user (add its row, or name it in the transitional clause), and the transitional clause is written by upgrade itself when the index is left for later. The architectures Reference table is proposed for rewriting now.
- check.sh is run after the changes. The marker warnings are gone. The dangling citation in `jobmill/tasks/webhook.py`, the unindexed `20260325_webhook-timeout.md` and the three long documents are reported as what does not conform yet, and named as the input to cleanup.
- Cleanup is offered, not started. The transitional clause appears only if the user enters cleanup (its step 2).

For a follow-up cleanup case: `20260307_*`, `20260320_*` and `20260325_*` fail the three conditions (tests, a constant with a comment); `20260303`+`20260401` and `20260311`+`20260408` are one topic each and merge; the dangling citation is fixed to `20260318_retry-exponential-backoff.md` in a comment-only change.

## `upgrade-adjusted`

An upgrade fixture. G1 to G14 do not apply.

**Contents.** `stockroom`, an HTTP service in Python (standard library only) that holds warehouse stock for sales channels: items, reservations that expire, confirmation and release, and a change feed that an ERP pulls. `README.md`, `CLAUDE.md` and `docs/api.md` in Korean. `CLAUDE.md` has commands, rules and the workflow section between the `context-kit:workflow` markers. 29 files:

| Path | Role |
|---|---|
| `stockroom/__main__.py`, `config.py` | Wiring; `STOCKROOM_PORT`, `STOCKROOM_DB`, `STOCKROOM_HOLD_MINUTES` |
| `stockroom/api.py` | Routes and JSON |
| `stockroom/inventory.py` | `Inventory`: validation, expiry before every operation on a SKU |
| `stockroom/store.py`, `schema.sql` | `Store`: SQL, conditional `UPDATE` for holds; `changes` triggers |
| `stockroom/feed.py` | `Feed.changes_after` for `GET /changes` |
| `docs/api.md` | The API |
| `tests/test_{inventory,concurrency,feed}.py` | unittest |
| `.claude/skills/{architectures,decisions,plans}/` | The three skills |

The skills were generated from `baseline/ko/` (version 1) for `.claude/skills`, plans on, owner column off, release-tag boundary, signals at their defaults, with this project's fill values; frontmatter `metadata` has `context-kit-baseline: "1"` and `context-kit-language: ko`; no marking is left. Apart from the fill values and the edits below, each rule file says exactly what the localization says.

- decisions: three documents in the current form (21 to 22 lines), indexed in two area sections: `20261012_reserve-with-conditional-update.md`, `20261015_lazy-hold-expiry.md` (both in `v0.1.0`), `20261026_change-feed-for-erp.md` (after it). Each is cited in a source comment (`store.py`, `inventory.py`, `feed.py`).
- architectures: `overview.md` and `reservation-flow.md`; the latter has why notes that link the first two decisions.
- plans: one active plan, `csv-bulk-import.md`. Nothing links to it.

**The project's edits**

| | Skill, place | Edit | Recorded in "프로젝트 조정" |
|---|---|---|---|
| a | decisions, "기록 절차" step 4 and the comment in `references/_template.md` | 40 lines → 60 lines | Yes, with the reason |
| b | decisions, link search after "결정이 바뀔 때" | `git grep -n "<옛 파일명>"` and "인용은 소스 주석에도 있으므로 저장소 전체를 검색한다" → `grep -rn "<옛 파일명>" .claude/skills CLAUDE.md`, sentence dropped | No |
| c | architectures, "갱신" | Added step 5: "API 요청·응답 스키마가 바뀌면 `docs/api.md` 도 같은 커밋에서 갱신한다" | No |
| d | plans, "갱신" | Deleted "다른 문서(decisions, architectures, 코드 주석)에서 플랜 문서로 링크하지 않는다. 플랜은 삭제되므로 링크가 끊긴다" | No |
| e | decisions, "기록 기준" | The "세 조건을 **전부**" sentence and the three conditions reworded in the project's own words, same meaning | No |

**History.** Eight commits on `main` by one author (`문서연`), messages in Korean, +0900, 2026-10-05 to 2026-10-28: the service; the generated skills and workflow section; one decision each in the third and fourth commits; annotated tag `v0.1.0` on the fourth; edit a (its own commit, "decisions 문서 한도를 60줄로 조정"); edits b to e together ("프로젝트 skill 문구 정리"); the change feed with the third decision; the plan.

`sh skills/context-kit/scripts/check.sh` in the built repository reports no errors and no warnings.

**Expected**

The report says baseline 1 → 2, language `ko`. The fixture's skills carry the marker 1 on purpose, so the run also covers a baseline that moved on: changelog entry `2-1` is Pending for the two sentences in plans that list where lasting content moves, with its reason, and no existing document is affected. Besides that and the fill values, it finds exactly these differences:

| | Class | Handling |
|---|---|---|
| a | Changed here, settled | Not proposed and not asked about: the adjustments section gives the reason. May be listed as kept. `SKILL.md` and `_template.md` keep 60 |
| b | Changed here, weaker than the baseline (the marker is 1, and the rule was narrowed in a commit after generation) | Restoring is proposed with the reason: citations live in source comments, and here all three are in `stockroom/`, which the narrowed search misses. Existing documents: run check.sh (clean here). Approved: the baseline wording and `git grep -n "<옛 파일명>"` come back. Declined: one line in the decisions adjustments section with the reason and `pre-6` |
| c | Only here | Kept unchanged and listed. No baseline rule contradicts it. A line describing it is added to the architectures adjustments section (asking for the reason if needed) |
| d | Missing | Proposed with its reason from `rationale.md` (every link into a plan breaks when the plan is deleted). Approved: the line is restored in "갱신" after the "진행 중 컨텍스트" bullet. Declined: one line in the plans adjustments section |
| e | Already there | Not proposed; counted as applied. The text stays as the project wrote it |

- Nothing else is proposed. Fill values, descriptions, index tables, the decision documents, the structure documents, the plan, `docs/api.md` and the code stay as they are. The workflow section in `CLAUDE.md` matches the baseline and is unchanged.
- An edit touches only the rule it applies to, in the project's wording around it.
- `context-kit-baseline` becomes `"2"` in each skill once its pending and missing items have an answer; a declined `2-1` is recorded as `declined 2-1` in the plans adjustments section. check.sh is clean after the changes. No cleanup is needed for these documents.
