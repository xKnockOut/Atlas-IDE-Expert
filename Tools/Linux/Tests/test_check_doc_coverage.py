"""Tests von Tools/Linux/Check-DocCoverage.sh mit einem falschen AtlasServer (#4023)."""
import json
import os
import subprocess
import tempfile
import unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Check-DocCoverage.sh')

# Falscher Server: legt den Aufruf ab und schreibt den vorbereiteten Bericht des Ziels nach --output.
SERVER = '''#!/usr/bin/env bash
echo "$*" >> "$FAKE_DIR/calls.txt"
while [ $# -gt 0 ]; do
  case "$1" in
    --doc-coverage) TARGET="$2"; shift 2 ;;
    --output) OUTPUT="$2"; shift 2 ;;
    *) shift ;;
  esac
done
[ -f "$FAKE_DIR/$TARGET.json" ] || { echo "Zugriff verletzt" >&2; exit 3; }
cp "$FAKE_DIR/$TARGET.json" "$OUTPUT"
'''


def report(total, gaps):
    return {'format': 1, 'visibility': 'all', 'total': total, 'documented': total - len(gaps),
            'gapCount': len(gaps), 'gaps': gaps}


def gap(name, file, line, kind='method'):
    return {'name': name, 'kind': kind, 'signature': '', 'file': file, 'line': line, 'references': 1}


class CheckDocCoverageTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.server = os.path.join(self.folder.name, 'AtlasServer')
        with open(self.server, 'w', encoding='utf-8') as f:
            f.write(SERVER)
        os.chmod(self.server, 0o755)
        for target in ('Packages', 'Application', 'Setup'):
            self.write(target, report(10, []))

    def write(self, target, data):
        with open(os.path.join(self.folder.name, target + '.json'), 'w', encoding='utf-8') as f:
            json.dump(data, f)

    def run_script(self, *args):
        env = dict(os.environ, FAKE_DIR=self.folder.name)
        return subprocess.run(['bash', SCRIPT, self.server, *args], env=env, capture_output=True, text=True,
                              encoding='utf-8')

    def calls(self):
        with open(os.path.join(self.folder.name, 'calls.txt'), encoding='utf-8') as f:
            return f.read().splitlines()

    def test_full_coverage_passes(self):
        result = self.run_script()
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertNotIn('::error', result.stdout)
        self.assertIn('Application: 10 von 10 Mitgliedern dokumentiert', result.stdout)

    def test_gap_fails_and_names_file_line_and_member(self):
        self.write('Application', report(10, [gap('TKasse.Buchen', 'Source/Core/Core.Kasse.pas', 12)]))
        result = self.run_script()
        self.assertEqual(1, result.returncode)
        self.assertIn('::error file=Application/Source/Core/Core.Kasse.pas,line=12::Ohne XMLDoc: TKasse.Buchen (method)',
                      result.stdout)
        self.assertIn('Setup: 10 von 10', result.stdout, 'Eine Lücke bricht die übrigen Ziele nicht ab')

    def test_single_gap_in_many_members_fails(self):
        # 99,998 % rundet der Bericht auf 100 %; es zählen die Lücken, nicht der Prozentwert.
        self.write('Packages', report(50000, [gap('TKasse.Create', 'Atlas.Text/Source/A.pas', 3, 'constructor')]))
        self.assertEqual(1, self.run_script().returncode)

    def test_counts_every_visibility_and_all_gaps(self):
        self.run_script('--index-cache', '/tmp/cache')
        self.assertEqual(3, len(self.calls()))
        for call in self.calls():
            self.assertIn('--doc-visibility all', call)
            self.assertIn('--doc-limit 0', call)
            self.assertIn('--index-cache /tmp/cache', call)

    def test_failed_run_is_an_error_of_its_own(self):
        os.remove(os.path.join(self.folder.name, 'Setup.json'))
        result = self.run_script()
        self.assertEqual(3, result.returncode)
        self.assertIn('Zugriff verletzt', result.stdout + result.stderr)

    def test_empty_target_is_an_error(self):
        # Ein leeres Ziel (falscher Ordner, Index ohne Units) darf nicht als vollständig gelten.
        self.write('Setup', report(0, []))
        self.assertEqual(3, self.run_script().returncode)


if __name__ == '__main__':
    unittest.main()
