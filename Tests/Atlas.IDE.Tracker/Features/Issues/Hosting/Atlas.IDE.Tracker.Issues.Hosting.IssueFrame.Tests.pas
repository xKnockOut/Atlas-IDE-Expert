unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Tests;

// Inhalt des Fensters „Atlas-Issue“ (#1264): leerer Zustand, Kopf mit
// Kennung, Titel und Abzeichen, Beschreibung als Doku mit Bild aus den
// Anhängen, eingeklappte ältere Kommentare, Listen der Anhänge und
// Verknüpfungen, Laden mit „Abbrechen“, Fehler mit Knopf zum Beheben,
// Verlauf und abgeschaltete Kommentare; Verknüpfungen als Baum mit Gruppen,
// Fortschritt, Zustand und Knöpfen zum Anlegen und Verknüpfen (#1279);
// Checklisten (#1273): Fortschritt in der Kopfzeile, Kästchen, „Punkt
// hinzufügen …“, nur lesbar, abgeschaltet; Reiter „Details“, „Entwicklung“
// (#1269) und „Verlauf“ (#2451) mit Schaltern; Teile des Frames: Ablage im Bildlauf (Reihenfolge,
// Karten, Leeren, keine Überlappung bei Höhenänderungen) und Wünsche nach dem Klick (Reihenfolge, nur einmal);
// „Zusammenfassen“ mit KI (#2462): Knopf und Menüeintrag nach Schaltern, Karte
// mit Stand, Fragen, Units als Links, „veraltet“ und „Als Kommentar übernehmen“;
// Tests der Checkliste (#2644): Marken, „Abhaken“, verwaiste Verknüpfung;
// Feldleiste (#2434) im Reiter „Details“: Platz nach der Breite, Schalter, nur lesend, anderes Issue, Farben,
// Bildlauf aus einer Meldung;
// Sperren mangels Recht (#2437): Leiste, Kommentarfeld, Knöpfe über dem Baum und Checkliste, in beide Richtungen
// und ohne Neubau des Inhalts.

interface

uses
  System.SysUtils,
  Vcl.Forms,
  Vcl.StdCtrls,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFrameTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EmptyStateDisablesButtons;
    [Test]
    procedure ShowsHeaderBadgesAndLists;
    [Test]
    procedure OlderCommentsCollapsed;
    /// <summary>#1271: Aus einer Meldung am ersten neuen Kommentar; liegt er bei den eingeklappten, klappen sie auf.
    /// </summary>
    [Test]
    procedure AnchorExpandsAndMarksComment;
    /// <summary>#2436: Beschränkte Kommentare mit Schloss, Gruppen und Benutzern, Tooltip und farbigem Rand; ein
    /// Kommentar für alle ohne.</summary>
    [Test]
    procedure LimitedCommentsShowWhoSeesThem;
    /// <summary>#2436: Nennt der Tracker niemanden, steht nur „eingeschränkt sichtbar“ da; der Anker bleibt
    /// hervorgehoben. </summary>
    [Test]
    procedure LimitedCommentWithoutNames;
    /// <summary>#2645: „#42“ aus einem anderen Repository ist ein anderes Issue: oben anfangen, ältere Kommentare
    /// eingeklappt.</summary>
    [Test]
    procedure SameKeyOfOtherTrackerStartsFresh;
    /// <summary>Klick in die Liste der Verknüpfungen öffnet die gewählte nach dem Klick; ohne Auswahl nichts.</summary>
    [Test]
    procedure SelectedLinkOpensAfterTheClick;
    [Test]
    procedure LoadingErrorAndHistory;
    /// <summary>#4594: Nach dem Abbruch des ersten Ladens lässt sich neu laden.</summary>
    [Test]
    procedure CancelledFirstLoadCanBeRepeated;
    [Test]
    procedure CommentsSwitchedOff;
    [Test]
    procedure ChecklistProgressAndBoxes;
    [Test]
    procedure ChecklistReadOnlyAndSwitchedOff;
    [Test]
    procedure LinksAsTree;
    [Test]
    procedure LinkRowAndGroupTexts;
    /// <summary>Abnahme: Reiter „Entwicklung“ neben „Details“; aus = Reiter fehlt, keine Suche.</summary>
    [Test]
    procedure DevelopmentTabAndSwitch;
    /// <summary>#2451: Reiter „Verlauf“ nur mit seinem Schalter; geladen wird erst beim Zeigen, und das Umschalten
    /// eines anderen Reiters wirft nicht heraus.</summary>
    [Test]
    procedure HistoryTabAndSwitch;
    /// <summary>Teilansichten für die Steuerung.</summary>
    [Test]
    procedure ViewPartsNameTheParts;
    /// <summary>#1276: „Anhängen …“ nur mit CanAttach, aktiv erst mit Issue, meldet OnAttach.</summary>
    [Test]
    procedure AttachButtonAndMenu;
    /// <summary>#2126: „Prüfen …“ nur mit CanReview und Issue, meldet OnReview.</summary>
    [Test]
    procedure ReviewButton;
    /// <summary>Ablage: untereinander in Anlegereihenfolge ohne Überlappung, Teile einer Karte in der Karte, Clear
    /// gibt alles frei, danach legt die Fläche neu ab, ohne Freigegebenes anzufassen.</summary>
    [Test]
    procedure LayoutPlacesInOrderAndClears;
    /// <summary>Ablagefläche: Teile untereinander in der Reihenfolge des Einhängens, auch wenn ein Teil seine
    /// Höhe erst aus der Breite rechnet oder sie später ändert; die Fläche wächst mit.</summary>
    [Test]
    procedure StackKeepsPartsApart;
    /// <summary>Wünsche nach dem Klick: erst Neuaufbau, dann Link, Kästchen, „Punkt hinzufügen …“, die
    /// Dialoge zu Verknüpfungen, „Neu zusammenfassen“ (#2462); je nur einmal.</summary>
    [Test]
    procedure DeferredRunsInOrderOnce;
    /// <summary>#2462: ohne KI kein Knopf und kein Menüeintrag; Menü immer, Knopf erst ab genug Kommentaren.
    /// </summary>
    [Test]
    procedure SummarizeButtonAndMenu;
    /// <summary>#2462: Karte mit Stand, offenen Fragen, nächstem Schritt und Units; Unit-Link meldet den Pfad,
    /// „Als Kommentar übernehmen“ füllt das Kommentarfeld; anderes Issue zeigt keine Karte.</summary>
    [Test]
    procedure SummaryCardSectionsAndLinks;
    /// <summary>#2644: Marken erst mit einer Verknüpfung, „Abhaken“ nur mit Schreibrecht, „Verknüpfung lösen“ trägt
    /// den Wortlaut des Punkts; ein anderes Issue zeigt nichts davon.</summary>
    [Test]
    procedure ChecklistTestsShownBelowDescription;
    /// <summary>Kommen die Tests nach dem Laden dazu, bleibt der Kommentar aus der Meldung hervorgehoben.</summary>
    [Test]
    procedure TestsKeepTheAnchoredComment;
    /// <summary>Das Menü eines Punkts öffnet erst nach dem Rechtsklick: Solange es offen ist, kann ein Testlauf den
    /// Inhalt samt der angeklickten Fläche ersetzen.</summary>
    [Test]
    procedure TaskMenuOpensAfterTheClick;
    /// <summary>#2434: Ein breites Fenster zeigt die Feldleiste rechts neben dem Inhalt, die Abzeichen im Kopf
    /// bleiben.</summary>
    [Test]
    procedure FieldsBesideWideContent;
    /// <summary>Schmal steht sie zwischen Kopf und Beschreibung; eine neue Breite des Fensters genügt für den
    /// Wechsel.</summary>
    [Test]
    procedure FieldsUnderHeadWhenNarrow;
    /// <summary>issues.preview.fields: ohne Schalter kein Platz, auch wenn die Steuerung schon Felder gezeigt hat;
    /// ohne Issue ebenso.</summary>
    [Test]
    procedure FieldsOnlyWithSwitchAndIssue;
    /// <summary>Gesperrte Felder nehmen keine Klicks an, die übrigen melden sich bei der Steuerung.</summary>
    [Test]
    procedure LockedFieldsReportNoClick;
    /// <summary>Der Inhalt eines anderen Issues entsteht neu; die Leiste steht wieder unter dessen Kopf.</summary>
    [Test]
    procedure FieldsStayUnderHeadOfNextIssue;
    /// <summary>Themenwechsel: Die Leiste trägt die Farben der Fläche, auf der sie steht.</summary>
    [Test]
    procedure FieldsFollowTheme;
    /// <summary>#1271: Felder kommen nach dem Issue und schieben schmal den Inhalt nach unten; der Kommentar aus der
    /// Meldung bleibt oben, bis jemand weiterblättert.</summary>
    [Test]
    procedure FieldsKeepTheAnchoredComment;
    /// <summary>Verstecktes und wieder gezeigtes Fenster melden sich bei der Steuerung: Sie bricht das Laden ab und
    /// holt es nach.</summary>
    [Test]
    procedure ReportsHiddenAndShown;
  end;

  /// <summary>Sperren mangels Recht (#2437): sperren und wieder freigeben, solange das Issue gezeigt wird.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFrameLockTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Fenster um den Frame.</summary>
    FHost: TForm;
    /// <summary>Prüfling: Schreiben und Verknüpfen möglich, Beginnen, Prüfen und Anhängen angeboten.</summary>
    FFrame: TAtlasIssueFrame;
    /// <summary>Gemeldete Wünsche, je mit Semikolon.</summary>
    FLog: string;
    /// <summary>Gemeldete Wünsche seit dem letzten Aufruf.</summary>
    function TakeLog: string;
    /// <summary>Ereignis, das AText in FLog einträgt.</summary>
    function Logged(const AText: string): TProc;
    /// <summary>Führt die nach dem Klick gemerkten Wünsche aus.</summary>
    procedure AfterClick;
    /// <summary>Ereignis wie Logged, das wie ein modaler Dialog weitere Nachrichten zulässt.</summary>
    function Dialog(const AText: string): TProc;
    /// <summary>AButton ist mit AReason gesperrt: grau, Schloss, Tooltip.</summary>
    procedure AssertLocked(AButton: TButton; const AReason: string);
  public
    /// <summary>Frame mit Checkliste, Verknüpfungen und Kommentar zeigen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Frame freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Beginnen, Prüfen und Anhängen (auch im Menü) sperren und freigeben; Beenden bleibt bedienbar.</summary>
    [Test]
    procedure ToolbarFollowsTheLocks;
    /// <summary>Die Sperren überstehen Laden und dasselbe Issue neu gezeigt; ohne Issue steht kein Grund da.</summary>
    [Test]
    procedure ToolbarStaysLockedWhileLoading;
    /// <summary>„★ Beobachten“ (#2435): nur mit Sternen im Tracker, nennt den Stand und meldet den Klick; beim
    /// Umschalten grau.</summary>
    [Test]
    procedure StarShowsTheState;
    /// <summary>Ohne Schreibrecht ist der Stern grau mit Grund, auch wenn sich der Stand dabei ändert.</summary>
    [Test]
    procedure StarFollowsTheLock;
    /// <summary>Kommentar gesperrt: nichts tippen, nichts senden, der Entwurf bleibt; danach geht er weg.</summary>
    [Test]
    procedure CommentIsLockedAndKeepsTheDraft;
    /// <summary>Steht Text im Kommentarfeld? Leerraum zählt nicht. Danach richtet sich, ob beim Schließen die Wahl
    /// bleibt, wer ihn sieht (#2436).</summary>
    [Test]
    procedure TellsCommentText;
    /// <summary>Tasten und Textbausteine ändern den gesperrten Entwurf nicht.</summary>
    [Test]
    procedure LockedCommentIgnoresKeysAndSnippets;
    /// <summary>„Als Kommentar übernehmen“ folgt dem Recht am Kommentar.</summary>
    [Test]
    procedure SummaryAsCommentFollowsTheLock;
    /// <summary>Knöpfe über dem Baum: dieselben Steuerelemente, gleicher Bildlauf, je eigener Grund.</summary>
    [Test]
    procedure LinkButtonsLockInPlace;
    /// <summary>Was einen modalen Dialog öffnet, kommt nach dem Klick (sein Steuerelement gehört zum Inhalt, den ein
    /// Neuaufbau freigibt) und nur einmal, auch wenn der Dialog die nächste Nachricht zulässt.</summary>
    [Test]
    procedure DialogsOpenAfterTheClickAndOnce;
    /// <summary>Checkliste: Kästchen nur lesend mit Grund, „Punkt hinzufügen“ und „Abhaken“ gesperrt, danach wieder
    /// schreibbar, ohne Neubau.</summary>
    [Test]
    procedure ChecklistLocksInPlace;
    /// <summary>Beide Gründe für „nur lesend“: Das fehlende Recht geht vor; fällt es weg, bleibt die Ablehnung.
    /// </summary>
    [Test]
    procedure ChecklistKeepsTheDeniedWrite;
  end;

  /// <summary>Bilder der Beschreibung beim Neuaufbau an Ort und Stelle (A12-7): Zustandsabfrage, Testlauf und
  /// Zusammenfassung bauen den Inhalt neu, ohne dass der Benutzer etwas tut.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFrameImageTests = class
  private
    FHost: TForm;
    FFrame: TAtlasIssueFrame;
    /// <summary>Angeforderte Adressen, je Anforderung mit „;“ abgeschlossen.</summary>
    FRequested: string;
    /// <summary>Bild Nummer AIndex im Inhalt.</summary>
    function Image(AIndex: Integer): TAtlasIssueImageBox;
    /// <summary>Bild Nummer AIndex zeigt die geladene Grafik in voller Größe.</summary>
    procedure AssertLoaded(AIndex: Integer; const AWhat: string);
    /// <summary>Frame zeigen bzw. verbergen.</summary>
    procedure ShowFrame(AVisible: Boolean);
  public
    /// <summary>Frame mit einem Bild in der Beschreibung zeigen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Frame freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ein geladenes Bild bleibt stehen und wird nicht noch einmal geladen, auch wenn der neue Text es öfter
    /// zeigt.</summary>
    [Test]
    procedure LoadedImageSurvives;
    /// <summary>Ein laufendes Laden wird nicht neu angefordert (das bräche es ab), ein neues Bild schon.</summary>
    [Test]
    procedure OnlyNewImagesAreRequested;
    /// <summary>Dasselbe Issue neu gezeigt: Geladene Bilder bleiben stehen, damit nichts springt; alle übrigen
    /// fordert Atlas noch einmal an, weil das Neuladen ihr Laden abgebrochen hat (#4333).</summary>
    [Test]
    procedure ShownAgainKeepsLoadedImages;
    /// <summary>Verborgen bricht das Laden der Bilder ab; wieder gezeigt holt Atlas die fehlenden nach, sonst nichts
    /// (#4333).</summary>
    [Test]
    procedure HiddenImagesAreCaughtUp;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  System.Classes,
  System.Types,
  System.UITypes,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.TaskTests,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.IssueViewRules,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Types,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Layout,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Deferred,
  Atlas.IDE.Tracker.Issues.Hosting.CommentEditor,
  Atlas.IDE.Tracker.Issues.Hosting.CommentHead,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Contract.AiSummary,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView,
  Atlas.IDE.Tracker.Issues.Hosting.FieldsPlace,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract.Stars;

