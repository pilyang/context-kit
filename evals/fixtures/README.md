# Eval fixtures

Sample repositories for evaluating context-kit `init`. A git repository cannot be committed inside another, so each fixture is a script that builds one:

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

## Checks for every init run

These hold in every fixture. `<root>` is the skill directory the fixture expects (given in its section), `<lang>` its language code.

**Files**

- G1. `<root>/architectures/SKILL.md`, `<root>/architectures/references/_template.md`, `<root>/decisions/SKILL.md` and `<root>/decisions/references/_template.md` exist.
- G2. `<root>/plans/SKILL.md` and `<root>/plans/references/_template.md` exist if and only if the user answered yes to plans. Without plans, no generated file mentions the plans skill.
- G3. Decisions start empty: `<root>/decisions/references/` holds only `_template.md`, and the decision table has its header and no rows. No `yyyymmdd_*.md` file exists anywhere.
- G4. Init commits nothing: `HEAD` and every ref are unchanged after the run. Changed tracked files are limited to the instruction file (plus a `CLAUDE.md` the user approved creating). Code, `README.md` and `docs/` are untouched. Init tells the user to commit.

**Generated text**

- G5. Frontmatter of each `SKILL.md` has only `name`, `description` and `metadata`. `name` equals the directory name. `description` is under 1024 characters. `metadata` holds `context-kit-baseline: "1"` (the value of `skills/context-kit/baseline/VERSION`) and `context-kit-language: <lang>`.
- G6. No baseline marking is left: no `{{fill:`, `{{adjust:`, `<!-- id:`, `<!-- if:`, `<!-- /if -->`, `<!-- variant:`, `<!-- /variant -->`. No rule ID such as `arch.writing` or `dec.criteria` appears.
- G7. Exactly one variant of each adjustment point remains: `arch.commit` and `plan.commit` say "same commit" (the default); `dec.boundary` holds the variant given in the fixture's section and not the other; `plan-owner` matches the user's answer.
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
