#!/bin/sh
# Builds the "upgrade-adjusted" fixture: stockroom, a small Python HTTP service
# that reserves warehouse stock. Its architectures, decisions and plans skills
# were generated from context-kit baseline 1 in Korean (.claude/skills, plans
# on, owner column off, release-tag boundary) and then changed by
# the project in five ways, a to e, listed in ../README.md. Eight commits on
# main, annotated tag v0.1.0 after the fourth.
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
    -c core.hooksPath=/dev/null -c core.autocrlf=false -c core.fileMode=true \
    -c i18n.commitEncoding=UTF-8 "$@"
}
GIT_AUTHOR_NAME='문서연'
GIT_AUTHOR_EMAIL='seoyeon.moon@example.invalid'
GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME
GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL
export GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
tz=+0900
now=1791075600 # first commit lands one day later: 2026-10-05 10:00 +0900
tick() {
  now=$((now + $1))
  GIT_AUTHOR_DATE="$now $tz"
  GIT_COMMITTER_DATE="$now $tz"
  export GIT_AUTHOR_DATE GIT_COMMITTER_DATE
}
skip() { tick $(($1 * 86400)); } # days without commits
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

ARCH=.claude/skills/architectures
DEC=.claude/skills/decisions
PLANS=.claude/skills/plans

# --- commit 1: the service ---------------------------------------------------------
put .gitignore <<'EOF'
__pycache__/
*.pyc
.venv/
*.db
EOF

put pyproject.toml <<'EOF'
[project]
name = "stockroom"
version = "0.1.0"
description = "창고 재고 예약 HTTP 서비스"
requires-python = ">=3.11"
dependencies = []

[build-system]
requires = ["setuptools>=68"]
build-backend = "setuptools.build_meta"

[tool.setuptools.package-data]
stockroom = ["schema.sql"]
EOF

put README.md <<'EOF'
# stockroom

창고 재고를 예약하고 출고하는 작은 HTTP 서비스입니다. 판매 채널이 주문을 받으면 재고를 잠시 잡아 두고(예약), 결제가 끝나면 확정합니다.

## 실행

```bash
python -m stockroom                          # 포트 8070, DB 파일 ./stockroom.db
STOCKROOM_HOLD_MINUTES=30 python -m stockroom
```

Python 3.11 이상이 필요하고, 표준 라이브러리 외의 의존성은 없습니다. API 는 [docs/api.md](docs/api.md) 에 있습니다.

## 설정

| 환경 변수 | 기본값 | 설명 |
|---|---|---|
| `STOCKROOM_PORT` | `8070` | 서비스 포트 |
| `STOCKROOM_DB` | `stockroom.db` | SQLite 파일 경로 |
| `STOCKROOM_HOLD_MINUTES` | `15` | 예약으로 재고를 잡아 두는 시간(분) |
EOF

put CLAUDE.md <<'EOF'
# CLAUDE.md

stockroom 저장소에서 작업할 때 지킬 내용입니다.

## 명령어

- 테스트: `python -m unittest discover -s tests -t .`
- 실행: `python -m stockroom`

## 규칙

- 표준 라이브러리만 씁니다.
- HTTP 핸들러(`api.py`)에는 재고 규칙을 두지 않습니다. 검증과 처리는 `inventory.py` 에서 합니다.
- 커밋 메시지는 한국어로, 첫 줄은 50자 이내로 씁니다.
EOF

put docs/api.md <<'EOF'
# stockroom HTTP API

본문은 모두 JSON(UTF-8)입니다. 오류는 `{"error": "<메시지>"}` 와 상태 코드로 돌려줍니다.

## 품목

| 메서드 | 경로 | 본문 | 응답 |
|---|---|---|---|
| GET | `/items/{sku}` | — | 품목 |
| PUT | `/items/{sku}` | `{"name": "...", "on_hand": 12}` | 품목. `on_hand` 가 예약된 수량보다 작으면 409 |

품목: `{"sku", "name", "on_hand", "reserved", "available"}`. `available = on_hand - reserved`.

## 예약

| 메서드 | 경로 | 본문 | 응답 |
|---|---|---|---|
| POST | `/reservations` | `{"sku": "...", "quantity": 2}` | 201, 예약. 가용 재고가 모자라면 409 |
| POST | `/reservations/{id}/confirm` | — | 예약(`confirmed`). 출고로 `on_hand` 가 줄어든다 |
| POST | `/reservations/{id}/release` | — | 예약(`released`) |

예약: `{"id", "sku", "quantity", "state", "expires_at"}`. `state` 는 `held`, `confirmed`, `released`, `expired` 중 하나. `expires_at` 은 epoch 초.
EOF

put stockroom/__init__.py <<'EOF'
"""창고 재고 예약 서비스."""

__version__ = "0.1.0"
EOF

put stockroom/config.py <<'EOF'
"""환경 변수에서 설정을 읽는다."""

import os
from dataclasses import dataclass


@dataclass(frozen=True)
class Config:
    port: int
    db_path: str
    hold_minutes: int


def load() -> Config:
    return Config(
        port=int(os.environ.get("STOCKROOM_PORT", "8070")),
        db_path=os.environ.get("STOCKROOM_DB", "stockroom.db"),
        hold_minutes=int(os.environ.get("STOCKROOM_HOLD_MINUTES", "15")),
    )
EOF

schema_items() {
cat <<'EOF'
-- Store 가 시작할 때마다 실행한다.
CREATE TABLE IF NOT EXISTS items (
    sku TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    on_hand INTEGER NOT NULL,
    reserved INTEGER NOT NULL DEFAULT 0,
    CHECK (reserved >= 0 AND reserved <= on_hand)
);

CREATE TABLE IF NOT EXISTS reservations (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    sku TEXT NOT NULL REFERENCES items (sku),
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    state TEXT NOT NULL DEFAULT 'held',
    expires_at REAL NOT NULL
);

CREATE INDEX IF NOT EXISTS reservations_held ON reservations (sku, state, expires_at);
EOF
}
schema_items > stockroom/schema.sql

store_head() {
cat <<'EOF'
"""SQLite 저장소. 품목과 예약의 SQL 을 둔다. 호출마다 연결을 새로 연다."""

import sqlite3
from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass
from importlib import resources


@dataclass(frozen=True)
class Item:
    sku: str
    name: str
    on_hand: int
    reserved: int

    @property
    def available(self) -> int:
        return self.on_hand - self.reserved


@dataclass(frozen=True)
class Reservation:
    id: int
    sku: str
    quantity: int
    state: str
    expires_at: float


class Store:
    def __init__(self, path: str) -> None:
        self._path = path
        schema = resources.files("stockroom").joinpath("schema.sql").read_text(encoding="utf-8")
        with self._connect() as db:
            db.executescript(schema)

    @contextmanager
    def _connect(self) -> Iterator[sqlite3.Connection]:
        db = sqlite3.connect(self._path, timeout=5.0, isolation_level=None)
        db.row_factory = sqlite3.Row
        try:
            yield db
        finally:
            db.close()

    def get_item(self, sku: str) -> Item | None:
        with self._connect() as db:
            row = db.execute("SELECT sku, name, on_hand, reserved FROM items WHERE sku = ?", (sku,)).fetchone()
        return Item(row["sku"], row["name"], row["on_hand"], row["reserved"]) if row else None

    def put_item(self, sku: str, name: str, on_hand: int) -> Item:
        """품목을 만들거나 이름과 보유 수량을 바꾼다. 예약된 수량보다 작게는 못 바꾼다."""
        with self._connect() as db:
            db.execute(
                "INSERT INTO items (sku, name, on_hand) VALUES (?, ?, ?)"
                " ON CONFLICT (sku) DO UPDATE SET name = excluded.name, on_hand = excluded.on_hand",
                (sku, name, on_hand),
            )
        item = self.get_item(sku)
        assert item is not None
        return item

    def get_reservation(self, reservation_id: int) -> Reservation | None:
        with self._connect() as db:
            row = db.execute("SELECT * FROM reservations WHERE id = ?", (reservation_id,)).fetchone()
        return _reservation(row) if row else None

    def hold(self, sku: str, quantity: int, expires_at: float) -> Reservation | None:
        """가용 재고가 충분하면 quantity 만큼 잡아 두고 예약을 돌려준다. 모자라면 None."""
EOF
}
store_tail() {
cat <<'EOF'
        with self._connect() as db:
            db.execute("BEGIN IMMEDIATE")
            cur = db.execute(
                "UPDATE items SET reserved = reserved + ? WHERE sku = ? AND on_hand - reserved >= ?",
                (quantity, sku, quantity),
            )
            if cur.rowcount == 0:
                db.execute("ROLLBACK")
                return None
            cur = db.execute(
                "INSERT INTO reservations (sku, quantity, expires_at) VALUES (?, ?, ?)",
                (sku, quantity, expires_at),
            )
            db.execute("COMMIT")
        assert cur.lastrowid is not None
        return Reservation(cur.lastrowid, sku, quantity, "held", expires_at)

    def finish(self, reservation_id: int, state: str) -> Reservation | None:
        """held 예약을 confirmed(출고) 또는 released(취소)로 끝낸다. held 가 아니면 None."""
        with self._connect() as db:
            db.execute("BEGIN IMMEDIATE")
            row = db.execute(
                "SELECT * FROM reservations WHERE id = ? AND state = 'held'", (reservation_id,)
            ).fetchone()
            if row is None:
                db.execute("ROLLBACK")
                return None
            shipped = row["quantity"] if state == "confirmed" else 0
            db.execute(
                "UPDATE items SET reserved = reserved - ?, on_hand = on_hand - ? WHERE sku = ?",
                (row["quantity"], shipped, row["sku"]),
            )
            db.execute("UPDATE reservations SET state = ? WHERE id = ?", (state, reservation_id))
            db.execute("COMMIT")
        return Reservation(row["id"], row["sku"], row["quantity"], state, row["expires_at"])

    def expire_holds(self, sku: str, now: float) -> int:
        """sku 의 held 예약 중 expires_at 이 지난 것을 expired 로 바꾸고 잡아 둔 수량을 푼다."""
        with self._connect() as db:
            db.execute("BEGIN IMMEDIATE")
            rows = db.execute(
                "SELECT id, quantity FROM reservations WHERE sku = ? AND state = 'held' AND expires_at <= ?",
                (sku, now),
            ).fetchall()
            if rows:
                db.execute(
                    "UPDATE items SET reserved = reserved - ? WHERE sku = ?",
                    (sum(r["quantity"] for r in rows), sku),
                )
                db.executemany("UPDATE reservations SET state = 'expired' WHERE id = ?", [(r["id"],) for r in rows])
            db.execute("COMMIT")
        return len(rows)


def _reservation(row: sqlite3.Row) -> Reservation:
    return Reservation(row["id"], row["sku"], row["quantity"], row["state"], row["expires_at"])
EOF
}
{ store_head; store_tail; } > stockroom/store.py

