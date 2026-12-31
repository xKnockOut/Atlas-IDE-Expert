unit Atlas.IDE.Tracker.Issues.Internals.HandoffPlan.Tests;

// Notiz an ein Issue weitergeben (#3336), Teil des Trackers ohne IDE: Entwurf und Ort aus der Notiz, Auswahl der
// bekannten Issues, Text im Kommentarfeld und wann eine Weitergabe als erledigt gilt.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.IssueHandoff,
  Atlas.IDE.Tracker.Issues.Internals.HandoffPlan;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasHandoffPlanTests = class
  private
    FJobs: TAtlasHandoffJobs;
    /// <summary>Erledigte Weitergaben in der Reihenfolge ihrer Rückmeldung.</summary>
    FDone: string;
    /// <summary>Rückmeldung, die AName an FDone hängt.</summary>
    function Done(const AName: string): TProc;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure InputTakesNoteAndHead;
    [Test]
    procedure PlaceIsLineOfNote;
    /// <summary>Verwaiste Notiz: Atlas ändert den Code nicht.</summary>
    [Test]
    procedure OrphanHasNoPlace;
    /// <summary>Jedes Issue einmal, in der Reihenfolge der Listen; die Kennung zählt ohne Groß-/Kleinschreibung.
    /// </summary>
    [Test]
    procedure KnownIssuesOnce;
    [Test]
    procedure DraftFollowsTypedText;
    /// <summary>Zweimal weitergegeben (z. B. nach dem Schließen des Fensters): Der gespeicherte Entwurf steht schon
    /// da.</summary>
    [Test]
    procedure SameDraftIsNotRepeated;
    /// <summary>Der Entwurf kommt genau einmal ins Feld, und nur in das seines Issues.</summary>
    [Test]
    procedure DraftIsTakenOnce;
    [Test]
    procedure SentCommentWithNoteIsDone;
    /// <summary>Anderer Text gesendet: Die Notiz ist nicht weitergegeben.</summary>
    [Test]
    procedure SentCommentWithoutNoteIsNotDone;
    /// <summary>Noch nicht im Feld: Ein gesendeter Kommentar gehört nicht zu dieser Weitergabe.</summary>
    [Test]
    procedure WaitingDraftIsNotSent;
    /// <summary>Das Issue hat nach einem Projektwechsel eine andere Kennung: Wartende und schon eingesetzte Entwürfe
    /// gelten dort, die anderer Issues bleiben.</summary>
    [Test]
    procedure MovedIssueKeepsItsNotes;
    [Test]
    procedure FinishedOnlyOnSuccess;
    /// <summary>Nach dem Abmelden des Aufrufers kommt keine Rückmeldung mehr an (Regel 3); der Entwurf bleibt.
    /// </summary>
    [Test]
    procedure ForgetDropsCallbacksOnly;
  end;

implementation

uses
  Atlas.Text.Notes.Handoff,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

const
  cTracker = 'github.com/beispiel/atlas';
  cDraft = 'Rundung prüfen'#10#10'Stelle: `Kunde.pas:43`'#10;

function Note(ALine: Integer): TAtlasIssueHandoffNote;
begin
  Result := Default(TAtlasIssueHandoffNote);
  Result.Project := 'C:\Proj\Demo.dproj';
  Result.Text := 'Rundung prüfen';
  Result.FileName := 'C:\Proj\Source\Kunde.pas';
  Result.Line := ALine;
  Result.Method := 'TKunde.Runde';
  Result.LineText := '  Result := 0;';
end;

function Issue(const AKey, ATitle: string): TAtlasTrackerIssue;
begin
  Result := TAtlasTrackerIssue.Empty;
  Result.Key := AKey;
  Result.Title := ATitle;
end;

{ TAtlasHandoffPlanTests }

procedure TAtlasHandoffPlanTests.Setup;
begin
  FJobs := TAtlasHandoffJobs.Create;
  FDone := '';
