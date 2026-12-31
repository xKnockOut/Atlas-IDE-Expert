/// <summary>Vertrag des Fensters „Atlas-Architektur“: Daten der Antwort, Feinheit, Optionen und
/// IAtlasArchitectureProtocol und IAtlasArchitectureGrouping.</summary>
/// <remarks>
/// Vertrag des Fensters „Atlas-Architektur“ (#1118, #3093): die Daten der Antwort von atlas.architecture (Units,
/// Kanten, Teilsysteme, Ausreißer, Zyklen, Zuordnung, Vergleich), die Feinheit der Teilsysteme als Wert (#1366),
/// die Optionen der Befehle, IAtlasArchitectureProtocol, das Argumente baut und Antworten liest, und
/// IAtlasArchitectureGrouping für die Feinheit in settings.json. Das Fenster sieht nur diese Unit; beide Interfaces
/// stellt die Shell bereit (Atlas.IDE.Analysis.Architecture.Providers.Protocol und …Providers.Grouping). Abfragen für
/// die Ansicht (Sortieren, Filtern, Wege, Farben) stehen in
/// Atlas.IDE.Analysis.Architecture.Hosting.ModelView.</remarks>
unit Atlas.IDE.Analysis.Architecture.Contract;

interface

uses
  System.SysUtils;

const
  /// <summary>Befehl des Servers: Architektur des Projekts.</summary>
  cAtlasArchitectureCommand = 'atlas.architecture';
  /// <summary>Befehl des Servers: Bericht speichern.</summary>
  cAtlasArchitectureSaveCommand = 'atlas.architecture.saveReport';

type
  /// <summary>Regler „Feinheit“ (#1366): Stellung 0..Steps, logarithmisch über 0,2–5,0, Mitte = 1,0.</summary>
  TAtlasArchResolution = record
  public const
    cMinValue = 0.2;
    cMaxValue = 5.0;
    cSteps = 100;
  public
    /// <summary>Wert zur Stellung, auf zwei Nachkommastellen gerundet.</summary>
    class function ValueAt(APosition: Integer): Double; static;
    /// <summary>Nächste Stellung zum Wert (Werte außerhalb werden begrenzt).</summary>
    class function PositionOf(AValue: Double): Integer; static;
    /// <summary>Wert in den Grenzen; ungültig (≤ 0, NaN) = 1.</summary>
    class function Clamp(AValue: Double): Double; static;
    /// <summary>"1,0" bzw. "1.0" nach AFormat, höchstens zwei Nachkommastellen.</summary>
    class function Text(AValue: Double; const AFormat: TFormatSettings): string; static;
    /// <summary>Gleich auf zwei Nachkommastellen.</summary>
    class function Same(ALeft, ARight: Double): Boolean; static;
  end;

  /// <summary>Optionen der Befehle atlas.architecture und atlas.architecture.saveReport.</summary>
  TAtlasArchitectureOptions = record
    /// <summary>"projectGroup" oder "project".</summary>
    Scope: string;
    IncludeLibrary: Boolean;
    /// <summary>Pfad eines gespeicherten Stands (#1121); '' = architecture.baseline bzw. keiner.</summary>
    CompareWith: string;
    /// <summary>False: auch nicht mit architecture.baseline vergleichen.</summary>
    Compare: Boolean;
    /// <summary>Feinheit γ für diesen Aufruf (#1366); 0 = architecture.grouping.resolution des Servers.</summary>
    Resolution: Double;
    /// <summary>Einmal ohne Angleichung an den vorigen Stand rechnen (#1367, „Teilsysteme neu benennen“).</summary>
    RenameSubsystems: Boolean;
    /// <summary>Umfang und Bibliotheks-Units, Vergleich mit architecture.baseline, Feinheit des Servers.</summary>
    class function Create(const AScope: string; AIncludeLibrary: Boolean): TAtlasArchitectureOptions; static;
  end;

  TAtlasArchAssignmentRow = record
    Subsystem: Integer;
    Interfaces: Integer;
    Implementations: Integer;
    /// <summary>False bei Kanten zum Teilsystem „Fundament“: zählen bei der Zuordnung nicht.</summary>
    Counts: Boolean;
    /// <summary>Gewichtete Summe wie TArchitectureAnalyzer: interface 2, implementation 1.</summary>
    function Sum: Integer;
  end;

  TAtlasArchUnit = record
    Name: string;
    /// <summary>Pfad relativ zu Root mit /.</summary>
    FileName: string;
    Subsystem: Integer;
    /// <summary>Units, die die Unit direkt bzw. über eine Kette im interface-Teil brauchen.</summary>
    Direct: Integer;
    Total: Integer;
    /// <summary>Units, die die Unit selbst einbindet.</summary>
    Uses_: Integer;
    /// <summary>"foundation", "hub" oder ''.</summary>
    Role: string;
    Library_: Boolean;
    X: Double;
    Y: Double;
    /// <summary>Steht in "outliers".</summary>
    Outlier: Boolean;
    /// <summary>Gehört zu einem Zyklus.</summary>
    OnCycle: Boolean;
    /// <summary>Kanten je Teilsystem, nach Summe absteigend (#1368); leer ohne explainAssignment.</summary>
    Assignment: TArray<TAtlasArchAssignmentRow>;
    /// <summary>Knapp zugeordnet; Missing: gewichtete Kanten, die zum Wechsel fehlen (0 = schon gleich viele).
    /// </summary>
    Close: Boolean;
    Missing: Integer;
  end;

  TAtlasArchSubsystem = record
    Name: string;
    Units: TArray<Integer>;
    /// <summary>Zentralste Unit, -1 ohne.</summary>
    Central: Integer;
    Inner: Integer;
    Outer: Integer;
    /// <summary>0..1.</summary>
    Cohesion: Double;
    /// <summary>Sammelgruppe der Units ohne uses-Beziehung.</summary>
    Isolated: Boolean;
    /// <summary>Ursprüngliches Teilsystem, wenn dieses nachgeteilt wurde (#1364); '' sonst.</summary>
    Parent: string;
    /// <summary>Farbe in der Palette (ältere Daten: Nummer des Teilsystems) und Ton (0, heller +, dunkler −).</summary>
    ColorSlot: Integer;
    Shade: Integer;
    /// <summary>Teilsystem „Fundament“ der übergreifenden Fundament-Units (#1365): ohne Zusammenhalt.</summary>
    Foundation: Boolean;
    X: Double;
    Y: Double;
    R: Double;
  end;

  TAtlasArchEdge = record
    Source: Integer;
    Target: Integer;
    Interface_: Boolean;
  end;

  /// <summary>uses-Eintrag mit Fundstelle (Zyklen, Querverbindungen).</summary>
  TAtlasArchLink = record
    Source: Integer;
    Target: Integer;
    Interface_: Boolean;
    FileName: string;
    Line: Integer;
    Character: Integer;
    /// <summary>Nur Querverbindungen: Teilsysteme, Grund ("rare", "againstDirection"), Kanten hin und zurück.
    /// </summary>
    FromSubsystem: Integer;
    ToSubsystem: Integer;
    Reason: string;
    Forward: Integer;
    Backward: Integer;
  end;

  TAtlasArchCycle = record
    /// <summary>Nur über interface: Compilerfehler F2047.</summary>
    InterfaceOnly: Boolean;
    Units: TArray<Integer>;
    Edges: TArray<TAtlasArchLink>;
  end;

  TAtlasArchOutlier = record
    Unit_: Integer;
    Suggested: Integer;
    /// <summary>"namespace" oder "edges".</summary>
    Reason: string;
    Inside: Integer;
    Toward: Integer;
  end;

