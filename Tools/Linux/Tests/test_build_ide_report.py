"""Tests für den Textbericht von Tools/Build-Ide.ps1. Das Skript selbst braucht Windows und RAD Studio; geprüft wird
die Funktion, die aus den Schritten die Zeilen macht (über den Syntaxbaum aus dem Skript geholt)."""
import json
import os
import shutil
import subprocess
import unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'Build-Ide.ps1')
# Wie im Skript bricht jeder Fehler ab (ErrorActionPreference Stop).
PROBE = '''
$ErrorActionPreference = 'Stop'
$Tree = [Management.Automation.Language.Parser]::ParseFile($env:SCRIPT, [ref] $null, [ref] $null)
$Function = $Tree.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and
    $n.Name -eq 'Get-StepLines' }, $true)
Invoke-Expression $Function.Extent.Text
Get-StepLines @($env:STEPS | ConvertFrom-Json)
'''


@unittest.skipUnless(shutil.which('pwsh'), 'pwsh fehlt')
class StepLinesTests(unittest.TestCase):
    def lines(self, *steps):
        env = dict(os.environ, SCRIPT=SCRIPT, STEPS=json.dumps(steps))
        run = subprocess.run(['pwsh', '-NoProfile', '-Command', PROBE], env=env, capture_output=True, text=True,
                             encoding='utf-8', check=False)
        self.assertEqual(0, run.returncode, run.stdout + run.stderr)
        return run.stdout.splitlines()

    def test_messages_name_file_line_and_code(self):
        self.assertEqual(['  [error] A.pas(7): E2003 Undeclared identifier'], self.lines(
            {'project': 'A.dproj', 'ok': False, 'messages': [{'severity': 'error', 'file': '/src/A.pas', 'line': 7,
                                                              'code': 'E2003', 'text': 'Undeclared identifier'}]}))

    def test_project_without_messages_does_not_end_the_report(self):
        # Abgelehnter Auftrag (reason) und ausgelassenes Projekt (skipped) haben keine Meldungen.
        self.assertEqual(['  A.dproj: Projekt nicht offen', '  B.dproj: ausgelassen, A.dproj ist nicht gebaut',
                          '  [hint] C.pas(1): H2077 Value never used'], self.lines(
            {'project': 'A.dproj', 'ok': False, 'reason': 'Projekt nicht offen'},
            {'project': 'B.dproj', 'ok': False, 'skipped': '/src/A.dproj'},
            {'project': 'C.dproj', 'ok': True, 'messages': [{'severity': 'hint', 'file': 'C.pas', 'line': 1,
                                                             'code': 'H2077', 'text': 'Value never used'}]}))

    def test_message_without_file(self):
        # Meldungen des Linkers oder der IDE nennen keine Datei.
        self.assertEqual(['  [fatal] (0): F2084 Internal Error'], self.lines(
            {'project': 'A.dproj', 'ok': False, 'messages': [{'severity': 'fatal', 'file': '', 'line': 0,
                                                              'code': 'F2084', 'text': 'Internal Error'}]}))


if __name__ == '__main__':
    unittest.main()
