"""Tests für Tools/Linux/Coverage-Report.py (Aufruf: python -m unittest discover Tools/Linux/Tests)."""
import importlib.util
import os
import tempfile
import unittest

_PATH = os.path.join(os.path.dirname(__file__), '..', 'Coverage-Report.py')
_SPEC = importlib.util.spec_from_file_location('coverage_report', _PATH)
cr = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(cr)

OBJDUMP = """
Contents of the .debug_line section:

CU: ./Output/Linux64/FpcTests/Src/atlas.text.foo.pas:
File name                               Line number    Starting address    View    Stmt
atlas.text.foo.pas                               10            0x401000               x
atlas.text.foo.pas                               11            0x401008               x
atlas.text.foo.pas                                0            0x401010               x
atlas.text.foo.pas                                -            0x401020
./Output/Linux64/FpcTests/Src/atlas.text.bar.inc:
atlas.text.bar.inc                                3            0x401030               x
"""

CALLGRIND = """version: 1
creator: callgrind
positions: line
events: Ir
ob=/x/AtlasFpcTests
fl=/x/Src/atlas.text.foo.pas
fn=FOO
10 5
11 0
fi=/x/Src/atlas.text.bar.inc
3 2
fe=/x/Src/atlas.text.foo.pas
cfl=/x/Src/other.pas
cfn=BAR
calls=1 99
12 40
"""


class CoverageReportTests(unittest.TestCase):
    def test_executable_lines_skips_header(self):
        lines = cr.executable_lines(OBJDUMP)
        self.assertEqual(lines['atlas.text.foo.pas'], {10, 11})
        self.assertEqual(lines['atlas.text.bar.inc'], {3})
        self.assertNotIn('file', lines)

    def test_executed_counts_only_positive_cost(self):
        lines = cr.executed_lines(CALLGRIND)
        self.assertIn(10, lines['atlas.text.foo.pas'])
        self.assertNotIn(11, lines['atlas.text.foo.pas'])

    def test_inline_file_switch(self):
        lines = cr.executed_lines(CALLGRIND)
        self.assertEqual(lines['atlas.text.bar.inc'], {3})
        # Aufrufzeile gehört zur aufrufenden Datei, nicht zu cfl.
        self.assertIn(12, lines['atlas.text.foo.pas'])
        self.assertNotIn('other.pas', lines)

    def test_area_of(self):
        self.assertEqual(cr.area_of('Packages/Atlas.IDE.Base/Source/Core/X.pas'), 'Atlas.IDE.Base (Core)')
        self.assertEqual(cr.area_of('Packages/Atlas.IDE.Search/Source/UI/X.pas'), 'Atlas.IDE.Search (UI)')
        self.assertEqual(cr.area_of('Packages/Atlas.Text/Source/X.pas'), 'Atlas.Text')
        self.assertEqual(cr.area_of('Application/Source/Core/X.pas'), 'Application (Server)')
        self.assertEqual(cr.area_of('Editors/X.pas'), 'Sonstige')

    def test_tests_folder_not_counted(self):
        with tempfile.TemporaryDirectory() as repo:
            for rel in ('Packages/Atlas.Text/Source/Atlas.Text.Foo.pas', 'Tests/Atlas.Text.Foo.Tests.pas',
                        'Tools/Linux/Compat/SysUtilsX.pas', 'Application/Source/Features/Mcp/Tools/Mcp.Tools.X.pas'):
                os.makedirs(os.path.join(repo, os.path.dirname(rel)), exist_ok=True)
                open(os.path.join(repo, rel), 'w').close()
            index = cr.index_sources(repo)
            self.assertEqual(index['atlas.text.foo.pas'], 'Packages/Atlas.Text/Source/Atlas.Text.Foo.pas')
            self.assertNotIn('atlas.text.foo.tests.pas', index)
            self.assertNotIn('sysutilsx.pas', index)
            # Ordner namens Tools unterhalb der Wurzel zählen (Mcp.Tools.* des Servers).
            self.assertEqual(index['mcp.tools.x.pas'], 'Application/Source/Features/Mcp/Tools/Mcp.Tools.X.pas')

    def test_summarize_percent(self):
        units = cr.summarize({'a.pas': {1, 2, 3, 4}}, {'a.pas': {1, 9}}, {'a.pas': 'Packages/Atlas.Text/a.pas'})
        self.assertEqual(units, [('Atlas.Text', 'a', 'Packages/Atlas.Text/a.pas', 4, 1)])


if __name__ == '__main__':
    unittest.main()
