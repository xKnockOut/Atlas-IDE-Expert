"""Tests für Tools/Linux/Mutate-Fpc.py (Aufruf: python -m unittest discover Tools/Linux/Tests)."""
import importlib.util
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest

_PATH = os.path.join(os.path.dirname(__file__), '..', 'Mutate-Fpc.py')
_SPEC = importlib.util.spec_from_file_location('mutate_fpc', _PATH)
mf = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(mf)

SOURCE = 'unit U;\r\n\r\nfunction F(A: Integer): Boolean;\r\nbegin\r\n  Result := A < 3;\r\nend;\r\n'


def mutant(mid=1, operator='boundary', line=5, start=None, original='<', replacement='<='):
    if start is None:
        start = SOURCE.index(original)
    return {'id': mid, 'operator': operator, 'routine': 'F', 'line': line, 'column': 15,
            'startOffset': start, 'endOffset': start + len(original), 'original': original,
            'replacement': replacement, 'description': 'x'}


class ParseMutantsTests(unittest.TestCase):
    def test_reads_the_mutants_of_the_server_json(self):
        text = json.dumps({'format': 1, 'file': 'U.pas', 'mutants': [mutant()]})
        found = mf.parse_mutants(text)
        self.assertEqual(1, len(found))
        self.assertEqual('<=', found[0]['replacement'])

    def test_without_mutants_the_list_is_empty(self):
        self.assertEqual([], mf.parse_mutants(json.dumps({'format': 1, 'file': 'U.pas'})))


class ApplyMutantTests(unittest.TestCase):
    def test_replaces_exactly_the_range(self):
        self.assertIn('Result := A <= 3;', mf.apply_mutant(SOURCE, mutant()))

    def test_removal_leaves_the_rest(self):
        result = mf.apply_mutant(SOURCE, mutant(original='A < 3', replacement=''))
        self.assertIn('Result := ;', result)
        self.assertTrue(result.startswith('unit U;\r\n'))

    def test_offsets_count_utf16_code_units(self):
        # Delphi zählt UTF-16-Einheiten: ein Zeichen außerhalb der BMP belegt zwei.
        text = "// \U0001F600\r\nX := A < 3;"
        start = len("// \U0001F600\r\nX := A ") + 1
        result = mf.apply_mutant(text, mutant(start=start))
        self.assertEqual("// \U0001F600\r\nX := A <= 3;", result)

    def test_wrong_original_raises(self):
        with self.assertRaises(mf.MutantMismatch):
            mf.apply_mutant(SOURCE, mutant(start=0))


class SourceFileTests(unittest.TestCase):
    def test_keeps_bom_and_line_ends(self):
        with tempfile.TemporaryDirectory() as directory:
            path = os.path.join(directory, 'U.pas')
            with open(path, 'wb') as f:
                f.write(b'\xef\xbb\xbf' + SOURCE.encode('utf-8'))
            source = mf.SourceFile(path)
            source.write(mf.apply_mutant(source.text, mutant()))
            with open(path, 'rb') as f:
                data = f.read()
            self.assertTrue(data.startswith(b'\xef\xbb\xbf'))
            self.assertIn(b'A <= 3;\r\n', data)
            source.restore()
            with open(path, 'rb') as f:
                self.assertEqual(b'\xef\xbb\xbf' + SOURCE.encode('utf-8'), f.read())


    def test_restore_replaces_the_file_in_one_step(self):
        # Ein Abbruch mitten im Schreiben ließe sonst eine gekürzte Datei zurück; Rechte und Verweise bleiben.
        with tempfile.TemporaryDirectory() as directory:
            path = os.path.join(directory, 'U.pas')
            link = os.path.join(directory, 'Link.pas')
            with open(path, 'wb') as f:
                f.write(SOURCE.encode('utf-8'))
            os.chmod(path, 0o640)
            os.symlink(path, link)
            source = mf.SourceFile(link)
            source.write('unit Mutant;')
            before = os.stat(path).st_ino
            source.restore()
            self.assertNotEqual(before, os.stat(path).st_ino)
            self.assertEqual(0o640, os.stat(path).st_mode & 0o777)
            self.assertTrue(os.path.islink(link))
            self.assertEqual(['Link.pas', 'U.pas'], sorted(os.listdir(directory)))
            with open(path, 'rb') as f:
                self.assertEqual(SOURCE.encode('utf-8'), f.read())


