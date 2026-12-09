unit Atlas.IDE.BuildPipeline.Pipeline.SourceInfo.Tests;

// Tests für die Include-Datei mit Angaben zum Quelltextstand (#2628, #532) ohne IDE: Text der Datei, wann sie neu
// geschrieben wird, Versionsschlüssel, Build-Nummer und der Ablauf über die Compile-Ereignisse (#527).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasSourceInfoTests = class
  public
    [Test]
    procedure TextHoldsTheConstants;
    [Test]
    procedure QuotesInValuesAreDoubled;
    [Test]
    procedure WithoutVcsValuesAreEmptyAndNotDirty;
    [Test]
    procedure DateLineAloneDoesNotMakeAMakeRewrite;
    [Test]
    procedure BuildAlwaysRefreshesTheDate;
    [Test]
    procedure MissingOrChangedFileIsWritten;
    [Test]
    procedure DefaultFileSitsNextToTheProject;
    [Test]
    procedure GivenFileIsResolvedAgainstTheProjectFolder;
    [Test]
    procedure KeyValueNamesBranchCommitAndDirtyMark;
    [Test]
    procedure WithKeySetsReplacesAndKeepsOthers;
    [Test]
    procedure AppliesOnlyToUserBuildsOfMakeAndBuild;
  end;

  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasSourceInfoParticipantTests = class
  public
    [Test]
    procedure WritesTheFileBeforeTheBuildAndNeverCancels;
    [Test]
    procedure MakeWithUnchangedStateKeepsTheFile;
    [Test]
    procedure DisabledAndJobsWriteNothing;
    [Test]
    procedure VersionKeyIsSetForTheBuildAndRestored;
    [Test]
    procedure IncrementRaisesTheBuildNumber;
    [Test]
    procedure UnreadableStateWritesNothing;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.BuildPipeline.Pipeline.SourceInfo;

const
  cProject = 'C:\Work\App\App.dproj';

function Values(const ACommit: string = 'abc1234'; ADirty: Boolean = False): TAtlasSourceInfoValues;
begin
  Result := Default(TAtlasSourceInfoValues);
  Result.Vcs := 'git';
  Result.Commit := ACommit;
  Result.Branch := 'main';
  Result.Dirty := ADirty;
  Result.Date := '2026-12-09 08:00:00';
  Result.Configuration := 'Release';
  Result.Platform := 'Win64';
end;

function Project(AKind: TAtlasCompileKind = TAtlasCompileKind.Build): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := cProject;
  Result.Kind := AKind;
  Result.Configuration := 'Release';
  Result.Platform := 'Win64';
end;

function DefaultSettings: TAtlasSourceInfoSettings;
begin
  Result := Default(TAtlasSourceInfoSettings);
  Result.Enabled := True;
end;

{ TAtlasSourceInfoTests }

procedure TAtlasSourceInfoTests.TextHoldsTheConstants;
var
  mText: string;
begin
  mText := TAtlasSourceInfo.Text(Values('abc1234', True));
  Assert.IsTrue(mText.Contains('cBuildCommit = ''abc1234'';'), 'commit');
  Assert.IsTrue(mText.Contains('cBuildBranch = ''main'';'), 'branch');
  Assert.IsTrue(mText.Contains('cBuildDirty = True;'), 'dirty');
  Assert.IsTrue(mText.Contains('cBuildDate = ''2026-12-09 08:00:00'';'), 'date');
  Assert.IsTrue(mText.Contains('cBuildConfig = ''Release'';'), 'config');
  Assert.IsTrue(mText.Contains('cBuildPlatform = ''Win64'';'), 'platform');
  Assert.IsTrue(mText.Contains('cBuildVcs = ''git'';'), 'vcs');
  Assert.IsTrue(mText.Contains(TAtlasSourceInfo.cHeader), 'header');
end;

procedure TAtlasSourceInfoTests.QuotesInValuesAreDoubled;
var
  mValues: TAtlasSourceInfoValues;
