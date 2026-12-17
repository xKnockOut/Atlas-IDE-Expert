/// <summary>Haltepunkte auf Methoden als Datentypen, Verträge und Logik für das Hosting.</summary>
/// <remarks>
/// Methoden-Haltepunkte (#580) als Datentypen und Verträge für Logik und Hosting (#3093). Anfrage und Antwort rechnet
/// Atlas.IDE.Debugger.Debug.MethodBreakpoints; das Hosting erreicht sie über TAtlasMethodBreakpointsLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.MethodBreakpoints;

interface

uses
  System.SysUtils,
  System.JSON;

const
  /// <summary>Befehl des Servers für die Suche passender Methoden.</summary>
  cAtlasMethodBreakpointsCommand = 'atlas.server.methodBreakpoints';

type
  {$SCOPEDENUMS ON}
  TAtlasMethodHitReason = (Match, Override_, Implementation_);
  {$SCOPEDENUMS OFF}

  TAtlasMethodHit = record
    FileName: string;
    Uri: string;
    UnitName: string;
    /// <summary>Umgebender Typ; '' bei freien Routinen.</summary>
    Container: string;
    Name: string;
    Signature: string;
    /// <summary>Erster ausführbarer Befehl (ab 0); -1 ohne Quelltext.</summary>
    Line: Integer;
    Reason: TAtlasMethodHitReason;
    /// <summary>Bei Überschreibungen und Umsetzungen: der Treffer, über den sie dazukam.</summary>
    Via: string;
    /// <summary>Hat der Treffer eine Stelle im Quelltext?</summary>
    function HasSource: Boolean;
    /// <summary>TKunde.Speichere bzw. Routine.</summary>
    function DisplayName: string;
    /// <summary>Unit.TKunde.Speichere für Protokollzeilen.</summary>
    function QualifiedName: string;
    /// <summary>Wiedererkennung über Läufe: Unit, Typ, Name und Signatur, klein; hängt nicht an der Zeile.</summary>
    function Key: string;
  end;

  TAtlasMethodHits = TArray<TAtlasMethodHit>;

  TAtlasMethodQuery = record
    Pattern: string;
    Overrides: Boolean;
    Overloads: Boolean;
    /// <summary>Anfrage nach Methoden zu APattern, mit Überschreibungen bzw. Überladungen.</summary>
    class function Create(const APattern: string; AOverrides, AOverloads: Boolean): TAtlasMethodQuery; static;
  end;

  TAtlasMethodAnswer = record
    Hits: TAtlasMethodHits;
    Truncated: Boolean;
    /// <summary>Meldung des Servers bei ungültigem Muster; '' sonst.</summary>
    Error: string;
  end;

  TAtlasMethodGroup = record
    Pattern: string;
    Overrides: Boolean;
    Overloads: Boolean;
    /// <summary>Beim Debug-Start Haltepunkte für neue passende Methoden ergänzen.</summary>
    Grow: Boolean;
    /// <summary>Bedingung aller Haltepunkte der Gruppe; '' = immer.</summary>
    Condition: string;
    /// <summary>Nicht anhalten, nur eine Zeile ins Ereignisprotokoll schreiben.</summary>
    LogOnly: Boolean;
    /// <summary>Schlüssel (TAtlasMethodHit.Key) aller schon gesehenen Treffer.</summary>
    Known: TArray<string>;
    /// <summary>Anfrage, mit der die Gruppe entstanden ist.</summary>
    function Query: TAtlasMethodQuery;
    /// <summary>Kennt die Gruppe den Treffer mit dem Schlüssel AKey schon?</summary>
    function Knows(const AKey: string): Boolean;
  end;

  TAtlasMethodGroups = TArray<TAtlasMethodGroup>;

  TAtlasUriToPath = reference to function(const AUri: string): string;

  /// <summary>Gruppen je Projekt (Schlüssel: Projektdatei ohne Groß-/Kleinschreibung); als Text ablegbar.</summary>
  IAtlasMethodGroupStore = interface
    ['{9B3D5E71-2A4C-4F8E-B6D0-71C2E5A9F304}']
    /// <summary>Gruppen des Projekts in der Reihenfolge des Anlegens.</summary>
    function Groups(const AProject: string): TAtlasMethodGroups;
    /// <summary>Gruppe mit dem Muster AGroup.Pattern anlegen oder ersetzen.</summary>
    procedure Put(const AProject: string; const AGroup: TAtlasMethodGroup);
    /// <summary>Gruppe mit dem Muster APattern entfernen; False, wenn es keine gab.</summary>
    function Remove(const AProject, APattern: string): Boolean;
    /// <summary>Gruppe mit dem Muster APattern; False ohne.</summary>
    function Find(const AProject, APattern: string; out AGroup: TAtlasMethodGroup): Boolean;
    /// <summary>Inhalt aus AText; False bei fremdem Format (der Inhalt bleibt dann leer).</summary>
    function Parse(const AText: string): Boolean;
    /// <summary>Inhalt als Text.</summary>
    function ToText: string;
  end;

  /// <summary>Antwort des Servers lesen; False bei fremdem Format.</summary>
  TAtlasMethodReadAnswer = reference to function(AJson: TJSONValue; const AUriToPath: TAtlasUriToPath;
    out AAnswer: TAtlasMethodAnswer): Boolean;
  /// <summary>Treffer mit Quelltext, die AGroup noch nicht kennt.</summary>
  TAtlasMethodNewHits = reference to function(const AGroup: TAtlasMethodGroup;
    const AHits: TAtlasMethodHits): TAtlasMethodHits;
  /// <summary>Nimmt die Schlüssel von AHits zu AGroup.Known dazu (ohne Doppelte).</summary>
  TAtlasMethodLearn = reference to procedure(var AGroup: TAtlasMethodGroup; const AHits: TAtlasMethodHits);
  /// <summary>Startmuster aus Ausdruck und Zeile unter dem Cursor.</summary>
  TAtlasMethodStartPattern = reference to function(const AExpression, ALine: string): string;
  /// <summary>Gehört ein Formular der IDE (Name, Klasse) zur Haltepunktliste?</summary>
  TAtlasMethodIsBreakpointList = reference to function(const AName, AClassName: string): Boolean;
  /// <summary>Gruppe beim Öffnen des Dialogs aus der letzten ALast und dem Muster AStart.</summary>
  TAtlasMethodStartGroup = reference to function(const ALast: TAtlasMethodGroup;
    const AStart: string): TAtlasMethodGroup;
  /// <summary>Schon gesehene Treffer AKnown zu AGroup dazunehmen (ohne Doppelte).</summary>
  TAtlasMethodMergeKnown = reference to procedure(var AGroup: TAtlasMethodGroup; const AKnown: TArray<string>);
  /// <summary>Neuer Zustand beim Umschalten: alle ein, außer alle sind schon ein.</summary>
  TAtlasMethodToggleTo = reference to function(const AEnabled: TArray<Boolean>): Boolean;
  /// <summary>Namen neuer Treffer für die Meldung.</summary>
  TAtlasMethodHitNames = reference to function(const AHits: TAtlasMethodHits): string;

  /// <summary>Logik der Methoden-Haltepunkte für das Hosting.</summary>
  TAtlasMethodBreakpointsLogic = record
    /// <summary>JSON-Argumente für cAtlasMethodBreakpointsCommand.</summary>
    Arguments: TFunc<TAtlasMethodQuery, string>;
    ReadAnswer: TAtlasMethodReadAnswer;
    NewHits: TAtlasMethodNewHits;
    Learn: TAtlasMethodLearn;
    /// <summary>Name der Haltepunktgruppe in der IDE.</summary>
    GroupName: TFunc<string, string>;
    StartPattern: TAtlasMethodStartPattern;
    IsBreakpointList: TAtlasMethodIsBreakpointList;
    /// <summary>Neue, leere Ablage der Gruppen.</summary>
    NewStore: TFunc<IAtlasMethodGroupStore>;
    StartGroup: TAtlasMethodStartGroup;
    MergeKnown: TAtlasMethodMergeKnown;
    ToggleTo: TAtlasMethodToggleTo;
    HitNames: TAtlasMethodHitNames;
  end;

