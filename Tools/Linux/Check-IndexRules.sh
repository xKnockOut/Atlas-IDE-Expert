#!/usr/bin/env bash
# Index-Regeln über Application und Packages/Atlas.Common (B-01), wie die Plugin-Packages in Check-PluginPackages.sh:
# mit der atlas.json im Wurzelordner und der atlas-baseline-ci.json im jeweiligen Ordner (Pfade relativ zu ihm, jeder
# Eintrag mit Begründung in reason; die atlas-baseline.json dort ist die lokale, nicht eingecheckte). Jeder Treffer
# außerhalb der Baseline lässt das Skript scheitern, auch Hinweise.
#
# Aufruf: Tools/Linux/Check-IndexRules.sh [<AtlasServer>] [--seit <Ref>] [--index-cache <Ordner>]
#
#   <AtlasServer>  Programm (Standard: Output/Linux64/Bin/AtlasServer, sonst AtlasServer aus PATH)
#   --seit <Ref>   Pull Request: nur die seit <Ref> geänderten Dateien prüfen (--units). Der Symbolindex umfasst
#                  trotzdem das ganze Projekt, die Treffer einer Datei sind dieselben wie im vollen Lauf. Treffer, die
#                  in unveränderten Dateien erst durch das Zusammenspiel entstehen, zeigt der volle Lauf nach dem Merge.
#                  Ändern sich atlas.json oder eine der beiden Baselines, wird alles geprüft.
#   --index-cache <Ordner>  Ordner der Index-Caches, an jeden AtlasServer-Aufruf weitergereicht
#
# Nicht --changed: Eine geänderte Projektdatei (.dpr, .dproj, .dpk) wählt dort alle Dateien aus.
#
# Ergebnis: Exit-Code 0 ohne neue Treffer, 1 mit neuen Treffern, 3 bei einem Fehler des Laufs oder wenn eine geänderte
# Unit im Bericht fehlt.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SERVER="AtlasServer"
if [[ $# -gt 0 && "$1" != --* ]]; then
  SERVER="$1"
  shift
elif [[ -x "$ROOT/Output/Linux64/Bin/AtlasServer" ]]; then
  SERVER="$ROOT/Output/Linux64/Bin/AtlasServer"
fi
if [[ "$SERVER" == */* ]]; then
  SERVER="$(cd "$(dirname "$SERVER")" && pwd)/$(basename "$SERVER")"
fi
SEIT=""
CACHE=()
while [[ $# -gt 0 ]]; do
  if [[ $# -gt 1 && "$1" == "--seit" ]]; then
    SEIT="$2"
  elif [[ $# -gt 1 && "$1" == "--index-cache" ]]; then
    CACHE=(--index-cache "$2")
  else
    echo "Unbekanntes Argument: $1" >&2
    exit 3
  fi
  shift 2
done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cd "$ROOT"

# Gelöschte Dateien zählen nicht: Es gibt nichts mehr zu prüfen.
: > "$WORK/geaendert.txt"
if [[ -n "$SEIT" ]]; then
  git -c core.quotepath=off diff --name-only "$SEIT" HEAD > "$WORK/alle.txt"
  if grep -qE '^(atlas\.json|(Application|Packages/Atlas\.Common)/atlas-baseline-ci\.json)$' "$WORK/alle.txt"; then
    SEIT=""
  else
    git -c core.quotepath=off diff --name-only --diff-filter=d "$SEIT" HEAD > "$WORK/geaendert.txt"
  fi
fi

FAILED=0
for TARGET in Application Packages/Atlas.Common; do
  UNITS=()
  if [[ -n "$SEIT" ]]; then
    AUSWAHL="$(sed -n "s|^$TARGET/||p" "$WORK/geaendert.txt" | paste -sd, -)"
    if [[ -z "$AUSWAHL" ]]; then
      echo "$TARGET: keine geänderten Dateien"
      continue
    fi
    UNITS=(--units "$AUSWAHL")
  fi
  REPORT="$WORK/$(basename "$TARGET").json"
  CODE=0
  "$SERVER" --check "$TARGET" --root . --baseline "$TARGET/atlas-baseline-ci.json" "${UNITS[@]}" "${CACHE[@]}" \
    --format json --fail-on never --output "$REPORT" || CODE=$?
  if [[ "$CODE" -ne 0 ]]; then
    echo "$TARGET: Lauf gescheitert (Exit-Code $CODE)" >&2
    FAILED=3
    continue
  fi
  python3 -I - "$REPORT" "$TARGET" "$WORK/geaendert.txt" <<'PY' || CODE=$?
import json, sys
data = json.load(open(sys.argv[1], encoding='utf-8'))
target = sys.argv[2]
changed = [line.rstrip('\n') for line in open(sys.argv[3], encoding='utf-8')]
checked = set()
count = 0
for item in data['files']:
    path = item['path'].replace(chr(92), '/')
    if not path.startswith(target + '/'):
        path = f'{target}/{path}'
    checked.add(path)
    for finding in item['findings']:
        count += 1
        line = finding['range']['start']['line'] + 1
        print(f"::error file={path},line={line}::{finding['rule']}: {finding['message']}")
print(f"{target}: {count} neue Treffer in {data['summary']['files']} Dateien")
# Ohne diese Probe wäre der Lauf grün, wenn --units eine geänderte Unit nicht auswählt.
missing = [path for path in changed if path.startswith(target + '/') and path.endswith('.pas') and path not in checked]
for path in missing:
    print(f'{path}: geändert, aber nicht geprüft', file=sys.stderr)
sys.exit(3 if missing else 1 if count else 0)
PY
  if [[ "$CODE" -gt "$FAILED" ]]; then
    FAILED="$CODE"
  fi
done
exit "$FAILED"
