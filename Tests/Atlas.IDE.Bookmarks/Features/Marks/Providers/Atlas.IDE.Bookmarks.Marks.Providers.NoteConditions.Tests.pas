unit Atlas.IDE.Bookmarks.Marks.Providers.NoteConditions.Tests;

// Bedingungen der Erinnerungen an Notizen (#2553), wie die Shell sie aus den Antworten von Tracker und
// Versionsverwaltung bildet: Ohne Modul bzw. ohne Antwort bleibt die Bedingung offen und nennt den Grund.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Bookmarks.Marks.Contract.Services;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasNoteConditionsTests = class
  private
    /// <summary>Geprüfte Bedingungen.</summary>
    FConditions: IAtlasNoteConditions;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Kein Tracker und keine Antwort: offen, mit unterschiedlichem Grund.</summary>
    [Test]
    procedure MissingAnswersNameTheReason;
    /// <summary>Erledigtes Issue erfüllt die Bedingung, ein offenes nicht.</summary>
    [Test]
    procedure IssueStatusDecides;
    /// <summary>Ein Branch ohne eigene Commits vor dem Hauptbranch ist gemergt.</summary>
    [Test]
    procedure BranchWithoutOwnCommitsIsMerged;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Providers.NoteConditions;

{ TAtlasNoteConditionsTests }

procedure TAtlasNoteConditionsTests.Setup;
begin
  FConditions := TAtlasNoteConditions.Create;
end;

procedure TAtlasNoteConditionsTests.TearDown;
begin
  FConditions := nil;
end;

procedure TAtlasNoteConditionsTests.MissingAnswersNameTheReason;
begin
  Assert.AreEqual(Ord(TAtlasNoteCheck.Missing), Ord(FConditions.NoTracker.Check));
  Assert.AreEqual(Ord(TAtlasNoteCheck.Unknown), Ord(FConditions.Failed.Check));
  Assert.AreNotEqual('', FConditions.NoTracker.Reason);
  Assert.AreNotEqual('', FConditions.Failed.Reason);
  Assert.AreNotEqual(FConditions.NoTracker.Reason, FConditions.Failed.Reason);
end;

procedure TAtlasNoteConditionsTests.IssueStatusDecides;
begin
  Assert.AreEqual(Ord(TAtlasNoteCheck.Met), Ord(FConditions.Issue(TAtlasIssueWorkStatus.Resolved).Check));
  Assert.AreEqual(Ord(TAtlasNoteCheck.Waiting), Ord(FConditions.Issue(TAtlasIssueWorkStatus.Open).Check));
end;

procedure TAtlasNoteConditionsTests.BranchWithoutOwnCommitsIsMerged;
begin
  Assert.AreEqual(Ord(TAtlasNoteCheck.Met), Ord(FConditions.Merged('f', True, True, 0).Check));
  Assert.AreEqual(Ord(TAtlasNoteCheck.Waiting), Ord(FConditions.Merged('f', True, True, 3).Check));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNoteConditionsTests);

end.