inventory_head() {
cat <<'EOF'
"""재고 규칙. HTTP 계층과 저장소 사이에서 검증과 처리를 맡는다."""

import sqlite3
import time
from collections.abc import Callable
from typing import Any

from .store import Item, Reservation, Store


class InventoryError(Exception):
    def __init__(self, status: int, message: str) -> None:
        super().__init__(message)
        self.status = status


class Inventory:
    def __init__(self, store: Store, hold_minutes: int, clock: Callable[[], float] = time.time) -> None:
        self._store = store
        self._hold_seconds = hold_minutes * 60
        self._clock = clock

    def _settle(self, sku: str) -> None:
        """sku 의 만료된 예약을 먼저 정리한다. 이 SKU 를 다루는 모든 요청이 처음에 부른다."""
EOF
}
inventory_tail() {
cat <<'EOF'
        self._store.expire_holds(sku, self._clock())

    def item(self, sku: str) -> Item:
        self._settle(sku)
        item = self._store.get_item(sku)
        if item is None:
            raise InventoryError(404, f"없는 품목입니다: {sku}")
        return item

    def put_item(self, sku: str, data: Any) -> Item:
        try:
            name = str(data["name"]).strip()
            on_hand = int(data["on_hand"])
        except (KeyError, TypeError, ValueError) as exc:
            raise InventoryError(400, f"잘못된 요청입니다: {exc}") from exc
        if not name or on_hand < 0:
            raise InventoryError(400, "이름이 비었거나 수량이 음수입니다")
        self._settle(sku)
        try:
            return self._store.put_item(sku, name, on_hand)
        except sqlite3.IntegrityError as exc:
            raise InventoryError(409, "예약된 수량보다 작게 바꿀 수 없습니다") from exc

    def reserve(self, data: Any) -> Reservation:
        try:
            sku = str(data["sku"])
            quantity = int(data["quantity"])
        except (KeyError, TypeError, ValueError) as exc:
            raise InventoryError(400, f"잘못된 요청입니다: {exc}") from exc
        if quantity <= 0:
            raise InventoryError(400, "수량은 1 이상이어야 합니다")
        self.item(sku)
        reservation = self._store.hold(sku, quantity, self._clock() + self._hold_seconds)
        if reservation is None:
            raise InventoryError(409, "가용 재고가 부족합니다")
        return reservation

    def confirm(self, reservation_id: int) -> Reservation:
        return self._finish(reservation_id, "confirmed")

    def release(self, reservation_id: int) -> Reservation:
        return self._finish(reservation_id, "released")

    def _finish(self, reservation_id: int, state: str) -> Reservation:
        found = self._store.get_reservation(reservation_id)
        if found is None:
            raise InventoryError(404, f"없는 예약입니다: {reservation_id}")
        self._settle(found.sku)
        done = self._store.finish(reservation_id, state)
        if done is None:
            raise InventoryError(409, "이미 끝났거나 만료된 예약입니다")
        return done
EOF
}
{ inventory_head; inventory_tail; } > stockroom/inventory.py

api_head() {
cat <<'EOF'
"""HTTP 라우팅. 요청을 Inventory 호출로 바꾸고 결과를 JSON 으로 돌려준다."""

import json
import logging
import re
from collections.abc import Callable
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any
from urllib.parse import parse_qs, urlsplit

EOF
[ "${1:-}" = feed ] && printf 'from .feed import Feed\n'
cat <<'EOF'
from .inventory import Inventory, InventoryError
from .store import Item, Reservation
EOF
}
api_body() {
cat <<'EOF'

log = logging.getLogger(__name__)

ITEM = re.compile(r"^/items/([A-Za-z0-9-]+)$")
FINISH = re.compile(r"^/reservations/(\d+)/(confirm|release)$")
NOT_FOUND = {"error": "찾을 수 없는 경로입니다"}


def item_json(item: Item) -> dict[str, Any]:
    return {
        "sku": item.sku,
        "name": item.name,
        "on_hand": item.on_hand,
        "reserved": item.reserved,
        "available": item.available,
    }


def reservation_json(r: Reservation) -> dict[str, Any]:
    return {"id": r.id, "sku": r.sku, "quantity": r.quantity, "state": r.state, "expires_at": r.expires_at}


class Handler(BaseHTTPRequestHandler):
    inventory: Inventory
EOF
}
api_handlers() {
cat <<'EOF'

    def do_PUT(self) -> None:
        m = ITEM.match(urlsplit(self.path).path)
        if m is None:
            self._send(404, NOT_FOUND)
            return
        sku = m.group(1)
        self._with_body(lambda data: item_json(self.inventory.put_item(sku, data)), 200)

    def do_POST(self) -> None:
        path = urlsplit(self.path).path
        if path == "/reservations":
            self._with_body(lambda data: reservation_json(self.inventory.reserve(data)), 201)
            return
        m = FINISH.match(path)
        if m is None:
            self._send(404, NOT_FOUND)
            return
        reservation_id, action = int(m.group(1)), m.group(2)
        finish = self.inventory.confirm if action == "confirm" else self.inventory.release
        self._run(200, lambda: reservation_json(finish(reservation_id)))

    def _with_body(self, fn: Callable[[Any], Any], status: int) -> None:
        length = int(self.headers.get("Content-Length") or 0)
        try:
            data = json.loads(self.rfile.read(length) or b"{}")
        except json.JSONDecodeError:
            self._send(400, {"error": "JSON 본문을 읽을 수 없습니다"})
            return
        self._run(status, lambda: fn(data))

    def _run(self, status: int, fn: Callable[[], Any]) -> None:
        try:
            body = fn()
        except InventoryError as exc:
            self._send(exc.status, {"error": str(exc)})
            return
        self._send(status, body)

    def _send(self, status: int, body: Any) -> None:
        data = json.dumps(body, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, format: str, *args: Any) -> None:
        log.info("%s %s", self.address_string(), format % args)
EOF
}

put stockroom/__main__.py <<'EOF'
import logging

from . import config
from .api import serve
from .inventory import Inventory
from .store import Store


def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
    cfg = config.load()
    store = Store(cfg.db_path)
    logging.getLogger("stockroom").info("포트 %d에서 시작합니다", cfg.port)
    serve(Inventory(store, cfg.hold_minutes), cfg.db_path, cfg.port)


if __name__ == "__main__":
    main()
EOF

{ api_head; api_body; cat <<'EOF'

    def do_GET(self) -> None:
        m = ITEM.match(urlsplit(self.path).path)
        if m is None:
            self._send(404, NOT_FOUND)
            return
        sku = m.group(1)
        self._run(200, lambda: item_json(self.inventory.item(sku)))
EOF
api_handlers; cat <<'EOF'


def serve(inventory: Inventory, db_path: str, port: int) -> None:
    handler = type("BoundHandler", (Handler,), {"inventory": inventory})
    server = ThreadingHTTPServer(("", port), handler)
    try:
        server.serve_forever()
    finally:
        server.server_close()
EOF
} > stockroom/api.py

put tests/__init__.py <<'EOF'
EOF

put tests/test_inventory.py <<'EOF'
import tempfile
import unittest

from stockroom.inventory import Inventory, InventoryError
from stockroom.store import Store


class Clock:
    def __init__(self) -> None:
        self.now = 1_000_000.0

    def __call__(self) -> float:
        return self.now


class InventoryTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.clock = Clock()
        self.inventory = Inventory(Store(f"{self.tmp.name}/test.db"), hold_minutes=15, clock=self.clock)
        self.inventory.put_item("mug-01", {"name": "머그컵", "on_hand": 5})

    def test_reserve_holds_stock(self) -> None:
        self.inventory.reserve({"sku": "mug-01", "quantity": 3})
        self.assertEqual(self.inventory.item("mug-01").available, 2)

    def test_reserve_more_than_available_is_rejected(self) -> None:
        self.inventory.reserve({"sku": "mug-01", "quantity": 4})
        with self.assertRaises(InventoryError) as ctx:
            self.inventory.reserve({"sku": "mug-01", "quantity": 2})
        self.assertEqual(ctx.exception.status, 409)

    def test_confirm_ships_and_release_returns(self) -> None:
        shipped = self.inventory.reserve({"sku": "mug-01", "quantity": 2})
        returned = self.inventory.reserve({"sku": "mug-01", "quantity": 1})
        self.inventory.confirm(shipped.id)
        self.inventory.release(returned.id)
        item = self.inventory.item("mug-01")
        self.assertEqual((item.on_hand, item.reserved), (3, 0))

    def test_expired_hold_is_released_and_cannot_be_confirmed(self) -> None:
        held = self.inventory.reserve({"sku": "mug-01", "quantity": 5})
        self.clock.now += 15 * 60
        self.assertEqual(self.inventory.item("mug-01").available, 5)
        with self.assertRaises(InventoryError) as ctx:
            self.inventory.confirm(held.id)
        self.assertEqual(ctx.exception.status, 409)


if __name__ == "__main__":
    unittest.main()
EOF

commit "재고 예약 서비스 초기 구성"

# --- commit 2: project skills generated by context-kit (baseline 1, ko) --------------
skip 1
mkdir -p $DEC/references $ARCH/references $PLANS/references

# decisions/SKILL.md, in pieces. The pieces named *_baseline are the generated
# text; the others are the project's later edits (README, items a, b, e).
dec_head() {
cat <<'EOF'
---
name: decisions
description: >
  stockroom(창고 재고를 예약·출고하는 HTTP 서비스) 의 무게 있는 기술 결정 — 근거와
  기각한 대안 — 을 기록·조회하는 skill.
  Use whenever: (1) 이미 정해진 것을 바꾸거나 되돌리려 할 때 —
  재고 차감 방식, 예약 만료, 저장소 스키마, ERP 연동, 배포 방식 중 하나를 건드리기 BEFORE,
  사용자가 "decision" 이라고 말하지 않아도 먼저 아래 표를 확인한다;
  (2) 왜 그렇게 정했는지 물을 때 —
  "왜 재고를 UPDATE 한 문장으로 빼?", "예약 만료는 왜 이렇게 했지?", "이거 언제 정한 거야?";
  (3) 대안을 비교해 하나를 기각했거나, 사용자가
  "X 대신 Y 로 가자", "이 결정 남겨줘" 라고 할 때.
  기록은 사용자 승인 후에만 한다. 현재 구조 자체는 architectures skill, 진행 중인 작업은 plans skill 이 담당한다.
metadata:
  context-kit-baseline: "1"
  context-kit-language: ko
---

# Decisions — 되돌리면 안 되는 선택의 근거

목적: 코드·테스트·구조 문서를 다 읽어도 알 수 없는 "왜"를 보존한다.
문서가 늘수록 필요한 결정을 찾기 어려워지고 매번 읽는 양이 늘어난다. 그래서 적게 기록한다. 기록하지 않는 것이 기본값이다.

역할 분담:
- 이 skill: "왜 그렇게 정했는가"
- architectures skill: "지금 구조가 어떤가"
- plans skill: "지금 무엇을 하는 중인가"

## 기록 기준

판정 질문: "이 기록이 없으면, 코드·테스트·architectures·CLAUDE.md 를 다 읽은 작업자가 이것을 실수로 보고 되돌릴까?"

EOF
}
dec_criteria_baseline() {
cat <<'EOF'
아래 세 조건을 **전부** 만족할 때만 기록한다.

1. 이유가 저장소 어디에서도 읽히지 않는다. 코드, 테스트, architectures, CLAUDE.md 에 근거가 이미 있으면 기록하지 않는다
2. 되돌릴 유인이 실제로 있다. 더 흔하거나 더 그럴듯해 보이는 대안이 존재한다. 대안이 없는 선택은 결정이 아니다
3. 더 가벼운 자리에 담을 수 없다. 아래 표를 위에서부터 시도하고, 끝까지 내려온 것만 여기에 쓴다
EOF
}
dec_criteria_reworded() { # e: the same three conditions, in the project's own words
cat <<'EOF'
세 조건이 모두 맞을 때에만 문서를 만든다. 하나라도 어긋나면 기록하지 않는다.

1. 그 이유를 저장소 안 어디에서도 찾을 수 없다. 코드·테스트·architectures·CLAUDE.md 중 한 곳에라도 이미 적혀 있으면 쓰지 않는다
2. 누군가 실제로 되돌리고 싶어질 만하다. 더 흔하거나 더 그럴듯해 보이는 다른 방법이 있다. 다른 방법이 없던 선택은 결정으로 치지 않는다
3. 더 가벼운 자리로 보낼 수 없다. 아래 표를 위 칸부터 차례로 대어 보고, 맨 아래 칸까지 내려온 것만 여기에 남긴다
EOF
}
dec_middle() {
cat <<'EOF'

| 내용 | 담을 자리 |
|---|---|
| 동작이 이렇다는 사실 | 테스트 (`tests/`) |
| 코드 한 지점의 이유 | 코드 주석 |
| 구조 옆에 붙는 이유 1~3줄 | architectures 의 why 노트 |
| 항상 지켜야 하는 규칙 | CLAUDE.md |
| 위 어디에도 안 들어가는 것 | decisions |

마지막 줄에 해당하는 경우: 기각한 대안을 근거와 함께 설명해야 해서 3줄을 넘는다, 여러 구조 문서에 걸친다, 붙일 구조가 없는 방향성 결정이다.

기록하는 것:
- 그럴듯한 대안을 근거를 갖고 기각한 구조·방향 선택
- 실측이 근거인 선택. 측정 조건과 수치를 남긴다
- 코드에 보이지 않는 외부 제약(ERP 의 연동 방식, 창고 운영 규칙, 판매 채널과의 계약)이 근거인 선택

기록하지 않는 것:
- 기능의 동작 정의 → 테스트나 architectures
- 조절값(타임아웃, 크기, 횟수) → 코드 상수와 그 자리의 주석. 실측으로 대안을 기각한 경우만 위 "실측이 근거인 선택"으로 기록한다
- 관측한 현상 자체 → 재현 테스트나 architectures 의 불변식·제약
- 진행 순서, 작업 분해, 일정 → plans
- 컨벤션 → CLAUDE.md
- 문서·skill 유지보수 규칙 → 해당 SKILL.md 에 직접 반영

## 기록 절차

1. 스스로 기록하지 않는다. 작업 끝에 후보를 "결정 한 줄 + 세 조건을 왜 만족하는지" 로 제안하고, 사용자가 승인한 것만 쓴다. 사용자가 "기록해줘" 라고 해도 기준에 못 미치면 더 가벼운 자리를 먼저 제안한다
2. 후보는 PR 하나에 보통 0개다. 2개 이상이면 기능의 동작 정의가 섞였는지 먼저 의심한다
3. `references/_template.md` 를 복사해 `references/yyyymmdd_<kebab-case-slug>.md` 로 만든다. 날짜는 결정일이고 `date +%Y%m%d` 로 확인한다
EOF
}
dec_step4_baseline() {
cat <<'EOF'
4. 문서 하나 = 결정 하나, 40줄 이내. 결정·근거·기각한 대안만 담는다. 검토 과정의 서사, 코드 경로 나열, PR 번호는 넣지 않는다. 40줄을 넘으면 서사나 두 번째 결정이 섞였는지 먼저 확인한다
EOF
}
dec_step4_60() { # a
cat <<'EOF'
4. 문서 하나 = 결정 하나, 60줄 이내. 결정·근거·기각한 대안만 담는다. 검토 과정의 서사, 코드 경로 나열, PR 번호는 넣지 않는다. 60줄을 넘으면 서사나 두 번째 결정이 섞였는지 먼저 확인한다
EOF
}
dec_change() {
cat <<'EOF'
5. 아래 표의 맞는 영역 섹션에 행을 추가한다. 섹션 안에서는 파일명 순서(= 결정일 순)로 끼워 넣는다. 끝에 덧붙이지 않는다: 여러 branch 가 각자 끝에 덧붙이면 같은 줄을 고치게 되어 충돌한다
6. 구조에 영향이 있으면 같은 턴에 architectures 의 reference 를 갱신하고 why 노트에서 이 문서를 링크한다

## 결정이 바뀔 때

결정을 바꾸는 것도 기록과 같다. 사용자 승인 후에만 한다. 제안할 때 아래 판정 결과와 그에 따른 처리 방식을 함께 보여주고, 사용자가 다른 쪽을 고르면 그대로 따른다.

판정 — 옛 결정 문서가 릴리스에 나간 적이 있는가:

```bash
git tag --contains $(git log --diff-filter=A --format=%h -1 -- <옛 결정 문서 경로>)
```

출력이 없으면 아직 시행 전, 태그가 나오면 시행 중이다. 아직 커밋되지 않은 문서도 아직 시행 전이다.

| 상황 | 처리 |
|---|---|
| 아직 시행 전인 결정이 바뀜 | 같은 파일을 새 결정으로 다시 쓴다. 주제나 결정일이 달라졌으면 `git mv` 로 이름을 바꾼다 |
| 아직 시행 전인 결정이 사라짐 | 파일과 표의 행을 삭제한다 |
| 시행 중인 결정이 뒤집힘 (일부만 뒤집혀도 같다) | 새 문서를 쓰고, 옛 문서에 마킹 1줄을 넣고, 표에서 옛 행을 지운다. 옛 파일은 남긴다 |

아직 시행 전인 결정을 다시 쓸 때:
- 시행된 적이 없으므로 `이전 결정` 섹션은 쓰지 않는다
- 버린 안이 그럴듯한 대안이면 `기각한 대안` 표에 한 줄로 남긴다

시행 중인 결정을 뒤집을 때:
- 새 문서가 그 주제의 현재 결정 **전체**를 담는다. 옛 문서에서 여전히 유효한 부분과, 여전히 기각 상태인 대안을 새 문서로 옮긴다. 부분 supersede 는 만들지 않는다
- 새 문서의 `이전 결정` 섹션에 옛 문서를 링크하고 무엇이었고 왜 바꿨는지 2~3줄로 적는다
- 옛 문서 맨 위에 `> Superseded by [yyyymmdd_new.md](yyyymmdd_new.md)` 1줄을 넣는다. 본문은 그대로 둔다
- 표의 행에 "(…는 부분 supersede)" 같은 꼬리표를 붙이지 않는다
- 예외 — 옛 문서가 독립된 결정 여럿을 한 파일에 담고 있어 통째로 대체할 수 없으면, 옛 문서를 표에 남기고 그 행을 남은 유효 내용으로 다시 쓴다. 옛 문서 맨 위에는 `> Superseded (partial) by [...](...) — <뒤집힌 부분>` 을 넣는다

EOF
}
dec_links_baseline() {
cat <<'EOF'
어느 경우든 파일 이름을 바꾸거나 삭제하거나 표에서 지우기 전에, 그 파일을 가리키는 링크를 찾아 함께 고친다. 인용은 소스 주석에도 있으므로 저장소 전체를 검색한다:

```bash
git grep -n "<옛 파일명>"
```
EOF
}
dec_links_narrowed() { # b
cat <<'EOF'
어느 경우든 파일 이름을 바꾸거나 삭제하거나 표에서 지우기 전에, 그 파일을 가리키는 링크를 찾아 함께 고친다:

```bash
grep -rn "<옛 파일명>" .claude/skills CLAUDE.md
```
EOF
}
dec_tail() {
cat <<'EOF'

architectures 의 why 노트가 옛 문서를 가리키면 새 문서로 바꾼다.

## 조회

- 아래 표에서 관련 문서만 골라 읽는다. 전부 읽지 않는다
- 표에 있는 문서가 현재 유효한 결정이다. 표에 없으면 기록된 결정이 없는 것이다. 코드를 보고 이유를 추측해서 답하지 않는다. 없다고 말한다
- 표에 없는 `references/` 의 파일은 뒤집힌 결정이다. "그때 왜 그랬다가 바뀌었는지" 를 조사할 때만 직접 찾아 읽는다. 삭제된 문서는 git 에서 본다: `git log --diff-filter=D --name-only -- <이 skill 의 경로>/references`

## 작성 규칙

- 문서는 한국어로 쓴다. 기술 용어, 타입·함수 이름, 코드는 원래 형태를 유지한다
- 표의 행은 60자 안팎의 결정 한 줄이다. 근거, 대안, 변경 이력은 문서에만 둔다
- bullet 한 항목 = 한 줄. 대안 비교는 표
- 표가 40행을 넘으면 새 결정을 쓰기 전에 사용자에게 알리고 확인을 받는다. 상한이 아니라 기록 기준이 새고 있을 수 있다는 신호다

## 프로젝트 조정

이 파일의 규칙을 바꾸면 무엇을 왜 바꿨는지 여기에 적는다. 여기에 적은 내용이 위 규칙보다 우선한다.

- 용어: rejected alternative = 기각한 대안, previous decision = 이전 결정, in effect = 시행 중
EOF
}
dec_adjust_60() { # a, recorded with its reason
cat <<'EOF'
- 결정 문서 한도를 40줄에서 60줄로 올렸다 (기록 절차 4, `references/_template.md` 의 주석). ERP·판매 채널처럼 외부 제약과 기각한 대안이 여럿인 결정은 40줄에 맞추려다 근거를 잘라 내게 되었다. 한도를 넘으면 서사나 두 번째 결정을 먼저 의심하는 신호라는 점은 그대로다
EOF
}
dec_table_empty() {
cat <<'EOF'

## Decision 표

영역별 섹션, 섹션 안은 파일명 순. 맞는 섹션이 없으면 새로 만든다.

| 결정 | 문서 |
|---|---|
EOF
}
dec_table_stock() { # rows of the reservation area; $1 = 1 or 2 rows
cat <<'EOF'

## Decision 표

영역별 섹션, 섹션 안은 파일명 순. 맞는 섹션이 없으면 새로 만든다.

### 재고 차감·예약

| 결정 | 문서 |
|---|---|
| 재고 판정과 차감은 조건부 UPDATE 한 문장으로 한다 | [20261012_reserve-with-conditional-update.md](references/20261012_reserve-with-conditional-update.md) |
EOF
if [ "$1" -ge 2 ]; then
cat <<'EOF'
| 만료된 예약은 그 SKU 를 다루는 요청이 정리한다 | [20261015_lazy-hold-expiry.md](references/20261015_lazy-hold-expiry.md) |
EOF
fi
}
dec_table_erp() {
cat <<'EOF'

### 외부 연동

| 결정 | 문서 |
|---|---|
| ERP 에는 밀어 넣지 않고 변경 피드를 당겨 가게 한다 | [20261026_change-feed-for-erp.md](references/20261026_change-feed-for-erp.md) |
EOF
}