implementation

{ TAtlasMethodHit }

function TAtlasMethodHit.HasSource: Boolean;
begin
  Result := Line >= 0;
end;

function TAtlasMethodHit.DisplayName: string;
begin
  Result := Name;
  if Container <> '' then
  begin
    Result := Container + '.' + Name;
  end;
end;

function TAtlasMethodHit.QualifiedName: string;
begin
  Result := DisplayName;
  if UnitName <> '' then
  begin
    Result := UnitName + '.' + Result;
  end;
end;

function TAtlasMethodHit.Key: string;
begin
  Result := LowerCase(QualifiedName + '|' + Signature.Replace(' ', ''));
end;

{ TAtlasMethodQuery }

class function TAtlasMethodQuery.Create(const APattern: string; AOverrides, AOverloads: Boolean): TAtlasMethodQuery;
begin
  Result.Pattern := APattern;
  Result.Overrides := AOverrides;
  Result.Overloads := AOverloads;
end;

{ TAtlasMethodGroup }

function TAtlasMethodGroup.Query: TAtlasMethodQuery;
begin
  Result := TAtlasMethodQuery.Create(Pattern, Overrides, Overloads);
end;

function TAtlasMethodGroup.Knows(const AKey: string): Boolean;
var
  mKey: string;
begin
  for mKey in Known do
  begin
    if mKey = AKey then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
