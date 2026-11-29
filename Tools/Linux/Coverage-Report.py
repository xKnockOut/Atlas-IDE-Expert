#!/usr/bin/env python3
"""Zeilenabdeckung des FPC-Testprogramms je Bereich und je Unit (#3140, Measure-Coverage.sh).

Aufruf: Coverage-Report.py <Repo> <objdump.txt> <callgrind.out> <Ausgabeordner> [--exit-code N]

Zeilen mit Code liefert `objdump -w --dwarf=decodedline` des ungestrippten Programms, ausgeführte Zeilen die
Kostenzeilen von Callgrind (`--compress-pos=no`, absolute Zeilennummern). Convert-ForFpc.py legt alle Quellen
flach in einen Ordner; über den Dateinamen (klein) werden sie den Originalen im Repo zugeordnet. Testcode
(Tests/) und RTL-Kopien (Tools/Linux/Compat/) zählen nicht.

Schreibt coverage-areas.md, coverage-units.tsv und summary.md (für die Job-Zusammenfassung).
"""
import os
import re
import sys
from collections import defaultdict

# Ordner an der Wurzel des Repos, die nicht zählen; Tests/ zählt auf jeder Ebene nicht (Testordner der Packages).
SKIP_ROOT_DIRS = ('/.git/', '/Output/', '/Tests/', '/Tools/', '/Referenzprojekt/')
SOURCE_EXT = ('.pas', '.inc', '.dpr', '.pp')


def executable_lines(text):
    """{Dateiname klein: {Zeilen}} aus objdump --dwarf=decodedline."""
    result = defaultdict(set)
    for line in text.splitlines():
        parts = line.split()
        if len(parts) >= 3 and parts[1].isdigit() and parts[2].startswith('0x') and parts[1] != '0':
            result[os.path.basename(parts[0]).lower()].add(int(parts[1]))
    return result


_NAME = re.compile(r'^\((\d+)\)(?: (.*))?$')


def executed_lines(text):
    """{Dateiname klein: {Zeilen mit Kosten > 0}} aus einer Callgrind-Ausgabe."""
    result = defaultdict(set)
    names = {}
    current = None
    after_calls = False
    for line in text.splitlines():
        if not line:
            continue
        if line[0].isdigit():
            parts = line.split()
            if after_calls or any(p.isdigit() and int(p) > 0 for p in parts[1:]):
                if current and parts[0] != '0':
                    result[current].add(int(parts[0]))
            after_calls = False
            continue
        after_calls = False
        key, _, value = line.partition('=')
        if key in ('fl', 'fi', 'fe'):
            m = _NAME.match(value)
            if m:
                if m.group(2) is not None:
                    names[m.group(1)] = m.group(2)
                value = names.get(m.group(1), '')
            current = os.path.basename(value).lower() or None
        elif key == 'calls':
            after_calls = True
    return result


def area_of(relpath):
    parts = relpath.replace('\\', '/').split('/')
    if parts[0] == 'Packages' and len(parts) > 2:
        if len(parts) > 4 and parts[2] == 'Source' and parts[3] in ('Core', 'UI', 'IDE'):
            return '%s (%s)' % (parts[1], parts[3])
        return parts[1]
    if parts[0] == 'Application':
        return 'Application (Server)'
    return 'Sonstige'


def index_sources(repo):
    """{Dateiname klein: Pfad relativ zum Repo} der gezählten Quellen; erste Fundstelle gewinnt."""
    found = {}
    for d, dirs, files in os.walk(repo):
        dirs.sort()
        rel = d[len(repo):].replace('\\', '/') + '/'
        if rel.startswith(SKIP_ROOT_DIRS) or '/Tests/' in rel or '/Referenzprojekt/' in rel:
            continue
        for f in sorted(files):
            if f.lower().endswith(SOURCE_EXT):
                found.setdefault(f.lower(), (rel + f).lstrip('/'))
    return found


def summarize(executable, executed, index):
    """[(Bereich, Unit, Datei, Zeilen, ausgeführt)] je Datei mit Zeilen, sortiert nach Bereich und Unit."""
    units = []
    for name, lines in executable.items():
        rel = index.get(name)
        if not rel or not lines:
            continue
        hit = len(lines & executed.get(name, set()))
        units.append((area_of(rel), os.path.splitext(os.path.basename(rel))[0], rel, len(lines), hit))
    units.sort()
    return units


def percent(hit, total):
    return '%.1f %%' % (100.0 * hit / total) if total else '–'


def area_table(units):
    areas = defaultdict(lambda: [0, 0])
    for area, _, _, total, hit in units:
        areas[area][0] += total
        areas[area][1] += hit
    rows = sorted(areas.items(), key=lambda a: (-a[1][1] / a[1][0], a[0]))
    out = ['| Bereich | Zeilen | ausgeführt | Abdeckung |', '|---|---:|---:|---:|']
    out += ['| %s | %d | %d | %s |' % (a, t, h, percent(h, t)) for a, (t, h) in rows]
    total = sum(t for t, _ in areas.values())
    hit = sum(h for _, h in areas.values())
    out.append('| **Gesamt (erreichte Units)** | %d | %d | **%s** |' % (total, hit, percent(hit, total)))
    return out


def main(argv):
    exit_code = None
    if '--exit-code' in argv:
        i = argv.index('--exit-code')
        exit_code = argv[i + 1]
        del argv[i:i + 2]
    repo, objdump, callgrind, outdir = argv[1:5]
    with open(objdump, encoding='utf-8', errors='replace') as f:
        executable = executable_lines(f.read())
    with open(callgrind, encoding='utf-8', errors='replace') as f:
        executed = executed_lines(f.read())
    units = summarize(executable, executed, index_sources(repo))
    os.makedirs(outdir, exist_ok=True)
    with open(os.path.join(outdir, 'coverage-units.tsv'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('Bereich\tUnit\tDatei\tZeilen\tausgeführt\tAbdeckung\n')
        for area, unit, rel, total, hit in units:
            f.write('%s\t%s\t%s\t%d\t%d\t%.1f\n' % (area, unit, rel, total, hit, 100.0 * hit / total))
    areas = area_table(units)
    with open(os.path.join(outdir, 'coverage-areas.md'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(areas) + '\n')
    gaps = sorted(units, key=lambda u: u[4] - u[3])[:20]
    summary = ['## Testabdeckung (FPC-Testprogramm unter Callgrind)', '',
               'Nur Units, die das FPC-Testprogramm einbindet; Untergrenze (#3140). %d Units.' % len(units)]
    if exit_code not in (None, '0'):
        summary.append('')
        summary.append('**Achtung:** Das Testprogramm endete unter Valgrind mit Exit-Code %s.' % exit_code)
    summary += ['', '### Je Bereich', ''] + areas
    summary += ['', '### Größte Lücken (nicht ausgeführte Zeilen)', '', '| Unit | Bereich | offen | Abdeckung |',
                '|---|---|---:|---:|']
    summary += ['| %s | %s | %d | %s |' % (u, a, t - h, percent(h, t)) for a, u, _, t, h in gaps]
    summary += ['', 'Je Unit: Artefakt `coverage`, Datei `coverage-units.tsv`.']
    with open(os.path.join(outdir, 'summary.md'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(summary) + '\n')
    sys.stderr.write('%d Units ausgewertet\n' % len(units))


if __name__ == '__main__':
    main(list(sys.argv))
