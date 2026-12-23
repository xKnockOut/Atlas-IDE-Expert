#!/usr/bin/env python3
"""Prüft die gemessene Testabdeckung gegen die Untergrenze je Bereich (#3140, Measure-Coverage.sh).

Aufruf: Check-Coverage.py <coverage-units.tsv> <CoverageBaseline.json> [--summary <Datei.md>]
        [--update [--margin <Punkte>]] [--area <Bereich> ...]

coverage-units.tsv schreibt Coverage-Report.py (je Unit: Bereich, Zeilen, ausgeführte Zeilen). Die Basisdatei
nennt je Bereich die Untergrenze in Prozent und eine Toleranz in Prozentpunkten (Messrauschen durch zeitabhängige
Tests). Sinkt ein Bereich unter seine Untergrenze minus Toleranz oder fehlt er in der Messung (z. B. weil seine
Testunits aus FpcTests.txt gefallen sind), endet das Skript mit Exit-Code 1. Wie bei Check-Baselines gilt die
Untergrenze nur nach oben: --update hebt sie auf den gemessenen Stand an (abgerundet auf 0,1), nimmt neue Bereiche
auf und senkt nie. Eine Senkung gehört mit Begründung von Hand in die Basisdatei.

Mit --area (mehrfach, nur mit --update, #4054) hebt --update nur diese Bereiche an, etwa nach einer Teilmessung:
nie senken, Gesamtwert und alle anderen Einträge bleiben Byte für Byte, wie sie sind. Ein neuer Bereich wird
eingefügt (dann schreibt das Skript die Datei im Format von --update). Fehlt ein genannter Bereich in der Messung,
ändert es nichts und endet mit Exit-Code 2.

Mit --area ohne --update (#4052, Measure-Coverage.sh --area) prüft es nur die genannten Bereiche: Die Tabelle nennt
nur sie, die übrigen Bereiche und der Gesamtwert fehlen in einer Teilmessung zwangsläufig. Ein genannter Bereich, der
in der Messung fehlt, gilt als fehlend, auch ohne Untergrenze (Exit-Code 1). Groß-/Kleinschreibung ist egal.

Ohne --update ändert das Skript nichts. --summary schreibt die Tabelle als Markdown (für die Job-Zusammenfassung).
"""
import json
import math
import os
import re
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


def only_areas(rows, names):
    """Zeilen der Bereiche names (Teilmessung, #4052); ein genannter Bereich ohne Zeile fehlt in der Messung."""
    known = {r[0]: r for r in rows}
    return [known.get(name, (name, None, None, 'fehlt')) for name in names]


def spelled(names, *known):
    """names in der Schreibung, in der sie in den Mappings known stehen; unbekannte unverändert."""
    spellings = {name.lower(): name for names_of in known for name in names_of}
    return [spellings.get(name.lower(), name) for name in names]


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


def write_baseline(path, data):
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write('\n')


def raised_areas(baseline, values, names, margin=0.0):
    """{Bereich: neue Untergrenze} der Bereiche names, deren Untergrenze steigt (Messung minus margin)."""
    floors = baseline.get('areas', {})
    result = {}
    for name in names:
        new = floor_tenth(max(values[name] - margin, 0.0))
        if name not in floors or new > floors[name]:
            result[name] = new
    return result


def update_areas_text(text, baseline, raised):
    """Basisdatei-Text mit den angehobenen Bereichen; alles andere bleibt Byte für Byte. Neue Bereiche → None."""
    if any(name not in baseline.get('areas', {}) for name in raised):
        return None
    for name, value in raised.items():
        pattern = re.compile(r'(%s\s*:\s*)-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?' % re.escape(
            json.dumps(name, ensure_ascii=False)))
        text, count = pattern.subn(lambda m: m.group(1) + '%.1f' % value, text, count=1)
        if count != 1:
            return None
    return text


def update_areas(path, baseline, values, names, margin):
    """--update --area: hebt nur die Bereiche names an; 2, wenn einer in der Messung fehlt, sonst 0."""
    unknown = [n for n in names if n not in values or n == TOTAL]
    if unknown:
        sys.stderr.write('Nicht in der Messung: %s\n' % ', '.join(unknown))
        return 2
    raised = raised_areas(baseline, values, names, margin)
    if not raised:
        sys.stderr.write('Keine Untergrenze steigt: %s\n' % path)
        return 0
    text = None
    if os.path.exists(path):
        with open(path, encoding='utf-8', newline='') as f:
            text = update_areas_text(f.read(), baseline, raised)
    if text is None:
        data = OrderedDict(baseline)
        data['areas'] = OrderedDict(sorted(dict(baseline.get('areas', {}), **raised).items()))
        write_baseline(path, data)
    else:
        with open(path, 'w', encoding='utf-8', newline='') as f:
            f.write(text)
    sys.stderr.write('Untergrenzen angehoben (%s): %s\n' % (', '.join(sorted(raised)), path))
    return 0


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
    names = []
    while '--area' in args:
        i = args.index('--area')
        names.append(args[i + 1])
        del args[i:i + 2]
    for name in options:
        if name in args:
            i = args.index(name)
            options[name] = args[i + 1]
            del args[i:i + 2]
    units_path, baseline_path = args[0], args[1]
    baseline = read_baseline(baseline_path)
    values = measured(read_areas(units_path))
    names = spelled(names, baseline.get('areas', {}), values)
    rows = evaluate(baseline, values)
    if names and not do_update:
        rows = only_areas(rows, names)
    lines = summary_lines(rows, float(baseline.get('tolerance', 0.0)))
    bad = failed(rows)
    if names and do_update:
        code = update_areas(baseline_path, baseline, values, names, float(options['--margin']))
        if code:
            return code
    elif do_update:
        write_baseline(baseline_path, updated(baseline, values, float(options['--margin'])))
        sys.stderr.write('Untergrenzen angehoben: %s\n' % baseline_path)
    if options['--summary']:
        with open(options['--summary'], 'w', encoding='utf-8', newline='\n') as f:
            f.write('\n'.join(lines) + '\n')
    # Bei einer Teilmessung (--area) fehlen die übrigen Bereiche zwangsläufig; gemeldet werden nur die genannten.
    for name, floor, value, status in [r for r in bad if not names or r[0] in names]:
        sys.stderr.write('Abdeckung %s: %s, Untergrenze %s, gemessen %s\n' % (
            TOTAL_CAPTION if name == TOTAL else name, status, number(floor), number(value)))
    if bad and not do_update:
        sys.stderr.write('%d Bereiche unter der Untergrenze (Tools/Linux/CoverageBaseline.json)\n' % len(bad))
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
