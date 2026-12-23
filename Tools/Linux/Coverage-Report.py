#!/usr/bin/env python3
"""Zeilenabdeckung des FPC-Testprogramms je Bereich und je Unit (#3140, Measure-Coverage.sh).

Aufruf: Coverage-Report.py <Repo> <objdump.txt> <callgrind.out> <Ausgabeordner> [--exit-code N]
        Coverage-Report.py --missing <Unit|Bereich> <Ausgabeordner> [--format text|json] [--source] [--repo <Repo>]

Zeilen mit Code liefert `objdump -w --dwarf=decodedline` des ungestrippten Programms, ausgeführte Zeilen die
Befehlsadressen von Callgrind
(`--dump-instr=yes --compress-pos=no`), über die DWARF-Zeilentabelle selbst zugeordnet. Convert-ForFpc.py legt alle Quellen
flach in einen Ordner; über den Dateinamen (klein) werden sie den Originalen im Repo zugeordnet. Testcode
(Tests/), RTL-Kopien und Ersatz für Windows-Units (Tools/Linux/Compat/) zählen nicht, auch nicht für die Unit gleichen
Namens im Repo.

Schreibt coverage-areas.md, coverage-units.tsv, coverage-lines.json und summary.md (Job-Zusammenfassung).

coverage-lines.json (#4054) hält je Unit die Zeilen mit Code und die ausgeführten Zeilen (ab 1, aufsteigend):
{"format": 1, "units": [{"unit", "area", "file", "lines": [..], "executed": [..]}]}. Damit beantworten
--missing und das MCP-Werkzeug get_test_coverage spätere Fragen, ohne objdump oder Callgrind neu zu lesen.

--missing nennt für eine Unit (Name oder Pfad) oder einen ganzen Bereich die nicht ausgeführten Zeilen, zu Spannen
zusammengefasst (120-128, 140), schwächste Unit zuerst; --source dazu die Quelltextzeilen aus dem Repo (Standard:
das Repo dieses Skripts), --format json als Daten. Exit-Code 1, wenn der Name nicht vorkommt, 2 ohne Zeilendaten.
"""
import bisect
import json
import os
import re
import sys
from collections import defaultdict

# Ordner an der Wurzel des Repos, die nicht zählen; Tests/ zählt auf jeder Ebene nicht (Testordner der Packages).
SKIP_ROOT_DIRS = ('/.git/', '/Output/', '/Tests/', '/Tools/', '/Referenzprojekt/')
SOURCE_EXT = ('.pas', '.inc', '.dpr', '.pp')


def dwarf_rows(text):
    """Sortierte Zeilentabelle [(Adresse, Dateiname klein oder None, Zeile)] aus objdump --dwarf=decodedline.

    Zeilen mit Nummer 0 und Sequenzenden ('-') werden zu Einträgen ohne Datei: Adressen dahinter gehören zu
    keiner Zeile. Dateinamen ohne Leerzeichen (split).
    """
    rows = []
    for line in text.splitlines():
        parts = line.split()
        if len(parts) < 3 or not parts[2].startswith('0x'):
            continue
        if parts[1].isdigit() and parts[1] != '0':
            rows.append((int(parts[2], 16), os.path.basename(parts[0]).lower(), int(parts[1])))
        elif parts[1] in ('0', '-'):
            rows.append((int(parts[2], 16), None, 0))
    # Bei gleicher Adresse gewinnt der letzte Eintrag; stabile Sortierung erhält die Reihenfolge der Tabelle.
    rows.sort(key=lambda r: r[0])
    return rows


def executable_lines(text):
    """{Dateiname klein: {Zeilen mit Code}}."""
    result = defaultdict(set)
    for _, name, line in dwarf_rows(text):
        if name:
            result[name].add(line)
    return result


def executed_addresses(text):
    """Befehlsadressen mit Kosten > 0 aus Callgrind (--dump-instr=yes --compress-pos=no).

    Valgrind liest die Zeileninformation von FPC nur lückenhaft (viele Funktionen unter fl=???); deshalb zählen
    die Adressen, und map_addresses ordnet sie über die DWARF-Tabelle selbst zu. Die Zeile nach calls= ist die
    Aufrufstelle und zählt auch ohne eigene Kosten.
    """
    result = set()
    after_calls = False
    for line in text.splitlines():
        if line.startswith('0x'):
            parts = line.split()
            if after_calls or any(p.isdigit() and int(p) > 0 for p in parts[2:]):
                result.add(int(parts[0], 16))
            after_calls = False
        else:
            after_calls = line.startswith('calls=')
    return result