const
  /// <summary>Adressen der Bilder in den Tests: Anhang aus Sample und ein neues.</summary>
  cImageUrl = 'https://beispiel.youtrack.cloud/api/files/1-2?sign=x';
  cNewImageUrl = 'https://beispiel.youtrack.cloud/api/files/1-9?sign=y';
  /// <summary>Größe des Bilds aus ImageBytes; die Höhe ist nicht die einer Fläche ohne Bild.</summary>
  cImageWidth = 40;
  cImageHeight = 30;
  cNow = 46323.5;
  /// <summary>Breite des Fensters mit der Feldleiste (#2434) rechts bzw. unter dem Kopf.</summary>
  cWideWindow = 900;
  cNarrowWindow = 400;
  /// <summary>Grund einer Sperre in den Tests.</summary>
  cReason = 'Kein Recht in ATL';

type
  /// <summary>Zugriff auf Click und Color jedes Steuerelements.</summary>
  TControlAccess = class(TControl);

  /// <summary>Rechnet seine Höhe in Resize aus der Breite, wie Doku, Abzeichen und Bilder.</summary>
  TGrowingBox = class(TCustomControl)
  private
    FExtra: Integer;
  protected
    procedure Resize; override;
  public
    /// <summary>Höhe zur Breite: ein Viertel davon und AExtra.</summary>
    function Wanted: Integer;
    /// <summary>Später um AExtra höher, wie nach dem Laden eines Bilds.</summary>
    procedure Grow(AExtra: Integer);
  end;

/// <summary>Text der Statuszeile von AFrame; '' wenn sie verborgen ist.</summary>
function StatusText(AFrame: TAtlasIssueFrame): string;
begin
  Result := '';
  if AFrame.Parts.Status.Visible then
  begin
    Result := AFrame.Parts.StatusLabel.Caption;
  end;
end;

function TGrowingBox.Wanted: Integer;
begin
  Result := Width div 4 + FExtra;
end;

procedure TGrowingBox.Resize;
begin
  inherited;
  if Height <> Wanted then
  begin
    Height := Wanted;
  end;
end;

procedure TGrowingBox.Grow(AExtra: Integer);
begin
  FExtra := AExtra;
  Height := Wanted;
end;

/// <summary>AUpper steht ganz über ALower (mit Abstand der Margins).</summary>
procedure AssertApart(AUpper, ALower: TControl; const AMessage: string);
begin
  Assert.IsTrue(AUpper.Top + AUpper.Height + AUpper.Margins.Bottom + ALower.Margins.Top <= ALower.Top, AMessage);
end;

/// <summary>Adressen aller Bilder im Inhalt.</summary>
function ImageUrls(AFrame: TAtlasIssueFrame): TArray<string>;
var
  mImage: TAtlasIssueImageBox;
begin
  Result := nil;
  for mImage in AFrame.Content.Images do
  begin
    Result := Result + [mImage.Url];
  end;
end;

function Sample(ACommentCount: Integer): TAtlasTrackerDetails;
var
  mComment: TAtlasTrackerComment;
  mAttachment: TAtlasTrackerAttachment;
  mLink: TAtlasTrackerLink;
  mIndex: Integer;
begin
  Result := TAtlasTrackerDetails.Empty;
  Result.Key := 'ATL-123';
  Result.Number := 123;
  Result.Title := 'Tracker im Plugin anbinden';
  Result.State := 'In Progress';
  Result.Priority := 'Major';
  Result.Labels := TArray<string>.Create('plugin');
  Result.Created := cNow - 2;
  Result.Updated := cNow - 3.5 / 24;
  Result.Description := 'Text mit **fett**.' + #10#10 + '![Skizze](skizze.png)' + #10#10 + 'Danach.';
  Result.CommentsLoaded := True;
  for mIndex := 1 to ACommentCount do
  begin
    mComment := Default(TAtlasTrackerComment);
    mComment.Author := 'autor' + IntToStr(mIndex);
    mComment.Created := cNow - 1 + mIndex / 100;
    mComment.Text := 'Kommentar ' + IntToStr(mIndex);
    Result.Comments := Result.Comments + [mComment];
  end;
  mAttachment := Default(TAtlasTrackerAttachment);
  mAttachment.Name := 'skizze.png';
  mAttachment.Size := 2048;
  mAttachment.Url := 'https://beispiel.youtrack.cloud/api/files/1-2?sign=x';
  Result.Attachments := [mAttachment];
  mAttachment.Name := 'log.txt';
  mAttachment.Size := -1;
  mAttachment.Url := 'https://beispiel.youtrack.cloud/api/files/1-3';
  Result.Attachments := Result.Attachments + [mAttachment];
  mLink := Default(TAtlasTrackerLink);
  mLink.Key := 'ATL-100';
  mLink.Title := 'Einstellungen';
  mLink.Relation := 'depends on';
  mLink.Local := True;
  Result.Links := [mLink];
end;

/// <summary>Label mit ACaption im Frame; nil ohne.</summary>
function LabelOf(AFrame: TAtlasIssueFrame; const ACaption: string): TLabel;
var
  mIndex: Integer;
begin
  for mIndex := 0 to AFrame.ComponentCount - 1 do
  begin
    if (AFrame.Components[mIndex] is TLabel) and (TLabel(AFrame.Components[mIndex]).Caption = ACaption) then
    begin
      Exit(TLabel(AFrame.Components[mIndex]));
    end;
  end;
  Result := nil;
end;

/// <summary>Kopf eines Kommentars im Frame, dessen Text mit AStart beginnt; nil ohne.</summary>
function HeadStarting(AFrame: TAtlasIssueFrame; const AStart: string): TAtlasIssueCommentHead;
var
  mIndex: Integer;
begin
  for mIndex := 0 to AFrame.ComponentCount - 1 do
  begin
    if (AFrame.Components[mIndex] is TAtlasIssueCommentHead) and
      TAtlasIssueCommentHead(AFrame.Components[mIndex]).Text.StartsWith(AStart) then
    begin
      Exit(TAtlasIssueCommentHead(AFrame.Components[mIndex]));
    end;
  end;
  Result := nil;
end;

function SampleSummary(const AKey: string; AStale: Boolean): TAtlasIssueSummaryShown;
var
  mQuestion: TAtlasIssueSummaryQuestion;
  mUnit: TAtlasIssueSummaryUnit;
begin
  Result := Default(TAtlasIssueSummaryShown);
  Result.Kind := TAtlasIssueSummaryKind.Ready;
  Result.Key := AKey;
  Result.Stale := AStale;
  Result.Summary.Status := 'Fix liegt im PR.';
  mQuestion := Default(TAtlasIssueSummaryQuestion);
  mQuestion.Question := 'Welche Version?';
  mQuestion.Who := 'Anna';
  Result.Summary.Questions := [mQuestion];
  Result.Summary.NextStep := 'PR prüfen';
  Result.Summary.Units := ['Atlas.Core.Save'];
  mUnit := Default(TAtlasIssueSummaryUnit);
  mUnit.Name := 'Atlas.Core.Save';
  mUnit.Path := 'C:\Src\Atlas.Core.Save.pas';
  Result.Units := [mUnit];
end;

{ TAtlasIssueFrameTests }

procedure TAtlasIssueFrameTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasIssueFrameTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueFrameTests.EmptyStateDisablesButtons;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mFrame.ShowEmpty;
    Assert.IsFalse(mFrame.GetState.HasDetails);
    Assert.IsTrue(mFrame.Parts.Empty.Visible);
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewEmpty), mFrame.Parts.Empty.Caption);
    Assert.IsFalse(mFrame.Parts.Start.Enabled);
    Assert.IsFalse(mFrame.Parts.Browse.Enabled);
    Assert.IsFalse(mFrame.Parts.CopyKey.Enabled);
    Assert.IsFalse(mFrame.Parts.Refresh.Enabled);
    Assert.AreEqual('', StatusText(mFrame));
    Assert.AreEqual(0, Integer(mFrame.Content.Docs.Count));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.ShowsHeaderBadgesAndLists;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
  mRequested: TArray<string>;
begin
  mRequested := nil;
  mHost := TForm.CreateNew(nil);
  try
    mHost.Width := 700;
    mHost.Height := 600;
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mEvents := mFrame.GetEvents;
    mEvents.Images :=
      procedure(AUrls: TArray<string>)
      begin
        mRequested := AUrls;
      end;
    mFrame.SetEvents(mEvents);
    mFrame.SetFlag(TAtlasIssueFlag.CanStart, True);
    mFrame.ShowDetails(Sample(1), cNow, '', False);
    Assert.IsTrue(mFrame.GetState.HasDetails);
    Assert.IsFalse(mFrame.Parts.Empty.Visible);
    Assert.AreEqual('ATL-123', mFrame.Content.KeyLabel.Caption);
    Assert.AreEqual('Tracker im Plugin anbinden', mFrame.Content.TitleLabel.Caption);
    Assert.IsTrue(mFrame.Parts.Start.Enabled);
    Assert.IsTrue(mFrame.Parts.Browse.Enabled);
    // Zustand, Priorität, Label, erstellt, aktualisiert.
    Assert.AreEqual(5, Integer(Length(mFrame.Content.Badges.Texts)));
    Assert.AreEqual('In Progress', mFrame.Content.Badges.Texts[0]);
    Assert.AreEqual(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssuePreviewBadgeUpdated,
      [TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssuePreviewHours, [3])]), mFrame.Content.Badges.Texts[4]);
    // Beschreibung in zwei Doku-Stücken um das Bild, dazu der Kommentar.
    Assert.AreEqual(3, Integer(mFrame.Content.Docs.Count));
    Assert.AreEqual(1, Integer(Length(ImageUrls(mFrame))));
    Assert.AreEqual('https://beispiel.youtrack.cloud/api/files/1-2?sign=x', ImageUrls(mFrame)[0], 'Bild aus dem Anhang');
    Assert.AreEqual(1, Integer(Length(mRequested)), 'Bild wird geladen');
    Assert.AreEqual(2, Integer(mFrame.Content.Attachments.Items.Count));
    Assert.AreEqual('skizze.png', mFrame.Content.Attachments.Items[0].Caption);
    Assert.AreEqual('2,0 KB', mFrame.Content.Attachments.Items[0].SubItems[0].Replace('.', ','));
    Assert.AreEqual('–', mFrame.Content.Attachments.Items[1].SubItems[0], 'Größe unbekannt');
    Assert.AreEqual(1, Integer(mFrame.Content.Links.Items.Count));
    Assert.AreEqual('ATL-100', mFrame.Content.Links.Items[0].Caption);
    Assert.AreEqual('depends on', mFrame.Content.Links.Items[0].SubItems[1]);
    Assert.IsNull(mFrame.Content.Older, 'ein Kommentar: nichts eingeklappt');
  finally
    mHost.Free;
    mRequested := nil;
  end;
end;

procedure TAtlasIssueFrameTests.OlderCommentsCollapsed;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mFrame.ShowDetails(Sample(TAtlasIssuePreview.cShownComments + 2), cNow, '', False);
    Assert.IsNotNull(mFrame.Content.Older);
    Assert.AreEqual(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssuePreviewOlderComments, [2]),
      mFrame.Content.Older.Caption);
    Assert.IsFalse(mFrame.GetState.CommentsExpanded);
    // Beschreibung (zwei Stücke) und die neuesten Kommentare.
    Assert.AreEqual(2 + TAtlasIssuePreview.cShownComments, Integer(mFrame.Content.Docs.Count));
    mFrame.ShowDetails(Sample(TAtlasIssuePreview.cShownComments + 1), cNow, '', False);
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewOlderComment),
      mFrame.Content.Older.Caption);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.AnchorExpandsAndMarksComment;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mDetails: TAtlasTrackerDetails;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mDetails := Sample(TAtlasIssuePreview.cShownComments + 2);
    mFrame.ShowDetails(mDetails, cNow, '', False);
    Assert.AreEqual(Integer(-1), mFrame.Content.AnchorComment, 'ohne Anker');
    // Der zweite Kommentar ist eingeklappt: Der Anker klappt auf und hebt ihn hervor.
    mFrame.SetAnchor(mDetails.Comments[1].Created);
    mFrame.ShowDetails(mDetails, cNow, '', False);
    Assert.AreEqual(Integer(1), mFrame.Content.AnchorComment);
    Assert.IsTrue(mFrame.GetState.CommentsExpanded);
    Assert.IsNull(mFrame.Content.Older, 'alle Kommentare sichtbar');
    // Gefunden: Ein erneutes Laden springt nicht noch einmal.
    mFrame.ShowDetails(mDetails, cNow, '', False);
    Assert.AreEqual(Integer(-1), mFrame.Content.AnchorComment);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.SameKeyOfOtherTrackerStartsFresh;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mDetails: TAtlasTrackerDetails;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mDetails := Sample(TAtlasIssuePreview.cShownComments + 2);
    mDetails.Page := 'https://github.com/o/code/issues/42';
    mFrame.SetAnchor(mDetails.Comments[1].Created);
    mFrame.ShowDetails(mDetails, cNow, '', False);
    Assert.IsTrue(mFrame.GetState.CommentsExpanded);
    mFrame.ShowDetails(mDetails, cNow, '', False);
    Assert.IsTrue(mFrame.GetState.CommentsExpanded, 'dasselbe Issue frisch geladen');
    mDetails.Page := 'https://github.com/o/doku/issues/42';
    mFrame.ShowDetails(mDetails, cNow, '', False);
    Assert.IsFalse(mFrame.GetState.CommentsExpanded, 'anderes Repository');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.SelectedLinkOpensAfterTheClick;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
  mOpened: string;
