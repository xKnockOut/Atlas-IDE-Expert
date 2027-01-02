/// <summary>Inhalt des andockbaren Fensters „Atlas-Issue“ (#1264), reine VCL ohne Open Tools API.</summary>
/// <remarks>
///   [◀] [▶]  [Beginnen] [Beenden …] [Im Browser öffnen] [Kennung kopieren] [Anhängen …] [Aktualisieren]
///   (die Leiste bricht bei schmalem Fenster um)
///   ───────────────── dünne Leiste beim Laden ─────────────────
///   (Stand vom …  bzw. Fehler mit Knopf zum Beheben)
///   ┌ Kopf als abgesetzte Karte ──────────────────────────────────────────
///   │ ATL-123 · 3/5   (Fortschritt der Checkliste, #1273)
///   │ Titel des Issues (Klick öffnet den Tracker)
///   │ (In Arbeit) (Hoch) (Bug) (M. Muster) (Sprint 12) (ui) (erstellt vor 3 Tg.) (▲ 7 Stimmen)
///   └─────────────────────────────────────────────────────────────────────
///   Feldleiste (#2434, TAtlasIssueFieldsBar) mit allen Feldern zum Ändern: hier unter dem Kopf, in einem breiten
///   Fenster rechts neben dem Inhalt (Parts.Fields); nur mit dem Schalter Fields (issues.preview.fields).
///   Abschnitte beginnen mit einer Überschrift und einer Linie bis zum Rand.
///   Texte brechen um und passen ihre Höhe jeder Breite an (TAtlasWrapLabel).
///   Beschreibung: Markdown gesetzt wie die XMLDoc im Hover (TAtlasDocView):
///   Überschriften, Listen, fett/kursiv, Links, Tabellen, Zitate, Codeblöcke
///   (Delphi eingefärbt); alleinstehende Bilder als Vorschau in Fensterbreite,
///   Klick vergrößert. Aufgabenlisten (#1273) als Häkchen: Klick meldet
///   Events.ToggleTask (die Steuerung schreibt zurück), darunter „Punkt
///   hinzufügen …“ (Events.AddTask); ohne Schreibrecht nur lesend mit Tooltip;
///   mit Checklists = False als Text wie geschrieben. In Kommentaren nur
///   Kästchen ohne Klick. Hinter den Punkten die Marken ihrer Tests (#2644,
///   Parts.Checklist.ShowTests): Klick, Doppelklick und Rechtsklick auf den
///   Punkt melden Events.TaskTest (TAtlasIssueTaskTests).
///   Kommentare (n): je Kommentar eine Karte, neueste unten, ältere hinter
///   „12 ältere Kommentare“; oben Bild (#2455), Name und Zeit, unten die
///   Reaktionen (👍 3) (+). Klick darauf und auf das Abzeichen der Stimmen
///   meldet Parts.Reactions (#2457, TAtlasIssueReactionsPart).
///   Aus einer Meldung (#1271, SetAnchor) öffnet der Inhalt am ersten neuen
///   Kommentar; sein Kopf ist hervorgehoben.
///   Anhänge (n): Name und Größe; Doppelklick öffnet.
///   Verknüpfte Issues (n): Kennung, Titel, Art; Klick öffnet im Fenster.
///   ───────────────── unten (#1266, nur mit issues.syncState) ─────────────────
///   Kommentar schreiben … (Markdown, Strg+Enter sendet)          [Senden]
/// „Beenden …“ (#1266) gibt es nur für das aktuelle Issue (CanEnd), Feld und
/// Knopf nur, wenn der Tracker schreiben kann (CanWrite).
///   Mit LinksAsTree (#1279, issues.preview.links) stattdessen
///   Verknüpfungen (n) als Baum: Hängt ab von, Blockiert, Unteraufgaben 2/3,
///   Übergeordnet; Duplikate, „Bezieht sich auf“ und Erwähnungen eingeklappt;
///   je Zeile Symbol (✓ erledigt, ○ offen, ⛔ blockiert dieses Issue, ? Zustand
///   unbekannt), Kennung, Titel und Zustand; Klick öffnet im Fenster. Mit
///   CanWriteLinks darüber [Unteraufgabe anlegen …] [Verknüpfen …].
/// Inhalt auf drei Reitern: „Details“ (oben beschrieben), „Entwicklung“
/// (#1269, TAtlasIssueDevelopmentView: Branches, Commits, Pull Requests,
/// geänderte Units; fehlt bei issues.preview.development aus) und „Verlauf“
/// (#2451, TAtlasIssueHistoryList: Änderungen, neueste zuerst; nur mit dem
/// Schalter History, issues.preview.history). Gesucht bzw. geladen wird erst,
/// wenn der Reiter sichtbar wird (Events.DevelopmentShown, HistoryShown).
/// Die Teilansichten (Checkliste, Entwicklung, Feldleiste, Verlauf, Reaktionen) nennt ViewParts.
/// „Zusammenfassen“ (#2462) als Knopf (SummaryButton) und im Kontextmenü (CanSummarize) meldet
/// Events.Summarize; die Steuerung fragt den KI-Anbieter und zeigt das Ergebnis mit ShowSummary als Karte unter
/// dem Kopf. Units darin öffnen über Events.OpenUnit, „Als Kommentar übernehmen“ schreibt sie als Entwurf ins
/// Kommentarfeld.
/// „Anhängen …“ (#1276) als Knopf und im Kontextmenü nur mit CanAttach
/// (issues.attach); die Steuerung öffnet den Dialog für dieses Issue.
/// Ein Fenster, der Inhalt wechselt; Verlauf über Zurück/Vor (Alt+Links,
/// Alt+Rechts). Schließen des Fensters (Events.Hidden) bricht das Laden ab, Events.Shown holt Felder und Verlauf nach.
/// Laden, Netz, Verlauf und Zwischenspeicher liegen in der Steuerung (TAtlasIdeIssuePreview); der Frame meldet nur
/// Wünsche (Events). Text in der Beschreibung und den Kommentaren lässt sich markieren und mit Strg+C kopieren. Die
/// DFM ist leer, weil TCustomFrame.Create für abgeleitete Frames eine Ressource verlangt; aufgebaut wird im Code.
/// Aufteilung: Der Frame hält Zustand und Schalter und entscheidet, was ein Klick bewirkt. Die festen Steuerelemente
/// baut TAtlasIssueChrome (.Chrome), den Inhalt TAtlasIssueSections (.Sections) über TAtlasIssueLayout (.Layout);
/// Wünsche nach dem Klick merkt TAtlasIssueDeferred (.Deferred), die Checkliste mit Klick und Menü ihrer Tests führt
/// TAtlasIssueTaskTests (.TaskTests), Stimmen, Personen und Reaktionen TAtlasIssueReactionsPart
/// (.Reactions).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Types,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Chrome,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Sections,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Deferred,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