end;

procedure TAtlasHandoffPlanTests.TearDown;
begin
  FreeAndNil(FJobs);
  FDone := '';
end;

function TAtlasHandoffPlanTests.Done(const AName: string): TProc;
begin
  Result :=
    procedure
    begin
      FDone := FDone + AName + ';';
    end;
end;

procedure TAtlasHandoffPlanTests.InputTakesNoteAndHead;
var
  mInput: TNoteHandoffInput;
begin
  mInput := TAtlasHandoffPlan.InputOf(Note(42), ['', 'C:\Proj'], 'feature/7', '0123abcd');
  Assert.AreEqual('`Source/Kunde.pas:43` (TKunde.Runde)', TNoteHandoff.Location(mInput));
  Assert.AreEqual('Rundung prüfen', mInput.Text);
  Assert.AreEqual('feature/7', mInput.Branch);
  Assert.AreEqual('0123abcd', mInput.Commit);
end;

procedure TAtlasHandoffPlanTests.PlaceIsLineOfNote;
var
  mPlace: TAtlasNewIssuePlace;
begin
  mPlace := TAtlasHandoffPlan.PlaceOf(Note(42));
  Assert.IsTrue(mPlace.Valid);
  Assert.AreEqual('C:\Proj\Source\Kunde.pas', mPlace.FileName);
  Assert.AreEqual(43, mPlace.Line);
  Assert.AreEqual('  Result := 0;', mPlace.LineText);
end;

procedure TAtlasHandoffPlanTests.OrphanHasNoPlace;
begin
  Assert.IsFalse(TAtlasHandoffPlan.PlaceOf(Note(-1)).Valid);
end;

procedure TAtlasHandoffPlanTests.KnownIssuesOnce;
var
  mKnown: TArray<TAtlasIssueHandoffIssue>;
begin
  mKnown := TAtlasHandoffPlan.KnownIssues([TArray<TAtlasTrackerIssue>.Create(Issue('ATL-2', 'Zwei'),
    Issue('ATL-1', 'Eins')), TArray<TAtlasTrackerIssue>.Create(Issue('atl-1', 'noch einmal'), Issue('', 'ohne'),
    Issue('ATL-3', 'Drei'))]);
  Assert.AreEqual(3, Integer(Length(mKnown)));
  Assert.AreEqual('ATL-2', mKnown[0].Key);
  Assert.AreEqual('Eins', mKnown[1].Title);
  Assert.AreEqual('ATL-3', mKnown[2].Key);
end;

