"""Tests für Tools/Linux/Coverage-Report.py (Aufruf: python -m unittest discover Tools/Linux/Tests)."""
import contextlib
import importlib.util
import io
import json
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
        self.assertEqual(cr.area_of('Packages/Atlas.IDE.Tracker/Source/Features/Issues/Hosting/X.pas'),
                         'Atlas.IDE.Tracker (Hosting)')
        self.assertEqual(cr.area_of('Packages/Atlas.IDE.Tracker/Source/Features/Issues/Contract/X.pas'), 'Atlas.IDE.Tracker')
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

    def test_linux_replacement_is_not_counted_as_the_unit_of_the_same_name(self):
        # Compat enthält Ersatz für Windows-Units des Repos unter deren Namen. Übersetzt wird unter Linux nur der
        # Ersatz: Seine Zeilen gehören nicht der gleichnamigen Unit, die nie lief.
        with tempfile.TemporaryDirectory() as repo:
            for rel in ('Packages/Atlas.WinBase/Source/Files/Atlas.WinBase.Files.pas',
                        'Packages/Atlas.WinBase/Source/Atlas.WinBase.Other.pas',
                        'Packages/Atlas.Text/Source/Atlas.Text.Regex.pas',
                        'Tools/Linux/Compat/Atlas.WinBase.Files.pas', 'Tools/Linux/Compat/Regex/atlas.text.regex.pas'):
                os.makedirs(os.path.join(repo, os.path.dirname(rel)), exist_ok=True)
                open(os.path.join(repo, rel), 'w').close()
            index = cr.index_sources(repo)
        self.assertEqual(list(index), ['atlas.winbase.other.pas'])

    def test_summarize_percent(self):
        units = cr.summarize({'a.pas': {1, 2, 3, 4}}, {'a.pas': {1, 9}}, {'a.pas': 'Packages/Atlas.Text/a.pas'})
        self.assertEqual(units, [('Atlas.Text', 'a', 'Packages/Atlas.Text/a.pas', 4, 1)])

    def test_spans_join_consecutive_lines(self):
        self.assertEqual(cr.spans([140, 120, 121, 122, 128]), ['120-122', '128', '140'])
        self.assertEqual(cr.spans([]), [])

    def test_line_data_keeps_executable_and_executed_lines(self):
        data = cr.line_data({'a.pas': {3, 1, 2}, 'b.pas': {5}, 'x.pas': {1}}, {'a.pas': {2, 9}},
                            {'a.pas': 'Packages/Atlas.Text/a.pas', 'b.pas': 'Application/Source/b.pas'})
        self.assertEqual(data['format'], 1)
        self.assertEqual(data['units'], [
            {'unit': 'b', 'area': 'Application (Server)', 'file': 'Application/Source/b.pas', 'lines': [5],
             'executed': []},
            {'unit': 'a', 'area': 'Atlas.Text', 'file': 'Packages/Atlas.Text/a.pas', 'lines': [1, 2, 3],
             'executed': [2]}])


LINES = {'format': 1, 'units': [
    {'unit': 'Atlas.Text.Foo', 'area': 'Atlas.Text', 'file': 'Packages/Atlas.Text/Source/Atlas.Text.Foo.pas',
     'lines': [3, 4, 5, 7, 9], 'executed': [3, 9]},
    {'unit': 'Atlas.Text.Bar', 'area': 'Atlas.Text', 'file': 'Packages/Atlas.Text/Source/Atlas.Text.Bar.pas',
     'lines': [1, 2], 'executed': [1, 2]},
    {'unit': 'Mcp.Tools', 'area': 'Application (Server)', 'file': 'Application/Source/Mcp.Tools.pas',
     'lines': [1], 'executed': []}]}


def write_lines(outdir):
    with open(os.path.join(outdir, 'coverage-lines.json'), 'w', encoding='utf-8') as f:
        json.dump(LINES, f)


class MissingLinesTests(unittest.TestCase):
    def run_main(self, argv):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            code = cr.main(['x'] + argv)
        return code, out.getvalue()

    def test_missing_of_a_unit_as_text(self):
        with tempfile.TemporaryDirectory() as d:
            write_lines(d)
            code, text = self.run_main(['--missing', 'atlas.text.foo', d])
        self.assertEqual(code, 0)
        self.assertIn('Atlas.Text.Foo', text)
        self.assertIn('2 von 5 Zeilen (40.0 %)', text)
        self.assertIn('fehlend: 4-5, 7', text)
        self.assertNotIn('Atlas.Text.Bar', text)

    def test_missing_of_an_area_lists_weakest_first(self):
        with tempfile.TemporaryDirectory() as d:
            write_lines(d)
            code, text = self.run_main(['--missing', 'Atlas.Text', d, '--format', 'json'])
        self.assertEqual(code, 0)
        data = json.loads(text)
        self.assertEqual([u['unit'] for u in data['units']], ['Atlas.Text.Foo', 'Atlas.Text.Bar'])
        self.assertEqual(data['units'][0]['missing'], [4, 5, 7])
        self.assertEqual(data['units'][0]['spans'], ['4-5', '7'])
        self.assertEqual(data['units'][1]['missing'], [])

    def test_missing_with_source_lines(self):
        with tempfile.TemporaryDirectory() as repo, tempfile.TemporaryDirectory() as d:
            write_lines(d)
            path = os.path.join(repo, 'Packages/Atlas.Text/Source/Atlas.Text.Foo.pas')
            os.makedirs(os.path.dirname(path))
            with open(path, 'w', encoding='utf-8-sig') as f:
                f.write('\n'.join('Zeile %d' % i for i in range(1, 10)) + '\n')
            code, text = self.run_main(['--missing', 'Atlas.Text.Foo', d, '--source', '--repo', repo])
            self.assertEqual(code, 0)
            self.assertIn('     7: Zeile 7', text)
            code, text = self.run_main(['--missing', 'Atlas.Text.Foo', d, '--source', '--repo', repo,
                                        '--format', 'json'])
            self.assertEqual(json.loads(text)['units'][0]['source'][0], {'line': 4, 'text': 'Zeile 4'})

    def test_missing_unknown_name_fails(self):
        with tempfile.TemporaryDirectory() as d:
            write_lines(d)
            code, _ = self.run_main(['--missing', 'Gibtesnicht', d])
        self.assertEqual(code, 1)

    def test_missing_without_line_data_explains_how(self):
        with tempfile.TemporaryDirectory() as d:
            err = io.StringIO()
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(err):
                code = cr.main(['x', '--missing', 'A', d])
        self.assertEqual(code, 2)
        self.assertIn('Measure-Coverage.sh', err.getvalue())


if __name__ == '__main__':
    unittest.main()