const
  /// <summary>Nachricht an den Frame: Inhalt neu bzw. verknüpftes Issue öffnen, nach dem auslösenden Klick (das
  /// Steuerelement des Klicks wird dabei freigegeben). Mit dem Fenster verfällt sie.</summary>
  cWM_ATLAS_ISSUE_DEFERRED = WM_APP + 1264;

type
  /// <summary>Zustand, Schalter und Ereignisse der Ansicht (IAtlasIssueView).</summary>
  TAtlasIssueFrameModel = record
    State: TAtlasIssueViewState;
    Flags: TAtlasIssueFlags;
    Events: TAtlasIssueViewEvents;
    /// <summary>Das Verbergen hat das Laden der Bilder abgebrochen; seither hat sie niemand neu angefordert.</summary>
    ImagesStopped: Boolean;
    /// <summary>Bilder AUrls laden lassen; ohne Adressen nichts.</summary>
    procedure RequestImages(const AUrls: TArray<string>);
    /// <summary>Feldleiste (#2434) zeigen: Schalter Fields und ein Issue.</summary>
    function ShowsFields: Boolean;
  end;
  PAtlasIssueFrameModel = ^TAtlasIssueFrameModel;

  /// <summary>Übersetzt Klicks im Frame (Werkzeuge der Leiste, Teile des Inhalts, Links) in Wünsche an die
  /// Ereignisse des Modells; was erst nach dem Klick geschehen darf, merkt TAtlasIssueDeferred.</summary>
  TAtlasIssueFrameClicks = class
  private
    FModel: PAtlasIssueFrameModel;
    FChrome: TAtlasIssueChrome;
    FSections: TAtlasIssueSections;
    FDeferred: TAtlasIssueDeferred;
    /// <summary>Klick in der Karte der Zusammenfassung (#2462): Unit öffnen, neu fragen, als Kommentar übernehmen.
    /// </summary>
    procedure RunSummaryPart(APart: TAtlasIssuePart; ASender: TObject);
    /// <summary>Klick unter der Checkliste: Punkt hinzufügen (#1273), belegte Punkte abhaken oder verwaiste
    /// Verknüpfung lösen (#2644).</summary>
    procedure RunTaskPart(APart: TAtlasIssuePart; ASender: TObject);
    /// <summary>Knopf über dem Baum der Verknüpfungen (#1279), wenn er nicht gesperrt ist.</summary>
    procedure RunLinkPart(APart: TAtlasIssuePart);
    /// <summary>Kästchen ATask melden, wenn die Checkliste geschrieben werden darf.</summary>
    procedure ToggleTask(ATask: Integer);
    /// <summary>Wie ToggleTask im Textfeld AField (#3640).</summary>
    procedure ToggleFieldTask(const AField: string; ATask: Integer);
    /// <summary>Darf die Checkliste gerade geschrieben werden (Schreibrecht, Recht im Tracker, nicht schon beim
    /// Speichern)?</summary>
    function CanWriteTasks: Boolean;
  public
    /// <summary>AModel: Zustand, Schalter und Ereignisse des Frames (lebt mit ihm).</summary>
    constructor Create(AModel: PAtlasIssueFrameModel);
    /// <summary>Teile des Frames, sobald sie angelegt sind.</summary>
    procedure Attach(AChrome: TAtlasIssueChrome; ASections: TAtlasIssueSections; ADeferred: TAtlasIssueDeferred);
    /// <summary>Klick auf Knopf, Label, Liste, Bild, Reiter oder Aktion (Tag: Werkzeug bzw. Teil des Inhalts).
    /// </summary>
    procedure ControlClick(Sender: TObject);
    /// <summary>Werkzeug ATool der Leiste ausführen.</summary>
    procedure RunTool(ATool: TAtlasIssueTool);
    /// <summary>Teil APart des Inhalts angeklickt.</summary>
    procedure RunPart(APart: TAtlasIssuePart; ASender: TObject);
    /// <summary>Link aus Beschreibung oder Kommentar; Kästchen einer Checkliste (#1273), Marken ihrer Tests (#2644)
    /// und Issue-Kennungen (#2645) melden nach dem Klick.</summary>
    procedure LinkOpened(const AUrl: string);
    /// <summary>Ausgewählter (und sichtbarer) Reiter.</summary>
    function ActiveTab: TAtlasIssueTab;
    /// <summary>Wünsche nach dem Klick.</summary>
    property Deferred: TAtlasIssueDeferred read FDeferred;
  end;

  TAtlasIssueFrame = class(TFrame, IAtlasIssueView)
  private
    /// <summary>Teile des Frames; sie gehören ihm (TComponent) und gehen mit ihm.</summary>
    FChrome: TAtlasIssueChrome;
    FSections: TAtlasIssueSections;
    FClicks: TAtlasIssueFrameClicks;
    FView: TAtlasIssueFrameModel;
    /// <summary>Inhalt zum Zustand neu bauen und fehlende Bilder laden lassen. AInPlace: Der Bildlauf bleibt, laufendes
    /// Laden von Bildern auch, und ohne Issue geschieht nichts.</summary>
    procedure Rebuild(AInPlace: Boolean);
    /// <summary>Feste Steuerelemente.</summary>
    function GetParts: TAtlasIssueFrameParts;
    /// <summary>Inhalt des gezeigten Issues.</summary>
    function GetContent: TAtlasIssueFrameContent;
    /// <summary>Aufgeschobene Wünsche ausführen.</summary>
    procedure WMDeferred(var AMessage: TMessage); message cWM_ATLAS_ISSUE_DEFERRED;
    /// <summary>Fenster aus- oder eingeblendet; Verstecken gilt wie Schließen, Zeigen holt Abgebrochenes nach.
    /// </summary>
    procedure CMShowingChanged(var AMessage: TMessage); message CM_SHOWINGCHANGED;
  protected
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Noch kein Issue (Fenster aus dem Desktop der IDE).</summary>
    procedure ShowEmpty;
    /// <summary>Issue zeigen. ANow (UTC) für relative Zeiten; AStale: Text der Zeile über dem Inhalt ('' ohne);
    /// ACommentsOff: issues.preview.comments aus.</summary>
    procedure ShowDetails(const ADetails: TAtlasTrackerDetails; ANow: TDateTime; const AStale: string;
      ACommentsOff: Boolean);
    /// <summary>Die nächsten ShowDetails öffnen am Kommentar zu AAnchor (UTC; erster neuer Kommentar einer Meldung,
    /// #1271) und heben ihn hervor, ältere Kommentare klappen dafür auf; 0 = oben wie bisher. Der Anker gilt, bis
    /// der Kommentar gefunden wurde.</summary>
    procedure SetAnchor(AAnchor: TDateTime);
    /// <summary>Fehler über dem Inhalt mit Knopf zum Beheben; ohne bisherigen Inhalt nur die Meldung.</summary>
    procedure ShowError(const AText: string; AFix: TAtlasIssueFix);
    /// <inheritdoc/>
    procedure SetHistory(ACanBack, ACanForward: Boolean);
    /// <summary>Zusammenfassung zeigen bzw. ändern (#2462); Kind None nimmt sie weg. Bildlauf bleibt.</summary>
    procedure ShowSummary(const AShown: TAtlasIssueSummaryShown);
    /// <summary>Ergebnis des Sendens: AError '' = gesendet (Feld leer), sonst der Grund unter dem Feld.</summary>
    procedure CommentDone(const AError: string);
    /// <summary>Beschreibung (AField = '', #1273) bzw. Textfeld AField (#3640) nach dem Zurückschreiben: neu setzen,
    /// Bildlauf bleibt.</summary>
    procedure ReplaceText(const AField, AText: string);
    /// <summary>Teilansichten für die Steuerung (IAtlasIssueView.Parts). Blättern zur Checkliste (Klick im Statusfeld,
    /// #1273) gilt auch für den nächsten Inhalt.</summary>
    function ViewParts: TAtlasIssueViewParts;
    /// <summary>Parts sind im Frame die festen Steuerelemente.</summary>
    function IAtlasIssueView.Parts = ViewParts;
    /// <summary>Farben AColors übernehmen.</summary>
    procedure ApplyColors(const AColors: TAtlasColors);
    /// <summary>Schalter AFlag setzen und sofort anwenden.</summary>
    procedure SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
    /// <inheritdoc/>
    procedure SetLocks(const ALocks: TAtlasIssueLocks);
    /// <inheritdoc/>
    procedure SetStar(const AStar: TAtlasTrackerStarState);
    /// <inheritdoc/>
    procedure SetRules(const ARules: IAtlasIssueViewRules);
    /// <summary>Editorschrift für Code (Vorgabe Consolas); übernimmt eine Kopie.</summary>
    procedure SetMonoFont(AValue: TFont);
    /// <inheritdoc/>
    function ActiveTab: TAtlasIssueTab;
    /// <summary>Reiter ATab wählen (Tests, Tastatur), wenn er sichtbar ist.</summary>
    procedure SelectTab(ATab: TAtlasIssueTab);
    /// <summary>Feste Steuerelemente.</summary>
    property Parts: TAtlasIssueFrameParts read GetParts;
    /// <summary>Inhalt des gezeigten Issues.</summary>
    property Content: TAtlasIssueFrameContent read GetContent;
    /// <summary>Bilddaten zu AUrl lesen (PNG, JPEG, GIF, BMP, TIFF über WIC) und zeigen; False bei Unlesbarem.
    /// </summary>
    function SetImage(const AUrl: string; const AData: TBytes): Boolean;
    /// <inheritdoc/>
    procedure BindComment(const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice);
    /// <inheritdoc/>
    procedure AddCommentDraft(const ADraft: string);
    /// <inheritdoc/>
    function HasCommentText: Boolean;
    /// <inheritdoc/>
    function GetState: TAtlasIssueViewState;
    /// <inheritdoc/>
    function GetFlags: TAtlasIssueFlags;
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueViewEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueViewEvents);
  end;

