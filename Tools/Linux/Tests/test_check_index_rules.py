"""Tests von Tools/Linux/Check-IndexRules.sh mit einem falschen AtlasServer in einem eigenen Git-Repository."""
import json
import os
import shutil
import subprocess
import tempfile
import unittest

TOOLS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
# Packages, in denen nur unit-without-test läuft (#4322).
ONLY_TESTS = ('Packages/Atlas.Plugin', 'Packages/Atlas.Text', 'Packages/Atlas.Windows', 'Packages/Atlas.WinBase')
SCRIPTS = ('Check-IndexRules.sh', 'Units-WithChangedTests.py', 'Convert-ForFpc.py')

# Falscher Server: legt den Aufruf ab und meldet die vorbereiteten Treffer des Ziels; --units wählt wie beim echten
# Server über den Pfad relativ zum Ziel aus, welche Dateien geprüft werden.
SERVER = '''#!/usr/bin/env python3
import json, os, sys
folder = os.environ['FAKE_DIR']
args = sys.argv[1:]
with open(os.path.join(folder, 'calls.txt'), 'a', encoding='utf-8') as f:
    f.write(json.dumps(args) + chr(10))
value = lambda name: args[args.index(name) + 1] if name in args else None
source = os.path.join(folder, value('--check').replace('/', '_') + '.json')
if not os.path.exists(source):
    sys.exit('Zugriff verletzt')
files = json.load(open(source, encoding='utf-8'))
if value('--units'):
    files = {path: found for path, found in files.items() if path in value('--units').split(',')}
report = {'files': [{'path': path, 'findings': [{'rule': rule, 'message': 'Text', 'range': {'start': {'line': 4}}}
                                                for rule in found]} for path, found in files.items()],
          'summary': {'files': len(files)}}
json.dump(report, open(value('--output'), 'w', encoding='utf-8'))
'''


class CheckIndexRulesTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.root = os.path.join(self.folder.name, 'repo')
        os.makedirs(os.path.join(self.root, 'Tools', 'Linux'))
        for script in SCRIPTS:
            shutil.copy(os.path.join(TOOLS, script), os.path.join(self.root, 'Tools', 'Linux'))
        self.server = os.path.join(self.folder.name, 'AtlasServer')
        with open(self.server, 'w', encoding='utf-8') as f:
            f.write(SERVER)
        os.chmod(self.server, 0o755)
        self.git('init', '-q')
        for path in ('Application/Source/A.pas', 'Application/Source/B.pas', 'Packages/Atlas.Common/Source/C.pas',
                     'atlas.json', 'Application/atlas-baseline-ci.json', 'README.md'):
            self.write(path, 'alt')
        self.commit()
        self.findings('Application', {'Source/A.pas': [], 'Source/B.pas': []})
        self.findings('Packages/Atlas.Common', {'Source/C.pas': []})
        for target in ONLY_TESTS:
            self.findings(target, {})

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

    def change(self, *paths):
        for path in paths:
            self.write(path, 'neu')
        self.commit()

    def findings(self, target, files):
        with open(os.path.join(self.folder.name, target.replace('/', '_') + '.json'), 'w', encoding='utf-8') as f:
            json.dump(files, f)

    def run_script(self, *args):
        env = dict(os.environ, FAKE_DIR=self.folder.name)
        return subprocess.run(['bash', os.path.join(self.root, 'Tools/Linux/Check-IndexRules.sh'), self.server, *args],
                              env=env, capture_output=True, text=True, encoding='utf-8')

    def calls(self):
        path = os.path.join(self.folder.name, 'calls.txt')
        if not os.path.exists(path):
            return {}
        with open(path, encoding='utf-8') as f:
            calls = [json.loads(line) for line in f]
        return {call[call.index('--check') + 1]: call for call in calls}

    def units(self, target):
        call = self.calls()[target]
        return call[call.index('--units') + 1].split(',') if '--units' in call else None

    def test_full_run_checks_every_file_of_all_targets(self):
        self.findings('Packages/Atlas.Common', {'Source/C.pas': ['unused-local']})
        result = self.run_script('--index-cache', '/tmp/cache')
        self.assertEqual(1, result.returncode, result.stderr)
        self.assertIn('::error file=Packages/Atlas.Common/Source/C.pas,line=5::unused-local: Text', result.stdout)
        self.assertEqual({'Application', 'Packages/Atlas.Common', *ONLY_TESTS}, set(self.calls()))
        for target, call in self.calls().items():
            self.assertIsNone(self.units(target))
            self.assertEqual('/tmp/cache', call[call.index('--index-cache') + 1])
            if target in ONLY_TESTS:
                self.assertNotIn('--baseline', call)
                self.assertEqual('unit-without-test', call[call.index('--rules') + 1])
            else:
                self.assertEqual(target + '/atlas-baseline-ci.json', call[call.index('--baseline') + 1])
                self.assertNotIn('--rules', call)

    def test_new_plugin_unit_without_test_fails_the_pull_request(self):
        # #4322: Diese Packages nennt atlas.json als Quellen der Regel, kein Pull Request prüfte sie.
        self.change('Packages/Atlas.Plugin/Source/D.pas')
        self.findings('Packages/Atlas.Plugin', {'Source/D.pas': ['unit-without-test'], 'Source/E.pas': []})
        result = self.run_script('--seit', 'HEAD^1')
        self.assertEqual(1, result.returncode, result.stderr)
        self.assertEqual({'Packages/Atlas.Plugin'}, set(self.calls()))
        self.assertEqual(['Source/D.pas'], self.units('Packages/Atlas.Plugin'))
        self.assertIn('::error file=Packages/Atlas.Plugin/Source/D.pas,line=5::unit-without-test: Text', result.stdout)

    def test_pull_request_checks_only_changed_files(self):
        self.change('Application/Source/A.pas', 'README.md')
        self.findings('Application', {'Source/A.pas': ['unused-local'], 'Source/B.pas': ['with-statement']})
        result = self.run_script('--seit', 'HEAD^1')
        self.assertEqual(1, result.returncode, result.stderr)
        self.assertEqual(['Source/A.pas'], self.units('Application'))
        self.assertIn('::error file=Application/Source/A.pas,line=5::unused-local: Text', result.stdout)
        self.assertNotIn('with-statement', result.stdout)

    def test_target_without_change_is_not_checked(self):
        self.change('Application/Source/A.pas')
        result = self.run_script('--seit', 'HEAD^1')
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual({'Application'}, set(self.calls()))
        self.assertIn('Packages/Atlas.Common: keine geänderten Dateien', result.stdout)

    def test_deleted_file_is_not_asked_for(self):
        os.remove(os.path.join(self.root, 'Application/Source/B.pas'))
        self.commit()
        result = self.run_script('--seit', 'HEAD^1')
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual({}, self.calls())

    def test_unit_that_lost_its_test_is_checked_too(self):
        # #4258: PR 4233 änderte nur die Testunit; der Treffer steht an der Unit und fiel erst nach dem Merge auf.
        self.write('Tests/X.Tests.pas', 'unit X.Tests; interface uses A, B; implementation end.')
        self.commit()
        self.write('Tests/X.Tests.pas', 'unit X.Tests; interface uses A; implementation end.')
        self.commit()
        self.findings('Application', {'Source/A.pas': ['unit-without-test'], 'Source/B.pas': ['unit-without-test']})
        result = self.run_script('--seit', 'HEAD^1')
        self.assertEqual(1, result.returncode, result.stderr)
        self.assertEqual(['Source/B.pas'], self.units('Application'))
        self.assertIn('::error file=Application/Source/B.pas,line=5::unit-without-test: Text', result.stdout)
        self.assertNotIn('Packages/Atlas.Common', self.calls())

    def test_other_findings_there_are_named_but_do_not_count(self):
        self.write('Tests/X.Tests.pas', 'unit X.Tests; interface uses B; implementation end.')
        self.write('Application/Source/A.pas', 'neu')
        self.commit()
        self.findings('Application', {'Source/A.pas': [], 'Source/B.pas': ['with-statement']})
        result = self.run_script('--seit', 'HEAD^1')
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual(['Source/A.pas', 'Source/B.pas'], self.units('Application'))
        self.assertNotIn('::error', result.stdout)
        self.assertIn('Application: 1 Treffer in Dateien, die der Pull Request nicht ändert, nicht gewertet: '
                      'with-statement in Source/B.pas, Zeile 5', result.stdout)

    def test_every_finding_counts_in_a_changed_unit_with_changed_tests(self):
        self.write('Tests/X.Tests.pas', 'unit X.Tests; interface uses B; implementation end.')
        self.write('Application/Source/B.pas', 'neu')
        self.commit()
        self.findings('Application', {'Source/A.pas': [], 'Source/B.pas': ['with-statement']})
        result = self.run_script('--seit', 'HEAD^1')
        self.assertEqual(1, result.returncode, result.stderr)
        self.assertEqual(['Source/B.pas'], self.units('Application'))
        self.assertNotIn('nicht gewertet', result.stdout)

    def test_changed_settings_or_baseline_check_everything(self):
        for path in ('atlas.json', 'Application/atlas-baseline-ci.json', 'Packages/Atlas.Common/atlas-baseline-ci.json'):
            with self.subTest(path):
                self.change(path)
                self.findings('Application', {'Source/A.pas': [], 'Source/B.pas': ['with-statement']})
                result = self.run_script('--seit', 'HEAD^1')
                self.assertEqual(1, result.returncode, result.stderr)
                self.assertIsNone(self.units('Application'))
                self.assertIsNone(self.units('Packages/Atlas.Common'))
                self.write(path, 'wieder alt')
                self.commit()

    def test_changed_unit_missing_in_the_report_is_an_error(self):
        # Wählt --units eine geänderte Unit nicht aus, wäre der Lauf grün, ohne sie geprüft zu haben.
        self.change('Application/Source/A.pas')
        self.findings('Application', {'Source/B.pas': []})
        result = self.run_script('--seit', 'HEAD^1')
        self.assertEqual(3, result.returncode)
        self.assertIn('Application/Source/A.pas', result.stdout + result.stderr)

    def test_failed_run_is_an_error_of_its_own(self):
        os.remove(os.path.join(self.folder.name, 'Application.json'))
        result = self.run_script()
        self.assertEqual(3, result.returncode)
        self.assertIn('Zugriff verletzt', result.stdout + result.stderr)
        self.assertIn('Packages/Atlas.Common', self.calls(), 'Ein Fehler bricht das andere Ziel nicht ab')


if __name__ == '__main__':
    unittest.main()
