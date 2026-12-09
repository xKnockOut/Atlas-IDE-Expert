#!/usr/bin/env python3
"""Prüft die gemessene Testabdeckung gegen die Untergrenze je Bereich (#3140, Measure-Coverage.sh).

Aufruf: Check-Coverage.py <coverage-units.tsv> <CoverageBaseline.json> [--summary <Datei.md>] [--update [--margin <Punkte>]]

coverage-units.tsv schreibt Coverage-Report.py (je Unit: Bereich, Zeilen, ausgeführte Zeilen). Die Basisdatei
nennt je Bereich die Untergrenze in Prozent und eine Toleranz in Prozentpunkten (Messrauschen durch zeitabhängige
Tests). Sinkt ein Bereich unter seine Untergrenze minus Toleranz oder fehlt er in der Messung (z. B. weil seine
Testunits aus FpcTests.txt gefallen sind), endet das Skript mit Exit-Code 1. Wie bei Check-Baselines gilt die
Untergrenze nur nach oben: --update hebt sie auf den gemessenen Stand an (abgerundet auf 0,1), nimmt neue Bereiche
auf und senkt nie. Eine Senkung gehört mit Begründung von Hand in die Basisdatei.

Ohne --update ändert das Skript nichts. --summary schreibt die Tabelle als Markdown (für die Job-Zusammenfassung).
"""
import json
import math
import os
import sys
from collections import OrderedDict

TOTAL = 'total'
TOTAL_CAPTION = 'Gesamt (erreichte Units)'


def read_areas(path):
    """{Bereich: (Zeilen, ausgeführt)} aus coverage-units.tsv; die Kopfzeile entfällt."""
    areas = {}
    with open(path, encoding='utf-8') as f:
        next(f, None)
        for line in f:
            parts = line.rstrip('\n').split('\t')
            if len(parts) < 5:
                continue
            total, hit = areas.get(parts[0], (0, 0))
            areas[parts[0]] = (total + int(parts[3]), hit + int(parts[4]))
    return areas


def percent_of(total, hit):
    return 100.0 * hit / total if total else 0.0


def floor_tenth(value):
    """Auf 0,1 abgerundet (Untergrenze darf den Messwert nie übersteigen)."""
    return math.floor(value * 10 + 1e-9) / 10.0


def measured(areas):
    """{Bereich: Prozent} samt Gesamtwert unter dem Schlüssel TOTAL."""
    result = {name: percent_of(t, h) for name, (t, h) in areas.items() if t}
    total = sum(t for t, _ in areas.values())
    hit = sum(h for _, h in areas.values())
    result[TOTAL] = percent_of(total, hit)
    return result


def evaluate(baseline, values):
    """[(Bereich, Untergrenze oder None, gemessen oder None, Status)] mit Status ok, sinkt, fehlt, neu, anheben."""
    tolerance = float(baseline.get('tolerance', 0.0))
    floors = dict(baseline.get('areas', {}))
    floors[TOTAL] = baseline.get(TOTAL)
    rows = []
    for name in sorted(set(floors) | set(values), key=lambda n: (n == TOTAL, n)):
        floor, value = floors.get(name), values.get(name)
        if floor is None:
            status = 'neu'
        elif value is None:
            status = 'fehlt'
        elif value < floor - tolerance:
            status = 'sinkt'
        elif value >= floor + 1.0:
            status = 'anheben'
        else:
            status = 'ok'
        rows.append((name, floor, value, status))
    return rows


def failed(rows):
    return [r for r in rows if r[3] in ('sinkt', 'fehlt')]


def number(value):
    return '–' if value is None else '%.1f %%' % value


def summary_lines(rows, tolerance):
    captions = {'ok': 'ok', 'sinkt': '**sinkt**', 'fehlt': '**fehlt in der Messung**', 'neu': 'neu (--update)',
                'anheben': 'Untergrenze anheben'}
    out = ['### Untergrenze je Bereich (Toleranz %.1f Punkte)' % tolerance, '',
           '| Bereich | Untergrenze | gemessen | Stand |', '|---|---:|---:|---|']
    for name, floor, value, status in rows:
        out.append('| %s | %s | %s | %s |' % (TOTAL_CAPTION if name == TOTAL else name, number(floor), number(value),
                                              captions[status]))
    return out


def updated(baseline, values, margin=0.0):
    """Basis mit angehobenen Untergrenzen (je `margin` Punkte unter dem Messwert); sinkt nie, neue Bereiche kommen dazu."""
    areas = dict(baseline.get('areas', {}))
    for name, value in values.items():
        if name == TOTAL:
            continue
        areas[name] = max(areas.get(name, 0.0), floor_tenth(max(value - margin, 0.0)))
    result = OrderedDict()
    result['tolerance'] = baseline.get('tolerance', 0.3)
    result[TOTAL] = max(baseline.get(TOTAL) or 0.0, floor_tenth(max(values[TOTAL] - margin, 0.0)))
    result['areas'] = OrderedDict(sorted(areas.items()))
    return result


def read_baseline(path):
    """Die Basisdatei; fehlt sie, gilt eine leere (alle Bereiche „neu“, kein Fehler) mit Hinweis auf --update."""
    if not os.path.exists(path):
        sys.stderr.write('Keine Basisdatei %s: mit --update anlegen\n' % path)
        return {'tolerance': 0.3, TOTAL: 0.0, 'areas': {}}
    with open(path, encoding='utf-8') as f:
        return json.load(f)


def main(argv):
    options = {'--summary': None, '--margin': '0'}
    do_update = '--update' in argv
    args = [a for a in argv[1:] if a != '--update']
    for name in options:
        if name in args:
            i = args.index(name)
            options[name] = args[i + 1]
            del args[i:i + 2]
    units_path, baseline_path = args[0], args[1]
    baseline = read_baseline(baseline_path)
    values = measured(read_areas(units_path))
    rows = evaluate(baseline, values)
    lines = summary_lines(rows, float(baseline.get('tolerance', 0.0)))
    bad = failed(rows)
    if do_update:
        with open(baseline_path, 'w', encoding='utf-8', newline='\n') as f:
            json.dump(updated(baseline, values, float(options['--margin'])), f, ensure_ascii=False, indent=2)
            f.write('\n')
        sys.stderr.write('Untergrenzen angehoben: %s\n' % baseline_path)
    if options['--summary']:
        with open(options['--summary'], 'w', encoding='utf-8', newline='\n') as f:
            f.write('\n'.join(lines) + '\n')
    for name, floor, value, status in bad:
        sys.stderr.write('Abdeckung %s: %s, Untergrenze %s, gemessen %s\n' % (
            TOTAL_CAPTION if name == TOTAL else name, status, number(floor), number(value)))
    if bad and not do_update:
        sys.stderr.write('%d Bereiche unter der Untergrenze (Tools/Linux/CoverageBaseline.json)\n' % len(bad))
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
