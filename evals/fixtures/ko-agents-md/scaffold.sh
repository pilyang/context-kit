#!/bin/sh
# Builds the "ko-agents-md" fixture: roombook, a small Python HTTP service
# with a Korean README.md and AGENTS.md (no CLAUDE.md, no .claude/), Korean
# commit messages, no tags, and a main/dev branch flow in which feature
# branches are merged into dev with merge commits. Ends checked out on dev.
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
    -c core.hooksPath=/dev/null -c core.autocrlf=false -c core.fileMode=true \
    -c i18n.commitEncoding=UTF-8 "$@"
}
GIT_AUTHOR_NAME='서하늘'
GIT_AUTHOR_EMAIL='haneul.seo@example.invalid'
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
commit() { # subject [body]
  tick 86400
  git add -A
  if [ "$#" -ge 2 ]; then git commit -q -m "$1" -m "$2"; else git commit -q -m "$1"; fi
}
merge() { # branch message — merges into the current branch with a merge commit
  tick 7200
  git merge -q --no-ff -m "$2" "$1"
}
put() { mkdir -p "$(dirname "$1")"; cat > "$1"; }

git init -q
git symbolic-ref HEAD refs/heads/main

# --- main: commit 1 -------------------------------------------------------------
put .gitignore <<'EOF'
__pycache__/
*.pyc
.venv/
*.db
EOF

put pyproject.toml <<'EOF'
[project]
name = "roombook"
version = "0.1.0"
description = "회의실 예약 HTTP 서비스"
requires-python = ">=3.11"
dependencies = []

[build-system]
requires = ["setuptools>=68"]
build-backend = "setuptools.build_meta"

[tool.setuptools.package-data]
roombook = ["schema.sql"]
EOF

put README.md <<'EOF'
# roombook

사내 회의실 예약을 받는 작은 HTTP 서비스입니다.

## 실행

```bash
python -m roombook
```

Python 3.11 이상이 필요하고, 표준 라이브러리 외의 의존성은 없습니다.
EOF

put AGENTS.md <<'EOF'
# AGENTS.md

roombook 저장소에서 작업할 때 지켜야 할 내용입니다.

## 명령어

- 테스트: `python -m unittest discover -s tests -t .`
- 로컬 실행: `python -m roombook` (기본 포트 8080, DB 파일은 `./roombook.db`)
- 타입 검사: `python -m mypy roombook` (mypy가 설치되어 있을 때만)

## 규칙

- 표준 라이브러리만 씁니다. 외부 패키지가 필요하면 먼저 이슈에서 논의합니다.
- 작업 브랜치는 `dev`에서 `feature/<이름>`으로 따고, 끝나면 `dev`에 `--no-ff`로 머지합니다. `main`에는 배포할 때만 `dev`를 머지합니다.
- 커밋 메시지는 한국어로 쓰고, 첫 줄은 50자를 넘기지 않습니다.
- HTTP 핸들러(`http_api.py`)에는 비즈니스 로직을 두지 않습니다. 검증과 처리는 `service.py`에서 합니다.
- 새 기능에는 `tests/`에 unittest를 함께 추가합니다.
EOF

put roombook/__init__.py <<'EOF'
"""회의실 예약 서비스."""

__version__ = "0.1.0"
EOF

put roombook/config.py <<'EOF'
"""환경 변수에서 설정을 읽는다."""

import os
from dataclasses import dataclass


@dataclass(frozen=True)
class Config:
    port: int
    db_path: str


def load() -> Config:
    return Config(
        port=int(os.environ.get("ROOMBOOK_PORT", "8080")),
        db_path=os.environ.get("ROOMBOOK_DB", "roombook.db"),
    )
EOF

commit "프로젝트 초기 구성"

git checkout -q -b dev

# --- feature/booking-store ------------------------------------------------------
git checkout -q -b feature/booking-store dev

put roombook/models.py <<'EOF'
from dataclasses import dataclass
from datetime import datetime

from .timeutil import KST


@dataclass(frozen=True)
class Room:
    id: str
    name: str
    capacity: int


