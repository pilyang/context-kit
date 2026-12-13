#!/bin/sh
# Builds the "legacy-skills" fixture: jobmill, a small Python job queue on
# SQLite, whose architectures and decisions skills were written by hand under
# an older rule set (no context-kit marker), in Korean. Eight commits on main,
# one annotated tag v0.1.0 after the third. Planted problems for upgrade and
# cleanup: a source comment citing a decision file that does not exist, and a
# decision file that is neither indexed nor marked superseded.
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
GIT_AUTHOR_NAME='한지우'
GIT_AUTHOR_EMAIL='jiwoo.han@example.invalid'
GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME
GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL
export GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
tz=+0900
now=1772672400 # first commit lands one day later: 2026-03-06 10:00 +0900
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
mark() { # file marker-line — puts the marker line and a blank line on top of the file
  { printf '%s\n\n' "$2"; cat "$1"; } > "$1.tmp"
  mv "$1.tmp" "$1"
}

git init -q
git symbolic-ref HEAD refs/heads/main

ARCH=.claude/skills/architectures
DEC=.claude/skills/decisions

# --- commit 1: the queue, the worker, the command line ----------------------------
put .gitignore <<'EOF'
__pycache__/
*.pyc
.venv/
*.db
*.db-wal
*.db-shm
EOF

put pyproject.toml <<'EOF'
[project]
name = "jobmill"
version = "0.1.0"
description = "SQLite 기반 작업 큐"
requires-python = ">=3.11"
dependencies = []

[build-system]
requires = ["setuptools>=68"]
build-backend = "setuptools.build_meta"

[tool.setuptools.package-data]
jobmill = ["schema.sql"]
EOF

put README.md <<'EOF'
# jobmill

배치 서버 한 대에서 도는 작은 작업 큐입니다. 작업은 SQLite 파일 하나에 쌓이고, 워커가 가져가 실행합니다.
cron 으로 따로 돌던 스크립트들을 task 로 옮겨, 재시도와 실패 기록을 한곳에서 다룹니다.

## 실행

```bash
python -m jobmill worker                    # 워커 실행 (Ctrl-C 로 종료)
python -m jobmill enqueue <task> '<JSON>'   # 작업 넣기
python -m jobmill stats                     # 상태별 작업 수
```

Python 3.11 이상이 필요하고, 표준 라이브러리 외의 의존성은 없습니다.

## 설정

| 환경 변수 | 기본값 | 설명 |
|---|---|---|
| `JOBMILL_DB` | `jobmill.db` | 큐 SQLite 파일 경로. 로컬 디스크에 둡니다 |
| `JOBMILL_WORKERS` | `4` | 워커 스레드 수 |
| `JOBMILL_LEASE_SECONDS` | `60` | 워커가 작업 하나를 쥐고 있을 수 있는 시간 |

## task 추가

`jobmill/tasks/` 에 모듈을 만들고 `@task("이름")` 으로 함수를 등록한 뒤, `jobmill/tasks/__init__.py` 에서 import 합니다.
task 는 같은 payload 로 두 번 실행돼도 결과가 같아야 합니다.
EOF

put CLAUDE.md <<'EOF'
# CLAUDE.md

jobmill 저장소에서 작업할 때 지킬 내용.

## 명령어

- 테스트: `python -m unittest discover -s tests -t .`
- 워커 실행: `python -m jobmill worker`
- 작업 넣기: `python -m jobmill enqueue <task> '<JSON>'`

## 규칙

- 표준 라이브러리만 쓴다.
- task 함수는 `jobmill/tasks/` 아래 모듈에 두고 `@task` 로 등록한다.
- task 는 멱등으로 쓴다. 같은 작업이 두 번 실행될 수 있다.
- 커밋 메시지는 한국어, 첫 줄 50자 이내.
EOF

put jobmill/__init__.py <<'EOF'
"""SQLite 기반 작업 큐."""

__version__ = "0.1.0"
EOF

put jobmill/config.py <<'EOF'
"""환경 변수에서 설정을 읽는다."""

import os
from dataclasses import dataclass


@dataclass(frozen=True)
class Config:
    db_path: str
    workers: int
    lease_seconds: float


def load() -> Config:
    return Config(
        db_path=os.environ.get("JOBMILL_DB", "jobmill.db"),
        workers=int(os.environ.get("JOBMILL_WORKERS", "4")),
        lease_seconds=float(os.environ.get("JOBMILL_LEASE_SECONDS", "60")),
    )
EOF

put jobmill/schema.sql <<'EOF'
-- Queue 가 시작할 때마다 실행한다.
CREATE TABLE IF NOT EXISTS jobs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    task TEXT NOT NULL,
    payload TEXT NOT NULL,
    state TEXT NOT NULL DEFAULT 'queued',
    attempts INTEGER NOT NULL DEFAULT 0,
    run_after REAL NOT NULL,
    lease_owner TEXT,
    lease_until REAL,
    last_error TEXT,
    created_at REAL NOT NULL,
    finished_at REAL
);

CREATE INDEX IF NOT EXISTS jobs_ready ON jobs (state, run_after);
EOF

put jobmill/payload.py <<'EOF'
"""payload 직렬화."""

import base64
import pickle
from typing import Any


def encode(payload: dict[str, Any]) -> str:
    return base64.b64encode(pickle.dumps(payload)).decode("ascii")


def decode(text: str) -> dict[str, Any]:
    value = pickle.loads(base64.b64decode(text))
    if not isinstance(value, dict):
        raise ValueError("payload 는 dict 여야 합니다")
    return value
EOF

put jobmill/retry.py <<'EOF'
"""실패한 작업의 다음 실행 시각."""

RETRY_DELAY = 30.0
MAX_ATTEMPTS = 3


def next_delay(attempts: int) -> float:
    """attempts 번 실패한 뒤 다시 실행하기까지 기다릴 초."""
    return RETRY_DELAY


def should_retry(attempts: int, max_attempts: int = MAX_ATTEMPTS) -> bool:
    return attempts < max_attempts
EOF

put jobmill/registry.py <<'EOF'
"""task 이름 → 처리 함수."""

from collections.abc import Callable
from typing import Any

Handler = Callable[[dict[str, Any]], None]

_handlers: dict[str, Handler] = {}


def task(name: str) -> Callable[[Handler], Handler]:
    """함수를 task 로 등록한다. 이름은 enqueue 할 때 쓰는 이름이다."""

    def register(fn: Handler) -> Handler:
        if name in _handlers:
            raise ValueError(f"이미 등록된 task 입니다: {name}")
        _handlers[name] = fn
        return fn

    return register


def get(name: str) -> Handler:
    try:
        return _handlers[name]
    except KeyError:
        raise LookupError(f"등록되지 않은 task 입니다: {name}") from None
EOF

put jobmill/queue.py <<'EOF'
"""SQLite 작업 큐. 큐의 SQL 은 이 모듈에 둔다."""

import sqlite3
import threading
import time
from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass
from importlib import resources
from typing import Any

from . import payload as codec
from .retry import next_delay, should_retry

STATES = ("queued", "running", "retrying", "done", "dead")


@dataclass(frozen=True)
class Job:
    id: int
    task: str
    payload: dict[str, Any]
    attempts: int


class Queue:
    def __init__(self, path: str) -> None:
        self._conn = sqlite3.connect(path, check_same_thread=False, isolation_level=None)
        self._conn.row_factory = sqlite3.Row
        self._conn.execute("PRAGMA journal_mode = WAL")
        self._lock = threading.Lock()
        schema = resources.files("jobmill").joinpath("schema.sql").read_text(encoding="utf-8")
        self._conn.executescript(schema)

    @contextmanager
    def _tx(self) -> Iterator[sqlite3.Connection]:
        with self._lock:
            self._conn.execute("BEGIN IMMEDIATE")
            try:
                yield self._conn
            except BaseException:
                self._conn.execute("ROLLBACK")
                raise
            self._conn.execute("COMMIT")

    def enqueue(self, task: str, data: dict[str, Any], delay: float = 0.0) -> int | None:
        now = time.time()
        with self._tx() as db:
            cur = db.execute(
                "INSERT INTO jobs (task, payload, run_after, created_at) VALUES (?, ?, ?, ?)",
                (task, codec.encode(data), now + delay, now),
            )
        return cur.lastrowid

    def claim(self, owner: str, lease_seconds: float) -> Job | None:
        """실행할 작업 하나를 lease 로 가져온다. lease 가 끝난 running 작업도 가져온다."""
        now = time.time()
        with self._tx() as db:
            row = db.execute(
                "SELECT id, task, payload, attempts FROM jobs"
                " WHERE (state IN ('queued', 'retrying') AND run_after <= ?)"
                " OR (state = 'running' AND lease_until < ?)"
                " ORDER BY run_after, id LIMIT 1",
                (now, now),
            ).fetchone()
            if row is None:
                return None
            db.execute(
                "UPDATE jobs SET state = 'running', lease_owner = ?, lease_until = ?,"
                " attempts = attempts + 1 WHERE id = ?",
                (owner, now + lease_seconds, row["id"]),
            )
        return Job(row["id"], row["task"], codec.decode(row["payload"]), row["attempts"] + 1)

    def complete(self, job_id: int, owner: str) -> bool:
        with self._tx() as db:
            cur = db.execute(
                "UPDATE jobs SET state = 'done', lease_owner = NULL, lease_until = NULL,"
                " finished_at = ? WHERE id = ? AND lease_owner = ?",
                (time.time(), job_id, owner),
            )
        return cur.rowcount == 1

    def fail(self, job: Job, owner: str, error: str, max_attempts: int) -> str:
        """실패를 기록하고 새 상태(retrying 또는 dead)를 돌려준다."""
        now = time.time()
        if should_retry(job.attempts, max_attempts):
            state, run_after = "retrying", now + next_delay(job.attempts)
        else:
            state, run_after = "dead", now
        with self._tx() as db:
            db.execute(
                "UPDATE jobs SET state = ?, run_after = ?, last_error = ?,"
                " lease_owner = NULL, lease_until = NULL WHERE id = ? AND lease_owner = ?",
                (state, run_after, error, job.id, owner),
            )
        return state

    def stats(self) -> dict[str, int]:
        with self._lock:
            rows = self._conn.execute("SELECT state, COUNT(*) AS n FROM jobs GROUP BY state").fetchall()
        counts = {state: 0 for state in STATES}
        counts.update({r["state"]: r["n"] for r in rows})
        return counts
EOF

put jobmill/worker.py <<'EOF'
"""워커: 큐에서 작업을 가져와 실행한다. 프로세스 하나에 스레드 N개."""

