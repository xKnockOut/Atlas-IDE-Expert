/// <summary>Tests der Checkliste des gezeigten Issues (Atlas.IDE.Tracker.Issues.IssueChecklists).</summary>
/// <remarks>Fenster und Rückfrage sind Ersatz im Speicher; Kontext und Anbieter sind echt. Jedes Schreiben fragt nach
/// dem Transport und endet ohne ihn sofort, wie ohne Token; UseTransport antwortet aus dem Speicher.</remarks>
unit Atlas.IDE.Tracker.Issues.IssueChecklists.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.IssueContext,
  Atlas.IDE.Tracker.Issues.IssueChecklists,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Tests von TAtlasIdeIssueChecklists.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueChecklistsTests = class
  private
    /// <summary>Gezeigtes und gewähltes Issue.</summary>
    FContext: TAtlasIdeIssueContext;
    /// <summary>Prüfling.</summary>
    FChecklists: TAtlasIdeIssueChecklists;
    /// <summary>Inhalt des Fensters.</summary>
    FView: IAtlasIssueView;
    /// <summary>Projekte, in die geschrieben werden sollte, mit „|“ getrennt.</summary>
    FWrites: string;
    /// <summary>Gestellte Rückfragen.</summary>
    FAsked: Integer;
    /// <summary>Was geschieht, während der Dialog offen ist; nil = nichts.</summary>
    FWhileAsking: TProc;
    /// <summary>Besitzer der Teile; ohne ihn verfallen die Antworten aus dem Hintergrund.</summary>
    FOwner: IInterface;
    /// <summary>Netz für das Schreiben; nil = ohne Token.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Meldungen von OnWriteEnded, je mit Semikolon.</summary>
    FEnded: string;
    /// <summary>Netz, das die Beschreibung von „#812“ liest und beim Schreiben mit AStatus antwortet.</summary>
    procedure UseTransport(AStatus: Integer);
    /// <summary>Wartet, bis ein Schreiben zu Ende gemeldet ist; liefert die Meldung.</summary>
    function WaitForEnd: string;
    /// <summary>Wählt AKey und zeigt es im Fenster, wie nach dem Laden.</summary>
    procedure ShowIssue(const AKey: string);
    /// <summary>Projekte seit dem letzten Aufruf; die Liste ist danach wieder schreibbar.</summary>
    function TakeWrites: string;
  public
    /// <summary>Offenes Fenster, der Dialog antwortet mit einem Text.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Nimmt das Fenster zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Lädt schon ein anderes Issue (oder scheitert sein Laden), steht das vorige noch im Fenster: nichts
    /// schreiben, sonst träfe es das andere.</summary>
    [Test]
    procedure WritesOnlyTheShownIssue;
    /// <summary>Wechselt das Fenster, während „Punkt hinzufügen …“ fragt, landet der Punkt nicht im neuen Issue;
    /// wird es dabei gesperrt, schreibt Atlas nichts.</summary>
    [Test]
    procedure NewItemStaysWithItsIssue;
    /// <summary>Jedes Schreiben meldet sein Ende, auch wenn inzwischen ein anderes Issue gezeigt wird: Darauf warten
    /// die Tests zur Checkliste. Gescheitert am gezeigten Issue: False.</summary>
    [Test]
    procedure EveryWriteReportsItsEnd;
  end;

implementation

uses
  System.Classes,
  Atlas.Core.Tracker.TestSupport,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Markdown.Checklist,
  Atlas.IDE.Tracker.Issues.Contract.Checklist,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.Prompts,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Views;

const
  /// <summary>Beschreibung jedes Issues, wie aus derselben Vorlage.</summary>
  cDescription = '- [ ] a' + #10 + '- [ ] b';