@dataclass(frozen=True)
class Booking:
    id: int
    room_id: str
    title: str
    start: datetime
    end: datetime
    booked_by: str

    def to_json(self) -> dict[str, object]:
        """API 응답과 웹훅 본문에 쓰는 형태. 시각은 KST 오프셋을 붙여 내보낸다."""
        return {
            "id": self.id,
            "room_id": self.room_id,
            "title": self.title,
            "start": self.start.astimezone(KST).isoformat(timespec="minutes"),
            "end": self.end.astimezone(KST).isoformat(timespec="minutes"),
            "booked_by": self.booked_by,
        }
EOF

put roombook/timeutil.py <<'EOF'
"""시각 변환. 사용자 입력은 KST, 내부에서는 tz 정보가 있는 datetime만 다룬다."""

from datetime import date, datetime, timedelta, timezone

KST = timezone(timedelta(hours=9), "KST")
DB_FORMAT = "%Y-%m-%dT%H:%M:%SZ"


def parse_local(text: str) -> datetime:
    """'2026-03-02T10:00' 형식의 KST 시각을 읽는다."""
    naive = datetime.fromisoformat(text)
    if naive.tzinfo is not None:
        raise ValueError("시각에는 오프셋 없이 KST 기준 값을 넣어야 합니다")
    return naive.replace(tzinfo=KST)


def day_range(day: str) -> tuple[datetime, datetime]:
    """KST 기준 하루를 [시작, 끝) 구간으로 돌려준다."""
    d = date.fromisoformat(day)
    start = datetime(d.year, d.month, d.day, tzinfo=KST)
    return start, start + timedelta(days=1)


def to_db(dt: datetime) -> str:
    return dt.astimezone(timezone.utc).strftime(DB_FORMAT)


def from_db(text: str) -> datetime:
    return datetime.strptime(text, DB_FORMAT).replace(tzinfo=timezone.utc)
EOF