{$SCOPEDENUMS ON}
  TAtlasArchColumn = (Name, Subsystem, Direct, Total, Uses_, Role);
  /// <summary>Abschnitte des Vergleichs (#1121) in der Reihenfolge der Anzeige.</summary>
  TAtlasArchChangeKind = (NewCycles, RemovedCycles, NewCrossLinks, RemovedCrossLinks, NewEdges, RemovedEdges, Moves,
    Growth, NewUnits, RemovedUnits);
{$SCOPEDENUMS OFF}

  /// <summary>Eintrag eines Abschnitts im Vergleich (#1121).</summary>
  TAtlasArchChange = record
    /// <summary>Unit, „A → B“ (Kanten) oder der Weg eines Zyklus.</summary>
    Text: string;
    /// <summary>Kanten und Wechsel: Teilsystem vorher bzw. nachher; Wachstum: „gesamt abhängig“ vorher und
    /// nachher; sonst ''.</summary>
    From: string;
    To_: string;
    /// <summary>Kanten: "interface" oder "implementation"; Zyklen: "interface" bei Zyklen nur über interface.
    /// </summary>
    Section: string;
    /// <summary>Querverbindungen: "rare" oder "againstDirection".</summary>
    Reason: string;
    /// <summary>Unit des aktuellen Stands zum Springen (Quelle bzw. erste Unit), -1 ohne (entfernte Unit).
    /// </summary>
    Unit_: Integer;
  end;

  TAtlasArchChangeSection = record
    Kind: TAtlasArchChangeKind;
    Items: TArray<TAtlasArchChange>;
  end;

  TAtlasArchComparison = record
    /// <summary>Pfad des gespeicherten Stands; '' ohne Vergleich.</summary>
    Baseline: string;
    /// <summary>Meldung, wenn der Stand nicht lesbar war (dann ohne Abschnitte).</summary>
    Error: string;
    BaselineTitle: string;
    BaselineUnits: Integer;
    BaselineEdges: Integer;
    /// <summary>Feinheit γ des gespeicherten bzw. des aktuellen Stands (#1366).</summary>
    BaselineResolution: Double;
    Resolution: Double;
    /// <summary>Arten aus architecture.failOn, die vorkommen ("newCycle", "newCrossLink", …).</summary>
    Failed: TArray<string>;
    /// <summary>Alle Abschnitte in der Reihenfolge von TAtlasArchChangeKind, auch leere.</summary>
    Sections: TArray<TAtlasArchChangeSection>;
    /// <summary>Neue uses-Kanten (Nummern in Edges).</summary>
    AddedEdges: TArray<Integer>;
    /// <summary>Entfernte uses-Kanten zwischen Units, die es noch gibt.</summary>
    DroppedEdges: TArray<TAtlasArchEdge>;
    /// <summary>Ein Stand wurde gelesen und verglichen.</summary>
    function Present: Boolean;
    /// <summary>Einträge aller Abschnitte.</summary>
    function Count: Integer;
    /// <summary>Änderungen der Art AKind aus Sections; nil, wenn es keinen Abschnitt dieser Art gibt.</summary>
    function Section(AKind: TAtlasArchChangeKind): TArray<TAtlasArchChange>;
    /// <summary>Beide Stände mit verschiedener Feinheit gerechnet (#1366).</summary>
    function ResolutionDiffers: Boolean;
  end;

  TAtlasArchitectureModel = record
  public const
    cFormat = 1;
  public
    Root: string;
    Title: string;
    /// <summary>"project" oder "projectGroup".</summary>
    Scope: string;
    Created: string;
    IncludeLibrary: Boolean;
    DurationMs: Integer;
    Generation: Int64;
    EdgeCount: Integer;
    InterfaceCycles: Integer;
    /// <summary>Muster aus architecture.exclude (für die Statuszeile).</summary>
    Excludes: TArray<string>;
    /// <summary>Feinheit γ, mit der der Server gruppiert hat (#1366); 1 ohne Angabe.</summary>
    Resolution: Double;
    /// <summary>Wie die Teilsysteme gebildet werden, mit den aktiven Einstellungen (#1368, Text des Berichts);
    /// '' ohne explainAssignment.</summary>
    Explanation: string;
    /// <summary>Übrige Einstellungen der Gruppierung aus "grouping" (#1364, #1365) für die Erklärung im Fenster;
    /// Vorgaben ohne Angabe.</summary>
    MaxShare: Double;
    MinCohesion: Double;
    /// <summary>"group", "attach" oder "separate".</summary>
    Foundations: string;
    /// <summary>Angleichung an einen vorigen Stand (#1367, "aligned"): "baseline", "last" oder '' ohne; Zeitpunkt
    /// des Stands wie "created" und Zahl der Teilsysteme, die Farbe und Namen behielten.</summary>
    AlignedSource: string;
    AlignedAt: string;
    AlignedKept: Integer;
    Units: TArray<TAtlasArchUnit>;
    Edges: TArray<TAtlasArchEdge>;
    /// <summary>Zentrale Units, die zentralste zuerst.</summary>
    Central: TArray<Integer>;
    Subsystems: TArray<TAtlasArchSubsystem>;
    Outliers: TArray<TAtlasArchOutlier>;
    Cycles: TArray<TAtlasArchCycle>;
    CrossLinks: TArray<TAtlasArchLink>;
    /// <summary>Vergleich mit einem gespeicherten Stand (#1121), leer ohne.</summary>
    Comparison: TAtlasArchComparison;
    /// <summary>Nummer der Unit (ohne Groß-/Kleinschreibung), -1 ohne.</summary>
    function IndexOf(const AName: string): Integer;
    /// <summary>Ist AUnit eine Nummer in Units?</summary>
    function ValidUnit(AUnit: Integer): Boolean;
  end;

  /// <summary>Argumente und Antworten der Befehle atlas.architecture und atlas.architecture.saveReport.</summary>
  IAtlasArchitectureProtocol = interface
    ['{9D3B6E15-7A2C-4F08-B4E1-5C8A2F6D0B93}']
    /// <summary>Antwort von atlas.architecture lesen. AEnabled: false bei architecture.enabled = false (dann
    /// True ohne Daten). False bei unlesbarer Antwort oder fremdem Format.</summary>
    function Parse(const AAnswer: string; out AModel: TAtlasArchitectureModel; out AEnabled: Boolean): Boolean;
    /// <summary>[uri, {"scope", "includeLibraryUnits", "format": "json", Vergleich, "resolution"}].</summary>
    function Arguments(const AProjectUri: string; const AOptions: TAtlasArchitectureOptions): string;
    /// <summary>[uri, Datei, Optionen wie Arguments ohne "format"] für atlas.architecture.saveReport.</summary>
    function SaveArguments(const AProjectUri, AFileName: string; const AOptions: TAtlasArchitectureOptions): string;
    /// <summary>Gespeicherte Datei aus der Antwort von saveReport; '' bei Fehler.</summary>
    function SavedFile(const AAnswer: string): string;
  end;

  /// <summary>architecture.grouping in settings.json (#1366): der Server liest denselben Wert.</summary>
  IAtlasArchitectureGrouping = interface
    ['{4E0B7C52-93D1-4A6F-8C27-1D5E9A60F3B8}']
    /// <summary>Werte aus dem Text von settings.json; fehlende oder ungültige: 1 bzw. True.</summary>
    procedure Read(const AGlobalText: string; out AResolution: Double; out AShowSlider: Boolean);
    /// <summary>Text von settings.json mit neuer Feinheit; übriger Text bleibt.</summary>
    function WithResolution(const AGlobalText: string; AValue: Double): string;
  end;

