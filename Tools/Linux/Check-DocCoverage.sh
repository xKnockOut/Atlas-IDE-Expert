#!/usr/bin/env bash
# XMLDoc-Abdeckung bei 100 % halten (#4023): Jedes Mitglied im interface-Teil von Packages, Application und Setup,
# gleich welcher Sichtbarkeit, und jede Unit selbst braucht einen ///-Block mit <summary> (oder <inheritdoc/>).
# override, Properties ohne Typ und Tests/** zählen nicht. Jede Lücke lässt das Skript scheitern.
#
# Aufruf: Tools/Linux/Check-DocCoverage.sh [<AtlasServer>] [--index-cache <Ordner>]
#
#   <AtlasServer>  Programm (Standard: Output/Linux64/Bin/AtlasServer, sonst AtlasServer aus PATH)
#   --index-cache <Ordner>  Ordner der Index-Caches, an jeden AtlasServer-Aufruf weitergereicht
#
# Es zählt die Zahl der Lücken, nicht der Prozentwert: Eine Lücke unter 48 000 Mitgliedern rundet auf 100 %.
#
# Ergebnis: Exit-Code 0 ohne Lücken, 1 mit Lücken (je Lücke eine Zeile mit Datei, Zeile und Mitglied), 3 bei einem
# Fehler des Laufs oder einem Ziel ohne Mitglieder.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SERVER="AtlasServer"
if [[ $# -gt 0 && "$1" != --* ]]; then
  SERVER="$1"
  shift
elif [[ -x "$ROOT/Output/Linux64/Bin/AtlasServer" ]]; then
  SERVER="$ROOT/Output/Linux64/Bin/AtlasServer"
fi
CACHE=()
if [[ $# -gt 1 && "$1" == "--index-cache" ]]; then
  CACHE=(--index-cache "$2")
  shift 2
fi
if [[ $# -gt 0 ]]; then
  echo "Unbekanntes Argument: $1" >&2
  exit 3
fi
if [[ "$SERVER" == */* ]]; then
  SERVER="$(cd "$(dirname "$SERVER")" && pwd)/$(basename "$SERVER")"
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cd "$ROOT"

# Nacheinander: Der erste Lauf baut den Index auf, die übrigen lesen ihn aus dem Cache.
FAILED=0
for TARGET in Packages Application Setup; do
  CODE=0
  "$SERVER" --doc-coverage "$TARGET" --doc-visibility all --doc-limit 0 "${CACHE[@]}" --format json \
    --output "$WORK/$TARGET.json" 2> "$WORK/$TARGET.err" || CODE=$?
  if [[ "$CODE" -ne 0 ]]; then
    cat "$WORK/$TARGET.err" >&2
    echo "$TARGET: Lauf gescheitert (Exit-Code $CODE)" >&2
    FAILED=3
    continue
  fi
  python3 -I - "$WORK/$TARGET.json" "$TARGET" <<'PY' || CODE=$?
import json, sys
data = json.load(open(sys.argv[1], encoding='utf-8'))
target = sys.argv[2]
for gap in data['gaps']:
    path = f"{target}/{gap['file'].replace(chr(92), '/')}"
    print(f"::error file={path},line={gap['line']}::Ohne XMLDoc: {gap['name']} ({gap['kind']})")
print(f"{target}: {data['documented']} von {data['total']} Mitgliedern dokumentiert")
if data['total'] == 0:
    print(f"{target}: keine Mitglieder gefunden", file=sys.stderr)
    sys.exit(3)
sys.exit(1 if data['gapCount'] else 0)
PY
  if [[ "$CODE" -gt "$FAILED" ]]; then
    FAILED="$CODE"
  fi
done
exit "$FAILED"
