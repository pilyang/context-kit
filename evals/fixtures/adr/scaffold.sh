#!/bin/sh
# Builds the "adr" fixture: layerconf, a small Python library with five
# architecture decision records under docs/adr/ (one superseded, one a mere
# convention), an English CLAUDE.md and one release tag, v0.3.0, followed by
# one more commit. See ../README.md.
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
GIT_AUTHOR_NAME='Morgan Ellis'
GIT_AUTHOR_EMAIL='morgan.ellis@example.invalid'
GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME
GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL
export GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
tz=+0000
now=1785661200 # first commit lands one day later: 2026-08-03 09:00 UTC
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

# --- commit 1: loader with JSON files -------------------------------------------
put .gitignore <<'EOF'
__pycache__/
*.pyc
*.egg-info/
build/
dist/
.venv/
EOF

put pyproject.toml <<'EOF'
[project]
name = "layerconf"
version = "0.1.0"
description = "Typed application settings from defaults, a settings file and the environment"
requires-python = ">=3.10"
dependencies = []

[build-system]
requires = ["setuptools>=68"]
build-backend = "setuptools.build_meta"

[tool.setuptools.packages.find]
where = ["src"]
EOF

put README.md <<'EOF'
# layerconf

Typed application settings for Python. Describe the settings as frozen
dataclasses with defaults; layerconf fills them from a JSON settings file.

```python
from dataclasses import dataclass, field
import layerconf

@dataclass(frozen=True)
class Database:
    url: str = "sqlite:///app.db"
    pool_size: int = 5

@dataclass(frozen=True)
class Settings:
    debug: bool = False
    database: Database = field(default_factory=Database)

settings = layerconf.load(Settings, "settings.json")
```
EOF

put CLAUDE.md <<'EOF'
# CLAUDE.md

layerconf is a small library that loads typed application settings from dataclass defaults, a settings file and environment variables.

## Commands

- Tests: `python -m unittest discover -s tests -t .`
- Format: `black src tests`
- Type check: `mypy src`

## Conventions

- Standard library only at runtime.
- The public API is what `src/layerconf/__init__.py` exports. Everything else is internal and may change.
- Errors that a user of the library can cause are raised as `ConfigError` with the setting's dotted key in the message.
- Architecture decision records live in `docs/adr/`. When a decision is made, add one with the next number.
EOF

put docs/adr/0001-record-architecture-decisions.md <<'EOF'
# 1. Record architecture decisions

Date: 2026-08-03

## Status

Accepted

## Context

We need to record the architectural decisions made on this project, so that
later contributors can see why the library is shaped the way it is.

## Decision

We will keep lightweight architecture decision records in `docs/adr/`: one
numbered Markdown file per decision, with the sections Status, Context,
Decision and Consequences. Records are not edited after they are accepted,
except to change their status.

## Consequences

Every significant decision gets a record. A decision that is reversed gets a
new record, and the old one is marked as superseded.
EOF

put docs/adr/0002-use-json-for-settings-files.md <<'EOF'
# 2. Use JSON for settings files

Date: 2026-08-03

## Status

Accepted

## Context

layerconf needs one file format for settings. The library must not have
runtime dependencies, so the parser has to come from the standard library.
The candidates in the standard library are JSON (`json`) and INI
(`configparser`). INI has no nesting and no types: every value is a string.

## Decision

Settings files are JSON. The top level is an object; nested objects map to
nested dataclasses.

## Consequences

Types come for free (numbers, booleans, lists). JSON has no comments and no
trailing commas, which users will find inconvenient for a hand-edited file.
EOF

put src/layerconf/__init__.py <<'EOF'
"""Typed settings from dataclass defaults and a settings file."""

from .errors import ConfigError
from .loader import load

__all__ = ["ConfigError", "load"]
__version__ = "0.1.0"
EOF

put src/layerconf/errors.py <<'EOF'
class ConfigError(Exception):
    """Settings could not be read, or they do not match the schema."""
EOF

put src/layerconf/schema.py <<'EOF'
"""Settings schemas: frozen dataclasses whose fields all have defaults."""

import dataclasses
import functools
import types
import typing
from typing import Any

from .errors import ConfigError

Data = dict[str, Any]

_BOOL = {
    "1": True,
    "true": True,
    "yes": True,
    "on": True,
    "0": False,
    "false": False,
    "no": False,
    "off": False,
}


def _is_schema(tp: Any) -> bool:
    return isinstance(tp, type) and dataclasses.is_dataclass(tp)