def map_addresses(rows, addresses):
    """{Dateiname klein: {Zeilen}} der Adressen laut Zeilentabelle (letzter Eintrag mit Adresse <= a)."""
    starts = [r[0] for r in rows]
    result = defaultdict(set)
    for address in addresses:
        i = bisect.bisect_right(starts, address) - 1
        if i >= 0 and rows[i][1]:
            result[rows[i][1]].add(rows[i][2])
    return result


def area_of(relpath):
    parts = relpath.replace('\\', '/').split('/')
    if parts[0] == 'Packages' and len(parts) > 2:
        if len(parts) > 4 and parts[2] == 'Source' and parts[3] in ('Core', 'UI', 'IDE'):
            return '%s (%s)' % (parts[1], parts[3])
        # Rolle Hosting (Fenster, Formulare, VCL): Die IDE-Packages trennen sie vom übrigen Code (#3140 Ziel UI).
        if 'Hosting' in parts[3:-1]:
            return '%s (Hosting)' % parts[1]
        return parts[1]
    if parts[0] == 'Application':
        return 'Application (Server)'
    return 'Sonstige'


def replaced_files(repo):
    """{Dateiname klein} unter Tools/Linux/Compat: Im Linux-Bau steht dieser Ersatz, nicht die Unit des Repos."""
    return {f.lower() for _, _, files in os.walk(os.path.join(repo, 'Tools', 'Linux', 'Compat')) for f in files}


def index_sources(repo):
    """{Dateiname klein: Pfad relativ zum Repo} der gezählten Quellen; erste Fundstelle gewinnt."""
    replaced = replaced_files(repo)
    found = {}
    for d, dirs, files in os.walk(repo):
        dirs.sort()
        rel = d[len(repo):].replace('\\', '/') + '/'
        if rel.startswith(SKIP_ROOT_DIRS) or '/Tests/' in rel or '/Referenzprojekt/' in rel:
            continue
        for f in sorted(files):
            if f.lower().endswith(SOURCE_EXT) and f.lower() not in replaced:
                found.setdefault(f.lower(), (rel + f).lstrip('/'))
    return found


def code_lines(path):
    """Zeilen mit Code (nicht leer, nicht nur Kommentar) einer Quelldatei; grobe Zahl für Units ohne DWARF."""
    count = 0
    with open(path, encoding='utf-8-sig', errors='replace') as f:
        for line in f:
            text = line.strip()
            if text and not text.startswith(('//', '{', '(*')):
                count += 1
    return count


def static_totals(repo):
    """{Bereich: [Units, Codezeilen]} aller gezählten Quellen und {Datei relativ: Codezeilen}."""
    areas, files = defaultdict(lambda: [0, 0]), {}
    for d, dirs, names in os.walk(repo):
        dirs.sort()
        rel = d[len(repo):].replace('\\', '/') + '/'
        if rel.startswith(SKIP_ROOT_DIRS) or '/Tests/' in rel or '/Referenzprojekt/' in rel:
            continue
        for f in sorted(names):
            if f.lower().endswith('.pas'):
                path = (rel + f).lstrip('/')
                lines = code_lines(os.path.join(d, f))
                files[path] = lines
                areas[area_of(path)][0] += 1
                areas[area_of(path)][1] += lines
    return areas, files


