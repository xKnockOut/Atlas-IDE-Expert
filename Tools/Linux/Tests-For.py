#!/usr/bin/env python3
"""Testunits zu Units oder einem Abdeckungsbereich (#4053): welche Tests muss ich nach einer Änderung laufen lassen?

Aufruf: Tests-For.py <Unit|Bereich|Pfad> … [--direct] [--out <Liste>] [--repo <Ordner>]
        Tests-For.py --area-names <Bereich> … [--repo <Ordner>]

Nennt alle Einträge aus Tools/Linux/FpcTests.txt, die mindestens eine der genannten Units einbinden: direkt in
ihren uses oder über uses weiter (mit --direct nur direkt). Je Argument:
  Unit     Unit-Name ("Atlas.Common.Hotspots.Analysis"), Groß-/Kleinschreibung egal
  Bereich  Abdeckungsbereich wie in Coverage-Report.py und CoverageBaseline.json ("Atlas.IDE.Build",
           "Atlas.IDE.Tracker (Hosting)", "Application (Server)"): alle gezählten Units des Bereichs
  Pfad     Datei einer Unit, absolut oder relativ zum Repository

Der uses-Graph folgt Convert-ForFpc.py, also dem Linux-Bau von Test-Fpc.sh: Zweige {$IFDEF MSWINDOWS} zählen nicht,
an Units mit Windows-Bezug (Winapi, Vcl) endet der Weg. Einträge aus Tools/Linux/FpcTestsOffen.txt, die eine der
Units einbinden, stehen gesondert als Kommentar am Ende (bindet ein, läuft unter FPC nicht).

Die Ausgabe (stdout oder --out) hat das Format von FpcTests.txt und geht direkt an Test-Fpc.sh,
Measure-Coverage.sh --list und Mutate-Fpc.py. Die Zahl der Testunits steht auf stderr.
Exit-Code 0, 2 bei unbekannten Namen oder Aufruffehlern.

--area-names sucht keine Tests, sondern gibt die Bereiche in der Schreibung der Liste aus, je Zeile einen; Units, Pfade
und Bereiche, von denen unter Linux keine Unit läuft, lehnt es ab. Measure-Coverage.sh prüft so vor der Messung, was
Check-Coverage.py danach im Bericht sucht.

Dieselbe Abfrage ohne Bereich bietet der Server: get_affected_tests mit units und format fpclist,
AtlasServer --affected-tests --units <A,B> --format fpclist.
"""
import argparse
import importlib.util
import os
import sys

REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
LIST = os.path.join('Tools', 'Linux', 'FpcTests.txt')
OPEN_LIST = os.path.join('Tools', 'Linux', 'FpcTestsOffen.txt')
# Wie Convert-ForFpc.py mit --tests: Ordner ohne Units des Testbaus.
SKIP_DIRS = ('/.git/', '/Tools/', '/Editors/', '/docs/', '/Output/', '/Setup/Beispiele/', '/Setup/Profile/',
             '/Setup/Tipps/')


def _load(name, file_name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                                                     file_name))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


CONVERT = _load('convert_for_fpc', 'Convert-ForFpc.py')
COVERAGE = _load('coverage_report', 'Coverage-Report.py')


class UnknownTarget(Exception):
    pass


def read_list(path):
    """Einträge einer Liste im Format von FpcTests.txt: [(Name, Rest der Zeile)] ohne Kommentare."""
    if not os.path.isfile(path):
        return []
    entries = []
    with open(path, encoding='utf-8-sig') as f:
        for line in f:
            text = line.strip()
            if text and not text.startswith('#'):
                parts = text.split('\t')
                entries.append((parts[0].strip(), parts[1].strip() if len(parts) > 1 else ''))
    return entries


