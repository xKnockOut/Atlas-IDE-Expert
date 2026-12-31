/// <summary>Haltepunkte auf Methoden als Datentypen, Verträge und Logik für das Hosting (#580, #3093).</summary>
/// <remarks>Anfrage und Antwort rechnet Atlas.IDE.Debugger.Debug.Internals.MethodBreakpoints; das Hosting erreicht sie
/// über IAtlasMethodBreakpointsLogic (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic).</remarks>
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

  /// <summary>Logik der Methoden-Haltepunkte für das Hosting.</summary>
  IAtlasMethodBreakpointsLogic = interface
    ['{5ABFA18F-5394-4DE9-9E98-E93E60967942}']
    /// <summary>JSON-Argumente für cAtlasMethodBreakpointsCommand.</summary>
    function Arguments(AValue: TAtlasMethodQuery): string;
    /// <summary>Antwort des Servers lesen; False bei fremdem Format.</summary>
    function ReadAnswer(AJson: TJSONValue; const AUriToPath: TAtlasUriToPath; out AAnswer: TAtlasMethodAnswer): Boolean;
    /// <summary>Treffer mit Quelltext, die AGroup noch nicht kennt.</summary>
    function NewHits(const AGroup: TAtlasMethodGroup; const AHits: TAtlasMethodHits): TAtlasMethodHits;
    /// <summary>Nimmt die Schlüssel von AHits zu AGroup.Known dazu (ohne Doppelte).</summary>
    procedure Learn(var AGroup: TAtlasMethodGroup; const AHits: TAtlasMethodHits);
    /// <summary>Name der Haltepunktgruppe in der IDE.</summary>
    function GroupName(AValue: string): string;
    /// <summary>Startmuster aus Ausdruck und Zeile unter dem Cursor.</summary>
    function StartPattern(const AExpression, ALine: string): string;
    /// <summary>Gehört ein Formular der IDE (Name, Klasse) zur Haltepunktliste?</summary>
    function IsBreakpointList(const AName, AClassName: string): Boolean;
    /// <summary>Neue, leere Ablage der Gruppen.</summary>
    function NewStore: IAtlasMethodGroupStore;
    /// <summary>Gruppe beim Öffnen des Dialogs aus der letzten ALast und dem Muster AStart.</summary>
    function StartGroup(const ALast: TAtlasMethodGroup; const AStart: string): TAtlasMethodGroup;
    /// <summary>AGroup mit dem Muster und den Schaltern der Suche AQuery, zu der die gezeigten Treffer gehören; was
    /// danach im Dialog geändert wurde, zählt erst nach der nächsten Suche.</summary>
    function SearchedGroup(const AGroup: TAtlasMethodGroup; const AQuery: TAtlasMethodQuery): TAtlasMethodGroup;
    /// <summary>Schon gesehene Treffer AKnown zu AGroup dazunehmen (ohne Doppelte).</summary>
    procedure MergeKnown(var AGroup: TAtlasMethodGroup; const AKnown: TArray<string>);
    /// <summary>Neuer Zustand beim Umschalten: alle ein, außer alle sind schon ein.</summary>
    function ToggleTo(const AEnabled: TArray<Boolean>): Boolean;
    /// <summary>Namen neuer Treffer für die Meldung.</summary>
    function HitNames(const AHits: TAtlasMethodHits): string;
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
