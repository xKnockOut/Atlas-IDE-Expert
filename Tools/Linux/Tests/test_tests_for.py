"""Tests für Tools/Linux/Tests-For.py (Aufruf: python -m unittest discover Tools/Linux/Tests)."""
import contextlib
import importlib.util
import io
import os
import tempfile
import unittest

_PATH = os.path.join(os.path.dirname(__file__), '..', 'Tests-For.py')
_SPEC = importlib.util.spec_from_file_location('tests_for', _PATH)
tf = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(tf)

# Kleiner Beispielbaum: zwei Bereiche (Atlas.Foo, Atlas.Foo (Hosting)), ein dritter (Atlas.Other) und Testunits,
# die sie direkt, über uses oder nur unter Windows einbinden.
TREE = {
    'Packages/Atlas.Foo/Source/Atlas.Foo.Base.pas': 'unit Atlas.Foo.Base;\ninterface\nimplementation\nend.\n',
    'Packages/Atlas.Foo/Source/Atlas.Foo.Bar.pas':
        'unit Atlas.Foo.Bar;\ninterface\nimplementation\nuses\n  // Atlas.Other.X;\n  Atlas.Foo.Base;\nend.\n',
    'Packages/Atlas.Foo/Source/Hosting/Atlas.Foo.Hosting.Form.pas':
        'unit Atlas.Foo.Hosting.Form;\ninterface\nuses Atlas.Foo.Bar;\nimplementation\nend.\n',
    'Packages/Atlas.Other/Source/Atlas.Other.X.pas': 'unit Atlas.Other.X;\ninterface\nimplementation\nend.\n',
    'Tests/Foo/Atlas.Foo.Base.Tests.pas': 'unit Atlas.Foo.Base.Tests;\ninterface\nuses Atlas.Foo.Base;\nend.\n',
    'Tests/Foo/Atlas.Foo.Bar.Tests.pas':
        'unit Atlas.Foo.Bar.Tests;\ninterface\nimplementation\nuses System.SysUtils, Atlas.Foo.Bar;\nend.\n',
    'Tests/Foo/Atlas.Foo.Win.Tests.pas':
        'unit Atlas.Foo.Win.Tests;\ninterface\nuses\n{$IFDEF MSWINDOWS}\n  Atlas.Foo.Base,\n{$ENDIF}\n'
        '  Atlas.Other.X;\nend.\n',
    'Tests/Foo/Atlas.Foo.Open.Tests.pas': 'unit Atlas.Foo.Open.Tests;\ninterface\nuses Atlas.Foo.Bar;\nend.\n',
    'Tests/Other/Atlas.Other.Tests.pas': 'unit Atlas.Other.Tests;\ninterface\nuses Atlas.Other.X;\nend.\n',
    'Tools/Linux/FpcTests.txt': '\ufeff# Kopf\n# Atlas.Foo\nAtlas.Foo.Bar.Tests\nAtlas.Foo.Base.Tests\n'
                                'Atlas.Foo.Win.Tests\n\n# Atlas.Other\nAtlas.Other.Tests\n',
    'Tools/Linux/FpcTestsOffen.txt': '\ufeff# Kopf\n\nAtlas.Foo.Open.Tests\tLaufzeit\tdauert zu lange\n',
}


