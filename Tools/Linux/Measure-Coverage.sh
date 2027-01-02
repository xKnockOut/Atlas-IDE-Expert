#!/usr/bin/env bash
# Misst die Zeilenabdeckung des FPC-Testprogramms (Tools/Linux/FpcTests.txt) mit Valgrind/Callgrind (#3140).
# Läuft in coverage.yml (nachts); unter Valgrind dauern die Tests etwa zwei Stunden.
#
# Aufruf: Tools/Linux/Measure-Coverage.sh [<Ausgabeordner>]   (Standard: Output/Linux64/Coverage)
#         Tools/Linux/Measure-Coverage.sh --area <Bereich> [--area <Bereich> ...] [Optionen] [<Ausgabeordner>]
#         Tools/Linux/Measure-Coverage.sh --list <Datei> [Optionen] [<Ausgabeordner>]
#
# Teilmessung (#4052): --area misst nur die Testunits, die Units des Bereichs einbinden (Tools/Linux/Tests-For.py,
# Bereich wie in CoverageBaseline.json, z. B. "Atlas.Text" oder "Atlas.IDE.Editor (Hosting)"), --list nur die
# Testunits einer Liste im Format von FpcTests.txt. Standard-Ausgabeordner dann Output/Linux64/Coverage-Teil, damit
# der Bericht des ganzen Laufs bleibt. Die Untergrenze prüft Check-Coverage.py nur für die genannten Bereiche
# (mit --list gar nicht). Groß-/Kleinschreibung des Bereichs ist egal; einzelne Units misst --list mit der Liste aus
# Tests-For.py <Unit> --out <Datei>.
#   --timeout <Dauer>  Grenze für den Lauf unter Callgrind wie bei timeout(1): 90m, 2h, 30s (Zahl allein: Minuten)
#   --background       startet die Messung abgelöst im Hintergrund und kehrt sofort zurück (für das MCP-Werkzeug
#                      measure_test_coverage): Protokoll in measure.log, Prozessnummer in measure.pid, Anfrage in
#                      measure.info, am Ende der Exit-Code in measure.exit (alle im Ausgabeordner)
# Läufe schließen sich gegenseitig aus (Sperrdatei Output/Linux64/Measure-Coverage.lock, flock): Läuft schon einer,
# endet der zweite sofort mit Exit-Code 5. Ein Testlauf mit Test-Fpc.sh darf daneben laufen: Die Messung baut in den
# eigenen Ordner Output/Linux64/FpcCoverage.
#
# Ablauf: Test-Fpc.sh übersetzt ohne Benchmarks (die scheitern an der Verlangsamung). Zeilen mit Code liest
# objdump aus dem ungestrippten Programm. Valgrind 3.22 bricht an der Symboltabelle von FPC ab (Assertion
# in_rx), deshalb läuft eine Kopie, die nur die DWARF-Abschnitte behält. Callgrind schreibt Befehlsadressen;
# Coverage-Report.py ordnet sie über die objdump-Tabelle Zeilen zu (Valgrinds Zeileninfo für FPC ist lückenhaft).
#
# Danach prüft Check-Coverage.py die Abdeckung je Bereich gegen die Untergrenze in Tools/Linux/CoverageBaseline.json
# (nur nach oben anheben: Check-Coverage.py <coverage-units.tsv> Tools/Linux/CoverageBaseline.json --update [--margin 2]).
#
# Ergebnis: 0, auch wenn einzelne Tests unter Valgrind scheitern (Exit-Code 1 des Testprogramms, Verlangsamung);
# bei Absturz dessen Exit-Code; 2 bei Aufruffehlern, unbekanntem Bereich oder einem Bereich ohne Testunits, 3 wie
# Test-Fpc.sh; 4, wenn ein Bereich unter seiner Untergrenze liegt oder in der Messung fehlt; 5, wenn schon eine
# Messung läuft; 6, wenn die Zeitgrenze erreicht ist. Der Bericht entsteht außer bei 2, 3, 5 und 6 in jedem Fall;
# ein früherer Bericht im Ausgabeordner ist weg, sobald die Messung beginnt.

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILD="$REPO/Output/Linux64/FpcCoverage"
BIN="$BUILD/Bin/AtlasFpcTests"
LOCK="$REPO/Output/Linux64/Measure-Coverage.lock"

log() { echo "[Measure-Coverage] $*" >&2; }
fail() { log "$*"; exit 2; }

