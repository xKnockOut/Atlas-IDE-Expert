/// <summary>Modell der Architekturübersicht (#1118, #3096): Units, Kanten, Teilsysteme, Zyklen und Abfragen auf dem
/// fertigen Stand.</summary>
/// <remarks>
/// Modell der Architekturübersicht (#1118, #3096): Units, Kanten, Teilsysteme,
/// Ausreißer, Zuordnung, Zyklen und Querverbindungen samt Abfragen auf dem
/// fertigen Stand. Berechnet wird in Atlas.Common.Architecture.Overview.</remarks>
unit Atlas.Common.Architecture.Overview.Model;

interface

{$SCOPEDENUMS ON}

uses
  Atlas.Common.Architecture.Grouping,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Architecture.UsesLocator;

type
  TOverviewUnitRole = (None, Foundation, Hub);

  TOverviewUnit = record
    Name: string;
    FileName: string;
    Library_: Boolean;
    /// <summary>Knotennummer im Uses-Graphen.</summary>
    Node: Integer;
    Subsystem: Integer;
    /// <summary>Units, die diese direkt verwenden.</summary>
    Direct: Integer;
    /// <summary>Units, die neu übersetzt werden, wenn sich ihr interface ändert.</summary>
    Total: Integer;
    /// <summary>Units, die diese direkt verwendet.</summary>
    Uses_: Integer;
    Role: TOverviewUnitRole;
  end;

  /// <summary>Kante zwischen zwei Units der Übersicht (Nummern in TArchitectureOverview.Units).</summary>
  TOverviewEdge = record
    Source: Integer;
    Target: Integer;
    Section: TUsesSection;
    /// <summary>Fundstelle des uses-Eintrags; nur bei Zyklen und Querverbindungen gesucht.</summary>
    Located: Boolean;
    Location: TUsesLocation;
  end;

  TOverviewSubsystem = record
    Name: string;
    /// <summary>Units nach gesamt abhängig absteigend, dann nach Name.</summary>
    Units: TArray<Integer>;
    /// <summary>Unit mit den meisten Abhängigen.</summary>
    Central: Integer;
    InnerEdges: Integer;
    OuterEdges: Integer;
    /// <summary>Anteil der Kanten der Units, die im Teilsystem bleiben (0..1).</summary>
    Cohesion: Double;
    /// <summary>Sammelgruppe der Units ohne uses-Beziehung im Umfang (Name
    /// TArchitectureAnalyzer.cIsolatedName).</summary>
    Isolated: Boolean;
    /// <summary>Name des ursprünglichen Teilsystems, wenn dieses nachgeteilt wurde (#1364); '' sonst.</summary>
    Parent: string;
    /// <summary>Farbe der Karte (Nummer in der Palette); die Teile eines Teilsystems teilen sie.</summary>
    ColorSlot: Integer;
    /// <summary>Farbton innerhalb der Farbfamilie: 0 = Grundfarbe, positiv heller, negativ dunkler.</summary>
    Shade: Integer;
    /// <summary>Teilsystem „Fundament“ der übergreifenden Fundament-Units (#1365, Foundations = Separate); ohne
    /// Zusammenhalt (Cohesion 0), ColorSlot -1 (neutrale Farbe).</summary>
    Foundation: Boolean;
  end;

  TOverviewOutlierReason = (Namespace, Edges);

  TOverviewOutlier = record
    Unit_: Integer;
    /// <summary>Teilsystem, wohin die Unit nach ihren Kanten bzw. ihrem Namensraum gehört.</summary>
    Suggested: Integer;
    Reason: TOverviewOutlierReason;
    /// <summary>Kanten ins eigene bzw. ins vorgeschlagene Teilsystem.</summary>
    Inside: Integer;
    Toward: Integer;
  end;

  /// <summary>Kanten einer Unit zu einem Teilsystem (#1368), ein- und ausgehend zusammen wie bei der Gruppierung.
  /// </summary>
  TOverviewAssignmentRow = record
    Subsystem: Integer;
    Interfaces: Integer;
    Implementations: Integer;
    /// <summary>Gewichtete Summe (interface 2, implementation 1).</summary>
    Sum: Integer;
    /// <summary>False bei Kanten zum Teilsystem „Fundament“: Sie zählen bei der Zuordnung nicht (#1365).</summary>
    Counts: Boolean;
    /// <summary>Zahl der Kanten (ungewichtet).</summary>
    function Edges: Integer;
  end;

  /// <summary>Warum eine Unit in ihrem Teilsystem liegt (#1368).</summary>
  TOverviewAssignment = record
    /// <summary>Teilsysteme mit Kanten der Unit, nach Summe absteigend, bei Gleichstand nach Name; das eigene
    /// steht immer darin (auch ohne Kanten).</summary>
    Rows: TArray<TOverviewAssignmentRow>;
    /// <summary>Stelle des eigenen Teilsystems in Rows; -1 ohne Daten.</summary>
    Own: Integer;
    /// <summary>Stelle des stärksten anderen Teilsystems, das zählt; -1 ohne.</summary>
    Rival: Integer;
    /// <summary>Knapp zugeordnet: Rival erreicht mindestens 75 % der Summe des eigenen Teilsystems.</summary>
    Close: Boolean;
    /// <summary>Gewichtete Kanten, die Rival zum Wechsel fehlen (0, wenn es schon mehr hat; bei gleich vielen 1).
    /// </summary>
    Missing: Integer;
    /// <summary>Gewichtete Kantensumme des eigenen Teilsystems; 0 ohne Daten.</summary>
    function OwnSum: Integer;
    /// <summary>Gewichtete Kantensumme des stärksten anderen Teilsystems; 0 ohne.</summary>
    function RivalSum: Integer;
  end;

  TOverviewCycle = record
    Units: TArray<Integer>;
    Edges: TArray<TOverviewEdge>;
    /// <summary>Alle Units der Komponente.</summary>
    Component: TArray<Integer>;
    InterfaceOnly: Boolean;
  end;

  TOverviewCrossReason = (Rare, AgainstDirection);

  TOverviewCrossLink = record
    Edge: TOverviewEdge;
    FromSubsystem: Integer;
    ToSubsystem: Integer;
    Reason: TOverviewCrossReason;
    /// <summary>Kanten von FromSubsystem nach ToSubsystem bzw. zurück.</summary>
    Forward: Integer;
    Backward: Integer;
  end;

  /// <summary>Steckbrief einer Unit (MCP unit, Klick in der Karte).</summary>
  TOverviewProfile = record
    Unit_: Integer;
    DependsOn: TArray<Integer>;
    UsedBy: TArray<Integer>;
    Cycles: TArray<Integer>;
    CrossLinks: TArray<Integer>;
    /// <summary>Nummer in Outliers; -1, wenn die Unit kein Ausreißer ist.</summary>
    Outlier: Integer;
  end;

  TArchitectureOverview = record
    Title: string;
    /// <summary>Ordner, gegen den Pfade relativ angezeigt werden.</summary>
    Root: string;
    Scope: string;
    IncludeLibrary: Boolean;
    Excludes: TArray<string>;
    Generation: Int64;
    DurationMs: Int64;
    /// <summary>Zeitpunkt der Berechnung (für den Kopf des Berichts).</summary>
    Created: TDateTime;
    /// <summary>Verwendete Einstellungen der Gruppierung.</summary>
    Grouping: TArchitectureGrouping;
    Units: TArray<TOverviewUnit>;
    Edges: TArray<TOverviewEdge>;
    /// <summary>Die zentralsten Units (höchstens CentralCount), nach gesamt abhängig absteigend.</summary>
    Central: TArray<Integer>;
    Subsystems: TArray<TOverviewSubsystem>;
    Outliers: TArray<TOverviewOutlier>;
    Cycles: TArray<TOverviewCycle>;
    CrossLinks: TArray<TOverviewCrossLink>;
    /// <summary>Je Unit ihre Kanten je Teilsystem (#1368); daraus ergeben sich auch die Ausreißer.</summary>
    Assignments: TArray<TOverviewAssignment>;
    /// <summary>Zuordnung in Bericht, Fenster und get_architecture zeigen (architecture.explainAssignment).
    /// </summary>
    ExplainAssignment: Boolean;
    /// <summary>Angleichung an einen vorigen Stand (#1367): Herkunft ('' = keine,
    /// TArchitectureAnalyzer.cAlignedBaseline oder cAlignedLast), Zeitpunkt des Stands und Zahl der Teilsysteme, die
    /// Name oder Farbe behielten.</summary>
    AlignedSource: string;
    AlignedAt: TDateTime;
    AlignedKept: Integer;
    /// <summary>Teilsysteme an einen vorigen Stand angeglichen (AlignedSource gesetzt).</summary>
    function IsAligned: Boolean;
    /// <summary>Unit mit diesem Namen (ohne Groß-/Kleinschreibung); -1 ohne.</summary>
    function IndexOf(const AName: string): Integer;
    /// <summary>Zuordnung der Unit; Own = -1, wenn die Übersicht keine hat (gespeicherter Stand).</summary>
    function Assignment(AUnit: Integer): TOverviewAssignment;
    /// <summary>ExplainAssignment und Zuordnungen für alle Units vorhanden.</summary>
    function ShowsAssignment: Boolean;
    /// <summary>Zahl der knapp zugeordneten Units.</summary>
    function CloseCount: Integer;
    /// <summary>Steckbrief der Unit AUnit: verwendete und verwendende Units (ohne Doppel), ihre Zyklen,
    /// Querverbindungen und ob sie ein Ausreißer ist.</summary>
    function Profile(AUnit: Integer): TOverviewProfile;
    /// <summary>Pfad relativ zu Root mit /, sonst unverändert.</summary>
    function RelativePath(const AFileName: string): string;
    /// <summary>Zahl der uses-Kanten.</summary>
    function EdgeCount: Integer;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Arrays;