@functools.cache
def defaults_for(schema: type) -> Data:
    """The default value of every field, nested like the schema."""
    data: Data = {}
    hints = typing.get_type_hints(schema)
    for f in dataclasses.fields(schema):
        if _is_schema(hints[f.name]):
            data[f.name] = defaults_for(hints[f.name])
        elif f.default is not dataclasses.MISSING:
            data[f.name] = f.default
        elif f.default_factory is not dataclasses.MISSING:
            data[f.name] = f.default_factory()
    return data


def leaf_paths(schema: type, prefix: tuple[str, ...] = ()) -> list[tuple[str, ...]]:
    """The key path of every field that holds a value rather than a nested schema."""
    paths: list[tuple[str, ...]] = []
    for name, tp in typing.get_type_hints(schema).items():
        if _is_schema(tp):
            paths.extend(leaf_paths(tp, prefix + (name,)))
        else:
            paths.append(prefix + (name,))
    return paths


def build(schema: type, data: Data, where: str = "") -> Any:
    """Create an instance of schema from merged data, checking every key."""
    hints = typing.get_type_hints(schema)
    unknown = sorted(set(data) - set(hints))
    if unknown:
        raise ConfigError(f"unknown setting: {where}{unknown[0]}")
    kwargs: Data = {}
    for name, tp in hints.items():
        key = where + name
        if name not in data:
            raise ConfigError(f"missing setting: {key}")
        if _is_schema(tp):
            if not isinstance(data[name], dict):
                raise ConfigError(f"{key} must be a table")
            kwargs[name] = build(tp, data[name], key + ".")
        else:
            kwargs[name] = coerce(data[name], tp, key)
    return schema(**kwargs)


def coerce(value: Any, tp: Any, key: str) -> Any:
    """Convert a value read from a file or the environment to the field's type."""
    if typing.get_origin(tp) in (typing.Union, types.UnionType):
        args = [a for a in typing.get_args(tp) if a is not type(None)]
        if value is None and len(args) < len(typing.get_args(tp)):
            return None
        if len(args) == 1:
            tp = args[0]
    if tp is bool:
        if isinstance(value, bool):
            return value
        if isinstance(value, str) and value.lower() in _BOOL:
            return _BOOL[value.lower()]
    elif tp is int:
        if isinstance(value, int) and not isinstance(value, bool):
            return value
        if isinstance(value, str):
            try:
                return int(value)
            except ValueError:
                pass
    elif tp is float:
        if isinstance(value, (int, float)) and not isinstance(value, bool):
            return float(value)
        if isinstance(value, str):
            try:
                return float(value)
            except ValueError:
                pass
    elif tp is str:
        if isinstance(value, str):
            return value
    elif typing.get_origin(tp) is list and typing.get_args(tp) == (str,):
        if isinstance(value, str):
            return [item.strip() for item in value.split(",") if item.strip()]
        if isinstance(value, list) and all(isinstance(item, str) for item in value):
            return list(value)
    raise ConfigError(f"{key}: expected {getattr(tp, '__name__', tp)}, got {value!r}")
EOF

put src/layerconf/merge.py <<'EOF'
"""Combining layers of settings data."""

from .schema import Data


def deep_merge(base: Data, override: Data) -> Data:
    """Merge override over base. Tables merge key by key; any other value replaces."""
    for key, value in override.items():
        if isinstance(value, dict) and isinstance(base.get(key), dict):
            deep_merge(base[key], value)
        else:
            base[key] = value
    return base
EOF

put src/layerconf/sources.py <<'EOF'
"""Where settings come from. Every source returns plain nested data."""

import json
import os
from pathlib import Path

from .errors import ConfigError
from .schema import Data


def from_file(path: str | os.PathLike[str] | None) -> Data:
    """Read a JSON settings file. A missing file is the same as an empty one."""
    if path is None:
        return {}
    p = Path(path)
    try:
        text = p.read_text(encoding="utf-8")
    except FileNotFoundError:
        return {}
    try:
        data = json.loads(text)
    except json.JSONDecodeError as exc:
        raise ConfigError(f"{p}: {exc}") from exc
    if not isinstance(data, dict):
        raise ConfigError(f"{p}: the top level must be an object")
    return data
EOF

put src/layerconf/loader.py <<'EOF'
"""load(): layer the sources over the schema's defaults and build the result."""

import dataclasses
import os
from typing import TypeVar