procedure TAtlasHandoffPlanTests.DraftFollowsTypedText;
begin
  Assert.AreEqual('Neu', TAtlasHandoffPlan.WithDraft('  '#13#10, 'Neu'), 'leeres Feld');
  Assert.AreEqual('Schon da'#13#10#13#10'Neu', TAtlasHandoffPlan.WithDraft('Schon da'#13#10, 'Neu'));
end;

procedure TAtlasHandoffPlanTests.SameDraftIsNotRepeated;
const
  cTyped = 'Vorweg'#13#10'Rundung prüfen'#13#10#13#10'Stelle: `Kunde.pas:43`';
begin
  Assert.AreEqual(cTyped, TAtlasHandoffPlan.WithDraft(cTyped, cDraft));
end;

procedure TAtlasHandoffPlanTests.DraftIsTakenOnce;
begin
  FJobs.Add(cTracker, 'ATL-1', cDraft, Done('a'));
  Assert.AreEqual('', FJobs.TakeDraft(cTracker, 'ATL-2'), 'anderes Issue');
  Assert.AreEqual('', FJobs.TakeDraft('gitlab.com/x', 'ATL-1'), 'anderer Tracker');
  Assert.AreEqual(cDraft, FJobs.TakeDraft(cTracker, 'atl-1'));
  Assert.AreEqual('', FJobs.TakeDraft(cTracker, 'ATL-1'), 'nur einmal');
end;

procedure TAtlasHandoffPlanTests.SentCommentWithNoteIsDone;
begin
  FJobs.Add(cTracker, 'ATL-1', cDraft, Done('a'));
  FJobs.Add(cTracker, 'ATL-2', cDraft, Done('b'));
  FJobs.TakeDraft(cTracker, 'ATL-1');
  FJobs.TakeDraft(cTracker, 'ATL-2');
  FJobs.Sent(cTracker, 'ATL-1', 'Vorweg.'#10'  Rundung prüfen  '#10'Bitte ansehen.');
  Assert.AreEqual('a;', FDone);
  FJobs.Sent(cTracker, 'ATL-1', cDraft);
  Assert.AreEqual('a;', FDone, 'nur einmal');
end;

procedure TAtlasHandoffPlanTests.SentCommentWithoutNoteIsNotDone;
begin
  FJobs.Add(cTracker, 'ATL-1', cDraft, Done('a'));
  FJobs.TakeDraft(cTracker, 'ATL-1');
  FJobs.Sent(cTracker, 'ATL-1', 'Etwas ganz anderes');
  Assert.AreEqual('', FDone);
end;

procedure TAtlasHandoffPlanTests.WaitingDraftIsNotSent;
begin
  FJobs.Add(cTracker, 'ATL-1', cDraft, Done('a'));
  FJobs.Sent(cTracker, 'ATL-1', cDraft);
  Assert.AreEqual('', FDone);
  Assert.AreEqual(cDraft, FJobs.TakeDraft(cTracker, 'ATL-1'), 'wartet weiter');
end;

procedure TAtlasHandoffPlanTests.MovedIssueKeepsItsNotes;
begin
  FJobs.Add(cTracker, 'ATL-1', cDraft, Done('a'));
  FJobs.TakeDraft(cTracker, 'ATL-1');
  FJobs.Add(cTracker, 'ATL-1', 'Summe prüfen', Done('b'));
  FJobs.Add(cTracker, 'ATL-2', 'Rand prüfen', Done('c'));
  FJobs.Move(cTracker, 'atl-1', 'github.com/beispiel/neu', 'NEU-7');
  Assert.AreEqual('', FJobs.TakeDraft(cTracker, 'ATL-1'));
  Assert.AreEqual('Summe prüfen', FJobs.TakeDraft('github.com/beispiel/neu', 'NEU-7'), 'der wartende');
  FJobs.Sent('github.com/beispiel/neu', 'NEU-7', cDraft);
  Assert.AreEqual('a;', FDone, 'der eingesetzte');
  Assert.AreEqual('Rand prüfen', FJobs.TakeDraft(cTracker, 'ATL-2'));
end;

procedure TAtlasHandoffPlanTests.FinishedOnlyOnSuccess;
var
  mFirst, mSecond: Integer;
begin
  mFirst := FJobs.Add('', '', '', Done('a'));
  mSecond := FJobs.Add('', '', '', Done('b'));
  FJobs.Finish(mFirst, False);
  FJobs.Finish(mSecond, True);
  Assert.AreEqual('b;', FDone);
  FJobs.Finish(mFirst, True);
  FJobs.Finish(mSecond, True);
  Assert.AreEqual('b;', FDone, 'beide sind vergessen');
end;

procedure TAtlasHandoffPlanTests.ForgetDropsCallbacksOnly;
var
  mNew: Integer;
begin
  FJobs.Add(cTracker, 'ATL-1', cDraft, Done('a'));
  mNew := FJobs.Add('', '', '', Done('b'));
  FJobs.Forget;
  Assert.AreEqual(cDraft, FJobs.TakeDraft(cTracker, 'ATL-1'));
  FJobs.Sent(cTracker, 'ATL-1', cDraft);
  FJobs.Finish(mNew, True);
  Assert.AreEqual('', FDone);
end;

end.
