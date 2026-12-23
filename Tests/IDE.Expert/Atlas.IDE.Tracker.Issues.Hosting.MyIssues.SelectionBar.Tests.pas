/// <summary>Prüft Link, Leiste und Kästchen der Auswahl in „Meine Issues“ (#3804).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.SelectionBar.Tests;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.SelectionBar,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.TestSupport,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Text;

type
  /// <summary>Tests von TAtlasIssuesPickBar mit drei Zeilen ATL-1 bis ATL-3 der Abfrage „Release“.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssuesPickBarTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Fenster der Leiste.</summary>
    FHost: TForm;
    /// <summary>Prüfling.</summary>
    FPick: TAtlasIssuesPickBar;
    /// <summary>Quelle.</summary>
    FBulk: TFakeIssuesBulk;
    /// <summary>Werkzeuge mit der Quelle; nil = keine Quelle.</summary>
    FTools: IAtlasIssuesTools;
    /// <summary>Arbeit, die nach dem Ereignis läuft; nil ohne.</summary>
    FLater: TAtlasIssuesPickWork;
    /// <summary>Gezeigter Stand.</summary>
    FView: TAtlasIssuesView;
    /// <summary>So oft hat sich die Leiste gemeldet.</summary>
    FChanged: Integer;
    /// <summary>Haken der Leiste.</summary>
    function Actions: TAtlasIssuesPickActions;
    /// <summary>Klick auf die Zeile AIndex.</summary>
    procedure ClickRow(AIndex: Integer; AShift: TShiftState = []);
    /// <summary>Führt die wartende Arbeit aus.</summary>
    procedure RunLater;
    /// <summary>Kennungen der ausgewählten Issues mit Komma.</summary>
    function Keys: string;
  public
    /// <summary>Leiste mit drei Zeilen in einem Fenster.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Vorher steht nur „Auswählen“ da; danach die Leiste mit Anzahl und Befehlen.</summary>
    [Test]
    procedure ChooseShowsTheBar;
    /// <summary>issues.bulkCommands aus, keine Quelle, keine Zeilen oder ein Tracker ohne Befehle: kein
    /// „Auswählen“.</summary>
    [Test]
    procedure WithoutCommandsNoLink;
    /// <summary>Wird die Einstellung beim Auswählen ausgeschaltet, endet die Auswahl.</summary>
    [Test]
    procedure SwitchedOffEndsTheSelection;
    /// <summary>Klick und Strg+Klick haken an, Umschalt+Klick einen Bereich; „Befehl …“ gilt erst mit Auswahl.
    /// </summary>
    [Test]
    procedure ClicksChooseRows;
    /// <summary>Knöpfe und Links der Liste bleiben, was sie sind; ohne Auswählen gehört kein Klick der Leiste.
    /// </summary>
    [Test]
    procedure ButtonsKeepTheirClicks;
    /// <summary>Alle Treffer sind gezeigt: gleich auswählen, ohne den Tracker zu fragen.</summary>
    [Test]
    procedure AllShownHits;
    /// <summary>Mehr Treffer als Zeilen: Der Tracker nennt sie, die Fußzeile sagt es.</summary>
    [Test]
    procedure AllHitsFromTheTracker;
    /// <summary>Der Dialog bekommt Projekt, Abfrage und Issues; danach bleibt nur das Abgelehnte.</summary>
    [Test]
    procedure CommandKeepsTheRejected;
    /// <summary>Ein zweiter Klick auf „Befehl …“ öffnet keinen zweiten Dialog.</summary>
    [Test]
    procedure CommandOpensOnce;
    /// <summary>Esc beendet das Auswählen und gehört sonst dem Fenster.</summary>
    [Test]
    procedure EscapeEnds;
    /// <summary>Zeile eines anderen Trackers: gesperrt, der Hinweis nennt den Grund.</summary>
    [Test]
    procedure OtherTrackerIsLocked;
    /// <summary>Andere Abfrage: leere Auswahl. Dieselbe neu geladen: Die Auswahl bleibt.</summary>
    [Test]
    procedure ReloadKeepsOtherQueryClears;
    /// <summary>Gesamtansicht: Projekt, Abfrage und Zusatzfilter der IDE ändern die Liste nicht, also bleibt die
    /// Auswahl; eine andere Ansicht leert sie.</summary>
    [Test]
    procedure AllProjectsIgnoreTheIdeProject;
    /// <summary>In einer schmalen Kachel bricht die Leiste um und wird höher.</summary>
    [Test]
    procedure NarrowBarWraps;
    /// <summary>Eine Antwort nach dem Freigeben der Kachel trifft ins Leere.</summary>
    [Test]
    procedure LateAnswerAfterFree;
    /// <summary>Texte auf Englisch.</summary>
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Core.Tracker.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.SelectionTexts;

