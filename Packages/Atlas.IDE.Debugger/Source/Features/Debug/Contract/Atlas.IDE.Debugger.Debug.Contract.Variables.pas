/// <summary>Fenster „Variablen“ und gebundene Überwachungen als Vertrag: Reiter, Antwort, Bindungen, Suche, Ablage und
/// Logik.</summary>
/// <remarks>
/// Fenster „Variablen“ (#853) und an Klasse oder Unit gebundene Überwachungen (#2550) als Vertrag zwischen Logik und
/// Hosting (#3093): Reiter, Antwort des Servers, Bindungen, die Suche (IAtlasVariableSearch) und die Ablage der
/// Überwachungen (IAtlasWatchStore). Umgesetzt in Atlas.IDE.Debugger.Debug.Internals.Variables, .VariablesFlow, .WatchScopes und
/// .WatchStore; das Hosting erreicht diese Logik über TAtlasDebugVariablesLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Variables;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Evaluate;

const
  /// <summary>Serverbefehl für Autos und Lokale.</summary>
  cAtlasVariablesCommand = 'atlas.server.debugVariables';

{$SCOPEDENUMS ON}

type
  TAtlasVariablesTab = (Autos, Locals, Watch);
  TAtlasVariableSearchMode = (Name, Value);

  TAtlasWatchScopeKind = (Everywhere, ClassType, UnitName);

  /// <summary>Wo ein Ausdruck gilt: überall, in einer Klasse (samt Nachfahren) oder in einer Unit.</summary>
  TAtlasWatchScope = record
    Kind: TAtlasWatchScopeKind;
    /// <summary>Klasse bzw. Unit; '' bei Everywhere.</summary>
    Name: string;
    /// <summary>Bindung ohne Einschränkung: Die Überwachung gilt überall.</summary>
    class function Everywhere: TAtlasWatchScope; static;
    /// <summary>Bindung an die Klasse AName: Die Überwachung gilt in deren Methoden.</summary>
    class function ForClass(const AName: string): TAtlasWatchScope; static;
    /// <summary>Bindung an die Unit AName: Die Überwachung gilt in deren Routinen.</summary>
    class function ForUnit(const AName: string): TAtlasWatchScope; static;
    /// <summary>Gleiche Art und gleicher Name (ohne Groß-/Kleinschreibung) wie AOther?</summary>
    function Same(const AOther: TAtlasWatchScope): Boolean;
  end;

  /// <summary>Wo das Programm hält: Unit, Klasse der Methode und deren Vorfahren.</summary>
  TAtlasWatchPlace = record
    UnitName: string;
    /// <summary>Klasse der Methode; '' in freien Routinen.</summary>
    TypeName: string;
    /// <summary>Vorfahren, nächster zuerst; leer, wenn unbekannt.</summary>
    Ancestors: TArray<string>;
    /// <summary>Ist bekannt, wo das Programm hält?</summary>
    function Known: Boolean;
    /// <summary>Bindung an die Klasse bzw. Unit des Halts; Everywhere, wenn es sie nicht gibt.</summary>
    function ScopeOf(AKind: TAtlasWatchScopeKind): TAtlasWatchScope;
  end;

  TAtlasScopedWatch = record
    Expression: string;
    Scope: TAtlasWatchScope;
    /// <summary>Überwachung AExpression mit der Bindung AScope.</summary>
    class function Create(const AExpression: string; const AScope: TAtlasWatchScope): TAtlasScopedWatch; static;
  end;

  TAtlasScopedWatches = TArray<TAtlasScopedWatch>;

  /// <summary>Was der Reiter Überwachung zeigt.</summary>
  TAtlasWatchArrangement = record
    /// <summary>Gezeigte Ausdrücke in Reihenfolge.</summary>
    Shown: TAtlasScopedWatches;
    /// <summary>So viele sind ausgeblendet (nicht in Shown, außer mit AShowHidden).</summary>
    Hidden: Integer;
    /// <summary>Ausdrücke der Anordnung in Anzeigereihenfolge.</summary>
    function Expressions: TArray<string>;
  end;

  TAtlasVariablesAnswer = record
    Autos: TArray<string>;
    Locals: TArray<string>;
    /// <summary>Unit, Klasse und Vorfahren am Halt (#2550); leer, wenn der Server sie nicht kennt.</summary>
    Place: TAtlasWatchPlace;
  end;

  TAtlasVariablesStatusKind = (NoServer, Count, Searching, Truncated, Hits);

  /// <summary>Was unten im Fenster steht.</summary>
  TAtlasVariablesStatus = record
    Kind: TAtlasVariablesStatusKind;
    /// <summary>Zeilen des Reiters (Count).</summary>
    Count: Integer;
    /// <summary>Auswertungen der Suche (Searching, Truncated).</summary>
    Evaluations: Integer;
    /// <summary>Treffer der Suche (Truncated, Hits).</summary>
    Hits: Integer;
  end;

  /// <summary>Suche im Fenster „Variablen“ nach Name oder Wert, auf Wunsch auch in Unterelementen.</summary>
  IAtlasVariableSearch = interface
    /// <summary>Lesezugriff für Text.</summary>
    ['{2EFB1A3B-7B41-437B-85D5-D27739FDBF58}']
    function GetText: string;
    /// <summary>Lesezugriff für Mode.</summary>
    function GetMode: TAtlasVariableSearchMode;
    /// <summary>Lesezugriff für Deep.</summary>
    function GetDeep: Boolean;
    /// <summary>Lesezugriff für Evaluations.</summary>
    function GetEvaluations: Integer;
    /// <summary>Lesezugriff für Truncated.</summary>
    function GetTruncated: Boolean;
    /// <summary>Neue Suche: AText (leer = keine Suche), nach Name oder Wert, mit ADeep auch in Unterelementen bis
    /// ADepth, höchstens ALimit Auswertungen.</summary>
    procedure Start(const AText: string; AMode: TAtlasVariableSearchMode; ADeep: Boolean; ADepth, ALimit: Integer);
    /// <summary>Suche beenden; geöffnete Knoten bleiben, wie sie sind.</summary>
    procedure Clear;
    /// <summary>Läuft eine Suche (Text nicht leer)?</summary>
    function Active: Boolean;
    /// <summary>Passt ANode zur Suche?</summary>
    function Matches(const ANode: IAtlasEvalNode): Boolean;
    /// <summary>Nächster Knoten, den die Suche öffnen muss; nil, wenn sie fertig ist oder die Grenze erreicht hat.
    /// </summary>
    function NextToOpen(const AList: IAtlasEvalList): IAtlasEvalNode;
    /// <summary>Die Suche öffnet ANode (aufgeklappt).</summary>
    procedure Opened(const ANode: IAtlasEvalNode);
    /// <summary>Die Kinder eines geöffneten Knotens sind da.</summary>
    procedure Loaded(const ANode: IAtlasEvalNode);
    /// <summary>Hat die Suche den Knoten mit AKey geöffnet?</summary>
    function Tried(const AKey: string): Boolean;
    /// <summary>Treffer und sichtbare Knoten bestimmen, Pfade zu Treffern aufklappen; Anzahl der Treffer.</summary>
    function Apply(const AList: IAtlasEvalList): Integer;
    /// <summary>Ist ANode ein Treffer der letzten Apply?</summary>
    function IsHit(const ANode: IAtlasEvalNode): Boolean;
    /// <summary>Ohne Suche immer True.</summary>
    function IsShown(const ANode: IAtlasEvalNode): Boolean;
    /// <summary>Anzahl der Treffer der letzten Apply.</summary>
    function HitCount: Integer;
    /// <summary>Gesuchter Text; '' ohne Suche.</summary>
    property Text: string read GetText;
    /// <summary>Suche nach Name oder nach Wert.</summary>
    property Mode: TAtlasVariableSearchMode read GetMode;
    /// <summary>Sucht auch in Unterelementen?</summary>
    property Deep: Boolean read GetDeep;
    /// <summary>Bisher für die Suche ausgelöste Auswertungen.</summary>
    property Evaluations: Integer read GetEvaluations;
    /// <summary>Die Suche hat bei der Grenze aufgehört; tiefer läge noch etwas.</summary>
    property Truncated: Boolean read GetTruncated;
  end;

  /// <summary>Überwachte Ausdrücke je Projekt samt Bindung.</summary>
  IAtlasWatchStore = interface
    /// <summary>Lesezugriff für Limit.</summary>
    ['{DC2248FA-10CF-4734-BBE4-9BF45BE75F28}']
    function GetLimit: Integer;
    /// <summary>AExpression (getrimmt) mit AScope vorn; schon da: unverändert. True, wenn er neu ist.</summary>
    function Add(const AProject, AExpression: string; const AScope: TAtlasWatchScope): Boolean;
    /// <summary>True, wenn es AExpression gab.</summary>
    function Remove(const AProject, AExpression: string): Boolean;
    /// <summary>Bindung von AExpression ändern; True, wenn sie sich geändert hat.</summary>
    function SetScope(const AProject, AExpression: string; const AScope: TAtlasWatchScope): Boolean;
    /// <summary>Ausdrücke von AProject in der Reihenfolge des Hinzufügens (ältester zuerst).</summary>
    function Items(const AProject: string): TAtlasScopedWatches;
    /// <summary>Vergisst alle Ausdrücke aller Projekte.</summary>
    procedure Clear;
    /// <summary>Liest AText; False bei ungültigem JSON oder falscher Form (dann leer).</summary>
    function LoadFromText(const AText: string): Boolean;
    /// <summary>Ablage als JSON-Text zum Speichern.</summary>
    function ToText: string;
    /// <summary>Höchstzahl der Ausdrücke je Projekt; ältere fallen weg.</summary>
    property Limit: Integer read GetLimit;
  end;

  /// <summary>Argumente für cAtlasVariablesCommand als JSON-Text.</summary>
  TAtlasVariablesArguments = reference to function(const AUri: string; ALine, APreviousLine: Integer): string;
  /// <summary>Antwort von cAtlasVariablesCommand lesen; False bei leerem oder kaputtem Text.</summary>
  TAtlasVariablesReadAnswer = reference to function(const AText: string; out AAnswer: TAtlasVariablesAnswer): Boolean;
  /// <summary>Ort aus der Routine eines Rahmens („Unit.TKlasse.Methode“) und seiner Datei.</summary>
  TAtlasWatchPlaceOf = reference to function(const ARoutine, AFileName: string): TAtlasWatchPlace;
  /// <summary>Was der Reiter Überwachung zeigt.</summary>
  TAtlasWatchArrangeFunc = reference to function(const AWatches: TAtlasScopedWatches; const APlace: TAtlasWatchPlace;
    AEnabled, AShowHidden: Boolean): TAtlasWatchArrangement;
  /// <summary>Text unten für einen Reiter.</summary>
  TAtlasVariablesStatusOf = reference to function(const ASearch: IAtlasVariableSearch; ATab: TAtlasVariablesTab;
    ACount: Integer; ASearchDone, AHasServer: Boolean): TAtlasVariablesStatus;
  /// <summary>Zeile des vorigen Halts für den Server.</summary>
  TAtlasVariablesPreviousLine = reference to function(const APreviousFile: string; APreviousLine: Integer;
    const AFileName: string): Integer;
  /// <summary>Taugt AExpression als neue Überwachung in AWatches?</summary>
  TAtlasVariablesCanAddWatch = reference to function(const AWatches: IAtlasEvalList;
    const AExpression: string): Boolean;
  /// <summary>Neue, leere Suche.</summary>
  TAtlasVariableSearchFactory = reference to function: IAtlasVariableSearch;
  /// <summary>Neue, leere Ablage mit höchstens ALimit Ausdrücken je Projekt.</summary>
  TAtlasWatchStoreFactory = reference to function(ALimit: Integer): IAtlasWatchStore;

  /// <summary>Logik des Fensters „Variablen“ für das Hosting.</summary>
  TAtlasDebugVariablesLogic = record
    Arguments: TAtlasVariablesArguments;
    ReadAnswerText: TAtlasVariablesReadAnswer;
    PlaceFromFrame: TAtlasWatchPlaceOf;
    Arrange: TAtlasWatchArrangeFunc;
    Status: TAtlasVariablesStatusOf;
    PreviousLine: TAtlasVariablesPreviousLine;
    CanAddWatch: TAtlasVariablesCanAddWatch;
    NewSearch: TAtlasVariableSearchFactory;
    NewWatchStore: TAtlasWatchStoreFactory;
  end;

