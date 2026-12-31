/// <summary>Tests der Rechte im Issue-Tracker (#2437): Stand je Projekt, eigene Issues und Fragen.</summary>
unit Atlas.IDE.Tracker.Issues.Contract.Rights.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Auskunft aus gelesenen Rechten und Projekt einer Frage.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerRightsContractTests = class
  public
    /// <summary>Ohne gelesene Rechte ist alles unbekannt, nichts fehlt.</summary>
    [Test]
    procedure NothingReadMeansUnknown;
    /// <summary>Ein überall erteiltes Recht gilt auch in einem unbekannten Projekt.</summary>
    [Test]
    procedure EverywhereCoversEveryProject;
    /// <summary>Je Projekt erteilt: dort vorhanden (ohne Groß-/Kleinschreibung), im anderen bekannten Projekt nicht.
    /// </summary>
    [Test]
    procedure MissingInKnownProjectIsDenied;
    /// <summary>In einem Projekt, zu dem die Antwort nichts sagt, bleibt ein fehlendes Recht unbekannt.</summary>
    [Test]
    procedure MissingInOtherProjectIsUnknown;
    /// <summary>Gilt das Recht noch an nicht zuzuordnenden Stellen, ist es unbekannt statt fehlend.</summary>
    [Test]
    procedure UnclearGrantIsUnknown;
    /// <summary>Wer Issues anlegen darf, darf die eigenen bearbeiten; ohne dieses Recht nicht.</summary>
    [Test]
    procedure OwnIssuesNeedCreateRight;
    /// <summary>Der Anmeldename wird nur gebraucht, wenn eine Auskunft vom Issue abhängt.</summary>
    [Test]
    procedure AsksForLoginOnlyForOwnIssues;
    /// <summary>Projekt einer Frage aus Kennung, Kürzel oder Ziel.</summary>
    [Test]
    procedure ProjectOfAsk;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.TestSupport;

/// <summary>Rechte in den Projekten ATL und WEB: alle benannten Rechte sind bekannt, keines ist erteilt.</summary>
function NoneGranted(ARights: TAtlasTrackerRightSet): TAtlasTrackerRights;
begin
  Result := TAtlasTrackerRights.Unknown;
  Result.Reported := ARights;
  Result.Projects := TArray<string>.Create('ATL', 'WEB');
end;

/// <summary>AExpected ist der Stand von ARight in AProject.</summary>
procedure CheckState(AExpected: TAtlasTrackerRightState; const ARights: TAtlasTrackerRights; const AProject: string;
  ARight: TAtlasTrackerRight);
begin
  Assert.AreEqual(Ord(AExpected), Ord(ARights.StateOf(AProject, ARight)), AProject);
end;

{ TAtlasTrackerRightsContractTests }

procedure TAtlasTrackerRightsContractTests.NothingReadMeansUnknown;
var
  mRight: TAtlasTrackerRight;
begin
  for mRight := Low(TAtlasTrackerRight) to High(TAtlasTrackerRight) do
  begin
    CheckState(TAtlasTrackerRightState.Unknown, TAtlasTrackerRights.Unknown, 'ATL', mRight);
  end;
end;

procedure TAtlasTrackerRightsContractTests.EverywhereCoversEveryProject;
var
  mRights: TAtlasTrackerRights;
begin
  mRights := NoneGranted([TAtlasTrackerRight.Comment]);
  mRights.Grants[TAtlasTrackerRight.Comment].Everywhere := True;
  CheckState(TAtlasTrackerRightState.Granted, mRights, 'ATL', TAtlasTrackerRight.Comment);
  CheckState(TAtlasTrackerRightState.Granted, mRights, 'NEU', TAtlasTrackerRight.Comment);
end;

procedure TAtlasTrackerRightsContractTests.MissingInKnownProjectIsDenied;
var
  mRights: TAtlasTrackerRights;
begin
  mRights := NoneGranted([TAtlasTrackerRight.UpdateIssue]);
  mRights.Grants[TAtlasTrackerRight.UpdateIssue].Projects := TArray<string>.Create('WEB');
  CheckState(TAtlasTrackerRightState.Granted, mRights, 'web', TAtlasTrackerRight.UpdateIssue);
  CheckState(TAtlasTrackerRightState.Denied, mRights, 'ATL', TAtlasTrackerRight.UpdateIssue);
  CheckState(TAtlasTrackerRightState.Unknown, mRights, 'ATL', TAtlasTrackerRight.LogTime);
end;

procedure TAtlasTrackerRightsContractTests.MissingInOtherProjectIsUnknown;
var
  mRights: TAtlasTrackerRights;
