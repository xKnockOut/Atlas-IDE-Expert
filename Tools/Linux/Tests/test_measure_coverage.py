"""Tests für Tools/Linux/Measure-Coverage.sh (#4052): Teilmessung mit --area und --list, Sperre, Zeitgrenze, Lauf
im Hintergrund. Ohne FPC und Valgrind: ein Beispiel-Repository mit den echten Skripten, Test-Fpc.sh als Attrappe und
Attrappen von objdump, strip und valgrind im PATH (Aufruf: python -m unittest discover Tools/Linux/Tests)."""
import fcntl
import os
import select
import shutil
import subprocess
import tempfile
import time
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
LINUX = os.path.dirname(HERE)
SCRIPTS = ('Measure-Coverage.sh', 'Tests-For.py', 'Convert-ForFpc.py', 'Coverage-Report.py', 'Check-Coverage.py')

# Zwei Bereiche mit Tests (Atlas.Foo, Atlas.Other) und einer ohne (Atlas.Lonely).
TREE = {
    'Packages/Atlas.Foo/Source/Atlas.Foo.Base.pas':
        'unit Atlas.Foo.Base;\ninterface\nprocedure Run;\nimplementation\nprocedure Run;\nbegin\nend;\nend.\n',
    'Packages/Atlas.Other/Source/Atlas.Other.X.pas': 'unit Atlas.Other.X;\ninterface\nimplementation\nend.\n',
    'Packages/Atlas.Lonely/Source/Atlas.Lonely.Y.pas': 'unit Atlas.Lonely.Y;\ninterface\nimplementation\nend.\n',
    'Tests/Foo/Atlas.Foo.Base.Tests.pas': 'unit Atlas.Foo.Base.Tests;\ninterface\nuses Atlas.Foo.Base;\nend.\n',
    'Tests/Other/Atlas.Other.Tests.pas': 'unit Atlas.Other.Tests;\ninterface\nuses Atlas.Other.X;\nend.\n',
    'Tools/Linux/FpcTests.txt': '# Kopf\nAtlas.Foo.Base.Tests\nAtlas.Other.Tests\n',
}

# Test-Fpc.sh: merkt sich Argumente und Liste und legt das Testprogramm an; mit FAKE_FPC_EXIT scheitert das Übersetzen.
TEST_FPC = '''#!/usr/bin/env bash
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
printf '%s\\n' "$@" > "$REPO/test-fpc-args.txt"
if [ -n "${1:-}" ]; then cp "$1" "$REPO/test-fpc-list.txt"; fi
[ -z "${FAKE_FPC_EXIT:-}" ] || exit "$FAKE_FPC_EXIT"
mOut="${ATLAS_FPC_OUT:-$REPO/Output/Linux64/FpcTests}"
mkdir -p "$mOut/Bin"
touch "$mOut/Bin/AtlasFpcTests"
'''

OBJDUMP = '''#!/usr/bin/env bash
cat <<'EOF'
Contents of the .debug_line section:

CU: ./Output/Linux64/FpcTests/Src/atlas.foo.base.pas:
File name                               Line number    Starting address    View    Stmt
atlas.foo.base.pas                                6            0x401000               x
atlas.foo.base.pas                                7            0x401008               x
atlas.foo.base.pas                                -            0x401020
EOF
'''

STRIP = '''#!/usr/bin/env bash
while [ $# -gt 0 ]; do
  if [ "$1" = -o ]; then touch "$2"; shift; fi
  shift
done
'''

# valgrind: schläft FAKE_VALGRIND_SLEEP Sekunden und schreibt eine Callgrind-Ausgabe, die Zeile 6 ausführt; mit
# FAKE_VALGRIND_EXIT endet es vorher ohne Ausgabe.
VALGRIND = '''#!/usr/bin/env bash
sleep "${FAKE_VALGRIND_SLEEP:-0}"
[ -z "${FAKE_VALGRIND_EXIT:-}" ] || exit "$FAKE_VALGRIND_EXIT"
for mArg in "$@"; do
  case "$mArg" in
    --callgrind-out-file=*) mOut="${mArg#--callgrind-out-file=}" ;;
  esac
done
printf 'version: 1\\npositions: instr line\\nevents: Ir\\nfn=0x401000\\n0x401000 0 5\\n' > "$mOut"
echo "Tests fertig"
'''


def write(path, text, executable=False):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(text)
    if executable:
        os.chmod(path, 0o755)


