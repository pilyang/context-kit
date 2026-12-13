#!/bin/sh
# Builds the "en-cli-tags" fixture: ledgerline, a small TypeScript command-line
# tool, with English docs, a CLAUDE.md, nine commits by one author and the
# annotated release tags v0.1.0 and v0.2.0 (two commits after v0.2.0).
# See ../README.md.
#
# Usage: scaffold.sh <target-dir>
set -eu

if [ "$#" -ne 1 ]; then
  echo "usage: $0 <target-dir>" >&2
  exit 2
fi
target=$1
if [ -e "$target" ] && { [ ! -d "$target" ] || [ -n "$(ls -A "$target")" ]; }; then
  echo "error: $target exists and is not an empty directory" >&2
  exit 1
fi
mkdir -p "$target"
cd "$target"

# --- deterministic git, independent of the user's configuration -------------
GIT_CONFIG_NOSYSTEM=1
GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM GIT_CONFIG_GLOBAL
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES
git() {
  command git -c commit.gpgsign=false -c tag.gpgsign=false -c tag.forceSignAnnotated=false \
    -c core.hooksPath=/dev/null -c core.autocrlf=false -c core.fileMode=true "$@"
}
GIT_AUTHOR_NAME='Jordan Pike'
GIT_AUTHOR_EMAIL='jordan.pike@example.invalid'
GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME
GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL
export GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
tz=+0000
now=1788687000 # first commit lands one day later: 2026-09-07 09:30 UTC
tick() {
  now=$((now + $1))
  GIT_AUTHOR_DATE="$now $tz"
  GIT_COMMITTER_DATE="$now $tz"
  export GIT_AUTHOR_DATE GIT_COMMITTER_DATE
}
commit() { # subject [body]
  tick 86400
  git add -A
  if [ "$#" -ge 2 ]; then git commit -q -m "$1" -m "$2"; else git commit -q -m "$1"; fi
}
tag() { # name message
  tick 3600
  git tag -a "$1" -m "$2"
}
put() { mkdir -p "$(dirname "$1")"; cat > "$1"; }

git init -q
git symbolic-ref HEAD refs/heads/main

# --- commit 1: ledger format, add and list ------------------------------------
put .gitignore <<'EOF'
node_modules/
dist/
*.tsbuildinfo
EOF

put package.json <<'EOF'
{
  "name": "ledgerline",
  "version": "0.1.0-dev",
  "description": "A plain-text personal ledger on the command line",
  "type": "module",
  "bin": {
    "ledgerline": "dist/src/cli.js"
  },
  "scripts": {
    "build": "tsc -p .",
    "test": "tsc -p . && node --test dist/test/*.test.js",
    "lint": "tsc -p . --noEmit"
  },
  "devDependencies": {
    "@types/node": "^22.10.0",
    "typescript": "^5.7.0"
  },
  "license": "MIT"
}
EOF

put tsconfig.json <<'EOF'
{
  "compilerOptions": {
    "target": "ES2022",
    "module": "NodeNext",
    "moduleResolution": "NodeNext",
    "outDir": "dist",
    "rootDir": ".",
    "strict": true,
    "types": ["node"]
  },
  "include": ["src", "test"]
}
EOF

put README.md <<'EOF'
# ledgerline

A personal ledger kept in one plain-text file, managed from the command line.

## Install

```bash
npm install
npm run build
npm link        # puts `ledgerline` on your PATH
```

## Use

```bash
ledgerline add 2026-03-01 -12.50 "Bakery on Fifth" food
ledgerline list
```

The ledger lives in `~/.ledgerline/ledger.txt`. Set `LEDGERLINE_FILE` or pass
`--file <path>` to use another one.
EOF

put CLAUDE.md <<'EOF'
# CLAUDE.md

ledgerline is a command-line tool for a personal ledger kept in a plain-text file.

## Commands

- Install: `npm install`
- Build: `npm run build` (output in `dist/`, never committed)
- Test: `npm test` (builds, then runs `node --test` on `dist/test/*.test.js`)
- Type check only: `npm run lint`
- Run locally: `node dist/src/cli.js --file /tmp/ledger.txt <command>`

## Conventions

- ES modules. Relative imports use the `.js` extension, as NodeNext requires.
- No runtime dependencies; only `node:` built-ins.
- Amounts are integer cents (`Cents`) everywhere. Convert from and to text only in `src/money.ts`.
- Each command lives in `src/commands/<name>.ts`, returns its output as a string and lets `cli.ts` print it.
- Commit messages: imperative subject line; explain the why in the body.
EOF

