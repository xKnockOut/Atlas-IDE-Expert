unit Core.Linter.Changes.Tests;

// Tests für die Auswahl nach Versionsverwaltung im Linter-Modus (#157, #3990) mit echtem git: --changed prüft nur
// geänderte Dateien (auch über eine geänderte Include-Datei), --changed-lines nur Treffer in geänderten Zeilen, beim
// Prüfen, bei der Sammelkorrektur und bei der Formatprüfung; Begleitänderungen (coChange) brauchen die Basis. Fehlt
// git, enden die Tests ohne Prüfung. Die Auswertung der git-Ausgabe prüft Core.VersionControlChanges.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterChangesTests = class
  private
    FFolder: string;
    FOutput: string;
    /// <summary>APPDATA vor dem Test: Setup lenkt es um, damit die globale settings.json des Benutzers nicht gilt.
    /// </summary>
    FAppData: string;
    function Path(const AName: string): string;
    procedure WriteFile(const AName, AText: string);
    function Run(const AArgs: TArray<string>): Integer;
    function RunChanged(const AArgs: TArray<string>): Integer;
    /// <summary>Wie RunChanged, aber nur für den Unterordner Sub.</summary>
    function RunSub(const AArgs: TArray<string>): Integer;
    /// <summary>Repository mit Sub/B.pas, README.md und Begleitänderungen zu beiden, danach beide geändert; False ohne
    /// git.</summary>
    function PrepareCoChange: Boolean;
    /// <summary>Übernimmt alle Dateien von FFolder in ein neues git-Repository; False ohne git.</summary>
    function CommitAll: Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Nur die geänderte Datei wird geprüft; ohne --include-uncommitted zählt die Arbeitskopie nicht.
    /// </summary>
    [Test]
    procedure ChangedChecksOnlyModifiedFiles;
    /// <summary>--changed-lines lässt nur Treffer in geänderten Zeilen stehen.</summary>
    [Test]
    procedure ChangedLinesKeepFindingsOfChangedLines;
    /// <summary>--changed-lines findet dieselben Treffer mit diff.mnemonicPrefix und diff.noprefix in der
    /// git-Konfiguration und in einem Ordner mit Leerzeichen.</summary>
    [Test]
    procedure ChangedLinesIgnoreUserDiffConfig;
    /// <summary>Über eine Verknüpfung auf das Repository findet --changed dieselben Dateien.</summary>
    [Test]
    procedure ChangedThroughLinkFindsTheSameFiles;
    /// <summary>Eine geänderte Include-Datei wählt die Unit, die sie einbindet.</summary>
    [Test]
    procedure ChangedIncludeSelectsItsUnit;
    /// <summary>--fix mit --changed-lines korrigiert nur Treffer in geänderten Zeilen.</summary>
    [Test]
    procedure FixWithChangedLinesTouchesOnlyChangedLines;
    /// <summary>--format-check mit --changed-lines meldet nur Abweichungen in geänderten Zeilen.</summary>
    [Test]
    procedure FormatCheckWithChangedLinesIgnoresOldDeviations;
    /// <summary>Treffer zählen nach ihrer ersten Zeile; ohne geänderte Zeile bleibt keiner (#2585).</summary>
    [Test]
    procedure FindingsAreKeptByTheirFirstLine;
    /// <summary>Mit Basis meldet coChange die fehlende Begleitänderung, ohne Basis prüft es nicht.</summary>
    [Test]
    procedure CoChangeNeedsBase;
    /// <summary>coChange achtet auf --units und das Prüfziel und zählt auch dann nicht zum Exit-Code.</summary>
    [Test]
    procedure CoChangeRespectsUnitsAndTarget;
    /// <summary>Eine schon geprüfte Datei bekommt den Befund dazu, keinen zweiten Eintrag; ihr Pfad gilt ab dem
    /// geprüften Ordner.</summary>
    [Test]
    procedure CoChangeJoinsTheCheckedFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.Files,
  Atlas.Common.Findings.Contract,
  Atlas.Common.History.ChangedFiles,
  Atlas.Tests.Files,
  Atlas.VersionControl.Repository.Contract,
  Core.CommandLine,
  Core.Linter.Changes,
  Core.VersionControl.TestSupport,
  Core.VersionControlChanges,
  Shell.Composition.Platform,
  Shell.Linter;

