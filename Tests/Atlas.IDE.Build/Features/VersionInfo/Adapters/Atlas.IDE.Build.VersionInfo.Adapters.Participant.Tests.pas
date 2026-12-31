unit Atlas.IDE.Build.VersionInfo.Adapters.Participant.Tests;

// Teilnehmer der Versionsinfo (#790): Nur Make und Build des Benutzers melden sich, die Hintergrundprüfung, die
// Syntaxprüfung und das Bauen beim Öffnen nicht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasVersionInfoParticipantTests = class
  public
    [Test]
    procedure ReportsMakeAndBuildOfTheUser;
    [Test]
    procedure IgnoresEverythingTheUserDidNotBuild;
  end;

implementation

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.IDE.Build.VersionInfo.Contract,
  Atlas.IDE.Build.VersionInfo.Adapters.Participant;

function ProjectOf(AKind: TAtlasCompileKind; ABackground: Boolean; const ARequestedBy: string): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := 'C:\P\App.dproj';
  Result.Configuration := 'Release';
  Result.Platform := 'Win64';
  Result.Kind := AKind;
  Result.Background := ABackground;
  Result.RequestedBy := ARequestedBy;
end;

/// <summary>Was der Teilnehmer nach dem Compile AProject meldet; '' ohne Meldung.</summary>
function Reported(const AProject: TAtlasCompileProject; ASucceeded: Boolean): string;
var
  mText: string;
  mBuilt: TAtlasVersionBuilt;
  mParticipant: IAtlasCompileParticipant;
begin
  mText := '';
  mBuilt :=
    procedure(const AFile, AConfig, APlatform: string; ASuccess: Boolean)
    begin
      mText := AFile + '|' + AConfig + '|' + APlatform + '|failed';
      if ASuccess then
      begin
        mText := AFile + '|' + AConfig + '|' + APlatform + '|ok';
      end;
    end;
  mParticipant := TAtlasVersionInfoParticipant.Create(mBuilt);
  mParticipant.ProjectFinished(AProject, ASucceeded, 0);
  Result := mText;
end;

{ TAtlasVersionInfoParticipantTests }

procedure TAtlasVersionInfoParticipantTests.ReportsMakeAndBuildOfTheUser;
begin
  Assert.AreEqual('C:\P\App.dproj|Release|Win64|ok', Reported(ProjectOf(TAtlasCompileKind.Make, False, ''), True));
  Assert.AreEqual('C:\P\App.dproj|Release|Win64|failed',
    Reported(ProjectOf(TAtlasCompileKind.Build, False, 'mcp'), False));
end;

procedure TAtlasVersionInfoParticipantTests.IgnoresEverythingTheUserDidNotBuild;
begin
  Assert.AreEqual('', Reported(ProjectOf(TAtlasCompileKind.Build, True, ''), True), 'Hintergrundprüfung');
  Assert.AreEqual('', Reported(ProjectOf(TAtlasCompileKind.Build, False, 'open'), True), 'beim Öffnen');
  Assert.AreEqual('', Reported(ProjectOf(TAtlasCompileKind.Check, False, ''), True), 'Syntaxprüfung');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVersionInfoParticipantTests);

end.
