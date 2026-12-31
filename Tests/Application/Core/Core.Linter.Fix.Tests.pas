unit Core.Linter.Fix.Tests;

// Tests für die Sammelkorrektur über die Kommandozeile (--fix, #1352): schreibt die Datei in ihrer Kodierung,
// lässt sie mit --fix-dry-run unberührt und gibt den Diff aus, lässt Treffer der Baseline stehen, lehnt
// unverträgliche Modi ab und richtet den Exit-Code nach den verbliebenen Treffern (#3990). Die Prüffunktion je
// Datei prüft Core.Linter.Parts.Tests, die Regelseite Rules.Internals.BulkFixRules.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterFixTests = class
  private
    FFolder: string;
    FOutput: string;
    /// <summary>APPDATA vor dem Test: Setup lenkt es um, damit die globale settings.json des Benutzers nicht gilt.
    /// </summary>
    FAppData: string;
    function Path(const AName: string): string;
    function Run(const AArgs: TArray<string>): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die Korrektur landet in der Datei, Kodierung und Zeilenenden bleiben.</summary>
    [Test]
    procedure FixWritesFileInItsEncoding;
    /// <summary>--fix-dry-run ändert nichts und schreibt den vereinigten Diff in die Ausgabe.</summary>
    [Test]
    procedure DryRunKeepsFileAndWritesDiff;
    /// <summary>Ohne korrigierbare Treffer bleibt die Datei gleich und die Ausgabe des Probelaufs leer.</summary>
    [Test]
    procedure DryRunWithoutFindingsWritesNothing;
    /// <summary>Treffer, die nach der Korrektur bleiben, bestimmen den Exit-Code; --fail-on never gibt 0.</summary>
    [Test]
    procedure RemainingFindingsGiveExitCode;
    /// <summary>Eine nicht lesbare Datei ergibt wie bei --check Exit-Code 3 (#4585).</summary>
    [Test]
    procedure UnreadableFileFailsTheRun;
    /// <summary>Treffer der Baseline bleiben unberührt.</summary>
    [Test]
    procedure BaselineFindingsStay;
    /// <summary>Fehlt die angegebene Baseline, bricht die Korrektur mit 3 ab und schreibt nichts.</summary>
    [Test]
    procedure MissingBaselineFails;
    /// <summary>--fix mit einem Auswertungsmodus oder ohne vorhandenes Ziel gibt 3 und schreibt nichts.</summary>
    [Test]
    procedure ConflictsAndMissingTargetFail;
    /// <summary>Nur die genannte Regel wird korrigiert, Treffer anderer Regeln bleiben im Text.</summary>
    [Test]
    procedure OnlyNamedRuleIsFixed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.Files,
  Atlas.Tests.TempFolder,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Projects.ConditionalSymbols,
  Core.CommandLine,
  Core.VersionControl.TestSupport,
  Core.Workspace.Listings,
  Shell.Linter;

const
  cRule = 'redundant-assigned-free';
  /// <summary>Ein Treffer von redundant-assigned-free (sichere Korrektur) mit Umlaut im Kommentar.</summary>
  cFixableUnit = 'unit Weg;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure Frei(AList: TStringList);'#13#10'begin'#13#10 +
    '  // Größe egal'#13#10'  if Assigned(AList) then'#13#10'    AList.Free;'#13#10'end;'#13#10#13#10'end.'#13#10;
  /// <summary>Zusätzlich ein leerer except-Block: empty-except hat keine sichere Korrektur.</summary>
  cEmptyExcept = 'procedure Leer;'#13#10'begin'#13#10'  try'#13#10'    Leer;'#13#10'  except'#13#10'  end;'#13#10 +
    'end;'#13#10#13#10'end.'#13#10;

{ TLinterFixTests }

function TLinterFixTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, StringReplace(AName, '/', PathDelim, [rfReplaceAll]));
end;

function TLinterFixTests.Run(const AArgs: TArray<string>): Integer;
begin
  if TFile.Exists(FOutput) then
  begin
    TFile.Delete(FOutput);
  end;
  Result := TLinterShell.Run(TCommandLineOptions.Parse(AArgs + ['--output', FOutput, '--no-index']));
end;

procedure TLinterFixTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-LinterFix-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(Path('Src'));
  FOutput := Path('ergebnis.txt');
  FAppData := RedirectAppData(TPath.Combine(FFolder, 'appdata'));
end;

procedure TLinterFixTests.TearDown;
begin
  RedirectAppData(FAppData);
  FAppData := '';
  TTestTempFolder.Remove(FFolder);
  // Wie Shell.Linter.Tests: Der Leckmonitor misst den Saldo von Setup und TearDown.
  TFileEncodingDefaults.Clear;
  TSharedUnitListings.Clear;
  TProjectConditionals.Forget;
  FFolder := '';
  FOutput := '';
end;

procedure TLinterFixTests.FixWritesFileInItsEncoding;
var
  mFormat: TFileFormat;
  mText: string;