const
  /// <summary>Breite des Fensters.</summary>
  cWidth = 700;
  /// <summary>Breite einer schmalen Kachel.</summary>
  cNarrow = 120;
  /// <summary>Treffer der Abfrage laut Tracker.</summary>
  cManyHits = 37;

{ TAtlasIssuesPickBarTests }

procedure TAtlasIssuesPickBarTests.Setup;
var
  mHead: TPanel;
  mTools: TFakeIssuesTools;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FBulk := TFakeIssuesBulk.Create;
  mTools := TFakeIssuesTools.Create(nil, '');
  FTools := mTools;
  mTools.Picking := FBulk;
  FChanged := 0;
  FView := Default(TAtlasIssuesView);
  FView.Project := 'P1';
  FView.Items := TArray<TAtlasTrackerIssue>.Create(Issue('ATL-1', 1, 'eins'), Issue('ATL-2', 2, 'zwei'),
    Issue('ATL-3', 3, 'drei'));
  FView.Queries := TArray<TAtlasTrackerQuery>.Create(TAtlasTrackerQuery.Create('Release', 'tag: Release', '', ''),
    TAtlasTrackerQuery.Create('Offen', '#Unresolved', '', ''));
  FHost := TForm.CreateNew(nil);
  FHost.Width := cWidth;
  mHead := TPanel.Create(FHost);
  mHead.Parent := FHost;
  FPick := TAtlasIssuesPickBar.Create(FHost, mHead, Actions);
  FPick.Canvas := TAtlasPickCanvas.Create(FHost);
  FPick.Canvas.Parent := FHost;
  FHost.HandleNeeded;
  FPick.Update(FView);
end;

procedure TAtlasIssuesPickBarTests.TearDown;
begin
  FreeAndNil(FPick);
  FreeAndNil(FHost);
  FLater := nil;
  FBulk := nil;
  FTools := nil;
  FView := Default(TAtlasIssuesView);
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasIssuesPickBarTests.Actions: TAtlasIssuesPickActions;
begin
  Result.Tools :=
    function: IAtlasIssuesTools
    begin
      Result := FTools;
    end;
  Result.Later :=
    procedure(AWork: TAtlasIssuesPickWork)
    begin
      FLater := AWork;
    end;
  Result.Changed :=
    procedure
    begin
      Inc(FChanged);
      FPick.Update(FView);
    end;
end;

procedure TAtlasIssuesPickBarTests.ClickRow(AIndex: Integer; AShift: TShiftState);
begin
  Assert.IsTrue(FPick.Click(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, AIndex), AShift));
end;

procedure TAtlasIssuesPickBarTests.RunLater;
var
  mWork: TAtlasIssuesPickWork;
begin
  mWork := FLater;
  FLater := nil;
  mWork(FTools.Bulk);
end;

function TAtlasIssuesPickBarTests.Keys: string;
begin
  Result := TFakeIssuesBulk.KeysOf(FPick.Selection.Issues);
end;

procedure TAtlasIssuesPickBarTests.ChooseShowsTheBar;
begin
  Assert.IsTrue(FPick.Parts.Choose.Visible);
  Assert.AreEqual('Auswählen', FPick.Parts.Choose.Caption);
  Assert.IsFalse(FPick.Parts.Bar.Visible);
  Assert.AreEqual(0, FPick.Height);
  Assert.AreEqual(0, FPick.Inset);
  FPick.Parts.Choose.OnClick(nil);
  Assert.IsFalse(FPick.Parts.Choose.Visible);
  Assert.IsTrue(FPick.Parts.Bar.Visible);
  Assert.AreEqual(FPick.Parts.Bar.Height, FPick.Height);
  Assert.IsTrue(FPick.Inset > TAtlasIssuesPickBar.cBoxSize);
  Assert.AreEqual('0 Issues ausgewählt', FPick.Parts.Count.Caption);
  Assert.AreEqual('Alle Treffer (3)', FPick.Parts.All.Caption);
  Assert.AreEqual('Befehl …', FPick.Parts.Command.Caption);
  Assert.IsFalse(FPick.Parts.Command.Enabled, 'ohne Auswahl');
  FPick.Parts.Finish.OnClick(nil);
  Assert.IsFalse(FPick.Parts.Bar.Visible);
  Assert.IsTrue(FPick.Parts.Choose.Visible);
  Assert.AreEqual(2, FChanged);
end;

