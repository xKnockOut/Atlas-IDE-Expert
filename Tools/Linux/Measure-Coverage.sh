#!/usr/bin/env bash
# Misst die Zeilenabdeckung des FPC-Testprogramms (Tools/Linux/FpcTests.txt) mit Valgrind/Callgrind (#3140).
# Läuft in coverage.yml (nachts); unter Valgrind dauern die Tests etwa 40 Minuten.
#
# Aufruf: Tools/Linux/Measure-Coverage.sh [<Ausgabeordner>]   (Standard: Output/Linux64/Coverage)
#
# Ablauf: Test-Fpc.sh übersetzt ohne Benchmarks (die scheitern an der Verlangsamung). Zeilen mit Code liest
# objdump aus dem ungestrippten Programm. Valgrind 3.22 bricht an der Symboltabelle von FPC ab (Assertion
# in_rx), deshalb läuft eine Kopie, die nur die DWARF-Abschnitte behält. Callgrind schreibt Befehlsadressen;
# Coverage-Report.py ordnet sie über die objdump-Tabelle Zeilen zu (Valgrinds Zeileninfo für FPC ist lückenhaft).
#
# Ergebnis: Exit-Code des Testprogramms (Bericht entsteht auch bei gescheiterten Tests); 2/3 wie Test-Fpc.sh.

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUTDIR="${1:-$REPO/Output/Linux64/Coverage}"
BIN="$REPO/Output/Linux64/FpcTests/Bin/AtlasFpcTests"

log() { echo "[Measure-Coverage] $*" >&2; }

ATLAS_FPC_SKIP_CATEGORIES=Benchmark ATLAS_FPC_BUILD_ONLY=1 "$REPO/Tools/Linux/Test-Fpc.sh"

mkdir -p "$OUTDIR"
log "Lese Zeilen mit Code (objdump)"
objdump -w --dwarf=decodedline "$BIN" > "$OUTDIR/objdump.txt"

strip --strip-all --keep-section=.debug_aranges --keep-section=.debug_info --keep-section=.debug_abbrev \
  --keep-section=.debug_line --keep-section=.debug_frame \
  --keep-section=.debug_str --keep-section=.debug_line_str -o "$BIN.stripped" "$BIN"

log "Starte Tests unter Callgrind"
cd "$REPO"
set +e
valgrind --tool=callgrind --dump-instr=yes --compress-pos=no --compress-strings=no \
  --callgrind-out-file="$OUTDIR/callgrind.out" "$BIN.stripped" > "$OUTDIR/tests.log" 2>&1
mExit=$?
set -e
tail -n 5 "$OUTDIR/tests.log" >&2
log "Testprogramm endete mit $mExit"

if [ ! -s "$OUTDIR/callgrind.out" ]; then
  log "Keine Callgrind-Ausgabe"
  exit 3
fi
python3 -I "$REPO/Tools/Linux/Coverage-Report.py" "$REPO" "$OUTDIR/objdump.txt" "$OUTDIR/callgrind.out" "$OUTDIR" \
  --exit-code "$mExit"
exit "$mExit"
