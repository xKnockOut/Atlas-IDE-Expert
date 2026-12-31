/// <summary>Schrittfilter beim Hineinspringen als Vertrag: Routine, Urteil, Optionen, Zählungen, Bearbeiten, Lauf und
/// Logik.</summary>
/// <remarks>
/// Schrittfilter beim Hineinspringen (#850) als Vertrag für Logik und Hosting (#3093): Routine, Urteil, Optionen,
/// Zählungen, Bearbeiten aus dem Kontextmenü, der Lauf eines F7 und die Logik TAtlasDebugStepFilterLogic. Gerechnet
/// wird in Atlas.IDE.Debugger.Debug.Internals.StepFilter und .StepFilterEdit; das Hosting erreicht sie über
/// TAtlasDebugStepFilterSlot (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.StepFilter;

interface

uses
  System.JSON,
  Atlas.Text.StepFilter.Contract;

const
  /// <summary>Befehl des Servers: Routine an Datei und Zeile.</summary>
  cAtlasStepFilterCommand = 'atlas.server.stepFilter';
  /// <summary>Befehl des Servers: Zahl der Routinen je Art und Muster.</summary>
  cAtlasStepFilterCountsCommand = 'atlas.server.stepFilterCounts';
  /// <summary>So viele gefilterte Routinen überspringt Atlas je F7 höchstens.</summary>
  cAtlasStepFilterMaxSkips = 16;