begin
  mOpened := '';
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mEvents := mFrame.GetEvents;
    mEvents.OpenLink :=
      procedure(ALink: TAtlasTrackerLink)
      begin
        mOpened := mOpened + ALink.Key;
      end;
    mFrame.SetEvents(mEvents);
    mFrame.ShowDetails(Sample(0), cNow, '', False);
    mFrame.Content.Links.OnClick(mFrame.Content.Links);
    mFrame.Perform(cWM_ATLAS_ISSUE_DEFERRED, 0, 0);
    Assert.AreEqual('', mOpened, 'nichts gewählt');
    mFrame.Content.Links.Selected := mFrame.Content.Links.Items[0];
    mFrame.Content.Links.OnClick(mFrame.Content.Links);
    Assert.AreEqual('', mOpened, 'nicht im Klick');
    mFrame.Perform(cWM_ATLAS_ISSUE_DEFERRED, 0, 0);
    Assert.AreEqual('ATL-100', mOpened);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.LoadingErrorAndHistory;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
  mFix: TAtlasIssueFix;
  mBack: Integer;
begin
  mFix := TAtlasIssueFix.None;
  mBack := 0;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mEvents := mFrame.GetEvents;
    mEvents.Fix :=
      procedure(AFix: TAtlasIssueFix)
      begin
        mFix := AFix;
      end;
    mEvents.Back :=
      procedure
      begin
        Inc(mBack);
      end;
    mFrame.SetEvents(mEvents);
    mFrame.ShowEmpty;
    mFrame.SetFlag(TAtlasIssueFlag.Loading, True);
    Assert.IsTrue((TAtlasIssueFlag.Loading in mFrame.GetFlags));
    Assert.IsTrue(mFrame.Parts.Progress.Visible);
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewLoading), StatusText(mFrame));
    Assert.IsTrue(mFrame.Parts.Refresh.Enabled, 'Abbrechen');
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewCancel), mFrame.Parts.Refresh.Caption);
    mFrame.SetFlag(TAtlasIssueFlag.Loading, False);
    mFrame.ShowError(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorToken), TAtlasIssueFix.EnterToken);
    Assert.AreEqual(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorToken), StatusText(mFrame));
    Assert.IsTrue(mFrame.Parts.Fix.Visible);
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewFixToken), mFrame.Parts.Fix.Caption);
    mFrame.Parts.Fix.Click;
    Assert.AreEqual<TAtlasIssueFix>(TAtlasIssueFix.EnterToken, mFix);
    // Alter Stand mit Hinweis statt Fehler.
    mFrame.ShowDetails(Sample(0), cNow, 'Stand vom 28.10.2026 10:00', False);
    Assert.AreEqual('Stand vom 28.10.2026 10:00', StatusText(mFrame));
    Assert.AreEqual('Stand vom 28.10.2026 10:00', mFrame.GetState.Stale);
    Assert.IsFalse(mFrame.Parts.Fix.Visible);
    mFrame.SetHistory(True, False);
    Assert.IsTrue(mFrame.Parts.BackAction.Enabled);
    Assert.IsFalse(mFrame.Parts.ForwardAction.Enabled);
    mFrame.Parts.Back.Click;
    Assert.AreEqual(1, mBack);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.CommentsSwitchedOff;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mFrame.ShowDetails(Sample(5), cNow, '', True);
    Assert.IsNull(mFrame.Content.Older);
    Assert.AreEqual(2, Integer(mFrame.Content.Docs.Count), 'nur die Beschreibung');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.ChecklistProgressAndBoxes;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mDetails: TAtlasTrackerDetails;
begin
  mHost := TForm.CreateNew(nil);
  try
    mHost.Width := 700;
    mHost.Height := 600;
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    // Ohne Checkliste: Kopfzeile wie bisher, kein „Punkt hinzufügen …“.
    mFrame.ShowDetails(Sample(0), cNow, '', False);
    Assert.AreEqual('', mFrame.Content.ProgressText);
    Assert.AreEqual('ATL-123', mFrame.Content.KeyLabel.Caption);
    Assert.IsNull(mFrame.Content.TaskBox);
    Assert.IsNull(mFrame.Content.AddTask);
    mDetails := Sample(0);
    mDetails.Description := 'Vorher' + #10#10 + '- [x] a' + #10 + '- [ ] b' + #10 + '1. [x] c';
    mFrame.ShowDetails(mDetails, cNow, '', False);
    Assert.AreEqual('2/3', mFrame.Content.ProgressText);
    Assert.AreEqual('ATL-123 · 2/3', mFrame.Content.KeyLabel.Caption);
    Assert.AreEqual(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueChecklistProgress, [2, 3]),
      mFrame.Content.KeyLabel.Hint);
    Assert.IsNotNull(mFrame.Content.TaskBox);
    Assert.IsTrue(mFrame.Content.TaskBox.HasTasks);
    Assert.IsFalse(mFrame.Content.TaskBox.TasksLocked);
    Assert.IsNotNull(mFrame.Content.AddTask);
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueChecklistAdd), mFrame.Content.AddTask.Caption);
    // Geschrieben: neuer Text ohne Neuladen.
    mFrame.ReplaceText('', '- [x] a' + #10 + '- [x] b' + #10 + '1. [x] c');
    Assert.AreEqual('3/3', mFrame.Content.ProgressText);
    Assert.AreEqual('- [x] a' + #10 + '- [x] b' + #10 + '1. [x] c', mFrame.GetState.Details.Description);
    // Während des Schreibens die Meldung „Wird gespeichert …“.
    mFrame.SetFlag(TAtlasIssueFlag.ChecklistBusy, True);
    Assert.IsTrue((TAtlasIssueFlag.ChecklistBusy in mFrame.GetFlags));
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueChecklistSaving), StatusText(mFrame));
    mFrame.SetFlag(TAtlasIssueFlag.ChecklistBusy, False);
    Assert.IsFalse((TAtlasIssueFlag.ChecklistBusy in mFrame.GetFlags));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.ChecklistReadOnlyAndSwitchedOff;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mDetails: TAtlasTrackerDetails;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mDetails := Sample(0);
    mDetails.Description := '- [x] a' + #10 + '- [ ] b';
    mFrame.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, True);
    mFrame.ShowDetails(mDetails, cNow, '', False);
    Assert.AreEqual('1/2', mFrame.Content.ProgressText, 'Fortschritt auch ohne Schreibrecht');
    Assert.IsTrue(mFrame.Content.TaskBox.TasksLocked);
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueChecklistReadOnly),
      mFrame.Content.TaskBox.Hints.Task);
    Assert.IsFalse(mFrame.Content.AddTask.Visible, 'ohne Schreibrecht nichts hinzufügen');
    // issues.preview.checklists aus: Listen wie geschrieben, kein Fortschritt.
    mFrame.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, False);
    mFrame.SetFlag(TAtlasIssueFlag.Checklists, False);
    Assert.AreEqual('', mFrame.Content.ProgressText);
    Assert.AreEqual('ATL-123', mFrame.Content.KeyLabel.Caption);
    Assert.IsNull(mFrame.Content.TaskBox);
    Assert.IsNull(mFrame.Content.AddTask);
  finally
    mHost.Free;
  end;
end;

function TreeSample: TAtlasTrackerDetails;

  function Linked(const AKey, ATitle, AState: string; AKind: TAtlasTrackerLinkKind;
    AResolved: Boolean): TAtlasTrackerLink;
  begin
    Result := Default(TAtlasTrackerLink);
    Result.Key := AKey;
    Result.Title := ATitle;
    Result.Kind := AKind;
    Result.State := AState;
    Result.StateKnown := True;
    Result.Resolved := AResolved;
    Result.Local := True;
  end;

begin
  Result := Sample(0);
  Result.Links := TArray<TAtlasTrackerLink>.Create(
    Linked('ATL-90', 'Alte Vorschau', '', TAtlasTrackerLinkKind.Duplicates, False),
    Linked('ATL-131', 'Baum', 'Fixed', TAtlasTrackerLinkKind.Subtask, True),
    Linked('ATL-129', 'Tracker-Anbindung', 'In Progress', TAtlasTrackerLinkKind.DependsOn, False),
    Linked('ATL-132', 'Warnung', '', TAtlasTrackerLinkKind.Subtask, True),
    Linked('ATL-133', 'Anlegen', 'Open', TAtlasTrackerLinkKind.Subtask, False));
end;

/// <summary>Regeln der Ansicht für die Texte der Verknüpfungen.</summary>
function ViewRules: IAtlasIssueViewRules;
begin
  Result := TAtlasIssueViewRules.Create;
end;

/// <summary>Drei Gruppen des Baums zu TreeSample in fester Reihenfolge: Hängt ab von, Unteraufgaben, Duplikat von.
/// </summary>
procedure CheckLinkGroups(ATree: TTreeView);
var
  mNode: TTreeNode;
begin
  mNode := ATree.Items.GetFirstNode;
  Assert.AreEqual('Hängt ab von (1)', mNode.Text);
  Assert.IsTrue(mNode.Expanded);
  Assert.AreEqual(1, Integer(mNode.Count));
  Assert.AreEqual(TAtlasIssueLinkText.Row(ViewRules, TreeSample.Links[2]), mNode.Item[0].Text);
  mNode := mNode.getNextSibling;
  Assert.AreEqual('Unteraufgaben 2/3', mNode.Text);
  Assert.IsTrue(mNode.Expanded);
  Assert.AreEqual(3, Integer(mNode.Count));
  Assert.IsTrue(mNode.Item[0].Text.Contains('ATL-131'), 'Reihenfolge des Trackers');
  mNode := mNode.getNextSibling;
  Assert.AreEqual('Duplikat von (1)', mNode.Text);
  Assert.IsFalse(mNode.Expanded, 'eingeklappt');
  Assert.IsNull(mNode.getNextSibling);
end;

procedure TAtlasIssueFrameTests.LinksAsTree;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
  mSubtask, mLink: Integer;
begin
  mSubtask := 0;
  mLink := 0;
  mHost := TForm.CreateNew(nil);
  try
    mHost.Width := 700;
    mHost.Height := 600;
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mEvents := mFrame.GetEvents;
    mEvents.CreateSubtask :=
      procedure
      begin
        Inc(mSubtask);
      end;
    mEvents.AddLink :=
      procedure
      begin
        Inc(mLink);
      end;
    mFrame.SetEvents(mEvents);
    mFrame.SetFlag(TAtlasIssueFlag.LinksAsTree, True);
    mFrame.SetFlag(TAtlasIssueFlag.CanWriteLinks, True);
    mFrame.ShowDetails(TreeSample, cNow, '', False);
    Assert.IsNull(mFrame.Content.Links, 'Baum statt Liste');
    Assert.IsNotNull(mFrame.Content.LinkTree);
    CheckLinkGroups(mFrame.Content.LinkTree);
    // Knöpfe über dem Baum.
    mFrame.Content.CreateSubtask.Click;
    mFrame.Content.AddLink.Click;
    // Gemeldet wird nach dem Klick: Der Dialog lässt einen Neuaufbau zu, der den Knopf freigibt.
    mFrame.Perform(cWM_ATLAS_ISSUE_DEFERRED, 0, 0);
    Assert.AreEqual(1, mSubtask);
    Assert.AreEqual(1, mLink);
    // Ohne Schreibrecht keine Knöpfe; ohne Baum die Liste wie bisher.
    mFrame.SetFlag(TAtlasIssueFlag.CanWriteLinks, False);
    mFrame.ShowDetails(TreeSample, cNow, '', False);
    Assert.IsNull(mFrame.Content.CreateSubtask);
    Assert.IsNull(mFrame.Content.AddLink);
    mFrame.SetFlag(TAtlasIssueFlag.LinksAsTree, False);
    mFrame.ShowDetails(TreeSample, cNow, '', False);
    Assert.IsNull(mFrame.Content.LinkTree);
    Assert.AreEqual(5, Integer(mFrame.Content.Links.Items.Count));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.LinkRowAndGroupTexts;
var
  mLink: TAtlasTrackerLink;
  mGroup: TAtlasTrackerLinkGroup;
begin
  mLink := TreeSample.Links[2];
  Assert.AreEqual('⛔  ATL-129  Tracker-Anbindung  — In Progress · blockiert dieses Issue',
    TAtlasIssueLinkText.Row(ViewRules, mLink));
  mLink.Resolved := True;
  mLink.State := '';
  Assert.AreEqual('✓  ATL-129  Tracker-Anbindung  — erledigt', TAtlasIssueLinkText.Row(ViewRules, mLink));
  mLink.Kind := TAtlasTrackerLinkKind.Subtask;
  mLink.Resolved := False;
  mLink.Title := '';
  Assert.AreEqual('○  ATL-129  — offen', TAtlasIssueLinkText.Row(ViewRules, mLink));
  mLink.StateKnown := False;
  Assert.AreEqual('?  ATL-129  — Zustand unbekannt', TAtlasIssueLinkText.Row(ViewRules, mLink));
  mGroup := Default(TAtlasTrackerLinkGroup);
  mGroup.Kind := TAtlasTrackerLinkKind.Mentioned;
  mGroup.Total := 4;
  Assert.AreEqual('Erwähnt in (4)', TAtlasIssueLinkText.Group(ViewRules, mGroup));
  mGroup.Kind := TAtlasTrackerLinkKind.Subtask;
  mGroup.Done := 0;
  Assert.AreEqual('Unteraufgaben 0/4', TAtlasIssueLinkText.Group(ViewRules, mGroup));