begin
  TFile.WriteAllBytes(Path('Src/Weg.pas'), TFileEncoding.Encode(cFixableUnit,
    TFileFormat.Create(TFileEncodingKind.Utf8Bom, TLineBreakStyle.LF)));
  Assert.AreEqual(0, Run(['--check', Path('Src'), '--fix', cRule]));
  mText := TFileEncoding.Decode(TFile.ReadAllBytes(Path('Src/Weg.pas')), mFormat);
  Assert.AreEqual<TFileEncodingKind>(TFileEncodingKind.Utf8Bom, mFormat.Encoding);
  Assert.AreEqual<TLineBreakStyle>(TLineBreakStyle.LF, mFormat.LineBreak);
  Assert.IsFalse(mText.Contains('Assigned'), mText);
  Assert.Contains(mText, #10'  AList.Free;'#10);
  Assert.Contains(mText, '// Größe egal');
  // Keine Ausgabedatei: Ohne Probelauf steht nur die Zusammenfassung auf stderr.
  Assert.IsFalse(TFile.Exists(FOutput));
end;

procedure TLinterFixTests.DryRunKeepsFileAndWritesDiff;
var
  mOutput: string;
begin
  TFile.WriteAllText(Path('Src/Weg.pas'), cFixableUnit);
  Assert.AreEqual(0, Run(['--check', Path('Src'), '--fix', cRule, '--fix-dry-run']));
  Assert.AreEqual(cFixableUnit, TFile.ReadAllText(Path('Src/Weg.pas')));
  mOutput := TTestData.TextOrEmpty(FOutput);
  Assert.Contains(mOutput, 'Weg.pas');
  Assert.Contains(mOutput, '-  if Assigned(AList) then');
  Assert.Contains(mOutput, '+  AList.Free;');
end;

procedure TLinterFixTests.DryRunWithoutFindingsWritesNothing;
const
  cClean = 'unit Gut;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
begin
  TFile.WriteAllText(Path('Src/Gut.pas'), cClean);
  Assert.AreEqual(0, Run(['--check', Path('Src'), '--fix', cRule, '--fix-dry-run']));
  Assert.AreEqual(cClean, TFile.ReadAllText(Path('Src/Gut.pas')));
  Assert.AreEqual('', TTestData.TextOrEmpty(FOutput).Trim);
end;

procedure TLinterFixTests.RemainingFindingsGiveExitCode;
var
  mText: string;
begin
  TFile.WriteAllText(Path('Src/Weg.pas'), StringReplace(cFixableUnit, 'end.'#13#10, cEmptyExcept, []));
  Assert.AreEqual(1, Run(['--check', Path('Src'), '--fix', cRule]));
  // Korrigiert ist trotzdem: Der Exit-Code zählt nur, was bleibt.
  mText := TFile.ReadAllText(Path('Src/Weg.pas'));
  Assert.IsFalse(mText.Contains('Assigned'), mText);
  Assert.Contains(mText, '  except'#13#10'  end;');
  Assert.AreEqual(0, Run(['--check', Path('Src'), '--fix', cRule, '--fail-on', 'never']));
end;

procedure TLinterFixTests.BaselineFindingsStay;
var
  mBaseline: string;
begin
  mBaseline := Path('baseline.json');
  TFile.WriteAllText(Path('Src/Weg.pas'), cFixableUnit);
  Assert.AreEqual(0, Run(['--check', Path('Src'), '--update-baseline', '--baseline=' + mBaseline]));
  Assert.IsTrue(TFile.Exists(mBaseline));
  Assert.AreEqual(0, Run(['--check', Path('Src'), '--fix', cRule, '--baseline', mBaseline]));
  Assert.AreEqual(cFixableUnit, TFile.ReadAllText(Path('Src/Weg.pas')));
end;

procedure TLinterFixTests.MissingBaselineFails;
begin
  TFile.WriteAllText(Path('Src/Weg.pas'), cFixableUnit);
  Assert.AreEqual(3, Run(['--check', Path('Src'), '--fix', cRule, '--baseline', Path('fehlt.json')]));
  Assert.AreEqual(cFixableUnit, TFile.ReadAllText(Path('Src/Weg.pas')));
end;

procedure TLinterFixTests.ConflictsAndMissingTargetFail;
var
  mMode: string;
begin
  TFile.WriteAllText(Path('Src/Weg.pas'), cFixableUnit);
  for mMode in TArray<string>.Create('--metrics', '--todos', '--suppression-stats', '--update-baseline') do
  begin
    Assert.AreEqual(3, Run(['--check', Path('Src'), '--fix', cRule, mMode]), mMode);
  end;
  Assert.AreEqual(cFixableUnit, TFile.ReadAllText(Path('Src/Weg.pas')));
  Assert.AreEqual(3, Run(['--check', Path('Fehlt'), '--fix', cRule]));
end;

procedure TLinterFixTests.OnlyNamedRuleIsFixed;
const
  cDestroy = 'procedure Zerstoere(AList: TStringList);'#13#10'begin'#13#10'  AList.Destroy;'#13#10'end;'#13#10 +
    #13#10'end.'#13#10;
var
  mText: string;
begin
  TFile.WriteAllText(Path('Src/Weg.pas'), StringReplace(cFixableUnit, 'end.'#13#10, cDestroy, []));
  Run(['--check', Path('Src'), '--fix', 'destroy-called-directly', '--fail-on', 'never']);
  mText := TFile.ReadAllText(Path('Src/Weg.pas'));
  Assert.Contains(mText, '  AList.Free;'#13#10'end;'#13#10#13#10'end.');
  Assert.IsFalse(mText.Contains('Destroy'), mText);
  Assert.Contains(mText, 'if Assigned(AList) then', 'andere Regel bleibt');
end;

procedure TLinterFixTests.UnreadableFileFailsTheRun;
begin
  TFile.WriteAllText(Path('Src/Weg.pas'), cFixableUnit);
  TFileEncoding.Reader := TTestData.ReaderWithout('Weg.pas');
  try
    Assert.AreEqual(3, Run(['--check', Path('Src'), '--fix', cRule]));
  finally
    TFileEncoding.Reader := nil;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterFixTests);

end.
