unit Core.GeneratedFiles.Tests;

// Tests von get_generated_files (#3855): Liste aus Tools/CI/generated-files.json, Dateien je Eintrag aus Git,
// Änderungsstand gegenüber dem Vergleichsstand, Bericht als Text und JSON, Fehler ohne Repository oder Liste.

interface

uses
  DUnitX.TestFramework,
  Core.GitCall;

type
  [TestFixture]
  TGeneratedFilesTests = class
  private
    FRoot: string;
    FCalls: TArray<string>;
    FBase: Boolean;
    function Git: TGitCall;
    procedure WriteTable(const AText: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Platzhalter-Eintrag ergibt mehrere Dateien mit demselben Skript; geändert laut git diff.</summary>
    [Test]
    procedure ListsFilesWithScriptAndChanges;
    /// <summary>Ohne Integrationsbranch: Liste ohne Änderungsstand, Hinweis im Text.</summary>
    [Test]
    procedure WithoutBaseChangesAreUnknown;
    /// <summary>Kein Repository bzw. ungültige Liste: Fehler mit Grund.</summary>
    [Test]
    procedure ReportsErrors;
    /// <summary>Scheitert git diff bzw. ls-files, ist nichts verglichen: Fehler mit dem Grund statt „nichts geändert“.
    /// </summary>
    [Test]
    procedure FailedGitIsAnError;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Tests.FakeGit,
  Atlas.Tests.TempFolder,
  Core.CheckCi.Plan,
  Core.GeneratedFiles;

const
  cTable = '{"files":[{"path":"docs/Regeln.md","script":"Tools/Update-RuleCatalog.ps1"},' +
    '{"path":"Src/Data*.pas","script":"Tools/Update-ConfigDoc.ps1"}]}';

procedure TGeneratedFilesTests.WriteTable(const AText: string);
begin
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'Tools' + PathDelim + 'CI'));
  TFile.WriteAllText(TPath.Combine(FRoot, TCheckCiPlan.cGeneratedFile.Replace('/', PathDelim)), AText,
    TEncoding.UTF8);
end;

procedure TGeneratedFilesTests.Setup;
begin
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasGenerated' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FRoot);
  WriteTable(cTable);
  FCalls := nil;
  FBase := True;
end;

procedure TGeneratedFilesTests.TearDown;
begin
  TTestTempFolder.Remove(FRoot);
  // DUnitX behält das Objekt: Was hier stehen bleibt, zählt der Leckmonitor.
  FCalls := nil;
end;

const
  cCalls: array[0..5] of string = ('ls-files -- docs/Regeln.md', 'ls-files -- Src/Data*.pas', 'for-each-ref',
    'rev-list --count refs/remotes/origin/Prepare/v2.6.0..HEAD', 'merge-base HEAD', 'diff --name-only abc123 --');
  cAnswers: array[0..5] of string = ('docs/Regeln.md'#10, 'Src/DataA.pas'#10'Src/DataB.pas'#10,
    'refs/remotes/origin/Prepare/v2.6.0'#10, '3'#10, 'abc123'#10, 'Src/DataB.pas'#10);

function TGeneratedFilesTests.Git: TGitCall;
begin
  Result := TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    var
      mCall: string;
      mIndex: Integer;
    begin
      mCall := string.Join(' ', AArgs);
      FCalls := FCalls + [mCall];
      AOutput := FRoot + #10;
      Result := True;
      for mIndex := 0 to High(cCalls) do
      begin
        if mCall.StartsWith(cCalls[mIndex]) then
        begin
          AOutput := cAnswers[mIndex];
          if not FBase and mCall.StartsWith('for-each-ref') then
          begin
            AOutput := '';
          end;
        end;
      end;
    end);
end;

/// <summary>AGit, dessen Befehl ACommand scheitert.</summary>
function Failing(const AGit: TGitCall; const ACommand: string): TGitCall;
begin
  Result :=
    function(const AFolder: string; const AArgs: TArray<string>): TToolResult
    begin
      Result := AGit(AFolder, AArgs);
      if AArgs[0] = ACommand then
      begin
        Result := TFakeGit.Ended(TGitCalls.cFatal, 'fatal: kaputt');
      end;
    end;
end;

procedure TGeneratedFilesTests.ListsFilesWithScriptAndChanges;
var
  mResult: TGeneratedFilesResult;
  mJson: TJSONValue;
begin
  mResult := TGeneratedFiles.Run('Ordner', '', Git());
  Assert.AreEqual('', mResult.Error);
  Assert.AreEqual('abc123', mResult.Base.Commit);
  Assert.AreEqual(3, Integer(Length(mResult.Files)));
  Assert.AreEqual('Src/DataA.pas', mResult.Files[1].Path);
  Assert.AreEqual('Tools/Update-ConfigDoc.ps1', mResult.Files[1].Script);
  Assert.IsFalse(mResult.Files[1].Changed);
  Assert.IsTrue(mResult.Files[2].Changed);
  Assert.AreEqual(1, mResult.ChangedCount);
  Assert.Contains(FCalls[High(FCalls)], 'Src/DataA.pas Src/DataB.pas');
  Assert.Contains(TGeneratedFiles.Text(mResult), 'Src/DataB.pas'#9'Tools/Update-ConfigDoc.ps1');
  Assert.Contains(TGeneratedFiles.Text(mResult), 'git checkout abc123');
  mJson := TJSONObject.ParseJSONValue(TGeneratedFiles.Json(mResult));
  try
    Assert.AreEqual(1, mJson.GetValue<Integer>('changed'));
    Assert.AreEqual('docs/Regeln.md', mJson.GetValue<string>('files[0].path'));
    Assert.IsTrue(mJson.GetValue<Boolean>('files[2].changed'));
  finally
    mJson.Free;
  end;
end;

procedure TGeneratedFilesTests.WithoutBaseChangesAreUnknown;
var
  mResult: TGeneratedFilesResult;
begin
  FBase := False;
  mResult := TGeneratedFiles.Run('Ordner', '', Git());
  Assert.AreEqual('', mResult.Base.Commit);
  Assert.AreEqual(3, Integer(Length(mResult.Files)));
  Assert.AreEqual(0, mResult.ChangedCount);
  Assert.Contains(TGeneratedFiles.Text(mResult), 'main-merging');
end;

procedure TGeneratedFilesTests.ReportsErrors;
var
  mResult: TGeneratedFilesResult;
begin
  mResult := TGeneratedFiles.Run('Ordner', '', TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      AOutput := '';
      Result := False;
    end));
  Assert.Contains(mResult.Error, 'Ordner');
  WriteTable('[kaputt');
  mResult := TGeneratedFiles.Run('Ordner', '', Git());
  Assert.Contains(mResult.Error, TCheckCiPlan.cGeneratedFile);
  Assert.AreEqual(mResult.Error, TGeneratedFiles.Text(mResult));
end;

procedure TGeneratedFilesTests.FailedGitIsAnError;
var
  mCommand: string;
  mResult: TGeneratedFilesResult;
begin
  for mCommand in ['diff', 'ls-files'] do
  begin
    mResult := TGeneratedFiles.Run('Ordner', '', Failing(Git(), mCommand));
    Assert.Contains(mResult.Error, mCommand);
    Assert.Contains(mResult.Error, 'fatal: kaputt');
    Assert.AreEqual(mResult.Error, TGeneratedFiles.Text(mResult));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TGeneratedFilesTests);

end.