class TestsForTests(unittest.TestCase):
    def setUp(self):
        self._dir = tempfile.TemporaryDirectory()
        self.repo = self._dir.name
        for rel, text in TREE.items():
            path = os.path.join(self.repo, rel)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w', encoding='utf-8', newline='\n') as f:
                f.write(text)
        self.project = tf.Project(self.repo)

    def tearDown(self):
        self._dir.cleanup()

    def find(self, *args, direct=False):
        return self.project.tests_for(self.project.targets(list(args)), direct)

    def test_unit_finds_tests_that_use_it_directly_or_over_uses(self):
        tests, open_tests = self.find('Atlas.Foo.Base')
        self.assertEqual(['Atlas.Foo.Bar.Tests', 'Atlas.Foo.Base.Tests'], tests)
        self.assertEqual([('Atlas.Foo.Open.Tests', 'Laufzeit')], open_tests)

    def test_direct_only_counts_the_uses_of_the_test_unit(self):
        tests, open_tests = self.find('atlas.foo.base', direct=True)
        self.assertEqual(['Atlas.Foo.Base.Tests'], tests)
        self.assertEqual([], open_tests)

    def test_windows_branch_and_comments_do_not_count(self):
        tests, _ = self.find('Atlas.Other.X')
        self.assertEqual(['Atlas.Foo.Win.Tests', 'Atlas.Other.Tests'], tests)
        tests, _ = self.find('Atlas.Foo.Base')
        self.assertNotIn('Atlas.Foo.Win.Tests', tests)

    def test_area_uses_the_mapping_of_coverage_report(self):
        self.assertEqual({'atlas.foo.base', 'atlas.foo.bar'}, self.project.targets(['Atlas.Foo']))
        self.assertEqual({'atlas.foo.hosting.form'}, self.project.targets(['Atlas.Foo (Hosting)']))
        tests, _ = self.find('Atlas.Foo (Hosting)')
        self.assertEqual([], tests)

    def test_path_names_the_unit_of_the_file(self):
        path = os.path.join(self.repo, 'Packages', 'Atlas.Other', 'Source', 'Atlas.Other.X.pas')
        self.assertEqual({'atlas.other.x'}, self.project.targets([path]))
        self.assertEqual({'atlas.other.x'}, self.project.targets(['Packages/Atlas.Other/Source/Atlas.Other.X.pas']))

    def test_unknown_name_is_an_error_with_the_areas(self):
        with self.assertRaises(tf.UnknownTarget) as raised:
            self.project.targets(['Atlas.Nichts'])
        self.assertIn('Atlas.Foo (Hosting)', str(raised.exception))

    def test_area_names_come_in_the_spelling_of_the_list(self):
        self.assertEqual(['Atlas.Foo (Hosting)', 'Atlas.Other'],
                         self.project.area_names(['atlas.foo (hosting)', ' ATLAS.OTHER ']))
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(0, tf.main(['--repo', self.repo, '--area-names', 'atlas.other']))
        self.assertEqual('Atlas.Other\n', out.getvalue())

    def test_area_names_refuse_units_and_paths(self):
        for name in ('Atlas.Other.X', 'Packages/Atlas.Other/Source/Atlas.Other.X.pas', 'Atlas.Nichts'):
            with self.subTest(name), self.assertRaises(tf.UnknownTarget) as raised:
                self.project.area_names([name])
            self.assertIn(name, str(raised.exception))
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(2, tf.main(['--repo', self.repo, '--area-names', 'Atlas.Other.X']))

    def test_area_names_refuse_an_area_without_a_unit_on_linux(self):
        # Nur Windows-Units und solche, an deren Stelle der Linux-Ersatz läuft: Die Messung fände den Bereich nie.
        for rel, text in (('Packages/Atlas.Win/Source/Atlas.Win.Api.pas',
                           'unit Atlas.Win.Api;\ninterface\nuses Winapi.Windows;\nend.\n'),
                          ('Packages/Atlas.Win/Source/Atlas.Win.Files.pas', 'unit Atlas.Win.Files;\nend.\n'),
                          ('Tools/Linux/Compat/Atlas.Win.Files.pas', 'unit Atlas.Win.Files;\nend.\n')):
            path = os.path.join(self.repo, rel)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w', encoding='utf-8', newline='\n') as f:
                f.write(text)
        with self.assertRaises(tf.UnknownTarget) as raised:
            tf.Project(self.repo).area_names(['Atlas.Win'])
        self.assertIn('Linux', str(raised.exception))

    def test_render_has_the_format_of_fpctests(self):
        text = tf.render(['Atlas.Foo.Base'], ['Atlas.Foo.Bar.Tests'], [('Atlas.Foo.Open.Tests', 'Laufzeit')])
        lines = [s for s in text.splitlines() if s and not s.startswith('#')]
        self.assertEqual(['Atlas.Foo.Bar.Tests'], lines)
        self.assertIn('# Atlas.Foo.Open.Tests\tLaufzeit', text)

    def test_main_writes_the_list_to_out(self):
        out = os.path.join(self.repo, 'liste.txt')
        stderr = io.StringIO()
        with contextlib.redirect_stderr(stderr):
            code = tf.main(['--repo', self.repo, 'Atlas.Foo.Bar', '--out', out])
        self.assertEqual(0, code)
        with open(out, encoding='utf-8') as f:
            names = [s.strip() for s in f if s.strip() and not s.startswith('#')]
        self.assertEqual(['Atlas.Foo.Bar.Tests'], names)
        self.assertIn('1 Testunits', stderr.getvalue())

    def test_main_returns_2_for_unknown_names(self):
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(2, tf.main(['--repo', self.repo, 'Atlas.Nichts']))


if __name__ == '__main__':
    unittest.main()