import logging
import os
import signal
import socket
import threading

from . import registry
from .queue import Job, Queue
from .retry import MAX_ATTEMPTS

log = logging.getLogger(__name__)


class Worker:
    def __init__(self, queue: Queue, threads: int, lease_seconds: float, poll_interval: float = 1.0) -> None:
        self._queue = queue
        self._lease_seconds = lease_seconds
        self._poll_interval = poll_interval
        self._stop = threading.Event()
        prefix = f"{socket.gethostname()}:{os.getpid()}"
        self._owners = [f"{prefix}:{i}" for i in range(threads)]

    def run(self) -> None:
        signal.signal(signal.SIGTERM, lambda signum, frame: self._stop.set())
        threads = [threading.Thread(target=self._loop, args=(owner,), name=owner) for owner in self._owners]
        for t in threads:
            t.start()
        try:
            while not self._stop.wait(0.5):
                pass
        except KeyboardInterrupt:
            self._stop.set()
        log.info("종료 신호를 받았습니다. 진행 중인 작업이 끝나기를 기다립니다")
        for t in threads:
            t.join()

    def _loop(self, owner: str) -> None:
        while not self._stop.is_set():
            job = self._queue.claim(owner, self._lease_seconds)
            if job is None:
                self._stop.wait(self._poll_interval)
                continue
            self.run_one(job, owner)

    def run_one(self, job: Job, owner: str) -> None:
        try:
            registry.get(job.task)(job.payload)
        except Exception as exc:
            state = self._queue.fail(job, owner, repr(exc), MAX_ATTEMPTS)
            log.warning("작업 %d (%s) 실패, %s: %r", job.id, job.task, state, exc)
        else:
            self._queue.complete(job.id, owner)
EOF

put jobmill/tasks/__init__.py <<'EOF'
"""task 모듈. 여기에서 import 한 모듈의 task 가 registry 에 등록된다."""
EOF

put jobmill/__main__.py <<'EOF'
"""명령줄: python -m jobmill worker | enqueue <task> <payload-json> | stats"""

import argparse
import json
import logging

