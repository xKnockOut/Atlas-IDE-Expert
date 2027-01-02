/// <summary>Vertrag des Fensters „Atlas-Issue“: Schalter, Zustand und Ereignisse, die Ansicht und das
/// Dockfenster.</summary>
/// <remarks>
/// Fenster „Atlas-Issue“ (#1264) als Ansicht: Schalter, Zustand und Ereignisse des Inhalts, die Ansicht
/// selbst (IAtlasIssueView) und das Dockfenster (IAtlasIssueWindow). Die IDE-Fassung liefert das Hosting, ohne
/// Fenster gibt es keine Ansicht.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.IssueView;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Contract.CommentRules,
  Atlas.IDE.Tracker.Issues.Contract.AiSummary,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.Development,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Contract.ReactionsView;

type
{$SCOPEDENUMS ON}
  /// <summary>Reiter des Fensters.</summary>
  TAtlasIssueTab = (
    /// <summary>„Details“: Kopf, Beschreibung, Kommentare, Listen; immer da.</summary>
    Details,
    /// <summary>„Entwicklung“ (#1269), nur mit dem Schalter Development.</summary>
    Development,
    /// <summary>„Verlauf“ (#2451), nur mit dem Schalter History.</summary>
    History);
  /// <summary>Schalter des Frames (SetFlag).</summary>
  TAtlasIssueFlag = (
    /// <summary>„Beginnen“ möglich.</summary>
    CanStart,
    /// <summary>Der Tracker kann schreiben und issues.syncState ist an (#1266): Kommentarfeld und „Beenden …“.
    /// </summary>
    CanWrite,
    /// <summary>Das gezeigte Issue ist das aktuelle: „Beenden …“ geht.</summary>
    CanEnd,
    /// <summary>Das gezeigte Issue steht in einem Prüfzustand (#2126): „Prüfen …“ zeigen.</summary>
    CanReview,
    /// <summary>„Anhängen …“ zeigen (issues.attach, #1276).</summary>
    CanAttach,
    /// <summary>issues.preview.checklists (#1273): Häkchen und Zurückschreiben; aus = Text wie geschrieben.</summary>
    Checklists,
    /// <summary>Keine Schreibrechte: Kästchen nur lesend mit Tooltip, kein „Punkt hinzufügen …“.</summary>
    ChecklistReadOnly,
    /// <summary>Zurückschreiben läuft (#1273): Zeile „Wird gespeichert …“, Klicks auf Kästchen ruhen.</summary>
    ChecklistBusy,
    /// <summary>Kommentar wird gesendet (#1266): Feld und Knopf gesperrt.</summary>
    CommentSending,
    /// <summary>Laden läuft (Leiste, „Aktualisieren“ wird „Abbrechen“); der bisherige Inhalt bleibt.</summary>
    Loading,
    /// <summary>Verknüpfungen als Baum statt Liste (issues.preview.links, #1279); gilt ab dem nächsten
    /// ShowDetails.</summary>
    LinksAsTree,
    /// <summary>Der Tracker kann Unteraufgaben anlegen und verknüpfen: Knöpfe über dem Baum.</summary>
    CanWriteLinks,
    /// <summary>issues.preview.development: Reiter „Entwicklung“ zeigen.</summary>
    Development,
    /// <summary>Zusammenfassen mit KI möglich (#2462: issues.aiSummary und ein eingerichteter KI-Anbieter):
    /// Eintrag im Kontextmenü.</summary>
    CanSummarize,
    /// <summary>Knopf „Zusammenfassen“ in der Werkzeugleiste (genug Kommentare, issues.aiSummary.minComments).
    /// </summary>
    SummaryButton,
    /// <summary>issues.preview.fields (#2434): Feldleiste im Reiter „Details“ zeigen.</summary>
    Fields,
    /// <summary>issues.preview.history (#2451): Reiter „Verlauf“ zeigen.</summary>
    History,
    /// <summary>issues.tags (#3803): Tags als farbige Chips in einer eigenen Zeile statt als Abzeichen.</summary>
    Tags,
    /// <summary>Tags nur zeigen: kein „×“ und kein „+“. Filtern geht weiter.</summary>
    TagsReadOnly,
    /// <summary>Ein Tag wird gerade gesetzt oder entfernt: „×“ und „+“ ruhen.</summary>
    TagsBusy);
  /// <summary>Zustand der Zusammenfassung (#2462).</summary>
  TAtlasIssueSummaryKind = (None, Running, Ready, Failed);
{$SCOPEDENUMS OFF}

  TAtlasIssueFlags = set of TAtlasIssueFlag;

  /// <summary>Gezeigte Zusammenfassung (#2462) über der Beschreibung.</summary>
  TAtlasIssueSummaryShown = record
    Kind: TAtlasIssueSummaryKind;
    /// <summary>Kennung des Issues, zu dem sie gehört; ein anderes Issue zeigt sie nicht.</summary>
    Key: string;
    Summary: TAtlasIssueSummary;
    /// <summary>Units der Zusammenfassung, die es im Projekt gibt (Links in den Editor).</summary>
    Units: TArray<TAtlasIssueSummaryUnit>;
    /// <summary>Das Issue hat sich seit der Zusammenfassung geändert.</summary>
    Stale: Boolean;
    /// <summary>Running: Anbieter und Modell; Failed: der Grund.</summary>
    Text: string;
  end;

  /// <summary>Gründe, warum der Benutzer etwas am gezeigten Issue nicht darf (#2437), als Tooltip; '' = frei.
  /// </summary>
  TAtlasIssueLocks = record
    /// <summary>„Beginnen“.</summary>
    Start: string;
    /// <summary>„Prüfen …“.</summary>
    Review: string;
    /// <summary>Issue bearbeiten: Checkliste.</summary>
    Edit: string;
    /// <summary>Kommentarfeld und „Senden“.</summary>
    Comment: string;
    /// <summary>„Anhängen …“ in Leiste und Kontextmenü.</summary>
    Attach: string;
    /// <summary>„Verknüpfen …“ über dem Baum.</summary>
    Links: string;
    /// <summary>„Unteraufgabe anlegen …“ über dem Baum.</summary>
    Subtask: string;
    /// <summary>Nichts gesperrt.</summary>
    class function None: TAtlasIssueLocks; static;
  end;

  /// <summary>Zustand des Frames zwischen den Aufrufen.</summary>
  TAtlasIssueViewState = record
    Details: TAtlasTrackerDetails;
    HasDetails: Boolean;
    /// <summary>Jetzt (UTC) für relative Zeiten.</summary>
    Now: TDateTime;
    CommentsExpanded: Boolean;
    CommentsOff: Boolean;
    /// <summary>„Stand vom …“ aus ShowDetails; '' = aktuell.</summary>
    Stale: string;
    /// <summary>Anker einer Meldung (#1271): Zeit des ersten neuen Kommentars (UTC); 0 = oben.</summary>
    Anchor: TDateTime;
    /// <summary>Anker, dessen Kommentar gefunden und hervorgehoben ist; gilt bis zum nächsten Laden. 0 = keiner.
    /// </summary>
    Revealed: TDateTime;
    /// <summary>Bildlauf, mit dem der Kommentar zu Revealed oben steht.</summary>
    RevealedAt: Integer;
    /// <summary>Zusammenfassung (#2462); Kind None ohne.</summary>
    Summary: TAtlasIssueSummaryShown;
    /// <summary>Was mangels Recht gesperrt ist (SetLocks).</summary>
    Locks: TAtlasIssueLocks;
    /// <summary>Stern des gezeigten Issues (SetStar).</summary>
    Star: TAtlasTrackerStarState;
    /// <summary>Anker des Kommentars, der hervorgehoben sein soll: der gesuchte, sonst der schon gefundene.</summary>
    function MarkedAnchor: TDateTime;
  end;

  /// <summary>Wünsche des Frames an die Steuerung; nil = nichts.</summary>
  TAtlasIssueViewEvents = record
    Back: TProc;
    Forward: TProc;
    Start: TProc;
    /// <summary>„Beenden …“ (#1266) für das gezeigte, aktuelle Issue.</summary>
    Finish: TProc;
    /// <summary>„Prüfen …“ (#2126) für das gezeigte Issue.</summary>
    Review: TProc;
    /// <summary>Kommentar senden (#1266); Ergebnis über CommentDone.</summary>
    Comment: TProc<string>;
    Browse: TProc;
    CopyKey: TProc;
    /// <summary>„Anhängen …“ für das gezeigte Issue (#1276).</summary>
    Attach: TProc;
    /// <summary>„★ Beobachten“ bzw. „★ Beobachtet“ (#2435): Stern des gezeigten Issues umschalten.</summary>
    Star: TProc;
    Refresh: TProc;
    Cancel: TProc;
    Fix: TProc<TAtlasIssueFix>;
    OpenLink: TProc<TAtlasTrackerLink>;
    OpenAttachment: TProc<TAtlasTrackerAttachment>;
    /// <summary>Link aus Beschreibung oder Kommentar bzw. Titel; die Steuerung prüft und öffnet.</summary>
    OpenUrl: TProc<string>;
    /// <summary>Adressen der Bilder, die geladen werden sollen (nach ShowDetails).</summary>
    Images: TProc<TArray<string>>;
    /// <summary>Fenster geschlossen bzw. Frame freigegeben: laufendes Laden abbrechen, offene Eingabe schließen.
    /// </summary>
    Hidden: TProc;
    /// <summary>Das Fenster selbst ist geschlossen (das X versteckt es nur), nicht bei einem Wechsel des
    /// Dock-Reiters.</summary>
    Closed: TProc;
    /// <summary>Fenster wieder zu sehen: nachholen, was Hidden abgebrochen hat.</summary>
    Shown: TProc;
    /// <summary>Kästchen Nummer N (ab 0, TAtlasChecklist) der Beschreibung angeklickt (#1273); nach dem
    /// Klick gemeldet.</summary>
    ToggleTask: TProc<Integer>;
    /// <summary>„Punkt hinzufügen …“ angeklickt (#1273); nach dem Klick gemeldet.</summary>
    AddTask: TProc;
    /// <summary>Wie ToggleTask im Textfeld mit diesem Namen (#3640).</summary>
    ToggleFieldTask: TProc<string, Integer>;
    /// <summary>Wie AddTask im Textfeld mit diesem Namen (#3640).</summary>
    AddFieldTask: TProc<string>;
    /// <summary>Wunsch zu den Tests der Checkliste (#2644): verknüpfen, lösen, springen, ausführen, abhaken; nach
    /// dem Klick gemeldet.</summary>
    TaskTest: TProc<TAtlasChecklistTestRequest>;
    /// <summary>„Unteraufgabe anlegen …“ bzw. „Verknüpfen …“ (#1279); Dialog und Senden in der Steuerung.
    /// </summary>
    CreateSubtask: TProc;
    AddLink: TProc;
    /// <summary>Reiter „Entwicklung“ wurde gewählt: suchen, wenn noch nicht geschehen.</summary>
    DevelopmentShown: TProc;
    /// <summary>Reiter „Verlauf“ wurde gewählt (#2451): laden, wenn noch nicht geschehen.</summary>
    HistoryShown: TProc;
    /// <summary>„Zusammenfassen“ bzw. „Neu zusammenfassen“ (#2462); nach dem Klick gemeldet.</summary>
    Summarize: TProc;
    /// <summary>Unit aus der Zusammenfassung im Editor öffnen (Pfad).</summary>
    OpenUnit: TProc<string>;
    /// <summary>Klick in der Tag-Zeile (#3803); nach dem Klick gemeldet.</summary>
    Tag: TProc<TAtlasIssueTagRequest>;
  end;

  /// <summary>Gezeigtes Textfeld des Issues (#3640).</summary>
  TAtlasIssueTextSection = record
    /// <summary>Name des Felds, zugleich die Überschrift.</summary>
    Name: string;
    /// <summary>Text (Markdown), nie leer.</summary>
    Text: string;
    /// <summary>Akzeptanzkriterien (issues.acceptanceFields): zählen im Kopf, die Kästchen lassen sich abhaken.
    /// </summary>
    Acceptance: Boolean;
  end;

  /// <summary>Entscheidungen der Ansicht „Atlas-Issue“ (Internals); die Steuerung setzt sie mit SetRules.</summary>
  IAtlasIssueViewRules = interface
    ['{946B8619-B5F0-41E9-833E-D994BF5BED7E}']
    /// <summary>Plaketten über der Beschreibung (Zustand, Fälligkeit, …).</summary>
    function Badges(const ADetails: TAtlasTrackerDetails): TArray<TAtlasIssueBadge>;
    /// <summary>Wie viele der ersten ACount Kommentare eingeklappt sind.</summary>
    function CollapsedComments(ACount: Integer; AExpanded: Boolean): Integer;
    /// <summary>Kommentar zum Anker (erster neuer, #1271); -1 ohne.</summary>
    function CommentAt(const AComments: TArray<TAtlasTrackerComment>; AAnchor: TDateTime): Integer;
    /// <summary>Kommentar AComment ist neu gegenüber dem Anker (mit Spielraum).</summary>
    function IsNew(const AComment: TAtlasTrackerComment; AAnchor: TDateTime): Boolean;
    /// <summary>Adresse eines Bilds im Text, aufgelöst gegen das Issue.</summary>
    function ImageUrl(const ADetails: TAtlasTrackerDetails; const AUrl: string): string;
    /// <summary>Markdown in Abschnitte (Text, Code, Bild) zerlegen.</summary>
    function Segments(const AText: string; ATasks: TAtlasMarkdownTasks): TArray<TAtlasMarkdownSegment>;
    /// <summary>Ziel eines Checklistenpunkts im Text: Nummer des Punkts; False für andere Ziele.</summary>
    function TaskIndexOf(const ATarget: string; out AIndex: Integer): Boolean;
    /// <summary>ASegments mit den Marken der Tests hinter den Punkten der Checkliste (#2644); ANoTest steht an
    /// Punkten ohne Test.</summary>
    function TaskTests(const ASegments: TArray<TAtlasMarkdownSegment>; const AReport: TAtlasChecklistTestsReport;
      const ANoTest: string): TArray<TAtlasMarkdownSegment>;
    /// <summary>Marke eines Tests (#2644) zum Ziel ATarget; False für andere Ziele.</summary>
    function TestMarkOf(const ATarget: string; out AMark: TAtlasChecklistTestMark): Boolean;
    /// <summary>Ist ATarget das Ziel einer verlinkten Issue-Kennung im Text (#2645)?</summary>
    function IsIssueLink(const ATarget: string): Boolean;
    /// <summary>Adresse des Issues AKey im Tracker des aktuellen Projekts, für Links „issue:312“ im Text (#1123);
    /// '' ohne Tracker.</summary>
    function IssueUrl(const AKey: string): string;
    /// <summary>Fortschritt der Checklisten in AText.</summary>
    function ChecklistProgress(const AText: string): TAtlasChecklistProgress;
    /// <summary>Textfelder von ADetails (#3640), die als eigene Abschnitte erscheinen, in der Reihenfolge des
    /// Trackers; ohne leere und ausgeblendete, mit issues.preview.textFields aus keine.</summary>
    function TextFields(const ADetails: TAtlasTrackerDetails): TArray<TAtlasIssueTextSection>;
    /// <summary>Verknüpfungen nach Art gruppiert, in der Reihenfolge der Ansicht.</summary>
    function LinkGroups(const ALinks: TArray<TAtlasTrackerLink>): TArray<TAtlasTrackerLinkGroup>;
    /// <summary>Symbol der Zeile einer Verknüpfung.</summary>
    function LinkMark(const ALink: TAtlasTrackerLink): TAtlasTrackerLinkMark;
    /// <summary>Fortschritt der Unteraufgaben („2/5“).</summary>
    function LinkProgressText(ADone, ATotal: Integer): string;
    /// <summary>Zusammenfassung mit KI als Kommentartext.</summary>
    function SummaryAsComment(const ASummary: TAtlasIssueSummary; const AHeads: TAtlasIssueSummaryHeads): string;
    /// <summary>Zeichen zum Namen AName einer Reaktion (#2457); unbekannt = AName.</summary>
    function ReactionSymbol(const AName: string): string;
    /// <summary>Personen einer Reaktion für den Tooltip; '' ohne.</summary>
    function ReactionHint(const AReaction: TAtlasTrackerReaction): string;
    /// <summary>Entscheidungen des Kommentarfelds im Fenster.</summary>
    function Comment: IAtlasCommentRules;
  end;

  /// <summary>Checkliste der Beschreibung im Fenster „Atlas-Issue“.</summary>
  IAtlasIssueChecklistView = interface
    ['{70A347C8-B0DA-4C6A-84A5-7ADB3DECDDC3}']
    /// <summary>Tests zu den Punkten (#2644) zeigen; die Bildlaufposition bleibt.</summary>
    procedure ShowTests(const AShown: TAtlasChecklistTestsShown);
    /// <summary>Zur Checkliste blättern, sobald sie zu sehen ist.</summary>
    procedure Reveal;
    /// <summary>Zu den Akzeptanzkriterien (#3640) blättern, sobald sie zu sehen sind.</summary>
    procedure RevealAcceptance;
  end;

  /// <summary>Teilansichten des Fensters; nil = gibt es (noch) nicht.</summary>
  TAtlasIssueViewParts = record
    /// <summary>Checkliste der Beschreibung.</summary>
    Checklist: IAtlasIssueChecklistView;
    /// <summary>Inhalt des Reiters „Entwicklung“.</summary>
    Development: IAtlasIssueDevelopmentView;
    /// <summary>Feldleiste im Reiter „Details“ (#2434).</summary>
    Fields: IAtlasIssueFieldsView;
    /// <summary>Inhalt des Reiters „Verlauf“ (#2451).</summary>
    History: IAtlasIssueHistoryView;
    /// <summary>Stimmen im Kopf und Reaktionen unter den Kommentaren (#2457).</summary>
    Reactions: IAtlasIssueReactionsView;
  end;

  /// <summary>Inhalt des Fensters „Atlas-Issue“.</summary>
  IAtlasIssueView = interface
    ['{AD7CEE61-E9F5-413D-821B-1C026EC28432}']
    /// <summary>Hinweis „kein Issue“ statt Inhalt.</summary>
    procedure ShowEmpty;
    /// <summary>Issue zeigen; AStale: „Stand vom …“ ('' = aktuell); ACommentsOff: Kommentare nicht abgefragt.</summary>
    procedure ShowDetails(const ADetails: TAtlasTrackerDetails; ANow: TDateTime; const AStale: string;
      ACommentsOff: Boolean);
    /// <summary>Am Kommentar zu AAnchor (UTC) öffnen; 0 = oben.</summary>
    procedure SetAnchor(AAnchor: TDateTime);
    /// <summary>Meldung bzw. Hinweis über dem Inhalt mit Knopf zum Beheben (None: ohne Knopf).</summary>
    procedure ShowError(const AText: string; AFix: TAtlasIssueFix);
    /// <summary>Geladenes Bild zu AUrl zeigen; False, wenn es nicht lesbar ist (bleibt ein Link).</summary>
    function SetImage(const AUrl: string; const AData: TBytes): Boolean;
    /// <summary>Knöpfe ◀/▶ des Verlaufs freigeben bzw. sperren.</summary>
    procedure SetHistory(ACanBack, ACanForward: Boolean);
    /// <summary>KI-Zusammenfassung AShown merken und, wenn ein Issue gezeigt wird, an ihrer Stelle zeigen.</summary>
    procedure ShowSummary(const AShown: TAtlasIssueSummaryShown);
    /// <summary>Kommentar gesendet: Feld leeren, sonst AError zeigen.</summary>
    procedure CommentDone(const AError: string);
    /// <summary>Kommentarfeld an AAssist binden (nil = schlichtes Feld); ein gebundenes Feld beginnt leer. AAudience
    /// ist die Auswahl, wer den Kommentar sieht (#2436); nil = der Tracker kennt keine Sichtbarkeit.</summary>
    procedure BindComment(const AAssist: IAtlasCommentAssist; const AAudience: IAtlasAudienceChoice);
    /// <summary>ADraft als eigenen Absatz hinter den Text im Kommentarfeld setzen (#3336), auch solange das Issue noch
    /// lädt; gesendet wird erst mit „Senden“.</summary>
    procedure AddCommentDraft(const ADraft: string);
    /// <summary>Im Kommentarfeld steht noch Text.</summary>
    function HasCommentText: Boolean;
    /// <summary>Am gezeigten Issue den Text des Textfelds AField (#3640), mit '' den der Beschreibung, durch AText
    /// ersetzen; die Bildlaufposition bleibt.</summary>
    procedure ReplaceText(const AField, AText: string);
    /// <summary>Teilansichten; sie gehören dem Fenster und gelten, solange es den Inhalt gibt.</summary>
    function Parts: TAtlasIssueViewParts;
    /// <summary>Schalter AFlag setzen bzw. löschen.</summary>
    procedure SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
    /// <summary>Sperren mangels Recht (#2437) setzen bzw. lösen, auch solange das Issue gezeigt wird: Der Inhalt bleibt
    /// stehen (kein Neubau, auch nicht in einem laufenden Klick). Vor ShowDetails eines anderen Issues dessen Sperren
    /// setzen; ShowEmpty löst alle.</summary>
    procedure SetLocks(const ALocks: TAtlasIssueLocks);
    /// <summary>Stern des gezeigten Issues (#2435), auch solange es gezeigt wird; vor ShowDetails eines anderen Issues
    /// dessen Stern setzen. Ohne Available fehlt der Knopf.</summary>
    procedure SetStar(const AStar: TAtlasTrackerStarState);
    /// <summary>Entscheidungen der Ansicht; vor dem ersten ShowDetails.</summary>
    procedure SetRules(const ARules: IAtlasIssueViewRules);
    /// <summary>Gewählter Reiter; Details, solange der gewählte abgeschaltet ist.</summary>
    function ActiveTab: TAtlasIssueTab;
    /// <summary>Reiter ATab wählen; ein abgeschalteter lässt sich nicht wählen.</summary>
    procedure SelectTab(ATab: TAtlasIssueTab);
    /// <summary>Lesezugriff für State.</summary>
    function GetState: TAtlasIssueViewState;
    /// <summary>Lesezugriff für Flags.</summary>
    function GetFlags: TAtlasIssueFlags;
    /// <summary>Lesezugriff für Events.</summary>
    function GetEvents: TAtlasIssueViewEvents;
    /// <summary>Schreibzugriff für Events.</summary>
    procedure SetEvents(const AEvents: TAtlasIssueViewEvents);
    /// <summary>Gezeigtes Issue und Stand der Ansicht.</summary>
    property State: TAtlasIssueViewState read GetState;
    /// <summary>Gesetzte Schalter.</summary>
    property Flags: TAtlasIssueFlags read GetFlags;
    /// <summary>Ereignisse der Ansicht.</summary>
    property Events: TAtlasIssueViewEvents read GetEvents write SetEvents;
  end;

  /// <summary>Dockfenster „Atlas-Issue“; sein Inhalt entsteht mit dem Fenster (auch beim Laden des Desktops).
  /// </summary>
  IAtlasIssueWindow = interface
    ['{6086B664-275A-4321-9312-E8EC49AC6956}']
    /// <summary>Fenster früh anmelden; AOnView bekommt jeden neu angelegten Inhalt (Farben und Schrift gesetzt).
    /// Maustasten Zurück/Vor über dem Fenster rufen Events.Back bzw. Events.Forward.</summary>
    procedure Prepare(const AOnView: TProc<IAtlasIssueView>);
    /// <summary>Abmelden; danach kommt kein Inhalt mehr an.</summary>
    procedure Release;
    /// <summary>Fenster zeigen (legt es an); nil, wenn das nicht geht.</summary>
    function Show: IAtlasIssueView;
    /// <summary>Inhalt, falls das Fenster existiert; sonst nil.</summary>
    function Existing: IAtlasIssueView;
    /// <summary>Ist das Fenster offen, auch hinter einem anderen Reiter? Nach dem Schließen besteht sein Inhalt
    /// weiter.</summary>
    function IsOpen: Boolean;
  end;

implementation

{ TAtlasIssueLocks }

class function TAtlasIssueLocks.None: TAtlasIssueLocks;
begin
  Result := Default(TAtlasIssueLocks);
end;

{ TAtlasIssueViewState }

function TAtlasIssueViewState.MarkedAnchor: TDateTime;
begin
  Result := Anchor;
  if Result = 0 then
  begin
    Result := Revealed;
  end;
end;

end.