begin
  mValues := Values;
  mValues.Branch := 'it''s';
  Assert.IsTrue(TAtlasSourceInfo.Text(mValues).Contains('cBuildBranch = ''it''''s'';'));
end;

procedure TAtlasSourceInfoTests.WithoutVcsValuesAreEmptyAndNotDirty;
var
  mText: string;
begin
  mText := TAtlasSourceInfo.Text(Default(TAtlasSourceInfoValues));
  Assert.IsTrue(mText.Contains('cBuildCommit = '''';'), 'commit');
  Assert.IsTrue(mText.Contains('cBuildDirty = False;'), 'dirty');
  Assert.IsTrue(mText.Contains('cBuildVcs = '''';'), 'vcs');
end;

procedure TAtlasSourceInfoTests.DateLineAloneDoesNotMakeAMakeRewrite;
var
  mOld: TAtlasSourceInfoValues;
  mNew: TAtlasSourceInfoValues;
begin
  mOld := Values;
  mNew := Values;
  mNew.Date := '2026-12-09 09:30:00';
  Assert.IsFalse(TAtlasSourceInfo.NeedsWrite(TAtlasSourceInfo.Text(mOld), TAtlasSourceInfo.Text(mNew),
    TAtlasCompileKind.Make));
  mNew.Commit := 'def5678';
  Assert.IsTrue(TAtlasSourceInfo.NeedsWrite(TAtlasSourceInfo.Text(mOld), TAtlasSourceInfo.Text(mNew),
    TAtlasCompileKind.Make));
end;

procedure TAtlasSourceInfoTests.BuildAlwaysRefreshesTheDate;
var
  mOld: TAtlasSourceInfoValues;
  mNew: TAtlasSourceInfoValues;
begin
  mOld := Values;
  mNew := Values;
  mNew.Date := '2026-12-09 09:30:00';
  Assert.IsTrue(TAtlasSourceInfo.NeedsWrite(TAtlasSourceInfo.Text(mOld), TAtlasSourceInfo.Text(mNew),
    TAtlasCompileKind.Build));
  Assert.IsFalse(TAtlasSourceInfo.NeedsWrite(TAtlasSourceInfo.Text(mOld), TAtlasSourceInfo.Text(mOld),
    TAtlasCompileKind.Build));
end;

procedure TAtlasSourceInfoTests.MissingOrChangedFileIsWritten;
begin
  Assert.IsTrue(TAtlasSourceInfo.NeedsWrite('', TAtlasSourceInfo.Text(Values), TAtlasCompileKind.Make), 'missing');
  Assert.IsTrue(TAtlasSourceInfo.NeedsWrite('const x = 1;', TAtlasSourceInfo.Text(Values), TAtlasCompileKind.Make),
    'foreign');
end;

procedure TAtlasSourceInfoTests.DefaultFileSitsNextToTheProject;
begin
  Assert.AreEqual('C:\Work\App\App.BuildInfo.inc', TAtlasSourceInfo.FileNameFor(cProject, ''));
end;

procedure TAtlasSourceInfoTests.GivenFileIsResolvedAgainstTheProjectFolder;
begin
  Assert.AreEqual('C:\Work\App\Source\Info.inc', TAtlasSourceInfo.FileNameFor(cProject, 'Source\Info.inc'));
  Assert.AreEqual('D:\Gen\Info.inc', TAtlasSourceInfo.FileNameFor(cProject, 'D:\Gen\Info.inc'));
end;

procedure TAtlasSourceInfoTests.KeyValueNamesBranchCommitAndDirtyMark;
begin
  Assert.AreEqual('main abc1234', TAtlasSourceInfo.KeyValue(Values));
  Assert.AreEqual('main abc1234 *', TAtlasSourceInfo.KeyValue(Values('abc1234', True)));
  Assert.AreEqual('', TAtlasSourceInfo.KeyValue(Default(TAtlasSourceInfoValues)));
end;

procedure TAtlasSourceInfoTests.WithKeySetsReplacesAndKeepsOthers;
begin
  Assert.AreEqual('Comments=x', TAtlasSourceInfo.WithKey('', 'Comments', 'x'));
  Assert.AreEqual('FileVersion=1.0.0.0;Comments=x', TAtlasSourceInfo.WithKey('FileVersion=1.0.0.0', 'Comments', 'x'));
  Assert.AreEqual('Comments=y;FileVersion=1.0.0.0',
    TAtlasSourceInfo.WithKey('Comments=x;FileVersion=1.0.0.0', 'comments', 'y'));
end;

procedure TAtlasSourceInfoTests.AppliesOnlyToUserBuildsOfMakeAndBuild;
var
  mProject: TAtlasCompileProject;
  mSettings: TAtlasSourceInfoSettings;
begin
  Assert.IsTrue(TAtlasSourceInfo.Applies(DefaultSettings, Project(TAtlasCompileKind.Make)), 'make');
  Assert.IsTrue(TAtlasSourceInfo.Applies(DefaultSettings, Project(TAtlasCompileKind.Build)), 'build');
  Assert.IsFalse(TAtlasSourceInfo.Applies(DefaultSettings, Project(TAtlasCompileKind.Check)), 'check');
  Assert.IsFalse(TAtlasSourceInfo.Applies(DefaultSettings, Project(TAtlasCompileKind.Clean)), 'clean');
  mProject := Project;
  mProject.Background := True;
  Assert.IsFalse(TAtlasSourceInfo.Applies(DefaultSettings, mProject), 'background');
  mProject := Project;
  mProject.RequestedBy := 'mcp';
  Assert.IsFalse(TAtlasSourceInfo.Applies(DefaultSettings, mProject), 'job');
  mSettings := DefaultSettings;
  mSettings.Enabled := False;
  Assert.IsFalse(TAtlasSourceInfo.Applies(mSettings, Project), 'off');
end;

{ TAtlasSourceInfoParticipantTests }

type
  /// <summary>Gefälschte Platte und Projektoptionen.</summary>
  TFake = class
  public
    Files: TDictionary<string, string>;
    Options: TDictionary<string, string>;
    Writes: Integer;
    Settings: TAtlasSourceInfoSettings;
    Current: TAtlasSourceInfoValues;
    Readable: Boolean;
    constructor Create;
    destructor Destroy; override;
    function Participant: TAtlasSourceInfoParticipant;
  end;

constructor TFake.Create;
begin
  inherited Create;
  Files := TDictionary<string, string>.Create;
  Options := TDictionary<string, string>.Create;
  Settings := DefaultSettings;
  Current := Values;
  Readable := True;
end;

destructor TFake.Destroy;
begin
  Files.Free;
  Options.Free;
  inherited Destroy;
end;

function TFake.Participant: TAtlasSourceInfoParticipant;
var
  mIo: TAtlasSourceInfoIo;
begin
  mIo := Default(TAtlasSourceInfoIo);
  mIo.ReadFile :=
    function(const AFileName: string): string
    begin
      if not Files.TryGetValue(AFileName, Result) then
      begin
        Result := '';
      end;
    end;
  mIo.WriteFile :=
    procedure(const AFileName, AText: string)
    begin
      Files.AddOrSetValue(AFileName, AText);
      Inc(Writes);
    end;
  mIo.ReadOption :=
    function(const AProject, AName: string): string
    begin
      if not Options.TryGetValue(AName, Result) then
      begin
        Result := '';
      end;
    end;
  mIo.WriteOption :=
    procedure(const AProject, AName, AValue: string)
    begin
      Options.AddOrSetValue(AName, AValue);
    end;
  Result := TAtlasSourceInfoParticipant.Create(
    function(const AProject: TAtlasCompileProject): TAtlasSourceInfoSettings
    begin
      Result := Settings;
    end,
    function(const AProject: TAtlasCompileProject; out AValues: TAtlasSourceInfoValues): Boolean
    begin
      AValues := Current;
      Result := Readable;
    end, mIo);
end;

procedure TAtlasSourceInfoParticipantTests.WritesTheFileBeforeTheBuildAndNeverCancels;
var
  mFake: TFake;
  mParticipant: TAtlasSourceInfoParticipant;
  mReason: string;
begin
  mFake := TFake.Create;
  mParticipant := mFake.Participant;
  try
    Assert.IsFalse(mParticipant.CancelCompile(Project, mReason));
    Assert.AreEqual(1, mFake.Writes);
    Assert.IsTrue(mFake.Files['C:\Work\App\App.BuildInfo.inc'].Contains('cBuildCommit = ''abc1234'';'));
  finally
    mParticipant.Free;
    mFake.Free;
  end;
end;

procedure TAtlasSourceInfoParticipantTests.MakeWithUnchangedStateKeepsTheFile;
var
  mFake: TFake;
  mParticipant: TAtlasSourceInfoParticipant;
  mReason: string;
begin
  mFake := TFake.Create;
  mParticipant := mFake.Participant;
  try
    mParticipant.CancelCompile(Project(TAtlasCompileKind.Make), mReason);
    mFake.Current.Date := '2026-12-09 10:00:00';
    mParticipant.CancelCompile(Project(TAtlasCompileKind.Make), mReason);
    Assert.AreEqual(1, mFake.Writes, 'make');
    mParticipant.CancelCompile(Project(TAtlasCompileKind.Build), mReason);
    Assert.AreEqual(2, mFake.Writes, 'build');
  finally
    mParticipant.Free;
    mFake.Free;
  end;
end;

procedure TAtlasSourceInfoParticipantTests.DisabledAndJobsWriteNothing;
var
  mFake: TFake;
  mParticipant: TAtlasSourceInfoParticipant;
  mProject: TAtlasCompileProject;
  mReason: string;
begin
  mFake := TFake.Create;
  mParticipant := mFake.Participant;
  try
    mFake.Settings.Enabled := False;
    mParticipant.CancelCompile(Project, mReason);
    mFake.Settings.Enabled := True;
    mProject := Project;
    mProject.RequestedBy := 'mcp';
    mParticipant.CancelCompile(mProject, mReason);
    Assert.AreEqual(0, mFake.Writes);
  finally
    mParticipant.Free;
    mFake.Free;
  end;
end;

procedure TAtlasSourceInfoParticipantTests.VersionKeyIsSetForTheBuildAndRestored;
var
  mFake: TFake;
  mParticipant: TAtlasSourceInfoParticipant;
  mReason: string;
begin
  mFake := TFake.Create;
  mParticipant := mFake.Participant;
  try
    mFake.Settings.VersionKey := 'Comments';
    mFake.Options.Add('VerInfo_Keys', 'FileVersion=1.0.0.0');
    mParticipant.CancelCompile(Project, mReason);
    Assert.AreEqual('FileVersion=1.0.0.0;Comments=main abc1234', mFake.Options['VerInfo_Keys'], 'set');
    mParticipant.ProjectFinished(Project, True, 10);
    Assert.AreEqual('FileVersion=1.0.0.0', mFake.Options['VerInfo_Keys'], 'restored');
  finally
    mParticipant.Free;
    mFake.Free;
  end;
end;

procedure TAtlasSourceInfoParticipantTests.IncrementRaisesTheBuildNumber;
var
  mFake: TFake;
  mParticipant: TAtlasSourceInfoParticipant;
  mReason: string;
begin
  mFake := TFake.Create;
  mParticipant := mFake.Participant;
  try
    mFake.Settings.Increment := True;
    mFake.Options.Add('VerInfo_Build', '41');
    mParticipant.CancelCompile(Project, mReason);
    Assert.AreEqual('42', mFake.Options['VerInfo_Build']);
  finally
    mParticipant.Free;
    mFake.Free;
  end;
end;

procedure TAtlasSourceInfoParticipantTests.UnreadableStateWritesNothing;
var
  mFake: TFake;
  mParticipant: TAtlasSourceInfoParticipant;
  mReason: string;
begin
  mFake := TFake.Create;
  mParticipant := mFake.Participant;
  try
    mFake.Readable := False;
    Assert.IsFalse(mParticipant.CancelCompile(Project, mReason));
    Assert.AreEqual(0, mFake.Writes);
  finally
    mParticipant.Free;
    mFake.Free;
  end;
end;

end.