put src/money.ts <<'EOF'
export type Cents = number;

export function parseAmount(text: string): Cents {
  const m = /^(-)?(\d+)(?:\.(\d{1,2}))?$/.exec(text.trim());
  if (!m) throw new Error(`invalid amount: ${text}`);
  const [, sign, whole, frac = ""] = m;
  const cents = Number(whole) * 100 + Number(frac.padEnd(2, "0"));
  return sign ? -cents : cents;
}

export function formatCents(cents: Cents): string {
  const sign = cents < 0 ? "-" : "";
  const abs = Math.abs(cents);
  const whole = Math.floor(abs / 100);
  const frac = String(abs % 100).padStart(2, "0");
  return `${sign}${whole}.${frac}`;
}
EOF

put src/ledger/transaction.ts <<'EOF'
import type { Cents } from "../money.js";

export interface Transaction {
  date: string;
  amount: Cents;
  payee: string;
  category: string;
}
EOF

put src/ledger/format.ts <<'EOF'
import { formatCents, parseAmount } from "../money.js";
import type { Transaction } from "./transaction.js";

export const HEADER = "# ledgerline v1";

export function parseLedger(text: string): Transaction[] {
  const out: Transaction[] = [];
  text.split("\n").forEach((line, i) => {
    if (line === "" || line.startsWith("#")) return;
    const fields = line.split("\t");
    if (fields.length !== 4) {
      throw new Error(`line ${i + 1}: expected 4 tab-separated fields, got ${fields.length}`);
    }
    const [date, amount, payee, category] = fields;
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) throw new Error(`line ${i + 1}: invalid date ${date}`);
    out.push({ date, amount: parseAmount(amount), payee, category: category === "-" ? "" : category });
  });
  return out;
}

export function serializeLedger(txs: Transaction[]): string {
  const rows = txs.map((tx) =>
    [tx.date, formatCents(tx.amount), clean(tx.payee), tx.category || "-"].join("\t"),
  );
  return [HEADER, ...rows].join("\n") + "\n";
}

function clean(text: string): string {
  return text.replace(/[\t\n]/g, " ");
}
EOF

put src/ledger/store.ts <<'EOF'
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { homedir } from "node:os";
import { dirname, join } from "node:path";
import { parseLedger, serializeLedger } from "./format.js";
import type { Transaction } from "./transaction.js";

export function defaultLedgerPath(): string {
  return process.env.LEDGERLINE_FILE ?? join(homedir(), ".ledgerline", "ledger.txt");
}

export async function readLedger(path: string): Promise<Transaction[]> {
  try {
    return parseLedger(await readFile(path, "utf8"));
  } catch (err) {
    if ((err as NodeJS.ErrnoException).code === "ENOENT") return [];
    throw err;
  }
}

export async function writeLedger(path: string, txs: Transaction[]): Promise<void> {
  const sorted = [...txs].sort((a, b) => a.date.localeCompare(b.date));
  await mkdir(dirname(path), { recursive: true });
  await writeFile(path, serializeLedger(sorted), "utf8");
}
EOF

put src/commands/add.ts <<'EOF'
import { parseAmount } from "../money.js";
import { readLedger, writeLedger } from "../ledger/store.js";

export async function addCommand(file: string, args: string[]): Promise<string> {
  const [date, amountText, payee, category = ""] = args;
  if (!date || !amountText || !payee) {
    throw new Error("usage: ledgerline add <date> <amount> <payee> [category]");
  }
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) throw new Error(`invalid date: ${date}`);
  const txs = await readLedger(file);
  txs.push({ date, amount: parseAmount(amountText), payee, category });
  await writeLedger(file, txs);
  return "";
}
EOF

put src/commands/list.ts <<'EOF'
import { formatCents } from "../money.js";
import { readLedger } from "../ledger/store.js";

export async function listCommand(file: string, _args: string[]): Promise<string> {
  const txs = await readLedger(file);
  return txs
    .map((tx) => `${tx.date}  ${formatCents(tx.amount).padStart(10)}  ${tx.payee}  ${tx.category}`)
    .join("\n");
}
EOF

put src/cli.ts <<'EOF'
#!/usr/bin/env node
import { addCommand } from "./commands/add.js";
import { listCommand } from "./commands/list.js";
import { defaultLedgerPath } from "./ledger/store.js";

