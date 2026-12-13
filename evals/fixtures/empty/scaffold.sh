#!/bin/sh
# Builds the "empty" fixture: one commit with a one-line README.md and a
# title-only CLAUDE.md. No code. See ../README.md.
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
GIT_AUTHOR_NAME='Robin Vale'
GIT_AUTHOR_EMAIL='robin.vale@example.invalid'
GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME
GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL
export GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
tz=+0000
now=1795946400 # first commit lands one day later: 2026-11-30 10:00 UTC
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
put() { mkdir -p "$(dirname "$1")"; cat > "$1"; }

git init -q
git symbolic-ref HEAD refs/heads/main

# --- commit 1 ----------------------------------------------------------------
put README.md <<'EOF'
# shelfmark — a planned tool for keeping a personal reading list; nothing is built yet.
EOF

put CLAUDE.md <<'EOF'
# CLAUDE.md
EOF

commit "Initial commit"