begin
  mRights := NoneGranted([TAtlasTrackerRight.UpdateIssue]);
  CheckState(TAtlasTrackerRightState.Unknown, mRights, 'NEU', TAtlasTrackerRight.UpdateIssue);
  CheckState(TAtlasTrackerRightState.Unknown, mRights, '', TAtlasTrackerRight.UpdateIssue);
end;

procedure TAtlasTrackerRightsContractTests.UnclearGrantIsUnknown;
var
  mRights: TAtlasTrackerRights;
begin
  mRights := NoneGranted([TAtlasTrackerRight.UpdateIssue]);
  mRights.Grants[TAtlasTrackerRight.UpdateIssue].Projects := TArray<string>.Create('WEB');
  mRights.Grants[TAtlasTrackerRight.UpdateIssue].Unclear := True;
  CheckState(TAtlasTrackerRightState.Granted, mRights, 'WEB', TAtlasTrackerRight.UpdateIssue);
  CheckState(TAtlasTrackerRightState.Unknown, mRights, 'ATL', TAtlasTrackerRight.UpdateIssue);
end;

procedure TAtlasTrackerRightsContractTests.OwnIssuesNeedCreateRight;
var
  mRights: TAtlasTrackerRights;
begin
  mRights := NoneGranted([TAtlasTrackerRight.CreateIssue, TAtlasTrackerRight.UpdateIssue,
    TAtlasTrackerRight.Comment]);
  mRights.OnOwnIssues := [TAtlasTrackerRight.UpdateIssue];
  mRights.Grants[TAtlasTrackerRight.CreateIssue].Projects := TArray<string>.Create('ATL');
  CheckState(TAtlasTrackerRightState.OwnOnly, mRights, 'ATL', TAtlasTrackerRight.UpdateIssue);
  CheckState(TAtlasTrackerRightState.Denied, mRights, 'ATL', TAtlasTrackerRight.Comment);
  CheckState(TAtlasTrackerRightState.Denied, mRights, 'WEB', TAtlasTrackerRight.UpdateIssue);
  // Sagt der Tracker nichts zum Anlegen, bleiben eigene Issues bearbeitbar.
  Exclude(mRights.Reported, TAtlasTrackerRight.CreateIssue);
  CheckState(TAtlasTrackerRightState.OwnOnly, mRights, 'WEB', TAtlasTrackerRight.UpdateIssue);
end;

procedure TAtlasTrackerRightsContractTests.AsksForLoginOnlyForOwnIssues;
var
  mRights: TAtlasTrackerRights;
begin
  mRights := NoneGranted([TAtlasTrackerRight.CreateIssue, TAtlasTrackerRight.UpdateIssue]);
  Assert.IsFalse(mRights.NeedsMe, 'ohne Recht für eigene Issues');
  mRights.OnOwnIssues := [TAtlasTrackerRight.UpdateIssue];
  Assert.IsFalse(mRights.NeedsMe, 'ohne Recht zum Anlegen');
  mRights.Grants[TAtlasTrackerRight.CreateIssue].Projects := TArray<string>.Create('WEB');
  Assert.IsTrue(mRights.NeedsMe, 'nur eigene Issues in WEB');
  mRights.Grants[TAtlasTrackerRight.UpdateIssue].Projects := TArray<string>.Create('WEB');
  Assert.IsFalse(mRights.NeedsMe, 'alle Issues in WEB');
end;

procedure TAtlasTrackerRightsContractTests.ProjectOfAsk;
begin
  Assert.AreEqual('WEB', TAtlasTrackerRightAsk.ForIssue(YouTrackTarget, ' WEB-12 ', 'anna').Project);
  Assert.AreEqual('MY-WEB', TAtlasTrackerRightAsk.ForIssue(YouTrackTarget, 'MY-WEB-7', '').Project);
  Assert.AreEqual('ATL', TAtlasTrackerRightAsk.ForIssue(YouTrackTarget, '', '').Project);
  Assert.AreEqual('WEB', TAtlasTrackerRightAsk.ForProject(YouTrackTarget, 'WEB').Project);
  Assert.AreEqual('MY-WEB', TAtlasTrackerRightAsk.ForProject(YouTrackTarget, 'MY-WEB').Project);
  Assert.AreEqual('ATL', TAtlasTrackerRightAsk.ForProject(YouTrackTarget, '').Project);
  Assert.AreEqual('beispiel/atlas', TAtlasTrackerRightAsk.ForIssue(GitHubTarget, '#753', '').Project);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerRightsContractTests);

end.