const
  /// <summary>Nach der Zeile "unit": unconditional-recursion (Fehler) in Zeile 4, empty-except in Zeile 8,
  /// with-statement in Zeile 13.</summary>
  cTwoFindings = 'interface'#10'implementation'#10'procedure P;'#10'begin'#10'  try'#10'    P;'#10'  except'#10 +
    '  end;'#10'end;'#10'procedure Q;'#10'begin'#10'  with TObject.Create do Free;'#10'end;'#10'end.'#10;
  cWithLine = '  with TObject.Create do Free;';
  /// <summary>Zweimal redundant-assigned-free (sichere Korrektur), in Zeile 15 und 21.</summary>
  cTwoFixes = 'unit Weg;'#10#10'interface'#10#10'uses'#10'  System.Classes;'#10#10 +
    'procedure Frei(AList: TStringList);'#10'procedure Los(AList: TStringList);'#10#10'implementation'#10#10 +
    'procedure Frei(AList: TStringList);'#10'begin'#10'  if Assigned(AList) then'#10'    AList.Free;'#10'end;'#10#10 +
    'procedure Los(AList: TStringList);'#10'begin'#10'  if Assigned(AList) then'#10'    AList.Free;'#10'end;'#10#10 +
    'end.'#10;
  /// <summary>Zeile 6 ist um ein Zeichen zu weit eingerückt, Zeile 7 richtig.</summary>
  cIndented = 'unit Schief;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10'   P;'#10'  P;'#10 +
    'end;'#10'end.'#10;

{ TLinterChangesTests }

function TLinterChangesTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
end;

procedure TLinterChangesTests.WriteFile(const AName, AText: string);
begin
  TFile.WriteAllText(Path(AName), AText);
end;

function TLinterChangesTests.Run(const AArgs: TArray<string>): Integer;
begin
  if TFile.Exists(FOutput) then
  begin
    TFile.Delete(FOutput);
  end;
  Result := TLinterShell.Run(TCommandLineOptions.Parse(['--check', FFolder] + AArgs + ['--output', FOutput,
    '--no-index']));
end;

function TLinterChangesTests.RunChanged(const AArgs: TArray<string>): Integer;
begin
  Result := Run(['--changed', 'HEAD', '--include-uncommitted'] + AArgs);
end;

function TLinterChangesTests.RunSub(const AArgs: TArray<string>): Integer;
begin
  Result := TLinterShell.Run(TCommandLineOptions.Parse(['--check', Path('Sub'), '--changed', 'HEAD',
    '--include-uncommitted', '--no-index', '--output', FOutput] + AArgs));
end;