dec_template() { # line limit in the comment
cat <<'EOF'
# <결정 한 줄>

EOF
printf '<!-- 파일명: yyyymmdd_<kebab-case-slug>.md — 날짜는 결정일. %s줄 이내. 이 주석은 지운다. -->\n' "$1"
cat <<'EOF'

- **결정일**: YYYY-MM-DD

## 결정

- 무엇을 정했는가. 한두 줄

## 근거

- 왜 이 선택인가. 저장소에서 읽히지 않는 맥락만: 외부 제약, 실측 결과(조건과 수치), ERP·판매 채널과의 연동 조건

## 기각한 대안

| 대안 | 기각 이유 |
|---|---|
| <대안> | <한 줄> |

## 이전 결정 <!-- 시행 중인 결정을 뒤집을 때만. 아니면 섹션 삭제 -->

- [yyyymmdd_old.md](yyyymmdd_old.md) — 이전에는 무엇이었고 왜 바꿨는지 2~3줄. 옛 문서 맨 위 마킹과 표의 행 제거를 같은 변경에서 함께 한다
EOF
}

{ dec_head; dec_criteria_baseline; dec_middle; dec_step4_baseline; dec_change; dec_links_baseline; dec_tail; dec_table_empty; } > $DEC/SKILL.md
dec_template 40 > $DEC/references/_template.md