procedure TAtlasIssuesPickBarTests.WithoutCommandsNoLink;
var
  mEmpty: TAtlasIssuesView;
begin
  FBulk.IsOffered := False;
  FPick.Update(FView);
  Assert.IsFalse(FPick.Parts.Choose.Visible, 'Einstellung aus');
  FBulk.IsOffered := True;
  FBulk.Places := TArray<string>.Create('', '', '');
  FPick.Update(FView);
  Assert.IsFalse(FPick.Parts.Choose.Visible, 'Tracker ohne Befehle');
  FBulk.Places := TArray<string>.Create('', '', 'youtrack');
  FPick.Update(FView);
  Assert.IsTrue(FPick.Parts.Choose.Visible, 'eine Zeile genügt');
  mEmpty := FView;
  mEmpty.Items := nil;
  FPick.Update(mEmpty);
  Assert.IsFalse(FPick.Parts.Choose.Visible, 'keine Zeilen');
  FTools := nil;
  FBulk := nil;
  FPick.Update(FView);
  Assert.IsFalse(FPick.Parts.Choose.Visible, 'keine Quelle');
end;

procedure TAtlasIssuesPickBarTests.SwitchedOffEndsTheSelection;
begin
  FPick.Parts.Choose.OnClick(nil);
  ClickRow(0);
  FBulk.IsOffered := False;
  FPick.Update(FView);
  Assert.IsFalse(FPick.Selection.Active);
  Assert.IsFalse(FPick.Parts.Bar.Visible);
  FBulk.IsOffered := True;
  FPick.Update(FView);
  Assert.IsTrue(FPick.Parts.Choose.Visible);
  FPick.Parts.Choose.OnClick(nil);
  Assert.AreEqual('', Keys);
  Assert.IsTrue(FPick.Parts.Bar.Visible, 'meldet wieder');
end;

procedure TAtlasIssuesPickBarTests.ClicksChooseRows;
begin
  FPick.Parts.Choose.OnClick(nil);
  ClickRow(0);
  Assert.AreEqual('1 Issue ausgewählt', FPick.Parts.Count.Caption);
  Assert.IsTrue(FPick.Parts.Command.Enabled);
  ClickRow(2, [ssShift]);
  Assert.AreEqual('ATL-1,ATL-2,ATL-3', Keys);
  Assert.AreEqual('3 Issues ausgewählt', FPick.Parts.Count.Caption);
  ClickRow(1, [ssCtrl]);
  Assert.AreEqual('ATL-1,ATL-3', Keys);
end;

procedure TAtlasIssuesPickBarTests.ButtonsKeepTheirClicks;
const
  cOwn: array[0..4] of TAtlasIssuesHitKind = (TAtlasIssuesHitKind.Start, TAtlasIssuesHitKind.Continue,
    TAtlasIssuesHitKind.Dismiss, TAtlasIssuesHitKind.Assign, TAtlasIssuesHitKind.Filter);
var
  mKind: TAtlasIssuesHitKind;
begin
  Assert.IsFalse(FPick.Click(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, 0), []), 'noch nicht an');
  FPick.Parts.Choose.OnClick(nil);
  for mKind in cOwn do
  begin
    Assert.IsFalse(FPick.Takes(TAtlasIssuesHit.Create(mKind, 0)));
  end;
  Assert.IsFalse(FPick.Takes(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.None, -1)));
  Assert.IsTrue(FPick.Takes(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Key, 0)));
  Assert.IsTrue(FPick.Takes(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.PullRequest, 0)));
  Assert.IsTrue(FPick.Takes(TAtlasIssuesHit.OfTag(0, 0)), 'ein Klick auf ein Tag hakt an, statt zu filtern');
  Assert.AreEqual('', Keys);
end;

procedure TAtlasIssuesPickBarTests.AllShownHits;
begin
  FPick.Parts.Choose.OnClick(nil);
  FPick.Parts.All.OnClick(nil);
  Assert.AreEqual('ATL-1,ATL-2,ATL-3', Keys);
  Assert.IsFalse(FPick.Parts.All.Visible);
  Assert.IsFalse(Assigned(FLater), 'keine Anfrage');
  Assert.AreEqual('', FPick.FooterText);
  ClickRow(0);
  Assert.IsTrue(FPick.Parts.All.Visible);
end;

