/// Tests für „Block stagen“ (#898) zwischen Editor und Versionsverwaltung: Atlas.IDE.VersionControl.LineChanges.
/// Providers.Staging.
unit Atlas.IDE.VersionControl.LineChanges.Providers.Staging.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Staging,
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
    /// <summary>Pfad im Staging-Bereich; '' wie auf der Platte.</summary>
    FStagedPath: string;
    FStageOutcome: TAtlasVcsOutcome;
    /// <summary>Wie git die Datei ablegt.</summary>
    FForm: TAtlasVcsStagedForm;
    FVcs: IAtlasVersionControl;
    function NewStaging: IAtlasLineStaging;
    /// <summary>Nimmt den Block AChange zwischen Base und dem Puffer ALines auf.</summary>
    function Stage(const AFileName: string; const ALines: TArray<string>; AChange: Integer): TAtlasStageOutcome;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BlockIsStagedAlone;
    /// <summary>Im Staging-Bereich steht die Datei anders geschrieben: Der Patch nennt sie so (#4352).</summary>
    [Test]
    procedure PatchNamesThePathOfTheIndex;
    [Test]
    procedure StagedBlockIsUpToDate;
    [Test]
    procedure MixedPlaceIsRefused;
    [Test]
    procedure RefusedPatchIsAFailure;
    [Test]
    procedure FileOutsideTheWorkingCopyFails;
    [Test]
    procedure FileMissingInTheIndexFails;
    /// <summary>working-tree-encoding: Auf der Platte gilt die Codepage des Projekts, im Staging-Bereich
    /// UTF-8.</summary>
    [Test]
    procedure IndexInUtf8IgnoresTheCodePageOfTheProject;
    /// <summary>Staging-Bereich noch leer: neue Zeilen mit dem Umbruch des Puffers, mit LF, wenn git die Zeilenenden
    /// umwandelt.</summary>
    [Test]
    [TestCase('AsInTheBuffer', 'False')]
    [TestCase('NormalizedByGit', 'True')]
    procedure EmptyIndexTakesLineBreak(ALineFeeds: Boolean);
    [Test]
    procedure WithoutStagingAreaNothingIsOffered;
    [Test]
    procedure SettingSwitchesItOff;
  end;

implementation

uses
  System.IOUtils,
  Atlas.VersionControl.Repository.Detection,
  Atlas.VersionControl.Repository.Null,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.LineChanges,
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
    function StagedForm(const AFileName: string): TAtlasVcsStagedForm;
    function StagedPath(const AFileName: string): string;
    function StagePatch(const APatch: TBytes): TAtlasVcsOutcome;
    function StagingMarker: string;
    /// <inheritdoc/>
    function StagedStamp(out AStamp: string): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function UnstagedPaths(out APaths: TArray<string>): TAtlasVcsOutcome;
  end;

/// <summary>Stand im Repository.</summary>
function Base: TArray<string>;
begin
  Result := ['eins', 'zwei', 'drei', 'vier', 'fünf', ''];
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

function TStagingVcs.StagedForm(const AFileName: string): TAtlasVcsStagedForm;
begin
  Result := FTests.FForm;
end;

function TStagingVcs.StagedPath(const AFileName: string): string;
begin
  Result := FTests.FStagedPath;
  if (Result = '') and not TAtlasVcsDetection.RelativePath(Root, AFileName, Result) then
  begin
    Result := '';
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

function TStagingVcs.StagedStamp(out AStamp: string): TAtlasVcsOutcome;
begin
  AStamp := '';
  Result := TAtlasVcsOutcome.Failed;
end;

function TStagingVcs.UnstagedPaths(out APaths: TArray<string>): TAtlasVcsOutcome;
begin
  APaths := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

{ TAtlasLineStagingTests }