{ TArchitectureOverview }

function TArchitectureOverview.IsAligned: Boolean;
begin
  Result := AlignedSource <> '';
end;

function TArchitectureOverview.IndexOf(const AName: string): Integer;
begin
  Result := TTextArrays.IndexOfText<TOverviewUnit>(Units, AName,
    function(AUnit: TOverviewUnit): string
    begin
      Result := AUnit.Name;
    end);
end;

function TArchitectureOverview.Assignment(AUnit: Integer): TOverviewAssignment;
begin
  if (AUnit >= 0) and (AUnit < Length(Assignments)) then
  begin
    Exit(Assignments[AUnit]);
  end;
  Result := Default(TOverviewAssignment);
  Result.Own := -1;
  Result.Rival := -1;
end;

/// <summary>Nummern der Zyklen, zu deren Komponente AUnit gehört.</summary>
function CyclesWith(const ACycles: TArray<TOverviewCycle>; AUnit: Integer): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(ACycles) do
  begin
    if TTextArrays.ContainsInteger(ACycles[mIndex].Component, AUnit) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

/// <summary>Nummern der Querverbindungen, die bei AUnit beginnen oder enden.</summary>
function CrossLinksWith(const ALinks: TArray<TOverviewCrossLink>; AUnit: Integer): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(ALinks) do
  begin
    if (ALinks[mIndex].Edge.Source = AUnit) or (ALinks[mIndex].Edge.Target = AUnit) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