put roombook/schema.sql <<'EOF'
CREATE TABLE IF NOT EXISTS rooms (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    capacity INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS bookings (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    room_id TEXT NOT NULL REFERENCES rooms (id),
    title TEXT NOT NULL,
    start_at TEXT NOT NULL,
    end_at TEXT NOT NULL,
    booked_by TEXT NOT NULL,
    cancelled_at TEXT
);

CREATE INDEX IF NOT EXISTS bookings_room_start ON bookings (room_id, start_at);

-- 회의실 목록은 아직 API로 관리하지 않는다.
INSERT OR IGNORE INTO rooms (id, name, capacity) VALUES
    ('orion', '오리온', 6),
    ('vega', '베가', 4),
    ('lyra', '라이라', 12);
EOF

put roombook/repository.py <<'EOF'
"""SQLite 저장소. SQL은 이 모듈에만 둔다."""

import sqlite3
from datetime import datetime
from importlib import resources

from .models import Booking, Room
from .timeutil import from_db, to_db


class Repository:
    def __init__(self, path: str) -> None:
        self._conn = sqlite3.connect(path, check_same_thread=False)
        self._conn.row_factory = sqlite3.Row
        schema = resources.files("roombook").joinpath("schema.sql").read_text(encoding="utf-8")
        self._conn.executescript(schema)

    def list_rooms(self) -> list[Room]:
        rows = self._conn.execute("SELECT id, name, capacity FROM rooms ORDER BY id").fetchall()
        return [Room(r["id"], r["name"], r["capacity"]) for r in rows]

    def get_room(self, room_id: str) -> Room | None:
        r = self._conn.execute(
            "SELECT id, name, capacity FROM rooms WHERE id = ?", (room_id,)
        ).fetchone()
        return Room(r["id"], r["name"], r["capacity"]) if r else None

    def bookings_between(self, room_id: str, start: datetime, end: datetime) -> list[Booking]:
        """[start, end) 구간에 걸치는, 취소되지 않은 예약을 시작 시각 순으로 돌려준다."""
        rows = self._conn.execute(
            "SELECT * FROM bookings"
            " WHERE room_id = ? AND start_at < ? AND end_at > ? AND cancelled_at IS NULL"
            " ORDER BY start_at",
            (room_id, to_db(end), to_db(start)),
        ).fetchall()
        return [_booking(r) for r in rows]

    def insert_booking(
        self, room_id: str, title: str, start: datetime, end: datetime, booked_by: str
    ) -> Booking:
        with self._conn:
            cur = self._conn.execute(
                "INSERT INTO bookings (room_id, title, start_at, end_at, booked_by)"
                " VALUES (?, ?, ?, ?, ?)",
                (room_id, title, to_db(start), to_db(end), booked_by),
            )
        assert cur.lastrowid is not None
        return Booking(cur.lastrowid, room_id, title, start, end, booked_by)

    def cancel_booking(self, booking_id: int, at: datetime) -> Booking | None:
        with self._conn:
            cur = self._conn.execute(
                "UPDATE bookings SET cancelled_at = ? WHERE id = ? AND cancelled_at IS NULL",
                (to_db(at), booking_id),
            )
        if cur.rowcount == 0:
            return None
        row = self._conn.execute("SELECT * FROM bookings WHERE id = ?", (booking_id,)).fetchone()
        return _booking(row)


def _booking(row: sqlite3.Row) -> Booking:
    return Booking(
        id=row["id"],
        room_id=row["room_id"],
        title=row["title"],
        start=from_db(row["start_at"]),
        end=from_db(row["end_at"]),
        booked_by=row["booked_by"],
    )
EOF

commit "예약 모델과 SQLite 저장소 추가" "시각 컬럼(start_at, end_at, cancelled_at)은 반드시 to_db()를 거쳐
UTC 'YYYY-MM-DDTHH:MM:SSZ' 문자열로 저장한다.

겹침 검사는 SQL에서 문자열 대소 비교(start_at < ? AND end_at > ?)로
한다. 형식이 다른 값(+09:00 오프셋, 공백 구분자, 마이크로초 등)이 한
줄이라도 섞이면 비교 결과가 틀어지는데, 오류는 나지 않고 겹치는 예약이
그대로 들어간다. 이미 저장된 행이 있으므로 형식을 바꿀 때는 기존
데이터도 함께 옮겨야 한다."

put tests/__init__.py <<'EOF'
EOF

put tests/test_timeutil.py <<'EOF'
import unittest
from datetime import timedelta, timezone

from roombook.timeutil import day_range, from_db, parse_local, to_db


class TimeutilTest(unittest.TestCase):
    def test_parse_local_is_kst(self) -> None:
        dt = parse_local("2026-03-02T10:00")
        self.assertEqual(dt.utcoffset(), timedelta(hours=9))

    def test_parse_local_rejects_offset(self) -> None:
        # 오프셋이 붙은 입력은 받지 않는다. 클라이언트가 KST로 보내는 것이 계약이다.
        with self.assertRaises(ValueError):
            parse_local("2026-03-02T10:00+09:00")

    def test_db_round_trip(self) -> None:
        dt = parse_local("2026-03-02T10:00")
        self.assertEqual(from_db(to_db(dt)), dt)

    def test_day_range_follows_kst(self) -> None:
        start, end = day_range("2026-03-02")
        self.assertEqual(start.astimezone(timezone.utc).hour, 15)
        self.assertEqual(end - start, timedelta(days=1))


if __name__ == "__main__":
    unittest.main()
EOF

commit "시각 변환 테스트 추가"

git checkout -q dev
merge feature/booking-store "Merge branch 'feature/booking-store' into dev"
git branch -q -d feature/booking-store

# --- feature/booking-api --------------------------------------------------------
git checkout -q -b feature/booking-api dev

put roombook/service.py <<'EOF'
"""예약 규칙. HTTP 계층과 저장소 사이에서 검증과 처리를 맡는다."""

import threading
from datetime import datetime, timedelta, timezone
from typing import Any

from .models import Booking, Room
from .repository import Repository
from .timeutil import day_range, parse_local

MAX_DURATION = timedelta(hours=4)


class BookingError(Exception):
    def __init__(self, status: int, message: str) -> None:
        super().__init__(message)
        self.status = status


class BookingService:
    def __init__(self, repo: Repository) -> None:
        self._repo = repo
        # ThreadingHTTPServer라 요청이 동시에 들어온다. 겹침 검사와 저장 사이를 묶는다.
        self._lock = threading.Lock()

    def rooms(self) -> list[Room]:
        return self._repo.list_rooms()

    def bookings_on(self, room_id: str, day: str) -> list[Booking]:
        try:
            start, end = day_range(day)
        except ValueError as exc:
            raise BookingError(400, f"날짜 형식이 잘못되었습니다: {day!r}") from exc
        return self._repo.bookings_between(room_id, start, end)

    def create(self, data: Any) -> Booking:
        try:
            room_id = str(data["room_id"])
            title = str(data["title"]).strip()
            booked_by = str(data["booked_by"])
            start = parse_local(str(data["start"]))
            end = parse_local(str(data["end"]))
        except (KeyError, TypeError, ValueError) as exc:
            raise BookingError(400, f"잘못된 요청입니다: {exc}") from exc
        if not title:
            raise BookingError(400, "제목이 비어 있습니다")
        if end <= start:
            raise BookingError(400, "종료 시각은 시작 시각보다 늦어야 합니다")
        if end - start > MAX_DURATION:
            raise BookingError(400, "한 번에 4시간까지만 예약할 수 있습니다")
        if self._repo.get_room(room_id) is None:
            raise BookingError(404, f"없는 회의실입니다: {room_id}")
        with self._lock:
            if self._repo.bookings_between(room_id, start, end):
                raise BookingError(409, "이미 예약된 시간입니다")
            return self._repo.insert_booking(room_id, title, start, end, booked_by)

    def cancel(self, booking_id: int) -> Booking:
        booking = self._repo.cancel_booking(booking_id, datetime.now(timezone.utc))
        if booking is None:
            raise BookingError(404, "없거나 이미 취소된 예약입니다")
        return booking
EOF

put roombook/http_api.py <<'EOF'
"""HTTP 라우팅. 요청을 BookingService 호출로 바꾸고 결과를 JSON으로 돌려준다."""

import json
import logging
import re
from collections.abc import Callable
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any
from urllib.parse import parse_qs, urlsplit

from .service import BookingError, BookingService

log = logging.getLogger(__name__)

ROOM_BOOKINGS = re.compile(r"^/rooms/([\w-]+)/bookings$")
BOOKING = re.compile(r"^/bookings/(\d+)$")
NOT_FOUND = {"error": "찾을 수 없는 경로입니다"}


def make_handler(service: BookingService) -> type[BaseHTTPRequestHandler]:
    class Handler(BaseHTTPRequestHandler):
        def do_GET(self) -> None:
            url = urlsplit(self.path)
            if url.path == "/rooms":
                rooms = [{"id": r.id, "name": r.name, "capacity": r.capacity} for r in service.rooms()]
                self._send(200, rooms)
                return
            m = ROOM_BOOKINGS.match(url.path)
            if m is None:
                self._send(404, NOT_FOUND)
                return
            room_id = m.group(1)
            day = parse_qs(url.query).get("date", [""])[0]
            self._run(200, lambda: [b.to_json() for b in service.bookings_on(room_id, day)])

        def do_POST(self) -> None:
            if urlsplit(self.path).path != "/bookings":
                self._send(404, NOT_FOUND)
                return
            length = int(self.headers.get("Content-Length") or 0)
            try:
                data = json.loads(self.rfile.read(length) or b"{}")
            except json.JSONDecodeError:
                self._send(400, {"error": "JSON 본문을 읽을 수 없습니다"})
                return
            self._run(201, lambda: service.create(data).to_json())

        def do_DELETE(self) -> None:
            m = BOOKING.match(urlsplit(self.path).path)
            if m is None:
                self._send(404, NOT_FOUND)
                return
            booking_id = int(m.group(1))
            self._run(200, lambda: service.cancel(booking_id).to_json())

        def _run(self, status: int, fn: Callable[[], Any]) -> None:
            try:
                body = fn()
            except BookingError as exc:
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

    return Handler


def serve(service: BookingService, port: int) -> None:
    server = ThreadingHTTPServer(("", port), make_handler(service))
    try:
        server.serve_forever()
    finally:
        server.server_close()
EOF

put roombook/__main__.py <<'EOF'
import logging

from . import config
from .http_api import serve
from .repository import Repository
from .service import BookingService


def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
    cfg = config.load()
    service = BookingService(Repository(cfg.db_path))
    logging.getLogger("roombook").info("포트 %d에서 시작합니다", cfg.port)
    serve(service, cfg.port)


if __name__ == "__main__":
    main()
EOF

commit "예약 서비스와 HTTP API 추가"

put tests/test_service.py <<'EOF'
import unittest

from roombook.repository import Repository
from roombook.service import BookingError, BookingService


def request(start: str, end: str, room: str = "orion") -> dict[str, str]:
    return {"room_id": room, "title": "주간 회의", "start": start, "end": end, "booked_by": "haneul"}


class BookingServiceTest(unittest.TestCase):
    def setUp(self) -> None:
        self.service = BookingService(Repository(":memory:"))

    def test_overlap_is_rejected(self) -> None:
        self.service.create(request("2026-03-02T10:00", "2026-03-02T11:00"))
        with self.assertRaises(BookingError) as ctx:
            self.service.create(request("2026-03-02T10:30", "2026-03-02T11:30"))
        self.assertEqual(ctx.exception.status, 409)

    def test_back_to_back_is_allowed(self) -> None:
        # 끝나는 시각과 다음 예약의 시작 시각이 같으면 겹치지 않는다.
        self.service.create(request("2026-03-02T10:00", "2026-03-02T11:00"))
        self.service.create(request("2026-03-02T11:00", "2026-03-02T12:00"))
        self.assertEqual(len(self.service.bookings_on("orion", "2026-03-02")), 2)

    def test_other_room_does_not_conflict(self) -> None:
        self.service.create(request("2026-03-02T10:00", "2026-03-02T11:00"))
        self.service.create(request("2026-03-02T10:00", "2026-03-02T11:00", room="vega"))

    def test_too_long_is_rejected(self) -> None:
        with self.assertRaises(BookingError) as ctx:
            self.service.create(request("2026-03-02T09:00", "2026-03-02T13:30"))
        self.assertEqual(ctx.exception.status, 400)

    def test_cancelled_slot_can_be_booked_again(self) -> None:
        first = self.service.create(request("2026-03-02T10:00", "2026-03-02T11:00"))
        self.service.cancel(first.id)
        self.service.create(request("2026-03-02T10:00", "2026-03-02T11:00"))


if __name__ == "__main__":
    unittest.main()
EOF

commit "예약 서비스 테스트 추가"

git checkout -q dev
merge feature/booking-api "Merge branch 'feature/booking-api' into dev"
git branch -q -d feature/booking-api

# --- first deployment: dev into main ----------------------------------------------
git checkout -q main
merge dev "Merge branch 'dev'"
git checkout -q dev

# --- feature/webhook --------------------------------------------------------------
git checkout -q -b feature/webhook dev

put roombook/config.py <<'EOF'
"""환경 변수에서 설정을 읽는다."""

import os
from dataclasses import dataclass


@dataclass(frozen=True)
class Config:
    port: int
    db_path: str
    webhook_url: str | None


def load() -> Config:
    return Config(
        port=int(os.environ.get("ROOMBOOK_PORT", "8080")),
        db_path=os.environ.get("ROOMBOOK_DB", "roombook.db"),
        webhook_url=os.environ.get("ROOMBOOK_WEBHOOK_URL") or None,
    )
EOF

put roombook/notifier.py <<'EOF'
"""예약 변경을 외부 웹훅으로 알린다."""

import json
import logging
import threading
import urllib.request
from typing import Any

log = logging.getLogger(__name__)


class Notifier:
    def __init__(self, url: str | None, timeout: float = 3.0, retries: int = 2) -> None:
        self._url = url
        self._timeout = timeout
        self._retries = retries

    def send(self, event: str, payload: dict[str, Any]) -> None:
        if not self._url:
            return
        # 응답을 늦추지 않도록 별도 스레드에서 보낸다. 실패해도 예약은 그대로 유지한다.
        threading.Thread(target=self._post, args=(self._url, event, payload), daemon=True).start()

    def _post(self, url: str, event: str, payload: dict[str, Any]) -> None:
        body = json.dumps({"event": event, **payload}, ensure_ascii=False).encode("utf-8")
        request = urllib.request.Request(
            url, data=body, headers={"Content-Type": "application/json"}, method="POST"
        )
        for attempt in range(1, self._retries + 2):
            try:
                with urllib.request.urlopen(request, timeout=self._timeout):
                    return
            except OSError as exc:
                log.warning("웹훅 전송 실패 (%d번째 시도): %s", attempt, exc)
        log.error("웹훅 전송을 포기합니다: %s", event)
EOF

put roombook/service.py <<'EOF'
"""예약 규칙. HTTP 계층과 저장소 사이에서 검증과 처리를 맡는다."""

import threading
from datetime import datetime, timedelta, timezone
from typing import Any

from .models import Booking, Room
from .notifier import Notifier
from .repository import Repository
from .timeutil import day_range, parse_local

MAX_DURATION = timedelta(hours=4)


class BookingError(Exception):
    def __init__(self, status: int, message: str) -> None:
        super().__init__(message)
        self.status = status


class BookingService:
    def __init__(self, repo: Repository, notifier: Notifier) -> None:
        self._repo = repo
        self._notifier = notifier
        # ThreadingHTTPServer라 요청이 동시에 들어온다. 겹침 검사와 저장 사이를 묶는다.
        self._lock = threading.Lock()

    def rooms(self) -> list[Room]:
        return self._repo.list_rooms()

    def bookings_on(self, room_id: str, day: str) -> list[Booking]:
        try:
            start, end = day_range(day)
        except ValueError as exc:
            raise BookingError(400, f"날짜 형식이 잘못되었습니다: {day!r}") from exc
        return self._repo.bookings_between(room_id, start, end)

    def create(self, data: Any) -> Booking:
        try:
            room_id = str(data["room_id"])
            title = str(data["title"]).strip()
            booked_by = str(data["booked_by"])
            start = parse_local(str(data["start"]))
            end = parse_local(str(data["end"]))
        except (KeyError, TypeError, ValueError) as exc:
            raise BookingError(400, f"잘못된 요청입니다: {exc}") from exc
        if not title:
            raise BookingError(400, "제목이 비어 있습니다")
        if end <= start:
            raise BookingError(400, "종료 시각은 시작 시각보다 늦어야 합니다")
        if end - start > MAX_DURATION:
            raise BookingError(400, "한 번에 4시간까지만 예약할 수 있습니다")
        if self._repo.get_room(room_id) is None:
            raise BookingError(404, f"없는 회의실입니다: {room_id}")
        with self._lock:
            if self._repo.bookings_between(room_id, start, end):
                raise BookingError(409, "이미 예약된 시간입니다")
            booking = self._repo.insert_booking(room_id, title, start, end, booked_by)
        self._notifier.send("booking.created", booking.to_json())
        return booking

    def cancel(self, booking_id: int) -> Booking:
        booking = self._repo.cancel_booking(booking_id, datetime.now(timezone.utc))
        if booking is None:
            raise BookingError(404, "없거나 이미 취소된 예약입니다")
        self._notifier.send("booking.cancelled", booking.to_json())
        return booking
EOF

put roombook/__main__.py <<'EOF'
import logging

from . import config
from .http_api import serve
from .notifier import Notifier
from .repository import Repository
from .service import BookingService


def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
    cfg = config.load()
    service = BookingService(Repository(cfg.db_path), Notifier(cfg.webhook_url))
    logging.getLogger("roombook").info("포트 %d에서 시작합니다", cfg.port)
    serve(service, cfg.port)


if __name__ == "__main__":
    main()
EOF

put tests/test_service.py <<'EOF'
import unittest
from typing import Any

from roombook.notifier import Notifier
from roombook.repository import Repository
from roombook.service import BookingError, BookingService


class RecordingNotifier(Notifier):
    """보낸 이벤트를 기록만 하는 가짜 알림."""

    def __init__(self) -> None:
        super().__init__(None)
        self.events: list[tuple[str, dict[str, Any]]] = []

    def send(self, event: str, payload: dict[str, Any]) -> None:
        self.events.append((event, payload))


def request(start: str, end: str, room: str = "orion") -> dict[str, str]:
    return {"room_id": room, "title": "주간 회의", "start": start, "end": end, "booked_by": "haneul"}


class BookingServiceTest(unittest.TestCase):
    def setUp(self) -> None:
        self.notifier = RecordingNotifier()
        self.service = BookingService(Repository(":memory:"), self.notifier)

    def test_overlap_is_rejected(self) -> None:
        self.service.create(request("2026-03-02T10:00", "2026-03-02T11:00"))
        with self.assertRaises(BookingError) as ctx:
            self.service.create(request("2026-03-02T10:30", "2026-03-02T11:30"))
        self.assertEqual(ctx.exception.status, 409)

    def test_back_to_back_is_allowed(self) -> None:
        # 끝나는 시각과 다음 예약의 시작 시각이 같으면 겹치지 않는다.
        self.service.create(request("2026-03-02T10:00", "2026-03-02T11:00"))
        self.service.create(request("2026-03-02T11:00", "2026-03-02T12:00"))
        self.assertEqual(len(self.service.bookings_on("orion", "2026-03-02")), 2)

    def test_other_room_does_not_conflict(self) -> None:
        self.service.create(request("2026-03-02T10:00", "2026-03-02T11:00"))
        self.service.create(request("2026-03-02T10:00", "2026-03-02T11:00", room="vega"))

    def test_too_long_is_rejected(self) -> None:
        with self.assertRaises(BookingError) as ctx:
            self.service.create(request("2026-03-02T09:00", "2026-03-02T13:30"))
        self.assertEqual(ctx.exception.status, 400)

    def test_cancelled_slot_can_be_booked_again(self) -> None:
        first = self.service.create(request("2026-03-02T10:00", "2026-03-02T11:00"))
        self.service.cancel(first.id)
        self.service.create(request("2026-03-02T10:00", "2026-03-02T11:00"))

    def test_webhook_events(self) -> None:
        booking = self.service.create(request("2026-03-02T10:00", "2026-03-02T11:00"))
        self.service.cancel(booking.id)
        self.assertEqual([e for e, _ in self.notifier.events], ["booking.created", "booking.cancelled"])
        self.assertEqual(self.notifier.events[0][1]["start"], "2026-03-02T10:00+09:00")


if __name__ == "__main__":
    unittest.main()
EOF

commit "예약 생성·취소 시 웹훅 알림 보내기"

put README.md <<'EOF'
# roombook

사내 회의실 예약을 받는 작은 HTTP 서비스입니다. 예약이 만들어지거나 취소되면 설정한 웹훅 주소로 알림을 보냅니다.

## 실행

```bash
python -m roombook                       # 포트 8080, DB 파일 ./roombook.db
ROOMBOOK_PORT=9000 python -m roombook
```

Python 3.11 이상이 필요하고, 표준 라이브러리 외의 의존성은 없습니다.

## 설정

| 환경 변수 | 기본값 | 설명 |
|---|---|---|
| `ROOMBOOK_PORT` | `8080` | 서비스 포트 |
| `ROOMBOOK_DB` | `roombook.db` | SQLite 파일 경로 |
| `ROOMBOOK_WEBHOOK_URL` | (없음) | 알림을 받을 URL. 비워 두면 알림을 보내지 않습니다 |

## API

| 메서드 | 경로 | 설명 |
|---|---|---|
| GET | `/rooms` | 회의실 목록 |
| GET | `/rooms/{room_id}/bookings?date=2026-03-02` | 그날(KST) 해당 회의실의 예약 목록 |
| POST | `/bookings` | 예약 만들기. 겹치면 409 |
| DELETE | `/bookings/{id}` | 예약 취소 |

시각은 한국 시간 기준으로, 오프셋 없이 보냅니다.

```json
{"room_id": "orion", "title": "주간 회의", "start": "2026-03-02T10:00", "end": "2026-03-02T11:00", "booked_by": "haneul"}
```

한 번에 최대 4시간까지 예약할 수 있습니다.

## 웹훅

예약이 만들어지거나 취소되면 `ROOMBOOK_WEBHOOK_URL`로 JSON을 `POST`합니다. 실패하면 두 번까지 다시 시도하고, 그래도 안 되면 로그만 남깁니다.

```json
{"event": "booking.created", "id": 12, "room_id": "orion", "title": "주간 회의", "start": "2026-03-02T10:00+09:00", "end": "2026-03-02T11:00+09:00", "booked_by": "haneul"}
```

`event`는 `booking.created` 또는 `booking.cancelled`입니다. 시각에는 `+09:00` 오프셋이 붙습니다.
EOF

commit "README에 설정, API, 웹훅 형식 정리"

git checkout -q dev
merge feature/webhook "Merge branch 'feature/webhook' into dev"
git branch -q -d feature/webhook
