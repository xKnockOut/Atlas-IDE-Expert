/// <summary>Entscheidungen des Hover-Tooltips als Vertrag: Verlauf und Regeln für Editor und Fenster.</summary>
/// <remarks>
/// Entscheidungen des Hover-Tooltips als Vertrag (#3093): Fenster und Editor-Anbindung (Hover.Hosting.*) kennen nur
/// diese Typen und Interfaces. Die Logik ohne Fenster (TAtlasHoverPlan, TAtlasHoverKeys, TAtlasHoverHistory,
/// TAtlasIdeHelpInsight) reicht Atlas.IDE.Editor.Hover.Providers.Rules hindurch; die Komposition setzt sie ein.
/// </remarks>
unit Atlas.IDE.Editor.Hover.Contract.Rules;

interface

uses
  System.Classes,
  System.JSON,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.Plugin.Hover.Contract.DebugValue;

type
  {$SCOPEDENUMS ON}
  /// <summary>Folge eines Klicks: nichts zu zeigen, schon angezeigt, Inhalt holen.</summary>
  TAtlasHoverOpenStep = (None, Shown, Fetch);

  /// <summary>Eintrag der Pfadzeile: Index im Verlauf, -1 für "…".</summary>
  TAtlasHoverPathItem = record
    Index: Integer;
    Caption: string;
  end;

  /// <summary>Aktion unter einem Problem im Tooltip (#621). Related: Sprung zu einer weiteren Stelle (#896),
  /// ShowGraph: Unit-Beziehungen zeigen (#896), Explain: Erklärung im Dialog, DocWiki: Seite im Browser (#54),
  /// Example: Beschreibung und Beispiel auf- bzw. zuklappen (#145), Compare: erwartet und erhalten eines
  /// fehlgeschlagenen Tests vergleichen (#1779), ShowPath: den Weg zu einem Datenflussbefund im Editor zeigen
  /// (#2574), ReportFalseAlarm: Minimalfall des Befunds im Dialog zeigen (#2604).</summary>
  TAtlasHoverProblemAction = (RemoveUses, RemoveAllUses, MoveUses, Fix, SuppressLine, Configure, Related, ShowGraph,
    Explain, DocWiki, Example, Compare, ShowPath, ReportFalseAlarm);

  /// <summary>Kennungen der Aktionen unter einem Problem, wie sie IAtlasHoverRules.ProblemActionTag liefert und die
  /// Komposition auswertet; uses.*, rule.fix und rule.suppressLine heißen wie die Code-Aktionen des Servers.</summary>
  TAtlasHoverActionTags = record
  public const
    cRemoveUses = 'uses.remove';
    cRemoveAllUses = 'uses.removeAll';
    cMoveUses = 'uses.move';
    cFix = 'rule.fix';
    cSuppressLine = 'rule.suppressLine';
    cConfigure = 'rule.configure';
    /// <summary>Davor; dahinter folgt die Stelle in Problem.Related (#896).</summary>
    cRelated = 'related:';
    cShowGraph = 'cycle.showGraph';
    cExplain = 'problem.explain';
    cCompare = 'test.compare';
    cShowPath = 'path.show';
    cReportFalseAlarm = 'rule.reportFalseAlarm';
  end;

  /// <summary>Woher Strg+C im Tooltip den Text nimmt.</summary>
  TAtlasHoverCopySource = (
    /// <summary>Markierter Doku-Text (#654).</summary>
    Selection,
    /// <summary>Gezeigte Liste der published-Mitglieder (#110).</summary>
    Members,
    /// <summary>Deklaration.</summary>
    Declaration);

  /// <summary>Was der Bezeichner unter der Maus mit den Zeitgebern macht.</summary>
  TAtlasHoverTrack = (
    /// <summary>Kein Bezeichner: Warten verwerfen, offenen Tooltip verzögert schließen.</summary>
    Leave,
    /// <summary>Derselbe wie im offenen Tooltip: offen lassen.</summary>
    Stay,
    /// <summary>Neuer Bezeichner: Anzeigen neu abwarten, offenen Tooltip verzögert schließen.</summary>
    Restart,
    /// <summary>Derselbe, auf den schon gewartet wird: nichts ändern.</summary>
    Wait);

  /// <summary>Ergebnis des Zeitgebers zum Schließen.</summary>
  TAtlasHoverHideStep = (
    /// <summary>Schließen.</summary>
    Close,
    /// <summary>Angeheftet: offen lassen, nicht weiter prüfen.</summary>
    KeepPinned,
    /// <summary>Maus über dem Tooltip: offen lassen und später wieder prüfen.</summary>
    Recheck);

  /// <summary>Befehl einer Taste im offenen Tooltip.</summary>
  TAtlasHoverKeyCommand = (None, Close, Back, Navigate, Usages, Help, Copy, NextAction, PreviousAction, ApplyFix,
    ActivateAction, DebugUp, DebugDown, DebugExpand, DebugCollapse);

  /// <summary>Zustand des Tooltips, den die Tastenauswahl braucht.</summary>
  TAtlasHoverKeyState = record
    /// <summary>Tooltip sichtbar.</summary>
    Shown: Boolean;
    /// <summary>Angeheftet (#588).</summary>
    Pinned: Boolean;
    /// <summary>Verlauf hat einen vorigen Typ.</summary>
    CanGoBack: Boolean;
    /// <summary>Maus steht über dem Tooltip.</summary>
    MouseOverTip: Boolean;
    /// <summary>Doku-Text markiert (#654).</summary>
    HasSelection: Boolean;
    /// <summary>Ein Befund hat eine Korrektur (#909).</summary>
    HasFix: Boolean;
    /// <summary>Unter einem Befund stehen Aktionen (#909).</summary>
    HasProblemActions: Boolean;
    /// <summary>Eine Aktion unter einem Befund ist markiert.</summary>
    ProblemActionMarked: Boolean;
    /// <summary>Der Wert im Debugger lässt sich aufklappen (#895).</summary>
    DebugExpandable: Boolean;
    /// <summary>Der gezeigte Typ hat einen Fundort.</summary>
    HasLocation: Boolean;
    /// <summary>Der gezeigte Typ hat eine Hilfeseite.</summary>
    HasHelp: Boolean;
  end;

  {$SCOPEDENUMS OFF}

  /// <summary>Verlauf im Tooltip (#588, TAtlasHoverHistory).</summary>
  IAtlasHoverHistory = interface
    ['{CF2B8B1A-CC70-47D3-92B9-7EE49CC56C9F}']
    /// <summary>Lesezugriff für Current.</summary>
    function GetCurrent: TAtlasHoverData;
    /// <summary>Lesezugriff für Count.</summary>
    function GetCount: Integer;
    /// <summary>Lesezugriff für Pinned.</summary>
    function GetPinned: Boolean;
    /// <summary>Schreibzugriff für Pinned.</summary>
    procedure SetPinned(AValue: Boolean);
    /// <summary>Lesezugriff für Stamp.</summary>
    function GetStamp: Integer;
    /// <summary>Neuer Tooltip (Kurzform, nicht angeheftet).</summary>
    procedure Start(const AData: TAtlasHoverData);
    /// <summary>Leert den Verlauf und löst das Anheften.</summary>
    procedure Clear;
    /// <summary>Klick auf den Typ ARef: None ohne Verlauf oder Fundort; Shown bei demselben Typ; Fetch heftet an,
    /// der Aufrufer holt den Inhalt und ruft FinishOpen mit dem jetzigen Stamp.</summary>
    function BeginOpen(const ARef: TAtlasHoverTypeRef): TAtlasHoverOpenStep;
    /// <summary>Hängt den geholten Inhalt AData zu ARef an; False, wenn sich der Verlauf seit AStamp geändert hat.
    /// </summary>
    function FinishOpen(const ARef: TAtlasHoverTypeRef; const AData: TAtlasHoverData; AStamp: Integer): Boolean;
    /// <summary>Einen Schritt zurück; False am Anfang.</summary>
    function Back: Boolean;
    /// <summary>Springt auf den Eintrag AIndex; spätere Einträge fallen weg.</summary>
    function JumpTo(AIndex: Integer): Boolean;
    /// <summary>Gibt es einen Schritt zurück (mehr als ein Eintrag)?</summary>
    function CanGoBack: Boolean;
    /// <summary>Einträge der Pfadzeile.</summary>
    function Path: TArray<TAtlasHoverPathItem>;
    /// <summary>Gezeigter Inhalt, der letzte Eintrag; leer ohne.</summary>
    property Current: TAtlasHoverData read GetCurrent;
    /// <summary>Zahl der Einträge.</summary>
    property Count: Integer read GetCount;
    /// <summary>Ist der Tooltip angeheftet?</summary>
    property Pinned: Boolean read GetPinned write SetPinned;
    /// <summary>Zählt jede Änderung der Einträge.</summary>
    property Stamp: Integer read GetStamp;
  end;

  /// <summary>Entscheidungen zum Ausblenden von Help Insight (TAtlasIdeHelpInsight).</summary>
  IAtlasHelpInsightRules = interface
    ['{95486C14-D3BC-4F2E-823E-E6C4CCEF3209}']
    /// <summary>Fensterklasse von Help Insight der IDE.</summary>
    function HelpInsightClass: string;
    /// <summary>Ist AWindowClass das Help-Insight-Fenster?</summary>
    function IsHelpInsightWindow(const AWindowClass: string): Boolean;
    /// <summary>Help Insight ausblenden?</summary>
    function HidesHelpInsight(const AWindowClass: string; AOwnTooltip, AHandlesFile: Boolean): Boolean;
    /// <summary>Datei, nach der entschieden wird: unter der Maus, sonst der oberste Editor.</summary>
    function HelpInsightFile(const AMouseFile, ATopFile: string): string;
    /// <summary>Melden, dass Help Insight in einer Sitzung mit Atlas-Tooltip nie erschien?</summary>
    function HelpInsightUnseen(AHooked, AHovered, ASeen: Boolean): Boolean;
  end;

  /// <summary>Entscheidungen des Tooltips ohne Fenster: Antwort des Servers, Wort und Schlüssel unter der Maus,
  /// Inhalt, Aktionen, Tasten und Zeitgeber (TAtlasHoverPlan, TAtlasHoverKeys).</summary>
  IAtlasHoverRules = interface(IAtlasHelpInsightRules)
    ['{93E059CC-2B54-4F51-B475-EB9D205B9CA8}']
    /// <summary>Inhalt aus der Hover-Antwort AResponse (TLspSession.HoverResponseAt), die danach freigegeben ist;
    /// leer mit nil. Auch aus Hintergrund-Threads.</summary>
    function ReadResponse(AResponse: TJSONValue): TAtlasHoverData;
    /// <summary>Bezeichner an AIndex (0-basiert) in AText: Anfang und Ende (exklusiv).</summary>
    function WordAt(const AText: string; AIndex: Integer; out AStart, AStop: Integer): Boolean;
    /// <summary>Schlüssel des Bezeichners ab AStart in Zeile ALine (1-basiert).</summary>
    function WordKey(const AFileName: string; ALine, AStart: Integer): string;
    /// <summary>Schlüssel eines Problems ohne Bezeichner an AIndex in Zeile ALine.</summary>
    function ProblemKey(const AFileName: string; ALine, AIndex: Integer): string;
    /// <summary>Hat der Tooltip etwas zu zeigen?</summary>
    function HasContent(AFound: Boolean; AProblemCount: Integer; ADebugVisible: Boolean): Boolean;
    /// <summary>Neu zugewiesen (#712) zeigen?</summary>
    function ShowsReassigned(AEnabled: Boolean; const ATargets, AReassignedTarget: string): Boolean;
    /// <summary>Typ der Deklaration, dann seine Vorfahren (#835).</summary>
    function TypeChain(const AData: TAtlasHoverData): TArray<string>;
    /// <summary>Schlüssel für einmal Visualisieren je Wert und Typ (#835).</summary>
    function VisualizeKey(const AValue: TAtlasDebugValue; const ADeclaration: string): string;
    /// <summary>Gescheiterte Auswertung ohne Erklärung (#840)?</summary>
    function NeedsExplanation(const AValue: TAtlasDebugValue): Boolean;
    /// <summary>Wert, auf den die Aktionen wirken (#895).</summary>
    function Subject(const AValue: TAtlasDebugValue; ARow: Integer): TAtlasDebugValue;
    /// <summary>Kennung des aufzuklappenden Beispiels (#145): AId des Katalogeintrags, ohne Eintrag die Regel.
    /// </summary>
    function ExampleId(const ARule, AId: string): string;
    /// <summary>Quelle für Strg+C.</summary>
    function CopySource(AHasSelection: Boolean; AMemberCount: Integer): TAtlasHoverCopySource;
    /// <summary>Kennung der Code-Aktion unter einem Problem (#621, #896).</summary>
    function ProblemActionTag(AAction: TAtlasHoverProblemAction; AItem: Integer): string;
    /// <summary>Öffnet der Tooltip den Link (#654)?</summary>
    function OpensUrl(const AUrl: string): Boolean;
    /// <summary>Befehl der Taste AKey mit AShift; None, wenn der Tooltip sie nicht nimmt.</summary>
    function KeyCommand(AKey: Word; AShift: TShiftState; const AState: TAtlasHoverKeyState): TAtlasHoverKeyCommand;
    /// <summary>Umschalt, Strg oder Alt allein?</summary>
    function IsModifier(AKey: Word): Boolean;
    /// <summary>Schließt die Taste den Tooltip nach der Verarbeitung?</summary>
    function ClosesAfter(AKey: Word; AWanted, APinned: Boolean): Boolean;
    /// <summary>Zeitgeber nach dem Schlüssel unter der Maus.</summary>
    function Track(const AKey, AShownKey, AWaitingKey: string): TAtlasHoverTrack;
    /// <summary>Zeitgeber zum Schließen.</summary>
    function HideStep(AShown, APinned, AMouseOverTip, AAppActive: Boolean): TAtlasHoverHideStep;
    /// <summary>Neuer, leerer Verlauf.</summary>
    function NewHistory: IAtlasHoverHistory;
  end;

implementation

end.