implementation

uses
  System.Types,
  System.Win.ComObj,
  Atlas.IDE.Tracker.Issues.Hosting.CommentEditor,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Tags,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Tracker.Issues.Contract.AiSummary,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks;

{$R *.dfm}

/// <summary>AEvent nur, wenn ACondition gilt.</summary>
procedure FireIf(ACondition: Boolean; const AEvent: TProc);
begin
  if ACondition then
  begin
    TAtlasCalls.Call(AEvent);
  end;
end;

/// <summary>Meldet den Klick auf den Knopf der Statuszeile, der AFix beheben soll.</summary>
procedure CallFix(const AEvents: TAtlasIssueViewEvents; AFix: TAtlasIssueFix);
begin
  if Assigned(AEvents.Fix) then
  begin
    AEvents.Fix(AFix);
  end;
end;

/// <summary>Kommentar senden (#1266), wenn Text da ist und AReady (Issue, Schreibrecht, nicht schon beim Senden).
/// </summary>
procedure SendComment(const AEvents: TAtlasIssueViewEvents; const AText: string; AReady: Boolean);
begin
  if AReady and (AText <> '') and Assigned(AEvents.Comment) then
  begin
    AEvents.Comment(AText);
  end;
end;

/// <summary>Zusammenfassung als Entwurf für das Kommentarfeld (#2462).</summary>
function SummaryComment(const ARules: IAtlasIssueViewRules; const ASummary: TAtlasIssueSummary): string;
var
  mHeads: TAtlasIssueSummaryHeads;