from .merge import deep_merge
from .schema import build, defaults_for
from .sources import from_file

T = TypeVar("T")


def load(schema: type[T], path: str | os.PathLike[str] | None = None) -> T:
    """Build an instance of schema: its defaults, overridden by the settings file."""
    if not (isinstance(schema, type) and dataclasses.is_dataclass(schema)):
        raise TypeError("schema must be a dataclass type")
    data = deep_merge(defaults_for(schema), from_file(path))
    result: T = build(schema, data)
    return result
EOF

commit "Add the loader with dataclass schemas and JSON settings files"

# --- commit 2: environment ---------------------------------------------------------
put docs/adr/0003-environment-overrides-settings-file.md <<'EOF'
# 3. Environment variables override the settings file

Date: 2026-08-04

## Status

Accepted

## Context

Applications using layerconf run in containers where secrets and
per-deployment values are passed as environment variables, while the
settings file is baked into the image. Both must be able to set any key.

Setting names contain underscores (`pool_size`), so a single underscore
cannot also separate nesting levels.

## Decision

Sources are layered in a fixed order, later ones winning: dataclass defaults,
then the settings file, then environment variables. Environment variables
are read only when the caller passes a prefix. The name of a variable is the
prefix, one underscore, and the key path in upper case with levels joined by
a double underscore: `database.pool_size` with prefix `APP` is
`APP_DATABASE__POOL_SIZE`.

## Consequences

Environment values are strings and are converted to the field's type. A key
cannot contain a double underscore. The order is not configurable.
EOF

put src/layerconf/sources.py <<'EOF'
"""Where settings come from. Every source returns plain nested data."""

import json
import os
from collections.abc import Mapping
from pathlib import Path

from .errors import ConfigError
from .schema import Data, leaf_paths


def from_file(path: str | os.PathLike[str] | None) -> Data:
    """Read a JSON settings file. A missing file is the same as an empty one."""
    if path is None:
        return {}
    p = Path(path)
    try:
        text = p.read_text(encoding="utf-8")
    except FileNotFoundError:
        return {}
    try:
        data = json.loads(text)
    except json.JSONDecodeError as exc:
        raise ConfigError(f"{p}: {exc}") from exc
    if not isinstance(data, dict):
        raise ConfigError(f"{p}: the top level must be an object")
    return data


def env_name(prefix: str, path: tuple[str, ...]) -> str:
    """("database", "pool_size") with prefix "app" -> "APP_DATABASE__POOL_SIZE"."""
    return f"{prefix.upper()}_" + "__".join(part.upper() for part in path)


def from_env(schema: type, prefix: str, environ: Mapping[str, str]) -> Data:
    """The values of the schema's fields that are set in the environment, as strings."""
    data: Data = {}
    for path in leaf_paths(schema):
        name = env_name(prefix, path)
        if name in environ:
            node = data
            for part in path[:-1]:
                node = node.setdefault(part, {})
            node[path[-1]] = environ[name]
    return data
EOF

put src/layerconf/loader.py <<'EOF'
"""load(): layer the sources over the schema's defaults and build the result."""

import dataclasses
import os
from collections.abc import Mapping
from typing import TypeVar

from .merge import deep_merge
from .schema import build, defaults_for
from .sources import from_env, from_file

T = TypeVar("T")


def load(
    schema: type[T],
    path: str | os.PathLike[str] | None = None,
    *,
    env_prefix: str | None = None,
    environ: Mapping[str, str] | None = None,
) -> T:
    """Build an instance of schema: defaults, then the settings file, then the environment."""
    if not (isinstance(schema, type) and dataclasses.is_dataclass(schema)):
        raise TypeError("schema must be a dataclass type")
    data = deep_merge(defaults_for(schema), from_file(path))
    if env_prefix:
        env = os.environ if environ is None else environ
        data = deep_merge(data, from_env(schema, env_prefix, env))
    result: T = build(schema, data)
    return result
EOF

commit "Let environment variables override the settings file"

# --- commit 3: tests -----------------------------------------------------------------
put tests/__init__.py <<'EOF'
EOF

put tests/test_merge.py <<'EOF'
import unittest

from layerconf.merge import deep_merge


