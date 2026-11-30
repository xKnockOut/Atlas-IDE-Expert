unit Core.Linter.ProjectIndex.Tests;

// Tests des Index eines Ziels (#2429): Units der Dateien im Index, Refresh nur nach Änderungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterProjectIndexTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Unit des Ordners im Index; ohne Änderung meldet Refresh nichts, nach dem Speichern die neue Routine.
    /// </summary>
    [Test]
    procedure RefreshPicksUpSavedFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Index.Contract,
  Core.CommandLine,
  Core.Linter.Settings,
  Core.Linter.ProjectIndex,
  Core.Workspace.Listings,
  Shell.Linter;

const
  cBefore = 'unit Wetter;'#13#10'interface'#13#10'function Sonne: Integer;'#13#10'implementation'#13#10 +
    'function Sonne: Integer;'#13#10'begin'#13#10'  Result := 1;'#13#10'end;'#13#10'end.'#13#10;
  cAfter = 'unit Wetter;'#13#10'interface'#13#10'function Sonne: Integer;'#13#10'function Regen: Integer;'#13#10 +
    'implementation'#13#10'function Sonne: Integer;'#13#10'begin'#13#10'  Result := 1;'#13#10'end;'#13#10 +
    'function Regen: Integer;'#13#10'begin'#13#10'  Result := 2;'#13#10'end;'#13#10'end.'#13#10;

procedure TLinterProjectIndexTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasProjectIndex' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllText(TPath.Combine(FFolder, 'Wetter.pas'), cBefore);
end;

procedure TLinterProjectIndexTests.TearDown;
begin
  TSharedUnitListings.Clear;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

function HasSymbol(const AIndex: ISymbolIndex; const AName: string): Boolean;
begin
  Result := Length(AIndex.FindSymbols(AName)) > 0;
end;

procedure TLinterProjectIndexTests.RefreshPicksUpSavedFile;
var
  mOptions: TCommandLineOptions;
  mTarget: TLinterTarget;
  mProject: TLinterProjectIndex;
  mFile: string;
begin
  mOptions := TCommandLineOptions.Parse(['--index-cache',
    TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache')]);
  Assert.IsTrue(TLinterTarget.Resolve(FFolder, mTarget));
  mProject := TLinterProjectIndex.Create(mOptions, mTarget, TLinterSettings.Load(mTarget.ConfigRoot),
    TLinterShell.Host);
  try
    Assert.IsTrue(HasSymbol(mProject.Index, 'Sonne'), 'Sonne');
    Assert.IsFalse(mProject.Refresh, 'unverändert');
    mFile := TPath.Combine(FFolder, 'Wetter.pas');
    TFile.WriteAllText(mFile, cAfter);
    TFile.SetLastWriteTime(mFile, Now + 1 / 24);
    Assert.IsTrue(mProject.Refresh, 'gespeichert');
    Assert.IsTrue(HasSymbol(mProject.Index, 'Regen'), 'Regen');
    Assert.IsFalse(mProject.Refresh, 'danach unverändert');
  finally
    mProject.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterProjectIndexTests);

end.
