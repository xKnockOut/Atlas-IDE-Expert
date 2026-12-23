/// <summary>Tests von Core.GeneratedFiles für Randfälle von Git.</summary>
unit Core.GeneratedFiles.Regressions.Tests;

// Tests von get_generated_files für ungültige Vergleichsstände (kein git diff mit einem Stand, den git als Option
// läse), gescheitertes git diff, Dateien im Merge-Konflikt und seit dem Vergleichsstand gelöschte Dateien.

interface

uses
  DUnitX.TestFramework,
  Core.GitCall,
  Core.GeneratedFiles;

type
  [TestFixture]
  TGeneratedFilesRegressionTests = class
  private
    FRoot: string;
    FCalls: TArray<string>;
    FListed: string;
    FDeleted: string;
    FDiffFails: Boolean;
    /// <summary>Gefälschtes git: FListed für ls-files, FDeleted für gelöschte Dateien; mit FDiffFails scheitert git
    /// diff, der Stand „gibtesnicht“ ist unbekannt.</summary>
    function Git: TGitCall;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ein Stand, der mit „-“ beginnt oder den Git nicht kennt, ist ein Fehler; git diff läuft nicht.
    /// </summary>
    [Test]
    procedure InvalidSinceNeverReachesDiff;
    /// <summary>Scheitert git diff, ist das ein Fehler und nicht „keine geändert“.</summary>
    [Test]
    procedure FailedDiffIsAnError;
    /// <summary>Im Merge-Konflikt nennt git ls-files eine Datei je Stufe: ein Eintrag.</summary>
    [Test]
    procedure ConflictedFileCountsOnce;
    /// <summary>Eine gelöschte erzeugte Datei steht als geändert mit ihrem Skript in der Liste.</summary>
    [Test]
    procedure DeletedFileCountsAsChanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  Atlas.Tests.FakeGit,
  Core.CheckCi.Plan;

procedure TGeneratedFilesRegressionTests.Setup;
var
  mTable: string;
begin
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasGeneratedR' + TGUID.NewGuid.ToString);
  mTable := TPath.Combine(FRoot, TCheckCiPlan.cGeneratedFile.Replace('/', PathDelim));
  TDirectory.CreateDirectory(ExtractFilePath(mTable));
  TFile.WriteAllText(mTable, '{"files":[{"path":"docs/*.md","script":"Tools/Update-RuleCatalog.ps1"}]}',
    TEncoding.UTF8);
  FCalls := nil;
  FListed := 'docs/Regeln.md'#10;
  FDeleted := '';
  FDiffFails := False;
end;

procedure TGeneratedFilesRegressionTests.TearDown;
begin
  TDirectory.Delete(FRoot, True);
  FCalls := nil;
  FRoot := '';
  FListed := '';
  FDeleted := '';
end;

function TGeneratedFilesRegressionTests.Git: TGitCall;
begin
  Result := TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      FCalls := FCalls + [string.Join(' ', AArgs)];
      AOutput := '';
      Result := True;
      if AArgs[0] = 'rev-parse' then
      begin
        AOutput := FRoot + #10;
        Result := not MatchStr('gibtesnicht^{commit}', AArgs);
      end
      else if AArgs[0] = 'ls-files' then
      begin
        AOutput := FListed;
      end
      else if FDiffFails then
      begin
        AOutput := 'fatal: Zeitlimit';
        Result := False;
      end
      else if MatchStr('--diff-filter=D', AArgs) then
      begin
        AOutput := FDeleted;
      end;
    end);
end;

procedure TGeneratedFilesRegressionTests.InvalidSinceNeverReachesDiff;
var
  mResult: TGeneratedFilesResult;
  mSince, mCall: string;
begin
  for mSince in TArray<string>.Create('--output=x', 'gibtesnicht') do
  begin
    FCalls := nil;
    mResult := TGeneratedFiles.Run('Ordner', mSince, Git());
    Assert.Contains(mResult.Error, mSince);
    for mCall in FCalls do
    begin
      Assert.IsFalse(mCall.StartsWith('diff'), mCall);
    end;
  end;
end;

procedure TGeneratedFilesRegressionTests.FailedDiffIsAnError;
var
  mResult: TGeneratedFilesResult;
begin
  FDiffFails := True;
  mResult := TGeneratedFiles.Run('Ordner', 'main', Git());
  Assert.Contains(mResult.Error, 'fatal: Zeitlimit');
  Assert.AreEqual(mResult.Error, TGeneratedFiles.Text(mResult));
end;

procedure TGeneratedFilesRegressionTests.ConflictedFileCountsOnce;
begin
  FListed := 'docs/Regeln.md'#10'docs/Regeln.md'#10'docs/Regeln.md'#10;
  Assert.AreEqual(1, Integer(Length(TGeneratedFiles.Run('Ordner', 'main', Git()).Files)));
end;

procedure TGeneratedFilesRegressionTests.DeletedFileCountsAsChanged;
var
  mResult: TGeneratedFilesResult;
begin
  FListed := '';
  FDeleted := 'docs/Weg.md'#10;
  mResult := TGeneratedFiles.Run('Ordner', 'main', Git());
  Assert.AreEqual('', mResult.Error);
  Assert.AreEqual(1, mResult.ChangedCount);
  Assert.AreEqual('docs/Weg.md', mResult.Files[0].Path);
  Assert.AreEqual('Tools/Update-RuleCatalog.ps1', mResult.Files[0].Script);
end;

initialization
  TDUnitX.RegisterTestFixture(TGeneratedFilesRegressionTests);

end.
