"""Tests für Tools/Linux/Units-WithChangedTests.py in einem eigenen Git-Repository."""
import os
import subprocess
import sys
import tempfile
import unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Units-WithChangedTests.py')
CHECK = 'Application/Source/Rules.Check.pas'
OTHER = 'Packages/Atlas.Common/Source/Atlas.Common.Other.pas'


def test_unit(name, interface_uses, implementation_uses='System.SysUtils'):
    return ('unit %s;\ninterface\nuses\n  %s;\nimplementation\nuses\n  %s;\nend.\n'
            % (name, interface_uses, implementation_uses))


class UnitsWithChangedTestsTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.root = self.folder.name
        self.git('init', '-q')
        self.write(CHECK, 'unit Rules.Check;')
        self.write(OTHER, 'unit Atlas.Common.Other;')
        self.write('Tests/Some.Tests.pas', test_unit('Some.Tests', 'Rules.Check'))
        self.commit()

    def git(self, *args):
        subprocess.run(['git', '-C', self.root, '-c', 'user.name=Test', '-c', 'user.email=test@example.invalid', *args],
                       check=True, capture_output=True)

    def write(self, path, text):
        full = os.path.join(self.root, path)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, 'w', encoding='utf-8-sig') as f:
            f.write(text)

    def remove(self, path):
        os.remove(os.path.join(self.root, path))

    def commit(self):
        self.git('add', '-A')
        self.git('commit', '-q', '-m', 'Stand')

    def units(self):
        self.commit()
        result = subprocess.run([sys.executable, '-I', SCRIPT, 'HEAD^1', '--repo', self.root], capture_output=True,
                                text=True, encoding='utf-8')
        self.assertEqual(0, result.returncode, result.stderr)
        return result.stdout.splitlines()

    def test_unit_no_longer_named_in_uses(self):
        # PR 4233: Die Testunit bindet die Unit nicht mehr ein, die Unit selbst bleibt unverändert (#4258).
        self.write('Tests/Some.Tests.pas', test_unit('Some.Tests', 'System.Classes'))
        self.assertEqual([CHECK], self.units())

    def test_unit_newly_named_in_uses(self):
        # PR 4080: Eine Ausnahme von unit-without-test ist überflüssig, sobald ein Test die Unit nennt.
        self.write('Tests/New.Tests.pas', test_unit('New.Tests', 'System.Classes', 'atlas.common.other'))
        self.assertEqual([OTHER], self.units())

    def test_deleted_test_unit(self):
        self.remove('Tests/Some.Tests.pas')
        self.assertEqual([CHECK], self.units())

    def test_test_unit_named_after_the_unit_counts_without_uses(self):
        self.write('Tests/Atlas.Common.Other.Tests.pas', test_unit('Atlas.Common.Other.Tests', 'System.Classes'))
        self.assertEqual([OTHER], self.units())

    def test_renamed_test_unit_changes_nothing(self):
        self.remove('Tests/Some.Tests.pas')
        self.write('Tests/Renamed.Tests.pas', test_unit('Renamed.Tests', 'Rules.Check'))
        self.assertEqual([], self.units())

    def test_changed_test_with_the_same_uses_changes_nothing(self):
        self.write('Tests/Some.Tests.pas', test_unit('Some.Tests', 'Rules.Check') + '// neu\n')
        self.assertEqual([], self.units())

    def test_uses_in_comments_do_not_count_but_every_branch_does(self):
        self.write('Tests/Some.Tests.pas', test_unit(
            'Some.Tests', '{ Rules.Check, } System.Classes {$IFDEF MSWINDOWS}, Atlas.Common.Other{$ENDIF}'))
        self.assertEqual([CHECK, OTHER], self.units())

    def test_change_outside_the_tests_changes_nothing(self):
        self.write(OTHER, 'unit Atlas.Common.Other;\ninterface\nuses Rules.Check;\nimplementation\nend.\n')
        self.assertEqual([], self.units())

    def test_unknown_revision_is_an_error(self):
        result = subprocess.run([sys.executable, '-I', SCRIPT, 'gibt-es-nicht', '--repo', self.root],
                                capture_output=True, text=True, encoding='utf-8')
        self.assertNotEqual(0, result.returncode)
        self.assertEqual('', result.stdout)


if __name__ == '__main__':
    unittest.main()