const HELP = `usage: ledgerline [--file <ledger>] <command> [args]

commands:
  add <date> <amount> <payee> [category]   add one transaction
  list                                     print every transaction
`;

type Command = (file: string, args: string[]) => Promise<string>;

const commands: Record<string, Command> = {
  add: addCommand,
  list: listCommand,
};

async function main(argv: string[]): Promise<number> {
  const args = [...argv];
  let file = defaultLedgerPath();
  if (args[0] === "--file") {
    file = args[1] ?? "";
    args.splice(0, 2);
  }
  const name = args.shift();
  const command = name ? commands[name] : undefined;
  if (!command) {
    process.stdout.write(HELP);
    return name ? 2 : 0;
  }
  try {
    const output = await command(file, args);
    if (output) console.log(output);
    return 0;
  } catch (err) {
    console.error(`ledgerline: ${(err as Error).message}`);
    return 1;
  }
}

process.exitCode = await main(process.argv.slice(2));
EOF

commit "Add the ledger file format with add and list commands"

# --- commit 2: report ---------------------------------------------------------
put src/report/summary.ts <<'EOF'
import type { Cents } from "../money.js";
import type { Transaction } from "../ledger/transaction.js";

export interface CategoryTotal {
  category: string;
  total: Cents;
  count: number;
}

export function totalsByCategory(txs: Transaction[], month?: string): CategoryTotal[] {
  const totals = new Map<string, CategoryTotal>();
  for (const tx of txs) {
    if (month && !tx.date.startsWith(month)) continue;
    const key = tx.category || "uncategorized";
    const entry = totals.get(key) ?? { category: key, total: 0, count: 0 };
    entry.total += tx.amount;
    entry.count += 1;
    totals.set(key, entry);
  }
  return [...totals.values()].sort((a, b) => a.total - b.total);
}
EOF

put src/commands/report.ts <<'EOF'
import { formatCents } from "../money.js";
import { readLedger } from "../ledger/store.js";
import { totalsByCategory } from "../report/summary.js";

export async function reportCommand(file: string, args: string[]): Promise<string> {
  const monthIndex = args.indexOf("--month");
  const month = monthIndex >= 0 ? args[monthIndex + 1] : undefined;
  if (month !== undefined && !/^\d{4}-\d{2}$/.test(month)) throw new Error(`invalid month: ${month}`);
  const totals = totalsByCategory(await readLedger(file), month);
  if (totals.length === 0) return "no transactions";
  const width = Math.max(...totals.map((t) => t.category.length));
  return totals
    .map((t) => `${t.category.padEnd(width)}  ${formatCents(t.total).padStart(12)}  (${t.count})`)
    .join("\n");
}
EOF

put src/cli.ts <<'EOF'
#!/usr/bin/env node
import { addCommand } from "./commands/add.js";
import { listCommand } from "./commands/list.js";
import { reportCommand } from "./commands/report.js";
import { defaultLedgerPath } from "./ledger/store.js";

const HELP = `usage: ledgerline [--file <ledger>] <command> [args]

commands:
  add <date> <amount> <payee> [category]   add one transaction
  list                                     print every transaction
  report [--month YYYY-MM]                 totals per category
`;

type Command = (file: string, args: string[]) => Promise<string>;

const commands: Record<string, Command> = {
  add: addCommand,
  list: listCommand,
  report: reportCommand,
};

async function main(argv: string[]): Promise<number> {
  const args = [...argv];
  let file = defaultLedgerPath();
  if (args[0] === "--file") {
    file = args[1] ?? "";
    args.splice(0, 2);
  }
  const name = args.shift();
  const command = name ? commands[name] : undefined;
  if (!command) {
    process.stdout.write(HELP);
    return name ? 2 : 0;
  }
  try {
    const output = await command(file, args);
    if (output) console.log(output);
    return 0;
  } catch (err) {
    console.error(`ledgerline: ${(err as Error).message}`);
    return 1;
  }
}

process.exitCode = await main(process.argv.slice(2));
EOF

commit "Add a report command with totals per category"

# --- commit 3: tests ----------------------------------------------------------
put test/money.test.ts <<'EOF'
import { test } from "node:test";
import assert from "node:assert/strict";
import { formatCents, parseAmount } from "../src/money.js";

test("parseAmount reads whole and fractional amounts", () => {
  assert.equal(parseAmount("12"), 1200);
  assert.equal(parseAmount("12.5"), 1250);
  assert.equal(parseAmount("-0.05"), -5);
});