end;

procedure TAtlasIssueFrameTests.DevelopmentTabAndSwitch;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
  mShown: Integer;
begin
  mShown := 0;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mEvents := mFrame.GetEvents;
    mEvents.DevelopmentShown :=
      procedure
      begin
        Inc(mShown);
      end;
    mFrame.SetEvents(mEvents);
    mFrame.ShowDetails(Sample(1), cNow, '', False);
    Assert.AreEqual(3, mFrame.Parts.Pages.PageCount);
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewTabDetails),
      mFrame.Parts.Pages.Pages[0].Caption);
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewTabDevelopment),
      mFrame.Parts.Pages.Pages[1].Caption);
    Assert.IsTrue((TAtlasIssueFlag.Development in mFrame.GetFlags), 'Vorgabe an');
    Assert.AreEqual<TAtlasIssueTab>(TAtlasIssueTab.Details, mFrame.ActiveTab, 'Details zuerst');
    Assert.AreEqual(0, mShown, 'gesucht wird erst beim Zeigen');
    mFrame.SelectTab(TAtlasIssueTab.Development);
    Assert.AreEqual<TAtlasIssueTab>(TAtlasIssueTab.Development, mFrame.ActiveTab);
    Assert.AreEqual(1, mShown);
    mFrame.SelectTab(TAtlasIssueTab.Development);
    Assert.AreEqual(1, mShown, 'schon sichtbar');
    // Aus: zurück auf Details, der Reiter fehlt und lässt sich nicht wählen.
    mFrame.SetFlag(TAtlasIssueFlag.Development, False);
    Assert.IsFalse((TAtlasIssueFlag.Development in mFrame.GetFlags));
    Assert.AreEqual<TAtlasIssueTab>(TAtlasIssueTab.Details, mFrame.ActiveTab);
    Assert.IsFalse(mFrame.Parts.Pages.Pages[1].TabVisible);
    mFrame.SelectTab(TAtlasIssueTab.Development);
    Assert.AreEqual<TAtlasIssueTab>(TAtlasIssueTab.Details, mFrame.ActiveTab);
    Assert.AreEqual(1, mShown);
    mFrame.SetFlag(TAtlasIssueFlag.Development, True);
    Assert.IsTrue(mFrame.Parts.Pages.Pages[0].TabVisible);
    Assert.IsTrue(mFrame.Parts.Pages.Pages[1].TabVisible);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.HistoryTabAndSwitch;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
  mShown: Integer;
begin
  mShown := 0;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mEvents := mFrame.GetEvents;
    mEvents.HistoryShown :=
      procedure
      begin
        Inc(mShown);
      end;
    mFrame.SetEvents(mEvents);
    mFrame.ShowDetails(Sample(1), cNow, '', False);
    Assert.AreEqual('Verlauf', mFrame.Parts.HistorySheet.Caption);
    Assert.IsFalse(mFrame.Parts.HistorySheet.TabVisible, 'erst mit dem Schalter');
    mFrame.SelectTab(TAtlasIssueTab.History);
    Assert.AreEqual<TAtlasIssueTab>(TAtlasIssueTab.Details, mFrame.ActiveTab);
    mFrame.SetFlag(TAtlasIssueFlag.History, True);
    Assert.IsTrue(mFrame.Parts.HistorySheet.TabVisible);
    Assert.AreEqual(0, mShown, 'geladen wird erst beim Zeigen');
    mFrame.SelectTab(TAtlasIssueTab.History);
    Assert.AreEqual<TAtlasIssueTab>(TAtlasIssueTab.History, mFrame.ActiveTab);
    Assert.AreEqual(1, mShown);
    // Nur noch „Verlauf“ neben „Details“: Der gewählte Reiter bleibt.
    mFrame.SetFlag(TAtlasIssueFlag.Development, False);
    Assert.AreEqual<TAtlasIssueTab>(TAtlasIssueTab.History, mFrame.ActiveTab);
    Assert.IsTrue(mFrame.Parts.DetailsSheet.TabVisible);
    mFrame.SelectTab(TAtlasIssueTab.Details);
    Assert.AreEqual<TAtlasIssueTab>(TAtlasIssueTab.Details, mFrame.ActiveTab);
    // Wahl mit der Maus oder Strg+Tab: Das PageControl meldet sie über OnChange.
    mFrame.Parts.Pages.ActivePage := mFrame.Parts.HistorySheet;
    mFrame.Parts.Pages.OnChange(mFrame.Parts.Pages);
    Assert.AreEqual(2, mShown);
    mFrame.SetFlag(TAtlasIssueFlag.History, False);
    Assert.AreEqual<TAtlasIssueTab>(TAtlasIssueTab.Details, mFrame.ActiveTab);
    Assert.IsFalse(mFrame.Parts.DetailsSheet.TabVisible, 'ein Reiter: keine Leiste');
  finally
    mHost.Free;
  end;
end;

/// <summary>Teilansichten von AFrame als Text, in der Reihenfolge des Records: „+“ da, „-“ fehlt.</summary>
/// <remarks>Eigene Routine: Die Interfaces gehören dem Frame und müssen vor ihm losgelassen sein.</remarks>
function PartsText(AFrame: TAtlasIssueFrame): string;
const
  cMarks: array[Boolean] of string = ('-', '+');
var
  mView: IAtlasIssueView;
  mParts: TAtlasIssueViewParts;
begin
  mView := AFrame;
  mParts := mView.Parts;
  Result := cMarks[mParts.Checklist <> nil] + cMarks[mParts.Development <> nil] + cMarks[mParts.Fields <> nil] +
    cMarks[mParts.History <> nil] + cMarks[mParts.Reactions <> nil];
end;

procedure TAtlasIssueFrameTests.ViewPartsNameTheParts;
var
  mHost: TForm;
begin
  mHost := TForm.CreateNew(nil);
  try
    Assert.AreEqual('+++++', PartsText(NewFrame(mHost, TAtlasIssueViewRules.Create)));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.AttachButtonAndMenu;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
  mCalls: Integer;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mCalls := 0;
    mEvents := mFrame.GetEvents;
    mEvents.Attach :=
      procedure
      begin
        Inc(mCalls);
      end;
    mFrame.SetEvents(mEvents);
    mFrame.ShowEmpty;
    Assert.IsFalse(mFrame.Parts.Attach.Visible, 'issues.attach aus');
    Assert.IsFalse(mFrame.Parts.AttachItem.Visible);
    mFrame.SetFlag(TAtlasIssueFlag.CanAttach, True);
    Assert.IsTrue(mFrame.Parts.Attach.Visible);
    Assert.IsFalse(mFrame.Parts.Attach.Enabled, 'ohne Issue');
    mFrame.ShowDetails(Sample(1), cNow, '', False);
    Assert.IsTrue(mFrame.Parts.Attach.Enabled);
    Assert.IsTrue(mFrame.Parts.AttachItem.Visible);
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewAttachMenu), mFrame.Parts.AttachItem.Caption);
    mFrame.Parts.Attach.Click;
    mFrame.Parts.AttachItem.Click;
    Assert.AreEqual(2, mCalls);
    mFrame.SetFlag(TAtlasIssueFlag.CanAttach, False);
    Assert.IsFalse(mFrame.Parts.Attach.Visible);
    mFrame.SetEvents(Default(TAtlasIssueViewEvents));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.ReviewButton;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
  mCalls: Integer;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mCalls := 0;
    mEvents := mFrame.GetEvents;
    mEvents.Review :=
      procedure
      begin
        Inc(mCalls);
      end;
    mFrame.SetEvents(mEvents);
    mFrame.ShowEmpty;
    mFrame.SetFlag(TAtlasIssueFlag.CanReview, True);
    Assert.IsFalse(mFrame.Parts.Review.Visible, 'ohne Issue');
    mFrame.ShowDetails(Sample(1), cNow, '', False);
    Assert.IsTrue(mFrame.Parts.Review.Visible);
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewReview), mFrame.Parts.Review.Caption);
    mFrame.Parts.Review.Click;
    Assert.AreEqual(1, mCalls);
    mFrame.SetFlag(TAtlasIssueFlag.CanReview, False);
    Assert.IsFalse(mFrame.Parts.Review.Visible, 'kein Prüfzustand');
    mFrame.SetEvents(Default(TAtlasIssueViewEvents));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.LayoutPlacesInOrderAndClears;
var
  mHost: TForm;
  mBox: TScrollBox;
  mLayout: TAtlasIssueLayout;
  mCard: TAtlasIssueCard;
  mInside, mBelow: TLabel;
begin
  mHost := TForm.CreateNew(nil);
  mLayout := nil;
  try
    mBox := TScrollBox.Create(mHost);
    mBox.Parent := mHost;
    mLayout := TAtlasIssueLayout.Create(mHost, mBox, nil);
    mLayout.BeginUpdate;
    try
      mLayout.AddSection('Abschnitt');
      mCard := mLayout.BeginCard(0.1);
      mInside := mLayout.AddText('in der Karte', False);
      Assert.AreEqual(Int64(mCard.Fill), Int64(mLayout.ContentColors.Surface), 'in der Karte deren Fläche');
      mLayout.EndCard;
      mBelow := mLayout.AddText('darunter', True);
    finally
      mLayout.EndUpdate;
    end;
    Assert.AreEqual(1, mBox.ControlCount, 'nur die Ablagefläche im Bildlauf');
    Assert.AreEqual(3, mLayout.Stack.ControlCount, 'Überschrift, Karte, Text');
    Assert.AreSame(mCard, mInside.Parent);
    Assert.AreSame(mLayout.Stack, mBelow.Parent);
    AssertApart(mCard, mBelow, 'in der Reihenfolge des Anlegens, ohne Überlappung');
    Assert.IsTrue(mCard.Height >= mInside.Top + mInside.Height, 'Karte umfasst ihren Inhalt');
    Assert.AreEqual(Int64(mLayout.Colors.Surface), Int64(mLayout.ContentColors.Surface),
      'nach der Karte wieder der Bildlauf');
    mLayout.Clear;
    Assert.AreEqual(0, mLayout.Stack.ControlCount, 'alles frei');
    // Neu ablegen nach dem Freigeben einer Karte samt Inhalt: Die Fläche hält nichts Freigegebenes fest.
    mLayout.BeginUpdate;
    try
      mBelow := mLayout.AddText('neu', False);
    finally
      mLayout.EndUpdate;
    end;
    Assert.AreEqual(1, mLayout.Stack.ControlCount, 'nur der neue Text');
    Assert.AreEqual(Integer(mLayout.Stack.Padding.Top + mBelow.Margins.Top), mBelow.Top, 'oben in der Fläche');
  finally
    mLayout.Free;
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.StackKeepsPartsApart;
var
  mHost: TForm;
  mStack: TAtlasIssueStack;
  mFirst: TPanel;
  mGrowing: TGrowingBox;
  mLast: TPanel;
  mWidth: Integer;
begin
  mHost := TForm.CreateNew(nil);
  try
    mHost.Width := 400;
    mHost.Height := 300;
    mStack := TAtlasIssueStack.Create(mHost);
    mStack.Parent := mHost;
    mStack.Align := alTop;
    mFirst := TPanel.Create(mHost);
    mFirst.Height := 30;
    mFirst.AlignWithMargins := True;
    mFirst.Parent := mStack;
    mGrowing := TGrowingBox.Create(mHost);
    mGrowing.AlignWithMargins := True;
    mGrowing.Parent := mStack;
    mLast := TPanel.Create(mHost);
    // Top zählt nicht: Reihenfolge des Einhängens.
    mLast.Top := 0;
    mLast.Height := 20;
    mLast.AlignWithMargins := True;
    mLast.Parent := mStack;
    mGrowing.HandleNeeded;
    mStack.Arrange;
    Assert.IsTrue(mGrowing.Height > 0, 'Höhe aus der Breite');
    Assert.AreEqual(mGrowing.Wanted, mGrowing.Height);
    AssertApart(mFirst, mGrowing, 'erstes über dem wachsenden');
    AssertApart(mGrowing, mLast, 'wachsendes über dem letzten');
    // Später höher (z. B. Bild geladen): Die Fläche richtet über RequestAlign neu aus.
    mGrowing.Grow(50);
    Assert.AreEqual(mGrowing.Wanted, mGrowing.Height, 'später höher');
    AssertApart(mGrowing, mLast, 'nach der späteren Änderung');
    Assert.IsTrue(mStack.Height >= mLast.Top + mLast.Height, 'Fläche wächst mit');
    // Breiteres Fenster: mehr Höhe, nichts überlappt.
    mWidth := mGrowing.Width;
    mHost.Width := mHost.Width + 200;
    mStack.Arrange;
    Assert.IsTrue(mGrowing.Width > mWidth, 'volle Breite');
    Assert.AreEqual(mGrowing.Wanted, mGrowing.Height, 'neue Breite, neue Höhe');
    AssertApart(mGrowing, mLast, 'nach neuer Breite');
  finally
    mHost.Free;
  end;
end;

/// <summary>Ereignisse des Inhalts; jedes trägt seinen Aufruf als Zeile in ALog ein.</summary>
function LoggedEvents(ALog: TStrings): TAtlasIssueViewEvents;
begin
  Result := Default(TAtlasIssueViewEvents);
  Result.OpenLink :=
    procedure(ALink: TAtlasTrackerLink)
    begin
      ALog.Add('Link ' + ALink.Key);
    end;
  Result.OpenUrl :=
    procedure(AUrl: string)
    begin
      ALog.Add('Kennung ' + AUrl);
    end;
  Result.ToggleTask :=
    procedure(AIndex: Integer)
    begin
      ALog.Add('Kästchen ' + IntToStr(AIndex));
    end;
  Result.AddTask :=
    procedure
    begin
      ALog.Add('Punkt');
    end;
  Result.TaskTest :=
    procedure(ARequest: TAtlasChecklistTestRequest)
    begin
      ALog.Add('Test ' + ARequest.Test);
    end;
  Result.CreateSubtask :=
    procedure
    begin
      ALog.Add('Unteraufgabe');
    end;
  Result.AddLink :=
    procedure
    begin
      ALog.Add('Verknüpfen');
    end;
  Result.Summarize :=
    procedure
    begin
      ALog.Add('Zusammenfassen');
    end;