implementation

uses
  System.Math;

{ TAtlasArchResolution }

class function TAtlasArchResolution.ValueAt(APosition: Integer): Double;
begin
  // 0,2 · 25^(p/Steps): Mitte 0,2 · 5 = 1,0.
  Result := cMinValue * Power(cMaxValue / cMinValue, EnsureRange(APosition, 0, cSteps) / cSteps);
  Result := Round(Result * 100) / 100;
end;

class function TAtlasArchResolution.PositionOf(AValue: Double): Integer;
begin
  Result := Round(Ln(Clamp(AValue) / cMinValue) / Ln(cMaxValue / cMinValue) * cSteps);
  Result := EnsureRange(Result, 0, cSteps);
end;

class function TAtlasArchResolution.Clamp(AValue: Double): Double;
begin
  if IsNan(AValue) or (AValue <= 0) then
  begin
    Exit(1);
  end;
  Result := EnsureRange(AValue, cMinValue, cMaxValue);
end;

class function TAtlasArchResolution.Text(AValue: Double; const AFormat: TFormatSettings): string;
begin
  Result := FormatFloat('0.0#', AValue, AFormat);
end;

class function TAtlasArchResolution.Same(ALeft, ARight: Double): Boolean;
const
  /// <summary>Halbe Einheit der zweiten Nachkommastelle.</summary>
  cTolerance = 0.005;