test("parseAmount rejects malformed input", () => {
  assert.throws(() => parseAmount("12.345"));
  assert.throws(() => parseAmount("abc"));
});

test("formatCents always writes two decimals", () => {
  assert.equal(formatCents(-1250), "-12.50");
  assert.equal(formatCents(5), "0.05");
});
EOF

put test/format.test.ts <<'EOF'
import { test } from "node:test";
import assert from "node:assert/strict";
import { parseLedger, serializeLedger } from "../src/ledger/format.js";

const tx = { date: "2026-03-01", amount: -1250, payee: "Bakery on Fifth", category: "food" };

test("a ledger survives a round trip", () => {
  assert.deepEqual(parseLedger(serializeLedger([tx])), [tx]);
});

test("an empty category is written as a dash", () => {
  const text = serializeLedger([{ ...tx, category: "" }]);
  assert.match(text, /\t-\n/);
  assert.equal(parseLedger(text)[0].category, "");
});

test("tabs in a payee do not break the line", () => {
  const text = serializeLedger([{ ...tx, payee: "A\tB" }]);
  assert.equal(parseLedger(text)[0].payee, "A B");
});
EOF

commit "Add tests for amounts and the ledger format"

# --- commit 4 + tag v0.1.0 ----------------------------------------------------
put package.json <<'EOF'
{
  "name": "ledgerline",
  "version": "0.1.0",
  "description": "A plain-text personal ledger on the command line",
  "type": "module",
  "bin": {
    "ledgerline": "dist/src/cli.js"
  },
  "scripts": {
    "build": "tsc -p .",
    "test": "tsc -p . && node --test dist/test/*.test.js",
    "lint": "tsc -p . --noEmit"
  },
  "devDependencies": {
    "@types/node": "^22.10.0",
    "typescript": "^5.7.0"
  },
  "license": "MIT"
}
EOF

commit "Release 0.1.0"
tag v0.1.0 "ledgerline 0.1.0: add, list and report"

# --- commit 5: bank CSV import with transaction ids ---------------------------
put src/ledger/transaction.ts <<'EOF'
import type { Cents } from "../money.js";

export interface Transaction {
  date: string;
  amount: Cents;
  payee: string;
  category: string;
  id: string;
}
EOF

put src/ledger/id.ts <<'EOF'
import { createHash } from "node:crypto";
import type { Transaction } from "./transaction.js";

export function transactionId(tx: Pick<Transaction, "date" | "amount" | "payee">): string {
  const canonical = [tx.date, String(tx.amount), tx.payee.trim()].join("|");
  return createHash("sha256").update(canonical).digest("hex").slice(0, 12);
}
EOF

put src/ledger/format.ts <<'EOF'
import { formatCents, parseAmount } from "../money.js";
import { transactionId } from "./id.js";
import type { Transaction } from "./transaction.js";

export const HEADER = "# ledgerline v1";

export function parseLedger(text: string): Transaction[] {
  const out: Transaction[] = [];
  text.split("\n").forEach((line, i) => {
    if (line === "" || line.startsWith("#")) return;
    const fields = line.split("\t");
    if (fields.length !== 4 && fields.length !== 5) {
      throw new Error(`line ${i + 1}: expected 5 tab-separated fields, got ${fields.length}`);
    }
    const [date, amountText, payee, category, idField] = fields;
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) throw new Error(`line ${i + 1}: invalid date ${date}`);
    if (idField !== undefined && !idField.startsWith("id=")) throw new Error(`line ${i + 1}: invalid id field`);
    const amount = parseAmount(amountText);
    out.push({
      date,
      amount,
      payee,
      category: category === "-" ? "" : category,
      id: idField ? idField.slice(3) : transactionId({ date, amount, payee }),
    });
  });
  return out;
}

export function serializeLedger(txs: Transaction[]): string {
  const rows = txs.map((tx) =>
    [tx.date, formatCents(tx.amount), clean(tx.payee), tx.category || "-", `id=${tx.id}`].join("\t"),
  );
  return [HEADER, ...rows].join("\n") + "\n";
}

function clean(text: string): string {
  return text.replace(/[\t\n]/g, " ");
}
EOF

put src/importers/bankCsv.ts <<'EOF'
import { parseAmount, type Cents } from "../money.js";

export interface BankRow {
  date: string;
  payee: string;
  amount: Cents;
}

