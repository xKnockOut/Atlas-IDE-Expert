"""Tests für Tools/Check-TestCoverage.ps1: Testmethoden ohne [Test] (#3990), an einem kleinen Quellbaum."""

import pathlib
import shutil
import subprocess
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parents[2] / 'Check-TestCoverage.ps1'

DPROJ = '<Project><DCC_UsePackage>rtl;vcl;designide</DCC_UsePackage></Project>'

UNIT = """unit Kasse.Tests;
interface
type
%s
implementation
%s
end.
"""


@unittest.skipUnless(shutil.which('pwsh'), 'pwsh fehlt')
class SilentTestsTest(unittest.TestCase):
    def setUp(self):
        self.root = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.root)
        for folder in ('Tests', 'Packages', 'Application/Source'):
            (self.root / folder).mkdir(parents=True)
        self.write('Atlas.Tests.dpr', "program Atlas.Tests;\nuses\n  Kasse.Tests in 'Kasse.Tests.pas';\nbegin\nend.\n")
        self.write('Atlas.Plugin.Tests.dpr', 'program Atlas.Plugin.Tests;\nbegin\nend.\n')
        self.write('Atlas.Tests.dproj', DPROJ)
        self.write('Atlas.Plugin.Tests.dproj', DPROJ)

    def write(self, name, text):
        (self.root / 'Tests' / name).write_text(text, encoding='utf-8')

    def silent(self, declarations, bodies=''):
        """Gemeldete Methoden (Klasse.Methode) der Unit mit diesen Deklarationen und Rümpfen."""
        self.write('Kasse.Tests.pas', UNIT % (declarations, bodies))
        run = subprocess.run(['pwsh', '-NoProfile', str(SCRIPT), '-Root', str(self.root)], capture_output=True,
                             text=True, check=False)
        found = [line.split(': ')[1].split(' ')[0] for line in run.stdout.splitlines() if 'hat kein [Test]' in line]
        self.assertEqual(1 if found else 0, run.returncode, run.stdout + run.stderr)
        return found

    def test_marked_and_called_methods_are_fine(self):
        self.assertEqual([], self.silent(
            '  [TestFixture]\n  TKasse = class\n  private\n    procedure Hilfe;\n  public\n    [Setup]\n'
            '    procedure Vorher;\n    [Test]\n    procedure Bucht;\n    [TestCase(\'A\', \'1]\')]\n'
            '    procedure Fall(AWert: Integer);\n    [Test,\n      Category(\'Benchmark\')]\n    procedure Schnell;\n'
            '    procedure Oeffne;\n    procedure Fertig; override;\n  end;\n  TOhne = class\n  public\n'
            '    procedure Frei;\n  end;',
            'procedure TKasse.Oeffne;\nbegin\nend;\nprocedure TKasse.Bucht;\nbegin\n  Oeffne;\nend;'))

    def test_method_without_test_is_named(self):
        self.assertEqual(['TKasse.Bucht'], self.silent(
            '  [TestFixture]\n  TKasse = class\n  public\n    // Bucht prüft die Kasse\n    procedure Bucht;\n  end;',
            'procedure TKasse.Bucht;\nbegin\nend;'))

    def test_other_attributes_do_not_count(self):
        self.assertEqual(['TKasse.Schnell', 'TKasse.Danach'], sorted(self.silent(
            "  [Category('X'), TestFixture]\n  TKasse = class\n    [Category('Benchmark')]\n    procedure Schnell;\n"
            '    [Test] procedure Bucht;\n    procedure Danach(AWert: Integer);\n  end;'), reverse=True))

    def test_record_inside_and_same_name_in_second_fixture(self):
        self.assertEqual(['TErste.Bucht', 'TZweite.Bucht'], self.silent(
            '  TVorab = class;\n  [TestFixture]\n  TErste = class\n  private type\n    TPaar = record\n      A: Integer;\n'
            '    end;\n  public\n    procedure Bucht;\n  end;\n  TZweite = class\n    procedure Bucht;\n  end;',
            'procedure TErste.Bucht;\nbegin\nend;\nprocedure TZweite.Bucht;\nbegin\nend;\n'
            'initialization\n  TDUnitX.RegisterTestFixture(TZweite);'))


if __name__ == '__main__':
    unittest.main()
