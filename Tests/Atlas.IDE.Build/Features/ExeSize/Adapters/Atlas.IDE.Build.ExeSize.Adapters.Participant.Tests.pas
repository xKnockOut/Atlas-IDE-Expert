unit Atlas.IDE.Build.ExeSize.Adapters.Participant.Tests;

// Teilnehmer „Größe der exe“ (#559), ohne IDE: gemeldet wird nur nach einem
// erfolgreichen Build des Benutzers und nur mit eingeschalteter Einstellung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasExeSizeParticipantTests = class
  private
    FWanted: Boolean;
    FReported: string;
    /// <summary>Ein Build des Benutzers, für den der Teilnehmer meldet.</summary>
    function UserBuild: TAtlasCompileProject;
    /// <summary>Lässt den Teilnehmer das Ende von AProject sehen; Meldungen landen in FReported.</summary>
    procedure Finish(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
  public
    /// <summary>Einstellung an, nichts gemeldet.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Text frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Make und Build des Benutzers melden Projekt, Konfiguration und Plattform.</summary>
    [Test]
    procedure UserBuildIsReported;
    /// <summary>Ein fehlgeschlagener Build meldet nichts.</summary>
    [Test]
    procedure FailedBuildIsIgnored;
    /// <summary>Ausgeschaltete Einstellung: keine Meldung.</summary>
    [Test]
    procedure SwitchedOffReportsNothing;
    /// <summary>Hintergrundläufe und Aufträge zählen nicht.</summary>
    [Test]
    procedure BackgroundAndRequestsAreIgnored;
    /// <summary>Eine Syntaxprüfung erzeugt kein Programm.</summary>
    [Test]
    procedure SyntaxCheckIsIgnored;
  end;

implementation

uses
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.IDE.Build.ExeSize.Adapters.Participant;

procedure TAtlasExeSizeParticipantTests.Setup;
begin
  FWanted := True;
  FReported := '';
end;

procedure TAtlasExeSizeParticipantTests.TearDown;
begin
  FReported := '';
end;

function TAtlasExeSizeParticipantTests.UserBuild: TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := 'C:\P\App.dproj';
  Result.Kind := TAtlasCompileKind.Make;
  Result.Configuration := 'Debug';
  Result.Platform := 'Win64';
end;

procedure TAtlasExeSizeParticipantTests.Finish(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
var
  mParticipant: IAtlasCompileParticipant;
begin
  mParticipant := TAtlasExeSizeParticipant.Create(
    function: Boolean
    begin
      Result := FWanted;
    end,
    procedure(const AFile, AConfig, APlatform: string)
    begin
      FReported := FReported + AFile + '|' + AConfig + '|' + APlatform + ';';
    end);
  mParticipant.ProjectFinished(AProject, ASucceeded, 1);
end;

procedure TAtlasExeSizeParticipantTests.UserBuildIsReported;
var
  mProject: TAtlasCompileProject;
begin
  mProject := UserBuild;
  Finish(mProject, True);
  Assert.AreEqual('C:\P\App.dproj|Debug|Win64;', FReported);
  FReported := '';
  mProject.Kind := TAtlasCompileKind.Build;
  Finish(mProject, True);
  Assert.AreEqual('C:\P\App.dproj|Debug|Win64;', FReported);
end;

procedure TAtlasExeSizeParticipantTests.FailedBuildIsIgnored;
begin
  Finish(UserBuild, False);
  Assert.AreEqual('', FReported);
end;

procedure TAtlasExeSizeParticipantTests.SwitchedOffReportsNothing;
begin
  FWanted := False;
  Finish(UserBuild, True);
  Assert.AreEqual('', FReported);
end;

procedure TAtlasExeSizeParticipantTests.BackgroundAndRequestsAreIgnored;
var
  mProject: TAtlasCompileProject;
begin
  mProject := UserBuild;
  mProject.Background := True;
  Finish(mProject, True);
  mProject := UserBuild;
  mProject.RequestedBy := 'mcp';
  Finish(mProject, True);
  Assert.AreEqual('', FReported);
end;

procedure TAtlasExeSizeParticipantTests.SyntaxCheckIsIgnored;
var
  mProject: TAtlasCompileProject;
begin
  mProject := UserBuild;
  mProject.Kind := TAtlasCompileKind.Check;
  Finish(mProject, True);
  Assert.AreEqual('', FReported);
end;

end.