class DeepMergeTest(unittest.TestCase):
    def test_tables_merge_key_by_key(self) -> None:
        merged = deep_merge({"db": {"url": "a", "pool_size": 5}}, {"db": {"pool_size": 10}})
        self.assertEqual(merged, {"db": {"url": "a", "pool_size": 10}})

    def test_lists_are_replaced(self) -> None:
        merged = deep_merge({"hosts": ["a", "b"]}, {"hosts": ["c"]})
        self.assertEqual(merged, {"hosts": ["c"]})

    def test_scalar_can_replace_table(self) -> None:
        merged = deep_merge({"db": {"url": "a"}}, {"db": "off"})
        self.assertEqual(merged, {"db": "off"})


if __name__ == "__main__":
    unittest.main()
EOF

put tests/test_coerce.py <<'EOF'
import unittest

from layerconf import ConfigError
from layerconf.schema import coerce


class CoerceTest(unittest.TestCase):
    def test_bool_from_environment_strings(self) -> None:
        for text in ("1", "true", "Yes", "ON"):
            self.assertIs(coerce(text, bool, "k"), True)
        for text in ("0", "false", "No", "off"):
            self.assertIs(coerce(text, bool, "k"), False)

    def test_numbers_from_strings(self) -> None:
        self.assertEqual(coerce("42", int, "k"), 42)
        self.assertEqual(coerce("0.5", float, "k"), 0.5)
        self.assertEqual(coerce(3, float, "k"), 3.0)

    def test_bool_is_not_an_int(self) -> None:
        with self.assertRaises(ConfigError):
            coerce(True, int, "k")

    def test_list_from_comma_separated_string(self) -> None:
        self.assertEqual(coerce("a, b,,c", list[str], "k"), ["a", "b", "c"])

    def test_optional(self) -> None:
        self.assertIsNone(coerce(None, int | None, "k"))
        self.assertEqual(coerce("7", int | None, "k"), 7)

    def test_error_names_the_key(self) -> None:
        with self.assertRaisesRegex(ConfigError, "database.pool_size"):
            coerce("many", int, "database.pool_size")


if __name__ == "__main__":
    unittest.main()
EOF

put tests/test_load.py <<'EOF'
import tempfile
import unittest
from dataclasses import dataclass, field
from pathlib import Path

import layerconf


@dataclass(frozen=True)
class Database:
    url: str = "sqlite:///app.db"
    pool_size: int = 5


@dataclass(frozen=True)
class Settings:
    debug: bool = False
    hosts: list[str] = field(default_factory=lambda: ["localhost"])
    database: Database = field(default_factory=Database)


class LoadTest(unittest.TestCase):
    def setUp(self) -> None:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)

    def write(self, text: str) -> Path:
        path = self.dir / "settings.json"
        path.write_text(text, encoding="utf-8")
        return path

    def test_environment_overrides_file(self) -> None:
        path = self.write('{"debug": true, "database": {"pool_size": 10}}')
        environ = {"APP_DATABASE__POOL_SIZE": "20"}
        settings = layerconf.load(Settings, path, env_prefix="APP", environ=environ)
        self.assertTrue(settings.debug)
        self.assertEqual(settings.database.pool_size, 20)
        self.assertEqual(settings.database.url, "sqlite:///app.db")

    def test_list_from_environment(self) -> None:
        settings = layerconf.load(Settings, env_prefix="APP", environ={"APP_HOSTS": "a, b"})
        self.assertEqual(settings.hosts, ["a", "b"])

    def test_unknown_key_is_an_error(self) -> None:
        path = self.write('{"database": {"pool": 3}}')
        with self.assertRaisesRegex(layerconf.ConfigError, "database.pool"):
            layerconf.load(Settings, path)


if __name__ == "__main__":
    unittest.main()
EOF

commit "Add tests for merging, coercion and loading"

# --- commit 4: TOML ------------------------------------------------------------------
put docs/adr/0002-use-json-for-settings-files.md <<'EOF'
# 2. Use JSON for settings files

Date: 2026-08-03

## Status

Superseded by [0004](0004-use-toml-for-settings-files.md)

## Context

layerconf needs one file format for settings. The library must not have
runtime dependencies, so the parser has to come from the standard library.
The candidates in the standard library are JSON (`json`) and INI
(`configparser`). INI has no nesting and no types: every value is a string.

## Decision

Settings files are JSON. The top level is an object; nested objects map to
nested dataclasses.

## Consequences

Types come for free (numbers, booleans, lists). JSON has no comments and no
trailing commas, which users will find inconvenient for a hand-edited file.
EOF

put docs/adr/0004-use-toml-for-settings-files.md <<'EOF'
# 4. Use TOML for settings files

Date: 2026-08-06

## Status

Accepted

Supersedes [0002](0002-use-json-for-settings-files.md)