function TLinterChangesTests.PrepareCoChange: Boolean;
begin
  ForceDirectories(Path('Sub'));
  WriteFile('Sub/B.pas', 'unit B;'#10 + cTwoFindings);
  WriteFile('README.md', 'Lies mich'#10);
  WriteFile('atlas.json', '{"coChange":[{"when":"Sub/*.pas","then":"NOTES.md"},' +
    '{"when":"README.md","then":"README_DE.md"}]}');
  Result := CommitAll;
  WriteFile('Sub/B.pas', 'unit B;'#10 + StringReplace(cTwoFindings, cWithLine, cWithLine + ' // neu', []));
  WriteFile('README.md', 'Lies mich, neu'#10);
end;

function TLinterChangesTests.CommitAll: Boolean;
var
  mGit: string;
  mRunner: IAtlasVcsRunner;
begin
  mGit := TVcsChanges.ToolFor(TAtlasVcsKind.Git, '');
  Result := mGit <> '';
  if not Result then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  InitGit(mRunner, mGit, FFolder, 'Atlas Test');
  Exec(mRunner, mGit, ['add', '-A'], FFolder);
  Exec(mRunner, mGit, ['commit', '-q', '-m', 'Start'], FFolder);
end;

procedure TLinterChangesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Changes-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
  // Außerhalb des Repositorys: Die Ausgabedatei soll nicht als Änderung zählen.
  FOutput := FFolder + '-ergebnis.txt';
  FAppData := RedirectAppData(FFolder + '-appdata');
end;

procedure TLinterChangesTests.TearDown;
begin
  EndLinterRun(FFolder, FOutput, FAppData);
end;

procedure TLinterChangesTests.ChangedChecksOnlyModifiedFiles;
var
  mText: string;
begin
  WriteFile('A.pas', 'unit A;'#10 + cTwoFindings);
  WriteFile('B.pas', 'unit B;'#10 + cTwoFindings);
  // Ohne git keine Prüfung. Exit statt Assert.Pass: Der Leckmonitor zählte die Meldung als Leck.
  if not CommitAll then
  begin
    Exit;
  end;
  WriteFile('B.pas', 'unit B;'#10 + StringReplace(cTwoFindings, cWithLine, cWithLine + ' // neu', []));
  Assert.AreEqual(1, RunChanged([]));
  mText := TTestData.TextOrEmpty(FOutput);
  Assert.Contains(mText, 'B.pas(8,');
  Assert.Contains(mText, 'B.pas(13,');
  Assert.DoesNotContain(mText, 'A.pas');
  // Gegenüber HEAD ohne die Arbeitskopie ist nichts geändert.
  Assert.AreEqual(0, Run(['--changed', 'HEAD']));
  Assert.DoesNotContain(TTestData.TextOrEmpty(FOutput), 'B.pas');
end;

procedure TLinterChangesTests.ChangedLinesKeepFindingsOfChangedLines;
var
  mText: string;
begin
  WriteFile('B.pas', 'unit B;'#10 + cTwoFindings);
  if not CommitAll then
  begin
    Exit;
  end;
  WriteFile('B.pas', 'unit B;'#10 + StringReplace(cTwoFindings, cWithLine, cWithLine + ' // neu', []));
  Assert.AreEqual(0, RunChanged(['--changed-lines']));
  mText := TTestData.TextOrEmpty(FOutput);
  Assert.Contains(mText, 'B.pas(13,3)');
  Assert.Contains(mText, 'with-statement');
  Assert.DoesNotContain(mText, 'empty-except');
  Assert.DoesNotContain(mText, 'B.pas(8,');
  Assert.DoesNotContain(mText, 'B.pas(4,');
end;

procedure TLinterChangesTests.ChangedLinesIgnoreUserDiffConfig;
var
  mGit, mSetting: string;
  mRunner: IAtlasVcsRunner;
begin
  ForceDirectories(Path('Meine Units'));
  WriteFile('Meine Units/B.pas', 'unit B;'#10 + cTwoFindings);
  if not CommitAll then
  begin
    Exit;
  end;
  mGit := TVcsChanges.ToolFor(TAtlasVcsKind.Git, '');
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  WriteFile('Meine Units/B.pas', 'unit B;'#10 + StringReplace(cTwoFindings, cWithLine, cWithLine + ' // neu', []));
  for mSetting in TArray<string>.Create('atlas.test', 'diff.mnemonicPrefix', 'diff.noprefix') do
  begin
    Exec(mRunner, mGit, ['config', mSetting, 'true'], FFolder);
    Assert.AreEqual(0, RunChanged(['--changed-lines']), mSetting);
    Assert.Contains(TTestData.TextOrEmpty(FOutput), 'B.pas(13,3)', mSetting);
  end;
end;

procedure TLinterChangesTests.ChangedThroughLinkFindsTheSameFiles;
var
  mLink: string;
begin
  WriteFile('B.pas', 'unit B;'#10 + cTwoFindings);
  if not CommitAll then
  begin
    Exit;
  end;
  WriteFile('B.pas', 'unit B;'#10 + StringReplace(cTwoFindings, cWithLine, cWithLine + ' // neu', []));
  mLink := TPath.Combine(FFolder + '-links', 'x');
  TDirectory.CreateDirectory(FFolder + '-links');
  try
    if not FileCreateSymLink(mLink, FFolder) then
    begin
      // Ohne das Recht, Verknüpfungen anzulegen (Windows ohne Entwicklermodus), gibt es hier nichts zu prüfen.
      Assert.IsFalse(TDirectory.Exists(mLink), 'keine Verknüpfung angelegt');
      Exit;
    end;
    Assert.AreEqual(1, TLinterShell.Run(TCommandLineOptions.Parse(['--check', mLink, '--changed', 'HEAD',
      '--include-uncommitted', '--output', FOutput, '--no-index'])));
    Assert.Contains(TTestData.TextOrEmpty(FOutput), 'B.pas(13,');
  finally
    // Löscht nur die Verknüpfung, nicht den Ordner dahinter.
    TTextFiles.DeleteFolder(FFolder + '-links');
  end;
end;

procedure TLinterChangesTests.ChangedIncludeSelectsItsUnit;
var
  mText: string;
begin
  WriteFile('A.pas', 'unit A;'#10'interface'#10'implementation'#10'{$I Teil.inc}'#10'procedure Q;'#10'begin'#10 +
    cWithLine + #10'end;'#10'end.'#10);
  WriteFile('B.pas', 'unit B;'#10 + cTwoFindings);
  WriteFile('Teil.inc', '// Teil'#10);
  if not CommitAll then
  begin
    Exit;
  end;
  WriteFile('Teil.inc', '// Teil, geändert'#10);
  Assert.AreEqual(0, RunChanged([]));
  mText := TTestData.TextOrEmpty(FOutput);
  Assert.Contains(mText, 'A.pas(7,3)');
  Assert.DoesNotContain(mText, 'B.pas');
end;

procedure TLinterChangesTests.FixWithChangedLinesTouchesOnlyChangedLines;
var
  mText: string;
begin
  WriteFile('Weg.pas', cTwoFixes);
  if not CommitAll then
  begin
    Exit;
  end;
  // Geändert nur durch ein Leerzeichen: Mit einem Kommentar in der Anweisung meldet die Regel ohne Korrektur (#4524).
  WriteFile('Weg.pas', StringReplace(cTwoFixes, 'procedure Los(AList: TStringList);'#10'begin'#10 +
    '  if Assigned(AList) then', 'procedure Los(AList: TStringList);'#10'begin'#10'  if  Assigned(AList) then',
    []));
  Assert.AreEqual(0, RunChanged(['--changed-lines', '--fix', 'redundant-assigned-free', '--fix-dry-run']));
  mText := TTestData.TextOrEmpty(FOutput).Replace(#13#10, #10);
  Assert.Contains(mText, '-  if  Assigned(AList) then');
  // Die unveränderte Stelle in Frei bleibt.
  Assert.DoesNotContain(mText, #10'-  if Assigned(AList) then'#10);
  // Ohne --changed-lines korrigiert die Sammelkorrektur beide Stellen.
  Assert.AreEqual(0, RunChanged(['--fix', 'redundant-assigned-free', '--fix-dry-run']));
  Assert.Contains(TTestData.TextOrEmpty(FOutput).Replace(#13#10, #10), #10'-  if Assigned(AList) then'#10);
end;

procedure TLinterChangesTests.FormatCheckWithChangedLinesIgnoresOldDeviations;
var
  mText: string;
begin
  WriteFile('Schief.pas', cIndented);
  if not CommitAll then
  begin
    Exit;
  end;
  // Geändert ist nur die richtig eingerückte Zeile 7: Die alte Abweichung in Zeile 6 zählt nicht.
  WriteFile('Schief.pas', StringReplace(cIndented, #10'  P;'#10, #10'  P; // neu'#10, []));
  Assert.AreEqual(0, RunChanged(['--changed-lines', '--format-check']));
  // Ohne --changed-lines prüft die Formatprüfung die ganze geänderte Datei.
  Assert.AreEqual(1, RunChanged(['--format-check']));
  // Jetzt ist auch Zeile 7 falsch eingerückt: nur sie wird gemeldet.
  WriteFile('Schief.pas', StringReplace(cIndented, #10'  P;'#10, #10'    P; // neu'#10, []));
  Assert.AreEqual(1, RunChanged(['--changed-lines', '--format-check']));
  mText := TTestData.TextOrEmpty(FOutput);
  Assert.Contains(mText, ' 7:');
  Assert.DoesNotContain(mText, ' 6:');
end;

procedure TLinterChangesTests.FindingsAreKeptByTheirFirstLine;
var
  mFindings, mKept: TArray<TRuleFinding>;
begin
  SetLength(mFindings, 2);
  mFindings[0].Range.StartPos.Line := 1;
  mFindings[0].Range.EndPos.Line := 3;
  mFindings[1].Range.StartPos.Line := 2;
  mFindings[1].Range.EndPos.Line := 2;
  mKept := TLinterChanges.InLines(mFindings, TChangedFiles.LinesBetween('A.pas', 'a'#10'b'#10'c', 'a'#10'b'#10'neu'));
  Assert.AreEqual(1, Integer(Length(mKept)));
  Assert.AreEqual(2, mKept[0].Range.StartPos.Line);
  Assert.AreEqual(0, Integer(Length(TLinterChanges.InLines(mFindings, Default(TChangedLines)))));
end;

procedure TLinterChangesTests.CoChangeNeedsBase;
begin
  WriteFile('B.pas', 'unit B;'#10'interface'#10'implementation'#10'end.'#10);
  WriteFile('NOTES.md', 'Notizen'#10);
  WriteFile('atlas.json', '{"coChange":[{"when":"B.pas","then":["NOTES.md"],"why":"Notizen"}]}');
  if not CommitAll then
  begin
    Exit;
  end;
  WriteFile('B.pas', 'unit B;'#10'interface'#10'implementation'#10'// geändert'#10'end.'#10);
  // co-change-missing ist eine Warnung: Exit-Code 0 nach --fail-on error.
  Assert.AreEqual(0, RunChanged(['--format', 'json']));
  Assert.Contains(TTestData.TextOrEmpty(FOutput), '"rule":"co-change-missing"');
  // Mit der Begleitänderung ist alles in Ordnung.
  WriteFile('NOTES.md', 'Notizen, ergänzt'#10);
  Assert.AreEqual(0, RunChanged(['--format', 'json']));
  Assert.DoesNotContain(TTestData.TextOrEmpty(FOutput), 'co-change-missing');
  // Ohne Basis gibt es keinen Vergleich und keinen Treffer (Hinweis auf stderr).
  WriteFile('NOTES.md', 'Notizen'#10);
  Assert.AreEqual(0, Run(['--format', 'json']));
  Assert.DoesNotContain(TTestData.TextOrEmpty(FOutput), 'co-change-missing');
end;

procedure TLinterChangesTests.CoChangeRespectsUnitsAndTarget;
var
  mText: string;
begin
  if not PrepareCoChange then
  begin
    Exit;
  end;
  Assert.AreEqual(0, RunChanged(['--units', 'Andere', '--fail-on', 'warning']), '--units ohne die Dateien');
  Assert.DoesNotContain(TTestData.TextOrEmpty(FOutput), 'co-change-missing');
  RunChanged(['--units', 'B']);
  mText := TTestData.TextOrEmpty(FOutput);
  Assert.Contains(mText, 'co-change-missing');
  Assert.DoesNotContain(mText, 'README.md changed');
  Assert.DoesNotContain(mText, 'README.md geändert');
  RunSub([]);
  mText := TTestData.TextOrEmpty(FOutput);
  Assert.Contains(mText, 'co-change-missing');
  Assert.DoesNotContain(mText, 'README.md(', 'außerhalb des Prüfziels');
end;

procedure TLinterChangesTests.CoChangeJoinsTheCheckedFile;
var
  mText: string;
begin
  if not PrepareCoChange then
  begin
    Exit;
  end;
  RunSub(['--format', 'json']);
  mText := TTestData.TextOrEmpty(FOutput);
  Assert.Contains(mText, '"files":[{"path":"B.pas","findings":[{', 'Pfad ab dem geprüften Ordner');
  Assert.Contains(mText, '"rule":"co-change-missing"');
  Assert.Contains(mText, '"summary":{"files":1,', 'ein Eintrag je Datei');
  RunSub(['--format', 'junit', '--fail-on', 'warning']);
  Assert.DoesNotContain(TTestData.TextOrEmpty(FOutput), 'classname="files"', 'nicht zugleich bestanden');
  RunSub(['--format', 'sarif']);
  Assert.Contains(TTestData.TextOrEmpty(FOutput), '"ruleId":"co-change-missing"', 'neben Treffern mit Fingerabdruck');
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterChangesTests);

end.
