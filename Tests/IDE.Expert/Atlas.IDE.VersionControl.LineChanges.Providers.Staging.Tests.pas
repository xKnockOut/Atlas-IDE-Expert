/// Tests für „Block stagen“ (#898) zwischen Editor und Versionsverwaltung: Atlas.IDE.VersionControl.LineChanges.
/// Providers.Staging.
unit Atlas.IDE.VersionControl.LineChanges.Providers.Staging.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Staging;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineStagingTests = class
  private
    FEnabled: Boolean;
    /// <summary>Inhalt im Staging-Bereich; nil, wenn die Datei dort nicht steht.</summary>
    FIndex: TBytes;
    FPatch: string;
    FStageOutcome: TAtlasVcsOutcome;
    FVcs: IAtlasVersionControl;
    function NewStaging: IAtlasLineStaging;
    function Stage(const AFileName: string; const ALines: TArray<string>; ALine, ACount: Integer): TAtlasStageOutcome;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BlockIsStagedAlone;
    [Test]
    procedure StagedBlockIsUpToDate;
    [Test]
    procedure RefusedPatchIsAFailure;
    [Test]
    procedure FileOutsideTheWorkingCopyFails;
    [Test]
    procedure FileMissingInTheIndexFails;
    [Test]
    procedure WithoutStagingAreaNothingIsOffered;
    [Test]
    procedure SettingSwitchesItOff;
  end;

implementation

uses
  System.IOUtils,
  Atlas.VersionControl.Repository.Contract.Staging,
  Atlas.VersionControl.Repository.Null,
  Atlas.IDE.VersionControl.LineChanges.Providers.Staging;

type
  /// <summary>Arbeitskopie mit festem Staging-Bereich.</summary>
  TStagingVcs = class(TAtlasNullVersionControl, IAtlasVersionControl, IAtlasVcsStaging)
  private
    FTests: TAtlasLineStagingTests;
  public
    constructor Create(ATests: TAtlasLineStagingTests);
    function WorkingCopy: TAtlasVcsWorkingCopy;
    function StagedContent(const AFileName: string; out AContent: TBytes): TAtlasVcsOutcome;
    function StagePatch(const APatch: TBytes): TAtlasVcsOutcome;
    function StagingMarker: string;
  end;

function Root: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'AtlasStaging');
end;

function Under(const AName: string): string;
begin
  Result := TPath.Combine(Root, AName);
end;

{ TStagingVcs }

constructor TStagingVcs.Create(ATests: TAtlasLineStagingTests);
begin
  inherited Create(TAtlasVcsOutcome.Ok);
  FTests := ATests;
end;

function TStagingVcs.WorkingCopy: TAtlasVcsWorkingCopy;
begin
  Result := TAtlasVcsWorkingCopy.Empty;
  Result.Root := Root;
end;

function TStagingVcs.StagedContent(const AFileName: string; out AContent: TBytes): TAtlasVcsOutcome;
begin
  AContent := FTests.FIndex;
  Result := TAtlasVcsOutcome.Ok;
  if AContent = nil then
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
end;

function TStagingVcs.StagePatch(const APatch: TBytes): TAtlasVcsOutcome;
begin
  FTests.FPatch := TEncoding.UTF8.GetString(APatch);
  Result := FTests.FStageOutcome;
end;

function TStagingVcs.StagingMarker: string;
begin
  Result := '';
end;

{ TAtlasLineStagingTests }

procedure TAtlasLineStagingTests.Setup;
begin
  FEnabled := True;
  FIndex := TEncoding.UTF8.GetBytes('eins'#10'zwei'#10'drei'#10'vier'#10'fünf'#10);
  FPatch := '';
  FStageOutcome := TAtlasVcsOutcome.Ok;
  FVcs := TStagingVcs.Create(Self);
end;

procedure TAtlasLineStagingTests.TearDown;
begin
  FVcs := nil;
  FIndex := nil;
  FPatch := '';
end;

function TAtlasLineStagingTests.NewStaging: IAtlasLineStaging;
begin
  Result := TAtlasLineStagingProvider.Create(
    function: Boolean
    begin
      Result := FEnabled;
    end);
end;

function TAtlasLineStagingTests.Stage(const AFileName: string; const ALines: TArray<string>;
  ALine, ACount: Integer): TAtlasStageOutcome;
begin
  Result := NewStaging.Stage(FVcs, AFileName, ALines, ALine, ACount);
end;

procedure TAtlasLineStagingTests.BlockIsStagedAlone;
begin
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Staged, Stage(Under(TPath.Combine('src', 'A.pas')),
    ['EINS', 'zwei', 'drei', 'vier', 'FÜNF', ''], 4, 1));
  Assert.AreEqual('--- a/src/A.pas'#10'+++ b/src/A.pas'#10'@@ -2,4 +2,4 @@'#10' zwei'#10' drei'#10' vier'#10 +
    '-fünf'#10'+FÜNF'#10, FPatch, False);
end;

procedure TAtlasLineStagingTests.StagedBlockIsUpToDate;
begin
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.UpToDate, Stage(Under('A.pas'),
    ['EINS', 'zwei', 'drei', 'vier', 'fünf', ''], 1, 1));
  Assert.AreEqual('', FPatch);
end;

procedure TAtlasLineStagingTests.RefusedPatchIsAFailure;
begin
  FStageOutcome := TAtlasVcsOutcome.Failed;
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Failed, Stage(Under('A.pas'),
    ['EINS', 'zwei', 'drei', 'vier', 'fünf', ''], 0, 1));
end;

procedure TAtlasLineStagingTests.FileOutsideTheWorkingCopyFails;
begin
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Failed, Stage(TPath.Combine(TPath.GetTempPath, 'B.pas'),
    ['EINS'], 0, 1));
  Assert.AreEqual('', FPatch);
end;

procedure TAtlasLineStagingTests.FileMissingInTheIndexFails;
begin
  FIndex := nil;
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Failed, Stage(Under('A.pas'), ['EINS'], 0, 1));
  Assert.AreEqual('', FPatch);
end;

procedure TAtlasLineStagingTests.WithoutStagingAreaNothingIsOffered;
var
  mContent: TBytes;
begin
  FVcs := TAtlasNullVersionControl.Create(TAtlasVcsOutcome.Ok);
  Assert.IsFalse(NewStaging.StagedContent(FVcs, Under('A.pas'), mContent));
  Assert.AreEqual('', NewStaging.Marker(FVcs));
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Failed, Stage(Under('A.pas'), ['EINS'], 0, 1));
end;

procedure TAtlasLineStagingTests.SettingSwitchesItOff;
begin
  Assert.IsTrue(NewStaging.Enabled);
  FEnabled := False;
  Assert.IsFalse(NewStaging.Enabled);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineStagingTests);

end.