procedure TAtlasIssuesPickBarTests.AllHitsFromTheTracker;
begin
  FView.QueryCounts := TArray<Integer>.Create(cManyHits, 1);
  FView.QueryCountsExact := True;
  FPick.Update(FView);
  FPick.Parts.Choose.OnClick(nil);
  Assert.AreEqual('Alle Treffer (37)', FPick.Parts.All.Caption);
  FPick.Parts.All.OnClick(nil);
  Assert.AreEqual('Treffer werden geholt …', FPick.Parts.All.Caption);
  Assert.IsFalse(FPick.Parts.All.Enabled);
  RunLater;
  Assert.AreEqual('alle P1;', FBulk.TakeLog);
  Assert.AreEqual(TFakeIssuesBulk.cPlace, FBulk.AskedPlace);
  FBulk.Answer('', 'nicht erreichbar');
  Assert.AreEqual('nicht erreichbar', FPick.Parts.Note.Caption);
  Assert.IsTrue(FPick.Parts.Note.Visible);
  Assert.IsTrue(FPick.Height > FPick.Parts.Bar.Height);
  FPick.Place(0);
  Assert.IsTrue(FPick.Parts.Note.Top >= FPick.Parts.Bar.Top + FPick.Parts.Bar.Height, 'der Hinweis steht darunter');
  FPick.Parts.All.OnClick(nil);
  RunLater;
  FBulk.Answer('ATL-1,ATL-2,ATL-3,ATL-70', '');
  Assert.AreEqual('ATL-1,ATL-2,ATL-3,ATL-70', Keys);
  Assert.IsFalse(FPick.Parts.Note.Visible);
  Assert.AreEqual('Die Kachel zeigt die ersten Treffer; ausgewählt sind alle 4.', FPick.FooterText);
  ClickRow(0);
  Assert.AreEqual('1 ausgewähltes Issue steht nicht in dieser Liste.', FPick.FooterText);
end;

procedure TAtlasIssuesPickBarTests.CommandKeepsTheRejected;
var
  mOutcome: TAtlasBulkResult;
begin
  mOutcome.Stay := TArray<string>.Create('ATL-3');
  mOutcome.Summary := '1 geändert, 1 abgelehnt.';
  FBulk.Outcome := mOutcome;
  FPick.Parts.Choose.OnClick(nil);
  ClickRow(0);
  ClickRow(2);
  FPick.Parts.Command.OnClick(nil);
  Assert.AreEqual('', FBulk.TakeLog, 'nicht im eigenen Ereignis');
  RunLater;
  Assert.AreEqual('dialog P1 „Release“ ATL-1,ATL-3;', FBulk.TakeLog);
  Assert.AreEqual(TFakeIssuesBulk.cPlace, FBulk.AskedPlace);
  Assert.AreEqual('ATL-3', Keys);
  Assert.AreEqual('1 geändert, 1 abgelehnt.', FPick.Parts.Note.Caption);
  ClickRow(1);
  Assert.IsFalse(FPick.Parts.Note.Visible, 'gilt für die alte Auswahl');
end;

procedure TAtlasIssuesPickBarTests.CommandOpensOnce;
begin
  FBulk.Outcome := TAtlasBulkResult.Untouched(nil);
  FPick.Parts.Choose.OnClick(nil);
  FPick.Parts.Command.OnClick(nil);
  Assert.IsFalse(Assigned(FLater), 'ohne Auswahl');
  ClickRow(0);
  FPick.Parts.Command.OnClick(nil);
  Assert.IsFalse(FPick.Parts.Command.Enabled);
  RunLater;
  Assert.AreEqual('dialog P1 „Release“ ATL-1;', FBulk.TakeLog);
  ClickRow(0);
  FPick.Parts.Command.OnClick(nil);
  FLater := nil;
  FPick.Parts.Command.OnClick(nil);
  Assert.IsFalse(Assigned(FLater), 'der erste ist noch offen');
end;

procedure TAtlasIssuesPickBarTests.EscapeEnds;
begin
  Assert.IsFalse(Assigned(FPick.Canvas.OnEscape));
  FPick.Parts.Choose.OnClick(nil);
  Assert.AreEqual(1, Integer(FPick.Canvas.Perform(CM_WANTSPECIALKEY, VK_ESCAPE, 0)));
  Assert.AreEqual(0, Integer(FPick.Canvas.Perform(CM_WANTSPECIALKEY, VK_RETURN, 0)), 'andere Tasten nicht');
  FPick.Canvas.OnEscape(nil);
  Assert.IsFalse(FPick.Selection.Active);
  Assert.IsFalse(Assigned(FPick.Canvas.OnEscape));
  Assert.AreEqual(0, Integer(FPick.Canvas.Perform(CM_WANTSPECIALKEY, VK_ESCAPE, 0)));
end;

