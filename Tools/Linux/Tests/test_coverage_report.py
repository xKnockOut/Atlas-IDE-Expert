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
positions: instr line
events: Ir
ob=/x/AtlasFpcTests
fl=???
fn=0x0000000000401000
0x401000 0 5
0x401008 0 0
0x401030 0 2
cfl=???
cfn=0x0000000000402000
calls=1 0x402000 0
0x401004 0 40
"""


class CoverageReportTests(unittest.TestCase):
    def test_executable_lines_skips_header(self):
        lines = cr.executable_lines(OBJDUMP)
        self.assertEqual(lines['atlas.text.foo.pas'], {10, 11})
        self.assertEqual(lines['atlas.text.bar.inc'], {3})
        self.assertNotIn('file', lines)

    def test_executed_counts_only_positive_cost(self):
        addrs = cr.executed_addresses(CALLGRIND)
        self.assertIn(0x401000, addrs)
        self.assertNotIn(0x401008, addrs)
        # Aufrufstelle nach calls= zählt, das Ziel nicht.
        self.assertIn(0x401004, addrs)
        self.assertNotIn(0x402000, addrs)

    def test_addresses_mapped_to_lines(self):
        lines = cr.map_addresses(cr.dwarf_rows(OBJDUMP), cr.executed_addresses(CALLGRIND))
        self.assertEqual(lines['atlas.text.foo.pas'], {10})
        self.assertEqual(lines['atlas.text.bar.inc'], {3})

    def test_address_after_sequence_end_not_mapped(self):
        lines = cr.map_addresses(cr.dwarf_rows(OBJDUMP), {0x401024})
        self.assertEqual(dict(lines), {})

    def test_area_of(self):
        self.assertEqual(cr.area_of('Packages/Atlas.IDE.Base/Source/Core/X.pas'), 'Atlas.IDE.Base (Core)')
        self.assertEqual(cr.area_of('Packages/Atlas.IDE.Search/Source/UI/X.pas'), 'Atlas.IDE.Search (UI)')
        self.assertEqual(cr.area_of('Packages/Atlas.Text/Source/X.pas'), 'Atlas.Text')
        self.assertEqual(cr.area_of('Application/Source/Core/X.pas'), 'Application (Server)')
        self.assertEqual(cr.area_of('Editors/X.pas'), 'Sonstige')

    def test_area_of_hosting_role(self):
        self.assertEqual(cr.area_of('Packages/Atlas.IDE.Tracker/Source/Issues/Hosting/X.pas'),
                         'Atlas.IDE.Tracker (Hosting)')
        self.assertEqual(cr.area_of('Packages/Atlas.IDE.Tracker/Source/Issues/Contract/X.pas'), 'Atlas.IDE.Tracker')
        # Der Name Hosting nur in der Datei zählt nicht.
        self.assertEqual(cr.area_of('Packages/Atlas.IDE.Tracker/Source/Shell/Hosting.pas'), 'Atlas.IDE.Tracker')

    def test_code_lines_skip_blank_and_comment_lines(self):
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, 'a.pas')
            with open(path, 'w', encoding='utf-8') as f:
                f.write('unit A;\n\n// Kommentar\n{ Block }\ninterface\n(* alt *)\nend.\n')
            self.assertEqual(cr.code_lines(path), 3)

    def test_reach_table_estimates_the_whole_code(self):
        areas = {'A': [2, 100], 'B': [1, 100]}
        files = {'Packages/A/Source/x.pas': 100}
        units = [('A', 'x', 'Packages/A/Source/x.pas', 50, 40)]
        rows, estimate = cr.reach_table(units, areas, files)
        self.assertIn('| A | 1 von 2 | 100.0 % |', rows)
        # 40 ausgeführt; 50 DWARF-Zeilen je 100 Codezeilen, die übrigen 100 Codezeilen ergeben 50 weitere.
        self.assertAlmostEqual(estimate, 40.0)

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