def reach_table(units, areas, files):
    """Markdown-Zeilen: je Bereich Units und Codezeilen im Testprogramm, dazu eine Schätzung für den ganzen Code.

    Die Schätzung nimmt für Units ohne Test im Programm keine Abdeckung an (Untergrenze) und rechnet ihre
    Codezeilen mit dem Verhältnis von DWARF-Zeilen zu Codezeilen der erreichten Units auf DWARF-Zeilen um.
    """
    reached = defaultdict(lambda: [0, 0])
    for area, _, rel, _, _ in units:
        reached[area][0] += 1
        reached[area][1] += files.get(rel, 0)
    out = ['| Bereich | Units im Testprogramm | Codezeilen im Testprogramm |', '|---|---:|---:|']
    for area in sorted(areas, key=lambda a: (-(reached[a][1] / areas[a][1]) if areas[a][1] else 0, a)):
        total_units, total_lines = areas[area]
        out.append('| %s | %d von %d | %s |' % (area, reached[area][0], total_units, percent(reached[area][1], total_lines)))
    all_lines = sum(v[1] for v in areas.values())
    reached_lines = sum(v[1] for v in reached.values())
    dwarf = sum(t for _, _, _, t, _ in units)
    hit = sum(h for _, _, _, _, h in units)
    factor = dwarf / reached_lines if reached_lines else 0.0
    estimate = hit / (dwarf + factor * (all_lines - reached_lines)) if dwarf else 0.0
    out.append('| **Gesamt** | %d von %d | **%s** |' % (sum(v[0] for v in reached.values()),
                                                      sum(v[0] for v in areas.values()),
                                                      percent(reached_lines, all_lines)))
    return out, 100.0 * estimate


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


def line_data(executable, executed, index):
    """Inhalt von coverage-lines.json: je Unit mit Zeilen Bereich, Datei, Zeilen mit Code und ausgeführte Zeilen."""
    units = []
    for name, lines in executable.items():
        rel = index.get(name)
        if not rel or not lines:
            continue
        units.append({'unit': os.path.splitext(os.path.basename(rel))[0], 'area': area_of(rel), 'file': rel,
                      'lines': sorted(lines), 'executed': sorted(lines & executed.get(name, set()))})
    units.sort(key=lambda u: (u['area'], u['unit']))
    return {'format': 1, 'units': units}


def spans(lines):
    """Aufsteigende Zeilen als Spannen: [120, 121, 122, 140] → ['120-122', '140']."""
    result = []
    for line in sorted(lines):
        if result and result[-1][1] == line - 1:
            result[-1][1] = line
        else:
            result.append([line, line])
    return ['%d' % a if a == b else '%d-%d' % (a, b) for a, b in result]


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


def option(argv, name, default=None):
    """Wert der Option name (und entfernt beide aus argv); default ohne die Option."""
    if name not in argv:
        return default
    i = argv.index(name)
    value = argv[i + 1]
    del argv[i:i + 2]
    return value


def matching_units(data, name):
    """Units mit diesem Namen, dieser Datei oder in diesem Bereich (ohne Groß-/Kleinschreibung), schwächste zuerst."""
    key = name.replace('\\', '/').lower()
    found = [u for u in data['units'] if key in (u['unit'].lower(), u['area'].lower(), u['file'].lower())]
    return sorted(found, key=lambda u: (len(u['executed']) / len(u['lines']) if u['lines'] else 1.0, u['unit']))


def source_lines(repo, rel, lines):
    """[{'line', 'text'}] der Zeilen lines aus der Datei rel im Repo; leer, wenn sie fehlt."""
    path = os.path.join(repo, rel)
    if not os.path.isfile(path):
        return []
    with open(path, encoding='utf-8-sig', errors='replace') as f:
        text = f.read().splitlines()
    return [{'line': n, 'text': text[n - 1].rstrip()} for n in lines if 0 < n <= len(text)]


def missing_entry(unit, repo, with_source):
    missing = sorted(set(unit['lines']) - set(unit['executed']))
    entry = {'unit': unit['unit'], 'area': unit['area'], 'file': unit['file'], 'lines': len(unit['lines']),
             'executed': len(unit['executed']), 'missing': missing, 'spans': spans(missing)}
    if with_source:
        entry['source'] = source_lines(repo, unit['file'], missing)
    return entry


def missing_text(entries):
    out = []
    for e in entries:
        out.append('%s (%s, %s): %d von %d Zeilen (%s)' % (e['unit'], e['area'], e['file'], e['executed'], e['lines'],
                                                       percent(e['executed'], e['lines'])))
        out.append('  fehlend: %s' % (', '.join(e['spans']) or '–'))
        out += ['  %6d: %s' % (s['line'], s['text']) for s in e.get('source', [])]
    return '\n'.join(out)