begin
  mHeads := Default(TAtlasIssueSummaryHeads);
  mHeads.Title := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryTitle);
  mHeads.Status := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryStatus) + ':';
  mHeads.Questions := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryQuestions) + ':';
  mHeads.NextStep := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryNextStep) + ':';
  mHeads.Units := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryUnits) + ':';
  mHeads.Footer := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSummaryFooter);
  Result := '';
  if ARules <> nil then
  begin
    Result := ARules.SummaryAsComment(ASummary, mHeads);
  end;
end;

/// <summary>Gibt es den Reiter ATab bei den Schaltern AFlags?</summary>
function HasTab(ATab: TAtlasIssueTab; AFlags: TAtlasIssueFlags): Boolean;
begin
  Result := (ATab = TAtlasIssueTab.Details) or
    ((ATab = TAtlasIssueTab.Development) and (TAtlasIssueFlag.Development in AFlags)) or
    ((ATab = TAtlasIssueTab.History) and (TAtlasIssueFlag.History in AFlags));
end;

{ TAtlasIssueFrameModel }

function TAtlasIssueFrameModel.ShowsFields: Boolean;
begin
  Result := State.HasDetails and (TAtlasIssueFlag.Fields in Flags);
end;

procedure TAtlasIssueFrameModel.RequestImages(const AUrls: TArray<string>);
begin
  if (Length(AUrls) > 0) and Assigned(Events.Images) then
  begin
    ImagesStopped := False;
    Events.Images(AUrls);
  end;
end;

{ TAtlasIssueFrameClicks }

constructor TAtlasIssueFrameClicks.Create(AModel: PAtlasIssueFrameModel);
begin
  inherited Create;
  FModel := AModel;
end;

procedure TAtlasIssueFrameClicks.Attach(AChrome: TAtlasIssueChrome; ASections: TAtlasIssueSections;
  ADeferred: TAtlasIssueDeferred);
begin
  FChrome := AChrome;
  FSections := ASections;
  FDeferred := ADeferred;
end;

function TAtlasIssueFrameClicks.ActiveTab: TAtlasIssueTab;
begin
  Result := FChrome.SelectedPage;
  if not HasTab(Result, FModel^.Flags) then
  begin
    Result := TAtlasIssueTab.Details;
  end;
end;

procedure TAtlasIssueFrameClicks.ControlClick(Sender: TObject);
var
  mTag: NativeInt;
begin
  mTag := (Sender as TComponent).Tag;
  if mTag >= cAtlasIssuePartTag then
  begin
    RunPart(TAtlasIssuePart(mTag - cAtlasIssuePartTag), Sender);
  end
  else if mTag >= cAtlasIssueToolTag then
  begin
    RunTool(TAtlasIssueTool(mTag - cAtlasIssueToolTag));
  end;
end;

procedure TAtlasIssueFrameClicks.RunSummaryPart(APart: TAtlasIssuePart; ASender: TObject);
begin
  if APart = TAtlasIssuePart.SummaryAgain then
  begin
    // Die Karte samt Label wird dabei neu gebaut: nicht im Klick.
    FDeferred.Summarize;
  end
  else if APart = TAtlasIssuePart.SummaryComment then
  begin
    FChrome.SetCommentDraft(SummaryComment(FSections.Rules, FModel^.State.Summary.Summary));
  end
  else if Assigned(FModel^.Events.OpenUnit) then
  begin
    FModel^.Events.OpenUnit((ASender as TControl).Hint);
  end;
end;

procedure TAtlasIssueFrameClicks.RunTool(ATool: TAtlasIssueTool);
var
  mHas, mLoading: Boolean;
  mEvents: TAtlasIssueViewEvents;
  mFlags: TAtlasIssueFlags;
  mLocks: TAtlasIssueLocks;