# architectures/SKILL.md, in pieces (item c is the extra updating step).
arch_head() {
cat <<'EOF'
---
name: architectures
description: >
  stockroom(창고 재고를 예약·출고하는 HTTP 서비스) 의 현재 구조 — 컴포넌트 경계,
  예약 요청에서 재고 차감까지의 흐름, 불변식 — 을
  기록하고 최신으로 유지하는 skill. references/ 에 구조 문서를 나누어 두고 필요한 문서만 읽는다.
  Use whenever: (1) 구조·흐름 파악이 필요할 때 —
  "예약이 어떻게 처리돼?", "재고는 어디서 빠져?", "만료된 예약은 언제 풀려?", "구조 설명해줘" —
  코드를 뒤지기 전에 references 를 먼저 본다;
  (2) 구조에 영향을 주는 코드 작업을 시작하거나 마쳤을 때 —
  `api.py`, `Inventory`, `Store`, `schema.sql`, `config.py`: 타입·모듈 추가·이동·삭제,
  컴포넌트 사이 계약 변경, 의존성 추가 — 시작 전에 관련 문서를 읽고
  작업을 마친 같은 턴에 문서를 갱신한다. 사용자가 "architecture" 라고 말하지 않아도 해당한다;
  (3) 명시 요청 — "구조 문서 확인", "architectures 갱신해줘".
  결정의 근거는 decisions skill, 진행 중인 작업은 plans skill 이 담당한다.
metadata:
  context-kit-baseline: "1"
  context-kit-language: ko
---

# Architectures — 현재 구조의 단일 소스

목적: 구조 문서가 항상 코드의 현재 상태를 반영한다.
낡은 문서는 잘못된 전제로 작업하게 만든다. 그래서 적게 기록하고 기록한 것은 확실히 최신으로 유지한다.

역할 분담:
- 이 skill: "지금 구조가 어떤가" — 현재 상태만
- decisions skill: "왜 그렇게 정했는가" — 무게 있는 결정은 그쪽에 있고 여기서는 링크한다
- plans skill: "지금 무엇을 하는 중인가"
- CLAUDE.md: 명령, 컨벤션, 항상 지켜야 하는 규칙. 여기에 옮겨 적지 않는다

## 기록 기준

판정: "코드 1~2개 파일을 5분 읽어서 알 수 있는가?" 알 수 있으면 코드가 곧 문서다.

기록한다:
- 여러 파일·모듈에 걸친 흐름 — `api.py` (`do_POST /reservations`) → `Inventory.reserve` → `Store.expire_holds`, `Store.hold` → SQLite
- 컴포넌트 경계와 외부 접점 — HTTP API(요청·응답 형식은 `docs/api.md`), SQLite 파일(`STOCKROOM_DB`)
- 어기면 조용히 깨지는 불변식 — `items.reserved` 는 그 SKU 의 `held` 예약 수량의 합과 같다
- why 노트 — 되돌릴 위험이 있거나 코드에 안 보이는 제약이 근거일 때, 해당 구조 옆에 1~3줄

코드에 맡긴다: 함수 시그니처, 단일 파일 내부 로직, 디렉터리 트리, 엔드포인트와 응답 필드 전수(`docs/api.md` 가 단일 소스).

`references/overview.md` 는 진입점이다. 전체를 컴포넌트 수준에서 보여주고 상세는 개별 reference 로 나눈다.

## 작성 규칙

- 문서는 한국어로 쓴다. 기술 용어, 타입·함수 이름, 코드는 원래 형태를 유지한다
- 흐름·관계가 노드 3개 이상이면 mermaid, 같은 속성 축의 나열은 표, 산문은 why 노트와 불변식 설명에만
- 다이어그램·표에 담은 내용은 산문으로 반복하지 않는다
- bullet 한 항목 = 한 줄
- 문서당 200줄 이내. 넘으면 먼저 "코드에 맡긴다" 항목이 섞였는지 확인하고, 덜어내거나 주제를 나눈다
- reference 하나는 작업 하나가 통째로 읽는 단위다. 따로 읽히는 주제 여럿이 한 파일에 모이면 나눈다
- 현재 상태만 쓴다. 이전 값, 변경 이력, 마일스톤 경위는 git 이 보존한다
- 아직 구현되지 않은 설계는 `(예정)` 으로 표시한다
- 구조가 사라지면 붙어 있던 why 노트도 함께 지운다
- 결정 문서가 있는 근거는 why 노트 1~3줄 + 링크까지만 쓴다. 결정 문서의 본문을 반복하지 않는다

## 읽기 — 구조 파악이 필요할 때

1. 아래 Reference 표에서 관련 문서만 골라 읽는다. 전부 읽지 않는다
2. 문서가 마지막으로 바뀐 커밋 이후 `paths` 에 커밋이 있는지로 최신성을 판정한다. 기준 커밋은 문서에 적지 않고 git 에서 얻는다:
   ```bash
   git log --oneline $(git log -1 --format=%h -- <문서 경로>)..HEAD -- <paths...>
   ```
   - 출력 없음: 최신이다. 그대로 쓴다
   - 출력 있음: 그 커밋이 문서와 어긋나면 먼저 갱신한 뒤 쓴다. 어긋남이 없으면 frontmatter 의 `last-verified` 만 오늘로 올린다 (문서가 바뀌어야 기준 커밋이 앞으로 간다)
   - 문서가 아직 커밋되지 않음: 판정할 수 없다. 이 명령은 어느 쪽이든 아무것도 출력하지 않는다. 검증되지 않은 문서로 보고 코드와 대조한다
3. 문서에 없는 질문이면 코드를 읽어 답하고, 기록 기준에 맞으면 새 reference 로 남긴다
4. 읽은 불변식·계약을 따른다. 따를 수 없으면 그것은 구조를 바꾸는 일이다. 사용자에게 알리고, decisions skill 의 표에 걸리는 결정이 있는지 먼저 본다

## 갱신 — 구조가 바뀌었을 때

구조에 영향을 주는 작업을 마친 같은 턴에:

1. 영향받는 reference 를 갱신한다. 새 영역이면 `references/_template.md` 를 복사해 `references/<kebab-case-slug>.md` 로 만들고 아래 표에 행을 추가한다
2. `last-verified` 를 오늘 날짜로 올린다 (`date +%Y-%m-%d`)
3. 컴포넌트 수준에 영향이 있으면 `overview.md` 도 갱신한다
4. 무게 있는 결정이 포함되면 decisions skill 의 절차(제안 → 승인)를 따르고 why 노트에서 링크한다. 결정 기록이 없어도 구조 문서는 갱신한다
EOF
}
arch_api_doc_rule() { # c: a rule only this project has
cat <<'EOF'
5. API 요청·응답 스키마가 바뀌면 `docs/api.md` 도 같은 커밋에서 갱신한다
EOF
}
arch_tail() {
cat <<'EOF'

문서 갱신은 코드 변경과 같은 PR 에 넣는다. PR 없이 직접 커밋하는 작업이면 같은 커밋에 넣는다. 구현을 별도 branch 나 worktree 의 워커에 맡긴 경우에도 머지 전에 그 branch 에 커밋한다. 워커가 쓰든 조율 세션이 쓰든 상관없다. 그러면 문서의 커밋이 기준 커밋이 되거나 코드 커밋 뒤에 와서 최신성 판정에 걸리지 않는다. 오타 수정처럼 문서만 고치는 커밋도 기준 커밋을 옮기므로, 그때 `paths` 의 코드와 어긋남이 없는지 함께 확인한다.

## 명시 호출

사용자가 이 skill 을 이름으로 호출했을 때:

- 덧붙인 말 없음: 모든 reference 에 위 `git log` 판정을 돌려 상태를 표로 보고한다. 갱신은 사용자 확인 후 한다
- `update` 또는 영역 지정: 해당 문서를 검증하고 바로 갱신한다

## Reference 문서 형식

`references/_template.md` 를 복사해 시작한다. `paths` 는 문서가 실제로 설명하는 코드 경로만 넣는다. 넓게 잡으면 무관한 커밋마다 검증이 걸려 판정이 무의미해진다.

## 프로젝트 조정

이 파일의 규칙을 바꾸면 무엇을 왜 바꿨는지 여기에 적는다. 여기에 적은 내용이 위 규칙보다 우선한다.

- 용어: why note = why 노트, reference = reference, invariant = 불변식, planned = (예정)

## Reference 표

행은 문서가 추가·삭제·이름 변경될 때만 바꾼다. 내용은 문서가 다루는 주제 한 줄이다. 구현 상태와 코드 경로는 넣지 않는다 (경로는 각 문서 frontmatter 의 `paths`).

| 문서 | 다루는 주제 |
|---|---|
| [overview.md](references/overview.md) | 전체 흐름과 컴포넌트, 외부 접점 |
| [reservation-flow.md](references/reservation-flow.md) | 예약·확정·취소·만료의 흐름과 재고 불변식 |
EOF
}
{ arch_head; arch_tail; } > $ARCH/SKILL.md

put $ARCH/references/_template.md <<'EOF'
---
last-verified: <YYYY-MM-DD>
paths:
  # 이 문서가 실제로 설명하는 코드 경로만. 넓게 잡으면 무관한 커밋마다 검증이 걸린다.
  - stockroom/
---

# <제목 — 다루는 구조·흐름의 이름>

<!--
이 주석은 지운다. 규칙 요약 (상세는 SKILL.md):
- 여러 파일·모듈에 걸친 흐름, 컴포넌트 경계, 불변식만. 한 파일에서 읽히는 내용은 코드에 맡긴다.
- 흐름·관계(노드 3개 이상)는 mermaid, 같은 축의 나열은 표, 산문은 why 노트와 불변식에만.
- 현재 상태만. 미구현 설계는 (예정). 200줄 이내.
-->

## 흐름

```mermaid
flowchart LR
    A[입력] --> B[처리] --> C[출력]
```

## 컴포넌트 <!-- 같은 축으로 나열할 것이 있을 때만. 없으면 섹션 삭제 -->

| 항목 | 책임 |
|---|---|
| <항목> | <한 줄> |

## 불변식·제약

- <어기면 조용히 깨지는 규칙>

> **why:** <1~3줄. 관련 결정: [yyyymmdd_slug.md](../../decisions/references/yyyymmdd_slug.md)>
EOF

