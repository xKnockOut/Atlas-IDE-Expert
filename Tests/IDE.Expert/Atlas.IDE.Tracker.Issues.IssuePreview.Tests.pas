/// <summary>Tests der Vorschau „Atlas-Issue“: Ereignisse des Fensters und Zugangswechsel bis zur Auswahl, wer einen
/// Kommentar sieht (#2436). Fenster und Tracker sind Ersatz im Speicher.</summary>
unit Atlas.IDE.Tracker.Issues.IssuePreview.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.AudienceChoice,
  Atlas.IDE.Tracker.Issues.IssuePreview,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Schließen, „Aktualisieren“ und anderer Zugang auf dem Weg der IDE: über die Ereignisse des Fensters.
  /// </summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssuePreviewTests = class
  strict private
    /// <summary>Geprüfte Vorschau.</summary>
    FPreview: TAtlasIdeIssuePreview;
    /// <summary>Hält FPreview.</summary>
    FHold: IInterface;
    /// <summary>Ersatz des Fensters.</summary>
    FView: IAtlasIssueView;
    /// <summary>Offene Anfrage nach den Gruppen; nil, solange keine lief.</summary>
    FAsked: TAtlasCommentGroupsDone;
    /// <summary>Zahl dieser Anfragen.</summary>
    FReads: Integer;
    /// <summary>Zugänge: Der Tracker kann schreiben und gibt Kommentare für „Nur Entwicklung“ vor; ohne Token.
    /// </summary>
    function Hooks: TAtlasIssuePreviewHooks;
    /// <summary>Zeigt das Issue AKey.</summary>
    procedure ShowIssue(const AKey: string);
    /// <summary>Auswahl im Kommentarfeld.</summary>
    function Choice: IAtlasAudienceChoice;
    /// <summary>Ereignisse des Fensters.</summary>
    function Events: TAtlasIssueViewEvents;
  public
    /// <summary>Fenster mit ATL-1.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Hält die Vorschau an und räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Geschlossen: Beim nächsten Öffnen gilt wieder die Vorgabe des Projekts.</summary>
    [Test]
    procedure ClosingTakesTheDefault;
    /// <summary>Nur verdeckt (Wechsel des Dock-Reiters): Die Wahl bleibt.</summary>
    [Test]
    procedure HidingKeepsTheChoice;
    /// <summary>„Aktualisieren“ liest fehlende Gruppen erneut.</summary>
    [Test]
    procedure RefreshReadsMissingGroups;
    /// <summary>Ein anderer Zugang verwirft die gelesenen Gruppen und liest die neuen.</summary>
    [Test]
    procedure OtherAccessReadsAgain;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Core.Tracker.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Views;

{ TAtlasIdeIssuePreviewTests }

procedure TAtlasIdeIssuePreviewTests.Setup;
begin
  FAsked := nil;
  FReads := 0;
  FView := TFakeIssueView.Create;
  UseIssueView(FView);
  FPreview := TAtlasIdeIssuePreview.Create(Hooks, '');
  FHold := FPreview;
  FPreview.Start;
  ShowIssue('ATL-1');
  // Wie die Klappliste: zeigt die Auswahl und lässt die Gruppen lesen.
  Choice.Watch(nil);
end;

procedure TAtlasIdeIssuePreviewTests.TearDown;
begin
  FPreview.Stop;
  FPreview := nil;
  FHold := nil;
  FAsked := nil;
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
  FView := nil;
end;

function TAtlasIdeIssuePreviewTests.Hooks: TAtlasIssuePreviewHooks;
begin
  Result := Default(TAtlasIssuePreviewHooks);
  Result.CanWrite :=
    function(ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := True;
    end;
  Result.Audience :=
    function(ATarget: TAtlasTrackerTarget; AKey: string): IAtlasAudienceChoice
    begin
      Result := TAtlasAudienceChoice.Create(FixedDefault('Nur Entwicklung'),
        procedure(const ADone: TAtlasCommentGroupsDone)
        begin
          Inc(FReads);
          FAsked := ADone;
        end);
    end;
end;

procedure TAtlasIdeIssuePreviewTests.ShowIssue(const AKey: string);
begin
  FPreview.Show(YouTrackTarget, AKey);
end;

function TAtlasIdeIssuePreviewTests.Choice: IAtlasAudienceChoice;
begin
  Result := (FView as TFakeIssueView).Audience;
end;

function TAtlasIdeIssuePreviewTests.Events: TAtlasIssueViewEvents;
begin
  Result := FView.Events;
end;

procedure TAtlasIdeIssuePreviewTests.ClosingTakesTheDefault;
begin
  Choice.Select(0);
  Assert.IsTrue(Assigned(Events.Closed), 'das Fenster kann es melden');
  Events.Closed();
  Assert.AreEqual('Nur Entwicklung', Choice.Audience.Group.Name);
  ShowIssue('ATL-7');
  Assert.AreEqual('Nur Entwicklung', Choice.Audience.Group.Name);
end;

procedure TAtlasIdeIssuePreviewTests.HidingKeepsTheChoice;
begin
  Choice.Select(0);
  Events.Hidden();
  ShowIssue('ATL-7');
  Assert.IsFalse(Choice.Audience.Limited);
end;

procedure TAtlasIdeIssuePreviewTests.RefreshReadsMissingGroups;
begin
  FAsked(False, nil);
  Assert.AreEqual(1, FReads);
  Events.Refresh();
  Assert.AreEqual(2, FReads);
end;

procedure TAtlasIdeIssuePreviewTests.OtherAccessReadsAgain;
begin
  FAsked(True, TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
  Assert.AreEqual(3, Integer(Length(Choice.Rows)));
  FPreview.AccessChanged;
  Assert.AreEqual(2, Integer(Length(Choice.Rows)), 'für alle und die Vorgabe');
  Assert.AreEqual(2, FReads);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssuePreviewTests);

end.