begin
  mEvents := FModel^.Events;
  mFlags := FModel^.Flags;
  mLocks := FModel^.State.Locks;
  mHas := FModel^.State.HasDetails;
  mLoading := TAtlasIssueFlag.Loading in mFlags;
  case ATool of
    TAtlasIssueTool.Back:
      FireIf(FChrome.Parts.Back.Enabled, mEvents.Back);
    TAtlasIssueTool.Forward:
      FireIf(FChrome.Parts.Forward.Enabled, mEvents.Forward);
    TAtlasIssueTool.Start:
      FireIf(mLocks.Start = '', mEvents.Start);
    TAtlasIssueTool.Finish:
      FireIf(mHas and (TAtlasIssueFlag.CanEnd in mFlags), mEvents.Finish);
    TAtlasIssueTool.Review:
      FireIf(mHas and (TAtlasIssueFlag.CanReview in mFlags) and (mLocks.Review = ''), mEvents.Review);
    TAtlasIssueTool.Browse:
      TAtlasCalls.Call(mEvents.Browse);
    TAtlasIssueTool.CopyKey:
      TAtlasCalls.Call(mEvents.CopyKey);
    TAtlasIssueTool.Attach:
      FireIf(mHas and (TAtlasIssueFlag.CanAttach in mFlags) and (mLocks.Attach = ''), mEvents.Attach);
    TAtlasIssueTool.Refresh:
      begin
        FireIf(mLoading, mEvents.Cancel);
        FireIf(not mLoading, mEvents.Refresh);
      end;
    TAtlasIssueTool.Fix:
      CallFix(mEvents, FChrome.FixKind);
    TAtlasIssueTool.CommentSend:
      SendComment(mEvents, FChrome.CommentText, mHas and (mLocks.Comment = '') and
        (mFlags * [TAtlasIssueFlag.CanWrite, TAtlasIssueFlag.CommentSending] = [TAtlasIssueFlag.CanWrite]));
    TAtlasIssueTool.Pages:
      begin
        FireIf(ActiveTab = TAtlasIssueTab.Development, mEvents.DevelopmentShown);
        FireIf(ActiveTab = TAtlasIssueTab.History, mEvents.HistoryShown);
      end;
    TAtlasIssueTool.Summarize:
      FireIf(mHas and (TAtlasIssueFlag.CanSummarize in mFlags), mEvents.Summarize);
    TAtlasIssueTool.Star:
      FireIf(mHas and FModel^.State.Star.CanToggle, mEvents.Star);
  end;
end;

procedure TAtlasIssueFrameClicks.RunPart(APart: TAtlasIssuePart; ASender: TObject);
var
  mLink: TAtlasTrackerLink;
  mAttachment: TAtlasTrackerAttachment;
begin
  case APart of
    TAtlasIssuePart.Title:
      TAtlasCalls.Call(FModel^.Events.Browse);
    TAtlasIssuePart.Older:
      begin
        // Nicht im Klick des Labels, das dabei freigegeben wird.
        FModel^.State.CommentsExpanded := True;
        FDeferred.Rebuild;
      end;
    TAtlasIssuePart.AddTask, TAtlasIssuePart.CheckCovered, TAtlasIssuePart.UnlinkOrphan,
    TAtlasIssuePart.AddFieldTask:
      RunTaskPart(APart, ASender);
    TAtlasIssuePart.Image:
      TAtlasIssueImageWindow.Enlarge(ASender as TAtlasIssueImageBox);
    TAtlasIssuePart.Attachment:
      begin
        if FSections.SelectedAttachment(mAttachment) and Assigned(FModel^.Events.OpenAttachment) then
        begin
          FModel^.Events.OpenAttachment(mAttachment);
        end;
      end;
    TAtlasIssuePart.Link, TAtlasIssuePart.LinkTree:
      begin
        // Öffnen ersetzt den Inhalt samt Liste bzw. Baum: nicht im Klick.
        if FSections.SelectedLink(APart, mLink) then
        begin
          FDeferred.OpenLink(mLink);
        end;
      end;
    TAtlasIssuePart.CreateSubtask, TAtlasIssuePart.AddLink:
      RunLinkPart(APart);
    TAtlasIssuePart.SummaryUnit, TAtlasIssuePart.SummaryAgain, TAtlasIssuePart.SummaryComment:
      RunSummaryPart(APart, ASender);
    TAtlasIssuePart.Tags:
      FDeferred.TagRow((ASender as TAtlasIssueTagBar).Request);
  end;
end;

procedure TAtlasIssueFrameClicks.RunTaskPart(APart: TAtlasIssuePart; ASender: TObject);
begin
  // Dialog und Neuzeichnen kommen nach dem Klick: Das Label gehört zum Inhalt.
  if APart = TAtlasIssuePart.UnlinkOrphan then
  begin
    FDeferred.TaskTest(TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.Unlink,
      FSections.TaskTests.OrphanOf(ASender), ''));
  end
  else if CanWriteTasks then
  begin
    if APart = TAtlasIssuePart.AddTask then
    begin
      FDeferred.AddTask;
    end
    else if APart = TAtlasIssuePart.AddFieldTask then
    begin
      FDeferred.AddFieldTask(FSections.Content.FieldOf(ASender));
    end
    else
    begin
      FDeferred.TaskTest(TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.CheckCovered,
        Default(TAtlasChecklistItemRef), ''));
    end;
  end;
end;

procedure TAtlasIssueFrameClicks.RunLinkPart(APart: TAtlasIssuePart);
begin
  // Der Dialog kommt nach dem Klick: Solange er offen ist, kann der Inhalt samt dem Knopf neu entstehen.
  if APart = TAtlasIssuePart.CreateSubtask then
  begin
    if FModel^.State.Locks.Subtask = '' then
    begin
      FDeferred.CreateSubtask;
    end;
  end
  else if FModel^.State.Locks.Links = '' then
  begin
    FDeferred.AddLink;
  end;
end;

function TAtlasIssueFrameClicks.CanWriteTasks: Boolean;
begin
  Result := (FModel^.Flags * [TAtlasIssueFlag.ChecklistReadOnly, TAtlasIssueFlag.ChecklistBusy] = []) and
    (FModel^.State.Locks.Edit = '');
end;

procedure TAtlasIssueFrameClicks.ToggleTask(ATask: Integer);
begin
  if (TAtlasIssueFlag.Checklists in FModel^.Flags) and CanWriteTasks then
  begin
    // Das Zurückschreiben baut den Inhalt neu: nicht im Klick.
    FDeferred.ToggleTask(ATask);
  end;
end;

procedure TAtlasIssueFrameClicks.ToggleFieldTask(const AField: string; ATask: Integer);
begin
  if (TAtlasIssueFlag.Checklists in FModel^.Flags) and CanWriteTasks then
  begin
    FDeferred.ToggleFieldTask(AField, ATask);
  end;
end;

procedure TAtlasIssueFrameClicks.LinkOpened(const AUrl: string);
var
  mTask: Integer;
  mMark: TAtlasChecklistTestMark;
  mRules: IAtlasIssueViewRules;