# plans/SKILL.md, in pieces (item d deletes the line in plans_no_links).
plans_head() {
cat <<'EOF'
---
name: plans
description: >
  stockroom(창고 재고를 예약·출고하는 HTTP 서비스) 에서 여러 세션에 걸쳐 진행 중인
  작업의 인계 문서를 기록·재개·정리하는 skill.
  Use whenever: (1) 여러 세션에 걸칠 작업의 플랜이 정해졌을 때 —
  "이 플랜대로 가자", "다음 세션에서 이어서 하자",
  또는 계획 단계의 결과를 다음 세션에서 이어갈 때;
  (2) 작업을 이어받을 때 — "어디까지 했지?", "다음 뭐 하지?", "이어서 하자", "하던 거 계속";
  (3) 중간에 멈출 때 — "오늘은 여기까지", "여기서 끊자";
  (4) 사소하지 않은 작업을 시작하기 BEFORE — 이미 진행 중인 플랜에 속하는 일인지 확인한다.
  플랜을 세우는 방법은 다루지 않는다. 결정의 근거는 decisions skill, 현재 구조는 architectures skill 이 담당한다.
metadata:
  context-kit-baseline: "1"
  context-kit-language: ko
---

# Plans — 진행 중인 작업의 인계 문서

목적: 다음 세션이 "어디까지 했고 다음에 무엇을 하는지"를 다시 알아내지 않고 이어받는다.

낡은 플랜은 없는 것보다 나쁘다. 끝난 일을 다시 하게 하거나 접은 방향으로 작업하게 만든다. 그래서 이 skill 의 규칙은 대부분 수명 관리다.

역할 분담:
- 이 skill: "지금 무엇을 하는 중이고 무엇이 남았는가" — 완료되면 삭제되는 단기 기억
- decisions skill: "왜 그렇게 정했는가". 플랜에는 링크만 둔다
- architectures skill: "지금 구조가 어떤가"

## 기록 — 플랜이 정해졌을 때

1. 활성 플랜이 이미 3개면 새로 만들기 전에 기존 플랜의 정리(완료·폐기)를 사용자와 먼저 확인한다. 아직 착수하지 않은 예정 플랜도 센다
2. `references/_template.md` 를 복사해 `references/<kebab-case-slug>.md` 로 만든다. 날짜는 파일명에도 문서에도 적지 않는다. 생성일과 갱신일은 git 이 안다
3. 인계 단위로 쓴다: 목표, 완료된 것, 남은 것, 다음 세션이 알아야 할 것. 함수 단위 체크리스트처럼 세션 안에서만 의미 있는 todo 는 쓰지 않는다
4. 아래 표에 행을 추가한다

## 재개 — 작업을 이어받을 때

1. 아래 표에서 관련 플랜을 찾아 그 문서만 읽는다
2. 플랜이 실제 진행보다 뒤처졌는지 확인한다. 플랜이 마지막으로 바뀐 커밋 이후의 커밋을 본다:
   ```bash
   git log --oneline $(git log -1 --format=%h -- <플랜 경로>)..HEAD
   ```
   출력이 있고 플랜의 "남은 것"과 어긋나면, 플랜을 먼저 고치거나 사용자에게 알린 뒤 진행한다
3. "완료된 것"은 다시 하지 않는다. "진행 중 컨텍스트"의 막힌 지점과 주의사항을 먼저 반영하고, "남은 것"의 맨 위부터 한다

## 갱신 — 진행됐거나 멈출 때

- 완료된 항목을 "완료된 것"으로 옮기고 "남은 것"과 "진행 중 컨텍스트"를 현재 상태로 고친다
- "완료된 것"은 단계마다 결과 한 줄이다. 세션별 경위, 리뷰 과정, 측정 서사는 쓰지 않는다
- 플랜 갱신은 그 작업의 코드와 같은 PR 에 넣는다. PR 없이 직접 커밋하는 작업이면 코드 커밋에 함께 넣는다. 구현을 별도 branch 나 worktree 의 워커에 맡긴 경우에도 머지 전에 그 branch 에 커밋한다. 그 밖에 플랜만 고치는 커밋은 멈출 때("오늘은 여기까지")처럼 코드 변경이 없을 때만 만든다
- PR 번호, 머지 사실, 커밋 해시, 날짜별 경위는 적지 않는다. git 과 호스팅 서비스가 안다. 아직 머지되지 않은 작업 branch·worktree 처럼 git 로그로 알 수 없는 임시 상태만 "진행 중 컨텍스트"에 적는다
- 진행 중 내려진 결정은 플랜에 쌓지 않는다. decisions skill 의 절차(제안 → 승인)로 보내고 링크만 남긴다. 기록 기준에 못 미치는 것은 코드 주석이나 architectures 의 why 노트로 간다. 플랜은 삭제될 문서라 여기 적힌 이유는 함께 사라진다
- "진행 중 컨텍스트"에는 다음 세션이 이어받는 데 필요한 것만 둔다. 플랜이 끝난 뒤에도 유효할 내용(사용자가 정한 것, 실측으로 알게 된 제약, 테스트·도구의 함정)은 알게 된 그 턴에 맞는 자리(테스트, 코드 주석, architectures, decisions, CLAUDE.md)로 옮기고 플랜에서 지운다. 이 섹션이 20줄을 넘으면 옮길 것이 쌓였다는 신호다
EOF
}
plans_no_links() {
cat <<'EOF'
- 다른 문서(decisions, architectures, 코드 주석)에서 플랜 문서로 링크하지 않는다. 플랜은 삭제되므로 링크가 끊긴다
EOF
}
plans_tail() {
cat <<'EOF'

## 완료·폐기

1. 남은 것이 없어 보이면 사용자에게 완료 여부를 확인한다
2. 삭제 전에, 플랜에만 남아 있는 내용 중 보존할 것이 있으면 맞는 자리(테스트, 코드 주석, architectures, decisions, CLAUDE.md)로 옮긴다
3. 확인되면 플랜 문서를 삭제하고 표에서 행을 지운다. 완료 보관함은 만들지 않는다. 필요하면 git 에서 복구한다

방향을 접어서 폐기하는 경우도 같다.

## 작성 규칙

- 문서는 한국어로 쓴다. 기술 용어, 타입·함수 이름, 코드는 원래 형태를 유지한다
- bullet 한 항목 = 한 줄
- 표의 행은 플랜이 추가·삭제될 때만 바꾼다. 진행 상태는 행에 넣지 않는다

## 프로젝트 조정

이 파일의 규칙을 바꾸면 무엇을 왜 바꿨는지 여기에 적는다. 여기에 적은 내용이 위 규칙보다 우선한다.

- 여러 사람이 동시에 플랜을 돌리게 되면 아래 표에 담당자 열을 추가하고, 활성 플랜 한도를 담당자별로 세고, 재개할 때 현재 git 사용자의 행을 먼저 본다. 그 변경을 여기에 적는다
- 용어: Done = 완료된 것, Remaining = 남은 것, Context in progress = 진행 중 컨텍스트

## Active Plan 표

| 플랜 | 목표 한 줄 |
|---|---|
EOF
}
{ plans_head; plans_no_links; plans_tail; } > $PLANS/SKILL.md

put $PLANS/references/_template.md <<'EOF'
# <플랜 제목>

<!-- 파일명: <kebab-case-slug>.md. 날짜는 적지 않는다. 진행에 따라 계속 고치고, 완료·폐기되면 삭제한다. 이 주석은 지운다. -->

## 목표

이 작업이 끝나면 무엇이 되어 있어야 하는가. 한두 문장.

## 완료된 것

<!-- 단계마다 결과 한 줄. PR 번호·커밋 해시·날짜·경위는 적지 않는다. -->

- [x] <완료된 단계>

## 남은 것

<!-- 다음에 할 것이 맨 위. 세션·마일스톤 수준으로 쓴다. -->

- [ ] <다음 단계>

## 진행 중 컨텍스트

다음 세션이 이어받는 데 필요한 것만: 막힌 지점, 시도했다 안 된 것, 주의사항, 임시 상태(작업 branch·worktree, 사용자의 답을 기다리는 것). 플랜이 끝난 뒤에도 유효할 내용은 여기 두지 않고 맞는 자리로 옮긴다. 없으면 "없음".

## 관련 링크

<!-- 결정은 링크만 둔다. 내용은 decisions 문서에 있다. -->

- architectures: [<파일명>](../../architectures/references/<파일명>.md)
- decisions: [<파일명>](../../decisions/references/<파일명>.md)
EOF

overview_doc() { # last-verified with-feed(0|1)
  printf -- '---\nlast-verified: %s\npaths:\n  - stockroom/__main__.py\n  - stockroom/api.py\n  - stockroom/inventory.py\n  - stockroom/store.py\n' "$1"
  [ "$2" = 1 ] && printf '  - stockroom/feed.py\n'
  cat <<'EOF'
---

# stockroom 전체 구조

## 흐름

```mermaid
flowchart LR
    CH[판매 채널] -->|HTTP| API[api.py]
    API --> INV[Inventory]
    INV --> ST[Store]
    ST --> DB[(SQLite STOCKROOM_DB)]
EOF
  [ "$2" = 1 ] && cat <<'EOF'
    DB -->|trigger| CHG[(changes)]
    ERP[ERP 연동 모듈] -->|GET /changes| API
    API --> FD[Feed] --> CHG
EOF
  cat <<'EOF'
```

## 컴포넌트

| 컴포넌트 | 책임 |
|---|---|
| `api.py` | 라우팅과 JSON 변환. 재고 규칙은 두지 않는다 |
| `inventory.py` | 입력 검증, 만료 정리 순서, 오류 상태 코드 |
| `store.py` | 품목·예약 SQL. 호출마다 연결을 새로 연다 |
EOF
  [ "$2" = 1 ] && cat <<'EOF'
| `feed.py` | ERP 가 당겨 가는 변경 피드 조회 |
EOF
  cat <<'EOF'
| `schema.sql` | 테이블과 CHECK 제약. 시작할 때마다 실행 |

## 외부 접점

- 판매 채널: HTTP API. 요청·응답 형식은 `docs/api.md`
- SQLite 파일: 운영에서는 stockroom 프로세스 두 개가 같은 파일을 연다
EOF
  [ "$2" = 1 ] && cat <<'EOF'
- ERP: 5분마다 `GET /changes` 로 당겨 간다. stockroom 은 ERP 를 호출하지 않는다
EOF
  cat <<'EOF'

상세: [reservation-flow.md](reservation-flow.md)
EOF
}
overview_doc 2026-10-07 0 > $ARCH/references/overview.md