type
  /// <summary>Beantwortet AskText mit einem festen Text; ruft vorher FWhileAsking.</summary>
  TFakePrompts = class(TInterfacedObject, IAtlasTrackerPrompts)
  private
    /// <summary>Test, der die Rückfragen zählt.</summary>
    FTests: TAtlasIdeIssueChecklistsTests;
  public
    /// <summary>Rückfragen für ATests.</summary>
    constructor Create(ATests: TAtlasIdeIssueChecklistsTests);
    /// <inheritdoc/>
    function Confirm(const AText: string): Boolean;
    /// <inheritdoc/>
    function ConfirmRisk(const AText: string): Boolean;
    /// <inheritdoc/>
    procedure Inform(const AText: string);
    /// <inheritdoc/>
    procedure Warn(const AText: string);
    /// <inheritdoc/>
    function AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
    /// <inheritdoc/>
    function AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
    /// <inheritdoc/>
    function AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
    /// <inheritdoc/>
    function CopyText(const AText: string): Boolean;
  end;

{ TFakePrompts }

constructor TFakePrompts.Create(ATests: TAtlasIdeIssueChecklistsTests);
begin
  inherited Create;
  FTests := ATests;
end;

function TFakePrompts.Confirm(const AText: string): Boolean;
begin
  Result := False;
end;

function TFakePrompts.ConfirmRisk(const AText: string): Boolean;
begin
  Result := False;
end;

procedure TFakePrompts.Inform(const AText: string);
begin
  // Die Checkliste meldet über dem Inhalt.
end;

procedure TFakePrompts.Warn(const AText: string);
begin
  // Die Checkliste meldet über dem Inhalt.
end;

function TFakePrompts.AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
begin
  Inc(FTests.FAsked);
  if Assigned(FTests.FWhileAsking) then
  begin
    FTests.FWhileAsking();
  end;
  AValue := 'neu';
  Result := True;
end;

function TFakePrompts.AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
begin
  Result := False;
end;

function TFakePrompts.AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
begin
  Result := False;
end;

function TFakePrompts.CopyText(const AText: string): Boolean;
begin
  Result := False;
end;

{ TAtlasIdeIssueChecklistsTests }

procedure TAtlasIdeIssueChecklistsTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
  mOwner: TInterfacedObject;
begin
  FWrites := '';
  FEnded := '';
  FAsked := 0;
  FView := TFakeIssueView.Create;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Issue := TFakeIssueWindow.Create(FView);
  mWindows.Prompts := TFakePrompts.Create(Self);
  TAtlasTrackerViews.Use(mWindows);
  mOwner := TInterfacedObject.Create;
  FOwner := mOwner;
  FContext := TAtlasIdeIssueContext.Create(mOwner,
    function(const AProvider: string): IAtlasTrackerProvider
    begin
      Result := TAtlasGitHubTracker.Create;
    end,
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      FWrites := FWrites + ATarget.Project + '|';
      Result := FTransport;
    end, '');
  FContext.Start;
  FChecklists := TAtlasIdeIssueChecklists.Create(FContext, nil);
  FChecklists.OnWriteEnded :=
    procedure(ARetry: Boolean)
    begin
      FEnded := FEnded + BoolToStr(ARetry, True) + ';';
    end;
end;

procedure TAtlasIdeIssueChecklistsTests.TearDown;
begin
  FWhileAsking := nil;
  FreeAndNil(FChecklists);
  FreeAndNil(FContext);
  FView := nil;
  FTransport := nil;
  FOwner := nil;
  FEnded := '';
  FWrites := '';
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
end;

procedure TAtlasIdeIssueChecklistsTests.ShowIssue(const AKey: string);
var
  mDetails: TAtlasTrackerDetails;
begin
  FContext.Select(TAtlasIssueHistoryEntry.Create(GitHubTarget, AKey));
  FContext.Shown := FContext.Current;
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := AKey;
  mDetails.Description := cDescription;
  FView.ShowDetails(mDetails, 0, '', False);
end;

function TAtlasIdeIssueChecklistsTests.TakeWrites: string;
begin
  Result := FWrites;
  FWrites := '';
  FView.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, False);
end;