end;

procedure TAtlasIssueFrameTests.DeferredRunsInOrderOnce;
const
  cDeferredLog = 'Neuaufbau;Link ATL-7;Kennung atlas-issue:#42;Kästchen 2;Punkt;Test TLauf.Grenze;Unteraufgabe;' +
    'Verknüpfen;Zusammenfassen;Menü;';
var
  mHost: TForm;
  mDeferred: TAtlasIssueDeferred;
  mEvents: TAtlasIssueViewEvents;
  mLink: TAtlasTrackerLink;
  mLog: TStringList;
  mRebuild: TProc;
begin
  mHost := nil;
  mLog := TStringList.Create;
  try
    mLog.LineBreak := ';';
    mHost := TForm.CreateNew(nil);
    // Ohne Fenster bleibt die Nachricht aus; Run führt aus, was gemerkt ist.
    mDeferred := TAtlasIssueDeferred.Create(mHost, cWM_ATLAS_ISSUE_DEFERRED);
    mEvents := LoggedEvents(mLog);
    mRebuild :=
      procedure
      begin
        mLog.Add('Neuaufbau');
      end;
    mLink := Default(TAtlasTrackerLink);
    mLink.Key := 'ATL-7';
    mDeferred.ShowMenu(
      procedure
      begin
        mLog.Add('Menü');
      end);
    mDeferred.Summarize;
    mDeferred.AddLink;
    mDeferred.CreateSubtask;
    mDeferred.AddTask;
    mDeferred.TaskTest(TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.RunTest,
      TAtlasChecklistItemRef.Create('a', 0), 'TLauf.Grenze'));
    mDeferred.ToggleTask(2);
    mDeferred.OpenLink(mLink);
    mDeferred.OpenUrl('atlas-issue:#42');
    mDeferred.Rebuild;
    mDeferred.Run(mEvents, mRebuild);
    Assert.AreEqual(cDeferredLog, mLog.Text);
    mDeferred.Run(mEvents, mRebuild);
    Assert.AreEqual(cDeferredLog, mLog.Text, 'nur einmal');
  finally
    mEvents := Default(TAtlasIssueViewEvents);
    mRebuild := nil;
    mHost.Free;
    mLog.Free;
  end;
end;

procedure TAtlasIssueFrameTests.SummarizeButtonAndMenu;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
  mCalls: Integer;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mCalls := 0;
    mEvents := mFrame.GetEvents;
    mEvents.Summarize :=
      procedure
      begin
        Inc(mCalls);
      end;
    mFrame.SetEvents(mEvents);
    mFrame.ShowDetails(Sample(1), cNow, '', False);
    Assert.IsFalse(mFrame.Parts.Summarize.Visible, 'ohne KI kein Knopf');
    Assert.IsFalse(mFrame.Parts.SummarizeItem.Visible, 'ohne KI kein Menüeintrag');
    mFrame.Parts.Summarize.Click;
    Assert.AreEqual(0, mCalls, 'ohne KI nichts melden');
    mFrame.SetFlag(TAtlasIssueFlag.CanSummarize, True);
    Assert.IsTrue(mFrame.Parts.SummarizeItem.Visible, 'Menüeintrag immer');
    Assert.IsFalse(mFrame.Parts.Summarize.Visible, 'Knopf erst ab genug Kommentaren');
    mFrame.SetFlag(TAtlasIssueFlag.SummaryButton, True);
    Assert.IsTrue(mFrame.Parts.Summarize.Visible);
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryMenu), mFrame.Parts.SummarizeItem.Caption);
    mFrame.Parts.Summarize.Click;
    mFrame.Parts.SummarizeItem.Click;
    Assert.AreEqual(2, mCalls);
    mFrame.SetEvents(Default(TAtlasIssueViewEvents));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.SummaryCardSectionsAndLinks;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
  mOpened: string;
  mLink: TLabel;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mOpened := '';
    mEvents := mFrame.GetEvents;
    mEvents.OpenUnit :=
      procedure(APath: string)
      begin
        mOpened := APath;
      end;
    mFrame.SetEvents(mEvents);
    mFrame.SetFlag(TAtlasIssueFlag.CanWrite, True);
    mFrame.ShowDetails(Sample(1), cNow, '', False);
    mFrame.ShowSummary(SampleSummary('ATL-999', False));
    Assert.IsNull(LabelOf(mFrame, 'Fix liegt im PR.'), 'anderes Issue: keine Karte');
    mFrame.ShowSummary(SampleSummary('ATL-123', True));
    Assert.IsNotNull(LabelOf(mFrame, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryTitle)), 'Titel');
    Assert.IsNotNull(LabelOf(mFrame, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryStale)), 'veraltet');
    Assert.IsNotNull(LabelOf(mFrame, 'Fix liegt im PR.'), 'Stand');
    Assert.IsNotNull(LabelOf(mFrame, '• Welche Version? (Anna)'), 'Frage mit wem');
    Assert.IsNotNull(LabelOf(mFrame, 'PR prüfen'), 'nächster Schritt');
    mLink := LabelOf(mFrame, 'Atlas.Core.Save');
    Assert.IsNotNull(mLink, 'Unit als Link');
    mLink.OnClick(mLink);
    Assert.AreEqual('C:\Src\Atlas.Core.Save.pas', mOpened, 'Pfad an die IDE-Schicht');
    mLink := LabelOf(mFrame, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryAsComment));
    Assert.IsNotNull(mLink, 'Als Kommentar übernehmen');
    mLink.OnClick(mLink);
    Assert.IsTrue(string(mFrame.Parts.CommentEdit.Text).Contains('Fix liegt im PR.'), 'Entwurf im Kommentarfeld');
    mFrame.SetEvents(Default(TAtlasIssueViewEvents));
  finally
    mHost.Free;
  end;
end;

/// <summary>Stand der Tests zu „- [ ] a“ und „- [x] b“: a mit grünem Test (Abhaken anbieten), eine verwaiste
/// Verknüpfung.</summary>
function SampleTests: TAtlasChecklistTestsShown;
begin
  Result := Default(TAtlasChecklistTestsShown);
  Result.Available := True;
  SetLength(Result.Report.Items, 2);
  Result.Report.Items[0].Item.Text := 'a';
  SetLength(Result.Report.Items[0].Tests, 1);
  Result.Report.Items[0].Tests[0].Name := 'Lauf.Tests.TLauf.Grenze';
  Result.Report.Items[0].Tests[0].State := TAtlasLinkedTestState.Passed;
  Result.Report.Items[0].Action := TAtlasChecklistTestAction.OfferCheck;
  Result.Report.Items[1].Item.Text := 'b';
  SetLength(Result.Report.Orphans, 1);
  Result.Report.Orphans[0].ItemText := 'früher';
  Result.Report.Orphans[0].Number := 2;
  Result.Report.Orphans[0].Tests := TArray<string>.Create('TAlt.Weg');
end;

/// <summary>Stand der Tests AShown in AFrame zeigen.</summary>
/// <remarks>Eigene Routine: Das Interface der Checkliste gehört dem Frame und muss vor ihm losgelassen sein.</remarks>
procedure ShowTests(AFrame: TAtlasIssueFrame; const AShown: TAtlasChecklistTestsShown);
begin
  AFrame.ViewParts.Checklist.ShowTests(AShown);
end;

/// <summary>Checkliste von AFrame mit ihrem Menü.</summary>
function TaskTestsOf(AFrame: TAtlasIssueFrame): TAtlasIssueTaskTests;
begin
  Result := AFrame.ViewParts.Checklist as TAtlasIssueTaskTests;
end;

procedure TAtlasIssueFrameTests.ChecklistTestsShownBelowDescription;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mDetails: TAtlasTrackerDetails;
  mUnlink: TLabel;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mDetails := Sample(0);
    mDetails.Description := '- [ ] a' + #10 + '- [x] b';
    mFrame.ShowDetails(mDetails, cNow, '', False);
    Assert.IsNull(mFrame.Content.Covered, 'ohne Stand der Tests');
    ShowTests(mFrame, SampleTests);
    Assert.IsNotNull(mFrame.Content.Covered);
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsCoveredOne),
      mFrame.Content.Covered.Caption);
    mUnlink := LabelOf(mFrame, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsUnlink));
    Assert.IsNotNull(mUnlink);
    Assert.AreEqual('früher', mUnlink.Hint);
    Assert.AreEqual('früher', TaskTestsOf(mFrame).OrphanOf(mUnlink).Text);
    Assert.AreEqual(Integer(2), TaskTestsOf(mFrame).OrphanOf(mUnlink).Number);
    Assert.AreEqual('', TaskTestsOf(mFrame).OrphanOf(mFrame.Content.Covered).Text, 'keine solche Zeile');
    // Ohne Schreibrecht nichts abhaken; lösen geht, es ändert nur Atlas' eigenen Stand.
    mFrame.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, True);
    Assert.IsFalse(mFrame.Content.Covered.Visible);
    Assert.IsNotNull(LabelOf(mFrame, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsUnlink)));
    mFrame.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, False);
    mDetails.Key := 'ATL-124';
    mFrame.ShowDetails(mDetails, cNow, '', False);
    Assert.IsNull(mFrame.Content.Covered, 'anderes Issue');
    Assert.IsFalse(TaskTestsOf(mFrame).PrepareMenu(0), 'kein Menü mit altem Stand');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.TestsKeepTheAnchoredComment;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mDetails: TAtlasTrackerDetails;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mDetails := Sample(TAtlasIssuePreview.cShownComments + 2);
    mDetails.Description := '- [ ] a' + #10 + '- [x] b';
    mFrame.SetAnchor(mDetails.Comments[1].Created);
    mFrame.ShowDetails(mDetails, cNow, '', False);
    Assert.AreEqual(Integer(1), mFrame.Content.AnchorComment);
    ShowTests(mFrame, SampleTests);
    Assert.IsNotNull(mFrame.Content.Covered, 'neu aufgebaut');
    Assert.AreEqual(Integer(1), mFrame.Content.AnchorComment, 'weiter hervorgehoben');
    mFrame.ShowDetails(mDetails, cNow, '', False);
    Assert.AreEqual(Integer(-1), mFrame.Content.AnchorComment, 'erst neues Laden löst ihn');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.TaskMenuOpensAfterTheClick;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mDetails: TAtlasTrackerDetails;
  mTests: TAtlasIssueTaskTests;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mDetails := Sample(0);
    mDetails.Description := '- [ ] a' + #10 + '- [x] b';
    mFrame.ShowDetails(mDetails, cNow, '', False);
    mTests := TaskTestsOf(mFrame);
    Assert.IsFalse(mTests.Targets.Description.Box.OnTaskMenu(0, Point(1, 1)),
      'ohne Modul Tests bleibt das Menü des Fensters');
    ShowTests(mFrame, SampleTests);
    Assert.IsTrue(mTests.Targets.Description.Box.OnTaskMenu(0, Point(1, 1)));
    Assert.AreEqual(Integer(0), mTests.Menu.Items.Count, 'noch nicht offen');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.LimitedCommentsShowWhoSeesThem;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mDetails: TAtlasTrackerDetails;
  mHead: TAtlasIssueCommentHead;
  mCard: TAtlasIssueCard;
begin
  mDetails := Sample(2);
  mDetails.Comments[1].Visibility.Limited := True;
  mDetails.Comments[1].Visibility.Groups := [TAtlasCommentGroup.Create('3-2', 'Nur Entwicklung')];
  mDetails.Comments[1].Visibility.Users := TArray<string>.Create('Anna Berger');
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mFrame.ShowDetails(mDetails, cNow, '', False);
    mHead := HeadStarting(mFrame, '🔒 Nur Entwicklung, Anna Berger · autor2 · ');
    Assert.IsNotNull(mHead, 'Schloss, Gruppe, Benutzer');
    Assert.IsTrue(mHead.Hint.StartsWith('Nur sichtbar für: Nur Entwicklung, Anna Berger' + sLineBreak), mHead.Hint);
    Assert.AreEqual(Integer(TAtlasColors.Light.Warn), Integer(mHead.Ink));
    mCard := mHead.Parent as TAtlasIssueCard;
    Assert.IsTrue(mCard.HasEdge, 'farbiger Rand');
    Assert.AreEqual(Integer(TAtlasColors.Light.Warn), Integer(mCard.Edge));
    mHead := HeadStarting(mFrame, 'autor1 · ');
    Assert.IsNotNull(mHead, 'für alle ohne Schloss');
    Assert.IsFalse((mHead.Parent as TAtlasIssueCard).HasEdge);
    Assert.IsFalse(mHead.Hint.Contains(sLineBreak), mHead.Hint);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.LimitedCommentWithoutNames;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mDetails: TAtlasTrackerDetails;
  mHead: TAtlasIssueCommentHead;
begin
  mDetails := Sample(1);
  mDetails.Comments[0].Visibility.Limited := True;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mFrame.SetAnchor(mDetails.Comments[0].Created);
    mFrame.ShowDetails(mDetails, cNow, '', False);
    mHead := HeadStarting(mFrame, '🔒 eingeschränkt sichtbar · autor1 · ');
    Assert.IsNotNull(mHead);
    Assert.IsFalse(mHead.Hint.Contains(sLineBreak), mHead.Hint);
    Assert.AreEqual(Integer(TAtlasColors.Light.Accent), Integer(mHead.Ink), 'Anker der Meldung');
    Assert.IsTrue((mHead.Parent as TAtlasIssueCard).HasEdge);
  finally
    mHost.Free;
  end;