begin
  mRules := FSections.Rules;
  if (mRules <> nil) and mRules.TaskIndexOf(AUrl, mTask) then
  begin
    ToggleTask(mTask);
  end
  else if (mRules <> nil) and mRules.TestMarkOf(AUrl, mMark) then
  begin
    FSections.TaskTests.ClickMark(mMark);
  end
  else if (mRules <> nil) and mRules.IsIssueLink(AUrl) then
  begin
    // Das andere Issue ersetzt den Inhalt samt dem Text des Klicks: nicht im Klick.
    FDeferred.OpenUrl(AUrl);
  end
  else if Assigned(FModel^.Events.OpenUrl) then
  begin
    FModel^.Events.OpenUrl(AUrl);
  end;
end;

/// <summary>Solange niemand weitergeblättert hat, bleibt der Kommentar aus einer Meldung (#1271) oben, auch wenn sich
/// der Inhalt darüber ändert. APosition: Bildlauf vor der Änderung.</summary>
procedure KeepRevealed(AScroll: TScrollBox; ASections: TAtlasIssueSections; APosition: Integer;
  var AState: TAtlasIssueViewState);
begin
  if (AState.Revealed <> 0) and (APosition = AState.RevealedAt) and ASections.RevealAnchor then
  begin
    AState.RevealedAt := AScroll.VertScrollBar.Position;
  end;
end;

/// <summary>Speichern in der Tag-Zeile ABar zeigen (#3803); ohne Zeile nichts.</summary>
procedure ShowTagsBusy(ABar: TAtlasIssueTagBar; ABusy: Boolean);
begin
  if ABar <> nil then
  begin
    ABar.Busy := ABusy;
  end;
end;

/// <summary>Links des Inhalts an AClicks.</summary>
function LinkHandler(AClicks: TAtlasIssueFrameClicks): TProc<string>;
begin
  Result :=
    procedure(AUrl: string)
    begin
      AClicks.LinkOpened(AUrl);
    end;
end;

/// <summary>Kästchen der Textfelder (#3640) an AClicks.</summary>
function FieldTaskHandler(AClicks: TAtlasIssueFrameClicks): TProc<string, Integer>;
begin
  Result :=
    procedure(AField: string; ATask: Integer)
    begin
      AClicks.ToggleFieldTask(AField, ATask);
    end;
end;

{ TAtlasIssueFrame }

constructor TAtlasIssueFrame.Create(AOwner: TComponent);
var
  mClicks: TAtlasIssueTextClicks;
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FView.State.Details := TAtlasTrackerDetails.Empty;
  FView.Flags := [TAtlasIssueFlag.Checklists, TAtlasIssueFlag.Development];
  FClicks := TAtlasIssueFrameClicks.Create(@FView);
  FChrome := TAtlasIssueChrome.Create(Self, FClicks.ControlClick);
  mClicks.Link := LinkHandler(FClicks);
  mClicks.FieldTask := FieldTaskHandler(FClicks);
  FSections := TAtlasIssueSections.Create(Self, FChrome.Parts.Scroll, FClicks.ControlClick, mClicks);
  FChrome.AddFields(FSections.Layout.Stack);
  FChrome.Parts.Fields.OnChanged :=
    procedure
    begin
      KeepRevealed(FChrome.Parts.Scroll, FSections, FChrome.Parts.Scroll.VertScrollBar.Position, FView.State);
    end;
  FClicks.Attach(FChrome, FSections, TAtlasIssueDeferred.Create(Self, cWM_ATLAS_ISSUE_DEFERRED));
  FSections.TaskTests.OnRebuild :=
    procedure
    begin
      Rebuild(True);
    end;
  FSections.TaskTests.OnSend :=
    procedure(ARequest: TAtlasChecklistTestRequest)
    begin
      FClicks.Deferred.TaskTest(ARequest);
    end;
  FSections.TaskTests.OnDefer :=
    procedure(AShow: TProc)
    begin
      FClicks.Deferred.ShowMenu(AShow);
    end;
  FSections.Reactions.Attach(@FView.State,
    procedure(AShow: TProc)
    begin
      FClicks.Deferred.ShowMenu(AShow);
    end);
  FChrome.UpdateButtons(False, FView.Flags);
end;

destructor TAtlasIssueFrame.Destroy;
begin
  // Entwurf sichern, solange das Memo sein Fenster hat.
  if FChrome <> nil then
  begin
    FChrome.Parts.Comment.Unbind;
  end;
  TAtlasCalls.Call(FView.Events.Hidden);
  FView.Events := Default(TAtlasIssueViewEvents);
  // Vor dem Vorfahren: Die Teile lösen beim Freigeben keine Klicks mehr aus.
  FreeAndNil(FClicks);
  inherited;
end;

procedure TAtlasIssueFrame.CreateWnd;
begin
  inherited CreateWnd;
  if FChrome <> nil then
  begin
    FChrome.ApplyTabs(FView.Flags);
  end;
end;

function TAtlasIssueFrame.GetParts: TAtlasIssueFrameParts;
begin
  Result := FChrome.Parts;
end;

function TAtlasIssueFrame.GetContent: TAtlasIssueFrameContent;
begin
  Result := FSections.Content;
end;

procedure TAtlasIssueFrame.Rebuild(AInPlace: Boolean);
var
  mUrls: TArray<string>;
  mPosition: Integer;