procedure TAtlasIdeIssueChecklistsTests.WritesOnlyTheShownIssue;
var
  mItem: TAtlasChecklistItem;
begin
  Assert.IsTrue(TAtlasChecklist.Find(cDescription, 0, mItem));
  ShowIssue('#812');
  FChecklists.Toggle(0);
  Assert.AreEqual('beispiel/atlas|', TakeWrites, 'gezeigt und gewählt');
  FContext.Select(TAtlasIssueHistoryEntry.Create(GitHubTarget, '#813'));
  FChecklists.Toggle(0);
  Assert.AreEqual('', TakeWrites, 'Kästchen');
  FChecklists.CheckItems(TArray<TAtlasChecklistItem>.Create(mItem));
  Assert.AreEqual('', TakeWrites, 'belegte Punkte');
  FChecklists.AddTask;
  Assert.AreEqual('', TakeWrites, 'neuer Punkt');
  Assert.AreEqual(0, FAsked, 'gar nicht erst fragen');
  ShowIssue('#813');
  FChecklists.CheckItems(TArray<TAtlasChecklistItem>.Create(mItem));
  Assert.AreEqual('beispiel/atlas|', TakeWrites, 'sobald es gezeigt wird');
end;

procedure TAtlasIdeIssueChecklistsTests.NewItemStaysWithItsIssue;
begin
  ShowIssue('#812');
  FChecklists.AddTask;
  Assert.AreEqual('beispiel/atlas|', TakeWrites);
  FWhileAsking :=
    procedure
    begin
      ShowIssue('#813');
    end;
  FChecklists.AddTask;
  Assert.AreEqual(2, FAsked);
  Assert.AreEqual('', TakeWrites, 'gemeint war #812');
  FWhileAsking :=
    procedure
    var
      mLocks: TAtlasIssueLocks;
    begin
      mLocks := TAtlasIssueLocks.None;
      mLocks.Edit := 'Kein Recht';
      FView.SetLocks(mLocks);
    end;
  FChecklists.AddTask;
  Assert.AreEqual(3, FAsked);
  Assert.AreEqual('', TakeWrites, 'inzwischen gesperrt');
end;

procedure TAtlasIdeIssueChecklistsTests.UseTransport(AStatus: Integer);
const
  cIssue = 'https://api.github.com/repos/beispiel/atlas/issues/812';
var
  mTransport: TFakeMethodTransport;
begin
  mTransport := TFakeMethodTransport.Create;
  FTransport := mTransport;
  mTransport.Answer('GET', cIssue, 200, '{"number":812,"title":"a","body":"- [ ] a\n- [ ] b"}');
  mTransport.Answer('PATCH', cIssue, AStatus, '{}');
end;

function TAtlasIdeIssueChecklistsTests.WaitForEnd: string;
var
  mDeadline: TAtlasDeadline;
begin
  mDeadline := TAtlasDeadline.After(5000);
  while (FEnded = '') and not mDeadline.Reached do
  begin
    CheckSynchronize(10);
  end;
  Result := FEnded;
  FEnded := '';
end;

procedure TAtlasIdeIssueChecklistsTests.EveryWriteReportsItsEnd;
begin
  UseTransport(200);
  ShowIssue('#812');
  FChecklists.Toggle(0);
  Assert.AreEqual('True;', WaitForEnd, 'geschrieben');
  FChecklists.Toggle(1);
  ShowIssue('#813');
  Assert.AreEqual('True;', WaitForEnd, 'inzwischen wird ein anderes Issue gezeigt');
  UseTransport(500);
  ShowIssue('#812');
  FChecklists.Toggle(0);
  Assert.AreEqual('False;', WaitForEnd, 'gescheitert');
  UseTransport(500);
  FChecklists.Toggle(0);
  ShowIssue('#813');
  Assert.AreEqual('True;', WaitForEnd, 'gescheitert an einem anderen Issue: hier ist die Liste frei');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueChecklistsTests);

end.