type
  {$SCOPEDENUMS ON}
  TAtlasStepVerdictKind = (None, Kind, Pattern);
  TAtlasStepFilterPhase = (Idle, Stepping, Returning);
  /// <summary>Was die IDE-Schicht nach einem Halt tut: stehen lassen, „Bis zur Rückkehr“, erneut hineinspringen.
  /// </summary>
  TAtlasStepFilterAction = (Keep, Return, StepInto);
  {$SCOPEDENUMS OFF}

  TAtlasStepRoutine = record
    Found: Boolean;
    /// <summary>Unit.TKlasse.Methode.</summary>
    Name: string;
    Container: string;
    Routine: string;
    StartLine: Integer;
    EndLine: Integer;
    Kinds: TStepFilterKinds;
  end;

  TAtlasStepCounts = record
    Files: Integer;
    Routines: Integer;
    Kinds: array[TStepFilterKind] of Integer;
    /// <summary>Treffer je Muster in der Reihenfolge der Anfrage.</summary>
    Patterns: TArray<Integer>;
    Truncated: Boolean;
  end;

  TAtlasStepVerdict = record
    Kind: TAtlasStepVerdictKind;
    FilterKind: TStepFilterKind;
    Pattern: string;
    /// <summary>Wird die Routine übersprungen?</summary>
    function Filtered: Boolean;
  end;

  TAtlasStepFilterOptions = record
    Enabled: Boolean;
    Kinds: TStepFilterKinds;
    Patterns: TArray<string>;
  end;

  {$SCOPEDENUMS ON}
  TAtlasStepTrace = (Bypass, OwnStep, UserStep);

  TAtlasStepSkipOutcome = (Already, Added);

  TAtlasStepUnskipOutcome = (StillByPattern, StillByKind, Removed, NotSkipped);

  {$SCOPEDENUMS OFF}

  TAtlasStepSkipEdit = record
    Outcome: TAtlasStepSkipOutcome;
    /// <summary>Urteil vor der Änderung (Already) bzw. nach ihr (Unskip).</summary>
    Verdict: TAtlasStepVerdict;
    /// <summary>Muster nach der Änderung.</summary>
    Patterns: TArray<string>;
    /// <summary>Haben sich die Muster geändert (speichern)?</summary>
    Changed: Boolean;
  end;

  TAtlasStepUnskipEdit = record
    Outcome: TAtlasStepUnskipOutcome;
    Verdict: TAtlasStepVerdict;
    Patterns: TArray<string>;
    Changed: Boolean;
  end;

  TAtlasStepBreakpoint = record
    FileName: string;
    /// <summary>1-basiert wie in der IDE.</summary>
    Line: Integer;
    Enabled: Boolean;
    /// <summary>Haltepunkt in AFileName an ALine, ein- oder ausgeschaltet.</summary>
    class function Create(const AFileName: string; ALine: Integer; AEnabled: Boolean): TAtlasStepBreakpoint;
      static;
  end;

  /// <summary>Ein F7 mit Schrittfilter: Phasen und übersprungene Routinen.</summary>
  IAtlasStepFilterRun = interface
    ['{9A3E5F27-6B1C-4D80-8E42-C5F0A7193D6B}']
    /// <summary>F7 des Benutzers bei Stapeltiefe ADepth (Anzahl der Rahmen).</summary>
    procedure Start(ADepth: Integer);
    /// <summary>Bricht den laufenden F7 ab; danach ist der Lauf in Ruhe.</summary>
    procedure Cancel;
    /// <summary>Halt nach einem Schritt in eine neue Routine (tiefer als beim Start)?</summary>
    function Entered(ADepth: Integer): Boolean;
    /// <summary>Halt nach dem Schritt: AFiltered = Urteil für die neue Routine.</summary>
    function AfterStep(ADepth: Integer; AFiltered: Boolean): TAtlasStepFilterAction;
    /// <summary>Halt nach „Bis zur Rückkehr“.</summary>
    function AfterReturn(ADepth: Integer): TAtlasStepFilterAction;
    /// <summary>Stand des laufenden F7.</summary>
    function Phase: TAtlasStepFilterPhase;
  end;

  /// <summary>Antworten des Servers je Datei und Zeile, für eine Debug-Sitzung.</summary>
  IAtlasStepRoutineCache = interface
    /// <summary>Gemerkte Routine an AFileName, Zeile ALine; False ohne.</summary>
    ['{E06B8C14-27D5-4A9F-B3E1-58C2D90F4A73}']
    function TryGet(const AFileName: string; ALine: Integer; out ARoutine: TAtlasStepRoutine): Boolean;
    /// <summary>Merkt ARoutine für AFileName und ALine.</summary>
    procedure Add(const AFileName: string; ALine: Integer; const ARoutine: TAtlasStepRoutine);
    /// <summary>Vergisst alle gemerkten Routinen.</summary>
    procedure Clear;
    /// <summary>Anzahl der gemerkten Routinen.</summary>
    function Count: Integer;
  end;

  TAtlasStepNewRun = reference to function: IAtlasStepFilterRun;
  TAtlasStepNewCache = reference to function: IAtlasStepRoutineCache;
  /// <summary>Optionen aus den Einstellungen debug.stepFilters, .kinds und .patterns.</summary>
  TAtlasStepOptionsOf = reference to function(AEnabled: Boolean; const AKinds, APatterns: string):
    TAtlasStepFilterOptions;
  /// <summary>JSON-Argumente [uri, line] des Befehls.</summary>
  TAtlasStepFilterArguments = reference to function(const AUri: string; ALine: Integer): string;
  /// <summary>JSON-Argumente [[Muster …]] der Zählung.</summary>
  TAtlasStepCountsArguments = reference to function(const APatterns: TArray<string>): string;
  /// <summary>Antwort des Befehls lesen.</summary>
  TAtlasStepReadRoutine = reference to function(AJson: TJSONValue; out ARoutine: TAtlasStepRoutine): Boolean;
  /// <summary>Antwort der Zählung lesen.</summary>
  TAtlasStepReadCounts = reference to function(AJson: TJSONValue; APatternCount: Integer;
    out ACounts: TAtlasStepCounts): Boolean;
  /// <summary>Wird ARoutine übersprungen, und warum?</summary>
  TAtlasStepVerdictOf = reference to function(const AOptions: TAtlasStepFilterOptions;
    const ARoutine: TAtlasStepRoutine): TAtlasStepVerdict;
  /// <summary>Wie ein Halt zustande kam.</summary>
  TAtlasStepTraceOf = reference to function(AToSource, ABypass, AFromAtlas: Boolean): TAtlasStepTrace;
  /// <summary>Gehört der Halt zum laufenden F7?</summary>
  TAtlasStepBelongsToRun = reference to function(AStopCount, AStepStop: Integer): Boolean;
  /// <summary>Steht an der Stelle ein eingeschalteter Haltepunkt?</summary>
  TAtlasStepBreakpointAt = reference to function(const ABreakpoints: TArray<TAtlasStepBreakpoint>;
    const AFileName, AResolved: string; ALine: Integer): Boolean;
  /// <summary>Routine überspringen lassen.</summary>
  TAtlasStepSkip = reference to function(const AOptions: TAtlasStepFilterOptions;
    const ARoutine: TAtlasStepRoutine): TAtlasStepSkipEdit;
  /// <summary>Routine nicht mehr überspringen.</summary>
  TAtlasStepUnskip = reference to function(const AOptions: TAtlasStepFilterOptions;
    const ARoutine: TAtlasStepRoutine): TAtlasStepUnskipEdit;
  /// <summary>Kann AText als Muster dazukommen?</summary>
  TAtlasStepCanAddPattern = reference to function(const APatterns: TArray<string>; const AText: string): Boolean;
  /// <summary>Kann AText das Muster AIndex ersetzen?</summary>
  TAtlasStepCanReplacePattern = reference to function(const APatterns: TArray<string>; AIndex: Integer;
    const AText: string): Boolean;

  /// <summary>Logik des Schrittfilters für das Hosting.</summary>
  TAtlasDebugStepFilterLogic = record
    NewRun: TAtlasStepNewRun;
    NewCache: TAtlasStepNewCache;
    OptionsOf: TAtlasStepOptionsOf;
    Arguments: TAtlasStepFilterArguments;
    CountsArguments: TAtlasStepCountsArguments;
    ReadRoutine: TAtlasStepReadRoutine;
    ReadCounts: TAtlasStepReadCounts;
    Verdict: TAtlasStepVerdictOf;
    Trace: TAtlasStepTraceOf;
    BelongsToRun: TAtlasStepBelongsToRun;
    BreakpointAt: TAtlasStepBreakpointAt;
    Skip: TAtlasStepSkip;
    Unskip: TAtlasStepUnskip;
    CanAddPattern: TAtlasStepCanAddPattern;
    CanReplacePattern: TAtlasStepCanReplacePattern;
  end;

implementation

{ TAtlasStepVerdict }

function TAtlasStepVerdict.Filtered: Boolean;
begin
  Result := Kind <> TAtlasStepVerdictKind.None;
end;

{ TAtlasStepBreakpoint }

class function TAtlasStepBreakpoint.Create(const AFileName: string; ALine: Integer;
  AEnabled: Boolean): TAtlasStepBreakpoint;
begin
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Enabled := AEnabled;
end;

end.