class ProcessTests(unittest.TestCase):
    """Das Skript als Prozess in einem Beispiel-Repository: Server und Test-Fpc.sh als Attrappen."""

    # Der erste Aufruf ist der grüne Lauf; danach läuft der Test des Mutanten, bis er abgebrochen wird.
    TEST_FPC = ('#!/usr/bin/env bash\nmDir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"\n'
                'if [ ! -f "$mDir/gruen" ]; then touch "$mDir/gruen"; exit 0; fi\n'
                'touch "$mDir/laeuft"\nexec sleep 60\n')

    def setUp(self):
        self._dir = tempfile.TemporaryDirectory()
        self.tools = os.path.join(self._dir.name, 'Tools', 'Linux')
        os.makedirs(self.tools)
        self.script = shutil.copy(_PATH, self.tools)
        self.unit = os.path.join(self._dir.name, 'U.pas')
        with open(self.unit, 'wb') as f:
            f.write(SOURCE.encode('utf-8'))
        self.executable('Test-Fpc.sh', self.TEST_FPC)
        self.server = self.executable('server.sh', "#!/usr/bin/env bash\ncat <<'EOF'\n%s\nEOF\n" % json.dumps(
            {'format': 1, 'mutants': [mutant()]}))

    def tearDown(self):
        self._dir.cleanup()

    def executable(self, name, text):
        path = os.path.join(self.tools, name)
        with open(path, 'w', encoding='utf-8', newline='\n') as f:
            f.write(text)
        os.chmod(path, 0o755)
        return path

    def source(self):
        with open(self.unit, 'rb') as f:
            return f.read()

    def start(self, *args, server=None):
        return subprocess.Popen([sys.executable, '-I', self.script, self.unit, 'U.Tests', '--server',
                                 server or self.server] + list(args), stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                text=True)

    def test_every_stop_signal_restores_the_source(self):
        # SIGHUP kommt, wenn das Terminal schließt oder die SSH-Verbindung abreißt.
        for number in (signal.SIGHUP, signal.SIGTERM, signal.SIGINT):
            with self.subTest(number.name):
                for name in ('gruen', 'laeuft'):
                    if os.path.exists(os.path.join(self.tools, name)):
                        os.remove(os.path.join(self.tools, name))
                process = self.start()
                deadline = time.monotonic() + 30
                while not os.path.exists(os.path.join(self.tools, 'laeuft')) and time.monotonic() < deadline:
                    time.sleep(0.05)
                self.assertIn(b'A <= 3', self.source())
                process.send_signal(number)
                # Ein zweites Signal, etwa weil jemand Strg+C mehrfach drückt, darf das Wiederherstellen nicht stören.
                process.send_signal(number)
                _, errors = process.communicate(timeout=30)
                self.assertEqual(SOURCE.encode('utf-8'), self.source(), errors)
                self.assertEqual(0, process.returncode, errors)
                self.assertIn('Abgebrochen', errors)

    def test_an_ignored_hangup_stays_ignored(self):
        # Mit nohup gestartet, soll das geschlossene Terminal den Lauf gerade nicht abbrechen.
        before = signal.signal(signal.SIGHUP, signal.SIG_IGN)
        terminate, interrupt = signal.getsignal(signal.SIGTERM), signal.getsignal(signal.SIGINT)
        try:
            mf.stop_on_signals()
            self.assertEqual(signal.SIG_IGN, signal.getsignal(signal.SIGHUP))
            self.assertNotEqual(terminate, signal.getsignal(signal.SIGTERM))
        finally:
            signal.signal(signal.SIGHUP, before)
            signal.signal(signal.SIGTERM, terminate)
            signal.signal(signal.SIGINT, interrupt)

    def test_an_error_of_the_server_is_shown_and_ends_with_2(self):
        failing = self.executable('kaputt.sh', '#!/usr/bin/env bash\necho "Target U.pas not found" >&2\nexit 3\n')
        for server, expected in ((failing, 'Target U.pas not found'),
                                 (os.path.join(self.tools, 'fehlt'), 'fehlt')):
            with self.subTest(server):
                process = self.start('--list', server=server)
                _, errors = process.communicate(timeout=30)
                self.assertEqual(2, process.returncode, errors)
                self.assertIn(expected, errors)
                self.assertNotIn('Traceback', errors)


class ClassifyTests(unittest.TestCase):
    def test_green_tests_mean_the_mutant_survived(self):
        self.assertEqual(mf.SURVIVED, mf.classify(0, False))

    def test_red_tests_kill_the_mutant(self):
        self.assertEqual(mf.KILLED, mf.classify(1, False))

    def test_build_errors_are_not_compilable(self):
        self.assertEqual(mf.NOT_COMPILABLE, mf.classify(2, False))
        self.assertEqual(mf.NOT_COMPILABLE, mf.classify(3, False))

    def test_a_crash_kills_the_mutant(self):
        self.assertEqual(mf.KILLED, mf.classify(-11, False))

    def test_a_timeout_kills_the_mutant(self):
        self.assertEqual(mf.TIMEOUT, mf.classify(None, True))


class TimeoutTests(unittest.TestCase):
    def test_is_a_multiple_of_the_green_run(self):
        self.assertEqual(60, mf.mutant_timeout(0, 6.0))

    def test_has_a_floor_for_fast_runs(self):
        self.assertEqual(30, mf.mutant_timeout(0, 1.0))

    def test_an_explicit_value_wins(self):
        self.assertEqual(500, mf.mutant_timeout(500, 6.0))