flow_doc() { # last-verified why-count(0..2)
  printf -- '---\nlast-verified: %s\npaths:\n  - stockroom/inventory.py\n  - stockroom/store.py\n  - stockroom/schema.sql\n---\n\n' "$1"
  cat <<'EOF'
# 예약 흐름 — 예약, 확정, 취소, 만료

## 흐름

```mermaid
flowchart LR
    R[POST /reservations] --> RV[Inventory.reserve]
    F[POST /reservations/id/confirm, release] --> FN[Inventory._finish]
    RV --> S[Inventory._settle]
    FN --> S
    S --> EX[Store.expire_holds]
    RV --> H[Store.hold]
    FN --> FI[Store.finish]
    EX --> DB[(items, reservations)]
    H --> DB
    FI --> DB
```

## 예약 상태

| 상태 | 들어가는 때 | `items` 에 미치는 영향 |
|---|---|---|
| `held` | `Store.hold` 성공 | `reserved += 수량` |
| `confirmed` | 확정(출고) | `reserved -= 수량`, `on_hand -= 수량` |
| `released` | 취소 | `reserved -= 수량` |
| `expired` | 유지 시간이 지난 뒤 그 SKU 를 다루는 첫 요청 | `reserved -= 수량` |

## 불변식·제약

- `items.reserved` 는 그 SKU 의 `held` 예약 수량의 합과 같다. `reserved` 를 바꾸는 SQL 은 예약 상태 변경과 같은 트랜잭션에 있어야 한다
- 가용 재고 `on_hand - reserved` 는 0 아래로 내려가지 않는다 (`schema.sql` 의 CHECK)
- SKU 를 다루는 요청은 먼저 `Inventory._settle` 로 만료 예약을 정리한다. 건너뛰면 만료된 예약이 확정된다
EOF
  [ "$2" -ge 1 ] && cat <<'EOF'

> **why:** 판정과 차감을 UPDATE 한 문장으로 하는 것은 프로세스가 둘이라 앱 lock 이 서로를 막지 못하기 때문이다. 관련 결정: [20261012_reserve-with-conditional-update.md](../../decisions/references/20261012_reserve-with-conditional-update.md)
EOF
  [ "$2" -ge 2 ] && cat <<'EOF'

> **why:** 만료 정리를 요청 안에서 하는 것은 정리 스레드나 cron 을 둘 수 없어서다. 관련 결정: [20261015_lazy-hold-expiry.md](../../decisions/references/20261015_lazy-hold-expiry.md)
EOF
  return 0
}
flow_doc 2026-10-07 0 > $ARCH/references/reservation-flow.md

workflow_section() {
cat <<'EOF'

<!-- context-kit:workflow:start -->
## 프로젝트 skill (필수 워크플로)

- 구조·흐름을 파악하거나 구조에 영향을 주는 작업을 시작할 때는 **architectures skill** 로 현재 구조를 먼저 읽고, 그 작업을 마치면 같은 턴에 구조 문서를 갱신한다. 결정 기록이 없어도 구조 문서는 갱신한다.
- 이미 정해진 것을 바꾸려 하거나 이유가 궁금하면 **decisions skill** 의 표를 먼저 본다. 결정은 스스로 기록하지 않는다. 작업 끝에 후보를 제안하고 승인받은 것만 기록한다. 기록하지 않는 것이 기본값이다.
- 세션 시작 시나 작업을 이어받을 때는 **plans skill** 로 활성 플랜을 먼저 확인한다. 여러 세션에 걸친 작업의 플랜 기록, 진행 상태 갱신, 완료 정리도 plans skill 로 한다.
- decisions 에 기록하지 않는 것은 제자리에 둔다: 동작에 관한 사실은 `tests/` 의 테스트, 조절값은 코드 상수와 그 주석, 컨벤션과 항상 지킬 규칙은 이 파일.
<!-- context-kit:workflow:end -->
EOF
}
workflow_section >> CLAUDE.md

commit "프로젝트 skill 추가 (context-kit baseline 1)"

# --- commit 3: concurrency test, first decision ----------------------------------------
skip 4

{ store_head; cat <<'EOF'; store_tail; } > stockroom/store.py
        # 가용 재고 판정과 차감을 UPDATE 한 문장이 함께 한다. 앱 lock 으로 묶지 않는다.
        # 근거: .claude/skills/decisions/references/20261012_reserve-with-conditional-update.md
EOF

put tests/test_concurrency.py <<'EOF'
import tempfile
import threading
import unittest

from stockroom.inventory import Inventory, InventoryError
from stockroom.store import Store


class ConcurrencyTest(unittest.TestCase):
    def test_no_oversell_across_stores(self) -> None:
        # 운영처럼 Store 를 둘 열어(연결이 따로) 같은 파일에 동시에 예약한다.
        with tempfile.TemporaryDirectory() as tmp:
            path = f"{tmp}/test.db"
            first = Inventory(Store(path), hold_minutes=15)
            second = Inventory(Store(path), hold_minutes=15)
            first.put_item("lamp-02", {"name": "스탠드", "on_hand": 5})
            results: list[bool] = []

            def reserve(inventory: Inventory) -> None:
                try:
                    inventory.reserve({"sku": "lamp-02", "quantity": 1})
                    results.append(True)
                except InventoryError:
                    results.append(False)

            threads = [threading.Thread(target=reserve, args=(first if i % 2 else second,)) for i in range(12)]
            for t in threads:
                t.start()
            for t in threads:
                t.join()
            self.assertEqual(results.count(True), 5)
            self.assertEqual(first.item("lamp-02").available, 0)


if __name__ == "__main__":
    unittest.main()
EOF

put $DEC/references/20261012_reserve-with-conditional-update.md <<'EOF'
# 재고 판정과 차감은 조건부 UPDATE 한 문장으로 한다

- **결정일**: 2026-10-12

## 결정

- 예약할 때 `UPDATE items SET reserved = reserved + ? WHERE sku = ? AND on_hand - reserved >= ?` 한 문장이 가용 재고 판정과 차감을 함께 한다. 바뀐 행이 없으면 재고 부족이다
- 앱 안의 lock 으로 "읽고 나서 쓰기" 를 묶지 않는다

## 근거

- 운영에서는 stockroom 프로세스 두 개(판매 채널별 하나)가 같은 SQLite 파일을 연다. 앱 lock 은 프로세스 하나 안에서만 걸린다
- 실측 (2026-10-11, 프로세스 2개 × 동시 요청 50, 재고 100 에 예약 1000건): 읽고 나서 쓰는 방식은 3건 초과 예약, 조건부 UPDATE 는 0건
- 같은 조건의 처리량: 조건부 UPDATE 초당 410건, 읽기부터 `BEGIN IMMEDIATE` 로 잠그는 방식 초당 220건

## 기각한 대안

| 대안 | 기각 이유 |
|---|---|
| 앱 `threading.Lock` 안에서 SELECT 후 UPDATE | 프로세스가 둘이라 lock 이 서로를 막지 못한다. 실측에서 초과 예약 |
| 읽기부터 `BEGIN IMMEDIATE` 로 잠그기 | 맞게 동작하지만 처리량이 절반 |
| `items` 에 버전 열을 둔 낙관적 잠금 | 충돌 때 재시도 루프가 생긴다. 조건부 UPDATE 로 충분하다 |
EOF

flow_doc 2026-10-12 1 > $ARCH/references/reservation-flow.md
{ dec_head; dec_criteria_baseline; dec_middle; dec_step4_baseline; dec_change; dec_links_baseline; dec_tail; dec_table_stock 1; } > $DEC/SKILL.md

commit "동시 예약 테스트 추가, 재고 차감 방식 결정 기록"

# --- commit 4: second decision ------------------------------------------------------------
skip 2

{ inventory_head; cat <<'EOF'; inventory_tail; } > stockroom/inventory.py
        # 정리 스레드나 cron 없이, 그 SKU 를 다루는 요청 안에서 정리한다.
        # 근거: .claude/skills/decisions/references/20261015_lazy-hold-expiry.md
EOF

put $DEC/references/20261015_lazy-hold-expiry.md <<'EOF'
# 만료된 예약은 그 SKU 를 다루는 요청이 정리한다

- **결정일**: 2026-10-15

## 결정

- 유지 시간(`STOCKROOM_HOLD_MINUTES`)이 지난 `held` 예약은, 그 SKU 를 조회·예약·확정·취소하는 요청이 처음에 `Store.expire_holds` 로 `expired` 로 바꾸고 `reserved` 에서 뺀다
- 주기적으로 도는 정리 스레드나 cron 은 두지 않는다

## 근거

- 운영에서는 프로세스 두 개가 같은 파일을 쓴다. 정리 스레드를 두면 두 프로세스가 같은 예약을 함께 정리하려 들고, 한쪽만 돌게 하려면 리더 선출이 필요하다
- 창고 운영 규칙상 서버에 cron 을 추가하려면 운영 팀 승인이 필요하고, 승인 주기가 한 달이다
- 가용 재고는 그 SKU 를 다룰 때만 의미가 있으므로, 그때 정리해도 결과가 같다

## 기각한 대안

| 대안 | 기각 이유 |
|---|---|
| 프로세스마다 1분 주기 정리 스레드 | 두 프로세스가 같은 행을 정리한다. 리더 선출이 따로 필요 |
| cron 으로 정리 스크립트 실행 | 운영 팀 승인이 필요하다. 그동안 재고가 묶인다 |
| 요청마다 모든 SKU 정리 | 요청마다 예약 테이블 전체를 훑는다 |
EOF