begin
  if AInPlace and not FView.State.HasDetails then
  begin
    Exit;
  end;
  mPosition := FChrome.Parts.Scroll.VertScrollBar.Position;
  FChrome.Parts.Scroll.DisableAlign;
  try
    FChrome.Parts.Empty.Visible := not FView.State.HasDetails;
    mUrls := FSections.Build(FView.State, FView.Flags, AInPlace);
    // Die Leiste überlebt den Neuaufbau und kommt unter den neuen Kopf; ohne Issue nimmt sie keinen Platz ein.
    FChrome.Parts.Fields.Enabled := FView.ShowsFields;
    FChrome.Parts.Fields.Head := FSections.Content.Head;
  finally
    FChrome.Parts.Scroll.EnableAlign;
  end;
  if AInPlace then
  begin
    FChrome.Parts.Scroll.VertScrollBar.Position := mPosition;
    KeepRevealed(FChrome.Parts.Scroll, FSections, mPosition, FView.State);
  end;
  FView.RequestImages(mUrls);
end;

procedure TAtlasIssueFrame.WMDeferred(var AMessage: TMessage);
begin
  FClicks.Deferred.Run(FView.Events,
    procedure
    begin
      Rebuild(False);
    end);
end;

procedure TAtlasIssueFrame.CMShowingChanged(var AMessage: TMessage);
begin
  inherited;
  // Das X versteckt die Form samt Frame: wie Schließen.
  FireIf(not Showing, FView.Events.Hidden);
  FireIf(Showing, FView.Events.Shown);
  if not Showing then
  begin
    FView.ImagesStopped := True;
  end
  else if FView.ImagesStopped then
  begin
    FView.RequestImages(FSections.Content.MissingImages);
  end;
end;

procedure TAtlasIssueFrame.ShowEmpty;
begin
  FView.State.HasDetails := False;
  FView.State.Details := TAtlasTrackerDetails.Empty;
  FSections.TaskTests.Reset;
  FChrome.HideStatus;
  Rebuild(False);
  FChrome.UpdateButtons(FView.State.HasDetails, FView.Flags);
  // Ohne Issue gibt es kein Recht, nach dem man fragen könnte.
  SetLocks(TAtlasIssueLocks.None);
  SetStar(Default(TAtlasTrackerStarState));
end;

procedure TAtlasIssueFrame.SetAnchor(AAnchor: TDateTime);
begin
  FView.State.Anchor := AAnchor;
end;

procedure TAtlasIssueFrame.ShowDetails(const ADetails: TAtlasTrackerDetails; ANow: TDateTime;
  const AStale: string; ACommentsOff: Boolean);
var
  mSame: Boolean;
  mPosition: Integer;
begin
  // Anderes Issue: ältere Kommentare wieder eingeklappt, oben anfangen. Dasselbe frisch geladen (auch nach dem
  // Zwischenspeicher): Bildlauf bleibt, z. B. an der Checkliste (#1273).
  // „#42“ gibt es in jedem Repository (#2645): Auch die Seite muss gleich sein.
  mSame := FView.State.HasDetails and SameText(FView.State.Details.Key, ADetails.Key) and
    SameText(FView.State.Details.Page, ADetails.Page);
  mPosition := 0;
  if mSame then
  begin
    mPosition := FChrome.Parts.Scroll.VertScrollBar.Position;
  end
  else
  begin
    FView.State.CommentsExpanded := False;
    FSections.TaskTests.Reset;
  end;
  FView.State.Details := ADetails;
  FView.State.HasDetails := True;
  FView.State.Now := ANow;
  FView.State.CommentsOff := ACommentsOff;
  FView.State.Stale := AStale;
  FView.State.Revealed := 0;
  FChrome.ShowStatusLine(AStale, AStale <> '');
  Rebuild(False);
  FChrome.Parts.Scroll.VertScrollBar.Position := mPosition;
  FSections.TaskTests.ContentShown;
  if FSections.RevealAnchor then
  begin
    FView.State.Revealed := FView.State.Anchor;
    FView.State.RevealedAt := FChrome.Parts.Scroll.VertScrollBar.Position;
    FView.State.Anchor := 0;
  end;
  FChrome.UpdateButtons(FView.State.HasDetails, FView.Flags);
end;

procedure TAtlasIssueFrame.ShowError(const AText: string; AFix: TAtlasIssueFix);
begin
  FChrome.ShowError(AText, AFix);
  FChrome.UpdateButtons(FView.State.HasDetails, FView.Flags);
end;

procedure TAtlasIssueFrame.SetHistory(ACanBack, ACanForward: Boolean);
begin
  FChrome.SetHistory(ACanBack, ACanForward);
  FChrome.UpdateButtons(FView.State.HasDetails, FView.Flags);
end;

procedure TAtlasIssueFrame.ShowSummary(const AShown: TAtlasIssueSummaryShown);
begin
  FView.State.Summary := AShown;
  Rebuild(True);
end;

procedure TAtlasIssueFrame.AddCommentDraft(const ADraft: string);
begin
  FChrome.AddCommentDraft(ADraft);
end;

function TAtlasIssueFrame.HasCommentText: Boolean;
begin
  Result := FChrome.CommentText <> '';
end;

procedure TAtlasIssueFrame.CommentDone(const AError: string);
begin
  SetFlag(TAtlasIssueFlag.CommentSending, False);
  FChrome.CommentDone(AError);
end;

procedure TAtlasIssueFrame.ReplaceText(const AField, AText: string);
begin
  if not FView.State.HasDetails then
  begin
    Exit;
  end;
  if AField = '' then
  begin
    FView.State.Details.Description := AText;
  end
  else
  begin
    FView.State.Details.TextFields := TAtlasTrackerTextField.Replaced(FView.State.Details.TextFields, AField, AText);
  end;
  Rebuild(True);
end;

function TAtlasIssueFrame.ViewParts: TAtlasIssueViewParts;
begin
  Result.Checklist := FSections.TaskTests;
  Result.Development := FChrome.Parts.Development;
  Result.Fields := FChrome.Parts.Fields.Bar;
  Result.History := FChrome.Parts.History;
  Result.Reactions := FSections.Reactions;
end;

procedure TAtlasIssueFrame.ApplyColors(const AColors: TAtlasColors);
begin
  FChrome.ApplyColors(AColors);
  FSections.Layout.Colors := AColors;
  if FView.State.HasDetails then
  begin
    Rebuild(False);
  end;