procedure TAtlasIssuesPickBarTests.OtherTrackerIsLocked;
begin
  FBulk.Places := TArray<string>.Create('youtrack', 'github', '');
  FPick.Update(FView);
  FPick.Parts.Choose.OnClick(nil);
  Assert.AreEqual('', FPick.LockText(0));
  Assert.AreEqual('', FPick.LockText(1), 'noch ist kein Tracker gewählt');
  Assert.AreEqual('Bei diesem Tracker kann Atlas keine Befehle ausführen.', FPick.LockText(2));
  Assert.IsTrue(FPick.Parts.All.Visible);
  ClickRow(0);
  ClickRow(1);
  ClickRow(2);
  Assert.AreEqual('ATL-1', Keys);
  Assert.AreEqual('Gehört zu einem anderen Tracker als die Auswahl.', FPick.LockText(1));
  FBulk.Places := TArray<string>.Create('', 'github', '');
  FPick.Update(FView);
  Assert.IsFalse(FPick.Parts.All.Visible, '„Alle Treffer“ gehören zu einem Tracker ohne Befehle');
end;

procedure TAtlasIssuesPickBarTests.ReloadKeepsOtherQueryClears;
begin
  FPick.Parts.Choose.OnClick(nil);
  ClickRow(1);
  FView.Items := Copy(FView.Items, 0, 1);
  FPick.Update(FView);
  Assert.AreEqual('ATL-2', Keys);
  Assert.AreEqual('1 ausgewähltes Issue steht nicht in dieser Liste.', FPick.FooterText);
  FView.Notice := 'Branch angelegt.';
  FPick.Update(FView);
  Assert.AreEqual('', FPick.FooterText, 'der Hinweis der Quelle geht vor');
  Assert.AreEqual('ATL-2', Keys);
  FView.QueryIndex := 1;
  FPick.Update(FView);
  Assert.AreEqual('', Keys);
  Assert.IsTrue(FPick.Selection.Active, 'das Auswählen bleibt an');
  ClickRow(0);
  FView.Extra := 'tag: x';
  FPick.Update(FView);
  Assert.AreEqual('', Keys, 'zusätzlicher Filter');
  ClickRow(0);
  FView.Together.Filter.MineOnly := True;
  FPick.Update(FView);
  Assert.AreEqual('', Keys, 'Filter von „Alle zusammen“');
  ClickRow(0);
  FView.Together.Filter.OpenOnly := not FView.Together.Filter.OpenOnly;
  FPick.Update(FView);
  Assert.AreEqual('', Keys, 'nur offene');
end;

procedure TAtlasIssuesPickBarTests.AllProjectsIgnoreTheIdeProject;
var
  mKey: string;
begin
  FPick.Parts.Choose.OnClick(nil);
  for mKey in TArray<string>.Create(cAllTrackerProjects, cAllTrackersTogether) do
  begin
    FView.ProjectKey := mKey;
    FPick.Update(FView);
    Assert.AreEqual('', Keys, 'andere Ansicht');
    ClickRow(1);
    FView.Project := FView.Project + 'x';
    FView.QueryIndex := 1 - FView.QueryIndex;
    FView.Extra := FView.Extra + 'tag: x';
    FPick.Update(FView);
    Assert.AreEqual('ATL-2', Keys, 'anderes Projekt in der IDE');
  end;
  FView.Together.Filter.MineOnly := True;
  FPick.Update(FView);
  Assert.AreEqual('', Keys, 'Filter von „Alle zusammen“');
end;

procedure TAtlasIssuesPickBarTests.NarrowBarWraps;
var
  mWide: Integer;
begin
  FPick.Parts.Choose.OnClick(nil);
  mWide := FPick.Height;
  FHost.Width := cNarrow;
  Assert.IsTrue(FPick.Height > mWide);
end;

procedure TAtlasIssuesPickBarTests.LateAnswerAfterFree;
begin
  FView.QueryCounts := TArray<Integer>.Create(cManyHits, 1);
  FView.QueryCountsExact := True;
  FPick.Update(FView);
  FPick.Parts.Choose.OnClick(nil);
  FPick.Parts.All.OnClick(nil);
  RunLater;
  FChanged := 0;
  FreeAndNil(FPick);
  FBulk.Answer('ATL-1', '');
  Assert.AreEqual(0, FChanged);
end;

procedure TAtlasIssuesPickBarTests.EnglishTexts;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  FPick.Update(FView);
  Assert.AreEqual('Select', FPick.Parts.Choose.Caption);
  FPick.Parts.Choose.OnClick(nil);
  ClickRow(0);
  Assert.AreEqual('1 issue selected', FPick.Parts.Count.Caption);
  Assert.AreEqual('All results (3)', FPick.Parts.All.Caption);
end;

end.