{$SCOPEDENUMS OFF}

implementation

uses
  System.SysUtils;

{ TAtlasWatchScope }

class function TAtlasWatchScope.Everywhere: TAtlasWatchScope;
begin
  Result := Default(TAtlasWatchScope);
end;

class function TAtlasWatchScope.ForClass(const AName: string): TAtlasWatchScope;
begin
  Result := Everywhere;
  if Trim(AName) <> '' then
  begin
    Result.Kind := TAtlasWatchScopeKind.ClassType;
    Result.Name := Trim(AName);
  end;
end;

class function TAtlasWatchScope.ForUnit(const AName: string): TAtlasWatchScope;
begin
  Result := Everywhere;
  if Trim(AName) <> '' then
  begin
    Result.Kind := TAtlasWatchScopeKind.UnitName;
    Result.Name := Trim(AName);
  end;
end;

function TAtlasWatchScope.Same(const AOther: TAtlasWatchScope): Boolean;
begin
  Result := (Kind = AOther.Kind) and SameText(Name, AOther.Name);
end;

{ TAtlasWatchPlace }

function TAtlasWatchPlace.Known: Boolean;
begin
  Result := UnitName <> '';
end;

function TAtlasWatchPlace.ScopeOf(AKind: TAtlasWatchScopeKind): TAtlasWatchScope;
begin
  case AKind of
    TAtlasWatchScopeKind.ClassType:
      Result := TAtlasWatchScope.ForClass(TypeName);
    TAtlasWatchScopeKind.UnitName:
      Result := TAtlasWatchScope.ForUnit(UnitName);
  else
    Result := TAtlasWatchScope.Everywhere;
  end;
end;

{ TAtlasScopedWatch }

class function TAtlasScopedWatch.Create(const AExpression: string;
  const AScope: TAtlasWatchScope): TAtlasScopedWatch;
begin
  Result.Expression := Trim(AExpression);
  Result.Scope := AScope;
end;

{ TAtlasWatchArrangement }

function TAtlasWatchArrangement.Expressions: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Shown));
  for mIndex := 0 to High(Shown) do
  begin
    Result[mIndex] := Shown[mIndex].Expression;
  end;
end;

end.