end;

procedure TAtlasIssueFrame.SetRules(const ARules: IAtlasIssueViewRules);
begin
  FSections.Rules := ARules;
  if ARules <> nil then
  begin
    FChrome.Parts.Comment.Rules := ARules.Comment;
  end
  else
  begin
    FChrome.Parts.Comment.Rules := nil;
  end;
end;

procedure TAtlasIssueFrame.SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
var
  mChanged: Boolean;
begin
  mChanged := (AFlag in FView.Flags) <> AValue;
  if AValue then
  begin
    Include(FView.Flags, AFlag);
  end
  else
  begin
    Exclude(FView.Flags, AFlag);
  end;
  case AFlag of
    TAtlasIssueFlag.ChecklistReadOnly:
      FSections.SetLocks(FView.State.Locks, FView.Flags);
    TAtlasIssueFlag.Checklists:
      begin
        if mChanged and FView.State.HasDetails then
        begin
          Rebuild(False);
        end;
      end;
    TAtlasIssueFlag.Tags, TAtlasIssueFlag.TagsReadOnly:
      begin
        if mChanged then
        begin
          Rebuild(True);
        end;
      end;
    TAtlasIssueFlag.TagsBusy:
      ShowTagsBusy(FSections.Content.Tags, AValue);
    TAtlasIssueFlag.ChecklistBusy:
      FChrome.BusyChanged(AValue);
    TAtlasIssueFlag.CommentSending:
      FChrome.SendingChanged(AValue);
    TAtlasIssueFlag.Loading:
      FChrome.LoadingChanged(AValue, FView.State.HasDetails);
    TAtlasIssueFlag.Development, TAtlasIssueFlag.History:
      FChrome.ApplyTabs(FView.Flags);
    TAtlasIssueFlag.Fields:
      FChrome.Parts.Fields.Enabled := FView.ShowsFields;
    TAtlasIssueFlag.CanStart, TAtlasIssueFlag.CanWrite, TAtlasIssueFlag.CanEnd, TAtlasIssueFlag.CanAttach,
      TAtlasIssueFlag.CanReview, TAtlasIssueFlag.LinksAsTree, TAtlasIssueFlag.CanWriteLinks,
      TAtlasIssueFlag.CanSummarize, TAtlasIssueFlag.SummaryButton:
      begin
        // Nur die Knöpfe; Baum und Knöpfe darüber gelten ab dem nächsten ShowDetails.
      end;
  end;
  FChrome.UpdateButtons(FView.State.HasDetails, FView.Flags);
end;

procedure TAtlasIssueFrame.SetLocks(const ALocks: TAtlasIssueLocks);
begin
  FView.State.Locks := ALocks;
  FSections.SetLocks(ALocks, FView.Flags);
  FChrome.SetLocks(ALocks);
end;

procedure TAtlasIssueFrame.SetStar(const AStar: TAtlasTrackerStarState);
begin
  FView.State.Star := AStar;
  FChrome.SetStar(AStar);
end;

procedure TAtlasIssueFrame.SetMonoFont(AValue: TFont);
begin
  FSections.Layout.Mono.Assign(AValue);
  FChrome.Parts.Comment.Preview.Mono := AValue;
  if FView.State.HasDetails then
  begin
    Rebuild(False);
  end;
end;

function TAtlasIssueFrame.ActiveTab: TAtlasIssueTab;
begin
  Result := FClicks.ActiveTab;
end;

procedure TAtlasIssueFrame.SelectTab(ATab: TAtlasIssueTab);
begin
  if HasTab(ATab, FView.Flags) and FChrome.SelectPage(ATab) then
  begin
    FClicks.RunTool(TAtlasIssueTool.Pages);
  end;
end;

function TAtlasIssueFrame.SetImage(const AUrl: string; const AData: TBytes): Boolean;
var
  mStream: TBytesStream;
  mImage: TWICImage;
begin
  Result := False;
  if Length(AData) = 0 then
  begin
    Exit;
  end;
  mImage := TWICImage.Create;
  try
    mStream := TBytesStream.Create(AData);
    try
      try
        mImage.LoadFromStream(mStream);
        Result := True;
      except
        // Unlesbares Bild (WIC lehnt das Format ab): bleibt ein Link.
        on E: Exception do
        begin
          if not ((E is EInvalidGraphic) or (E is EOleError) or (E is EStreamError)) then
          begin
            raise;
          end;
        end;
      end;
    finally
      mStream.Free;
    end;
    if Result then
    begin
      // Die Abschnitte übernehmen das Bild.
      FSections.SetImage(AUrl, mImage);
      mImage := nil;
    end;
  finally
    mImage.Free;
  end;
end;

procedure TAtlasIssueFrame.BindComment(const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice);
var
  mEditor: TAtlasCommentEditor;
begin
  mEditor := Parts.Comment;
  // Der Entwurf des bisherigen Issues bleibt gespeichert; das Feld beginnt leer. Ohne Bindung (Editor aus)
  // bleibt der Text wie bisher stehen.
  if mEditor.Assist <> nil then
  begin
    mEditor.Unbind;
    mEditor.SetText('');
  end;
  mEditor.Enhanced := AAssist <> nil;
  mEditor.Bind(AAssist);
  mEditor.BindAudience(AAudience);
end;

function TAtlasIssueFrame.GetState: TAtlasIssueViewState;
begin
  Result := FView.State;
end;

function TAtlasIssueFrame.GetFlags: TAtlasIssueFlags;
begin
  Result := FView.Flags;
end;

function TAtlasIssueFrame.GetEvents: TAtlasIssueViewEvents;
begin
  Result := FView.Events;
end;

procedure TAtlasIssueFrame.SetEvents(const AEvents: TAtlasIssueViewEvents);
begin
  FView.Events := AEvents;
end;

end.
