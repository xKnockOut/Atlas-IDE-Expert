"""Tests für Tools/Update-TestProjects.ps1 (#4385): Unit-Listen der Testprojekte, an einem kleinen Quellbaum."""

import pathlib
import re
import shutil
import subprocess
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parents[2] / 'Update-TestProjects.ps1'

DPR = """program %s;

uses
  // Kommentar bleibt
  System.SysUtils,
  Veraltet in 'Weg\\Veraltet.pas',
  Kasse.Tests in 'Alt\\Kasse.Tests.pas';

{$R 'Bild.res'}
begin
end.
"""

DPROJ = """<Project>
    <DCC_UnitSearchPath>..\\Output\\Dcu\\Paket.Pfad;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>
    <ItemGroup>
        <DelphiCompile Include="$(MainSource)"/>
        <DCCReference Include="Weg\\Veraltet.pas"/>
        <DCCReference Include="Alt\\Kasse.Tests.pas">
            <Form>Alt</Form>
        </DCCReference>
        <BuildConfiguration Include="Base"/>
    </ItemGroup>
</Project>
"""


def unit(name, *used):
    clause = 'uses\n  %s;\n' % ', '.join(used) if used else ''
    return 'unit %s;\ninterface\n%simplementation\nend.\n' % (name, clause)