def missing_main(argv):
    """--missing <Unit|Bereich> <Ausgabeordner> [--format text|json] [--source] [--repo <Repo>]."""
    with_source = '--source' in argv
    argv = [a for a in argv if a != '--source']
    fmt = option(argv, '--format', 'text')
    here = os.path.dirname(os.path.abspath(__file__))
    repo = option(argv, '--repo', os.path.normpath(os.path.join(here, '..', '..')))
    name = option(argv, '--missing')
    path = os.path.join(argv[1], 'coverage-lines.json')
    if not os.path.isfile(path):
        sys.stderr.write('Keine Zeilendaten %s: zuerst Tools/Linux/Measure-Coverage.sh [<Ausgabeordner>] laufen '
                         'lassen\n' % path)
        return 2
    with open(path, encoding='utf-8') as f:
        data = json.load(f)
    units = matching_units(data, name)
    if not units:
        sys.stderr.write('Keine Unit und kein Bereich "%s" in %s\n' % (name, path))
        return 1
    entries = [missing_entry(u, repo, with_source) for u in units]
    if fmt == 'json':
        print(json.dumps({'format': 1, 'units': entries}, ensure_ascii=False, indent=2))
    else:
        print(missing_text(entries))
    return 0


def main(argv):
    if '--missing' in argv:
        return missing_main(argv)
    exit_code = None
    if '--exit-code' in argv:
        i = argv.index('--exit-code')
        exit_code = argv[i + 1]
        del argv[i:i + 2]
    repo, objdump, callgrind, outdir = argv[1:5]
    with open(objdump, encoding='utf-8', errors='replace') as f:
        rows = dwarf_rows(f.read())
    executable = defaultdict(set)
    for _, name, line in rows:
        if name:
            executable[name].add(line)
    with open(callgrind, encoding='utf-8', errors='replace') as f:
        executed = map_addresses(rows, executed_addresses(f.read()))
    index = index_sources(repo)
    units = summarize(executable, executed, index)
    os.makedirs(outdir, exist_ok=True)
    with open(os.path.join(outdir, 'coverage-lines.json'), 'w', encoding='utf-8', newline='\n') as f:
        json.dump(line_data(executable, executed, index), f, ensure_ascii=False, separators=(',', ':'))
        f.write('\n')
    with open(os.path.join(outdir, 'coverage-units.tsv'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('Bereich\tUnit\tDatei\tZeilen\tausgeführt\tAbdeckung\n')
        for area, unit, rel, total, hit in units:
            f.write('%s\t%s\t%s\t%d\t%d\t%.1f\n' % (area, unit, rel, total, hit, 100.0 * hit / total))
    areas = area_table(units)
    static_areas, static_files = static_totals(repo)
    reach, estimate = reach_table(units, static_areas, static_files)
    with open(os.path.join(outdir, 'coverage-areas.md'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(areas) + '\n\n' + '\n'.join(reach) + '\n')
    gaps = sorted(units, key=lambda u: u[4] - u[3])[:20]
    summary = ['## Testabdeckung (FPC-Testprogramm unter Callgrind)', '',
               'Nur Units, die das FPC-Testprogramm einbindet; Untergrenze (#3140). %d Units.' % len(units)]
    if exit_code not in (None, '0'):
        summary.append('')
        summary.append('**Achtung:** Das Testprogramm endete unter Valgrind mit Exit-Code %s (1 = einzelne, meist '
                       'zeitabhängige Tests scheitern an der Verlangsamung; Einzelheiten in tests.log).' % exit_code)
    summary += ['', '### Je Bereich', ''] + areas
    summary += ['', '### Was das Testprogramm erreicht', ''] + reach
    summary += ['', 'Geschätzte Abdeckung des gesamten Codes (Untergrenze, Units ohne Test im Programm als nicht '
                'ausgeführt): **%.1f %%**.' % estimate]
    summary += ['', '### Größte Lücken (nicht ausgeführte Zeilen)', '', '| Unit | Bereich | offen | Abdeckung |',
                '|---|---|---:|---:|']
    summary += ['| %s | %s | %d | %s |' % (u, a, t - h, percent(h, t)) for a, u, _, t, h in gaps]
    summary += ['', 'Je Unit: Artefakt `coverage`, Dateien `coverage-units.tsv` und `coverage-lines.json` (Zeilen).']
    with open(os.path.join(outdir, 'summary.md'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(summary) + '\n')
    sys.stderr.write('%d Units ausgewertet\n' % len(units))
    return 0


if __name__ == '__main__':
    sys.exit(main(list(sys.argv)))