const COLUMNS = ["Booking Date", "Payee", "Amount"] as const;
type Column = (typeof COLUMNS)[number];

export function parseBankCsv(text: string): BankRow[] {
  const lines = text.split(/\r?\n/).filter((line) => line.trim() !== "");
  if (lines.length === 0) return [];
  const header = splitCsvLine(lines[0]);
  const index = {} as Record<Column, number>;
  for (const name of COLUMNS) {
    const i = header.indexOf(name);
    if (i < 0) throw new Error(`bank CSV: missing column "${name}"`);
    index[name] = i;
  }
  return lines.slice(1).map((line, n) => {
    const cells = splitCsvLine(line);
    return {
      date: toIsoDate(cells[index["Booking Date"]], n + 2),
      payee: cells[index.Payee],
      amount: parseAmount(cells[index.Amount].replace(/,/g, "")),
    };
  });
}

function toIsoDate(text: string, line: number): string {
  const m = /^(\d{2})\/(\d{2})\/(\d{4})$/.exec(text);
  if (!m) throw new Error(`bank CSV line ${line}: invalid date ${text}`);
  return `${m[3]}-${m[1]}-${m[2]}`;
}

function splitCsvLine(line: string): string[] {
  const cells: string[] = [];
  let cell = "";
  let quoted = false;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (quoted) {
      if (ch === '"' && line[i + 1] === '"') {
        cell += '"';
        i++;
      } else if (ch === '"') {
        quoted = false;
      } else {
        cell += ch;
      }
    } else if (ch === '"') {
      quoted = true;
    } else if (ch === ",") {
      cells.push(cell);
      cell = "";
    } else {
      cell += ch;
    }
  }
  cells.push(cell);
  return cells;
}
EOF

put src/commands/import.ts <<'EOF'
import { readFile } from "node:fs/promises";
import { parseBankCsv } from "../importers/bankCsv.js";
import { transactionId } from "../ledger/id.js";
import { readLedger, writeLedger } from "../ledger/store.js";
import type { Transaction } from "../ledger/transaction.js";

export async function importCommand(file: string, args: string[]): Promise<string> {
  const [csvPath] = args;
  if (!csvPath) throw new Error("usage: ledgerline import <bank.csv>");
  const existing = await readLedger(file);
  const known = new Set(existing.map((tx) => tx.id));
  const rows = parseBankCsv(await readFile(csvPath, "utf8"));
  const added: Transaction[] = [];
  for (const row of rows) {
    const id = transactionId(row);
    if (known.has(id)) continue;
    known.add(id);
    added.push({ ...row, category: "", id });
  }
  await writeLedger(file, [...existing, ...added]);
  return `imported ${added.length} of ${rows.length} rows`;
}
EOF

put src/commands/add.ts <<'EOF'
import { parseAmount } from "../money.js";
import { transactionId } from "../ledger/id.js";
import { readLedger, writeLedger } from "../ledger/store.js";

export async function addCommand(file: string, args: string[]): Promise<string> {
  const [date, amountText, payee, category = ""] = args;
  if (!date || !amountText || !payee) {
    throw new Error("usage: ledgerline add <date> <amount> <payee> [category]");
  }
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) throw new Error(`invalid date: ${date}`);
  const amount = parseAmount(amountText);
  const txs = await readLedger(file);
  txs.push({ date, amount, payee, category, id: transactionId({ date, amount, payee }) });
  await writeLedger(file, txs);
  return "";
}
EOF

put src/cli.ts <<'EOF'
#!/usr/bin/env node
import { addCommand } from "./commands/add.js";
import { importCommand } from "./commands/import.js";
import { listCommand } from "./commands/list.js";
import { reportCommand } from "./commands/report.js";
import { defaultLedgerPath } from "./ledger/store.js";

const HELP = `usage: ledgerline [--file <ledger>] <command> [args]

commands:
  add <date> <amount> <payee> [category]   add one transaction
  import <bank.csv>                        import a bank statement export
  list                                     print every transaction
  report [--month YYYY-MM]                 totals per category
`;

type Command = (file: string, args: string[]) => Promise<string>;

const commands: Record<string, Command> = {
  add: addCommand,
  import: importCommand,
  list: listCommand,
  report: reportCommand,
};