@unittest.skipUnless(shutil.which('pwsh'), 'pwsh fehlt')
class UpdateTestProjectsTest(unittest.TestCase):
    def setUp(self):
        self.root = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.root)
        for name in ('Atlas.Tests', 'Atlas.Plugin.Tests'):
            self.write('Tests/%s.dpr' % name, DPR % name)
            self.write('Tests/%s.dproj' % name, DPROJ)
        self.add('Packages/Paket.Kasse/Source/Kasse', 'Kasse', 'Kasse.Buch', 'Paket.Pfad.Text')
        self.add('Packages/Paket.Kasse/Source', 'Kasse.Buch')
        self.add('Packages/Paket.Kasse/Source', 'Kasse.Ungetestet')
        self.add('Packages/Paket.Pfad/Source', 'Paket.Pfad.Text')
        self.add('Application/Source', 'Server')
        self.add('Tests/Kasse', 'Kasse.Tests', 'System.SysUtils', 'kasse')
        self.add('Tests/Support', 'Hilfe.Start', 'Server')
        self.add('Tests/Support', 'Hilfe.Plugin')
        self.add('Tests/Plugin', 'Leiste.Tests', 'Hilfe.Plugin', 'Kasse.Buch')
        self.add('Tests/DccFaelle', 'Fall')

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(b'\xef\xbb\xbf' + text.replace('\n', '\r\n').encode('utf-8'))

    def add(self, folder, name, *used):
        self.write('%s/%s.pas' % (folder, name), unit(name, *used))

    def read(self, name):
        return (self.root / name).read_bytes().decode('utf-8-sig')

    def run_script(self, *args):
        run = subprocess.run(['pwsh', '-NoProfile', str(SCRIPT), '-Root', str(self.root), *args], capture_output=True,
                             text=True, check=False)
        return run.returncode, run.stdout + run.stderr

    def update(self):
        code, text = self.run_script()
        self.assertEqual(0, code, text)

    def listed(self, project):
        """(Unit, Pfad) der dpr; die dproj muss dieselben Pfade in derselben Reihenfolge nennen."""
        units = re.findall(r"^  ([\w.]+) in '([^']+)'", self.read('Tests/%s.dpr' % project), re.M)
        paths = re.findall(r'<DCCReference Include="([^"]+)"', self.read('Tests/%s.dproj' % project))
        self.assertEqual([path for _, path in units], paths)
        return units

    def test_lists_test_units_and_what_they_reach(self):
        self.update()
        self.assertEqual([
            ('Hilfe.Start', 'Support\\Hilfe.Start.pas'),
            ('Kasse', '..\\Packages\\Paket.Kasse\\Source\\Kasse\\Kasse.pas'),
            ('Kasse.Buch', '..\\Packages\\Paket.Kasse\\Source\\Kasse.Buch.pas'),
            ('Kasse.Tests', 'Kasse\\Kasse.Tests.pas'),
            ('Server', '..\\Application\\Source\\Server.pas'),
        ], self.listed('Atlas.Tests'))

    def test_plugin_project_gets_its_own_units(self):
        self.update()
        self.assertEqual(['Hilfe.Plugin', 'Kasse.Buch', 'Leiste.Tests'],
                         [name for name, _ in self.listed('Atlas.Plugin.Tests')])

    def test_names_the_frame_of_a_unit(self):
        self.write('Packages/Paket.Kasse/Source/Kasse.Buch.dfm', 'object BuchFrame: TBuchFrame\n  Left = 0\nend\n')
        self.update()
        self.assertIn("  Kasse.Buch in '..\\Packages\\Paket.Kasse\\Source\\Kasse.Buch.pas' {BuchFrame: TFrame},\r\n",
                      self.read('Tests/Atlas.Tests.dpr'))
        self.assertIn('        <DCCReference Include="..\\Packages\\Paket.Kasse\\Source\\Kasse.Buch.pas">\r\n'
                      '            <Form>BuchFrame</Form>\r\n            <FormType>dfm</FormType>\r\n'
                      '            <DesignClass>TFrame</DesignClass>\r\n        </DCCReference>\r\n',
                      self.read('Tests/Atlas.Tests.dproj'))

    def test_keeps_everything_else(self):
        self.update()
        text = self.read('Tests/Atlas.Tests.dpr')
        head, tail = (DPR % 'Atlas.Tests').replace('\n', '\r\n').split("  Veraltet in 'Weg\\Veraltet.pas',\r\n")
        self.assertTrue(text.startswith(head), text)
        self.assertTrue(text.endswith("Server.pas';" + tail.split(';', 1)[1]), text)
        project = self.read('Tests/Atlas.Tests.dproj')
        self.assertTrue(project.startswith(DPROJ.replace('\n', '\r\n').split('        <DCCReference')[0]), project)
        self.assertTrue(project.endswith('/>\r\n        <BuildConfiguration Include="Base"/>\r\n    </ItemGroup>\r\n'
                                         '</Project>\r\n'), project)
        for name in ('dpr', 'dproj'):
            raw = (self.root / ('Tests/Atlas.Tests.' + name)).read_bytes()
            self.assertTrue(raw.startswith(b'\xef\xbb\xbf'))
            self.assertEqual(raw.count(b'\n'), raw.count(b'\r\n'))

    def test_check_reports_a_stale_list_without_writing(self):
        before = self.read('Tests/Atlas.Tests.dpr')
        code, text = self.run_script('-Check')
        self.assertEqual(1, code, text)
        self.assertIn('Tests/Atlas.Tests.dpr', text)
        self.assertIn('Kasse.Buch', text)
        self.assertEqual(before, self.read('Tests/Atlas.Tests.dpr'))
        self.update()
        self.assertEqual(0, self.run_script('-Check')[0])

    def test_line_without_path_inside_the_list_is_an_error(self):
        self.write('Tests/Atlas.Tests.dpr', (DPR % 'Atlas.Tests').replace("  Kasse.Tests in", "  System.Classes,\n  Kasse.Tests in"))
        before = self.read('Tests/Atlas.Tests.dpr')
        code, text = self.run_script()
        self.assertEqual(2, code, text)
        self.assertIn('System.Classes', text)
        self.assertEqual(before, self.read('Tests/Atlas.Tests.dpr'))

    def test_two_units_of_one_name_are_an_error(self):
        self.add('Tests/Doppelt', 'Kasse.Tests')
        code, text = self.run_script()
        self.assertEqual(2, code, text)
        self.assertIn('Tests/Doppelt/Kasse.Tests.pas', text)


if __name__ == '__main__':
    unittest.main()