mAreas=()
mList=""
mTimeout=""
mBackground=0
mOutDir=""
while [ $# -gt 0 ]; do
  case "$1" in
    --area) [ $# -ge 2 ] || fail "--area braucht einen Bereich"; mAreas+=("$2"); shift 2 ;;
    --list) [ $# -ge 2 ] || fail "--list braucht eine Datei"; mList="$2"; shift 2 ;;
    --timeout) [ $# -ge 2 ] || fail "--timeout braucht eine Dauer"; mTimeout="$2"; shift 2 ;;
    --background) mBackground=1; shift ;;
    --*) fail "Unbekannter Schalter: $1" ;;
    *) [ -z "$mOutDir" ] || fail "Nur ein Ausgabeordner: $1"; mOutDir="$1"; shift ;;
  esac
done

if [ ${#mAreas[@]} -gt 0 ] && [ -n "$mList" ]; then
  fail "--area oder --list, nicht beides"
fi
if [ -n "$mList" ] && [ ! -f "$mList" ]; then
  fail "Liste fehlt: $mList"
fi
if [ -n "$mTimeout" ]; then
  [[ "$mTimeout" =~ ^[0-9]+[smh]?$ ]] || fail "--timeout erwartet eine Dauer wie 90m, 2h oder 30s: $mTimeout"
  [[ "$mTimeout" =~ [smh]$ ]] || mTimeout="${mTimeout}m"
fi
mPartial=0
if [ ${#mAreas[@]} -gt 0 ] || [ -n "$mList" ]; then
  mPartial=1
fi
if [ -z "$mOutDir" ]; then
  if [ "$mPartial" = 1 ]; then
    mOutDir="$REPO/Output/Linux64/Coverage-Teil"
  else
    mOutDir="$REPO/Output/Linux64/Coverage"
  fi
fi
mkdir -p "$mOutDir" "$(dirname "$LOCK")"
OUTDIR="$(cd "$mOutDir" && pwd)"

# Sperre: Der Deskriptor bleibt bis zum Ende offen, auch in Kindprozessen; so gilt sie für den ganzen Lauf.
# Mit --background erbt das abgelöste Skript die Sperre (ATLAS_MEASURE_LOCKED); ohne Lücke, in der die Messung als
# abgebrochen gälte oder eine andere begänne.
if [ "${ATLAS_MEASURE_LOCKED:-}" != 1 ]; then
  exec 9>"$LOCK"
  # Kurz warten: Die Frage nach der Sperre (Core.CoverageMeasure) hält sie selbst für einen Augenblick.
  if ! flock -w 1 9; then
    log "Eine Messung läuft bereits (Sperre $LOCK)"
    exit 5
  fi
fi
unset ATLAS_MEASURE_LOCKED

# Testliste der Teilmessung; mit --area aus Tests-For.py. Dort gelten auch Units und Pfade; im Bericht stehen aber nur
# Bereiche, deshalb vorher deren Namen prüfen und in ihre Schreibung bringen.
mTests="$OUTDIR/tests.txt"
if [ ${#mAreas[@]} -gt 0 ]; then
  mNames="$(python3 -I "$REPO/Tools/Linux/Tests-For.py" --area-names "${mAreas[@]}" --repo "$REPO")" || exit 2
  mapfile -t mAreas <<< "$mNames"
  python3 -I "$REPO/Tools/Linux/Tests-For.py" "${mAreas[@]}" --repo "$REPO" --out "$mTests" || exit 2
elif [ -n "$mList" ]; then
  if [ "$(cd "$(dirname "$mList")" && pwd)/$(basename "$mList")" != "$mTests" ]; then
    cp "$mList" "$mTests"
  fi
fi
mCount=0
if [ "$mPartial" = 1 ]; then
  mCount="$(grep -cvE '^[[:space:]]*(#|$)' "$mTests" || true)"
  if [ "$mCount" -eq 0 ]; then
    log "Keine Testunits zu messen (${mAreas[*]:-$mList})"
    exit 2
  fi
  log "$mCount Testunits: ${mAreas[*]:-$mList}"
fi

# Ein Abbruch ließe sonst den Bericht des vorigen Laufs als Ergebnis dieses Laufs liegen.
rm -f "$OUTDIR"/{coverage-lines.json,coverage-units.tsv,coverage-areas.md,summary.md,baseline-check.md} \
  "$OUTDIR"/{objdump.txt,callgrind.out,tests.log}

if [ "$mBackground" = 1 ]; then
  rm -f "$OUTDIR/measure.exit" "$OUTDIR/measure.pid"
  {
    printf 'area=%s\n' "${mAreas[@]}"
    [ -z "$mList" ] || printf 'list=%s\n' "$mList"
    printf 'tests=%s\ntimeout=%s\nstarted=%s\n' "$mCount" "$mTimeout" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  } | grep -v '^area=$' > "$OUTDIR/measure.info"
  mChildArgs=()
  for mArea in "${mAreas[@]}"; do
    mChildArgs+=(--area "$mArea")
  done
  [ -z "$mList" ] || mChildArgs+=(--list "$mTests")
  [ -z "$mTimeout" ] || mChildArgs+=(--timeout "$mTimeout")
  mChildArgs+=("$OUTDIR")
  # Geerbte Deskriptoren schließen (etwa die Pipes des aufrufenden Servers, die FPC nicht schließt): Hielte die
  # Messung sie offen, wartete der Aufrufer bis zu ihrem Ende. 9 ist die Sperre, 255 ist das Skript selbst, das bash noch liest.
  for mFd in /proc/$$/fd/*; do
    mFd="${mFd##*/}"
    if [ "$mFd" -gt 2 ] && [ "$mFd" -ne 9 ] && [ "$mFd" -ne 255 ]; then
      eval "exec $mFd>&-" 2>/dev/null || true
    fi
  done
  ATLAS_MEASURE_LOCKED=1 setsid bash -c '"$@"; echo $? > "$0/measure.exit"' "$OUTDIR" "${BASH_SOURCE[0]}" "${mChildArgs[@]}" \
    > "$OUTDIR/measure.log" 2>&1 < /dev/null &
  echo $! > "$OUTDIR/measure.pid"
  echo "$!"
  log "Messung läuft im Hintergrund (Prozess $!), Protokoll: $OUTDIR/measure.log"
  exit 0
fi

mBuild=(env ATLAS_FPC_OUT="$BUILD" ATLAS_FPC_SKIP_CATEGORIES=Benchmark ATLAS_FPC_BUILD_ONLY=1
  "$REPO/Tools/Linux/Test-Fpc.sh")
if [ "$mPartial" = 1 ]; then
  mBuild+=("$mTests")
fi
"${mBuild[@]}"

log "Lese Zeilen mit Code (objdump)"
objdump -w --dwarf=decodedline "$BIN" > "$OUTDIR/objdump.txt"

strip --strip-all --keep-section=.debug_aranges --keep-section=.debug_info --keep-section=.debug_abbrev \
  --keep-section=.debug_line --keep-section=.debug_frame \
  --keep-section=.debug_str --keep-section=.debug_line_str -o "$BIN.stripped" "$BIN"

log "Starte Tests unter Callgrind"
cd "$REPO"
mLimit=()
if [ -n "$mTimeout" ]; then
  mLimit=(timeout --kill-after=30s "$mTimeout")
fi
set +e
"${mLimit[@]}" valgrind --tool=callgrind --dump-instr=yes --compress-pos=no --compress-strings=no \
  --callgrind-out-file="$OUTDIR/callgrind.out" "$BIN.stripped" > "$OUTDIR/tests.log" 2>&1
mExit=$?
set -e
tail -n 5 "$OUTDIR/tests.log" >&2
if [ -n "$mTimeout" ] && { [ "$mExit" -eq 124 ] || [ "$mExit" -eq 137 ]; }; then
  log "Zeitgrenze $mTimeout erreicht; Messung abgebrochen"
  exit 6
fi
log "Testprogramm endete mit $mExit"

if [ ! -s "$OUTDIR/callgrind.out" ]; then
  log "Keine Callgrind-Ausgabe"
  exit 3
fi
python3 -I "$REPO/Tools/Linux/Coverage-Report.py" "$REPO" "$OUTDIR/objdump.txt" "$OUTDIR/callgrind.out" "$OUTDIR" \
  --exit-code "$mExit"

mCheck=0
if [ "$mPartial" = 0 ]; then
  python3 -I "$REPO/Tools/Linux/Check-Coverage.py" "$OUTDIR/coverage-units.tsv" \
    "$REPO/Tools/Linux/CoverageBaseline.json" --summary "$OUTDIR/baseline-check.md" || mCheck=$?
elif [ ${#mAreas[@]} -gt 0 ]; then
  mAreaArgs=()
  for mArea in "${mAreas[@]}"; do
    mAreaArgs+=(--area "$mArea")
  done
  python3 -I "$REPO/Tools/Linux/Check-Coverage.py" "$OUTDIR/coverage-units.tsv" \
    "$REPO/Tools/Linux/CoverageBaseline.json" "${mAreaArgs[@]}" --summary "$OUTDIR/baseline-check.md" || mCheck=$?
fi
# Exit-Code 1 heißt: einzelne Tests sind fehlgeschlagen. Unter Valgrind scheitern zeitabhängige Tests an der
# Verlangsamung; die Tests selbst prüft der Lauf in jedem Pull Request. Die Abdeckung bleibt gültig, der Bericht
# nennt den Exit-Code. Andere Codes (Absturz) lassen den Job scheitern.
if [ "$mExit" -eq 1 ]; then
  log "Einzelne Tests scheiterten unter Valgrind (Verlangsamung); die Abdeckung gilt trotzdem"
  mExit=0
fi
if [ "$mExit" -eq 0 ] && [ "$mCheck" -ne 0 ]; then
  exit 4
fi
exit "$mExit"
