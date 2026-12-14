#!/bin/bash
# Hat sich ein Teil zwischen der Version, die in der Umgebung laeuft, und der neuen Version geaendert?
# Aufruf: scripts/changes.sh backend|frontend VON NACH   (Versionen ohne v, z.B. 1.2.0 1.3.0) -> true|false
# VON kommt aus der Umgebung (/backend/version.txt bzw. /version.txt), nicht vom vorherigen Tag:
# staging und prod koennen verschiedene Versionen haben (abgelehnter Release, Hotfix).
set -euo pipefail
PART="$1"
FROM="$2"
TO="$3"

# nichts deployt oder unbekannte Version (z.B. neue Instanz): alles deployen
if [ -z "$FROM" ] || ! git rev-parse -q --verify "refs/tags/v$FROM" > /dev/null; then
  echo "laufende Version '$FROM' unbekannt, $PART wird deployt" >&2
  echo true
  exit 0
fi
echo "$PART: vergleiche v$FROM..v$TO" >&2

if [ "$PART" = backend ]; then
  # Backend = alles, was ins JAR kommt
  if [ -n "$(git diff --name-only "v$FROM" "v$TO" -- src/main settings.gradle gradle)" ]; then
    echo true
    exit 0
  fi
  # build.gradle zaehlt nur, wenn sich mehr als die Versionsnummer geaendert hat (die aendert sich bei jedem Release)
  if git diff -U0 "v$FROM" "v$TO" -- build.gradle | grep '^[+-][^+-]' | grep -qv "^[+-]version = "; then
    echo true
    exit 0
  fi
  echo false
else
  # Frontend = der Ordner frontend/
  if [ -n "$(git diff --name-only "v$FROM" "v$TO" -- frontend)" ]; then
    echo true
  else
    echo false
  fi
fi
