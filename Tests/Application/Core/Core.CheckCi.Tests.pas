/// <summary>Tests von Core.CheckCi.</summary>
unit Core.CheckCi.Tests;

// Tests von --check-ci und check_ci (#3854): Treffer je Package wie Tools/Linux/Check-PluginPackages.sh (nur
// außerhalb der Baseline, nur in geänderten Dateien), Ablauf mit Git und Prüfläufen über einen Ersatz-Host, Bericht
// als Text und JSON, Prozessaufrufe und die Optionen der Befehlszeile.

interface

uses
  DUnitX.TestFramework,
  Core.CheckCi;

type
  [TestFixture]
  TCheckCiTests = class
  private
    FRoot: string;
    FCalls: TArray<string>;
    FChecked: TArray<string>;
    FCheckFails: Boolean;
    /// <summary>Ausgabe von git diff --name-status.</summary>
    FStatus: string;
    /// <summary>Ausgabe des Prüflaufs.</summary>
    FJson: string;
    /// <summary>Fehlertext des Prüflaufs.</summary>
    FError: string;
    function Host: TCheckCiHost;
    function Request: TCheckCiRequest;
    procedure WriteFile(const APath, AText: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Wie das Skript: Treffer in nicht geänderten Dateien zählen nicht, nur ihre Zahl; Zeile ab 1, Pfade
    /// ab der Wurzel mit "/", nach Regel sortiert.</summary>
    [Test]
    procedure PackageCountsOnlyChangedFiles;
    /// <summary>Geänderte atlas.json des Packages: alle Treffer zählen.</summary>
    [Test]
    procedure PackageConfigCountsAll;
    /// <summary>Unlesbare Ausgabe des Prüflaufs: Fehler am Package.</summary>
    [Test]
    procedure UnreadableCheckOutputIsAnError;
    /// <summary>Ganzer Lauf: Abzweig vom Integrationsbranch, nur das betroffene Package, Skripte nach Art der
    /// Änderung, Exit-Code 1.</summary>
    [Test]
    procedure RunsAffectedPackagesOnly;
    /// <summary>--since nennt den Stand, dessen Abzweig zählt; --packages begrenzt die Packages.</summary>
    [Test]
    procedure SinceAndPackagesNarrowTheRun;
    /// <summary>Ohne Vergleichsstand bzw. bei gescheitertem Prüflauf Exit-Code 3 mit Grund.</summary>
    [Test]
    procedure FailuresGiveExitCode3;
    /// <summary>Prüflauf ohne Fehlertext (Prozess beendet, bevor er etwas schrieb) oder ohne Ausgabe: nicht geprüft,
    /// also Exit-Code 3 statt „keine neuen Treffer“.</summary>
    [Test]
    procedure SilentFailureGivesExitCode3;
    /// <summary>Geänderte Unit, die der Prüflauf nicht nennt (fehlt in der Projektdatei): Exit-Code 3 wie
    /// Tools/Linux/Check-PluginPackages.sh; eine gelöschte zählt nicht.</summary>
    [Test]
    procedure UnlistedUnitGivesExitCode3;
    /// <summary>Tippfehler in --packages: Fehler mit dem Namen; bekannte, nicht betroffene Packages nennt der Bericht.
    /// </summary>
    [Test]
    procedure UnknownPackageGivesExitCode3;
    /// <summary>ANSI-Datei im Arbeitsverzeichnis: gelesen wie die alte Fassung aus git.</summary>
    [Test]
    procedure ReadsAnsiWorkingFile;
    /// <summary>Gesperrte Unit: Fehler mit ihrem Namen statt einer Ausnahme.</summary>
    [Test]
    procedure LockedUnitGivesExitCode3;
    /// <summary>Nicht schreibbare Ausgabedatei: Exit-Code 3; 1 hieße, die CI würde scheitern.</summary>
    [Test]
    procedure UnwritableOutputGivesExitCode3;
    /// <summary>Text und JSON nennen dieselben Treffer, Hinweise und Skripte.</summary>
    [Test]
    procedure TextAndJsonCarryTheSameFacts;
    /// <summary>Jedes Prüfskript steht mit einem Aufruf da, der so läuft: .ps1 mit pwsh, .py mit python3 -I, .sh
    /// direkt.</summary>
    [Test]
    procedure WritesCommandPerExtension;
    /// <summary>Geänderte erzeugte Dateien (#3855): mit Skript in Text und JSON, Exit-Code 1 wie
    /// Tools/Check-GeneratedUntouched.ps1 in der CI, auch ohne neue Treffer.</summary>
    [Test]
    procedure ReportsChangedGeneratedFiles;
    /// <summary>Gemischte Datei (README.md, #3855): gemeldet nur, wenn sich allein ihre erzeugten Zahlen geändert
    /// haben; Text von Hand ist erlaubt. Dieselbe Regel wie Tools/Check-GeneratedUntouched.ps1.</summary>
    [Test]
    procedure ReportsMixedFilesWithNumbersOnly;
    /// <summary>Prozesse: git im Repository, Prüflauf mit --check, --format json, --fail-on never, --index-cache.
    /// </summary>
    [Test]
    procedure ProcessHostStartsGitAndServer;
    /// <summary>Gescheiterter Prozess: Grund aus Ausgang und Exit-Code, auch vor dem Text von stderr, dessen letzte
    /// Zeile nur eine Fortschrittsmeldung sein kann.</summary>
    [Test]
    procedure NamesReasonOfFailedProcess;
    /// <summary>Ausgabe von git aus ANSI-Quelltext und mit BOM: lesbar statt Ausnahme.</summary>
    [Test]
    procedure ReadsAnsiAndBomOutput;
    /// <summary>--check-ci, --since und --packages landen in den Optionen; der Befehl heißt check-ci.</summary>
    [Test]
    procedure ParsesCommandLine;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Atlas.Tests.TempFolder,
  Core.CommandLine,
  Core.CheckCi.Plan;

const
  cTable = '{"scripts":[{"script":"Tools/Check-PackageDependencies.ps1","when":["uses"]},' +
    '{"script":"Tools/Check-TestCoverage.ps1","when":["newUnit","test"]},' +
    '{"script":"Tools/Check-Delphi12.ps1","when":["unit"]}],' +
    '"hints":{"metric-exit-points":{"de":"Wächter auslagern","en":"Move guards out"}}}';

  cCheckJson = '{"files":[' +
    '{"path":"Source\\X.pas","findings":[' +
    '{"rule":"public-field","message":"FCount ist öffentlich","range":{"start":{"line":139,"character":2}}},' +
    '{"rule":"metric-exit-points","message":"6 Ausstiege","range":{"start":{"line":87,"character":0}}}]},' +
    '{"path":"Source/Y.pas","findings":[' +
    '{"rule":"line-length","message":"zu lang","range":{"start":{"line":3,"character":0}}}]}],' +
    '"summary":{"files":2}}';

  cOldPage = 'Tools'#10'with 12 check rules'#10;

  cOldUnit = 'unit X;'#10'interface'#10'uses System.SysUtils;'#10'implementation'#10'end.';

{ TCheckCiTests }

procedure TCheckCiTests.WriteFile(const APath, AText: string);
var
  mFile: string;
begin
  mFile := TPath.Combine(FRoot, APath.Replace('/', PathDelim));
  TDirectory.CreateDirectory(ExtractFilePath(mFile));
  TFile.WriteAllText(mFile, AText, TEncoding.UTF8);
end;

procedure TCheckCiTests.Setup;
begin
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasCheckCi' + TGUID.NewGuid.ToString);
  WriteFile('Packages/Atlas.IDE.A/Atlas.IDE.A.dproj', '<Project/>');
  WriteFile('Packages/Atlas.IDE.B/Atlas.IDE.B.dproj', '<Project/>');
  WriteFile('Packages/Atlas.IDE.Ohne/Readme.md', '-');
  WriteFile('Packages/Atlas.IDE.A/Source/X.pas', cOldUnit.Replace('System.SysUtils', 'System.SysUtils, Atlas.Neu'));
  WriteFile('Tools/CI/check-ci.json', cTable);
  FCalls := nil;
  FChecked := nil;
  FCheckFails := False;
  FStatus := 'M'#9'Packages/Atlas.IDE.A/Source/X.pas'#10'M'#9'docs/MCP.md'#10;
  FJson := cCheckJson;
  FError := 'kaputt';
end;

procedure TCheckCiTests.TearDown;
begin
  TTestTempFolder.Remove(FRoot);
  // DUnitX behält das Objekt: Was hier stehen bleibt, zählt der Leckmonitor.
  FCalls := nil;
  FChecked := nil;
  FStatus := '';
  FJson := '';
  FError := '';
end;

function TCheckCiTests.Request: TCheckCiRequest;
begin
  Result := Default(TCheckCiRequest);
  Result.Folder := FRoot;
end;

function TCheckCiTests.Host: TCheckCiHost;
var
  mSelf: TCheckCiTests;
begin
  mSelf := Self;
  Result.Git :=
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      mSelf.FCalls := mSelf.FCalls + [string.Join(' ', AArgs)];
      AOutput := '';
      Result := True;
      if AArgs[0] = 'rev-parse' then
      begin
        AOutput := mSelf.FRoot + #10;
        if AArgs[1] = '--verify' then
        begin
          AOutput := 'def456'#10;
        end;
      end
      else if AArgs[0] = 'merge-base' then
      begin
        AOutput := 'abc123'#10;
        if AArgs[2] = 'def456' then
        begin
          AOutput := 'def000'#10;
        end;
      end
      else if AArgs[0] = 'for-each-ref' then
      begin
        AOutput := 'refs/remotes/origin/main-merging'#10'refs/remotes/origin/Prepare/v2.6.0'#10'refs/heads/main'#10;
      end
      else if AArgs[0] = 'rev-list' then
      begin
        AOutput := '5'#10;
      end
      else if AArgs[0] = 'diff' then
      begin
        AOutput := mSelf.FStatus;
      end
      else if AArgs[0] = 'show' then
      begin
        AOutput := cOldUnit;
        if AArgs[1].EndsWith('.md') then
        begin
          AOutput := cOldPage;
        end;
      end;
    end;
  Result.Check :=
    function(const AProject: string; out AJson, AError: string): Boolean
    begin
      mSelf.FChecked := mSelf.FChecked + [ExtractFileName(AProject)];
      AJson := mSelf.FJson;
      AError := mSelf.FError;
      Result := not mSelf.FCheckFails;
    end;
end;

/// <summary>AGit, dessen „git show“ APage liefert; eigene Routine, damit sich die Methodenreferenz nicht selbst
/// festhält.</summary>
function WithOldPage(const AGit: TCheckCiGit; const APage: string): TCheckCiGit;
begin
  Result :=
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      Result := AGit(ARoot, AArgs, AOutput);
      if AArgs[0] = 'show' then
      begin
        AOutput := APage;
      end;
    end;
end;

function ScopeOf(const AChanged: TArray<string>): TCheckCiScope;
var
  mChanges: TArray<TCheckCiChange>;
  mPath: string;
  mChange: TCheckCiChange;
begin
  mChanges := nil;
  for mPath in AChanged do
  begin
    mChange := Default(TCheckCiChange);
    mChange.Path := mPath;
    mChanges := mChanges + [mChange];
  end;
  Result := TCheckCiPlan.Scope(mChanges, ['Atlas.IDE.A']);
end;

procedure TCheckCiTests.PackageCountsOnlyChangedFiles;
var
  mPackage: TCheckCiPackage;
begin
  mPackage := TCheckCi.PackageOf('Atlas.IDE.A', cCheckJson, ScopeOf(['Packages/Atlas.IDE.A/Source/X.pas']));
  Assert.AreEqual('', mPackage.Error);
  Assert.AreEqual(2, Integer(Length(mPackage.Findings)));
  Assert.AreEqual(1, mPackage.Ignored);
  Assert.AreEqual('metric-exit-points', mPackage.Findings[0].Rule);
  Assert.AreEqual('Packages/Atlas.IDE.A/Source/X.pas', mPackage.Findings[0].Path);
  Assert.AreEqual(88, mPackage.Findings[0].Line);
  Assert.AreEqual('public-field', mPackage.Findings[1].Rule);
  Assert.AreEqual(140, mPackage.Findings[1].Line);
end;

procedure TCheckCiTests.PackageConfigCountsAll;
var
  mPackage: TCheckCiPackage;
begin
  mPackage := TCheckCi.PackageOf('Atlas.IDE.A', cCheckJson, ScopeOf(['Packages/Atlas.IDE.A/atlas.json']));
  Assert.AreEqual(3, Integer(Length(mPackage.Findings)));
  Assert.AreEqual(0, mPackage.Ignored);
end;

procedure TCheckCiTests.UnreadableCheckOutputIsAnError;
var
  mPackage: TCheckCiPackage;
begin
  mPackage := TCheckCi.PackageOf('Atlas.IDE.A', 'Fehler: kein JSON', ScopeOf([]));
  Assert.AreNotEqual('', mPackage.Error);
  Assert.AreEqual(0, Integer(Length(mPackage.Findings)));
end;

procedure TCheckCiTests.RunsAffectedPackagesOnly;
var
  mResult: TCheckCiResult;
begin
  mResult := TCheckCi.Run(Request, Host);
  Assert.AreEqual('', mResult.Error);
  Assert.AreEqual('abc123', mResult.Base.Commit);
  Assert.AreEqual(1, Integer(Length(FChecked)));
  Assert.AreEqual('Atlas.IDE.A.dproj', FChecked[0]);
  Assert.AreEqual(2, mResult.NewFindings);
  Assert.AreEqual(TFindingsOutput.cExitFindings, mResult.ExitCode);
  // uses von X.pas geändert, X.pas ist eine Quelldatei: zwei Skripte, Testabdeckung nicht.
  Assert.AreEqual(2, Integer(Length(mResult.Scripts)));
  Assert.AreEqual('Tools/Check-PackageDependencies.ps1', mResult.Scripts[0].Script);
  Assert.AreEqual('Tools/Check-Delphi12.ps1', mResult.Scripts[1].Script);
  Assert.IsTrue(MatchStr('merge-base HEAD refs/remotes/origin/Prepare/v2.6.0', FCalls));
  Assert.IsTrue(MatchStr('show abc123:Packages/Atlas.IDE.A/Source/X.pas', FCalls));
end;

procedure TCheckCiTests.SinceAndPackagesNarrowTheRun;
var
  mRequest: TCheckCiRequest;
  mResult: TCheckCiResult;
begin
  mRequest := Request;
  mRequest.Since := 'v2.5.0';
  mRequest.Packages := ['Atlas.IDE.B'];
  mResult := TCheckCi.Run(mRequest, Host);
  Assert.AreEqual('def000', mResult.Base.Commit);
  Assert.IsTrue(MatchStr('rev-parse --verify --quiet --end-of-options v2.5.0^{commit}', FCalls));
  Assert.IsTrue(MatchStr('merge-base HEAD def456', FCalls));
  Assert.IsTrue(MatchStr('diff --name-status --no-renames def000', FCalls));
  // Die Änderung liegt in Atlas.IDE.A, gewählt ist nur Atlas.IDE.B.
  Assert.AreEqual(0, Integer(Length(FChecked)));
  Assert.AreEqual(TFindingsOutput.cExitClean, mResult.ExitCode);
end;

procedure TCheckCiTests.FailuresGiveExitCode3;
var
  mHost: TCheckCiHost;
  mResult: TCheckCiResult;
begin
  FCheckFails := True;
  mResult := TCheckCi.Run(Request, Host);
  Assert.AreEqual(TFindingsOutput.cExitFailure, mResult.ExitCode);
  Assert.AreEqual('kaputt', mResult.Packages[0].Error);
  Assert.Contains(TCheckCi.Text(mResult), 'kaputt');
  mHost := Host;
  mHost.Git :=
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      AOutput := ARoot;
      Result := AArgs[0] = 'rev-parse';
    end;
  mResult := TCheckCi.Run(Request, mHost);
  Assert.AreEqual(TFindingsOutput.cExitFailure, mResult.ExitCode);
  Assert.AreNotEqual('', mResult.Error);
  Assert.AreEqual(mResult.Error + sLineBreak, TCheckCi.Text(mResult));
end;

procedure TCheckCiTests.SilentFailureGivesExitCode3;
var
  mResult: TCheckCiResult;
begin
  FCheckFails := True;
  FError := '';
  mResult := TCheckCi.Run(Request, Host);
  Assert.AreEqual(TFindingsOutput.cExitFailure, mResult.ExitCode);
  Assert.AreNotEqual('', mResult.Packages[0].Error);
  FCheckFails := False;
  FJson := '';
  mResult := TCheckCi.Run(Request, Host);
  Assert.AreEqual(TFindingsOutput.cExitFailure, mResult.ExitCode);
  Assert.AreNotEqual('', mResult.Packages[0].Error);
end;

procedure TCheckCiTests.UnlistedUnitGivesExitCode3;
var
  mResult: TCheckCiResult;
begin
  FStatus := FStatus + 'A'#9'Packages/Atlas.IDE.A/Source/Neu.pas'#10'D'#9'Packages/Atlas.IDE.A/Source/Weg.pas'#10 +
    'M'#9'Packages/Atlas.IDE.A/Source/y.pas'#10'M'#9'Packages/Atlas.IDE.A/Source/X.dfm'#10;
  mResult := TCheckCi.Run(Request, Host);
  Assert.AreEqual(TFindingsOutput.cExitFailure, mResult.ExitCode);
  Assert.IsTrue(mResult.Packages[0].Error.Contains('Packages/Atlas.IDE.A/Source/Neu.pas'), mResult.Packages[0].Error);
  Assert.IsFalse(mResult.Packages[0].Error.Contains('Weg.pas'), mResult.Packages[0].Error);
  Assert.IsFalse(mResult.Packages[0].Error.Contains('y.pas'), mResult.Packages[0].Error);
  // Die Treffer der geprüften Dateien bleiben im Bericht.
  Assert.AreEqual(3, mResult.NewFindings);
  Assert.Contains(TCheckCi.Text(mResult), 'X.pas:88');
end;

procedure TCheckCiTests.UnknownPackageGivesExitCode3;
var
  mRequest: TCheckCiRequest;
  mResult: TCheckCiResult;
begin
  mRequest := Request;
  mRequest.Packages := ['A', 'Atlas.IDE.A', 'Atlas.IDE.Ohne'];
  mResult := TCheckCi.Run(mRequest, Host);
  Assert.AreEqual(TFindingsOutput.cExitFailure, mResult.ExitCode);
  Assert.EndsWith(': A, Atlas.IDE.Ohne', mResult.Error);
  mRequest.Packages := ['atlas.ide.a', 'Atlas.IDE.B'];
  mResult := TCheckCi.Run(mRequest, Host);
  Assert.AreEqual('', mResult.Error);
  Assert.AreEqual(1, Integer(Length(mResult.Packages)));
  Assert.Contains(TCheckCi.Text(mResult), 'Atlas.IDE.B: ');
  Assert.Contains(TCheckCi.Json(mResult), '"unaffected":["Atlas.IDE.B"]');
end;

const
  /// <summary>„Zähler“ und die Zeile mit der erzeugten Zahl in Windows-1252.</summary>
  cAnsiPage: array[0..5] of Byte = (Ord('Z'), $E4, Ord('h'), Ord('l'), Ord('e'), Ord('r'));

procedure TCheckCiTests.ReadsAnsiWorkingFile;
var
  mRequest: TCheckCiRequest;
  mHost: TCheckCiHost;
  mBytes: TBytes;
begin
  WriteFile(TCheckCiPlan.cGeneratedFile, '{"files":[],"mixed":[{"path":"docs/MCP.md","script":"S.ps1",' +
    '"numbersIn":["check rules"]}]}');
  SetLength(mBytes, Length(cAnsiPage));
  Move(cAnsiPage[0], mBytes[0], Length(cAnsiPage));
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'docs'));
  TFile.WriteAllBytes(TPath.Combine(TPath.Combine(FRoot, 'docs'), 'MCP.md'),
    mBytes + TEncoding.ASCII.GetBytes(#13#10'13 check rules'#13#10));
  FStatus := 'M'#9'docs/MCP.md'#10;
  mHost := Host;
  mHost.Git := WithOldPage(mHost.Git, 'Z'#$00E4'hler'#10'12 check rules'#10);
  mRequest := Request;
  Assert.AreEqual(1, Integer(Length(TCheckCi.Run(mRequest, mHost).Generated)));
end;

procedure TCheckCiTests.LockedUnitGivesExitCode3;
var
  mFile: TFileStream;
  mResult: TCheckCiResult;
begin
  mFile := TFileStream.Create(TPath.Combine(FRoot, 'Packages/Atlas.IDE.A/Source/X.pas'.Replace('/', PathDelim)),
    fmOpenReadWrite or fmShareExclusive);
  try
    mResult := TCheckCi.Run(Request, Host);
  finally
    mFile.Free;
  end;
  Assert.AreEqual(TFindingsOutput.cExitFailure, mResult.ExitCode);
  Assert.Contains(mResult.Error, 'X.pas');
end;

procedure TCheckCiTests.UnwritableOutputGivesExitCode3;
var
  mOptions: TCommandLineOptions;
begin
  // Der Ordner der Ausgabedatei ist eine Datei.
  mOptions := TCommandLineOptions.Parse(['--check-ci', '--packages', 'Atlas.IDE.B', '--output',
    TPath.Combine(TPath.Combine(FRoot, 'Tools/CI/check-ci.json'.Replace('/', PathDelim)), 'aus.txt')]);
  Assert.AreEqual(TFindingsOutput.cExitFailure, TCheckCi.RunCommandLine(mOptions, Host));
end;

procedure TCheckCiTests.TextAndJsonCarryTheSameFacts;
var
  mResult: TCheckCiResult;
  mText: string;
  mJson: TJSONValue;
  mLanguage: TTextLanguage;
begin
  mLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
  try
    mResult := TCheckCi.Run(Request, Host);
    mText := TCheckCi.Text(mResult);
    Assert.Contains(mText, 'Atlas.IDE.A: 2 neue Treffer');
    Assert.Contains(mText, 'Packages/Atlas.IDE.A/Source/X.pas:88  6 Ausstiege');
    Assert.Contains(mText, '-> Wächter auslagern');
    Assert.Contains(mText, 'pwsh Tools/Check-PackageDependencies.ps1  (uses)');
    Assert.Contains(mText, '(1 Treffer in nicht geänderten Dateien');
    Assert.Contains(mText, 'Ergebnis: 2 neue Treffer');
    mJson := TJSONObject.ParseJSONValue(TCheckCi.Json(mResult));
    try
      Assert.IsNotNull(mJson);
      Assert.AreEqual(2, mJson.GetValue<Integer>('newFindings'));
      Assert.AreEqual(1, mJson.GetValue<Integer>('exitCode'));
      Assert.AreEqual('abc123', mJson.GetValue<string>('since'));
      Assert.AreEqual('Atlas.IDE.A', mJson.GetValue<string>('packages[0].name'));
      Assert.AreEqual(1, mJson.GetValue<Integer>('packages[0].ignored'));
      Assert.AreEqual('metric-exit-points', mJson.GetValue<string>('packages[0].rules[0].rule'));
      Assert.AreEqual('Wächter auslagern', mJson.GetValue<string>('packages[0].rules[0].hint'));
      Assert.AreEqual(88, mJson.GetValue<Integer>('packages[0].rules[0].findings[0].line'));
      Assert.AreEqual('uses', mJson.GetValue<string>('scripts[0].kinds[0]'));
    finally
      mJson.Free;
    end;
  finally
    TAtlasLocale.Use(mLanguage);
  end;
end;

procedure TCheckCiTests.WritesCommandPerExtension;
var
  mResult: TCheckCiResult;
  mText, mJson: string;
begin
  WriteFile('Tools/CI/check-ci.json', '{"scripts":[{"script":"Tools/A.ps1","when":["unit"]},' +
    '{"script":"Tools/Linux/B.py","when":["unit"]},{"script":"Tools/Linux/C.sh","when":["unit"]}]}');
  mResult := TCheckCi.Run(Request, Host);
  mText := TCheckCi.Text(mResult);
  Assert.Contains(mText, sLineBreak + '  pwsh Tools/A.ps1  (unit)');
  Assert.Contains(mText, sLineBreak + '  python3 -I Tools/Linux/B.py  (unit)');
  Assert.Contains(mText, sLineBreak + '  Tools/Linux/C.sh  (unit)');
  mJson := TCheckCi.Json(mResult).Replace('\/', '/');
  Assert.Contains(mJson, '"command":"python3 -I Tools/Linux/B.py"');
  Assert.Contains(mJson, '"script":"Tools/Linux/B.py"');
end;

procedure TCheckCiTests.ReportsChangedGeneratedFiles;
var
  mRequest: TCheckCiRequest;
  mResult: TCheckCiResult;
  mJson: TJSONValue;
begin
  WriteFile(TCheckCiPlan.cGeneratedFile, '{"files":[{"path":"docs/M*.md","script":"Tools/Update-ConfigDoc.ps1"}]}');
  mRequest := Request;
  mRequest.Packages := ['Atlas.IDE.B'];
  mResult := TCheckCi.Run(mRequest, Host);
  Assert.AreEqual('', mResult.Error);
  Assert.AreEqual(0, mResult.NewFindings);
  Assert.AreEqual(1, Integer(Length(mResult.Generated)));
  Assert.AreEqual('docs/MCP.md', mResult.Generated[0].Path);
  Assert.AreEqual(TFindingsOutput.cExitFindings, mResult.ExitCode);
  Assert.Contains(TCheckCi.Text(mResult), 'docs/MCP.md  (Tools/Update-ConfigDoc.ps1)');
  mJson := TJSONObject.ParseJSONValue(TCheckCi.Json(mResult));
  try
    Assert.AreEqual('docs/MCP.md', mJson.GetValue<string>('generated[0].path'));
    Assert.AreEqual('Tools/Update-ConfigDoc.ps1', mJson.GetValue<string>('generated[0].script'));
    Assert.AreEqual(1, mJson.GetValue<Integer>('exitCode'));
  finally
    mJson.Free;
  end;
  WriteFile(TCheckCiPlan.cGeneratedFile, '[kaputt');
  Assert.Contains(TCheckCi.Run(mRequest, Host).Error, TCheckCiPlan.cGeneratedFile);
end;

const
  cMixedTable = '{"files":[],"mixed":[{"path":"docs/MCP.md","script":"Tools/Update-RuleCatalog.ps1",' +
    '"numbersIn":["check rules"]}]}';

procedure TCheckCiTests.ReportsMixedFilesWithNumbersOnly;
var
  mRequest: TCheckCiRequest;
  mResult: TCheckCiResult;
  mJson: TJSONValue;
begin
  WriteFile(TCheckCiPlan.cGeneratedFile, cMixedTable);
  WriteFile('docs/MCP.md', 'Tools'#13#10'with 13 check rules'#13#10);
  mRequest := Request;
  mRequest.Packages := ['Atlas.IDE.B'];
  mResult := TCheckCi.Run(mRequest, Host);
  Assert.AreEqual('', mResult.Error);
  Assert.IsTrue(MatchStr('show abc123:docs/MCP.md', FCalls));
  Assert.AreEqual(1, Integer(Length(mResult.Generated)));
  Assert.IsTrue(mResult.Generated[0].NumbersOnly);
  Assert.AreEqual(TFindingsOutput.cExitFindings, mResult.ExitCode);
  mJson := TJSONObject.ParseJSONValue(TCheckCi.Json(mResult));
  try
    Assert.IsTrue(mJson.GetValue<Boolean>('generated[0].numbersOnly'));
  finally
    mJson.Free;
  end;
  Assert.IsTrue(TCheckCi.Text(mResult).Contains('docs/MCP.md  (nur die Zahlen aus Tools/Update-RuleCatalog.ps1)'));
  WriteFile('docs/MCP.md', 'My tools'#13#10'with 13 check rules'#13#10);
  mResult := TCheckCi.Run(mRequest, Host);
  Assert.AreEqual(0, Integer(Length(mResult.Generated)));
  Assert.AreEqual(TFindingsOutput.cExitClean, mResult.ExitCode);
end;

type
  /// <summary>Merkt sich die Aufrufe und antwortet mit Output.</summary>
  TRecordingRunner = class(TInterfacedObject, IAtlasVcsRunner)
  public
    /// <summary>Bisherige Aufrufe, je Programm und Argumente.</summary>
    Calls: TArray<string>;
    /// <summary>Antwort; nil = leere Dateiliste als JSON.</summary>
    Output: TBytes;
    /// <summary>Ausgang der nächsten Aufrufe.</summary>
    Outcome: TAtlasVcsOutcome;
    /// <summary>Exit-Code der nächsten Aufrufe.</summary>
    ExitCode: Integer;
    /// <summary>stderr der nächsten Aufrufe.</summary>
    ErrorText: string;
    /// <summary>Startet nichts.</summary>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

function TRecordingRunner.Run(const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Calls := Calls + [AExecutable + ' ' + string.Join(' ', AArguments)];
  if Output = nil then
  begin
    Output := TEncoding.UTF8.GetBytes('{"files":[]}');
  end;
  Result := TAtlasVcsRunResult.Make(Outcome, ExitCode, Output);
  Result.ErrorText := ErrorText;
end;

procedure TCheckCiTests.ProcessHostStartsGitAndServer;
var
  mRunner: TRecordingRunner;
  mKeep: IAtlasVcsRunner;
  mHost: TCheckCiHost;
  mOutput, mError: string;
begin
  mRunner := TRecordingRunner.Create;
  mKeep := mRunner;
  mHost := TCheckCi.ProcessHost(mKeep, 'git', 'AtlasServer', 'cache');
  Assert.IsTrue(mHost.Git(FRoot, ['rev-parse', '--show-toplevel'], mOutput));
  Assert.IsTrue(mHost.Check('P.dproj', mOutput, mError));
  Assert.AreEqual('{"files":[]}', mOutput);
  Assert.AreEqual(2, Integer(Length(mRunner.Calls)));
  Assert.AreEqual('git -c core.quotepath=off -c color.ui=false rev-parse --show-toplevel', mRunner.Calls[0]);
  Assert.AreEqual('AtlasServer --check P.dproj --format json --fail-on never --index-cache cache', mRunner.Calls[1]);
end;

procedure TCheckCiTests.NamesReasonOfFailedProcess;
const
  cProgress = 'Symbol index: 2 units in 0.0 s';
var
  mRunner: TRecordingRunner;
  mKeep: IAtlasVcsRunner;
  mOutcome: TAtlasVcsOutcome;
  mOutput: string;
begin
  mRunner := TRecordingRunner.Create;
  mKeep := mRunner;
  mRunner.ExitCode := 137;
  Assert.IsFalse(TCheckCi.RunText(mKeep, 'AtlasServer', FRoot, ['--check'], 1000, mOutput));
  Assert.Contains(mOutput, '137');
  mRunner.ErrorText := cProgress;
  Assert.IsFalse(TCheckCi.RunText(mKeep, 'AtlasServer', FRoot, ['--check'], 1000, mOutput));
  Assert.Contains(mOutput, '137');
  Assert.EndsWith(': ' + cProgress, mOutput);
  mRunner.ErrorText := '';
  for mOutcome := Succ(TAtlasVcsOutcome.Ok) to High(TAtlasVcsOutcome) do
  begin
    mRunner.Outcome := mOutcome;
    Assert.IsFalse(TCheckCi.RunText(mKeep, 'AtlasServer', FRoot, ['--check'], 1000, mOutput));
    Assert.AreNotEqual('', mOutput, AtlasVcsOutcomeName(mOutcome));
  end;
end;

procedure TCheckCiTests.ReadsAnsiAndBomOutput;
var
  mRunner: TRecordingRunner;
  mKeep: IAtlasVcsRunner;
  mOutput: string;
begin
  mRunner := TRecordingRunner.Create;
  mKeep := mRunner;
  mRunner.Output := [$EF, $BB, $BF, Ord('u'), 10, $E4, 10];
  Assert.IsTrue(TCheckCi.ProcessHost(mKeep, 'git', 'AtlasServer', 'cache').Git(FRoot, ['show'], mOutput));
  Assert.AreEqual('u'#10#$00E4#10, mOutput);
end;

procedure TCheckCiTests.ParsesCommandLine;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check-ci', '--since', 'main', '--packages', 'Atlas.IDE.A,Atlas.IDE.B',
    '--format', 'json']);
  Assert.IsTrue(mOptions.CheckCi);
  Assert.AreEqual('main', mOptions.CheckCiSince);
  Assert.AreEqual(2, Integer(Length(mOptions.CheckCiPackages)));
  Assert.AreEqual('Atlas.IDE.B', mOptions.CheckCiPackages[1]);
  Assert.AreEqual('check-ci', mOptions.RunCommand);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('', TCommandLineOptions.Parse(['--since', 'x']).RunCommand);
end;

initialization
  TDUnitX.RegisterTestFixture(TCheckCiTests);

end.