class Project:
    """Units des Repositorys mit ihren uses (Linux-Bau) und ihren Bereichen."""

    def __init__(self, repo):
        self.repo = os.path.abspath(repo)
        self.replaced = COVERAGE.replaced_files(self.repo)
        self.files = {}
        for d, dirs, names in os.walk(self.repo):
            dirs.sort()
            rel = d[len(self.repo):].replace('\\', '/') + '/'
            if rel.startswith(SKIP_DIRS) or 'Referenzprojekt' in rel:
                continue
            for f in sorted(names):
                if f.lower().endswith('.pas'):
                    self.files.setdefault(f[:-4].lower(), os.path.join(d, f))
        self._uses = {}

    def relpath(self, unit):
        return os.path.relpath(self.files[unit], self.repo).replace('\\', '/')

    def area_units(self):
        """{Bereich: {Unit}} der gezählten Units wie in Coverage-Report.py (ohne Tests)."""
        areas = {}
        for unit in self.files:
            rel = '/' + self.relpath(unit)
            if rel.startswith(COVERAGE.SKIP_ROOT_DIRS) or '/Tests/' in rel or '/Referenzprojekt/' in rel:
                continue
            areas.setdefault(COVERAGE.area_of(rel[1:]), set()).add(unit)
        return areas

    def runs_on_linux(self, unit):
        """Steht unit im Linux-Bau, und zwar sie selbst und nicht ihr Ersatz aus Tools/Linux/Compat?"""
        if unit + '.pas' in self.replaced:
            return False
        with open(self.files[unit], encoding='utf-8-sig', errors='replace') as f:
            return not CONVERT.windows_only(f.read())

    def area_names(self, args):
        """Bereiche args in der Schreibung der Liste; UnknownTarget für alles, was die Messung nie fände."""
        areas = {name.lower(): (name, units) for name, units in self.area_units().items()}
        result = []
        for arg in args:
            name, units = areas.get(arg.strip().lower(), ('', ()))
            if not name:
                raise UnknownTarget('Kein Bereich: %s. Bereiche: %s' % (arg, ', '.join(sorted(self.area_units()))))
            if not any(self.runs_on_linux(unit) for unit in units):
                raise UnknownTarget('Bereich %s: Unter Linux läuft keine seiner Units, es gibt nichts zu messen' % name)
            result.append(name)
        return result

    def targets(self, args):
        """Units zu Unit-Namen, Bereichen oder Pfaden; UnknownTarget mit den bekannten Bereichen."""
        areas = {name.lower(): units for name, units in self.area_units().items()}
        found = set()
        for arg in args:
            key = arg.strip().lower()
            path = arg if os.path.isabs(arg) else os.path.join(self.repo, arg)
            if key in self.files:
                found.add(key)
            elif key in areas:
                found |= areas[key]
            elif key.endswith('.pas') and os.path.isfile(path):
                found.add(os.path.basename(path)[:-4].lower())
            else:
                raise UnknownTarget('Weder Unit noch Bereich noch Datei: %s. Bereiche: %s' % (
                    arg, ', '.join(sorted(self.area_units()))))
        return found

    def uses(self, unit):
        """Units des Repositorys in den uses von unit; leer für Units mit Windows-Bezug (Ende des Wegs)."""
        if unit not in self._uses:
            with open(self.files[unit], encoding='utf-8-sig', errors='replace') as f:
                text = f.read()
            if CONVERT.windows_only(text):
                self._uses[unit] = []
            else:
                self._uses[unit] = [n.lower() for n in CONVERT.uses_of(text) if n.lower() in self.files]
        return self._uses[unit]

    def reaches(self, unit, targets, direct):
        """Bindet unit eine der targets ein (direkt bzw. über uses)?"""
        if unit not in self.files:
            return False
        if unit in targets:
            return True
        if direct:
            return any(u in targets for u in self.uses(unit))
        seen, stack = {unit}, [unit]
        while stack:
            for used in self.uses(stack.pop()):
                if used in targets:
                    return True
                if used not in seen:
                    seen.add(used)
                    stack.append(used)
        return False

    def tests_for(self, targets, direct=False):
        """(Testunits aus FpcTests.txt, [(Testunit, Grund)] aus FpcTestsOffen.txt), je nach Name sortiert."""
        tests = sorted({name for name, _ in read_list(os.path.join(self.repo, LIST))
                        if self.reaches(name.lower(), targets, direct)}, key=str.lower)
        open_tests = sorted({(name, reason) for name, reason in read_list(os.path.join(self.repo, OPEN_LIST))
                             if self.reaches(name.lower(), targets, direct)}, key=lambda e: e[0].lower())
        return tests, open_tests


def render(args, tests, open_tests):
    """Liste im Format von FpcTests.txt; FpcTestsOffen-Einträge als Kommentar am Ende."""
    lines = ['# Testunits, die %s einbinden (Tools/Linux/Tests-For.py)' % ', '.join(args)] + tests
    if open_tests:
        lines.append('# Bindet ein, läuft unter FPC nicht (Tools/Linux/FpcTestsOffen.txt):')
        lines += ['# %s\t%s' % entry for entry in open_tests]
    return '\n'.join(lines) + '\n'


def _arguments(argv):
    parser = argparse.ArgumentParser(description='Testunits zu Units oder einem Abdeckungsbereich (#4053).')
    parser.add_argument('names', nargs='+', metavar='Unit|Bereich|Pfad')
    parser.add_argument('--direct', action='store_true', help='nur Testunits, die eine der Units direkt einbinden')
    parser.add_argument('--area-names', action='store_true', help='Bereiche prüfen und in ihrer Schreibung ausgeben')
    parser.add_argument('--out', default='', help='Liste in diese Datei statt auf stdout')
    parser.add_argument('--repo', default=REPO)
    return parser.parse_args(argv)


def main(argv):
    args = _arguments(argv)
    project = Project(args.repo)
    try:
        if args.area_names:
            print('\n'.join(project.area_names(args.names)))
            return 0
        targets = project.targets(args.names)
    except UnknownTarget as e:
        print(e, file=sys.stderr)
        return 2
    tests, open_tests = project.tests_for(targets, args.direct)
    text = render(args.names, tests, open_tests)
    if args.out:
        with open(args.out, 'w', encoding='utf-8', newline='\n') as f:
            f.write(text)
    else:
        sys.stdout.write(text)
    print('%d Testunits, %d weitere nur in FpcTestsOffen.txt' % (len(tests), len(open_tests)), file=sys.stderr)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
