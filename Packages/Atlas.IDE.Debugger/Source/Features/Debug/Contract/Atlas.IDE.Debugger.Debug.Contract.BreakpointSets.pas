/// <summary>Haltepunktsätze als Datentypen und Logik für das Hosting: Einträge mit Anker, Sätze, Orte und
/// Ladeschritte.</summary>
/// <remarks>
/// Haltepunktsätze (#586) als Datentypen für Logik und Hosting (#3093): Eigenschaften, Einträge mit Anker, Sätze,
/// Orte in der IDE, aufgelöste Einträge und die Schritte beim Laden. Rechnen tun
/// Atlas.IDE.Debugger.Debug.Internals.BreakpointSets und Atlas.IDE.Debugger.Debug.Internals.BreakpointSetFlow; das
/// Hosting erreicht sie über IAtlasBreakpointSetsLogic (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic).</remarks>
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

  /// <summary>Logik der Haltepunktsätze für das Hosting.</summary>
  IAtlasBreakpointSetsLogic = interface
    ['{D1E64F37-746E-48DA-8C52-8AF3812335BC}']
    /// <summary>Ordner der Sätze im Projektordner.</summary>
    function Folder(AValue: string): string;
    /// <summary>Datei eines Satzes.</summary>
    function FileFor(const AProjectFolder, AName: string): string;
    /// <summary>Taugt der Name für einen Satz?</summary>
    function ValidName(AValue: string): Boolean;
    /// <summary>Satz als JSON.</summary>
    function ToJson(const ASet: TAtlasBreakpointSet; const AProjectFolder: string): string;
    /// <summary>Satz aus JSON.</summary>
    function Parse(const AJson, AProjectFolder, ADefaultName: string; out ASet: TAtlasBreakpointSet): Boolean;
    /// <summary>Eintrag mit Anker.</summary>
    function Capture(const AFileName, AText: string; ALine: Integer;
      const AProps: TAtlasBreakpointProps): TAtlasBreakpointSetEntry;
    /// <summary>Satz zum Zweig.</summary>
    function ForBranch(const ASets: TAtlasBreakpointSetList; const AName: string): Integer;
    /// <summary>Einträge auflösen.</summary>
    function Resolve(const AEntries: TAtlasBreakpointSetEntries;
      const AText: TAtlasBreakpointTextFunc): TAtlasResolvedBreakpoints;
    /// <summary>Schritte zum Laden.</summary>
    function Plan(const ACurrent: TAtlasBreakpointPlaces; const ATarget, AOthers: TAtlasResolvedBreakpoints;
      AExclusive: Boolean): TAtlasBreakpointSetActions;
    /// <summary>Satz zum Namen.</summary>
    function IndexOfName(const ASets: TAtlasBreakpointSetList; const AName: string): Integer;
    /// <summary>Zweig beim Speichern.</summary>
    function KeepBranch(const ASets: TAtlasBreakpointSetList; const AName, ABranch, ACurrentBranch: string): string;
    /// <summary>Einträge der anderen Sätze.</summary>
    function OthersOf(const ASets: TAtlasBreakpointSetList; AIndex: Integer;
      AExclusive: Boolean): TAtlasBreakpointSetEntries;
    /// <summary>Orte aller Sätze.</summary>
    procedure FillPlaces(APlaces: TStrings; const ASets: TAtlasBreakpointSetList;
      const AText: TAtlasBreakpointTextFunc);
    /// <summary>Namen an einer Stelle.</summary>
    function NamesAt(APlaces: TStrings; const AFileName: string; ALine: Integer): TArray<string>;
    /// <summary>Orte veraltet?</summary>
    function PlacesStale(AHave: Boolean; ANowMs, AReadAtMs: UInt64; AMaxAgeMs: Integer): Boolean;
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