async function main(argv: string[]): Promise<number> {
  const args = [...argv];
  let file = defaultLedgerPath();
  if (args[0] === "--file") {
    file = args[1] ?? "";
    args.splice(0, 2);
  }
  const name = args.shift();
  const command = name ? commands[name] : undefined;
  if (!command) {
    process.stdout.write(HELP);
    return name ? 2 : 0;
  }
  try {
    const output = await command(file, args);
    if (output) console.log(output);
    return 0;
  } catch (err) {
    console.error(`ledgerline: ${(err as Error).message}`);
    return 1;
  }
}

process.exitCode = await main(process.argv.slice(2));
EOF

put test/format.test.ts <<'EOF'
import { test } from "node:test";
import assert from "node:assert/strict";
import { parseLedger, serializeLedger } from "../src/ledger/format.js";

const tx = { date: "2026-03-01", amount: -1250, payee: "Bakery on Fifth", category: "food", id: "abc123def456" };

test("a ledger survives a round trip", () => {
  assert.deepEqual(parseLedger(serializeLedger([tx])), [tx]);
});

test("an empty category is written as a dash", () => {
  const text = serializeLedger([{ ...tx, category: "" }]);
  assert.match(text, /\t-\tid=/);
  assert.equal(parseLedger(text)[0].category, "");
});

test("tabs in a payee do not break the line", () => {
  const text = serializeLedger([{ ...tx, payee: "A\tB" }]);
  assert.equal(parseLedger(text)[0].payee, "A B");
});

test("a line written before ids existed gets an id on read", () => {
  const [read] = parseLedger("# ledgerline v1\n2026-03-01\t-12.50\tBakery on Fifth\tfood\n");
  assert.match(read.id, /^[0-9a-f]{12}$/);
});
EOF

put README.md <<'EOF'
# ledgerline

A personal ledger kept in one plain-text file, managed from the command line.

## Install

```bash
npm install
npm run build
npm link        # puts `ledgerline` on your PATH
```

## Use

```bash
ledgerline add 2026-03-01 -12.50 "Bakery on Fifth" food
ledgerline import ~/Downloads/statement.csv
ledgerline list
ledgerline report --month 2026-03
```

The ledger lives in `~/.ledgerline/ledger.txt`. Set `LEDGERLINE_FILE` or pass
`--file <path>` to use another one.

## Importing bank statements

`import` reads the CSV export of a bank account. It needs the columns
`Booking Date` (MM/DD/YYYY), `Payee` and `Amount` (thousands separators are
allowed); other columns are ignored. Importing the same statement twice, or two
statements that overlap, adds each transaction only once.
EOF

commit "Add bank CSV import" "Imports are deduplicated by a transaction id: a hash of the date, the
amount and the payee. The id is written into the ledger file as a fifth
field, so the next import of an overlapping statement can skip what is
already there. Lines written by 0.1.0 have no id; they get one when read
and keep it from the next write on."

# --- commit 6: stable ids -----------------------------------------------------
put src/ledger/id.ts <<'EOF'
import { createHash } from "node:crypto";
import { formatCents } from "../money.js";
import type { Transaction } from "./transaction.js";

export function transactionId(tx: Pick<Transaction, "date" | "amount" | "payee">): string {
  const canonical = [tx.date, formatCents(tx.amount), normalizePayee(tx.payee)].join("|");
  return createHash("sha256").update(canonical).digest("hex").slice(0, 12);
}

export function normalizePayee(payee: string): string {
  return payee.trim().replace(/\s+/g, " ").toLowerCase();
}
EOF

put src/commands/import.ts <<'EOF'
import { readFile } from "node:fs/promises";
import { parseBankCsv } from "../importers/bankCsv.js";
import { transactionId } from "../ledger/id.js";
import { readLedger, writeLedger } from "../ledger/store.js";
import type { Transaction } from "../ledger/transaction.js";

export async function importCommand(file: string, args: string[]): Promise<string> {
  const [csvPath] = args;
  if (!csvPath) throw new Error("usage: ledgerline import <bank.csv>");
  const existing = await readLedger(file);
  const known = new Set(existing.map((tx) => tx.id));
  const rows = parseBankCsv(await readFile(csvPath, "utf8"));
  const added: Transaction[] = [];
  for (const row of rows) {
    const id = transactionId(row);
    if (known.has(id)) continue;
    known.add(id);
    added.push({ ...row, category: "", id });
  }
  if (added.length > 0) await writeLedger(file, [...existing, ...added]);
  return `imported ${added.length} of ${rows.length} rows`;
}
EOF