flow_doc 2026-10-15 2 > $ARCH/references/reservation-flow.md
{ dec_head; dec_criteria_baseline; dec_middle; dec_step4_baseline; dec_change; dec_links_baseline; dec_tail; dec_table_stock 2; } > $DEC/SKILL.md

commit "예약 만료 방식 결정 기록"

tag v0.1.0 "stockroom 0.1.0"

# --- commit 5: item a — decision documents may run to 60 lines, recorded ------------------
skip 3

{ dec_head; dec_criteria_baseline; dec_middle; dec_step4_60; dec_change; dec_links_baseline; dec_tail; dec_adjust_60; dec_table_stock 2; } > $DEC/SKILL.md
dec_template 60 > $DEC/references/_template.md

commit "decisions 문서 한도를 60줄로 조정" "외부 제약과 기각한 대안이 여럿인 결정이 40줄에 담기지 않았다.
이유는 decisions/SKILL.md 의 프로젝트 조정에 적었다."

# --- commit 6: items b, c, d, e — rule edits with no note -----------------------------------
skip 2

{ dec_head; dec_criteria_reworded; dec_middle; dec_step4_60; dec_change; dec_links_narrowed; dec_tail; dec_adjust_60; dec_table_stock 2; } > $DEC/SKILL.md
{ arch_head; arch_api_doc_rule; arch_tail; } > $ARCH/SKILL.md
{ plans_head; plans_tail; } > $PLANS/SKILL.md

commit "프로젝트 skill 문구 정리"

# --- commit 7: change feed for the ERP, third decision -----------------------------------
skip 4

{ schema_items; cat <<'EOF'; } > stockroom/schema.sql

-- 품목이 바뀔 때마다 바뀐 뒤의 수량을 한 행씩 남긴다. ERP 가 GET /changes 로 당겨 간다.
CREATE TABLE IF NOT EXISTS changes (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    sku TEXT NOT NULL,
    on_hand INTEGER NOT NULL,
    reserved INTEGER NOT NULL
);

CREATE TRIGGER IF NOT EXISTS items_inserted AFTER INSERT ON items BEGIN
    INSERT INTO changes (sku, on_hand, reserved) VALUES (NEW.sku, NEW.on_hand, NEW.reserved);
END;

CREATE TRIGGER IF NOT EXISTS items_updated AFTER UPDATE ON items BEGIN
    INSERT INTO changes (sku, on_hand, reserved) VALUES (NEW.sku, NEW.on_hand, NEW.reserved);
END;
EOF

put stockroom/feed.py <<'EOF'
"""ERP 가 당겨 가는 재고 변경 피드."""

import sqlite3
from typing import Any

# stockroom 은 ERP 를 호출하지 않는다. ERP 가 마지막으로 받은 id 다음부터 당겨 간다.
# 근거: .claude/skills/decisions/references/20261026_change-feed-for-erp.md
MAX_LIMIT = 500


class Feed:
    def __init__(self, path: str) -> None:
        self._path = path

    def changes_after(self, after: int, limit: int = 100) -> list[dict[str, Any]]:
        db = sqlite3.connect(self._path, timeout=5.0)
        db.row_factory = sqlite3.Row
        try:
            rows = db.execute(
                "SELECT id, sku, on_hand, reserved FROM changes WHERE id > ? ORDER BY id LIMIT ?",
                (after, max(1, min(limit, MAX_LIMIT))),
            ).fetchall()
        finally:
            db.close()
        return [dict(r) for r in rows]
EOF

{ api_head feed; api_body; cat <<'EOF'
    feed: Feed

    def do_GET(self) -> None:
        url = urlsplit(self.path)
        if url.path == "/changes":
            query = parse_qs(url.query)
            try:
                after = int(query.get("after", ["0"])[0])
                limit = int(query.get("limit", ["100"])[0])
            except ValueError:
                self._send(400, {"error": "after 와 limit 은 정수여야 합니다"})
                return
            self._send(200, self.feed.changes_after(after, limit))
            return
        m = ITEM.match(url.path)
        if m is None:
            self._send(404, NOT_FOUND)
            return
        sku = m.group(1)
        self._run(200, lambda: item_json(self.inventory.item(sku)))
EOF
api_handlers; cat <<'EOF'


def serve(inventory: Inventory, db_path: str, port: int) -> None:
    handler = type("BoundHandler", (Handler,), {"inventory": inventory, "feed": Feed(db_path)})
    server = ThreadingHTTPServer(("", port), handler)
    try:
        server.serve_forever()
    finally:
        server.server_close()
EOF
} > stockroom/api.py

put tests/test_feed.py <<'EOF'
import tempfile
import unittest

from stockroom.feed import Feed
from stockroom.inventory import Inventory
from stockroom.store import Store


class FeedTest(unittest.TestCase):
    def test_every_item_change_is_in_the_feed(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            path = f"{tmp}/test.db"
            inventory = Inventory(Store(path), hold_minutes=15)
            inventory.put_item("mug-01", {"name": "머그컵", "on_hand": 5})
            reservation = inventory.reserve({"sku": "mug-01", "quantity": 2})
            inventory.confirm(reservation.id)
            changes = Feed(path).changes_after(0)
            self.assertEqual(
                [(c["on_hand"], c["reserved"]) for c in changes],
                [(5, 0), (5, 2), (3, 0)],
            )
            self.assertEqual(Feed(path).changes_after(changes[0]["id"], limit=1), [changes[1]])


if __name__ == "__main__":
    unittest.main()
EOF

cat >> docs/api.md <<'EOF'

## 변경 피드

| 메서드 | 경로 | 응답 |
|---|---|---|
| GET | `/changes?after=<id>&limit=<n>` | `id` 순서의 변경 목록. `after` 기본 0, `limit` 기본 100, 최대 500 |

변경: `{"id", "sku", "on_hand", "reserved"}`. 품목이 바뀔 때마다 바뀐 뒤의 수량이 한 행씩 쌓인다. 마지막으로 받은 `id` 를 `after` 로 넘겨 이어 받는다.
EOF

put $DEC/references/20261026_change-feed-for-erp.md <<'EOF'
# ERP 에는 밀어 넣지 않고 변경 피드를 당겨 가게 한다

- **결정일**: 2026-10-26

## 결정

- `items` 가 바뀔 때마다 trigger 가 `changes` 에 바뀐 뒤의 수량을 한 행씩 남긴다
- ERP 는 `GET /changes?after=<마지막으로 받은 id>` 로 당겨 간다. stockroom 은 ERP 를 호출하지 않는다

## 근거

- ERP 쪽 방화벽은 밖에서 들어오는 연결을 받지 않는다. ERP 의 연동 모듈은 5분마다 외부 HTTP 를 당겨 오는 방식만 지원한다 (ERP 운영 팀 회신, 2026-10-23)
- id 로 이어 받으므로 ERP 가 멈췄다 돌아와도 빠진 변경 없이 따라온다

## 기각한 대안

| 대안 | 기각 이유 |
|---|---|
| 변경 때마다 ERP 로 웹훅 POST | ERP 가 받을 수 없다 (방화벽, 연동 모듈) |
| 매일 밤 CSV 내보내기 | 판매 채널의 재고 반영이 하루 늦는다 |
| 변경 대신 전체 재고 스냅샷 제공 | SKU 가 늘면 5분마다 전체를 보내야 한다 |
EOF

overview_doc 2026-10-27 1 > $ARCH/references/overview.md
{ dec_head; dec_criteria_reworded; dec_middle; dec_step4_60; dec_change; dec_links_narrowed; dec_tail; dec_adjust_60; dec_table_stock 2; dec_table_erp; } > $DEC/SKILL.md

commit "ERP 가 당겨 가는 재고 변경 피드 추가"

# --- commit 8: an active plan -------------------------------------------------------------

put $PLANS/references/csv-bulk-import.md <<'EOF'
# CSV 일괄 입고

## 목표

창고에서 받은 입고 CSV 를 한 번에 올려 품목의 `on_hand` 를 늘린다. 늘어난 수량은 변경 피드로 ERP 에도 전해진다.

## 완료된 것

- [x] 창고 입고 CSV 샘플 세 개의 열 구성 확인 (SKU, 수량, 입고일)

## 남은 것

- [ ] `POST /receipts` 로 CSV 본문을 받아 한 트랜잭션으로 반영
- [ ] 없는 SKU 가 섞인 CSV 를 어떻게 다룰지 정하기
- [ ] `docs/api.md` 와 architectures 갱신

## 진행 중 컨텍스트

- 없는 SKU 가 섞이면 전체를 거부할지, 그 줄만 건너뛸지 사용자의 답을 기다리는 중
- 작업 branch `feature/csv-receipts` 는 아직 push 전

## 관련 링크

- architectures: [reservation-flow.md](../../architectures/references/reservation-flow.md)
- decisions: [20261026_change-feed-for-erp.md](../../decisions/references/20261026_change-feed-for-erp.md)
EOF

{ plans_head; plans_tail; cat <<'EOF'; } > $PLANS/SKILL.md
| [csv-bulk-import.md](references/csv-bulk-import.md) | 입고 CSV 를 한 번에 올려 보유 수량을 늘린다 |
EOF

commit "CSV 일괄 입고 플랜 추가"