/// <summary>Nummer des (letzten) Ausreißers zu AUnit; -1 ohne.</summary>
function OutlierOf(const AOutliers: TArray<TOverviewOutlier>; AUnit: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AOutliers) do
  begin
    if AOutliers[mIndex].Unit_ = AUnit then
    begin
      Result := mIndex;
    end;
  end;
end;

function TArchitectureOverview.ShowsAssignment: Boolean;
begin
  Result := ExplainAssignment and (Length(Units) > 0) and (Length(Assignments) = Length(Units));
end;

function TArchitectureOverview.CloseCount: Integer;
var
  mAssignment: TOverviewAssignment;
begin
  Result := 0;
  for mAssignment in Assignments do
  begin
    if mAssignment.Close then
    begin
      Inc(Result);
    end;
  end;
end;

function TArchitectureOverview.Profile(AUnit: Integer): TOverviewProfile;
var
  mEdge: TOverviewEdge;
begin
  Result := Default(TOverviewProfile);
  Result.Unit_ := AUnit;
  for mEdge in Edges do
  begin
    if (mEdge.Source = AUnit) and not TTextArrays.ContainsInteger(Result.DependsOn, mEdge.Target) then
    begin
      Result.DependsOn := Result.DependsOn + [mEdge.Target];
    end;
    if (mEdge.Target = AUnit) and not TTextArrays.ContainsInteger(Result.UsedBy, mEdge.Source) then
    begin
      Result.UsedBy := Result.UsedBy + [mEdge.Source];
    end;
  end;
  Result.Cycles := CyclesWith(Cycles, AUnit);
  Result.CrossLinks := CrossLinksWith(CrossLinks, AUnit);
  Result.Outlier := OutlierOf(Outliers, AUnit);
end;

function TArchitectureOverview.RelativePath(const AFileName: string): string;
var
  mRootPath, mFileName: string;
begin
  mFileName := StringReplace(AFileName, '\', '/', [rfReplaceAll]);
  mRootPath := StringReplace(Root, '\', '/', [rfReplaceAll]);
  if (mRootPath <> '') and (mRootPath[Length(mRootPath)] <> '/') then
  begin
    mRootPath := mRootPath + '/';
  end;
  if (mRootPath <> '') and StartsText(mRootPath, mFileName) then
  begin
    Result := Copy(mFileName, Length(mRootPath) + 1, MaxInt);
  end
  else
  begin
    Result := mFileName;
  end;
end;

function TArchitectureOverview.EdgeCount: Integer;
begin
  Result := Length(Edges);
end;

{ TOverviewAssignmentRow }

function TOverviewAssignmentRow.Edges: Integer;
begin
  Result := Interfaces + Implementations;
end;

{ TOverviewAssignment }

function TOverviewAssignment.OwnSum: Integer;
begin
  Result := 0;
  if Own >= 0 then
  begin
    Result := Rows[Own].Sum;
  end;
end;

function TOverviewAssignment.RivalSum: Integer;
begin
  Result := 0;
  if Rival >= 0 then
  begin
    Result := Rows[Rival].Sum;
  end;
end;

end.
