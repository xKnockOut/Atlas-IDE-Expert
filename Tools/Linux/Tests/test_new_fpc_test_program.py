"""Tests für Tools/Linux/New-FpcTestProgram.py (Aufruf: python -m unittest discover Tools/Linux/Tests)."""
import os
import subprocess
import sys
import tempfile
import unittest

_SCRIPT = os.path.join(os.path.dirname(__file__), '..', 'New-FpcTestProgram.py')

UNIT = """unit Demo.Tests;

interface

type
  [TestFixture]
  TDemoTests = class
  public
    [Setup]
    procedure Prepare;
    [Test]
    procedure Works;
    [TestCase('Zwei', '2,Zwei')]
    procedure Counts(AValue: Integer; const AName: string);
    [Test]
    [Category('Benchmark')]
    procedure Slow;
  end;

implementation

end.
"""


def generate(env=None, unit=UNIT):
    """Erzeugt das Programm für eine Testunit Demo.Tests; liefert (Ordner, Rückgabecode)."""
    repo = tempfile.mkdtemp()
    out = tempfile.mkdtemp()
    with open(os.path.join(repo, 'Demo.Tests.pas'), 'w', encoding='utf-8') as f:
        f.write(unit)
    with open(os.path.join(repo, 'List.txt'), 'w', encoding='utf-8') as f:
        f.write('# Kommentar\nDemo.Tests\n')
    run_env = dict(os.environ)
    run_env.pop('ATLAS_FPC_SKIP_CATEGORIES', None)
    run_env.update(env or {})
    result = subprocess.run([sys.executable, '-I', _SCRIPT, repo, os.path.join(out, 'Prog.dpr'),
                             os.path.join(repo, 'List.txt')], env=run_env, capture_output=True, text=True)
    return out, result


def read(directory, name):
    with open(os.path.join(directory, name), encoding='utf-8') as f:
        return f.read()


class NewFpcTestProgramTests(unittest.TestCase):
    def test_program_calls_every_part_with_the_argument(self):
        out, result = generate()
        self.assertEqual(result.returncode, 0, result.stderr)
        program = read(out, 'Prog.dpr')
        self.assertIn('AtlasFpcTestsPart0.Run(ParamStr(1));', program)
        self.assertIn('Demo.Tests', program)
        self.assertIn('Atlas.Common.Localization.Texts', program)

    def test_program_compares_strings_with_case_before_the_tests(self):
        # Wie Atlas.Tests.dpr (#4046): Assert.AreEqual(string, string) vergleicht sonst ohne Groß-/Kleinschreibung.
        out, result = generate()
        self.assertEqual(result.returncode, 0, result.stderr)
        program = read(out, 'Prog.dpr')
        self.assertIn('Assert.IgnoreCaseDefault := False;', program)
        self.assertLess(program.index('Assert.IgnoreCaseDefault := False;'), program.index('AtlasFpcTestsPart0.Run('))

    def test_part_has_one_procedure_per_test_and_resets_the_language(self):
        out, _ = generate()
        part = read(out, 'AtlasFpcTestsPart0.pas')
        # Works, Counts[Zwei], Slow
        self.assertEqual(part.count('procedure T'), 3)
        self.assertEqual(part.count('TAtlasLocale.Use(TTextLanguage.German);'), 3)
        self.assertIn('F: Demo.Tests.TDemoTests;', part)
        self.assertIn('F.Counts(2, \'Zwei\');', part)
        self.assertIn("if Wanted(AOnly, 'Demo.Tests') then T1;", part)

    def test_skipped_category_leaves_out_its_tests(self):
        out, _ = generate({'ATLAS_FPC_SKIP_CATEGORIES': 'Benchmark'})
        self.assertEqual(read(out, 'AtlasFpcTestsPart0.pas').count('procedure T'), 2)

    def test_end_in_doc_comment_does_not_end_the_class(self):
        # Beispielcode in einer <summary> ("begin … end;") schnitt die Klasse früher ab: Ihre Tests fehlten.
        unit = UNIT.replace('    [Test]\n    procedure Works;',
                            '    /// <summary>Rümpfe wie begin … end; {$ELSE} zählen nicht.</summary>\n'
                            '    [Test]\n    procedure Works;')
        out, _ = generate(unit=unit)
        self.assertEqual(read(out, 'AtlasFpcTestsPart0.pas').count('procedure T'), 3)

    def test_counts_unit_selects_units_by_name_list(self):
        out, _ = generate()
        counts = read(out, 'AtlasFpcTestsCounts.pas')
        self.assertIn('function Wanted(const AOnly, AUnit: string): Boolean;', counts)
        self.assertIn("',' + LowerCase(AUnit) + ','", counts)

    def test_missing_test_unit_fails(self):
        repo = tempfile.mkdtemp()
        with open(os.path.join(repo, 'List.txt'), 'w', encoding='utf-8') as f:
            f.write('Nope.Tests\n')
        result = subprocess.run([sys.executable, '-I', _SCRIPT, repo, os.path.join(repo, 'P.dpr'),
                                 os.path.join(repo, 'List.txt')], capture_output=True, text=True)
        self.assertEqual(result.returncode, 2)
        self.assertIn('Nope.Tests', result.stderr)


if __name__ == '__main__':
    unittest.main()
