/// <summary>Haltepunktsätze als Datentypen und Logik für das Hosting: Einträge mit Anker, Sätze, Orte und
/// Ladeschritte.</summary>
/// <remarks>
/// Haltepunktsätze (#586) als Datentypen für Logik und Hosting (#3093): Eigenschaften, Einträge mit Anker, Sätze,
/// Orte in der IDE, aufgelöste Einträge und die Schritte beim Laden. Rechnen tun
/// Atlas.IDE.Debugger.Debug.Internals.BreakpointSets und Atlas.IDE.Debugger.Debug.Internals.BreakpointSetFlow; das Hosting erreicht sie
/// über TAtlasBreakpointSetsLogic (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.BreakpointSets;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Text.Anchors.Contract;

type
  /// <summary>Eigenschaften eines Quelltext-Haltepunkts, wie die IDE sie kennt.</summary>
  TAtlasBreakpointProps = record
    Enabled: Boolean;
    Condition: string;
    PassCount: Integer;
    Group: string;
    DoBreak: Boolean;
    LogMessage: string;
    EvalExpression: string;
    LogResult: Boolean;
    EnableGroup: string;
    DisableGroup: string;
    HandleExceptions: Boolean;
    IgnoreExceptions: Boolean;
    StackFrames: Integer;
    /// <summary>Vorgabe der IDE: an, hält, Ergebnis protokollieren.</summary>
    class function Default: TAtlasBreakpointProps; static;
  end;

  TAtlasBreakpointSetEntry = record
    /// <summary>Vollständiger Pfad.</summary>
    FileName: string;
    Anchor: TAtlasMethodAnchor;
    Props: TAtlasBreakpointProps;
  end;

  TAtlasBreakpointSetEntries = TArray<TAtlasBreakpointSetEntry>;

  TAtlasBreakpointSet = record
    Name: string;
    /// <summary>Gekoppelter Branch (Git) bzw. Pfad (SVN); '' ohne.</summary>
    Branch: string;
    Entries: TAtlasBreakpointSetEntries;
  end;

  TAtlasBreakpointSetList = TArray<TAtlasBreakpointSet>;

  /// <summary>Quelltext-Haltepunkt der IDE für den Plan.</summary>
  TAtlasBreakpointPlace = record
    FileName: string;
    /// <summary>0-basiert.</summary>
    Line: Integer;
    Enabled: Boolean;
    /// <summary>Haltepunkt der IDE in AFileName an ALine, eingeschaltet oder nicht.</summary>
    class function Create(const AFileName: string; ALine: Integer; AEnabled: Boolean): TAtlasBreakpointPlace; static;
  end;

  TAtlasBreakpointPlaces = TArray<TAtlasBreakpointPlace>;

  /// <summary>Eintrag eines Satzes mit der Zeile im aktuellen Text.</summary>
  TAtlasResolvedBreakpoint = record
    Entry: TAtlasBreakpointSetEntry;
    /// <summary>Gefundene Zeile (0-basiert); bei Orphaned die bisherige.</summary>
    Line: Integer;
    Match: TAtlasLineMatch;
    /// <summary>Wurde der Eintrag im aktuellen Text wiedergefunden?</summary>
    function Found: Boolean;
  end;

  TAtlasResolvedBreakpoints = TArray<TAtlasResolvedBreakpoint>;

  /// <summary>Text einer Datei (Editor oder Platte); False, wenn sie nicht lesbar ist.</summary>
  TAtlasBreakpointTextFunc = reference to function(const AFileName: string; out AText: string): Boolean;

  {$SCOPEDENUMS ON}
  /// <summary>Enable/Disable: Haltepunkt Index der IDE schalten; Create: Entry an Line anlegen; Missing: Entry
  /// nicht gefunden.</summary>
  TAtlasBreakpointSetActionKind = (Enable, Disable, Create, Missing);
  {$SCOPEDENUMS OFF}

  TAtlasBreakpointSetAction = record
    Kind: TAtlasBreakpointSetActionKind;
    /// <summary>Index in den Haltepunkten der IDE (Enable, Disable), sonst -1.</summary>
    Index: Integer;
    Entry: TAtlasBreakpointSetEntry;
    /// <summary>Zeile (0-basiert) für Create bzw. letzte bekannte für Missing.</summary>
    Line: Integer;
  end;

  TAtlasBreakpointSetActions = TArray<TAtlasBreakpointSetAction>;

  /// <summary>Datei des Satzes im Projektordner.</summary>
  TAtlasBreakpointSetFileFor = reference to function(const AProjectFolder, AName: string): string;
  /// <summary>Satz als JSON, Pfade relativ zu AProjectFolder.</summary>
  TAtlasBreakpointSetToJson = reference to function(const ASet: TAtlasBreakpointSet;
    const AProjectFolder: string): string;
  /// <summary>Satz aus JSON; False bei fremdem Format.</summary>
  TAtlasBreakpointSetParse = reference to function(const AJson, AProjectFolder, ADefaultName: string;
    out ASet: TAtlasBreakpointSet): Boolean;
  /// <summary>Eintrag für den Haltepunkt in ALine (ab 0) mit Anker aus AText.</summary>
  TAtlasBreakpointSetCapture = reference to function(const AFileName, AText: string; ALine: Integer;
    const AProps: TAtlasBreakpointProps): TAtlasBreakpointSetEntry;
  /// <summary>Index eines Satzes zu Name bzw. Zweig; -1 ohne.</summary>
  TAtlasBreakpointSetIndex = reference to function(const ASets: TAtlasBreakpointSetList;
    const AName: string): Integer;
  /// <summary>Einträge zu Zeilen auflösen.</summary>
  TAtlasBreakpointSetResolve = reference to function(const AEntries: TAtlasBreakpointSetEntries;
    const AText: TAtlasBreakpointTextFunc): TAtlasResolvedBreakpoints;
  /// <summary>Schritte, um einen Satz zu laden.</summary>
  TAtlasBreakpointSetPlan = reference to function(const ACurrent: TAtlasBreakpointPlaces;
    const ATarget, AOthers: TAtlasResolvedBreakpoints; AExclusive: Boolean): TAtlasBreakpointSetActions;
  /// <summary>Zweig, der beim Speichern am Satz bleibt.</summary>
  TAtlasBreakpointSetKeepBranch = reference to function(const ASets: TAtlasBreakpointSetList; const AName, ABranch,
    ACurrentBranch: string): string;
  /// <summary>Einträge der anderen Sätze.</summary>
  TAtlasBreakpointSetOthers = reference to function(const ASets: TAtlasBreakpointSetList; AIndex: Integer;
    AExclusive: Boolean): TAtlasBreakpointSetEntries;
  /// <summary>Orte aller Sätze in APlaces eintragen.</summary>
  TAtlasBreakpointSetFillPlaces = reference to procedure(APlaces: TStrings; const ASets: TAtlasBreakpointSetList;
    const AText: TAtlasBreakpointTextFunc);
  /// <summary>Namen der Sätze an Datei und Zeile.</summary>
  TAtlasBreakpointSetNamesAt = reference to function(APlaces: TStrings; const AFileName: string;
    ALine: Integer): TArray<string>;
  /// <summary>Orte neu lesen?</summary>
  TAtlasBreakpointSetPlacesStale = reference to function(AHave: Boolean; ANowMs, AReadAtMs: UInt64;
    AMaxAgeMs: Integer): Boolean;

  /// <summary>Logik der Haltepunktsätze für das Hosting.</summary>
  TAtlasBreakpointSetsLogic = record
    /// <summary>Ordner der Sätze im Projektordner.</summary>
    Folder: TFunc<string, string>;
    /// <summary>Datei eines Satzes.</summary>
    FileFor: TAtlasBreakpointSetFileFor;
    /// <summary>Taugt der Name für einen Satz?</summary>
    ValidName: TFunc<string, Boolean>;
    /// <summary>Satz als JSON.</summary>
    ToJson: TAtlasBreakpointSetToJson;
    /// <summary>Satz aus JSON.</summary>
    Parse: TAtlasBreakpointSetParse;
    /// <summary>Eintrag mit Anker.</summary>
    Capture: TAtlasBreakpointSetCapture;
    /// <summary>Satz zum Zweig.</summary>
    ForBranch: TAtlasBreakpointSetIndex;
    /// <summary>Einträge auflösen.</summary>
    Resolve: TAtlasBreakpointSetResolve;
    /// <summary>Schritte zum Laden.</summary>
    Plan: TAtlasBreakpointSetPlan;
    /// <summary>Satz zum Namen.</summary>
    IndexOfName: TAtlasBreakpointSetIndex;
    /// <summary>Zweig beim Speichern.</summary>
    KeepBranch: TAtlasBreakpointSetKeepBranch;
    /// <summary>Einträge der anderen Sätze.</summary>
    OthersOf: TAtlasBreakpointSetOthers;
    /// <summary>Orte aller Sätze.</summary>
    FillPlaces: TAtlasBreakpointSetFillPlaces;
    /// <summary>Namen an einer Stelle.</summary>
    NamesAt: TAtlasBreakpointSetNamesAt;
    /// <summary>Orte veraltet?</summary>
    PlacesStale: TAtlasBreakpointSetPlacesStale;
  end;

implementation

{ TAtlasBreakpointProps }

class function TAtlasBreakpointProps.Default: TAtlasBreakpointProps;
begin
  Result.Enabled := True;
  Result.Condition := '';
  Result.PassCount := 0;
  Result.Group := '';
  Result.DoBreak := True;
  Result.LogMessage := '';
  Result.EvalExpression := '';
  Result.LogResult := True;
  Result.EnableGroup := '';
  Result.DisableGroup := '';
  Result.HandleExceptions := False;
  Result.IgnoreExceptions := False;
  Result.StackFrames := 0;
end;

{ TAtlasBreakpointPlace }

class function TAtlasBreakpointPlace.Create(const AFileName: string; ALine: Integer;
  AEnabled: Boolean): TAtlasBreakpointPlace;
begin
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Enabled := AEnabled;
end;

{ TAtlasResolvedBreakpoint }

function TAtlasResolvedBreakpoint.Found: Boolean;
begin
  Result := Match <> TAtlasLineMatch.Orphaned;
end;

end.