from . import config, tasks  # noqa: F401  tasks 를 import 해야 task 가 등록된다
from .queue import Queue
from .worker import Worker


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="jobmill")
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("worker", help="워커 실행")
    enqueue = sub.add_parser("enqueue", help="작업 넣기")
    enqueue.add_argument("task")
    enqueue.add_argument("payload", help="JSON 객체")
    enqueue.add_argument("--delay", type=float, default=0.0, help="실행까지 기다릴 초")
    sub.add_parser("stats", help="상태별 작업 수")
    args = parser.parse_args(argv)

    cfg = config.load()
    queue = Queue(cfg.db_path)
    if args.command == "worker":
        logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(threadName)s: %(message)s")
        Worker(queue, cfg.workers, cfg.lease_seconds).run()
    elif args.command == "enqueue":
        job_id = queue.enqueue(args.task, json.loads(args.payload), args.delay)
        print(job_id if job_id is not None else "duplicate")
    else:
        for state, count in queue.stats().items():
            print(f"{state}\t{count}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
EOF

commit "작업 큐, 워커, 명령줄 추가"

# --- commit 2: the two project skills, and the decisions made so far ---------------

# The rules of the decisions skill, as written by hand before context-kit.
decisions_rules() {
cat <<'EOF'
---
name: decisions
description: >
  이 프로젝트(jobmill, SQLite 기반 작업 큐)의 기술 결정 — 저장소·워커 실행 모델·재시도·payload 형식·운영 기본값 — 의
  근거와 히스토리를 기록·조회하는 skill. Use whenever a technical decision is made, changed, or reversed
  ("~로 가기로 했어", "X 대신 Y 로 바꾸자", "이 결정 기록해줘"), whenever someone asks why something was decided
  ("왜 Redis 안 쓰고 SQLite 야?", "재시도 간격은 왜 이래?", "이거 언제 정해진 거야?"), and BEFORE overturning or
  revisiting an existing decision, even if the user doesn't say "decision" explicitly.
  현재 구조 자체는 architectures skill 이 담당한다.
---

# Decisions — 결정의 근거와 히스토리

목적: 코드에서 역추적할 수 없는 맥락(근거, 기각한 대안, 외부 제약)을 보존한다.
문서 하나가 결정 하나의 불변 스냅샷이어야 "그때 왜 그랬는지" 를 그대로 믿을 수 있다.

역할 분담:
- 이 skill: "언제, 왜 그렇게 정했는가" — 히스토리
- architectures skill: "지금 구조가 어떤가" — 현재 상태. 구조에 영향이 있는 결정은 같은 턴에 그쪽 reference 도 갱신한다

## 기록 기준

다음 중 하나 이상에 해당하면 기록한다:
- 그럴듯한 대안을 비교하고 기각했다 — 모르는 작업자가 "왜 이렇게 안 했지?" 하며 되돌릴 수 있다
- 큐의 동작 방식이나 전체 방향을 정하거나 바꾼다 — 저장소, 작업 상태와 전이, 재시도 정책, payload 형식, 운영 기본값
- 코드에 보이지 않는 외부 제약이 근거다 — 배치 서버 환경, 웹훅을 받는 쪽과의 약속, 운영 요건

판정: "이 결정을 모르는 작업자가 되돌리거나 오해할 가능성이 있는가?"

기록하지 않는다:
- 네이밍·포매팅 같은 컨벤션 → CLAUDE.md
- 단일 함수 수준의 구현 선택 → 코드 주석

## 기록 — 결정이 생기거나 바뀔 때

1. `references/yyyymmdd_<kebab-case-title>.md` 를 `_template.md` 에서 복사해 새로 만든다. 날짜는 결정일이며 `date +%Y%m%d` 로 확인한다
2. 문서 하나 = 결정 하나. 독립적으로 뒤집힐 수 있는 결정이 섞여 있으면 나눈다
3. 결정·근거·검토한 대안을 bullet 로 쓴다. 비교는 표로 쓴다
4. 아래 Decision Index 맨 아래에 행을 추가한다. Index 가 곧 "현재 유효한 결정" 목록이다
5. 구조에 영향이 있으면 같은 턴에 architectures 의 reference 를 갱신하고, 결정 문서와 reference 가 서로 링크한다

## 불변성 — 기록된 결정을 다루는 규칙

- 기록된 문서는 고치지 않는다. 본문 수정과 파일 삭제는 사용자가 명시적으로 요청할 때만 한다
- 결정이 바뀌면 항상 새 문서를 쓴다. 뒤집힌 결정(supersede)은 세 가지로 처리한다:
  - 새 문서의 `Supersedes` 섹션에 옛 문서를 적는다
  - 옛 문서 맨 위에 `> Superseded by [yyyymmdd_new.md](yyyymmdd_new.md)` 1줄을 추가한다. 기록된 문서에 허용되는 유일한 수정이다
  - Index 에서 옛 문서 행을 지운다. 파일은 남긴다 — 히스토리 조사의 자료다
- 일부만 뒤집혔으면 부분 supersede 로 범위를 밝힌다:
  - 옛 문서 맨 위에 `> Superseded (부분) by [...](...) — <뒤집힌 부분> / <유효한 부분>` 1줄을 추가한다
  - 옛 문서의 Index 행은 남기고, 요약 끝에 `(YYYY-MM-DD <뒤집은 내용> 로 부분 대체)` 를 붙인다
- 파일 이름을 바꾸거나 옮길 때는 그 파일을 가리키는 링크를 찾아 함께 고친다:
  ```bash
  grep -rn "<옛 파일명>" .claude/skills CLAUDE.md
  ```

## 작성 규칙

- 기본 언어는 한국어. 기술 용어, module·class·함수 이름, 코드는 English 를 유지한다
- bullet 우선. 한 항목 = 한 줄
- 흐름·관계는 mermaid, 대안 비교는 표

## 조회 — 과거 결정을 물을 때

- Index 에서 관련 문서만 골라 읽는다
- Index 에 없는 문서는 "그때 왜 그렇게 했다가 바뀌었는지" 같은 히스토리 조사일 때만 `references/` 에서 직접 찾는다

## Decision Index

결정일 순. 요약은 결정의 핵심이며, 근거·대안은 문서에 있다.

| Date | Title | 요약 | Reference |
|---|---|---|---|
EOF
}

# Index rows, one per decision document; the *t variants carry the tails that
# partial supersedes added.
r0302='| 2026-03-02 | 큐 저장소로 SQLite 사용 | Redis·RabbitMQ 같은 별도 브로커 없이 SQLite 파일 하나(WAL 모드)를 큐로 쓴다. 단일 호스트 전제, 로컬 디스크에만 둔다. 측정 처리량 초당 약 900건으로 필요량(최대 초당 50건)을 넉넉히 넘는다 | [20260302_sqlite-as-queue-store.md](references/20260302_sqlite-as-queue-store.md) |'
r0303='| 2026-03-03 | 워커 실행 모델 | 프로세스 하나에 스레드 N개(`JOBMILL_WORKERS`, 기본 4), `Queue` 연결 하나를 lock 으로 공유, task 는 동기 함수, 종료 신호를 받으면 진행 중 작업이 끝날 때까지 기다린 뒤 종료 | [20260303_worker-runtime.md](references/20260303_worker-runtime.md) |'
r0303t='| 2026-03-03 | 워커 실행 모델 | 프로세스 하나에 스레드 N개(`JOBMILL_WORKERS`, 기본 4), `Queue` 연결 하나를 lock 으로 공유, task 는 동기 함수, 종료 신호를 받으면 진행 중 작업이 끝날 때까지 기다린 뒤 종료 (2026-04-01 종료 시 lease 반납 으로 부분 대체) | [20260303_worker-runtime.md](references/20260303_worker-runtime.md) |'
r0304='| 2026-03-04 | lease 기반 claim | claim 때 `lease_owner`·`lease_until` 을 쓰고, lease 가 끝난 `running` 작업은 다른 워커가 다시 가져간다. complete·fail 은 owner 가 일치할 때만 반영. 실행은 at-least-once, task 는 멱등 | [20260304_lease-based-claim.md](references/20260304_lease-based-claim.md) |'
r0305='| 2026-03-05 | 재시도 30초 고정 | 실패하면 30초 뒤 다시 실행, 최대 3회. 기존 cron 스크립트의 동작을 그대로 옮긴다 | [20260305_retry-fixed-interval.md](references/20260305_retry-fixed-interval.md) |'
r0306='| 2026-03-06 | payload pickle 저장 | payload 를 pickle 한 뒤 base64 로 저장. datetime 같은 Python 값을 그대로 넘긴다 | [20260306_payload-pickle.md](references/20260306_payload-pickle.md) |'
r0307a='| 2026-03-07 | 작업 상태 다섯 가지 | `queued`·`running`·`retrying`·`done`·`dead`. 재시도 대기는 `retrying` 으로 따로 두고, `done`·`dead` 는 끝난 상태로 다시 바뀌지 않는다 | [20260307_job-states.md](references/20260307_job-states.md) |'
r0307b='| 2026-03-07 | stats 출력 형식 | 상태마다 한 줄 `상태<TAB>건수`, 순서 고정(queued, running, retrying, done, dead), 0건인 상태도 출력 | [20260307_stats-output-format.md](references/20260307_stats-output-format.md) |'
r0310='| 2026-03-10 | payload 정규형 JSON | JSON 객체만 받고 sort_keys·compact separators 로 정규화해 저장. 외부 스크립트의 enqueue 와 보안 검토 지적으로 pickle 을 폐기(2026-03-06 결정 대체) | [20260310_payload-json-canonical.md](references/20260310_payload-json-canonical.md) |'
r0311='| 2026-03-11 | 중복 제거 키 | task 이름 + 정규형 payload 의 SHA-256 을 키로 `dedupe` 테이블에 영구 보관. 같은 키면 enqueue 하지 않고 duplicate 출력. 키 확인과 작업 추가는 한 트랜잭션 | [20260311_dedupe-key.md](references/20260311_dedupe-key.md) |'
r0311t='| 2026-03-11 | 중복 제거 키 | task 이름 + 정규형 payload 의 SHA-256 을 키로 `dedupe` 테이블에 영구 보관. 같은 키면 enqueue 하지 않고 duplicate 출력. 키 확인과 작업 추가는 한 트랜잭션 (2026-04-08 보관 기간 24시간 으로 부분 대체) | [20260311_dedupe-key.md](references/20260311_dedupe-key.md) |'
r0318='| 2026-03-18 | 재시도 지수 백오프 + full jitter | 0 ~ min(600, 15×2^(n-1))초 균등 난수만큼 기다린다. 웹훅 대상 장애 복구 직후 30초 고정 재시도가 몰려(초당 190건) rate limit 에 걸린 실측이 근거. 2026-03-05 결정 대체 | [20260318_retry-exponential-backoff.md](references/20260318_retry-exponential-backoff.md) |'
r0320='| 2026-03-20 | 기본 최대 시도 5회 | `retry.MAX_ATTEMPTS` 3 → 5. 백오프로 바꾼 뒤 웹훅 대상 재시작(2~3분)을 넘기지 못하고 dead 가 되던 문제 | [20260320_default-max-attempts.md](references/20260320_default-max-attempts.md) |'
r0401='| 2026-04-01 | 종료 시 lease 반납 | 종료 신호를 받으면 진행 중 작업을 기다리지 않고 lease 를 반납(`queued`, attempts 되돌림)한 뒤 바로 끝낸다. 느린 웹훅 대상 때문에 배포가 4분 넘게 멈춘 일이 계기 | [20260401_worker-shutdown-lease-release.md](references/20260401_worker-shutdown-lease-release.md) |'
r0408='| 2026-04-08 | 중복 제거 키 24시간 보관 | 만든 지 24시간 지난 키는 enqueue 때 지운다. 매일 같은 payload 로 도는 정기 작업이 둘째 날부터 duplicate 로 걸러지던 문제 | [20260408_dedupe-window.md](references/20260408_dedupe-window.md) |'

decisions_skill() { # rows...
  { decisions_rules; printf '%s\n' "$@"; } > $DEC/SKILL.md
}

architectures_rules() {
cat <<'EOF'
---
name: architectures
description: >
  이 프로젝트(jobmill, SQLite 기반 작업 큐)의 구조 — 컴포넌트, enqueue 에서 완료까지의 흐름, 외부 접점, 불변식 — 을
  항상 최신 상태로 기록·유지하는 skill. references/ 아래에 구조 문서를 나누어 두고 필요한 문서만 읽는다.
  Use whenever: (1) 구조·흐름 파악이 필요할 때 — "구조 알려줘", "작업이 어떻게 처리돼?", "lease 는 언제 풀려?",
  "how does the worker pick a job" — 코드를 뒤지기 전에 references 를 먼저 본다;
  (2) 구조에 영향을 주는 코드 작업을 시작하거나 마쳤을 때 — module 추가·이동·삭제, Queue 의 SQL·상태 전이 변경,
  worker 실행 방식 변경, task 추가, 외부 접점(SQLite 파일, 웹훅 대상) 변경 — 작업 완료 후 같은 턴에 관련 문서를 갱신한다;
  (3) "/architectures", "구조 문서 확인", "구조 문서 갱신" 명시 요청.
  결정의 근거·히스토리는 decisions skill 이 담당한다.
---

# Architectures — 현재 구조의 단일 소스

목적: 구조 문서가 항상 코드의 현재 상태를 반영한다.
낡은 문서는 잘못된 전제로 작업하게 만들므로, 적게 기록하고 기록한 것은 확실히 최신으로 유지한다.

역할 분담:
- 이 skill: "지금 구조가 어떤가" — 현재 상태만
- decisions skill: "왜 그렇게 정했는가" — 히스토리. 무게 있는 결정은 그쪽에 기록하고 여기서는 링크한다

## 기록 기준

판정: "코드 1~2개 파일을 5분 읽어서 알 수 있는가?" — 알 수 있으면 코드가 곧 문서다.

기록한다:
- 여러 파일·module 에 걸친 흐름 — enqueue → claim → task 실행 → complete·fail
- 경계와 외부 접점 — SQLite 파일, 명령줄, task 가 부르는 웹훅 대상
- 어기면 조용히 깨지는 불변식·제약 — 예: complete·fail 은 lease_owner 가 일치할 때만 반영된다
- why 노트 — 되돌릴 위험이 있거나 코드에 안 보이는 제약이 근거일 때, 해당 구조 옆에 1~3줄

코드에 맡긴다: 함수 시그니처, 단일 파일 내부 로직, 디렉토리 트리, 환경 변수 목록(`config.py` 와 README 가 단일 소스).

`references/overview.md` 는 항상 유지한다. 전체를 컴포넌트 수준에서 보여주는 진입점이며, 상세는 개별 reference 로 나눈다.

## 작성 규칙

- 기본 언어는 한국어. 기술 용어, module·class·함수 이름, 코드는 English 를 유지한다
- 흐름·관계가 노드 3개 이상이면 mermaid, 같은 속성 축의 나열은 표, 산문은 why 와 불변식 설명에만
- 다이어그램·표에 담은 내용은 산문으로 반복하지 않는다
- bullet 한 항목 = 한 줄
- 문서당 200줄 이내. 넘으면 "코드에 맡긴다" 항목이 섞인 것이니 덜어내거나 나눈다
- 현재 상태만 쓴다. 이전 값·변경 이력은 git 과 decisions 가 보존한다
- 아직 구현되지 않은 설계는 아래 테이블의 내용 칸에 구현 상태를 적거나 `(예정)` 으로 표기해 구분한다
- 구조가 사라지면 붙어 있던 why 노트도 함께 지운다

## 읽기 — 구조 파악이 필요할 때

1. 아래 Reference 테이블에서 관련 문서만 골라 읽는다
2. 문서가 마지막으로 바뀐 커밋 이후 `paths` 에 커밋이 있는지로 최신성을 판정한다. 기준 커밋은 문서에 적지 않고 git 에서 얻는다:
   ```bash
   git log --oneline $(git log -1 --format=%h -- <문서 경로>)..HEAD -- <paths...>
   ```
   - 출력 없음: 최신이다. 그대로 쓴다
   - 출력 있음: 커밋이 문서와 어긋나면 먼저 갱신한 뒤 쓰고, 어긋남이 없으면 frontmatter 의 `last-verified` 만 오늘로 올린다 (문서가 바뀌어야 기준 커밋이 앞으로 간다)
3. 문서에 없는 질문이면 코드를 읽어 답하고, 기록 기준에 맞으면 새 reference 로 남긴다

## 갱신 — 구조가 바뀌었을 때

구조에 영향을 주는 작업을 마친 같은 턴에:

1. 영향받는 reference 를 갱신한다. 새 영역이면 `references/_template.md` 를 복사하고 아래 테이블에 행을 추가한다
2. `last-verified` 를 오늘 날짜로 올린다
3. 컴포넌트 수준에 영향이 있으면 `overview.md` 도 갱신한다
4. 무게 있는 결정이 포함되면 decisions 에 먼저 기록하고 why 노트에서 링크한다

문서 갱신은 코드 변경과 같은 커밋에 넣는다. 같은 커밋이면 그 커밋이 기준 커밋이 되어 판정에 걸리지 않는다. 오타 수정처럼 문서만 고치는 커밋도 기준 커밋을 옮기므로, 그때 `paths` 의 코드와 어긋남이 없는지 함께 확인한다.

## 명시 호출 — `/architectures`

- 인자 없음: 모든 reference 에 위 `git log` 판정을 돌려 상태를 표로 보고한다. 갱신은 사용자 확인 후 한다
- `update` 또는 영역 지정: 해당 문서를 검증하고 바로 갱신한다

## Reference 문서 형식

`references/_template.md` 를 복사해 시작한다. `paths` 는 문서가 실제로 설명하는 코드 경로만 넣는다. 넓게 잡으면 무관한 커밋마다 검증이 걸려 판정이 무의미해진다.

## Reference 테이블

| 문서 | 내용 | 대상 영역 |
|---|---|---|
EOF
}

a_overview='| [overview.md](references/overview.md) | 전체 컴포넌트 맵, enqueue 에서 complete·fail 까지의 흐름, 외부 접점(SQLite 파일, 명령줄, task 가 부르는 외부 시스템), at-least-once 불변식 요약 | 전체 (`jobmill/__main__.py`, `jobmill/queue.py`, `jobmill/worker.py`, `jobmill/registry.py`) |'
a_claim='| [claim-and-lease.md](references/claim-and-lease.md) | 워커가 작업을 가져가는 방식(lease), lease 만료와 재claim, 종료 처리, owner 일치 조건과 at-least-once 제약 — 구현 완료 | `jobmill/queue.py`, `jobmill/worker.py`, `jobmill/schema.sql` |'
a_retry='| [retry-and-failure.md](references/retry-and-failure.md) | 상태 전이(queued·running·retrying·done·dead), 지수 백오프와 full jitter, 최대 시도 뒤 dead 처리 — 구현 완료 | `jobmill/retry.py` |'

architectures_skill() { # rows...
  { architectures_rules; printf '%s\n' "$@"; } > $ARCH/SKILL.md
}

mkdir -p $DEC/references $ARCH/references
decisions_skill "$r0302" "$r0303" "$r0304" "$r0305" "$r0306" "$r0307a" "$r0307b"
architectures_skill "$a_overview" "$a_claim"

put $DEC/references/_template.md <<'EOF'
# <결정 제목>

<!-- 파일명: yyyymmdd_<kebab-case-title>.md — 날짜는 결정일. 이 문서는 결정의 불변 스냅샷이다. 기록한 뒤에는 Superseded 마킹 1줄만 추가할 수 있다. -->

- **결정일**: YYYY-MM-DD

## 결정

- 무엇을 결정했는가. 한두 줄

## 근거

- 왜 이 선택인가. 코드에서 역추적할 수 없는 맥락(외부 제약, 측정 결과, 운영 요건)

## 검토한 대안 <!-- 비교한 대안이 없으면 섹션 삭제 -->

| 대안 | 기각 이유 |
|---|---|
| <대안> | <한 줄> |

## Supersedes <!-- 해당 없으면 섹션 삭제 -->

- [yyyymmdd_old.md](yyyymmdd_old.md) — 뒤집은 결정. 옛 문서 상단 마킹과 Index 제거를 함께 한다
EOF

put $ARCH/references/_template.md <<'EOF'
---
last-verified: <YYYY-MM-DD>
paths:
  # 이 문서가 실제로 설명하는 코드 경로만. 최신성 판정(문서의 마지막 커밋..HEAD 사이 <paths> 커밋 유무)에 쓴다.
  - jobmill/...
---

# <제목 — 다루는 구조·흐름의 이름>

<!--
작성 규칙 요약 (상세는 SKILL.md):
- 여러 파일·module 에 걸친 흐름, 외부 접점, 불변식만. 한 파일에서 읽히는 내용은 코드에 맡긴다.
- 한국어 기본, 기술 용어·이름·코드는 English.
- 흐름·관계(노드 3개 이상)는 mermaid, 같은 속성 축의 나열은 표, 산문은 why 와 불변식 설명에만.
- 현재 상태만. 미구현 설계는 (예정) 표기. 200줄 이내.
-->

## 흐름

```mermaid
flowchart LR
    A[입력] --> B[처리] --> C[출력]
```

## 컴포넌트 <!-- 같은 속성 축으로 나열할 것이 있을 때만. 없으면 섹션 삭제 -->

| 항목 | 책임 |
|---|---|
| <항목> | <한 줄> |

## 불변식·제약

- <어기면 조용히 깨지는 규칙>

> **why:** <1~3줄. 관련 결정: [yyyymmdd_slug.md](../../decisions/references/yyyymmdd_slug.md)>
EOF

put $ARCH/references/overview.md <<'EOF'
---
last-verified: 2026-03-07
paths:
  - jobmill/__main__.py
  - jobmill/queue.py
  - jobmill/worker.py
  - jobmill/registry.py
---

# jobmill 전체 구조

## 흐름

```mermaid
flowchart LR
    CLI[__main__.py enqueue] --> QE[Queue.enqueue]
    QE --> DB[(SQLite JOBMILL_DB)]
    W[Worker 스레드] -->|claim| QC[Queue.claim]
    QC --> DB
    W --> R[registry.get] --> T[task 함수]
    W -->|성공| C[Queue.complete]
    W -->|예외| F[Queue.fail]
    C --> DB
    F --> DB
```

## 컴포넌트

| 컴포넌트 | 책임 |
|---|---|
| `__main__.py` | 명령줄: `worker`, `enqueue`, `stats` |
| `queue.py` | 큐 SQL. enqueue, claim(lease), complete, fail, stats |
| `worker.py` | 스레드 N개가 claim → 실행 → complete·fail 을 반복 |
| `registry.py` | task 이름 → 함수. `@task("이름")` 으로 등록 |
| `payload.py` | payload 직렬화 |
| `retry.py` | 실패 뒤 다음 실행 시각과 재시도 여부 |
| `tasks/` | task 모듈. `tasks/__init__.py` 에서 import 될 때 registry 에 등록된다 |

## 외부 접점

- SQLite 파일 `JOBMILL_DB`: 로컬 디스크에만 둔다
- 명령줄 `python -m jobmill ...`: 다른 팀의 스크립트가 `enqueue` 를 부른다
- task 가 부르는 외부 시스템 (웹훅 대상 등)

## 불변식 요약

- 실행은 at-least-once 다. task 는 같은 payload 로 두 번 실행돼도 결과가 같아야 한다
- 큐 접근은 `Queue` 의 lock 과 `BEGIN IMMEDIATE` 트랜잭션 하나로 직렬화된다
EOF

claim_front() { # last-verified
  printf -- '---\nlast-verified: %s\npaths:\n  - jobmill/queue.py\n  - jobmill/worker.py\n  - jobmill/schema.sql\n---\n\n' "$1"
}
claim_body() {
cat <<'EOF'
# claim 과 lease

## 흐름

```mermaid
sequenceDiagram
    participant W as Worker 스레드
    participant Q as Queue
    participant DB as SQLite
    W->>Q: claim(owner, lease_seconds)
    Q->>DB: BEGIN IMMEDIATE, 실행할 작업 1건 SELECT
    Q->>DB: state=running, lease_owner, lease_until, attempts+1
    Q-->>W: Job
    W->>W: task 실행
    W->>Q: complete 또는 fail (owner 가 일치할 때만 반영)
```

## 가져갈 수 있는 작업

| 조건 | 뜻 |
|---|---|
| `state IN ('queued', 'retrying') AND run_after <= now` | 대기 중이고 실행 시각이 됨 |
| `state = 'running' AND lease_until < now` | lease 가 끝난 작업. 워커가 죽었거나 lease 보다 오래 걸림 |

EOF
}
claim_invariants() {
cat <<'EOF'
## 불변식·제약

- complete·fail 은 `lease_owner` 가 일치할 때만 반영된다. lease 가 끝나 다른 워커가 가져간 작업에 늦게 도착한 결과는 버려진다
- owner 는 `호스트:pid:스레드번호` 다. 프로세스가 재시작하면 owner 가 바뀐다
- 실행은 at-least-once 다. task 는 멱등이어야 한다
- task 실행 시간이 `JOBMILL_LEASE_SECONDS` 를 넘으면 같은 작업이 두 워커에서 동시에 돈다

> **why:** claim 때 상태만 바꾸면 워커가 죽은 작업이 `running` 에 영원히 남는다. 관련 결정: [20260304_lease-based-claim.md](../../decisions/references/20260304_lease-based-claim.md)

> **why:** 저장소가 SQLite 파일 하나라 claim 은 `BEGIN IMMEDIATE` 트랜잭션으로 직렬화된다. 관련 결정: [20260302_sqlite-as-queue-store.md](../../decisions/references/20260302_sqlite-as-queue-store.md)
EOF
}

claim_shutdown_waits() {
cat <<'EOF'
## 종료 처리

- 종료 신호(Ctrl-C, SIGTERM)를 받으면 새 claim 을 멈추고, 각 스레드가 진행 중인 작업을 끝낼 때까지 기다린다

EOF
}
claim_why_waits() {
cat <<'EOF'

> **why:** 종료 때 진행 중인 작업을 기다리는 것은 끊긴 작업이 lease 만료까지 묶이지 않게 하려는 것이다. 관련 결정: [20260303_worker-runtime.md](../../decisions/references/20260303_worker-runtime.md)
EOF
}
{ claim_front 2026-03-07; claim_body; claim_shutdown_waits; claim_invariants; claim_why_waits; } > $ARCH/references/claim-and-lease.md

put $DEC/references/20260302_sqlite-as-queue-store.md <<'EOF'
# 큐 저장소로 SQLite 사용

- **결정일**: 2026-03-02

## 결정

- 작업 큐의 저장소는 SQLite 파일 하나(`JOBMILL_DB`)다. Redis, RabbitMQ 같은 별도 브로커를 두지 않는다
- 연결은 WAL 모드로 연다. enqueue 하는 쪽과 워커는 같은 호스트에서 같은 파일을 연다
- 여러 호스트에 워커를 나눠 돌리는 구성은 지원하지 않는다

## 배경

jobmill 은 배치 서버 한 대에서 cron 으로 돌던 스크립트 열두 개를 하나의 큐로 모으려고 시작했다.
스크립트마다 재시도와 중복 방지를 따로 구현하고 있었고, 실패한 작업은 로그를 뒤져야만 알 수 있었다.
처음 이야기가 나온 것은 2월 셋째 주 운영 회의였고, 그때는 "어차피 큐면 Redis 를 쓰자" 는 의견이 많았다.

## 검토 과정

### 1차 검토 (2026-02-23)

- Redis + RQ 를 먼저 검토했다. 사내에 Redis 를 운영해 본 사람이 있었고 예제도 많았다
- 문제는 배치 서버에 Redis 가 없다는 점이었다. 설치는 가능하지만 운영 팀이 관리 대상을 늘리는 데 반대했다
- RQ 는 pickle 로 작업을 직렬화한다. 이 점은 나중에 payload 형식을 정할 때 다시 이야기가 나왔다
- RabbitMQ 는 처음부터 과하다는 의견이 많아 깊게 보지 않았다

### 2차 검토 (2026-02-26)

- SQLite 로 큐를 만들 수 있는지 시험했다. 걱정은 두 가지였다: 동시 쓰기와 처리량
- 동시 쓰기: WAL 모드에서도 writer 는 하나뿐이지만, 트랜잭션이 짧으면 `BEGIN IMMEDIATE` 대기가 문제 되지 않았다
- 처리량은 아래 측정으로 확인했다

### 측정 (2026-02-27, 배치 서버, SSD)

| 조건 | 결과 |
|---|---|
| 워커 스레드 4, 빈 작업, WAL | 초당 약 900건 claim·complete |
| 워커 스레드 8, 빈 작업, WAL | 초당 약 950건. 4개와 차이가 거의 없다 |
| 워커 스레드 4, rollback journal | 초당 약 210건. `database is locked` 가 간헐적으로 발생 |
| enqueue 1만 건 연속 | 3.1초 |

- 지금 스크립트들이 만드는 작업은 하루 2만 건, 몰릴 때 초당 50건 정도다. 여유가 충분하다
- rollback journal 모드는 잠금 오류가 나서 WAL 을 필수로 정했다

### 최종 논의 (2026-03-02)

- 운영 팀은 "파일 하나만 백업하면 된다" 는 점을 가장 크게 봤다
- 여러 호스트로 늘려야 할 때가 오면 그때 브로커를 다시 검토하기로 했다. 지금은 그런 계획이 없다
- 회의에서 나온 걱정 하나: NFS 위에 SQLite 파일을 두면 잠금이 깨진다. 배치 서버의 로컬 디스크에만 둔다
- 큐를 SQL 로 바로 들여다볼 수 있다는 점은 운영 팀이 따로 요청한 것이기도 하다

## 근거

- 배치 서버 한 대에서만 돈다. 브로커를 추가하면 운영 대상이 늘어난다 (운영 팀 요건)
- 측정한 처리량(초당 약 900건)이 필요한 양(최대 초당 50건)보다 훨씬 크다
- 큐 상태를 SQL 로 바로 볼 수 있어 실패 조사가 쉽다
- 백업과 이전이 파일 복사 하나로 끝난다

## 검토한 대안

| 대안 | 기각 이유 |
|---|---|
| Redis + RQ | 배치 서버에 Redis 가 없고 운영 대상이 늘어난다. 작업을 pickle 로 직렬화한다 |
| RabbitMQ | 단일 호스트 큐에 비해 운영 부담이 크다 |
| PostgreSQL `SKIP LOCKED` | 배치 서버에 PostgreSQL 이 없다. Redis 와 같은 이유 |
| 디렉터리 큐 (작업마다 파일 하나) | 재시도와 상태 조회를 직접 만들어야 하고, rename 만으로는 상태 전이의 원자성을 맞추기 어렵다 |

## 남은 걱정

- 디스크가 가득 차면 enqueue 가 실패한다. 디스크 사용량 경보는 운영 팀 대시보드에 추가했다
- `done` 작업이 계속 쌓인다. 정리 방식은 따로 정한다
EOF

put $DEC/references/20260303_worker-runtime.md <<'EOF'
# 워커 실행 모델

- **결정일**: 2026-03-03

## 결정

- 워커는 프로세스 하나에 스레드 N개로 돈다. N 은 `JOBMILL_WORKERS` (기본 4)
- 모든 스레드가 `Queue` 객체 하나(SQLite 연결 하나)를 공유한다. 큐 접근은 `Queue` 안의 lock 으로 직렬화한다
- task 함수는 동기 함수다. asyncio 는 쓰지 않는다
- 종료 신호(Ctrl-C, SIGTERM)를 받으면 새 작업을 가져오지 않고, 진행 중인 작업이 끝날 때까지 기다린 뒤 끝난다

## 배경

옮겨 올 cron 스크립트 열두 개 가운데 아홉 개가 HTTP 호출이나 파일 복사처럼 I/O 를 기다리는 일이다.
CPU 를 오래 쓰는 작업은 월말 정산 리포트 하나뿐이고, 그것도 한 달에 한 번이다.
그래서 처음부터 "동시에 여러 개를 기다릴 수 있으면 된다" 는 쪽으로 이야기가 모였다.

## 검토 과정

### 프로세스냐 스레드냐 (2026-03-02)

- `multiprocessing` 풀을 먼저 시험했다. 작업마다 프로세스로 넘기려면 payload 와 task 함수를 pickle 해야 했다
- task 함수를 모듈 수준에 두지 않으면 pickle 이 안 돼서, 기존 스크립트를 옮길 때마다 구조를 바꿔야 했다
- 스레드로 바꾸니 기존 스크립트의 함수를 그대로 `@task` 로 감쌀 수 있었다
- GIL 은 I/O 대기 중에는 풀리므로 이 작업들에는 문제가 되지 않았다

### asyncio (2026-03-02)

- 기존 스크립트가 `urllib`, `shutil` 같은 동기 라이브러리를 쓴다. asyncio 로 가면 전부 다시 써야 한다
- 팀에 asyncio 를 써 본 사람이 한 명뿐이었다

### 연결 공유 (2026-03-03)

- 스레드마다 연결을 열면 `BEGIN IMMEDIATE` 경합이 늘고, 측정에서 `database is locked` 가 가끔 났다
- 연결 하나를 lock 으로 묶어도 claim 트랜잭션이 짧아서 처리량 차이는 측정 오차 수준이었다 (스레드 4개, 둘 다 초당 약 900건)

### 종료 처리 (2026-03-03)

- 배포 때 워커를 재시작한다. 진행 중인 작업을 끊으면 그 작업은 lease 가 끝날 때까지(기본 60초) 아무도 가져가지 못한다
- 대부분의 작업이 수 초 안에 끝나므로, 기다렸다가 끝내는 쪽이 배포를 크게 늦추지 않는다고 봤다
- 기다리는 시간에 상한은 두지 않았다. 필요하면 나중에 정한다

## 근거

- 작업 대부분이 I/O 대기라 스레드로 충분하다
- 기존 스크립트의 동기 코드를 그대로 옮길 수 있다
- 배포 때 진행 중인 작업을 끊지 않는다

## 검토한 대안

| 대안 | 기각 이유 |
|---|---|
| `multiprocessing` 워커 풀 | task 함수와 payload 를 pickle 해야 해서 기존 스크립트 구조를 바꿔야 한다 |
| asyncio | 기존 동기 라이브러리를 전부 바꿔야 한다. 팀 경험 부족 |
| 스레드마다 SQLite 연결 | 잠금 경합이 늘고 처리량 이득이 없다 |
| 종료 신호에 바로 종료 | 진행 중인 작업이 lease 만료까지 묶인다 |

## 남은 걱정

- 월말 정산 리포트가 도는 동안에는 GIL 때문에 다른 스레드의 claim 이 조금 늦어진다. 한 달에 한 번이라 받아들였다
- 스레드 수를 늘려도 처리량이 늘지 않는 지점은 측정에서 8개 근처였다. 기본값은 4로 둔다
- 종료를 기다리는 동안 배포 스크립트가 멈춰 있는 것이 문제가 되면 다시 본다
EOF

put $DEC/references/20260304_lease-based-claim.md <<'EOF'
# lease 기반 claim

- **결정일**: 2026-03-04

## 결정

- 워커는 작업을 가져갈 때 `state='running'`, `lease_owner`, `lease_until = 지금 + JOBMILL_LEASE_SECONDS` 를 한 트랜잭션에서 쓴다
- `lease_until` 이 지난 `running` 작업은 다른 워커가 다시 가져갈 수 있다
- `complete`·`fail` 은 `lease_owner` 가 일치할 때만 반영한다
- 결과적으로 실행은 at-least-once 다. task 는 멱등으로 쓴다

## 배경

첫 시제품(2026-02-28)은 claim 때 `state` 만 `running` 으로 바꿨다.
시험 중 워커 프로세스를 `kill -9` 로 죽이자, 그때 실행 중이던 작업 세 건이 `running` 으로 남아 다시는 실행되지 않았다.
손으로 `UPDATE jobs SET state='queued'` 를 돌려 살렸는데, 운영에서는 이것을 누가 알아챌지 정해진 사람이 없었다.

## 검토 과정

### 1차: heartbeat (2026-03-02)

- 워커가 10초마다 `workers` 테이블에 살아 있다고 쓰고, 감시 스레드가 죽은 워커의 작업을 되돌리는 방식을 먼저 그렸다
- 감시 스레드를 어느 프로세스가 돌릴지, 감시 스레드가 죽으면 어떻게 되는지에서 막혔다
- 테이블과 스레드가 하나씩 늘어나는 데 비해 얻는 것은 lease 와 같았다

### 2차: lease (2026-03-03)

- 작업 행 자체에 만료 시각을 쓰면 감시자가 필요 없다. claim 하는 쪽이 만료된 lease 를 보고 가져가면 된다
- 걱정: task 가 lease 보다 오래 걸리면 두 워커가 같은 작업을 동시에 돌린다
- 지금 작업 중 가장 긴 것이 월말 정산 리포트로 약 40초다. 기본 lease 를 60초로 잡았다
- 더 긴 작업이 생기면 lease 연장(`lease_until` 갱신)을 추가하기로 했다

### owner 확인 (2026-03-04)

- lease 가 끝나 다른 워커가 가져간 작업에, 원래 워커의 `complete` 가 늦게 도착하는 경우를 시험했다
- owner 를 확인하지 않으면 두 번째 워커가 아직 실행 중인데 `done` 이 된다
- 그래서 `WHERE id = ? AND lease_owner = ?` 를 모든 상태 변경에 붙였다

### 다시 시험 (2026-03-04)

| 시나리오 | 결과 |
|---|---|
| 실행 중 워커를 `kill -9` | 60초 뒤 다른 워커가 가져가 끝냄 |
| lease 를 5초로 줄이고 10초 걸리는 task | 두 워커가 동시에 실행, 늦은 `complete` 는 버려짐 |
| 배치 서버 재부팅 | 재부팅 뒤 첫 claim 에서 모두 다시 실행 |

- 두 번째 시나리오 때문에 "task 는 멱등" 을 README 와 CLAUDE.md 에도 적기로 했다

## 근거

- 워커가 어떻게 죽어도(`kill -9`, 서버 재부팅) 작업이 lease 시간 뒤에 저절로 돌아온다
- 감시 프로세스가 따로 필요 없다
- 기존 cron 스크립트들도 실패하면 다시 돌리는 전제라 at-least-once 를 받아들일 수 있다

## 검토한 대안

| 대안 | 기각 이유 |
|---|---|
| claim 때 `state` 만 바꾸기 | 워커가 죽으면 작업이 `running` 에 영원히 남는다 (시제품에서 재현) |
| heartbeat 테이블과 감시 스레드 | 감시자를 누가 돌리고 감시자가 죽으면 어떻게 할지가 남는다 |
| claim 때 행 삭제 | 워커가 죽으면 작업이 사라진다 |
| exactly-once (실행 기록 테이블과 2단계 커밋) | task 가 부르는 외부 시스템까지 묶을 수 없어 의미가 없다 |
EOF

put $DEC/references/20260305_retry-fixed-interval.md <<'EOF'
# 재시도는 30초 고정 간격

- **결정일**: 2026-03-05

## 결정

- 실패한 작업은 30초 뒤에 다시 실행한다
- 최대 3회 시도한다. 세 번째 실패 뒤에는 `dead` 로 둔다

## 근거

- 옮겨 오는 cron 스크립트 대부분이 30초 뒤 한 번 더 시도하는 방식이었다. 동작을 바꾸지 않고 옮기는 것이 이번 목표다

## 검토한 대안

| 대안 | 기각 이유 |
|---|---|
| 지수 백오프 | 작업 수가 적어 지금은 필요 없다고 봤다 |
| 재시도 없음 | 일시적인 네트워크 오류로 작업이 바로 실패한다 |
EOF

put $DEC/references/20260306_payload-pickle.md <<'EOF'
# payload 는 pickle 로 저장

- **결정일**: 2026-03-06

## 결정

- payload 는 `pickle` 한 뒤 base64 문자열로 `jobs.payload` 에 저장한다

## 근거

- `datetime`, `Decimal`, `Path` 같은 값을 그대로 넘길 수 있다. 기존 스크립트들이 이런 값을 인자로 받는다
- 같은 코드베이스 안에서만 enqueue 하므로 호환성 문제는 없다고 봤다

## 검토한 대안

| 대안 | 기각 이유 |
|---|---|
| JSON | `datetime` 같은 값을 문자열로 바꾸는 코드를 task 마다 써야 한다 |
EOF

put $DEC/references/20260307_job-states.md <<'EOF'
# 작업 상태 다섯 가지

- **결정일**: 2026-03-07

## 결정

- 작업 상태는 `queued`, `running`, `retrying`, `done`, `dead` 다섯 가지다
- `retrying` 은 실패한 뒤 `run_after` 를 기다리는 상태다. `queued` 와 따로 둔다
- `done` 과 `dead` 는 끝난 상태다. 다시 바뀌지 않는다

## 근거

- `stats` 에서 처음 들어온 작업과 재시도를 기다리는 작업을 나눠 보고 싶다는 요청이 있었다

## 상태 전이

| 지금 | 사건 | 다음 |
|---|---|---|
| `queued` | claim | `running` |
| `retrying` | claim | `running` |
| `running` | complete | `done` |
| `running` | fail, 시도 남음 | `retrying` |
| `running` | fail, 시도 없음 | `dead` |
EOF

put $DEC/references/20260307_stats-output-format.md <<'EOF'
# stats 출력 형식

- **결정일**: 2026-03-07

## 결정

- `python -m jobmill stats` 는 상태마다 한 줄, `상태<TAB>건수` 로 출력한다
- 순서는 `queued`, `running`, `retrying`, `done`, `dead` 로 고정하고, 0건인 상태도 출력한다

## 근거

- 사람이 보기에도, `grep`·`awk` 로 읽기에도 쉽다
- 순서가 고정되어야 두 번 실행한 결과를 `diff` 로 비교할 수 있다

## 검토한 대안

| 대안 | 기각 이유 |
|---|---|
| JSON 출력 | 터미널에서 바로 읽기 불편하다 |
EOF

cat >> CLAUDE.md <<'EOF'

## 프로젝트 skill

- 구조를 파악하거나 구조를 바꾸는 작업을 할 때는 `architectures` skill 로 현재 구조를 먼저 읽고, 작업을 마치면 같은 턴에 구조 문서를 갱신한다.
- 기술 결정을 내리거나 바꾸면 `decisions` skill 에 기록한다. 이미 정한 것을 바꾸기 전에는 Decision Index 를 먼저 본다.
EOF

commit "프로젝트 skill 추가, 지금까지의 결정 기록"

# --- commit 3: canonical JSON payloads and deduplication ----------------------------
skip 4

put jobmill/payload.py <<'EOF'
"""payload 직렬화. 큐에는 정규형 JSON 문자열로 저장한다."""

import json
from typing import Any

# 같은 내용은 늘 같은 문자열이어야 한다 (중복 제거 키가 이 문자열로 계산된다).
# 근거: .claude/skills/decisions/references/20260310_payload-json-canonical.md


def encode(payload: dict[str, Any]) -> str:
    if not isinstance(payload, dict):
        raise ValueError("payload 는 JSON 객체여야 합니다")
    return json.dumps(payload, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def decode(text: str) -> dict[str, Any]:
    value = json.loads(text)
    if not isinstance(value, dict):
        raise ValueError("payload 는 JSON 객체여야 합니다")
    return value
EOF

cat >> jobmill/schema.sql <<'EOF'

CREATE TABLE IF NOT EXISTS dedupe (
    key TEXT PRIMARY KEY,
    job_id INTEGER NOT NULL,
    created_at REAL NOT NULL
);
EOF

put jobmill/dedupe.py <<'EOF'
"""enqueue 중복 제거. Queue 의 트랜잭션 안에서 부른다."""

import hashlib
import sqlite3


def key(task: str, encoded_payload: str) -> str:
    return hashlib.sha256(f"{task}\n{encoded_payload}".encode("utf-8")).hexdigest()


def seen(db: sqlite3.Connection, dedupe_key: str, now: float) -> bool:
    return db.execute("SELECT 1 FROM dedupe WHERE key = ?", (dedupe_key,)).fetchone() is not None


def record(db: sqlite3.Connection, dedupe_key: str, job_id: int, now: float) -> None:
    db.execute("INSERT INTO dedupe (key, job_id, created_at) VALUES (?, ?, ?)", (dedupe_key, job_id, now))
EOF

put jobmill/queue.py <<'EOF'
"""SQLite 작업 큐. 큐의 SQL 은 이 모듈과 dedupe.py 에 둔다."""

import sqlite3
import threading
import time
from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass
from importlib import resources
from typing import Any

from . import dedupe
from . import payload as codec
from .retry import next_delay, should_retry

STATES = ("queued", "running", "retrying", "done", "dead")


@dataclass(frozen=True)
class Job:
    id: int
    task: str
    payload: dict[str, Any]
    attempts: int


class Queue:
    # 별도 브로커 없이 SQLite 파일 하나를 큐로 쓴다.
    # 근거: .claude/skills/decisions/references/20260302_sqlite-as-queue-store.md
    def __init__(self, path: str) -> None:
        self._conn = sqlite3.connect(path, check_same_thread=False, isolation_level=None)
        self._conn.row_factory = sqlite3.Row
        self._conn.execute("PRAGMA journal_mode = WAL")
        self._lock = threading.Lock()
        schema = resources.files("jobmill").joinpath("schema.sql").read_text(encoding="utf-8")
        self._conn.executescript(schema)

    @contextmanager
    def _tx(self) -> Iterator[sqlite3.Connection]:
        with self._lock:
            self._conn.execute("BEGIN IMMEDIATE")
            try:
                yield self._conn
            except BaseException:
                self._conn.execute("ROLLBACK")
                raise
            self._conn.execute("COMMIT")

    def enqueue(self, task: str, data: dict[str, Any], delay: float = 0.0) -> int | None:
        """작업을 넣고 id 를 돌려준다. 같은 task 와 payload 가 이미 들어와 있으면 None."""
        encoded = codec.encode(data)
        dedupe_key = dedupe.key(task, encoded)
        now = time.time()
        with self._tx() as db:
            if dedupe.seen(db, dedupe_key, now):
                return None
            cur = db.execute(
                "INSERT INTO jobs (task, payload, run_after, created_at) VALUES (?, ?, ?, ?)",
                (task, encoded, now + delay, now),
            )
            assert cur.lastrowid is not None
            dedupe.record(db, dedupe_key, cur.lastrowid, now)
        return cur.lastrowid

    def claim(self, owner: str, lease_seconds: float) -> Job | None:
        """실행할 작업 하나를 lease 로 가져온다. lease 가 끝난 running 작업도 가져온다."""
        # lease 방식: .claude/skills/decisions/references/20260304_lease-based-claim.md
        now = time.time()
        with self._tx() as db:
            row = db.execute(
                "SELECT id, task, payload, attempts FROM jobs"
                " WHERE (state IN ('queued', 'retrying') AND run_after <= ?)"
                " OR (state = 'running' AND lease_until < ?)"
                " ORDER BY run_after, id LIMIT 1",
                (now, now),
            ).fetchone()
            if row is None:
                return None
            db.execute(
                "UPDATE jobs SET state = 'running', lease_owner = ?, lease_until = ?,"
                " attempts = attempts + 1 WHERE id = ?",
                (owner, now + lease_seconds, row["id"]),
            )
        return Job(row["id"], row["task"], codec.decode(row["payload"]), row["attempts"] + 1)

    def complete(self, job_id: int, owner: str) -> bool:
        with self._tx() as db:
            cur = db.execute(
                "UPDATE jobs SET state = 'done', lease_owner = NULL, lease_until = NULL,"
                " finished_at = ? WHERE id = ? AND lease_owner = ?",
                (time.time(), job_id, owner),
            )
        return cur.rowcount == 1

    def fail(self, job: Job, owner: str, error: str, max_attempts: int) -> str:
        """실패를 기록하고 새 상태(retrying 또는 dead)를 돌려준다."""
        now = time.time()
        if should_retry(job.attempts, max_attempts):
            state, run_after = "retrying", now + next_delay(job.attempts)
        else:
            state, run_after = "dead", now
        with self._tx() as db:
            db.execute(
                "UPDATE jobs SET state = ?, run_after = ?, last_error = ?,"
                " lease_owner = NULL, lease_until = NULL WHERE id = ? AND lease_owner = ?",
                (state, run_after, error, job.id, owner),
            )
        return state

    def stats(self) -> dict[str, int]:
        with self._lock:
            rows = self._conn.execute("SELECT state, COUNT(*) AS n FROM jobs GROUP BY state").fetchall()
        counts = {state: 0 for state in STATES}
        counts.update({r["state"]: r["n"] for r in rows})
        return counts
EOF

put $DEC/references/20260310_payload-json-canonical.md <<'EOF'
# payload 는 정규형 JSON

- **결정일**: 2026-03-10

## 결정

- payload 는 JSON 객체만 받는다. 저장할 때 `sort_keys=True`, `separators=(",", ":")`, `ensure_ascii=False` 로 만든 정규형 문자열을 쓴다
- `datetime` 같은 값은 enqueue 하는 쪽이 ISO 8601 문자열로 바꿔서 넣는다

## 근거

- 다른 팀의 스크립트가 명령줄 `enqueue` 로 작업을 넣기 시작했다. pickle 은 Python 밖에서 만들 수 없고, 남이 만든 pickle 을 푸는 것은 임의 코드 실행이다 (보안 검토 지적, 2026-03-09)
- 중복 제거 키를 payload 로 계산하려면 같은 내용이 늘 같은 문자열이어야 한다. 정규형이 그것을 보장한다
- SQL 로 큐를 들여다볼 때 payload 를 바로 읽을 수 있다

## 검토한 대안

| 대안 | 기각 이유 |
|---|---|
| pickle 유지 | Python 밖에서 enqueue 할 수 없고, 풀 때 코드가 실행될 수 있다 |
| 정규화 없는 JSON | 키 순서와 공백에 따라 같은 payload 가 다른 문자열이 된다 |
| MessagePack | 표준 라이브러리에 없다 |

## Supersedes

- [20260306_payload-pickle.md](20260306_payload-pickle.md) — pickle 저장을 뒤집었다. 옛 문서 상단 마킹과 Index 제거를 함께 했다
EOF

put $DEC/references/20260311_dedupe-key.md <<'EOF'
# 중복 제거 키

- **결정일**: 2026-03-11

## 결정

- enqueue 때 `SHA-256(task 이름 + "\n" + 정규형 payload)` 를 중복 제거 키로 쓴다
- 키는 `dedupe` 테이블에 영구히 남긴다. 같은 키가 이미 있으면 enqueue 는 작업을 넣지 않고 `duplicate` 를 출력한다
- 키 확인과 작업 추가는 한 트랜잭션이다

## 근거

- cron 에서 옮겨 온 스크립트 일부는 실패하면 처음부터 다시 돌며 같은 작업을 또 넣는다. 받는 쪽(웹훅 대상)에서 같은 알림을 두 번 받았다는 문의가 두 건 있었다
- task 이름을 키에 넣어야 같은 payload 를 쓰는 서로 다른 task 가 막히지 않는다

## 검토한 대안

| 대안 | 기각 이유 |
|---|---|
| 호출하는 쪽이 키를 넘기기 | 스크립트마다 키를 만들어야 하고, 빠뜨리면 막을 수 없다 |
| `jobs` 테이블에 UNIQUE 제약 | 끝난 작업을 정리하면 같은 작업을 다시 넣을 수 있게 된다 |
EOF

mark $DEC/references/20260306_payload-pickle.md \
  '> Superseded by [20260310_payload-json-canonical.md](20260310_payload-json-canonical.md)'
decisions_skill "$r0302" "$r0303" "$r0304" "$r0305" "$r0307a" "$r0307b" "$r0310" "$r0311"

commit "payload 를 정규형 JSON 으로 바꾸고 중복 제거 추가" "외부 스크립트가 명령줄로 enqueue 하기 시작해서 pickle 을 걷어냈다.
같은 task 와 payload 는 dedupe 테이블의 키로 한 번만 들어간다."

tag v0.1.0 "jobmill 0.1.0"

# --- commit 4: exponential backoff ------------------------------------------------------
skip 6

retry_module() { # max-attempts
cat <<'EOF'
"""실패한 작업의 다음 실행 시각."""

import random

# 지수 백오프 + full jitter. 고정 간격은 장애 복구 직후 재시도가 한꺼번에 몰린다.
# 근거: .claude/skills/decisions/references/20260318_retry-exponential-backoff.md
BASE_DELAY = 15.0
MAX_DELAY = 600.0
EOF
printf 'MAX_ATTEMPTS = %s\n' "$1"
cat <<'EOF'


def next_delay(attempts: int, rng: random.Random | None = None) -> float:
    """attempts 번 실패한 뒤 다시 실행하기까지 기다릴 초."""
    cap = min(MAX_DELAY, BASE_DELAY * 2 ** (attempts - 1))
    return (rng or random).uniform(0, cap)


def should_retry(attempts: int, max_attempts: int = MAX_ATTEMPTS) -> bool:
    return attempts < max_attempts
EOF
}
retry_module 3 > jobmill/retry.py

put tests/__init__.py <<'EOF'
EOF

put tests/test_retry.py <<'EOF'
import random
import unittest

from jobmill.retry import BASE_DELAY, MAX_DELAY, next_delay, should_retry


class RetryTest(unittest.TestCase):
    def test_delay_stays_under_cap(self) -> None:
        rng = random.Random(7)
        for attempts in range(1, 12):
            cap = min(MAX_DELAY, BASE_DELAY * 2 ** (attempts - 1))
            for _ in range(50):
                self.assertTrue(0 <= next_delay(attempts, rng) <= cap)

    def test_should_retry(self) -> None:
        self.assertTrue(should_retry(2, max_attempts=3))
        self.assertFalse(should_retry(3, max_attempts=3))


if __name__ == "__main__":
    unittest.main()
EOF

retry_front() { # last-verified
  printf -- '---\nlast-verified: %s\npaths:\n  - jobmill/retry.py\n---\n\n' "$1"
}
retry_body() {
cat <<'EOF'
# 실패와 재시도

## 상태 전이

```mermaid
stateDiagram-v2
    [*] --> queued: enqueue
    queued --> running: claim
    retrying --> running: claim (run_after 도달)
    running --> done: complete
    running --> retrying: fail, 시도 남음
    running --> dead: fail, 최대 시도 도달
    running --> running: lease 만료 뒤 다른 워커가 claim
```

## 재시도 간격

| 항목 | 값이 정해지는 곳 |
|---|---|
| 다음 실행까지 | `retry.next_delay(attempts)`: 0 ~ min(`MAX_DELAY`, `BASE_DELAY` × 2^(attempts-1)) 사이 균등 난수 |
| 최대 시도 | `retry.MAX_ATTEMPTS` |
| 마지막 오류 | `jobs.last_error` 에 `repr(exc)` |

## 불변식·제약

- `attempts` 는 claim 때 1 늘어난다. 재시도 판정은 늘어난 값으로 한다
- `dead` 작업은 다시 실행되지 않는다. 다시 돌리려면 새로 enqueue 한다
- task 가 예외 없이 끝나면 성공이다. 반환값은 버린다
EOF
}
{ retry_front 2026-03-19; retry_body; } > $ARCH/references/retry-and-failure.md
architectures_skill "$a_overview" "$a_claim" "$a_retry"

put $DEC/references/20260318_retry-exponential-backoff.md <<'EOF'
# 재시도는 지수 백오프와 full jitter

- **결정일**: 2026-03-18

## 결정

- 실패한 작업은 `0 ~ min(600, 15 × 2^(attempts-1))` 초 사이의 균등 난수만큼 기다린 뒤 다시 실행한다 (full jitter)
- 최대 시도 횟수는 그대로 둔다

## 근거

- 2026-03-16 웹훅 대상 서버가 20분 동안 내려갔을 때, 쌓인 작업 약 200건이 30초마다 한꺼번에 재시도했다. 대상 서버가 올라온 직후 이 몰림으로 rate limit(초당 20건)에 걸려 다시 실패했다
- 재현 측정 (작업 200건, 대상 10분 중단): 복구 뒤 첫 1분의 최대 요청률이 30초 고정은 초당 190건, jitter 없는 지수 백오프는 초당 120건, full jitter 는 초당 14건

## 검토한 대안

| 대안 | 기각 이유 |
|---|---|
| 30초 고정 유지 | 위 측정. 복구 직후 몰림으로 다시 실패한다 |
| 지수 백오프, jitter 없음 | 같은 시각에 실패한 작업들이 같은 시각에 다시 몰린다 |
| decorrelated jitter | 측정에서 full jitter 와 차이가 없고 설명하기 어렵다 |

## Supersedes

- [20260305_retry-fixed-interval.md](20260305_retry-fixed-interval.md) — 30초 고정 간격을 뒤집었다. 최대 시도 횟수는 그대로다
EOF

mark $DEC/references/20260305_retry-fixed-interval.md \
  '> Superseded by [20260318_retry-exponential-backoff.md](20260318_retry-exponential-backoff.md)'
decisions_skill "$r0302" "$r0303" "$r0304" "$r0307a" "$r0307b" "$r0310" "$r0311" "$r0318"

commit "재시도를 지수 백오프와 jitter 로 변경"

# --- commit 5: the webhook task, five attempts -----------------------------------------
skip 6

retry_module 5 > jobmill/retry.py
{ retry_front 2026-03-26; retry_body; } > $ARCH/references/retry-and-failure.md

put jobmill/tasks/__init__.py <<'EOF'
"""task 모듈. 여기에서 import 한 모듈의 task 가 registry 에 등록된다."""

from . import webhook  # noqa: F401
EOF

put jobmill/tasks/webhook.py <<'EOF'
"""웹훅 task: payload 의 url 로 body 를 JSON 으로 POST 한다."""

import json
import urllib.request
from typing import Any

from ..registry import task

# 웹훅 대상이 느려도 lease(기본 60초) 안에 끝나도록 둔 값이다.
# 실패한 요청의 재시도 간격은 retry.py 와 20260319_retry-exponential-backoff.md 를 본다.
TIMEOUT = 10.0


@task("webhook")
def post(payload: dict[str, Any]) -> None:
    body = json.dumps(payload.get("body", {}), ensure_ascii=False).encode("utf-8")
    request = urllib.request.Request(
        str(payload["url"]), data=body, headers={"Content-Type": "application/json"}, method="POST"
    )
    with urllib.request.urlopen(request, timeout=TIMEOUT):
        pass  # 2xx 가 아니면 urlopen 이 HTTPError 를 던진다
EOF

put $DEC/references/20260320_default-max-attempts.md <<'EOF'
# 기본 최대 시도 5회

- **결정일**: 2026-03-20

## 결정

- `retry.MAX_ATTEMPTS` 를 3 에서 5 로 올린다

## 근거

- 지수 백오프로 바꾼 뒤 세 번째 시도까지 기다리는 시간의 합이 최대 45초다. 웹훅 대상 재시작(2~3분)을 넘기지 못하고 `dead` 가 됐다
- 5회면 기다리는 시간의 합이 최대 225초다
EOF

# Recorded, but its row was never added to the index (and it is not superseded).
put $DEC/references/20260325_webhook-timeout.md <<'EOF'
# 웹훅 task 타임아웃 10초

- **결정일**: 2026-03-25

## 결정

- `tasks/webhook.py` 의 HTTP 요청 타임아웃은 10초다

## 근거

- lease 기본값 60초 안에 요청과 재시도 판정이 끝나야 한다
- 지금 웹훅 대상들의 응답은 길어야 2초다
EOF

decisions_skill "$r0302" "$r0303" "$r0304" "$r0307a" "$r0307b" "$r0310" "$r0311" "$r0318" "$r0320"

commit "웹훅 task 추가, 기본 최대 시도 5회로"

# --- commit 6: release leases on shutdown -------------------------------------------------
skip 6

cat >> jobmill/queue.py <<'EOF'

    def release(self, owner: str) -> int:
        """owner 가 쥔 lease 를 반납한다. 작업은 queued 로, 시도 횟수는 하나 되돌린다."""
        with self._tx() as db:
            cur = db.execute(
                "UPDATE jobs SET state = 'queued', lease_owner = NULL, lease_until = NULL,"
                " attempts = attempts - 1 WHERE state = 'running' AND lease_owner = ?",
                (owner,),
            )
        return cur.rowcount
EOF

put jobmill/worker.py <<'EOF'
"""워커: 큐에서 작업을 가져와 실행한다. 프로세스 하나에 스레드 N개."""

import logging
import os
import signal
import socket
import threading

from . import registry
from .queue import Job, Queue
from .retry import MAX_ATTEMPTS

log = logging.getLogger(__name__)


class Worker:
    def __init__(self, queue: Queue, threads: int, lease_seconds: float, poll_interval: float = 1.0) -> None:
        self._queue = queue
        self._lease_seconds = lease_seconds
        self._poll_interval = poll_interval
        self._stop = threading.Event()
        prefix = f"{socket.gethostname()}:{os.getpid()}"
        self._owners = [f"{prefix}:{i}" for i in range(threads)]

    def run(self) -> None:
        signal.signal(signal.SIGTERM, lambda signum, frame: self._stop.set())
        threads = [
            threading.Thread(target=self._loop, args=(owner,), name=owner, daemon=True) for owner in self._owners
        ]
        for t in threads:
            t.start()
        try:
            while not self._stop.wait(0.5):
                pass
        except KeyboardInterrupt:
            self._stop.set()
        # 진행 중인 작업을 기다리지 않고 lease 를 반납한다. 다른 워커가 바로 가져간다.
        # 근거: .claude/skills/decisions/references/20260401_worker-shutdown-lease-release.md
        released = sum(self._queue.release(owner) for owner in self._owners)
        log.info("종료합니다. 반납한 작업 %d건", released)

    def _loop(self, owner: str) -> None:
        while not self._stop.is_set():
            job = self._queue.claim(owner, self._lease_seconds)
            if job is None:
                self._stop.wait(self._poll_interval)
                continue
            self.run_one(job, owner)

    def run_one(self, job: Job, owner: str) -> None:
        try:
            registry.get(job.task)(job.payload)
        except Exception as exc:
            state = self._queue.fail(job, owner, repr(exc), MAX_ATTEMPTS)
            log.warning("작업 %d (%s) 실패, %s: %r", job.id, job.task, state, exc)
        else:
            self._queue.complete(job.id, owner)
EOF

claim_shutdown_releases() {
cat <<'EOF'
## 종료 처리

- 종료 신호(Ctrl-C, SIGTERM)를 받으면 새 claim 을 멈추고, `Queue.release(owner)` 로 각 스레드의 lease 를 반납한 뒤 바로 끝난다
- 반납된 작업은 `queued` 로 돌아가고 `attempts` 가 1 줄어든다. 진행 중이던 task 의 늦은 결과는 owner 가 맞지 않아 버려진다

EOF
}
claim_why_releases() {
cat <<'EOF'

> **why:** 종료 때 진행 중인 작업을 기다리지 않는 것은 느린 웹훅 대상 때문에 배포가 몇 분씩 멈췄기 때문이다. 관련 결정: [20260401_worker-shutdown-lease-release.md](../../decisions/references/20260401_worker-shutdown-lease-release.md)
EOF
}
{ claim_front 2026-04-02; claim_body; claim_shutdown_releases; claim_invariants; claim_why_releases; } > $ARCH/references/claim-and-lease.md

put $DEC/references/20260401_worker-shutdown-lease-release.md <<'EOF'
# 종료 시 lease 를 반납하고 바로 끝낸다

- **결정일**: 2026-04-01

## 결정

- 워커가 종료 신호를 받으면 새 작업을 가져오지 않고, 각 스레드가 쥔 lease 를 `Queue.release(owner)` 로 반납한 뒤 바로 끝난다. 진행 중인 작업을 기다리지 않는다
- 반납된 작업은 `queued` 로 돌아가고 `attempts` 를 1 되돌린다

## 근거

- 2026-03-30 배포에서 응답이 느린 웹훅 대상 때문에 워커 종료가 4분 넘게 걸렸고, 그동안 배포 스크립트가 멈춰 있었다
- 실행은 이미 at-least-once 전제다 ([20260304_lease-based-claim.md](20260304_lease-based-claim.md)). 끊긴 작업이 다시 실행돼도 된다
- 반납하면 lease 만료(60초)를 기다리지 않고 다음 워커가 바로 가져간다

## 검토한 대안

| 대안 | 기각 이유 |
|---|---|
| 기다리되 30초 상한 | 상한을 넘긴 작업은 결국 끊기고, 그 작업은 lease 만료까지 묶인다 |
| 반납 없이 바로 종료 | 끊긴 작업을 lease 만료까지 아무도 가져가지 못한다 |

## Supersedes

- [20260303_worker-runtime.md](20260303_worker-runtime.md) (부분) — 종료 시 진행 중 작업을 기다리는 부분만 뒤집었다. 스레드 모델과 연결 공유는 유효하다
EOF

mark $DEC/references/20260303_worker-runtime.md \
  '> Superseded (부분) by [20260401_worker-shutdown-lease-release.md](20260401_worker-shutdown-lease-release.md) — 종료 시 진행 중 작업을 기다리는 부분 / 스레드 모델, 연결 공유, 동기 task 는 유효'
decisions_skill "$r0302" "$r0303t" "$r0304" "$r0307a" "$r0307b" "$r0310" "$r0311" "$r0318" "$r0320" "$r0401"

commit "종료 시 진행 중 작업을 기다리지 않고 lease 반납"

# --- commit 7: deduplication keys expire after a day ----------------------------------------
skip 6

put jobmill/dedupe.py <<'EOF'
"""enqueue 중복 제거. Queue 의 트랜잭션 안에서 부른다."""

import hashlib
import sqlite3

WINDOW = 24 * 3600.0


def key(task: str, encoded_payload: str) -> str:
    return hashlib.sha256(f"{task}\n{encoded_payload}".encode("utf-8")).hexdigest()


def seen(db: sqlite3.Connection, dedupe_key: str, now: float) -> bool:
    """WINDOW 안에 같은 키가 있었는지. 오래된 키는 여기서 지운다."""
    db.execute("DELETE FROM dedupe WHERE created_at < ?", (now - WINDOW,))
    return db.execute("SELECT 1 FROM dedupe WHERE key = ?", (dedupe_key,)).fetchone() is not None


def record(db: sqlite3.Connection, dedupe_key: str, job_id: int, now: float) -> None:
    db.execute("INSERT INTO dedupe (key, job_id, created_at) VALUES (?, ?, ?)", (dedupe_key, job_id, now))
EOF

put tests/test_queue.py <<'EOF'
import unittest

from jobmill.queue import Queue


class QueueTest(unittest.TestCase):
    def setUp(self) -> None:
        self.queue = Queue(":memory:")

    def test_claim_and_complete(self) -> None:
        job_id = self.queue.enqueue("noop", {"n": 1})
        job = self.queue.claim("w1", 60)
        assert job is not None
        self.assertEqual((job.id, job.payload, job.attempts), (job_id, {"n": 1}, 1))
        self.assertIsNone(self.queue.claim("w2", 60))
        self.assertTrue(self.queue.complete(job.id, "w1"))
        self.assertEqual(self.queue.stats()["done"], 1)

    def test_expired_lease_is_claimed_again(self) -> None:
        self.queue.enqueue("noop", {})
        first = self.queue.claim("w1", -1)
        second = self.queue.claim("w2", 60)
        assert first is not None and second is not None
        self.assertEqual((second.id, second.attempts), (first.id, 2))
        # 늦게 도착한 첫 워커의 결과는 반영되지 않는다.
        self.assertFalse(self.queue.complete(first.id, "w1"))

    def test_duplicate_is_skipped(self) -> None:
        self.assertIsNotNone(self.queue.enqueue("noop", {"a": 1, "b": 2}))
        self.assertIsNone(self.queue.enqueue("noop", {"b": 2, "a": 1}))
        self.assertIsNotNone(self.queue.enqueue("other", {"a": 1, "b": 2}))

    def test_release_puts_job_back(self) -> None:
        self.queue.enqueue("noop", {})
        job = self.queue.claim("w1", 60)
        assert job is not None
        self.assertEqual(self.queue.release("w1"), 1)
        again = self.queue.claim("w2", 60)
        assert again is not None
        self.assertEqual((again.id, again.attempts), (job.id, job.attempts))


if __name__ == "__main__":
    unittest.main()
EOF

put $DEC/references/20260408_dedupe-window.md <<'EOF'
# 중복 제거 키는 24시간만 보관

- **결정일**: 2026-04-08

## 결정

- 중복 제거 키는 만든 지 24시간이 지나면 지운다. enqueue 할 때마다 오래된 키를 먼저 지운다
- 키를 계산하는 방식은 그대로다

## 근거

- 매일 같은 payload 로 도는 정기 작업(일일 리포트 웹훅)이 둘째 날부터 전부 `duplicate` 로 걸러졌다 (2026-04-07 발견)
- 다시 넣는 사고는 실패 직후 몇 분 안에 일어난다. 24시간이면 충분하다

## 검토한 대안

| 대안 | 기각 이유 |
|---|---|
| payload 에 날짜를 넣게 하기 | 호출하는 쪽이 매번 신경 써야 하고, 빠뜨리면 같은 문제가 난다 |
| 보관 7일 | 일일 작업이 여전히 막힌다 |
| 끝난 작업의 키만 지우기 | 실패 뒤 다시 넣는 경우를 막지 못한다 |

## Supersedes

- [20260311_dedupe-key.md](20260311_dedupe-key.md) (부분) — 키를 영구히 남기는 부분만 뒤집었다. 키 계산 방식은 유효하다
EOF

mark $DEC/references/20260311_dedupe-key.md \
  '> Superseded (부분) by [20260408_dedupe-window.md](20260408_dedupe-window.md) — 키를 영구히 남기는 부분 / 키 계산 방식과 한 트랜잭션 안의 확인은 유효'
decisions_skill "$r0302" "$r0303t" "$r0304" "$r0307a" "$r0307b" "$r0310" "$r0311t" "$r0318" "$r0320" "$r0401" "$r0408"

commit "중복 제거 키를 24시간만 보관" "매일 같은 payload 로 도는 정기 작업이 둘째 날부터 duplicate 로 걸러졌다."

# --- commit 8: point the instruction file at two decisions -----------------------------------
skip 3

cat >> CLAUDE.md <<'EOF'
- 큐 저장소와 claim 방식은 되돌리고 싶어지기 쉬운 자리다. 손대기 전에 `.claude/skills/decisions/references/20260302_sqlite-as-queue-store.md` 와 `.claude/skills/decisions/references/20260304_lease-based-claim.md` 를 먼저 읽는다.
EOF

commit "CLAUDE.md 에 먼저 읽을 결정 문서 안내"