procedure TAtlasLineStagingTests.Setup;
begin
  FEnabled := True;
  FIndex := TEncoding.UTF8.GetBytes(string.Join(#10, Base));
  FPatch := '';
  FStageOutcome := TAtlasVcsOutcome.Ok;
  FForm := Default(TAtlasVcsStagedForm);
  FVcs := TStagingVcs.Create(Self);
end;

procedure TAtlasLineStagingTests.TearDown;
begin
  FVcs := nil;
  FIndex := nil;
  FPatch := '';
  FStagedPath := '';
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
  AChange: Integer): TAtlasStageOutcome;
var
  mDiff: TAtlasLineDiff;
begin
  mDiff := Default(TAtlasLineDiff);
  mDiff.Old := Base;
  mDiff.New := ALines;
  mDiff.Changes := TAtlasLineChanges.Compute(mDiff.Old, ALines);
  Result := NewStaging.Stage(FVcs, AFileName, mDiff, AChange);
end;

procedure TAtlasLineStagingTests.BlockIsStagedAlone;
begin
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Staged, Stage(Under(TPath.Combine('src', 'A.pas')),
    ['EINS', 'zwei', 'drei', 'vier', 'FÜNF', ''], 1));
  Assert.AreEqual('--- a/src/A.pas'#10'+++ b/src/A.pas'#10'@@ -2,4 +2,4 @@'#10' zwei'#10' drei'#10' vier'#10 +
    '-fünf'#10'+FÜNF'#10, FPatch, False);
end;

procedure TAtlasLineStagingTests.PatchNamesThePathOfTheIndex;
begin
  FStagedPath := 'Src/A.pas';
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Staged, Stage(Under(TPath.Combine('src', 'a.pas')),
    ['EINS', 'zwei', 'drei', 'vier', 'fünf', ''], 0));
  Assert.StartsWith('--- a/Src/A.pas'#10'+++ b/Src/A.pas'#10, FPatch, False);
end;

procedure TAtlasLineStagingTests.StagedBlockIsUpToDate;
begin
  FIndex := TEncoding.UTF8.GetBytes('EINS'#10'zwei'#10'drei'#10'vier'#10'fünf'#10);
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.UpToDate, Stage(Under('A.pas'),
    ['EINS', 'zwei', 'drei', 'vier', 'fünf', ''], 0));
  Assert.AreEqual('', FPatch);
end;

procedure TAtlasLineStagingTests.MixedPlaceIsRefused;
begin
  // Gestaged sind zwei Zeilen, im Puffer ist nur noch eine davon anders.
  FIndex := TEncoding.UTF8.GetBytes('EINS'#10'ZWEI'#10'drei'#10'vier'#10'fünf'#10);
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Mixed, Stage(Under('A.pas'),
    ['Eins', 'zwei', 'drei', 'vier', 'fünf', ''], 0));
  Assert.AreEqual('', FPatch);
end;

procedure TAtlasLineStagingTests.RefusedPatchIsAFailure;
begin
  FStageOutcome := TAtlasVcsOutcome.Failed;
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Failed, Stage(Under('A.pas'),
    ['EINS', 'zwei', 'drei', 'vier', 'fünf', ''], 0));
end;

procedure TAtlasLineStagingTests.FileOutsideTheWorkingCopyFails;
begin
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Failed, Stage(TPath.Combine(TPath.GetTempPath, 'B.pas'),
    ['EINS'], 0));
  Assert.AreEqual('', FPatch);
end;

procedure TAtlasLineStagingTests.FileMissingInTheIndexFails;
begin
  FIndex := nil;
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Failed, Stage(Under('A.pas'), ['EINS'], 0));
  Assert.AreEqual('', FPatch);
end;

procedure TAtlasLineStagingTests.IndexInUtf8IgnoresTheCodePageOfTheProject;
var
  mFolder: string;
begin
  mFolder := Under('Ansi');
  TDirectory.CreateDirectory(mFolder);
  try
    TFile.WriteAllText(TPath.Combine(mFolder, 'atlas.json'), '{"encoding": "1252"}');
    FForm.Utf8 := True;
    Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Staged, Stage(TPath.Combine(mFolder, 'A.pas'),
      ['eins', 'zwei', 'drei', 'vier', 'fünf und mehr', ''], 0));
    // FPatch ist als UTF-8 gelesen: Stünde der Umlaut in der Codepage 1252 darin, wäre er hier nicht mehr da.
    Assert.AreEqual('--- a/Ansi/A.pas'#10'+++ b/Ansi/A.pas'#10'@@ -2,4 +2,4 @@'#10' zwei'#10' drei'#10' vier'#10 +
      '-fünf'#10'+fünf und mehr'#10, FPatch, False);
  finally
    TDirectory.Delete(mFolder, True);
  end;
end;

procedure TAtlasLineStagingTests.EmptyIndexTakesLineBreak(ALineFeeds: Boolean);
var
  mDiff: TAtlasLineDiff;
  mLineBreak: string;
begin
  FIndex := TEncoding.UTF8.GetBytes('a');
  FForm.LineFeeds := ALineFeeds;
  mDiff := Default(TAtlasLineDiff);
  mDiff.Old := ['a'];
  mDiff.New := ['b', 'c', ''];
  mDiff.Changes := TAtlasLineChanges.Compute(mDiff.Old, mDiff.New);
  mDiff.LineBreak := #13#10;
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Staged, NewStaging.Stage(FVcs, Under('A.pas'), mDiff, 0));
  mLineBreak := #13#10;
  if ALineFeeds then
  begin
    mLineBreak := #10;
  end;
  Assert.AreEqual('--- a/A.pas'#10'+++ b/A.pas'#10'@@ -1 +1,2 @@'#10'-a'#10'\ No newline at end of file'#10'+b' +
    mLineBreak + '+c' + mLineBreak, FPatch, False);
end;

procedure TAtlasLineStagingTests.WithoutStagingAreaNothingIsOffered;
var
  mContent: TBytes;
begin
  FVcs := TAtlasNullVersionControl.Create(TAtlasVcsOutcome.Ok);
  Assert.IsFalse(NewStaging.StagedContent(FVcs, Under('A.pas'), mContent));
  Assert.AreEqual('', NewStaging.Marker(FVcs));
  Assert.AreEqual<TAtlasStageOutcome>(TAtlasStageOutcome.Failed, Stage(Under('A.pas'), ['EINS'], 0));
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
