"""Tests für Tools/CI/Get-BoundaryScope.py in einem eigenen Git-Repository, ohne Netz."""
import io
import json
import os
import subprocess
import tempfile
import unittest

from ci_fixtures import REPO, FakeApi, load_script

gbs = load_script('Get-BoundaryScope.py', 'get_boundary_scope')

RUNS = (REPO + '/actions/workflows/package-dependencies.yml/runs?branch=Prepare%2Fv2.6.0&event=push&status=success'
        '&per_page=1')
UNIT = 'Packages/Atlas.IDE.Search/Source/Core/Atlas.IDE.Search.Core.%s.pas'
# Der Selbsttest nennt die Unit Genannt und eine Ausnahme des Moduls Atlas.IDE.Search.
SELFTEST = "Fall 'Atlas.IDE.Search.Core.Genannt' 'Atlas.IDE.Search.Core'\n"


def settings(*allow, line_length=120):
    return json.dumps({'maxLineLength': line_length, 'rules': {'unit-dependency': {'allow': list(allow)}}})


class BoundaryScopeTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.root = self.folder.name
        self.git('init', '-q')
        self.write('Tools/Test-PackageDependencies.ps1', SELFTEST)
        self.write('Tools/Check-PackageDependencies.ps1', 'alt')
        self.write('atlas.json', settings())
        for name in ('Genannt', 'Andere'):
            self.write(UNIT % name, 'unit %s;' % name)
        self.first = self.commit()

    def git(self, *args):
        return subprocess.run(['git', '-C', self.root, '-c', 'user.name=Test', '-c', 'user.email=test@example.invalid',
                               *args], check=True, capture_output=True, text=True).stdout.strip()

    def write(self, path, text):
        full = os.path.join(self.root, path)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, 'w', encoding='utf-8') as f:
            f.write(text)

    def commit(self):
        self.git('add', '-A')
        self.git('commit', '-q', '--allow-empty', '-m', 'Stand')
        return self.git('rev-parse', 'HEAD')

    def scope(self, event, answers=None):
        out, log = io.StringIO(), io.StringIO()
        self.api = FakeApi(answers or {})
        gbs.main(['Get-BoundaryScope.py', '--event', event, '--branch', 'Prepare/v2.6.0', '--root', self.root,
                  '--repo', 'xknockout/atlas-ide-expert'], api=self.api, out=out, log=log)
        self.log = log.getvalue()
        return out.getvalue()

    def green(self, sha):
        return {RUNS: {'workflow_runs': [{'head_sha': sha}]}}

    def test_pull_request_without_affected_change_skips(self):
        self.write(UNIT % 'Andere', 'unit Andere; // neu')
        self.commit()
        self.assertEqual('grenzen=false\n', self.scope('pull_request'))

    def test_changed_check_contract_or_case_list_runs(self):
        for path in ('Tools/Check-PackageDependencies.ps1', 'Tools/Test-PackageDependencies.ps1',
                     '.github/workflows/package-dependencies.yml', 'Tools/AdapterRoles.known.txt',
                     'Packages/Atlas.IDE.Base/Source/Foundation/Atlas.IDE.Base.Foundation.Neu.pas',
                     'Tests/Data/Architecture/fall.txt'):
            with self.subTest(path):
                self.write(path, SELFTEST + path)
                self.commit()
                self.assertEqual('grenzen=true\n', self.scope('pull_request'))
                self.assertIn(path, self.log)

    def test_contract_moved_out_of_foundation_runs(self):
        # git nennt bei einer erkannten Umbenennung nur den neuen Pfad.
        contract = 'Packages/Atlas.IDE.Base/Source/Foundation/Atlas.IDE.Base.Foundation.Alt.pas'
        self.write(contract, 'unit Atlas.IDE.Base.Foundation.Alt;')
        self.commit()
        os.makedirs(os.path.join(self.root, 'Packages/Atlas.IDE.Base/Source/Core'))
        self.git('mv', contract, 'Packages/Atlas.IDE.Base/Source/Core/Atlas.IDE.Base.Core.Alt.pas')
        self.commit()
        self.assertEqual('grenzen=true\n', self.scope('pull_request'))
        self.assertIn(contract, self.log)

    def test_only_exceptions_named_by_a_case_count_in_the_settings(self):
        self.write('atlas.json', settings('Atlas.IDE.Build.Core.X'))
        self.commit()
        self.assertEqual('grenzen=false\n', self.scope('pull_request'))
        self.write('atlas.json', settings('Atlas.IDE.Build.Core.X', 'Atlas.IDE.Search.Core.Y'))
        self.commit()
        self.assertEqual('grenzen=true\n', self.scope('pull_request'))

    def test_other_setting_runs(self):
        self.write('atlas.json', settings(line_length=100))
        self.commit()
        self.assertEqual('grenzen=true\n', self.scope('pull_request'))

    def test_removed_unit_counts_only_when_a_case_names_it(self):
        os.remove(os.path.join(self.root, UNIT % 'Andere'))
        self.commit()
        self.assertEqual('grenzen=false\n', self.scope('pull_request'))
        os.remove(os.path.join(self.root, UNIT % 'Genannt'))
        self.commit()
        self.assertEqual('grenzen=true\n', self.scope('pull_request'))

    def test_renamed_unit_counts_when_a_case_names_it(self):
        self.git('mv', UNIT % 'Andere', UNIT % 'Weitere')
        self.commit()
        self.assertEqual('grenzen=false\n', self.scope('pull_request'))
        self.git('mv', UNIT % 'Genannt', UNIT % 'Neu')
        self.commit()
        self.assertEqual('grenzen=true\n', self.scope('pull_request'))
        self.assertIn('Genannt', self.log)

    def test_settings_missing_in_the_base_run(self):
        os.remove(os.path.join(self.root, 'atlas.json'))
        self.commit()
        self.write('atlas.json', settings())
        self.commit()
        self.assertEqual('grenzen=true\n', self.scope('pull_request'))
        self.assertIn('atlas.json', self.log)

    def test_push_compares_with_the_last_green_run(self):
        # Wartende Läufe ersetzt der neueste: Die Änderung am Skript steckt nicht im letzten Push, sondern in dem davor.
        self.write('Tools/Check-PackageDependencies.ps1', 'neu')
        changed = self.commit()
        self.write(UNIT % 'Andere', 'unit Andere; // neu')
        self.commit()
        self.assertEqual('grenzen=true\n', self.scope('push', self.green(self.first)))
        self.assertEqual('grenzen=false\n', self.scope('push', self.green(changed)))

    def test_push_without_known_green_run_runs(self):
        self.assertEqual('grenzen=true\n', self.scope('push', {RUNS: {'workflow_runs': []}}))
        self.assertEqual('grenzen=true\n', self.scope('push', {RUNS: gbs.ApiError('HTTP 502')}))
        self.assertEqual('grenzen=true\n', self.scope('push', self.green('0' * 40)))

    def test_other_events_always_run(self):
        for event in ('merge_group', 'workflow_dispatch'):
            self.assertEqual('grenzen=true\n', self.scope(event))
            self.assertEqual([], self.api.calls)


if __name__ == '__main__':
    unittest.main()
