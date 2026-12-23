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

    def test_program_seeds_random_per_process_before_the_tests(self):
        # Viele Tests bilden Namen von Arbeitsordnern mit Random. Randomize zählt unter Linux Sekunden: Ohne die
        # Prozessnummer hätten zwei zugleich gestartete Läufe trotzdem dieselben Ordner.
        out, _ = generate()
        program = read(out, 'Prog.dpr')
        self.assertLess(program.index('  Randomize;'), program.index('RandSeed := RandSeed xor'))
        self.assertIn('GetProcessID', program)
        self.assertLess(program.index('RandSeed := RandSeed xor'), program.index('AtlasFpcTestsPart0.Run('))

    def test_part_has_one_procedure_per_test_and_resets_the_language(self):
        out, _ = generate()
        part = read(out, 'AtlasFpcTestsPart0.pas')
        # Works, Counts[Zwei], Slow
        self.assertEqual(part.count('procedure T'), 3)
        self.assertEqual(part.count('TAtlasLocale.Use(TTextLanguage.German);'), 3)
        self.assertIn('F1: Demo.Tests.TDemoTests;', part)
        self.assertIn('F1.Counts(2, \'Zwei\');', part)
        self.assertIn("if Wanted(AOnly, 'Demo.Tests') then T1;", part)

    def test_all_tests_of_a_class_share_one_instance(self):
        # Wie DUnitX: Ein Feld, das kein Setup zurücksetzt, trägt den Stand des vorigen Tests. Mit einer Instanz je
        # Test bliebe die Abhängigkeit unter FPC unbemerkt und der Lauf unter Delphi rot.
        out, _ = generate()
        part = read(out, 'AtlasFpcTestsPart0.pas')
        self.assertEqual(part.count('F1 := Demo.Tests.TDemoTests.Create;'), 3)
        self.assertEqual(part.count('if F1 = nil then'), 3)
        # Freigabe erst nach dem letzten Test der Klasse.
        self.assertEqual(part.count('FreeAndNil(F1)'), 1)
        self.assertLess(part.index('then T3;'), part.index('FreeAndNil(F1)'))

    def test_a_class_is_not_split_between_parts(self):
        tests = ''.join('    [Test]\n    procedure T%d;\n' % n for n in range(400))
        other = UNIT.replace('TDemoTests', 'TOtherTests').replace('  end;\n', tests + '  end;\n')
        fixture = other[other.index('  [TestFixture]'):other.index('implementation')]
        unit = UNIT.replace('  end;\n', tests + '  end;\n').replace('implementation', fixture + 'implementation')
        out, result = generate(unit=unit)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(read(out, 'AtlasFpcTestsPart0.pas').count('procedure T'), 403)
        self.assertEqual(read(out, 'AtlasFpcTestsPart1.pas').count('procedure T'), 403)

    def test_wrapped_parameter_list_and_attribute_are_read_to_their_end(self):
        unit = UNIT.replace('    procedure Counts(AValue: Integer; const AName: string);',
                            '    [TestCase(\'Drei\',\n'
                            '      \'3,Drei\')]\n'
                            '    procedure Counts(AValue: Integer; // Anzahl\n'
                            '      const AName: string);')
        out, result = generate(unit=unit)
        self.assertEqual(result.returncode, 0, result.stderr)
        part = read(out, 'AtlasFpcTestsPart0.pas')
        self.assertIn("F1.Counts(2, 'Zwei');", part)
        self.assertIn("F1.Counts(3, 'Drei');", part)
        self.assertEqual(part.count('procedure T'), 4)

    def test_test_attribute_without_call_fails(self):
        # Je Fall fehlte der Test früher ohne Meldung.
        cases = {
            'Parameter ohne TestCase': ('procedure Works;', 'procedure Works(AValue: Integer);', 'TDemoTests.Works'),
            'Attribut vor einem Feld': ('procedure Works;', 'Works: Integer;', 'TDemoTests'),
            'Klasse nicht erkannt': ('[TestFixture]\n', '[TestFixture]\n  // Grund\n', 'Demo.Tests'),
        }
        for name, (old, new, expected) in cases.items():
            with self.subTest(name):
                _, result = generate(unit=UNIT.replace(old, new))
                self.assertEqual(result.returncode, 2, result.stderr)
                self.assertIn(expected, result.stderr)

    def test_ignored_and_commented_tests_are_no_error(self):
        unit = UNIT.replace('    [Test]\n    procedure Works;',
                            '    [Test]\n    [Ignore(\'Grund\')]\n    procedure Works(AValue: Integer);\n'
                            '    // [Test]\n    // procedure Later;\n')
        out, result = generate(unit=unit)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(read(out, 'AtlasFpcTestsPart0.pas').count('procedure T'), 2)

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