begin
  Result := Abs(ALeft - ARight) < cTolerance;
end;

{ TAtlasArchitectureOptions }

class function TAtlasArchitectureOptions.Create(const AScope: string;
  AIncludeLibrary: Boolean): TAtlasArchitectureOptions;
begin
  Result.Scope := AScope;
  Result.IncludeLibrary := AIncludeLibrary;
  Result.CompareWith := '';
  Result.Compare := True;
  Result.Resolution := 0;
  Result.RenameSubsystems := False;
end;

{ TAtlasArchAssignmentRow }

function TAtlasArchAssignmentRow.Sum: Integer;
begin
  Result := Interfaces * 2 + Implementations;
end;

{ TAtlasArchComparison }

function TAtlasArchComparison.Present: Boolean;
begin
  Result := (Baseline <> '') and (Error = '') and (Length(Sections) > 0);
end;

function TAtlasArchComparison.Count: Integer;
var
  mItem: TAtlasArchChangeSection;
begin
  Result := 0;
  for mItem in Sections do
  begin
    Inc(Result, Length(mItem.Items));
  end;
end;

function TAtlasArchComparison.Section(AKind: TAtlasArchChangeKind): TArray<TAtlasArchChange>;
var
  mItem: TAtlasArchChangeSection;
begin
  Result := nil;
  for mItem in Sections do
  begin
    if mItem.Kind = AKind then
    begin
      Exit(mItem.Items);
    end;
  end;
end;

{ TAtlasArchitectureModel }

function TAtlasArchitectureModel.ValidUnit(AUnit: Integer): Boolean;
begin
  Result := (AUnit >= 0) and (AUnit < Length(Units));
end;

function TAtlasArchitectureModel.IndexOf(const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Units) do
  begin
    if SameText(Units[mIndex].Name, AName) then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasArchComparison.ResolutionDiffers: Boolean;
begin
  Result := Present and not TAtlasArchResolution.Same(BaselineResolution, Resolution);
end;

end.
