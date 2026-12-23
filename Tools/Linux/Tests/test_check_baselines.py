"""Tests für Tools/Check-Baselines.ps1 an einem kleinen Git-Repository: die Baselines der Index-Regeln von Application
und Atlas.Common (atlas-baseline-ci.json) neben denen der Packages. Den Vergleich je Kopie und die Ausnahme für größere
Klassen prüft -SelfTest."""
import json
import os
import shutil
import subprocess
import tempfile
import unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'Check-Baselines.ps1')
APPLICATION = 'Application/atlas-baseline-ci.json'
COMMON = 'Packages/Atlas.Common/atlas-baseline-ci.json'
PACKAGE = 'Packages/Atlas.IDE.Search/atlas-baseline.json'


def entry(path='Source/A.pas', rule='unused-parameter', **more):
    return dict({'path': path, 'rule': rule, 'fingerprint': '1', 'count': 1, 'reason': 'Signatur des Vertrags'}, **more)


@unittest.skipUnless(shutil.which('pwsh'), 'pwsh fehlt')
class IndexBaselineTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = folder.name
        self.git('init', '-q')
        self.write('atlas.json', '{}')
        self.write('Packages/Atlas.IDE.Search/atlas.json', '{}')
        for folder in ('Application', 'Packages/Atlas.Common', 'Packages/Atlas.IDE.Search'):
            self.write(folder + '/Source/A.pas', 'unit A;')
        self.baseline(APPLICATION, entry())
        self.baseline(COMMON, entry())
        self.baseline(PACKAGE, entry())
        self.commit()

    def git(self, *args):
        subprocess.run(['git', '-C', self.root, '-c', 'user.name=Test', '-c', 'user.email=test@example.invalid', *args],
                       check=True, capture_output=True)

    def write(self, path, text):
        full = os.path.join(self.root, path)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, 'w', encoding='utf-8') as f:
            f.write(text)

    def baseline(self, path, *entries):
        self.write(path, json.dumps({'version': 1, 'findings': list(entries)}))

    def commit(self):
        self.git('add', '-A')
        self.git('commit', '-q', '-m', 'Stand')

    def check(self):
        """(Exit-Code, Ausgabe) der Prüfung des Arbeitsstands gegen den Commit."""
        self.git('add', '-A')
        run = subprocess.run(['pwsh', '-NoProfile', SCRIPT, '-Root', self.root, '-BaseRef', 'HEAD'],
                             capture_output=True, text=True, encoding='utf-8', check=False)
        return run.returncode, run.stdout + run.stderr

    def test_unchanged_and_shrinking_baselines_pass(self):
        code, text = self.check()
        self.assertEqual(0, code, text)
        self.assertIn('3 Baselines geprüft', text)
        self.baseline(APPLICATION)
        self.assertEqual(0, self.check()[0])

    def test_new_finding_in_the_baseline_fails(self):
        for path in (APPLICATION, COMMON):
            with self.subTest(path):
                self.baseline(path, entry(), entry(rule='linear-lookup-in-loop'))
                code, text = self.check()
                self.assertEqual(1, code, text)
                self.assertIn('Regel linear-lookup-in-loop wächst', text)
                self.baseline(path, entry())

    def test_entry_needs_a_reason(self):
        bare = entry()
        del bare['reason']
        for found in (bare, entry(reason=' ')):
            with self.subTest(found):
                self.baseline(APPLICATION, found)
                code, text = self.check()
                self.assertEqual(1, code, text)
                self.assertIn(APPLICATION + ': unused-parameter in Source/A.pas ohne reason', text)

    def test_package_baselines_need_no_reason(self):
        bare = entry()
        del bare['reason']
        self.baseline(PACKAGE, bare)
        self.assertEqual(0, self.check()[0])

    def test_entry_for_a_missing_file_fails(self):
        self.baseline(COMMON, entry(path='Source/GibtEsNicht.pas'))
        code, text = self.check()
        self.assertEqual(1, code, text)
        self.assertIn(COMMON + ': 1 Einträge für fehlende Datei Source/GibtEsNicht.pas', text)

    def test_finding_moves_with_its_unit(self):
        self.baseline(APPLICATION)
        self.baseline(COMMON, entry(), entry(fingerprint='2'))
        code, text = self.check()
        self.assertEqual(0, code, text)

    def test_removed_baseline_still_counts_in_the_base(self):
        os.remove(os.path.join(self.root, APPLICATION))
        self.baseline(COMMON, entry(), entry(fingerprint='2'))
        code, text = self.check()
        self.assertEqual(0, code, text)


if __name__ == '__main__':
    unittest.main()
