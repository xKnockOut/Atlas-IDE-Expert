#!/usr/bin/env bash
# Selbstprüfung je Plugin-Package: prüft jedes Packages/Atlas.IDE.*/<Package>.dproj mit der
# atlas.json und der atlas-baseline.json des Packages. Jeder Treffer außerhalb der Baseline ist neu und lässt das
# Skript scheitern, auch Hinweise.
#
# Aufruf: Tools/Linux/Check-PluginPackages.sh [<AtlasServer>] [--seit <Ref>] [--index-cache <Ordner>] [<Package> ...]
#
#   <AtlasServer>  Programm (Standard: Output/Linux64/Bin/AtlasServer, sonst AtlasServer aus PATH)
#   --seit <Ref>   Pull Request: nur Packages mit geänderten Dateien, und davon nur die geänderten Dateien (--units, siehe
#                  betroffene_packages). Der Symbolindex umfasst trotzdem das ganze Package samt allem, was es einbindet;
#                  die Treffer einer Datei sind dieselben wie im vollen Lauf. Treffer, die schon auf <Ref> standen, machen
#                  den Pull Request nicht rot
#   --index-cache <Ordner>  Ordner der Index-Caches, an jeden AtlasServer-Aufruf weitergereicht (#2995); die CI stellt
#                  ihn vom Lauf auf main-merging wieder her (Tools/Linux/Fetch-IndexCache.sh für frische
#                  Umgebungen). Ein fehlender, fremder oder beschädigter Cache kostet nur den Neuaufbau.
#   <Package>      nur diese Packages, z. B. Atlas.IDE.Designer (Standard: alle)
#
#   Umgebung: ATLAS_CHECK_JOBS (gleichzeitige Prüfläufe, Standard: Zahl der Kerne)
#             ATLAS_SHARD=<k>/<n> (nur der k-te von n Teilen; die Packages werden nach Zahl ihrer .pas-Dateien
#             verteilt, das größte zuerst in den leichtesten Teil. Die CI prüft so mehrere Teile in eigenen Jobs.)
#
# Neue Treffer beheben. Nur wenn sich die Konfiguration ändert (Tools/Update-PackageConfigs.ps1), die Baseline des
# Packages neu erzeugen: AtlasServer --check Packages/<Package>/<Package>.dproj --update-baseline
#
# Ergebnis: Exit-Code 0 ohne neue Treffer, 1 mit neuen Treffern, 3 bei einem Fehler des Laufs.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SERVER=""
if [[ $# -gt 0 && "$1" != Atlas.IDE.* && "$1" != --* ]]; then
  SERVER="$1"
  shift
elif [[ -x "$ROOT/Output/Linux64/Bin/AtlasServer" ]]; then
  SERVER="$ROOT/Output/Linux64/Bin/AtlasServer"
else
  SERVER="AtlasServer"
fi

SEIT=""
INDEX_CACHE=""
while [[ $# -gt 1 && ( "$1" == "--seit" || "$1" == "--index-cache" ) ]]; do
  if [[ "$1" == "--seit" ]]; then
    SEIT="$2"
  else
    INDEX_CACHE="$2"
  fi
  shift 2
done

PACKAGES=("$@")
if [[ ${#PACKAGES[@]} -eq 0 ]]; then
  for DIR in "$ROOT"/Packages/Atlas.IDE.*/; do
    NAME="$(basename "$DIR")"
    [[ -f "$DIR$NAME.dproj" ]] && PACKAGES+=("$NAME")
  done
fi

# Packages, die die Änderungen seit $SEIT betreffen, und was in ihnen zählt (Pull Request).
#  - Geänderte Dateien unter Packages/Atlas.IDE.<Package> (auch Base): das Package wird geprüft, aber nur in den
#    geänderten Dateien. Treffer in unveränderten Dateien standen schon auf dem Ziel (oder entstehen erst durch
#    das Zusammenspiel mit anderen Packages) und sollen keinen fremden Pull Request blockieren; der volle Lauf nach dem
#    Merge auf main-merging zählt sie.
#  - Ändert der Pull Request atlas.json oder atlas-baseline.json eines Packages, zählen in diesem Package alle Treffer.
#  - Gemeinsame Quellen (Atlas.Common, Atlas.Text, Atlas.Windows, Atlas.Linux, Application, Tests) betreffen kein Plugin-
#    Package unmittelbar (ihre Metriken prüft der Teil repo); Doku, Changelog-Fragmente, Workflows und Prüfskripte unter
#    Tools/ (außer Tools/Linux) ändern nichts.
#  - Alles andere (atlas.json im Wurzelordner, Tools/Linux, unbekannte Pfade) kann jedes Package betreffen: alle Packages,
#    alle Treffer.
# Eingabe: die Änderungen seit $SEIT in $WORK/alle.txt.
# Ergebnis: Packages auf stdout, die geänderten Dateien nach $WORK/geaendert.txt, Packages mit allen Treffern nach
# $WORK/voll.txt; Rückgabe 1 für „alles prüfen, nichts filtern“.
betroffene_packages() {
  local -A PAKET=()
  local -A VOLL=()
  local PFAD
  : > "$WORK/geaendert.txt"
  : > "$WORK/voll.txt"
  while IFS= read -r PFAD; do
    [[ -z "$PFAD" ]] && continue
    echo "$PFAD" >> "$WORK/geaendert.txt"
    if [[ "$PFAD" =~ ^Packages/(Atlas\.IDE\.[^/]+)/ ]]; then
      PAKET[${BASH_REMATCH[1]}]=1
      if [[ "$PFAD" =~ /(atlas|atlas-baseline)\.json$ ]]; then
        VOLL[${PFAD#Packages/}]=1
      fi
    elif [[ "$PFAD" =~ ^(docs/|changelog\.d/|\.github/) || "$PFAD" =~ ^[^/]+\.md$ \
            || ( "$PFAD" =~ ^Tools/ && ! "$PFAD" =~ ^Tools/Linux/ ) \
            || "$PFAD" =~ ^(Packages/Atlas\.(Common|Text|Windows|Linux)|Application|Tests)/ ]]; then
      :
    else
      echo "$PFAD betrifft alle Packages" >&2
      return 1
    fi
  done < "$WORK/alle.txt"
  local NAME
  for NAME in "${PACKAGES[@]}"; do
    [[ -n "${PAKET[$NAME]:-}" ]] && echo "$NAME"
    [[ -n "${VOLL[$NAME/atlas.json]:-}${VOLL[$NAME/atlas-baseline.json]:-}" ]] && echo "$NAME" >> "$WORK/voll.txt"
  done
  return 0
}

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
: > "$WORK/geaendert.txt"
: > "$WORK/voll.txt"
FILTER=0

if [[ -n "$SEIT" ]]; then
  # Hier und nicht in einer Prozessersetzung: Deren Exit-Code geht verloren, und ein unbekannter Stand ergäbe „keine
  # Änderungen“, also einen grünen Lauf ohne Prüfung.
  if ! git -C "$ROOT" -c core.quotepath=off diff --name-only "$SEIT" HEAD > "$WORK/alle.txt"; then
    echo "Änderungen seit $SEIT nicht ermittelt" >&2
    exit 3
  fi
  if AUSWAHL="$(betroffene_packages)"; then
    FILTER=1
    mapfile -t PACKAGES <<< "$AUSWAHL"
    [[ -z "$AUSWAHL" ]] && PACKAGES=()
    echo "Geändert seit $SEIT: ${#PACKAGES[@]} Package(s) betroffen: ${PACKAGES[*]:-keins}" >&2
  fi
fi

# Teil k von n: Packages absteigend nach Zahl der .pas-Dateien, jedes in den Teil mit der kleinsten Summe.
if [[ -n "${ATLAS_SHARD:-}" ]]; then
  if [[ ! "$ATLAS_SHARD" =~ ^([0-9]+)/([0-9]+)$ ]] || (( BASH_REMATCH[1] < 1 || BASH_REMATCH[1] > BASH_REMATCH[2] )); then
    echo "ATLAS_SHARD=$ATLAS_SHARD: erwartet <k>/<n> mit 1 <= k <= n" >&2
    exit 3
  fi
  TEIL=${BASH_REMATCH[1]}
  TEILE=${BASH_REMATCH[2]}
  declare -a LAST=()
  for (( I = 1; I <= TEILE; I++ )); do LAST[I]=0; done
  AUSWAHL=()
  while read -r ZAHL NAME; do
    [[ -z "$NAME" ]] && continue
    ZIEL=1
    for (( I = 2; I <= TEILE; I++ )); do
      (( LAST[I] < LAST[ZIEL] )) && ZIEL=$I
    done
    LAST[ZIEL]=$(( LAST[ZIEL] + ZAHL ))
    (( ZIEL == TEIL )) && AUSWAHL+=("$NAME")
  done < <(for NAME in "${PACKAGES[@]}"; do
             [[ -z "$NAME" ]] && continue
             echo "$(find "$ROOT/Packages/$NAME" -name '*.pas' | wc -l) $NAME"
           done | sort -k1,1nr -k2,2)
  PACKAGES=("${AUSWAHL[@]}")
  echo "Teil $TEIL von $TEILE: ${PACKAGES[*]:-keine Packages}" >&2
fi

if [[ ${#PACKAGES[@]} -eq 0 ]]; then
  echo "Keine Packages zu prüfen." >&2
  exit 0
fi

# Ein Package prüfen; Ausgabe nach $WORK/<Package>.log, Exit-Code 0/1/3 wie das Skript.
check_package() {
  local NAME="$1"
  local PROJECT="$ROOT/Packages/$NAME/$NAME.dproj"
  local CACHE=()
  [[ -n "$INDEX_CACHE" ]] && CACHE=(--index-cache "$INDEX_CACHE")
  # Pull Request: nur die geänderten Dateien prüfen. Gelöschte zählen nicht, es gibt nichts mehr zu prüfen.
  local GEAENDERT="$WORK/$NAME.geaendert.txt"
  local UNITS=()
  : > "$GEAENDERT"
  if [[ "$FILTER" -eq 1 ]] && ! grep -qxF "$NAME" "$WORK/voll.txt"; then
    local PFAD
    while IFS= read -r PFAD; do
      if [[ "$PFAD" == "Packages/$NAME/"* && -e "$ROOT/$PFAD" ]]; then
        echo "${PFAD#"Packages/$NAME/"}" >> "$GEAENDERT"
      fi
    done < "$WORK/geaendert.txt"
    if [[ ! -s "$GEAENDERT" ]]; then
      echo "$NAME: nur gelöschte Dateien, nichts zu prüfen"
      return 0
    fi
    UNITS=(--units "$(paste -sd, "$GEAENDERT")")
  fi
  if ! "$SERVER" --check "$PROJECT" "${UNITS[@]}" "${CACHE[@]}" --format json --fail-on never \
      --output "$WORK/$NAME.json" 2> "$WORK/$NAME.err"; then
    cat "$WORK/$NAME.err"
    echo "$NAME: Prüflauf gescheitert"
    return 3
  fi
  python3 - "$WORK/$NAME.json" "$NAME" "$GEAENDERT" <<'PY'
import json, sys
data = json.load(open(sys.argv[1], encoding='utf-8'))
name = sys.argv[2]
geaendert = [line.rstrip('\n') for line in open(sys.argv[3], encoding='utf-8')]
geprueft = set()
count = 0
for item in data['files']:
    pfad = item['path'].replace(chr(92), '/')
    geprueft.add(pfad)
    for finding in item['findings']:
        count += 1
        line = finding['range']['start']['line'] + 1
        print(f"::error file=Packages/{name}/{pfad},line={line}::{finding['rule']}: {finding['message']}")
print(f"{name}: {count} neue Treffer in {data['summary']['files']} Dateien")
# Ohne diese Probe wäre der Lauf grün, wenn --units eine geänderte Unit nicht auswählt.
fehlend = [pfad for pfad in geaendert if pfad.endswith('.pas') and pfad not in geprueft]
for pfad in fehlend:
    print(f'Packages/{name}/{pfad}: geändert, aber nicht geprüft')
sys.exit(3 if fehlend else 1 if count else 0)
PY
}

# Die Packages laufen parallel (so viele wie Kerne); die Ausgaben erscheinen danach in fester Reihenfolge.
JOBS="${ATLAS_CHECK_JOBS:-$(nproc 2>/dev/null || echo 2)}"
declare -A PIDS=()
for NAME in "${PACKAGES[@]}"; do
  while [[ "$(jobs -rp | wc -l)" -ge "$JOBS" ]]; do
    wait -n || true
  done
  check_package "$NAME" > "$WORK/$NAME.log" 2>&1 &
  PIDS[$NAME]=$!
done

FAILED=0
for NAME in "${PACKAGES[@]}"; do
  CODE=0
  wait "${PIDS[$NAME]}" || CODE=$?
  cat "$WORK/$NAME.log" >&2
  if [[ "$CODE" -eq 3 ]]; then
    exit 3
  elif [[ "$CODE" -ne 0 ]]; then
    FAILED=1
  fi
done
exit "$FAILED"
