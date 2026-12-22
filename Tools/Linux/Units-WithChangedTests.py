#!/usr/bin/env python3
"""Units, die seit einem Stand einen Test gewonnen oder verloren haben können (#4258).

Aufruf: Units-WithChangedTests.py <Ref> [--repo <Ordner>]

Die Regel unit-without-test meldet an der Unit, die Ursache steht aber in den Testunits: Nennt keine mehr die Unit in
ihren uses, fehlt ihr ein Test; nennt sie wieder eine, ist eine Ausnahme in atlas.json überflüssig. Der Pull Request
ändert dabei oft nur die Testunit. Check-IndexRules.sh prüft diese Units deshalb zusätzlich zu den geänderten Dateien.

Als Test einer Unit zählen wie in der Regel: eine Unit unter Tests/ nennt sie in uses, oder es gibt <Unit>.Tests.
Verglichen werden alle geänderten Testunits zusammen, damit eine umbenannte oder geteilte Testunit nichts auslöst.
{$IFDEF} wertet das Skript nicht aus: Units aus allen Zweigen zählen.

Ausgabe: Pfade der Units relativ zum Repository, einer je Zeile, sortiert. Exit-Code 0, sonst Fehler von git.
"""
import argparse
import importlib.util
import os
import subprocess
import sys

FOLDER = os.path.dirname(os.path.abspath(__file__))
TESTS = 'Tests/'
SUFFIX = '.tests'


def _convert():
    spec = importlib.util.spec_from_file_location('convert_for_fpc', os.path.join(FOLDER, 'Convert-ForFpc.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


CONVERT = _convert()


class Repository:
    def __init__(self, root):
        self.root = root

    def git(self, *args):
        return subprocess.run(['git', '-C', self.root, '-c', 'core.quotepath=off', *args], check=True,
                              stdout=subprocess.PIPE).stdout.decode('utf-8-sig', errors='replace')

    def changed_tests(self, ref, kinds):
        """Testunits, die sich seit ref geändert haben; kinds wie --diff-filter von git."""
        return self.git('diff', '--name-only', '--no-renames', '--diff-filter=' + kinds, ref, 'HEAD', '--',
                        TESTS + '*.pas').splitlines()

    def tested(self, ref, paths):
        """Kleingeschriebene Namen der Units, die die Testunits paths im Stand ref testen."""
        names = set()
        for path in paths:
            names.update(name.lower() for name in CONVERT.all_uses_of(self.git('show', '%s:%s' % (ref, path))))
            unit = os.path.basename(path)[:-len('.pas')].lower()
            if unit.endswith(SUFFIX):
                names.add(unit[:-len(SUFFIX)])
        return names

    def units(self):
        """{kleingeschriebener Name: Pfad} der Units des Repositorys ohne Tests."""
        return {os.path.basename(path)[:-len('.pas')].lower(): path
                for path in self.git('ls-tree', '-r', '--name-only', 'HEAD', '--', 'Application', 'Packages').splitlines()
                if path.lower().endswith('.pas')}


def units_with_changed_tests(repository, ref):
    before = repository.tested(ref, repository.changed_tests(ref, 'DM'))
    after = repository.tested('HEAD', repository.changed_tests(ref, 'AM'))
    units = repository.units()
    return sorted(units[name] for name in before ^ after if name in units)


def main(argv):
    parser = argparse.ArgumentParser(description='Units, die durch geänderte Testunits einen Test gewinnen oder '
                                                 'verlieren (#4258).')
    parser.add_argument('ref')
    parser.add_argument('--repo', default=os.path.join(FOLDER, '..', '..'))
    args = parser.parse_args(argv)
    try:
        for path in units_with_changed_tests(Repository(args.repo), args.ref):
            print(path)
    except subprocess.CalledProcessError as e:
        return e.returncode
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