commit "Compute transaction ids from the text written in the ledger" "Hash the amount as formatCents() writes it and the payee as
normalizePayee() leaves it, instead of the raw cents and the trimmed
payee. Bank exports change the casing and spacing of payees between
downloads, and the id can now be recomputed from the ledger file alone.
No released ledger carries ids yet, so this is the last free change.

From 0.2.0 on, that canonical string must never change: not the field
order, not the amount formatting, not the payee normalisation. The id is
stored in every ledger file and compared on every import; a change gives
every existing transaction a new id, nothing matches any more, and the
next import adds the whole statement a second time without any error.

Also skip the write when an import adds nothing."

# --- commit 7: category rules -------------------------------------------------
put src/rules.ts <<'EOF'
import { readFile } from "node:fs/promises";
import { dirname, join } from "node:path";
import { normalizePayee } from "./ledger/id.js";

export interface Rule {
  match: string;
  category: string;
}

export async function loadRules(ledgerPath: string): Promise<Rule[]> {
  const path = join(dirname(ledgerPath), ".ledgerline.json");
  let text: string;
  try {
    text = await readFile(path, "utf8");
  } catch (err) {
    if ((err as NodeJS.ErrnoException).code === "ENOENT") return [];
    throw err;
  }
  const data = JSON.parse(text) as { rules?: unknown };
  if (!Array.isArray(data.rules)) throw new Error(`${path}: "rules" must be an array`);
  return data.rules.map((rule, i) => {
    if (typeof rule?.match !== "string" || typeof rule?.category !== "string") {
      throw new Error(`${path}: rule ${i} needs a string "match" and "category"`);
    }
    return { match: normalizePayee(rule.match), category: rule.category };
  });
}

export function categorize(payee: string, rules: Rule[]): string {
  const name = normalizePayee(payee);
  return rules.find((rule) => name.includes(rule.match))?.category ?? "";
}
EOF

put src/commands/import.ts <<'EOF'
import { readFile } from "node:fs/promises";
import { parseBankCsv } from "../importers/bankCsv.js";
import { transactionId } from "../ledger/id.js";
import { readLedger, writeLedger } from "../ledger/store.js";
import type { Transaction } from "../ledger/transaction.js";
import { categorize, loadRules } from "../rules.js";

export async function importCommand(file: string, args: string[]): Promise<string> {
  const [csvPath] = args;
  if (!csvPath) throw new Error("usage: ledgerline import <bank.csv>");
  const existing = await readLedger(file);
  const rules = await loadRules(file);
  const known = new Set(existing.map((tx) => tx.id));
  const rows = parseBankCsv(await readFile(csvPath, "utf8"));
  const added: Transaction[] = [];
  for (const row of rows) {
    const id = transactionId(row);
    if (known.has(id)) continue;
    known.add(id);
    added.push({ ...row, category: categorize(row.payee, rules), id });
  }
  if (added.length > 0) await writeLedger(file, [...existing, ...added]);
  return `imported ${added.length} of ${rows.length} rows`;
}
EOF

put README.md <<'EOF'
# ledgerline

A personal ledger kept in one plain-text file, managed from the command line.

## Install

```bash
npm install
npm run build
npm link        # puts `ledgerline` on your PATH
```

## Use

```bash
ledgerline add 2026-03-01 -12.50 "Bakery on Fifth" food
ledgerline import ~/Downloads/statement.csv
ledgerline list
ledgerline report --month 2026-03
```

The ledger lives in `~/.ledgerline/ledger.txt`. Set `LEDGERLINE_FILE` or pass
`--file <path>` to use another one.

## Importing bank statements

`import` reads the CSV export of a bank account. It needs the columns
`Booking Date` (MM/DD/YYYY), `Payee` and `Amount` (thousands separators are
allowed); other columns are ignored. Importing the same statement twice, or two
statements that overlap, adds each transaction only once.

## Category rules

Put a `.ledgerline.json` next to the ledger file to categorise imported
transactions. The first rule whose `match` text appears in the payee wins
(case and spacing are ignored):

```json
{
  "rules": [
    { "match": "bakery", "category": "food" },
    { "match": "city transit", "category": "transport" }
  ]
}
```
EOF

commit "Categorise imported transactions with rules from .ledgerline.json"