end;

/// <summary>ACount Felder in AFrame zeigen, wie es die Steuerung über IAtlasIssueView.Parts tut; Kennungen ab '0', das
/// erste gesperrt.</summary>
/// <remarks>Eigene Routine: Das Interface der Leiste gehört dem Frame und muss vor ihm losgelassen sein.</remarks>
procedure ShowFields(AFrame: TAtlasIssueFrame; ACount: Integer);
var
  mRows: TArray<TAtlasIssueFieldRow>;
  mIndex: Integer;
begin
  SetLength(mRows, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    mRows[mIndex] := Default(TAtlasIssueFieldRow);
    mRows[mIndex].Id := IntToStr(mIndex);
    mRows[mIndex].Caption := 'Feld ' + IntToStr(mIndex);
    mRows[mIndex].Text := 'Wert';
    mRows[mIndex].Locked := mIndex = 0;
  end;
  AFrame.ViewParts.Fields.ShowRows(mRows);
end;

/// <summary>Frame in voller Größe von AHost (AWidth breit) mit einem Issue und drei Feldern.</summary>
function FrameWithFields(AHost: TForm; AWidth: Integer): TAtlasIssueFrame;
begin
  AHost.Width := AWidth;
  AHost.Height := 600;
  Result := NewFrame(AHost, TAtlasIssueViewRules.Create);
  Result.Parent := AHost;
  Result.Align := alClient;
  // Gezeigt: Ohne Fenster legt die VCL nichts ab und meldet keine neue Größe.
  AHost.Show;
  Result.SetFlag(TAtlasIssueFlag.Fields, True);
  Result.ShowDetails(Sample(1), cNow, '', False);
  ShowFields(Result, 3);
end;

/// <summary>Die Leiste von AFrame steht im Inhalt, unter dem Kopf und über der Beschreibung.</summary>
procedure AssertFieldsUnderHead(AFrame: TAtlasIssueFrame; const AMessage: string);
var
  mPlace: TAtlasIssueFieldsPlace;
begin
  mPlace := AFrame.Parts.Fields;
  Assert.IsTrue(mPlace.Shown, AMessage);
  Assert.IsFalse(mPlace.Beside, AMessage);
  Assert.IsFalse(mPlace.Side.Visible, AMessage);
  Assert.AreSame(AFrame.Content.Head.Parent, mPlace.Bar.Parent, AMessage);
  AssertApart(AFrame.Content.Head, mPlace.Bar, AMessage + ': unter dem Kopf');
  AssertApart(mPlace.Bar, AFrame.Content.Docs[0], AMessage + ': über der Beschreibung');
end;

procedure TAtlasIssueFrameTests.FieldsBesideWideContent;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mPlace: TAtlasIssueFieldsPlace;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := FrameWithFields(mHost, cWideWindow);
    mPlace := mFrame.Parts.Fields;
    Assert.IsTrue(mPlace.Shown);
    Assert.IsTrue(mPlace.Beside);
    Assert.IsTrue(mPlace.Side.Visible);
    Assert.AreSame(mPlace.Side, mPlace.Bar.Parent);
    Assert.AreSame(mFrame.Parts.DetailsSheet, mPlace.Side.Parent, 'nur im Reiter „Details“');
    Assert.AreEqual(Integer(3), Integer(Length(mPlace.Bar.Cells)));
    Assert.AreEqual(mFrame.Parts.Scroll.Left + mFrame.Parts.Scroll.Width, mPlace.Side.Left,
      'der Inhalt bekommt den Rest');
    Assert.IsTrue(Length(mFrame.Content.Badges.Texts) > 0, 'Abzeichen bleiben');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.FieldsUnderHeadWhenNarrow;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := FrameWithFields(mHost, cNarrowWindow);
    AssertFieldsUnderHead(mFrame, 'schmal');
    Assert.AreEqual(mFrame.Parts.DetailsSheet.Width, mFrame.Parts.Scroll.Width, 'rechts kein Rand');
    mHost.Width := cWideWindow;
    Assert.IsTrue(mFrame.Parts.Fields.Beside, 'breiter gezogen');
    mHost.Width := cNarrowWindow;
    AssertFieldsUnderHead(mFrame, 'wieder schmal');
    // Neuaufbau ohne neues Issue, etwa nach dem Abhaken.
    mFrame.ReplaceText('', 'Neuer Text');
    AssertFieldsUnderHead(mFrame, 'nach dem Neuaufbau');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.FieldsOnlyWithSwitchAndIssue;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mPlace: TAtlasIssueFieldsPlace;
begin
  mHost := TForm.CreateNew(nil);
  try
    mHost.Width := cWideWindow;
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mFrame.Align := alClient;
    mHost.Show;
    mPlace := mFrame.Parts.Fields;
    ShowFields(mFrame, 3);
    Assert.IsFalse(mPlace.Shown, 'vor dem ersten Issue');
    mFrame.ShowDetails(Sample(1), cNow, '', False);
    Assert.IsFalse(mPlace.Shown, 'Vorgabe aus: Die Steuerung schaltet ein');
    Assert.AreEqual(mFrame.Parts.DetailsSheet.Width, mFrame.Parts.Scroll.Width);
    mFrame.SetFlag(TAtlasIssueFlag.Fields, True);
    Assert.IsTrue(mPlace.Shown, 'sofort, ohne neues Laden');
    mFrame.SetFlag(TAtlasIssueFlag.Fields, False);
    Assert.IsFalse(mPlace.Shown);
    Assert.IsFalse(mPlace.Side.Visible);
    Assert.AreEqual(mFrame.Parts.DetailsSheet.Width, mFrame.Parts.Scroll.Width);
    mFrame.SetFlag(TAtlasIssueFlag.Fields, True);
    mFrame.ShowEmpty;
    Assert.IsFalse(mPlace.Shown, 'ohne Issue');
    mFrame.ShowDetails(Sample(1), cNow, '', False);
    Assert.IsTrue(mPlace.Shown);
  finally
    mHost.Free;
  end;
end;

/// <summary>Angeklickte Felder von AFrame an ALog melden bzw. mit nil nichts mehr.</summary>
/// <remarks>Eigene Routine wie ShowFields.</remarks>
procedure LogOpenedFields(AFrame: TAtlasIssueFrame; ALog: TStrings);
var
  mEvents: TAtlasIssueFieldsEvents;
begin
  mEvents := Default(TAtlasIssueFieldsEvents);
  if ALog <> nil then
  begin
    mEvents.Open :=
      procedure(AFieldId: string)
      begin
        ALog.Add(AFieldId);
      end;
  end;
  AFrame.ViewParts.Fields.Events := mEvents;
end;

procedure TAtlasIssueFrameTests.LockedFieldsReportNoClick;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mLog: TStringList;
begin
  mLog := TStringList.Create;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := FrameWithFields(mHost, cWideWindow);
    LogOpenedFields(mFrame, mLog);
    TControlAccess(mFrame.Parts.Fields.Bar.Cells[0]).Click;
    Assert.AreEqual(Integer(0), Integer(mLog.Count), 'nur lesen');
    TControlAccess(mFrame.Parts.Fields.Bar.Cells[1]).Click;
    Assert.AreEqual('1', mLog.CommaText);
    LogOpenedFields(mFrame, nil);
  finally
    mHost.Free;
    mLog.Free;
  end;
end;

procedure TAtlasIssueFrameTests.FieldsStayUnderHeadOfNextIssue;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mDetails: TAtlasTrackerDetails;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := FrameWithFields(mHost, cNarrowWindow);
    mDetails := Sample(2);
    mDetails.Key := 'ATL-124';
    mFrame.ShowDetails(mDetails, cNow, '', False);
    Assert.AreEqual('ATL-124', mFrame.Content.KeyLabel.Caption);
    Assert.AreEqual(Integer(3), Integer(Length(mFrame.Parts.Fields.Bar.Cells)), 'Felder wechselt die Steuerung');
    AssertFieldsUnderHead(mFrame, 'anderes Issue');
    ShowFields(mFrame, 5);
    AssertFieldsUnderHead(mFrame, 'dessen Felder');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.FieldsFollowTheme;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mColors: TAtlasColors;
  mPlace: TAtlasIssueFieldsPlace;
begin
  mColors := TAtlasColors.Dark;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := FrameWithFields(mHost, cWideWindow);
    mPlace := mFrame.Parts.Fields;
    mFrame.ApplyColors(mColors);
    Assert.AreEqual(Integer(mColors.Gutter), Integer(mPlace.Side.Color));
    Assert.AreEqual(Integer(mColors.Gutter), Integer(TControlAccess(mPlace.Bar).Color));
    mHost.Width := cNarrowWindow;
    Assert.AreEqual(Integer(mColors.Surface), Integer(TControlAccess(mPlace.Bar).Color), 'im Inhalt');
    mColors := TAtlasColors.Light;
    mFrame.ApplyColors(mColors);
    Assert.AreEqual(Integer(mColors.Surface), Integer(TControlAccess(mPlace.Bar).Color));
    AssertFieldsUnderHead(mFrame, 'nach dem Themenwechsel');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.FieldsKeepTheAnchoredComment;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mDetails: TAtlasTrackerDetails;
  mPosition: Integer;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := FrameWithFields(mHost, cNarrowWindow);
    // Niedrig: Der Kommentar lässt sich ganz nach oben blättern.
    mHost.Height := 300;
    mDetails := Sample(TAtlasIssuePreview.cShownComments + 2);
    mFrame.SetAnchor(mDetails.Comments[1].Created);
    mFrame.ShowDetails(mDetails, cNow, '', False);
    mPosition := mFrame.Parts.Scroll.VertScrollBar.Position;
    Assert.IsTrue(mPosition > 0, 'am Kommentar geöffnet');
    ShowFields(mFrame, 9);
    Assert.IsTrue(mFrame.Parts.Scroll.VertScrollBar.Position > mPosition, 'mehr Felder: mitgeblättert');
    mFrame.Parts.Scroll.VertScrollBar.Position := 0;
    ShowFields(mFrame, 3);
    Assert.AreEqual(0, mFrame.Parts.Scroll.VertScrollBar.Position, 'der Benutzer hat geblättert');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasIssueFrameTests.ReportsHiddenAndShown;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
  mLast: string;
begin
  mLast := '';
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mHost.Show;
    mFrame.HandleNeeded;
    mEvents := mFrame.GetEvents;
    mEvents.Hidden :=
      procedure
      begin
        mLast := 'versteckt';
      end;
    mEvents.Shown :=
      procedure
      begin
        mLast := 'gezeigt';
      end;
    mFrame.SetEvents(mEvents);
    // Unter Windows meldet die VCL den Wechsel selbst; die zweite Meldung ändert daran nichts.
    mFrame.Visible := False;
    mFrame.Perform(CM_SHOWINGCHANGED, 0, 0);
    Assert.AreEqual('versteckt', mLast);
    mFrame.Visible := True;
    mFrame.Perform(CM_SHOWINGCHANGED, 0, 0);
    Assert.AreEqual('gezeigt', mLast);
  finally
    mHost.Free;
  end;
end;

{ TAtlasIssueFrameLockTests }

function TAtlasIssueFrameLockTests.TakeLog: string;
begin
  Result := FLog;
  FLog := '';
end;

function TAtlasIssueFrameLockTests.Logged(const AText: string): TProc;
begin
  Result :=
    procedure
    begin
      FLog := FLog + AText + ';';
    end;
end;

procedure TAtlasIssueFrameLockTests.AfterClick;
begin
  FFrame.Perform(cWM_ATLAS_ISSUE_DEFERRED, 0, 0);
end;

function TAtlasIssueFrameLockTests.Dialog(const AText: string): TProc;
const
  /// <summary>Mehr Meldungen kommen nur, wenn ein Wunsch nicht vergessen wurde; begrenzt den Selbstaufruf.</summary>
  cTooLong = 40;
begin
  Result :=
    procedure
    begin
      FLog := FLog + AText + ';';
      if Length(FLog) < cTooLong then
      begin
        AfterClick;
      end;
    end;
end;

procedure TAtlasIssueFrameLockTests.AssertLocked(AButton: TButton; const AReason: string);
var
  mCaption: string;
begin
  mCaption := AButton.Caption;
  Assert.IsFalse(AButton.Enabled, mCaption + ': grau');
  Assert.IsTrue(mCaption.StartsWith('🔒 '), mCaption + ': Schloss');
  Assert.AreEqual(AReason, AButton.Hint, mCaption + ': Tooltip');
end;

procedure TAtlasIssueFrameLockTests.Setup;
var
  mEvents: TAtlasIssueViewEvents;
  mDetails: TAtlasTrackerDetails;
  mFlag: TAtlasIssueFlag;
  mFlags: TAtlasIssueFlags;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FLog := '';
  FHost := TForm.CreateNew(nil);
  FFrame := NewFrame(FHost, TAtlasIssueViewRules.Create);
  FFrame.Parent := FHost;
  mEvents := Default(TAtlasIssueViewEvents);
  mEvents.Start := Logged('Beginnen');
  mEvents.Finish := Logged('Beenden');
  mEvents.Review := Logged('Prüfen');
  mEvents.Attach := Logged('Anhängen');
  mEvents.Star := Logged('Stern');
  mEvents.CreateSubtask := Logged('Unteraufgabe');
  mEvents.AddLink := Logged('Verknüpfen');
  mEvents.AddTask := Logged('Punkt');
  mEvents.Comment :=
    procedure(AText: string)
    begin
      FLog := FLog + 'Kommentar ' + AText + ';';
    end;
  mEvents.ToggleTask :=
    procedure(AIndex: Integer)
    begin
      FLog := FLog + 'Kästchen ' + IntToStr(AIndex) + ';';
    end;
  mEvents.TaskTest :=
    procedure(ARequest: TAtlasChecklistTestRequest)
    begin
      FLog := FLog + 'Abhaken;';
    end;
  FFrame.SetEvents(mEvents);
  mFlags := [TAtlasIssueFlag.CanStart, TAtlasIssueFlag.CanWrite, TAtlasIssueFlag.CanEnd, TAtlasIssueFlag.CanReview,
    TAtlasIssueFlag.CanAttach, TAtlasIssueFlag.LinksAsTree, TAtlasIssueFlag.CanWriteLinks];
  for mFlag in mFlags do
  begin
    FFrame.SetFlag(mFlag, True);
  end;
  mDetails := TreeSample;
  mDetails.Description := '- [ ] a' + #10 + '- [x] b';
  FFrame.ShowDetails(mDetails, cNow, '', False);
end;

procedure TAtlasIssueFrameLockTests.TearDown;
begin
  ReleaseFrame(FHost, FFrame);
  FLog := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueFrameLockTests.ToolbarFollowsTheLocks;
var
  mLocks: TAtlasIssueLocks;
  mParts: TAtlasIssueFrameParts;
  mWidth: Integer;
begin
  mParts := FFrame.Parts;
  mWidth := mParts.Attach.Width;
  mLocks := TAtlasIssueLocks.None;
  mLocks.Start := 'Start';
  mLocks.Review := 'Prüfen';
  mLocks.Attach := 'Anhang';
  FFrame.SetLocks(mLocks);
  AssertLocked(mParts.Start, 'Start');
  AssertLocked(mParts.Review, 'Prüfen');
  AssertLocked(mParts.Attach, 'Anhang');
  Assert.IsTrue(mParts.Attach.Width > mWidth, 'Platz für das Schloss');
  Assert.IsTrue(mParts.Start.Visible and mParts.Review.Visible and mParts.Attach.Visible, 'grau statt weg');
  Assert.IsFalse(mParts.AttachItem.Enabled, 'Menüeintrag');
  Assert.AreEqual('🔒 ' + TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewAttachMenu) + ' – Anhang',
    string(mParts.AttachItem.Caption));
  Assert.IsTrue(mParts.Finish.Enabled, 'Beenden braucht kein Recht');
  // Auch auf anderem Weg als über den grauen Knopf (Tastatur, Leiste anpassen).
  mParts.Start.OnClick(mParts.Start);
  mParts.Review.OnClick(mParts.Review);
  mParts.Attach.OnClick(mParts.Attach);
  mParts.AttachItem.OnClick(mParts.AttachItem);
  Assert.AreEqual('', TakeLog, 'gesperrt');
  mParts.Finish.Click;
  Assert.AreEqual('Beenden;', TakeLog);
  FFrame.SetLocks(TAtlasIssueLocks.None);
  Assert.IsTrue(mParts.Start.Enabled and mParts.Review.Enabled and mParts.Attach.Enabled, 'wieder frei');
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewStart), string(mParts.Start.Caption));
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewAttachHint), mParts.Attach.Hint);
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewAttachMenu),
    string(mParts.AttachItem.Caption));
  Assert.IsTrue(mParts.AttachItem.Enabled);
  Assert.AreEqual(mWidth, mParts.Attach.Width, 'Breite wie vorher');
  mParts.Start.Click;
  mParts.Review.Click;
  mParts.Attach.Click;
  mParts.AttachItem.OnClick(mParts.AttachItem);
  Assert.AreEqual('Beginnen;Prüfen;Anhängen;Anhängen;', TakeLog);
