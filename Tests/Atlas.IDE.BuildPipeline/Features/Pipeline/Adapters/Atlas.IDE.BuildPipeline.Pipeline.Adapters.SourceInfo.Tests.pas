unit Atlas.IDE.BuildPipeline.Pipeline.Adapters.SourceInfo.Tests;

// Tests für den Teilnehmer, der vor dem Bauen die Include-Datei mit dem Quelltextstand schreibt (#2628, #532), ohne
// IDE: Datei, Versionsschlüssel und Build-Nummer über die Compile-Ereignisse (#527) mit gefälschter Platte.

interface

uses
  DUnitX.TestFramework;

type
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
    /// <summary>#4569: Bricht eine spätere Prüfung den Build ab, stehen Versionsschlüssel und Build-Nummer wieder wie
    /// vorher.</summary>
    [Test]
    procedure CancelledBuildRestoresKeyAndBuildNumber;
    /// <summary>#4569: Bleibt ein Build ohne Ende, sichert der nächste nicht den geänderten Wert als alten.</summary>
    [Test]
    procedure SavedKeyIsNeverReplacedByAChangedOne;
    /// <summary>#4569: Ein späterer Abbruch nimmt die Build-Nummer eines fertigen Builds nicht zurück.</summary>
    [Test]
    procedure CancelKeepsTheNumberOfAFinishedBuild;
    /// <summary>#4569: Ein Abbruch ohne eigene Änderung schreibt nichts, auch keine leeren
    /// Projektoptionen.</summary>
    [Test]
    procedure CancelWithoutChangeWritesNothing;
    [Test]
    procedure UnreadableStateWritesNothing;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.SourceInfo,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.SourceInfo,
  Atlas.IDE.BuildPipeline.Pipeline.Adapters.SourceInfo,
  Atlas.Tests.PipelineSamples;

const
  cProject = 'C:\Work\App\App.dproj';

function Project(AKind: TAtlasCompileKind = TAtlasCompileKind.Build): TAtlasCompileProject;
begin
  Result := CompileProject(cProject, 'Release', 'Win64', AKind);
end;

function DefaultSettings: TAtlasSourceInfoSettings;
begin
  Result := Default(TAtlasSourceInfoSettings);
  Result.Enabled := True;
end;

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
  Current := SourceValues;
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

{ TAtlasSourceInfoParticipantTests }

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

procedure TAtlasSourceInfoParticipantTests.CancelledBuildRestoresKeyAndBuildNumber;
var
  mFake: TFake;
  mParticipant: TAtlasSourceInfoParticipant;
  mReason: string;
begin
  mFake := TFake.Create;
  mParticipant := mFake.Participant;
  try
    mFake.Settings.VersionKey := 'Comments';
    mFake.Settings.Increment := True;
    mFake.Options.Add('VerInfo_Keys', 'FileVersion=1.0.0.0');
    mFake.Options.Add('VerInfo_Build', '41');
    mParticipant.CancelCompile(Project, mReason);
    Assert.AreEqual('42', mFake.Options['VerInfo_Build'], 'erhöht');
    mParticipant.CompileCancelled(Project, 'andere Prüfung');
    Assert.AreEqual('FileVersion=1.0.0.0', mFake.Options['VerInfo_Keys']);
    Assert.AreEqual('41', mFake.Options['VerInfo_Build']);
  finally
    mParticipant.Free;
    mFake.Free;
  end;
end;

procedure TAtlasSourceInfoParticipantTests.SavedKeyIsNeverReplacedByAChangedOne;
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
    mFake.Current.Commit := 'def5678';
    mParticipant.CancelCompile(Project, mReason);
    Assert.AreEqual('FileVersion=1.0.0.0;Comments=main def5678', mFake.Options['VerInfo_Keys'], 'neuer Stand');
    mParticipant.ProjectFinished(Project, True, 10);
    Assert.AreEqual('FileVersion=1.0.0.0', mFake.Options['VerInfo_Keys']);
  finally
    mParticipant.Free;
    mFake.Free;
  end;
end;

procedure TAtlasSourceInfoParticipantTests.CancelKeepsTheNumberOfAFinishedBuild;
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
    mParticipant.ProjectFinished(Project, True, 10);
    mParticipant.CompileCancelled(Project, 'andere Prüfung');
    Assert.AreEqual('42', mFake.Options['VerInfo_Build']);
  finally
    mParticipant.Free;
    mFake.Free;
  end;
end;

procedure TAtlasSourceInfoParticipantTests.CancelWithoutChangeWritesNothing;
var
  mFake: TFake;
  mParticipant: TAtlasSourceInfoParticipant;
  mReason: string;
begin
  mFake := TFake.Create;
  mParticipant := mFake.Participant;
  try
    mParticipant.CancelCompile(Project, mReason);
    mParticipant.CompileCancelled(Project, 'andere Prüfung');
    Assert.AreEqual(0, Integer(mFake.Options.Count));
  finally
    mParticipant.Free;
    mFake.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSourceInfoParticipantTests);

end.