class FailedTestsTests(unittest.TestCase):
    def test_names_the_failed_test_methods(self):
        out = ('  FAIL Atlas.Text.Chars.Tests.TCharsTests.IsDigit: ETestFailure: IsTrue\n'
               'passed 3 failed 1\n')
        self.assertEqual(['TCharsTests.IsDigit'], mf.failed_tests(out))

    def test_names_of_test_cases_may_contain_spaces_and_dots(self):
        out = ('FAIL A.Tests.TFoo.Reads[ohne BOM]: ETestFailure: AreEqual erwartet 1: 2\n'
               'FAIL A.Tests.TFoo.Rounds[1.5 %]: ETestFailure: IsTrue\n')
        self.assertEqual(['TFoo.Reads[ohne BOM]', 'TFoo.Rounds[1.5 %]'], mf.failed_tests(out))


class TestListTests(unittest.TestCase):
    def test_names_become_a_list_file(self):
        with tempfile.TemporaryDirectory() as directory:
            path = mf.test_list('A.Tests, B.Tests', directory)
            with open(path, encoding='utf-8') as f:
                self.assertEqual(['A.Tests', 'B.Tests'], f.read().split())

    def test_an_existing_file_is_used_as_is(self):
        with tempfile.TemporaryDirectory() as directory:
            path = os.path.join(directory, 'list.txt')
            with open(path, 'w', encoding='utf-8') as f:
                f.write('A.Tests\n')
            self.assertEqual(path, mf.test_list(path, directory))

    def test_without_list_the_tests_that_use_the_unit_directly(self):
        asked = []

        def finder(unit):
            asked.append(unit)
            return ['U.Tests']
        with tempfile.TemporaryDirectory() as directory:
            path = mf.test_list('', directory, '/x/U.pas', finder)
            with open(path, encoding='utf-8') as f:
                self.assertEqual(['U.Tests'], f.read().split())
        self.assertEqual(['/x/U.pas'], asked)

    def test_without_list_and_without_tests_is_an_error(self):
        with tempfile.TemporaryDirectory() as directory:
            with self.assertRaises(mf.NoTests):
                mf.test_list('', directory, '/x/U.pas', lambda unit: [])


class RunTests(unittest.TestCase):
    def run_with(self, exit_codes, mutants):
        calls = []

        def runner(list_path):
            with open(source_path, 'rb') as f:
                calls.append(f.read())
            code = exit_codes[len(calls) - 1]
            return code, False, 'FAIL X.Tests.TFoo.Bar: boom\n' if code == 1 else ''

        with tempfile.TemporaryDirectory() as directory:
            source_path = os.path.join(directory, 'U.pas')
            with open(source_path, 'wb') as f:
                f.write(SOURCE.encode('utf-8'))
            results = mf.run_mutants(mf.SourceFile(source_path), mutants, 'list', runner)
            with open(source_path, 'rb') as f:
                restored = f.read()
        return results, calls, restored

    def test_each_mutant_is_built_from_the_mutated_source_and_restored(self):
        results, calls, restored = self.run_with([1, 0], [mutant(1), mutant(2, replacement='>')])
        self.assertIn(b'A <= 3', calls[0])
        self.assertIn(b'A > 3', calls[1])
        self.assertEqual(SOURCE.encode('utf-8'), restored)
        self.assertEqual([mf.KILLED, mf.SURVIVED], [r['result'] for r in results])
        self.assertEqual(['TFoo.Bar'], results[0]['failed'])

    def test_an_interrupt_keeps_the_results_so_far_and_restores_the_source(self):
        def runner(list_path):
            raise KeyboardInterrupt

        with tempfile.TemporaryDirectory() as directory:
            source_path = os.path.join(directory, 'U.pas')
            with open(source_path, 'wb') as f:
                f.write(SOURCE.encode('utf-8'))
            results = mf.run_mutants(mf.SourceFile(source_path), [mutant(1), mutant(2)], 'list', runner)
            with open(source_path, 'rb') as f:
                self.assertEqual(SOURCE.encode('utf-8'), f.read())
        self.assertEqual([], results)

    def test_a_mismatching_mutant_is_skipped_without_a_build(self):
        results, calls, _ = self.run_with([], [mutant(start=0)])
        self.assertEqual([], calls)
        self.assertEqual(mf.SKIPPED, results[0]['result'])


class ReportTests(unittest.TestCase):
    def test_markdown_counts_and_lists_survivors(self):
        results = [dict(mutant(1), result=mf.KILLED, failed=['T.A'], seconds=2.0),
                   dict(mutant(2, replacement='>'), result=mf.SURVIVED, failed=[], seconds=3.0)]
        text = mf.markdown('U.pas', results, 5.0)
        self.assertIn('| U.pas | 2 | 1 | 1 | 0 |', text)
        self.assertIn('| 2 | 5 | boundary | F | `<` → `>` | überlebt |', text)

    def test_markdown_escapes_pipes_and_line_breaks(self):
        results = [dict(mutant(1, start=0, original='a or b', replacement='a |\r\n b'), result=mf.KILLED, failed=[],
                        seconds=1.0)]
        self.assertIn('`a \\| b`', mf.markdown('U.pas', results, 1.0))


if __name__ == '__main__':
    unittest.main()
