"""Tests für Tools/Check-GeneratedUntouched.ps1 an einem kleinen Git-Repository mit eigener generated-files.json."""
import json
import os
import shutil
import subprocess
import tempfile
import unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'Check-GeneratedUntouched.ps1')
TABLE = {'files': [{'path': 'docs/Regeln.md', 'script': 'Tools/Update-RuleCatalog.ps1'}],
         'mixed': [{'path': 'README.md', 'script': 'Tools/Update-RuleCatalog.ps1', 'numbersIn': ['check rules']}]}


@unittest.skipUnless(shutil.which('pwsh'), 'pwsh fehlt')
class GeneratedUntouchedTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = folder.name
        os.makedirs(os.path.join(self.root, 'Tools', 'CI'))
        shutil.copy(SCRIPT, os.path.join(self.root, 'Tools'))
        self.write('Tools/CI/generated-files.json', json.dumps(TABLE))
        self.write('docs/Regeln.md', 'alt\n')
        self.write('README.md', 'Atlas\n12 check rules\n')
        self.git('init', '-q')
        self.commit()

    def git(self, *args):
        subprocess.run(['git', '-C', self.root, '-c', 'user.name=Test', '-c', 'user.email=test@example.invalid', *args],
                       check=True, capture_output=True)

    def write(self, path, text):
        full = os.path.join(self.root, path)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, 'w', encoding='utf-8') as f:
            f.write(text)

    def commit(self):
        self.git('add', '-A')
        self.git('commit', '-q', '-m', 'Stand')

    def check(self, base):
        """(Exit-Code, Ausgabe) der Prüfung gegen base."""
        env = {name: value for name, value in os.environ.items() if name != 'ALLOW_GENERATED'}
        run = subprocess.run(['pwsh', '-NoProfile', os.path.join(self.root, 'Tools/Check-GeneratedUntouched.ps1'),
                              '-Base', base], env=env, capture_output=True, text=True, encoding='utf-8', check=False)
        return run.returncode, run.stdout + run.stderr

    def test_unknown_base_is_an_error(self):
        code, text = self.check('gibtsnicht')
        self.assertEqual(2, code, text)
        self.assertIn('gibtsnicht', text)
        self.assertNotIn('Erzeugte Dateien unverändert', text)

    def test_change_by_hand_passes(self):
        self.write('README.md', 'Atlas IDE Expert\n12 check rules\n')
        self.commit()
        self.assertEqual((0, 'Erzeugte Dateien unverändert.\n'), self.check('HEAD^1'))

    def test_generated_file_and_numbers_fail(self):
        self.write('docs/Regeln.md', 'neu\n')
        self.write('README.md', 'Atlas\n13 check rules\n')
        self.commit()
        code, text = self.check('HEAD^1')
        self.assertEqual(1, code, text)
        self.assertIn('docs/Regeln.md', text)
        self.assertIn('README.md (nur Regelzahlen)', text)


if __name__ == '__main__':
    unittest.main()