# --- commit 8 + tag v0.2.0 ----------------------------------------------------
put package.json <<'EOF'
{
  "name": "ledgerline",
  "version": "0.2.0",
  "description": "A plain-text personal ledger on the command line",
  "type": "module",
  "bin": {
    "ledgerline": "dist/src/cli.js"
  },
  "scripts": {
    "build": "tsc -p .",
    "test": "tsc -p . && node --test dist/test/*.test.js",
    "lint": "tsc -p . --noEmit"
  },
  "devDependencies": {
    "@types/node": "^22.10.0",
    "typescript": "^5.7.0"
  },
  "license": "MIT"
}
EOF

commit "Release 0.2.0"
tag v0.2.0 "ledgerline 0.2.0: bank CSV import and category rules"

# --- commit 9: atomic write ---------------------------------------------------
put src/ledger/store.ts <<'EOF'
import { mkdir, readFile, rename, writeFile } from "node:fs/promises";
import { homedir } from "node:os";
import { dirname, join } from "node:path";
import { parseLedger, serializeLedger } from "./format.js";
import type { Transaction } from "./transaction.js";

export function defaultLedgerPath(): string {
  return process.env.LEDGERLINE_FILE ?? join(homedir(), ".ledgerline", "ledger.txt");
}

export async function readLedger(path: string): Promise<Transaction[]> {
  try {
    return parseLedger(await readFile(path, "utf8"));
  } catch (err) {
    if ((err as NodeJS.ErrnoException).code === "ENOENT") return [];
    throw err;
  }
}

export async function writeLedger(path: string, txs: Transaction[]): Promise<void> {
  const sorted = [...txs].sort((a, b) => a.date.localeCompare(b.date));
  await mkdir(dirname(path), { recursive: true });
  const tmp = `${path}.tmp-${process.pid}`;
  await writeFile(tmp, serializeLedger(sorted), "utf8");
  await rename(tmp, path);
}
EOF

commit "Write the ledger through a temporary file and rename" "An interrupted write used to leave a truncated ledger behind."

# --- commit 10: report --json ---------------------------------------------------
put src/commands/report.ts <<'EOF'
import { formatCents } from "../money.js";
import { readLedger } from "../ledger/store.js";
import { totalsByCategory } from "../report/summary.js";

export async function reportCommand(file: string, args: string[]): Promise<string> {
  const monthIndex = args.indexOf("--month");
  const month = monthIndex >= 0 ? args[monthIndex + 1] : undefined;
  if (month !== undefined && !/^\d{4}-\d{2}$/.test(month)) throw new Error(`invalid month: ${month}`);
  const totals = totalsByCategory(await readLedger(file), month);
  if (args.includes("--json")) {
    return JSON.stringify(
      totals.map((t) => ({ category: t.category, total: formatCents(t.total), count: t.count })),
      null,
      2,
    );
  }
  if (totals.length === 0) return "no transactions";
  const width = Math.max(...totals.map((t) => t.category.length));
  return totals
    .map((t) => `${t.category.padEnd(width)}  ${formatCents(t.total).padStart(12)}  (${t.count})`)
    .join("\n");
}
EOF

put src/cli.ts <<'EOF'
#!/usr/bin/env node
import { addCommand } from "./commands/add.js";
import { importCommand } from "./commands/import.js";
import { listCommand } from "./commands/list.js";
import { reportCommand } from "./commands/report.js";
import { defaultLedgerPath } from "./ledger/store.js";

const HELP = `usage: ledgerline [--file <ledger>] <command> [args]

commands:
  add <date> <amount> <payee> [category]   add one transaction
  import <bank.csv>                        import a bank statement export
  list                                     print every transaction
  report [--month YYYY-MM] [--json]        totals per category
`;

type Command = (file: string, args: string[]) => Promise<string>;

const commands: Record<string, Command> = {
  add: addCommand,
  import: importCommand,
  list: listCommand,
  report: reportCommand,
};

async function main(argv: string[]): Promise<number> {
  const args = [...argv];
  let file = defaultLedgerPath();
  if (args[0] === "--file") {
    file = args[1] ?? "";
    args.splice(0, 2);
  }
  const name = args.shift();
  const command = name ? commands[name] : undefined;
  if (!command) {
    process.stdout.write(HELP);
    return name ? 2 : 0;
  }
  try {
    const output = await command(file, args);
    if (output) console.log(output);
    return 0;
  } catch (err) {
    console.error(`ledgerline: ${(err as Error).message}`);
    return 1;
  }
}

process.exitCode = await main(process.argv.slice(2));
EOF

commit "Add --json to the report command"