## Context

Users edit settings files by hand and asked for comments; with JSON they
keep commented copies next to the real file, and the two drift apart.
Python 3.11 ships `tomllib`, a TOML parser, in the standard library.

YAML was considered and rejected: it needs a third-party parser, and its
implicit typing turns unquoted values such as `no` or `3.10` into a boolean
and a float, which is wrong for settings. JSON with comments (JSONC, JSON5)
needs a third-party parser too.

## Decision

Settings files are TOML, read with `tomllib`. Tables map to nested
dataclasses. JSON files are no longer read. layerconf only reads settings
files; it never writes them, since `tomllib` cannot write.

## Consequences

The minimum Python version rises from 3.10 to 3.11. Users of 0.1 and 0.2
convert their JSON files once. TOML has no null, so an optional setting is
unset by leaving it out.
EOF

put pyproject.toml <<'EOF'
[project]
name = "layerconf"
version = "0.2.0"
description = "Typed application settings from defaults, a TOML file and the environment"
requires-python = ">=3.11"
dependencies = []

[build-system]
requires = ["setuptools>=68"]
build-backend = "setuptools.build_meta"

[tool.setuptools.packages.find]
where = ["src"]
EOF

put src/layerconf/sources.py <<'EOF'
"""Where settings come from. Every source returns plain nested data."""

import os
import tomllib
from collections.abc import Mapping
from pathlib import Path

from .errors import ConfigError
from .schema import Data, leaf_paths


def from_file(path: str | os.PathLike[str] | None) -> Data:
    """Read a TOML settings file. A missing file is the same as an empty one."""
    if path is None:
        return {}
    p = Path(path)
    try:
        with p.open("rb") as fh:
            return tomllib.load(fh)
    except FileNotFoundError:
        return {}
    except tomllib.TOMLDecodeError as exc:
        raise ConfigError(f"{p}: {exc}") from exc


def env_name(prefix: str, path: tuple[str, ...]) -> str:
    """("database", "pool_size") with prefix "app" -> "APP_DATABASE__POOL_SIZE"."""
    return f"{prefix.upper()}_" + "__".join(part.upper() for part in path)


def from_env(schema: type, prefix: str, environ: Mapping[str, str]) -> Data:
    """The values of the schema's fields that are set in the environment, as strings."""
    data: Data = {}
    for path in leaf_paths(schema):
        name = env_name(prefix, path)
        if name in environ:
            node = data
            for part in path[:-1]:
                node = node.setdefault(part, {})
            node[path[-1]] = environ[name]
    return data
EOF

put src/layerconf/__init__.py <<'EOF'
"""Typed settings from dataclass defaults, a TOML file and the environment."""

from .errors import ConfigError
from .loader import load

__all__ = ["ConfigError", "load"]
__version__ = "0.2.0"
EOF

put tests/test_load.py <<'EOF'
import tempfile
import unittest
from dataclasses import dataclass, field
from pathlib import Path

import layerconf


@dataclass(frozen=True)
class Database:
    url: str = "sqlite:///app.db"
    pool_size: int = 5


@dataclass(frozen=True)
class Settings:
    debug: bool = False
    hosts: list[str] = field(default_factory=lambda: ["localhost"])
    database: Database = field(default_factory=Database)


class LoadTest(unittest.TestCase):
    def setUp(self) -> None:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)

    def write(self, text: str) -> Path:
        path = self.dir / "settings.toml"
        path.write_text(text, encoding="utf-8")
        return path

    def test_environment_overrides_file(self) -> None:
        path = self.write("debug = true\n\n[database]\npool_size = 10\n")
        environ = {"APP_DATABASE__POOL_SIZE": "20"}
        settings = layerconf.load(Settings, path, env_prefix="APP", environ=environ)
        self.assertTrue(settings.debug)
        self.assertEqual(settings.database.pool_size, 20)
        self.assertEqual(settings.database.url, "sqlite:///app.db")

    def test_list_from_environment(self) -> None:
        settings = layerconf.load(Settings, env_prefix="APP", environ={"APP_HOSTS": "a, b"})
        self.assertEqual(settings.hosts, ["a", "b"])

    def test_invalid_toml_names_the_file(self) -> None:
        path = self.write("debug = \n")
        with self.assertRaisesRegex(layerconf.ConfigError, "settings.toml"):
            layerconf.load(Settings, path)

    def test_unknown_key_is_an_error(self) -> None:
        path = self.write("[database]\npool = 3\n")
        with self.assertRaisesRegex(layerconf.ConfigError, "database.pool"):
            layerconf.load(Settings, path)