end;

procedure TAtlasIssueFrameLockTests.ToolbarStaysLockedWhileLoading;
var
  mLocks: TAtlasIssueLocks;
begin
  mLocks := TAtlasIssueLocks.None;
  mLocks.Start := cReason;
  FFrame.SetLocks(mLocks);
  FFrame.SetFlag(TAtlasIssueFlag.Loading, True);
  FFrame.SetFlag(TAtlasIssueFlag.CanStart, True);
  AssertLocked(FFrame.Parts.Start, cReason);
  FFrame.ShowDetails(TreeSample, cNow, '', False);
  AssertLocked(FFrame.Parts.Start, cReason);
  FFrame.ShowEmpty;
  Assert.IsFalse(FFrame.Parts.Start.Enabled);
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewStart),
    string(FFrame.Parts.Start.Caption), 'ohne Issue kein Grund');
end;

procedure TAtlasIssueFrameLockTests.StarShowsTheState;
var
  mStar: TAtlasTrackerStarState;
  mButton: TButton;
begin
  mButton := FFrame.Parts.Star;
  Assert.IsFalse(mButton.Visible, 'Tracker ohne Sterne');
  mButton.OnClick(mButton);
  Assert.AreEqual('', TakeLog, 'ohne Sterne auch kein Klick');
  mStar := Default(TAtlasTrackerStarState);
  mStar.Available := True;
  FFrame.SetStar(mStar);
  Assert.IsTrue(mButton.Visible and mButton.Enabled);
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewStar), string(mButton.Caption));
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewStarHint), mButton.Hint);
  mButton.Click;
  Assert.AreEqual('Stern;', TakeLog);
  mStar.Busy := True;
  FFrame.SetStar(mStar);
  Assert.IsFalse(mButton.Enabled, 'schaltet um');
  mButton.OnClick(mButton);
  Assert.AreEqual('', TakeLog, 'nicht zweimal zugleich');
  mStar.Busy := False;
  mStar.Starred := True;
  FFrame.SetStar(mStar);
  Assert.IsTrue(mButton.Enabled);
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewStarred), string(mButton.Caption));
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewStarredHint), mButton.Hint);
  Assert.IsTrue(FFrame.GetState.Star.Starred);
  FFrame.ShowEmpty;
  Assert.IsFalse(mButton.Visible, 'ohne Issue');
end;

procedure TAtlasIssueFrameLockTests.StarFollowsTheLock;
var
  mStar: TAtlasTrackerStarState;
  mButton: TButton;
begin
  mButton := FFrame.Parts.Star;
  mStar := Default(TAtlasTrackerStarState);
  mStar.Available := True;
  mStar.Lock := cReason;
  FFrame.SetStar(mStar);
  AssertLocked(mButton, cReason);
  Assert.IsTrue(mButton.Visible, 'grau statt weg');
  mButton.OnClick(mButton);
  Assert.AreEqual('', TakeLog, 'gesperrt');
  mStar.Starred := True;
  FFrame.SetStar(mStar);
  AssertLocked(mButton, cReason);
  Assert.AreEqual('🔒 ' + TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewStarred), string(mButton.Caption));
  mStar.Lock := '';
  FFrame.SetStar(mStar);
  Assert.IsTrue(mButton.Enabled);
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewStarred), string(mButton.Caption));
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewStarredHint), mButton.Hint);
end;

procedure TAtlasIssueFrameLockTests.CommentIsLockedAndKeepsTheDraft;
var
  mLocks: TAtlasIssueLocks;
  mParts: TAtlasIssueFrameParts;
  mHint: string;
begin
  mParts := FFrame.Parts;
  mHint := mParts.CommentHint.Caption;
  mParts.CommentEdit.Text := 'Entwurf';
  mLocks := TAtlasIssueLocks.None;
  mLocks.Comment := cReason;
  FFrame.SetLocks(mLocks);
  Assert.IsTrue(mParts.CommentPanel.Visible, 'grau statt weg');
  Assert.IsTrue(mParts.CommentEdit.ReadOnly);
  Assert.IsTrue(mParts.CommentEdit.Enabled, 'Entwurf lässt sich markieren und kopieren');
  Assert.AreEqual(cReason, mParts.CommentEdit.Hint);
  Assert.AreEqual('Entwurf', string(mParts.CommentEdit.Text));
  Assert.AreEqual('🔒 ' + cReason, string(mParts.CommentHint.Caption), 'Grund statt „Kommentar schreiben“');
  AssertLocked(mParts.CommentSend, cReason);
  mParts.CommentSend.OnClick(mParts.CommentSend);
  mParts.Comment.Events.Send(mParts.Comment);
  Assert.AreEqual('', TakeLog, 'weder Knopf noch Strg+Enter');
  // Ende eines laufenden Sendens gibt das Feld nicht frei.
  FFrame.SetFlag(TAtlasIssueFlag.CommentSending, True);
  FFrame.SetFlag(TAtlasIssueFlag.CommentSending, False);
  Assert.IsTrue(mParts.CommentEdit.ReadOnly);
  AssertLocked(mParts.CommentSend, cReason);
  // Und die Freigabe nicht ein laufendes Senden.
  FFrame.SetFlag(TAtlasIssueFlag.CommentSending, True);
  FFrame.SetLocks(TAtlasIssueLocks.None);
  Assert.IsTrue(mParts.CommentEdit.ReadOnly, 'sendet noch');
  Assert.IsFalse(mParts.CommentSend.Enabled, 'sendet noch');
  FFrame.SetFlag(TAtlasIssueFlag.CommentSending, False);
  Assert.IsFalse(mParts.CommentEdit.ReadOnly, 'wieder frei');
  Assert.AreEqual(mHint, string(mParts.CommentHint.Caption));
  Assert.AreEqual(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentEditorHint), mParts.CommentEdit.Hint);
  Assert.AreEqual('Entwurf', string(mParts.CommentEdit.Text));
  mParts.CommentSend.Click;
  mParts.Comment.Events.Send(mParts.Comment);
  Assert.AreEqual('Kommentar Entwurf;Kommentar Entwurf;', TakeLog);
end;

procedure TAtlasIssueFrameLockTests.TellsCommentText;
begin
  FFrame.Parts.CommentEdit.Text := '';
  Assert.IsFalse(FFrame.HasCommentText);
  FFrame.Parts.CommentEdit.Text := '  ';
  Assert.IsFalse(FFrame.HasCommentText, 'Leerraum');
  FFrame.Parts.CommentEdit.Text := 'Entwurf';
  Assert.IsTrue(FFrame.HasCommentText);
end;

procedure TAtlasIssueFrameLockTests.LockedCommentIgnoresKeysAndSnippets;
var
  mLocks: TAtlasIssueLocks;
  mEditor: TAtlasCommentEditor;
  mKey: Word;
begin
  mEditor := FFrame.Parts.Comment;
  mEditor.Memo.Text := 'Entwurf';
  mLocks := TAtlasIssueLocks.None;
  mLocks.Comment := cReason;
  FFrame.SetLocks(mLocks);
  Assert.IsFalse(mEditor.Parts.SnippetButton.Enabled);
  mKey := Ord('B');
  mEditor.Memo.OnKeyDown(mEditor.Memo, mKey, [ssCtrl]);
  Assert.AreEqual('Entwurf', string(mEditor.Memo.Text), 'Strg+B');
  mEditor.Previewing := True;
  Assert.IsTrue(mEditor.Parts.PreviewButton.Enabled, 'die Vorschau ändert nichts');
  mEditor.Previewing := False;
  Assert.IsFalse(mEditor.Parts.SnippetButton.Enabled, 'auch nach der Vorschau');
  mEditor.Previewing := True;
  FFrame.SetLocks(TAtlasIssueLocks.None);
  Assert.IsFalse(mEditor.Parts.SnippetButton.Enabled, 'in der Vorschau');
  mEditor.Previewing := False;
  Assert.IsTrue(mEditor.Parts.SnippetButton.Enabled);
  mKey := Ord('B');
  mEditor.Memo.OnKeyDown(mEditor.Memo, mKey, [ssCtrl]);
  Assert.AreNotEqual('Entwurf', string(mEditor.Memo.Text), 'wieder frei');
end;

procedure TAtlasIssueFrameLockTests.SummaryAsCommentFollowsTheLock;
var
  mLocks: TAtlasIssueLocks;
  mLink: TLabel;
  mCaption: string;
  mColor: TColor;
begin
  FFrame.ShowSummary(SampleSummary('ATL-123', False));
  mCaption := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryAsComment);
  mLink := LabelOf(FFrame, mCaption);
  Assert.IsNotNull(mLink);
  mColor := mLink.Font.Color;
  mLocks := TAtlasIssueLocks.None;
  mLocks.Comment := cReason;
  FFrame.SetLocks(mLocks);
  Assert.AreEqual('🔒 ' + mCaption, string(mLink.Caption));
  Assert.AreEqual(cReason, mLink.Hint);
  Assert.IsTrue(mLink.ShowHint);
  Assert.AreEqual(Integer(crDefault), Integer(mLink.Cursor), 'keine Hand über einem gesperrten Verweis');
  Assert.AreNotEqual(Integer(mColor), Integer(mLink.Font.Color), 'gedämpft');
  mLink.OnClick(mLink);
  Assert.AreEqual('', string(FFrame.Parts.CommentEdit.Text));
  FFrame.SetLocks(TAtlasIssueLocks.None);
  Assert.AreEqual(mCaption, string(mLink.Caption));
  Assert.AreEqual('', mLink.Hint);
  Assert.AreEqual(Integer(crHandPoint), Integer(mLink.Cursor));
  Assert.AreEqual(Integer(mColor), Integer(mLink.Font.Color), 'wieder ein Verweis');
  mLink.OnClick(mLink);
  Assert.AreNotEqual('', string(FFrame.Parts.CommentEdit.Text));
end;

procedure TAtlasIssueFrameLockTests.LinkButtonsLockInPlace;
var
  mLocks: TAtlasIssueLocks;
  mSubtask, mLink: TButton;
  mWidth, mPosition: Integer;
