/// <summary>Vertrag des Ereignisprotokolls: Einträge, Filter, Farben, Sprungziele, IAtlasEventLog und Logik.</summary>
/// <remarks>
/// Vertrag des Ereignisprotokolls (#580) für das Hosting (#3093): Einträge, Filter, Farben, Sprungziele,
/// IAtlasEventLog (umgesetzt in TAtlasEventLog, Atlas.IDE.Debugger.Debug.Internals.EventLog) und die Logik
/// TAtlasDebugEventLogLogic.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.EventLog;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Debugger.Debug.Contract.Logpoint;

{$SCOPEDENUMS ON}

type
  /// <summary>Art eines Eintrags; Log = Zeile aus einer mitgelesenen Logdatei (#4002).</summary>
  TAtlasEventKind = (Output, Breakpoint, Module, Thread, Process, Logpoint, Log, Other);

  /// <summary>Art eines Sprungziels.</summary>
  TAtlasEventJumpKind = (None, FileLine, Symbol);

  TAtlasEventKinds = set of TAtlasEventKind;

const
  /// <summary>Alle Arten (Filter ohne Einschränkung).</summary>
  cAtlasEventAllKinds = [Low(TAtlasEventKind)..High(TAtlasEventKind)];

type
  /// <summary>Ein Eintrag des Protokolls.</summary>
  TAtlasEventEntry = record
    /// <summary>Millisekunden seit dem Start der Sitzung.</summary>
    ElapsedMs: Int64;
    Kind: TAtlasEventKind;
    /// <summary>Thread-Kennung als Text; '' ohne.</summary>
    Thread: string;
    Text: string;
    /// <summary>Eintrag mit der Zeit seit Sitzungsbeginn AElapsedMs, Art, Thread und Text.</summary>
    class function Create(AElapsedMs: Int64; AKind: TAtlasEventKind; const AThread, AText: string): TAtlasEventEntry;
      static;
  end;

  /// <summary>Filter des Fensters: Text (Teilstring oder /regulärer Ausdruck/) und Arten.</summary>
  TAtlasEventFilter = record
    /// <summary>Filtertext wie eingegeben: Wörter oder "/Ausdruck/".</summary>
    Text: string;
    Kinds: TAtlasEventKinds;
    /// <summary>Filter auf Text AText ('' = jeder) und die Arten AKinds.</summary>
    class function Create(const AText: string; AKinds: TAtlasEventKinds): TAtlasEventFilter; static;
  end;

  /// <summary>Farbe der Einträge, deren Text auf Pattern passt.</summary>
  TAtlasEventColorRule = record
    Pattern: string;
    /// <summary>Farbe wie TColor: $00BBGGRR (TAtlasColor).</summary>
    Color: Cardinal;
  end;

  /// <summary>Farben nach Muster; Vorgabe cDefaultEventLogColors (Atlas.Plugin.Settings.Values.Debug).</summary>
  TAtlasEventColors = record
    Rules: TArray<TAtlasEventColorRule>;
  end;

  /// <summary>Sprungziel im Text eines Eintrags: Datei und Zeile oder ein Symbol.</summary>
  TAtlasEventJump = record
    Kind: TAtlasEventJumpKind;
    /// <summary>Datei wie in der Zeile (relativ oder vollständig).</summary>
    FileName: string;
    /// <summary>Zeile ab 1.</summary>
    Line: Integer;
    /// <summary>Bei Symbol: "Unit.Routine" bzw. "Klasse.Methode".</summary>
    Symbol: string;
  end;

  /// <summary>Was mit einer Zeile beim Zusammenführen der Logpunkte geschieht: so eintragen, als Logpunkt
  /// eintragen (Text ersetzt), weglassen (wartet auf ihren Wert bzw. gehört zu einem Logpunkt).</summary>
  TAtlasLogpointStep = (Keep, Merged, Drop);

  /// <summary>Was ein Takt des Zeitgebers mit dem Fenster tut: anhalten, weiter warten oder das Fenster füllen und
  /// weiter warten.</summary>
  TAtlasEventLogRefresh = (Stop, Wait, Fill);

  /// <summary>Einträge des Ereignisprotokolls, höchstens Limit; ältere fallen heraus.</summary>
  IAtlasEventLog = interface
    /// <summary>Lesezugriff für Items.</summary>
    ['{E25A9C47-81F3-4D0B-A6E9-3B7C2D58F104}']
    function GetItem(AIndex: Integer): TAtlasEventEntry;
    /// <summary>Hängt AEntry an; ist die Höchstzahl erreicht, fällt vorher ein Zehntel der ältesten Einträge
    /// weg.</summary>
    procedure Add(const AEntry: TAtlasEventEntry);
    /// <summary>Leert das Protokoll.</summary>
    procedure Clear;
    /// <summary>Anzahl der Einträge.</summary>
    function Count: Integer;
    /// <summary>Wegen Limit verworfene Einträge seit Clear.</summary>
    function Dropped: Integer;
    /// <summary>Heutiger Index des Eintrags, der bei ADropped verworfenen Einträgen an AIndex stand; -1, wenn er selbst
    /// weggefallen ist.</summary>
    function IndexNow(AIndex, ADropped: Integer): Integer;
    /// <summary>Indizes der Einträge, die AFilter erfüllen, in Reihenfolge; alle bei ungültigem Ausdruck.</summary>
    function Filter(const AFilter: TAtlasEventFilter): TArray<Integer>;
    /// <summary>Alle Einträge als Text: Zeit, Art, Thread, Text durch Tabulator getrennt, Zeilen mit CRLF.</summary>
    function ToText: string;
    /// <summary>Die letzten AMax Einträge wie in ToText, ohne Zeilenende, älteste zuerst (Debug-Notiz #582).
    /// </summary>
    function LastLines(AMax: Integer): TArray<string>;
    /// <summary>Eintrag AIndex (ab 0, ältester zuerst).</summary>
    property Items[AIndex: Integer]: TAtlasEventEntry read GetItem; default;
  end;

  /// <summary>Neues, leeres Protokoll mit der Vorgabe für das Limit.</summary>
  TAtlasEventLogFactory = reference to function: IAtlasEventLog;

  /// <summary>Art einer Zeile aus dem Ereignisprotokoll der IDE; AText ohne Präfix und angehängten Prozess,
  /// AThread die Thread-Kennung ('' ohne).</summary>
  TAtlasEventLogClassify = reference to function(const ALine: string; out AText, AThread: string): TAtlasEventKind;

  /// <summary>Liest "Muster=Farbe; …"; Farbe "#RRGGBB" oder red/rot, yellow/gelb, green/grün, blue/blau, orange,
  /// gray/grau. Ungültige Einträge fallen weg.</summary>
  TAtlasEventColorsParse = reference to function(const AText: string): TAtlasEventColors;

  /// <summary>Farbe des ersten Musters, das in AText vorkommt (Groß-/Kleinschreibung egal).</summary>
  TAtlasEventColorsTryColorOf = reference to function(const AColors: TAtlasEventColors; const AText: string;
    out AColor: Cardinal): Boolean;

  /// <summary>Zeit relativ zum Start, z. B. "0:12.345" bzw. "1:02:03.004".</summary>
  TAtlasEventEntryTimeText = reference to function(const AEntry: TAtlasEventEntry): string;

  /// <summary>Lässt sich der Ausdruck übersetzen? Ohne Ausdruck immer True.</summary>
  TAtlasEventFilterValid = reference to function(const AFilter: TAtlasEventFilter): Boolean;

  /// <summary>Erstes Sprungziel in AText; Datei mit Zeile vor Symbol.</summary>
  TAtlasEventJumpFind = reference to function(const AText: string): TAtlasEventJump;

  /// <summary>Module, Threads und Prozess meldet der Notifier (AWatching); aus dem Fenster dann nicht.</summary>
  TAtlasEventLogFlowSkipFromWindow = reference to function(AWatching: Boolean; AKind: TAtlasEventKind): Boolean;

  /// <summary>Symbol zu ASymbol ("Unit.Routine", "Klasse.Methode") unter ACandidates: gleicher Name mit Datei;
  /// passt der ganze Name am Ende, gewinnt der letzte solche, sonst der erste.</summary>
  TAtlasEventLogFlowFindSymbol = reference to function(const ACandidates: TArray<TAtlasSymbol>; const ASymbol: string;
    out AFound: TAtlasSymbol): Boolean;

  /// <summary>Kurzname, nach dem der Server gefragt wird: alles nach dem letzten Punkt.</summary>
  TAtlasEventLogFlowSymbolName = reference to function(const ASymbol: string): string;

  /// <summary>Millisekunden seit AStartTick; 0 ohne Start.</summary>
  TAtlasEventLogFlowElapsed = reference to function(AStartTick, ANow: UInt64): Int64;

  /// <summary>Vorschlag beim Speichern: Projektname ohne Endung, dann „-events.txt“.</summary>
  TAtlasEventLogFlowSaveName = reference to function(const AProject: string): string;

  /// <summary>Nächster Schritt für das Fenster: ADirty = Einträge noch nicht gezeigt, AHasFrame = Fenster angelegt,
  /// AVisible = zu sehen, ARunning = Sitzung oder ein Leser läuft noch.</summary>
  TAtlasEventLogFlowRefreshStep = reference to function(ADirty, AHasFrame, AVisible,
    ARunning: Boolean): TAtlasEventLogRefresh;

  /// <summary>Braucht es einen neuen Zusammenführer für das Präfix APrefix?</summary>
  TAtlasEventLogFlowNeedsMerger = reference to function(const AMerger: IAtlasLogpointMerger;
    const APrefix: string): Boolean;

  /// <summary>Zeile AText der Art AKind an AMerger geben; nur Haltepunktzeilen, außer eine Meldung wartet auf
  /// ihren Wert. Bei Merged steht der Logpunkt in AOutput.</summary>
  TAtlasEventLogFlowLogpointStep = reference to function(const AMerger: IAtlasLogpointMerger; AKind: TAtlasEventKind;
    const AText: string; out AOutput: string): TAtlasLogpointStep;

  /// <summary>Logik des Ereignisprotokolls für das Hosting.</summary>
  TAtlasDebugEventLogLogic = record
    /// <summary>Neues Protokoll (TAtlasEventLog).</summary>
    NewEventLog: TAtlasEventLogFactory;
    /// <summary>Art einer Zeile aus dem Ereignisprotokoll der IDE; AText ohne Präfix und angehängten Prozess,
    /// AThread die Thread-Kennung ('' ohne).</summary>
    EventClassify: TAtlasEventLogClassify;
    /// <summary>Liest "Muster=Farbe; …"; Farbe "#RRGGBB" oder red/rot, yellow/gelb, green/grün, blue/blau, orange,
    /// gray/grau. Ungültige Einträge fallen weg.</summary>
    EventColorsParse: TAtlasEventColorsParse;
    /// <summary>Farbe des ersten Musters, das in AText vorkommt (Groß-/Kleinschreibung egal).</summary>
    EventColorOf: TAtlasEventColorsTryColorOf;
    /// <summary>Zeit relativ zum Start, z. B. "0:12.345" bzw. "1:02:03.004".</summary>
    EventTimeText: TAtlasEventEntryTimeText;
    /// <summary>Lässt sich der Ausdruck übersetzen? Ohne Ausdruck immer True.</summary>
    EventFilterValid: TAtlasEventFilterValid;
    /// <summary>Erstes Sprungziel in AText; Datei mit Zeile vor Symbol.</summary>
    EventJumpFind: TAtlasEventJumpFind;
    /// <summary>Module, Threads und Prozess meldet der Notifier (AWatching); aus dem Fenster dann nicht.</summary>
    EventSkipFromWindow: TAtlasEventLogFlowSkipFromWindow;
    /// <summary>Symbol zu ASymbol ("Unit.Routine", "Klasse.Methode") unter ACandidates: gleicher Name mit Datei;
    /// passt der ganze Name am Ende, gewinnt der letzte solche, sonst der erste.</summary>
    EventFindSymbol: TAtlasEventLogFlowFindSymbol;
    /// <summary>Kurzname, nach dem der Server gefragt wird: alles nach dem letzten Punkt.</summary>
    EventSymbolName: TAtlasEventLogFlowSymbolName;
    /// <summary>Millisekunden seit AStartTick; 0 ohne Start.</summary>
    EventElapsed: TAtlasEventLogFlowElapsed;
    /// <summary>Vorschlag beim Speichern: Projektname ohne Endung, dann „-events.txt“.</summary>
    EventSaveName: TAtlasEventLogFlowSaveName;
    /// <summary>Nächster Schritt für das Fenster nach einem Takt des Zeitgebers.</summary>
    EventRefreshStep: TAtlasEventLogFlowRefreshStep;
    /// <summary>Braucht es einen neuen Zusammenführer für das Präfix APrefix?</summary>
    EventNeedsMerger: TAtlasEventLogFlowNeedsMerger;
    /// <summary>Zeile AText der Art AKind an AMerger geben; nur Haltepunktzeilen, außer eine Meldung wartet auf
    /// ihren Wert. Bei Merged steht der Logpunkt in AOutput.</summary>
    EventLogpointStep: TAtlasEventLogFlowLogpointStep;
  end;

implementation

class function TAtlasEventEntry.Create(AElapsedMs: Int64; AKind: TAtlasEventKind;
  const AThread, AText: string): TAtlasEventEntry;
begin
  Result.ElapsedMs := AElapsedMs;
  Result.Kind := AKind;
  Result.Thread := AThread;
  Result.Text := AText;
end;

class function TAtlasEventFilter.Create(const AText: string; AKinds: TAtlasEventKinds): TAtlasEventFilter;
begin
  Result.Text := AText;
  Result.Kinds := AKinds;
end;

end.