class MeasureCoverageTests(unittest.TestCase):
    def setUp(self):
        self._dir = tempfile.TemporaryDirectory()
        self.repo = os.path.join(self._dir.name, 'repo')
        for rel, text in TREE.items():
            write(os.path.join(self.repo, rel), text)
        for name in SCRIPTS:
            shutil.copy(os.path.join(LINUX, name), os.path.join(self.repo, 'Tools', 'Linux', name))
        write(os.path.join(self.repo, 'Tools', 'Linux', 'Test-Fpc.sh'), TEST_FPC, True)
        self.bin = os.path.join(self._dir.name, 'bin')
        for name, text in (('objdump', OBJDUMP), ('strip', STRIP), ('valgrind', VALGRIND)):
            write(os.path.join(self.bin, name), text, True)

    def tearDown(self):
        self._dir.cleanup()

    def path(self, *parts):
        return os.path.join(self.repo, *parts)

    def read(self, *parts):
        with open(self.path(*parts), encoding='utf-8') as f:
            return f.read()

    def run_script(self, *args, sleep=0, **variables):
        env = dict(os.environ, PATH=self.bin + os.pathsep + os.environ['PATH'], FAKE_VALGRIND_SLEEP=str(sleep),
                   **variables)
        return subprocess.run(['bash', self.path('Tools', 'Linux', 'Measure-Coverage.sh')] + list(args), env=env,
                              cwd=self.repo, capture_output=True, text=True, timeout=60)

    def test_area_measures_only_the_tests_of_the_area(self):
        result = self.run_script('--area', 'Atlas.Foo')
        self.assertEqual(0, result.returncode, result.stderr)
        listed = [l for l in self.read('test-fpc-list.txt').splitlines() if l and not l.startswith('#')]
        self.assertEqual(['Atlas.Foo.Base.Tests'], listed)
        # Teilmessungen landen im eigenen Ordner, der Bericht des Nachtlaufs bleibt.
        units = self.read('Output', 'Linux64', 'Coverage-Teil', 'coverage-units.tsv')
        self.assertIn('Atlas.Foo\tAtlas.Foo.Base\t', units)
        self.assertIn('| Atlas.Foo |', self.read('Output', 'Linux64', 'Coverage-Teil', 'baseline-check.md'))
        self.assertFalse(os.path.exists(self.path('Output', 'Linux64', 'Coverage')))

    def test_without_switch_the_whole_list_runs_as_before(self):
        result = self.run_script()
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual('', self.read('test-fpc-args.txt').strip())
        self.assertTrue(os.path.isfile(self.path('Output', 'Linux64', 'Coverage', 'coverage-units.tsv')))

    def test_list_is_passed_to_test_fpc(self):
        write(self.path('meine-liste.txt'), 'Atlas.Other.Tests\n')
        out = self.path('Ausgabe')
        result = self.run_script('--list', self.path('meine-liste.txt'), out)
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual('Atlas.Other.Tests\n', self.read('test-fpc-list.txt'))
        self.assertTrue(os.path.isfile(os.path.join(out, 'coverage-units.tsv')))

    def test_unknown_area_or_area_without_tests_stops_before_building(self):
        for area in ('Atlas.Gibtsnicht', 'Atlas.Lonely'):
            result = self.run_script('--area', area)
            self.assertEqual(2, result.returncode, area)
            self.assertFalse(os.path.exists(self.path('test-fpc-args.txt')), area)

    def test_area_is_taken_in_the_spelling_of_the_area_list(self):
        # get_test_coverage und Tests-For.py nehmen den Namen in jeder Schreibung an; die Prüfung der Untergrenze
        # meldete ihn nach der ganzen Messung als fehlend (Exit-Code 4).
        out = self.path('Ausgabe')
        result = self.run_script('--area', 'atlas.foo', out)
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertIn('| Atlas.Foo |', self.read('Ausgabe', 'baseline-check.md'))
        self.assertIn('Atlas.Foo', result.stderr)

    def test_unit_or_path_instead_of_an_area_stops_before_building(self):
        for name in ('Atlas.Foo.Base', 'Packages/Atlas.Foo/Source/Atlas.Foo.Base.pas'):
            with self.subTest(name):
                result = self.run_script('--area', name)
                self.assertEqual(2, result.returncode, result.stderr)
                self.assertIn(name, result.stderr)
                self.assertFalse(os.path.exists(self.path('test-fpc-args.txt')))

    def test_failed_run_leaves_no_report_of_an_earlier_one(self):
        # Sonst zeigte measure_test_coverage nach einem Abbruch die Zahlen des vorigen Laufs als Ergebnis.
        reports = ('coverage-lines.json', 'coverage-units.tsv', 'coverage-areas.md', 'summary.md', 'baseline-check.md')
        for name, code, options in (('Zeitgrenze', 6, {'sleep': 20}), ('Übersetzen', 3, {'FAKE_FPC_EXIT': '3'}),
                                    ('Valgrind', 3, {'FAKE_VALGRIND_EXIT': '1'})):
            with self.subTest(name):
                self.assertEqual(0, self.run_script('--area', 'Atlas.Foo').returncode)
                folder = self.path('Output', 'Linux64', 'Coverage-Teil')
                self.assertTrue(os.path.isfile(os.path.join(folder, reports[0])))
                result = self.run_script('--area', 'Atlas.Foo', '--timeout', '1s', **options)
                self.assertEqual(code, result.returncode, result.stderr)
                self.assertEqual([], [r for r in reports if os.path.exists(os.path.join(folder, r))])

    def test_unknown_area_keeps_the_last_report(self):
        self.assertEqual(0, self.run_script('--area', 'Atlas.Foo').returncode)
        self.assertEqual(2, self.run_script('--area', 'Atlas.Gibtsnicht').returncode)
        self.assertTrue(os.path.isfile(self.path('Output', 'Linux64', 'Coverage-Teil', 'coverage-lines.json')))

    def test_builds_beside_the_folder_of_test_fpc(self):
        # Test-Fpc.sh leert seinen Ordner beim Start: Ein Testlauf neben der Messung zerstörte sonst deren Bau und
        # umgekehrt.
        marker = self.path('Output', 'Linux64', 'FpcTests', 'Bin', 'AtlasFpcTests')
        write(marker, 'Bau eines Testlaufs')
        self.assertEqual(0, self.run_script('--area', 'Atlas.Foo').returncode)
        self.assertEqual('Bau eines Testlaufs', self.read('Output', 'Linux64', 'FpcTests', 'Bin', 'AtlasFpcTests'))
        self.assertFalse(os.path.exists(marker + '.stripped'))

    def test_area_and_list_together_are_an_error(self):
        write(self.path('liste.txt'), 'Atlas.Other.Tests\n')
        self.assertEqual(2, self.run_script('--area', 'Atlas.Foo', '--list', self.path('liste.txt')).returncode)
        self.assertEqual(2, self.run_script('--list', self.path('fehlt.txt')).returncode)
        self.assertEqual(2, self.run_script('--area', 'Atlas.Foo', '--timeout', 'bald').returncode)

    def test_second_run_is_refused_while_the_lock_is_held(self):
        lock = self.path('Output', 'Linux64', 'Measure-Coverage.lock')
        os.makedirs(os.path.dirname(lock), exist_ok=True)
        with open(lock, 'w') as f:
            fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
            result = self.run_script('--area', 'Atlas.Foo')
        self.assertEqual(5, result.returncode)
        self.assertIn('läuft bereits', result.stderr)
        self.assertFalse(os.path.exists(self.path('test-fpc-args.txt')))

    def test_timeout_stops_the_callgrind_run(self):
        started = time.monotonic()
        result = self.run_script('--area', 'Atlas.Foo', '--timeout', '1s', sleep=20)
        self.assertEqual(6, result.returncode, result.stderr)
        self.assertLess(time.monotonic() - started, 15)
        self.assertIn('Zeitgrenze', result.stderr)

    def test_background_returns_at_once_and_leaves_state_files(self):
        out = self.path('Hintergrund')
        write(os.path.join(out, 'coverage-lines.json'), '{}')
        result = self.run_script('--area', 'atlas.foo', '--background', out, sleep=2)
        self.assertEqual(0, result.returncode, result.stderr)
        pid = int(self.read('Hintergrund', 'measure.pid'))
        self.assertIn(str(pid), result.stdout)
        self.assertFalse(os.path.exists(os.path.join(out, 'measure.exit')))
        self.assertFalse(os.path.exists(os.path.join(out, 'coverage-lines.json')), 'Bericht eines früheren Laufs')
        self.assertIn('area=Atlas.Foo', self.read('Hintergrund', 'measure.info'))
        self.assertIn('tests=1', self.read('Hintergrund', 'measure.info'))
        deadline = time.monotonic() + 40
        while not os.path.exists(os.path.join(out, 'measure.exit')) and time.monotonic() < deadline:
            time.sleep(0.2)
        self.assertEqual('0', self.read('Hintergrund', 'measure.exit').strip())
        self.assertIn('Tests fertig', self.read('Hintergrund', 'measure.log'))
        self.assertTrue(os.path.isfile(os.path.join(out, 'coverage-lines.json')))

    def test_background_does_not_keep_inherited_pipes_open(self):
        # Der Server startet das Skript mit Pipes, die es erbt (FPC-TProcess schließt sie nicht): Hielte die Messung
        # sie offen, wartete der Aufrufer bis zu ihrem Ende statt sofort zurückzukehren.
        read_end, write_end = os.pipe()
        env = dict(os.environ, PATH=self.bin + os.pathsep + os.environ['PATH'], FAKE_VALGRIND_SLEEP='5')
        process = subprocess.Popen(['bash', self.path('Tools', 'Linux', 'Measure-Coverage.sh'), '--area', 'Atlas.Foo',
                                    '--background', self.path('Hintergrund')], env=env, cwd=self.repo,
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, pass_fds=(write_end,))
        os.close(write_end)
        try:
            self.assertEqual(0, process.wait(timeout=30))
            ready, _, _ = select.select([read_end], [], [], 3)
            self.assertEqual([read_end], ready, 'Pipe bleibt in der Messung offen')
            self.assertEqual(b'', os.read(read_end, 1))
            self.assertFalse(os.path.exists(self.path('Hintergrund', 'measure.exit')))
        finally:
            os.close(read_end)
            deadline = time.monotonic() + 40
            while not os.path.exists(self.path('Hintergrund', 'measure.exit')) and time.monotonic() < deadline:
                time.sleep(0.2)


if __name__ == '__main__':
    unittest.main()