begin
  mSubtask := FFrame.Content.CreateSubtask;
  mLink := FFrame.Content.AddLink;
  mWidth := mSubtask.Width;
  FFrame.Parts.Scroll.VertScrollBar.Position := 40;
  mPosition := FFrame.Parts.Scroll.VertScrollBar.Position;
  mLocks := TAtlasIssueLocks.None;
  mLocks.Subtask := 'Anlegen';
  FFrame.SetLocks(mLocks);
  Assert.AreSame(mSubtask, FFrame.Content.CreateSubtask, 'derselbe Knopf: Sein Klick kann noch laufen');
  AssertLocked(mSubtask, 'Anlegen');
  Assert.IsTrue(mLink.Enabled, 'eigenes Recht');
  mLocks.Links := 'Verknüpfen';
  FFrame.SetLocks(mLocks);
  AssertLocked(mLink, 'Verknüpfen');
  Assert.IsTrue(mSubtask.Width > mWidth, 'Platz für das Schloss');
  Assert.AreEqual(mPosition, FFrame.Parts.Scroll.VertScrollBar.Position, 'Bildlauf bleibt');
  mSubtask.OnClick(mSubtask);
  mLink.OnClick(mLink);
  AfterClick;
  Assert.AreEqual('', TakeLog, 'gesperrt');
  // Neu gebaut gleich gesperrt.
  FFrame.ShowDetails(FFrame.GetState.Details, cNow, '', False);
  AssertLocked(FFrame.Content.CreateSubtask, 'Anlegen');
  AssertLocked(FFrame.Content.AddLink, 'Verknüpfen');
  FFrame.SetLocks(TAtlasIssueLocks.None);
  Assert.IsTrue(FFrame.Content.CreateSubtask.Enabled and FFrame.Content.AddLink.Enabled, 'wieder frei');
  Assert.AreEqual(mWidth, FFrame.Content.CreateSubtask.Width, 'Breite wie vorher');
  FFrame.Content.CreateSubtask.Click;
  FFrame.Content.AddLink.Click;
  AfterClick;
  Assert.AreEqual('Unteraufgabe;Verknüpfen;', TakeLog);
end;

procedure TAtlasIssueFrameLockTests.DialogsOpenAfterTheClickAndOnce;
var
  mEvents: TAtlasIssueViewEvents;
begin
  mEvents := FFrame.GetEvents;
  mEvents.CreateSubtask := Dialog('Unteraufgabe');
  mEvents.AddLink := Dialog('Verknüpfen');
  mEvents.AddTask := Dialog('Punkt');
  FFrame.SetEvents(mEvents);
  FFrame.Content.AddTask.OnClick(FFrame.Content.AddTask);
  AfterClick;
  Assert.AreEqual('Punkt;', TakeLog, 'Punkt nur einmal');
  FFrame.Content.CreateSubtask.Click;
  Assert.AreEqual('', TakeLog, 'nicht im Klick');
  AfterClick;
  Assert.AreEqual('Unteraufgabe;', TakeLog, 'Unteraufgabe nur einmal');
  FFrame.Content.AddLink.Click;
  Assert.AreEqual('', TakeLog, 'nicht im Klick');
  AfterClick;
  Assert.AreEqual('Verknüpfen;', TakeLog, 'Verknüpfen nur einmal');
  AfterClick;
  Assert.AreEqual('', TakeLog, 'erledigt');
end;

procedure TAtlasIssueFrameLockTests.ChecklistLocksInPlace;
var
  mLocks: TAtlasIssueLocks;
  mContent: TAtlasIssueFrameContent;
  mAdd: string;
begin
  ShowTests(FFrame, SampleTests);
  mContent := FFrame.Content;
  mAdd := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueChecklistAdd);
  mLocks := TAtlasIssueLocks.None;
  mLocks.Edit := cReason;
  FFrame.SetLocks(mLocks);
  Assert.AreSame(mContent.TaskBox, FFrame.Content.TaskBox, 'kein Neubau');
  Assert.IsTrue(mContent.TaskBox.TasksLocked);
  Assert.AreEqual(cReason, mContent.TaskBox.Hints.Task);
  Assert.AreEqual('🔒 ' + mAdd, string(mContent.AddTask.Caption));
  Assert.AreEqual(cReason, mContent.AddTask.Hint);
  Assert.AreEqual(cReason, mContent.Covered.Hint);
  mContent.TaskBox.OnLink('atlas-task:0');
  mContent.AddTask.OnClick(mContent.AddTask);
  mContent.Covered.OnClick(mContent.Covered);
  AfterClick;
  Assert.AreEqual('', TakeLog, 'gesperrt');
  FFrame.SetLocks(TAtlasIssueLocks.None);
  Assert.IsFalse(mContent.TaskBox.TasksLocked, 'wieder schreibbar');
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueChecklistToggleHint), mContent.TaskBox.Hints.Task);
  Assert.AreEqual(mAdd, string(mContent.AddTask.Caption));
  Assert.AreEqual('', mContent.AddTask.Hint);
  mContent.TaskBox.OnLink('atlas-task:0');
  mContent.AddTask.OnClick(mContent.AddTask);
  mContent.Covered.OnClick(mContent.Covered);
  AfterClick;
  Assert.AreEqual('Kästchen 0;Punkt;Abhaken;', TakeLog);
end;

procedure TAtlasIssueFrameLockTests.ChecklistKeepsTheDeniedWrite;
var
  mLocks: TAtlasIssueLocks;
  mContent: TAtlasIssueFrameContent;
begin
  FFrame.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, True);
  mContent := FFrame.Content;
  mLocks := TAtlasIssueLocks.None;
  mLocks.Edit := cReason;
  Assert.IsFalse(mContent.AddTask.Visible, 'abgelehnt: nichts hinzufügen');
  FFrame.SetLocks(mLocks);
  Assert.AreEqual(cReason, mContent.TaskBox.Hints.Task, 'der genauere Grund');
  FFrame.SetLocks(TAtlasIssueLocks.None);
  Assert.IsTrue(mContent.TaskBox.TasksLocked, 'der Tracker hat abgelehnt');
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueChecklistReadOnly), mContent.TaskBox.Hints.Task);
  // Das Recht übernimmt die Ablehnung: Der Schalter fällt ohne Neubau, mit dem Recht ist die Liste frei.
  FFrame.SetLocks(mLocks);
  FFrame.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, False);
  Assert.AreSame(mContent.TaskBox, FFrame.Content.TaskBox, 'kein Neubau');
  Assert.IsTrue(mContent.TaskBox.TasksLocked);
  FFrame.SetLocks(TAtlasIssueLocks.None);
  Assert.IsFalse(mContent.TaskBox.TasksLocked, 'wieder schreibbar');
  Assert.IsTrue(mContent.AddTask.Visible);
end;

/// <summary>Schwarzes Bild als BMP (24 Bit, unkomprimiert).</summary>
function ImageBytes: TBytes;
const
  cHeader = 54;
  cInfoSize = 40;
  cBytesPerPixel = 3;
begin
  // Zeilen sind auf 4 Byte ausgerichtet; cImageWidth * 3 ist es schon.
  Result := nil;
  SetLength(Result, cHeader + cImageWidth * cImageHeight * cBytesPerPixel);
  Result[0] := Ord('B');
  Result[1] := Ord('M');
  Result[2] := Byte(Length(Result));
  Result[3] := Byte(Length(Result) shr 8);
  Result[10] := cHeader;
  Result[14] := cInfoSize;
  Result[18] := cImageWidth;
  Result[22] := cImageHeight;
  Result[26] := 1;
  Result[28] := cBytesPerPixel * 8;
end;

{ TAtlasIssueFrameImageTests }

procedure TAtlasIssueFrameImageTests.Setup;
var
  mEvents: TAtlasIssueViewEvents;
begin
  FRequested := '';
  FHost := TForm.CreateNew(nil);
  FHost.Width := 700;
  FHost.Height := 600;
  FFrame := NewFrame(FHost, TAtlasIssueViewRules.Create);
  FFrame.Parent := FHost;
  mEvents := FFrame.GetEvents;
  mEvents.Images :=
    procedure(AUrls: TArray<string>)
    begin
      FRequested := FRequested + string.Join(',', AUrls) + ';';
    end;
  FFrame.SetEvents(mEvents);
  FFrame.ShowDetails(Sample(1), cNow, '', False);
end;

procedure TAtlasIssueFrameImageTests.TearDown;
begin
  FreeAndNil(FHost);
  FFrame := nil;
  FRequested := '';
end;

function TAtlasIssueFrameImageTests.Image(AIndex: Integer): TAtlasIssueImageBox;
begin
  Assert.IsTrue(AIndex < FFrame.Content.Images.Count, 'Bild ' + IntToStr(AIndex));
  Result := FFrame.Content.Images[AIndex];
end;

procedure TAtlasIssueFrameImageTests.AssertLoaded(AIndex: Integer; const AWhat: string);
begin
  Assert.IsNotNull(Image(AIndex).Graphic, AWhat + ': Grafik');
  Assert.AreEqual(cImageWidth, Image(AIndex).Graphic.Width, AWhat + ': Breite');
  Assert.AreEqual(cImageHeight, Image(AIndex).Height, AWhat + ': Platz im Bildlauf');
end;

procedure TAtlasIssueFrameImageTests.LoadedImageSurvives;
begin
  Assert.AreEqual(cImageUrl + ';', FRequested);
  Assert.IsTrue(FFrame.SetImage(cImageUrl, ImageBytes));
  AssertLoaded(0, 'geladen');
  FFrame.ReplaceText('', FFrame.GetState.Details.Description);
  AssertLoaded(0, 'neu aufgebaut');
  Assert.AreEqual(cImageUrl + ';', FRequested, 'nicht noch einmal laden');
  FFrame.ReplaceText('', '![a](skizze.png)' + #10#10 + 'Text' + #10#10 + '![b](skizze.png)');
  Assert.AreEqual(2, Integer(FFrame.Content.Images.Count));
  AssertLoaded(0, 'erstes von zweien');
  AssertLoaded(1, 'zweites von zweien');
  Assert.IsFalse(Image(0).Graphic = Image(1).Graphic, 'jede Fläche gibt ihre Grafik selbst frei');
  FFrame.ReplaceText('', '![b](skizze.png)');
  AssertLoaded(0, 'wieder eines');
  FFrame.ReplaceText('', 'ohne Bild');
  Assert.AreEqual(0, Integer(FFrame.Content.Images.Count));
  Assert.AreEqual(cImageUrl + ';', FRequested);
end;

procedure TAtlasIssueFrameImageTests.OnlyNewImagesAreRequested;
begin
  FFrame.ReplaceText('', FFrame.GetState.Details.Description);
  Assert.AreEqual(cImageUrl + ';', FRequested, 'lädt noch: nicht neu anfordern');
  Assert.IsTrue(FFrame.SetImage(cImageUrl, ImageBytes));
  FRequested := '';
  FFrame.ReplaceText('', '![a](skizze.png)' + #10#10 + '![b](' + cNewImageUrl + ')');
  Assert.AreEqual(cNewImageUrl + ';', FRequested, 'nur das neue');
  AssertLoaded(0, 'das geladene');
  Assert.IsNull(Image(1).Graphic, 'das neue');
  FFrame.ReplaceText('', '![b](' + cNewImageUrl + ')' + #10#10 + '![a](skizze.png)');
  Assert.AreEqual(cNewImageUrl + ';', FRequested, 'lädt noch');
  AssertLoaded(1, 'umgestellt');
  Assert.IsTrue(FFrame.SetImage(cNewImageUrl, ImageBytes));
  AssertLoaded(0, 'nachgeladen');
end;

procedure TAtlasIssueFrameImageTests.ShownAgainKeepsLoadedImages;
var
  mDetails: TAtlasTrackerDetails;
begin
  Assert.IsTrue(FFrame.SetImage(cImageUrl, ImageBytes));
  FRequested := '';
  FFrame.ShowDetails(Sample(1), cNow, '', False);
  AssertLoaded(0, 'bleibt stehen');
  Assert.AreEqual('', FRequested, 'nichts fehlt');
  mDetails := Sample(1);
  mDetails.Description := '![a](skizze.png)' + #10#10 + '![b](' + cNewImageUrl + ')';
  FFrame.ShowDetails(mDetails, cNow, '', False);
  Assert.AreEqual(cNewImageUrl + ';', FRequested);
  FFrame.ShowDetails(mDetails, cNow, '', False);
  Assert.AreEqual(cNewImageUrl + ';' + cNewImageUrl + ';', FRequested, 'das Neuladen hat es abgebrochen');
  AssertLoaded(0, 'immer noch');
end;

procedure TAtlasIssueFrameImageTests.ShowFrame(AVisible: Boolean);
begin
  // Unter Windows meldet die VCL den Wechsel selbst; die zweite Meldung ändert daran nichts.
  FFrame.Visible := AVisible;
  FFrame.Perform(CM_SHOWINGCHANGED, 0, 0);
end;

procedure TAtlasIssueFrameImageTests.HiddenImagesAreCaughtUp;
begin
  FHost.Show;
  FFrame.HandleNeeded;
  ShowFrame(True);
  Assert.AreEqual(cImageUrl + ';', FRequested, 'lädt schon');
  ShowFrame(False);
  ShowFrame(True);
  Assert.AreEqual(cImageUrl + ';' + cImageUrl + ';', FRequested, 'nachgeholt');
  Assert.IsTrue(FFrame.SetImage(cImageUrl, ImageBytes));
  ShowFrame(False);
  ShowFrame(True);
  Assert.AreEqual(cImageUrl + ';' + cImageUrl + ';', FRequested, 'nichts fehlt');
end;

procedure TAtlasIssueFrameTests.CancelledFirstLoadCanBeRepeated;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
  mRefreshes: Integer;
begin
  mRefreshes := 0;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mEvents := mFrame.GetEvents;
    mEvents.Refresh :=
      procedure
      begin
        Inc(mRefreshes);
      end;
    mFrame.SetEvents(mEvents);
    mFrame.ShowEmpty;
    Assert.IsFalse(mFrame.Parts.Refresh.Enabled, 'ohne Issue');
    mFrame.SetFlag(TAtlasIssueFlag.Loading, True);
    mFrame.SetFlag(TAtlasIssueFlag.Loading, False);
    Assert.IsFalse(mFrame.Parts.Status.Visible, 'Meldung weg');
    Assert.IsTrue(mFrame.Parts.Refresh.Enabled, 'neu laden');
    Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewRefresh),
      string(mFrame.Parts.Refresh.Caption));
    mFrame.Parts.Refresh.Click;
    Assert.AreEqual(1, mRefreshes);
    mFrame.ShowEmpty;
    Assert.IsFalse(mFrame.Parts.Refresh.Enabled, 'wieder ohne Issue');
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueFrameTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFrameLockTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFrameImageTests);

end.
