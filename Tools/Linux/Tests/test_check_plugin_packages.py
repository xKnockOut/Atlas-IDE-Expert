"""Tests von Tools/Linux/Check-PluginPackages.sh mit einem falschen AtlasServer in einem eigenen Git-Repository."""
import json
import os
import shutil
import subprocess
import tempfile
import unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Check-PluginPackages.sh')
SEARCH = 'Packages/Atlas.IDE.Search'
BUILD = 'Packages/Atlas.IDE.Build'

# Falscher Server: legt den Aufruf je Package ab und meldet dessen vorbereitete Treffer; --units wählt wie beim echten
# Server über den Pfad relativ zum Package aus, welche Dateien geprüft werden.
SERVER = '''#!/usr/bin/env python3
import json, os, sys
folder = os.environ['FAKE_DIR']
args = sys.argv[1:]
value = lambda name: args[args.index(name) + 1] if name in args else None
package = os.path.splitext(os.path.basename(value('--check')))[0]
json.dump(args, open(os.path.join(folder, package + '.call'), 'w', encoding='utf-8'))
files = json.load(open(os.path.join(folder, package + '.json'), encoding='utf-8'))
if value('--units'):
    files = {path: found for path, found in files.items() if path in value('--units').split(',')}
report = {'files': [{'path': path, 'findings': [{'rule': rule, 'message': 'Text', 'range': {'start': {'line': 4}}}
                                                for rule in found]} for path, found in files.items()],
          'summary': {'files': len(files)}}
json.dump(report, open(value('--output'), 'w', encoding='utf-8'))
'''


class CheckPluginPackagesTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.root = os.path.join(self.folder.name, 'repo')
        os.makedirs(os.path.join(self.root, 'Tools', 'Linux'))
        shutil.copy(SCRIPT, os.path.join(self.root, 'Tools', 'Linux'))
        self.server = os.path.join(self.folder.name, 'AtlasServer')
        with open(self.server, 'w', encoding='utf-8') as f:
            f.write(SERVER)
        os.chmod(self.server, 0o755)
        self.git('init', '-q')
        for package in (SEARCH, BUILD):
            self.write('%s/%s.dproj' % (package, os.path.basename(package)), 'alt')
            self.write(package + '/atlas.json', '{}')
            self.write(package + '/Source/A.pas', 'alt')
            self.write(package + '/Source/B.pas', 'alt')
            self.findings(package, {'Source/A.pas': [], 'Source/B.pas': []})
        self.write('atlas.json', '{}')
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

    def change(self, *paths):
        for path in paths:
            self.write(path, 'neu')
        self.commit()

    def findings(self, package, files):
        with open(os.path.join(self.folder.name, os.path.basename(package) + '.json'), 'w', encoding='utf-8') as f:
            json.dump(files, f)

    def run_script(self, *args):
        return self.run_without_server(self.server, *args)

    def run_without_server(self, *args):
        env = dict(os.environ, FAKE_DIR=self.folder.name)
        env.pop('ATLAS_SHARD', None)
        return subprocess.run(['bash', os.path.join(self.root, 'Tools/Linux/Check-PluginPackages.sh'), *args], env=env,
                              capture_output=True, text=True, encoding='utf-8')

    def call(self, package):
        """Argumente des Laufs über das Package; None, wenn es nicht geprüft wurde."""
        path = os.path.join(self.folder.name, os.path.basename(package) + '.call')
        if not os.path.exists(path):
            return None
        with open(path, encoding='utf-8') as f:
            return json.load(f)

    def units(self, package):
        call = self.call(package)
        return call[call.index('--units') + 1].split(',') if '--units' in call else None

    def test_full_run_checks_every_file_of_every_package(self):
        self.findings(BUILD, {'Source/A.pas': [], 'Source/B.pas': ['unused-local']})
        result = self.run_script()
        self.assertEqual(1, result.returncode, result.stderr)
        self.assertIn('::error file=%s/Source/B.pas,line=5::unused-local: Text' % BUILD, result.stderr)
        self.assertIsNone(self.units(BUILD))
        self.assertIsNone(self.units(SEARCH))

    def test_pull_request_checks_only_changed_files_of_changed_packages(self):
        self.change(SEARCH + '/Source/A.pas')
        self.findings(SEARCH, {'Source/A.pas': ['unused-local'], 'Source/B.pas': ['with-statement']})
        result = self.run_script('--seit', 'HEAD^1')
        self.assertEqual(1, result.returncode, result.stderr)
        self.assertEqual(['Source/A.pas'], self.units(SEARCH))
        self.assertIsNone(self.call(BUILD))
        self.assertIn('::error file=%s/Source/A.pas,line=5::unused-local: Text' % SEARCH, result.stderr)
        self.assertNotIn('with-statement', result.stderr)

    def test_changed_settings_of_a_package_check_all_its_files(self):
        self.change(SEARCH + '/atlas.json', SEARCH + '/Source/A.pas', BUILD + '/Source/A.pas')
        self.findings(SEARCH, {'Source/A.pas': [], 'Source/B.pas': ['with-statement']})
        result = self.run_script('--seit', 'HEAD^1')
        self.assertEqual(1, result.returncode, result.stderr)
        self.assertIsNone(self.units(SEARCH))
        self.assertEqual(['Source/A.pas'], self.units(BUILD))

    def test_changed_root_settings_check_everything(self):
        self.change('atlas.json')
        self.assertEqual(0, self.run_script('--seit', 'HEAD^1').returncode)
        self.assertIsNone(self.units(SEARCH))
        self.assertIsNone(self.units(BUILD))

    def test_unknown_base_is_an_error_not_an_empty_selection(self):
        # Sonst prüfte der Lauf kein Package und wäre grün.
        self.change(SEARCH + '/Source/A.pas')
        for base in ('gibt-es-nicht', 'origin/main'):
            with self.subTest(base):
                result = self.run_script('--seit', base)
                self.assertEqual(3, result.returncode, result.stderr)
                self.assertIn(base, result.stderr)
                self.assertNotIn('0 Package(s) betroffen', result.stderr)
                self.assertIsNone(self.call(SEARCH))

    def test_changed_unit_with_umlaut_is_checked(self):
        # Mit core.quotepath schreibt git den Pfad in Anführungszeichen und \303\274 statt ü.
        self.change(SEARCH + '/Source/Prüfung.pas')
        self.findings(SEARCH, {'Source/Prüfung.pas': [], 'Source/B.pas': ['with-statement']})
        result = self.run_script('--seit', 'HEAD^1')
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual(['Source/Prüfung.pas'], self.units(SEARCH))
        self.assertIsNone(self.call(BUILD))

    def test_server_is_optional(self):
        # Ohne Programm gilt der gebaute Server unter Output; --seit ist kein Programm.
        self.change(SEARCH + '/Source/A.pas')
        built = os.path.join(self.root, 'Output/Linux64/Bin/AtlasServer')
        os.makedirs(os.path.dirname(built))
        shutil.copy(self.server, built)
        result = self.run_without_server('--seit', 'HEAD^1')
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual(['Source/A.pas'], self.units(SEARCH))
        self.assertIsNone(self.call(BUILD))

    def test_package_with_only_deleted_files_is_not_checked(self):
        # Ohne Auswahl prüfte der Server alle Dateien des Packages, auch fremde Treffer.
        os.remove(os.path.join(self.root, SEARCH, 'Source/B.pas'))
        self.commit()
        self.findings(SEARCH, {'Source/A.pas': ['with-statement']})
        result = self.run_script('--seit', 'HEAD^1')
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertIsNone(self.call(SEARCH))

    def test_changed_unit_missing_in_the_report_is_an_error(self):
        # Wählt --units eine geänderte Unit nicht aus, wäre der Lauf grün, ohne sie geprüft zu haben.
        self.change(SEARCH + '/Source/A.pas')
        self.findings(SEARCH, {'Source/B.pas': []})
        result = self.run_script('--seit', 'HEAD^1')
        self.assertEqual(3, result.returncode)
        self.assertIn(SEARCH + '/Source/A.pas', result.stderr)


if __name__ == '__main__':
    unittest.main()