if __name__ == "__main__":
    unittest.main()
EOF

put README.md <<'EOF'
# layerconf

Typed application settings for Python 3.11+. Describe the settings as frozen
dataclasses with defaults; layerconf fills them from a TOML file and from
environment variables.

```python
from dataclasses import dataclass, field
import layerconf

@dataclass(frozen=True)
class Database:
    url: str = "sqlite:///app.db"
    pool_size: int = 5

@dataclass(frozen=True)
class Settings:
    debug: bool = False
    hosts: list[str] = field(default_factory=lambda: ["localhost"])
    database: Database = field(default_factory=Database)

settings = layerconf.load(Settings, "settings.toml", env_prefix="APP")
```

```toml
# settings.toml
debug = true

[database]
pool_size = 10
```

## Where values come from

Later sources win:

1. the dataclass defaults
2. the TOML file (a missing file is fine)
3. environment variables, when `env_prefix` is given

An environment variable is named after the key path, upper case, levels
joined with a double underscore: `APP_DEBUG`, `APP_DATABASE__POOL_SIZE`.
Values are converted to the field's type; `list[str]` takes a comma-separated
string.

Unknown keys and values of the wrong type raise `layerconf.ConfigError`,
whose message names the key.

## Decisions

The reasons behind the design are in [docs/adr](docs/adr/).
EOF

commit "Read settings files as TOML instead of JSON" "See docs/adr/0004. JSON files are no longer read."

# --- commit 5: black ---------------------------------------------------------------------
put docs/adr/0005-format-code-with-black.md <<'EOF'
# 5. Format code with black

Date: 2026-08-07

## Status

Accepted

## Context

Review comments keep coming back to formatting: quotes, line breaks, trailing
commas. They take time and say nothing about the code.

## Decision

All Python code is formatted with black, line length 100. Formatting is not
discussed in review.

## Consequences

Contributors run `black src tests` before committing. Some hand-aligned
tables of constants are reflowed.
EOF

put pyproject.toml <<'EOF'
[project]
name = "layerconf"
version = "0.2.0"
description = "Typed application settings from defaults, a TOML file and the environment"
requires-python = ">=3.11"
dependencies = []

[build-system]
requires = ["setuptools>=68"]
build-backend = "setuptools.build_meta"

[tool.setuptools.packages.find]
where = ["src"]

[tool.black]
line-length = 100
target-version = ["py311"]
EOF

commit "Format with black and record it in ADR 0005"

# --- commit 6 + tag v0.3.0 -------------------------------------------------------------
put pyproject.toml <<'EOF'
[project]
name = "layerconf"
version = "0.3.0"
description = "Typed application settings from defaults, a TOML file and the environment"
requires-python = ">=3.11"
dependencies = []

[build-system]
requires = ["setuptools>=68"]
build-backend = "setuptools.build_meta"

[tool.setuptools.packages.find]
where = ["src"]

[tool.black]
line-length = 100
target-version = ["py311"]
EOF

put src/layerconf/__init__.py <<'EOF'
"""Typed settings from dataclass defaults, a TOML file and the environment."""

from .errors import ConfigError
from .loader import load

__all__ = ["ConfigError", "load"]
__version__ = "0.3.0"
EOF

commit "Release 0.3.0"
tag v0.3.0 "layerconf 0.3.0: TOML settings files, environment overrides"

# --- commit 7: the merge fix -------------------------------------------------------------
put src/layerconf/merge.py <<'EOF'
"""Combining layers of settings data."""

from .schema import Data


def deep_merge(base: Data, override: Data) -> Data:
    """Merge override over base. Tables merge key by key; any other value replaces."""
    result = dict(base)
    for key, value in override.items():
        if isinstance(value, dict) and isinstance(result.get(key), dict):
            result[key] = deep_merge(result[key], value)
        else:
            result[key] = value
    return result
EOF

commit "Fix values leaking from one load() into the next" "deep_merge() updated its first argument in place. load() passes it the
result of schema.defaults_for(), which is cached per schema class with
functools.cache, so the first load() wrote its file and environment
values into the cached defaults, and every later load() of the same
schema in the process started from them. A key removed from the file
kept its old value until restart; an unknown key, once seen, made every
later load() fail.

deep_merge() must build new dicts and never modify its arguments, and
nothing else may modify what defaults_for() returns."
