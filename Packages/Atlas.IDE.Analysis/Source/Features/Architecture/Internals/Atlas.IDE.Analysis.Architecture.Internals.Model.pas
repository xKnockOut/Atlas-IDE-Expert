/// <summary>Kern des Fensters „Atlas-Architektur“ ohne VCL und OTA: liest die Antwort von atlas.architecture in
/// Datensätze.</summary>
/// <remarks>
/// Fenster „Atlas-Architektur“ (#1118), Kern ohne VCL und OTA:
/// - Parse liest die Antwort des Befehls atlas.architecture ({"enabled",
///   "root", "format": "json", "data"} mit den Daten aus
///   TArchitectureReport.Json, Format 1) in Datensätze. Pfade bleiben relativ
///   zu Root; FullPath macht sie absolut, Zeilen und Spalten sind 1-basiert
///   (0 = keine Fundstelle).
/// - Sorted sortiert die Tabellen stabil (bei Gleichstand nach Name), Matches
///   filtert nach Teilen des Unit-Namens, ShortestPath sucht den kürzesten Weg
///   über uses wie die HTML-Karte.
/// - SubsystemColor: Farbe aus Atlas.IDE.Analysis.Architecture.Hosting.Palette; die Teile
///   eines nachgeteilten Teilsystems (#1364, "parent") teilen eine Farbe
///   ("color") in helleren und dunkleren Tönen ("shade"), das Teilsystem
///   „Fundament“ (#1365, "foundation") ist neutral.
/// - Comparison: Vergleich mit einem gespeicherten Stand (#1121) aus
///   "comparison" (Daten aus TArchitectureComparer.Json), "baseline" und
///   "comparisonError" der Antwort: Abschnitte mit Einträgen (Namen statt
///   Nummern, je mit der Unit des aktuellen Stands zum Springen), dazu die
///   geänderten Kanten für die Karte (neue als Nummern in Edges, entfernte
///   zwischen Units, die es noch gibt).
/// - Feinheit der Teilsysteme (#1366): Resolution aus "grouping" der Daten;
///   Regler und settings.json in Atlas.IDE.Analysis.Architecture.Providers.Grouping. Die
///   Befehle (Atlas.IDE.Analysis.Architecture.Internals.Commands) nehmen "resolution" mit.
/// - Zuordnung (#1368): je Unit "assignment" (Kanten je Teilsystem) und
///   "close" (knapp, fehlende Kanten), dazu "explanation"; fehlen mit
///   architecture.explainAssignment = false, dann HasAssignment False.
/// - Angleichung (#1367): "aligned" (Herkunft, Zeitpunkt, behaltene
///   Teilsysteme) für die Statuszeile; RenameSubsystems in den Optionen
///   schickt "renameSubsystems" (einmal ohne Angleichung rechnen).</remarks>
unit Atlas.IDE.Analysis.Architecture.Internals.Model;

interface

uses
  Atlas.IDE.Analysis.Architecture.Contract;

type
  TAtlasArchitectureAnswer = record
  public
    /// <summary>Antwort von atlas.architecture lesen. AEnabled: false bei architecture.enabled = false (dann
    /// True ohne Daten). False bei unlesbarer Antwort oder fremdem Format.</summary>
    class function Parse(const AAnswer: string; out AModel: TAtlasArchitectureModel;
      out AEnabled: Boolean): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Math,
  System.Generics.Defaults,
  System.Generics.Collections,
  Atlas.Plugin.Settings.JsonText,
  Atlas.Text.Json;

const
  // Zeile einer Zuordnung: [Teilsystem, interface, implementation(, zählt)]; das vierte Feld fehlt bei älteren
  // Servern und gilt dann als 1.
  cAssignmentMinParts = 3;
  cAssignmentCounts = 3;
  cAssignmentMaxParts = cAssignmentCounts + 1;
  // Kante: [Quelle, Ziel, "i"/"m"].
  cEdgeParts = 3;
  // Vorgaben der Gruppierung, solange die Daten kein "grouping" haben (#1366).
  cDefaultMaxShare = 0.25;
  cDefaultMinCohesion = 0.3;

function IntsOf(const AObject: TJSONObject; const AName: string): TArray<Integer>;
var
  mItems: TJSONArray;
  mIndex: Integer;
begin
  Result := nil;
  mItems := TJsonRead.Items(AObject, AName);
  if mItems = nil then
  begin
    Exit;
  end;
  SetLength(Result, mItems.Count);
  for mIndex := 0 to mItems.Count - 1 do
  begin
    if mItems.Items[mIndex] is TJSONNumber then
    begin
      Result[mIndex] := TJSONNumber(mItems.Items[mIndex]).AsInt;
    end
    else
    begin
      Result[mIndex] := -1;
    end;
  end;
end;

function LinkOf(const AObject: TJSONObject): TAtlasArchLink;
begin
  Result := Default(TAtlasArchLink);
  Result.Source := TJsonRead.IntOr(AObject, 'source', -1);
  Result.Target := TJsonRead.IntOr(AObject, 'target', -1);
  Result.Interface_ := TJsonRead.Text(AObject, 'section') = 'interface';
  Result.FileName := TJsonRead.Text(AObject, 'file');
  Result.Line := TJsonRead.IntOr(AObject, 'line', 0);
  Result.Character := TJsonRead.IntOr(AObject, 'character', 0);
  Result.FromSubsystem := TJsonRead.IntOr(AObject, 'from', -1);
  Result.ToSubsystem := TJsonRead.IntOr(AObject, 'to', -1);
  Result.Reason := TJsonRead.Text(AObject, 'reason');
  Result.Forward := TJsonRead.IntOr(AObject, 'forward', 0);
  Result.Backward := TJsonRead.IntOr(AObject, 'backward', 0);
end;

function ValidLink(const AModel: TAtlasArchitectureModel; const ALink: TAtlasArchLink): Boolean;
begin
  Result := AModel.ValidUnit(ALink.Source) and AModel.ValidUnit(ALink.Target);
end;

function ValidSubsystem(const AModel: TAtlasArchitectureModel; ASubsystem: Integer): Boolean;
begin
  Result := (ASubsystem >= 0) and (ASubsystem < Length(AModel.Subsystems));
end;

function ValidMembers(const AModel: TAtlasArchitectureModel; const AMembers: TArray<Integer>): Boolean;
var
  mMember: Integer;
begin
  Result := False;
  for mMember in AMembers do
  begin
    if not AModel.ValidUnit(mMember) then
    begin
      Exit;
    end;
  end;
  Result := True;
end;

function ValidLinks(const AModel: TAtlasArchitectureModel; const ALinks: TArray<TAtlasArchLink>): Boolean;
var
  mLink: TAtlasArchLink;
begin
  Result := False;
  for mLink in ALinks do
  begin
    if not ValidLink(AModel, mLink) then
    begin
      Exit;
    end;
  end;
  Result := True;
end;

/// <summary>Teilsystem und Zuordnungszeilen einer Unit verweisen auf vorhandene Teilsysteme.</summary>
function ValidUnitData(const AModel: TAtlasArchitectureModel; const AItem: TAtlasArchUnit): Boolean;
var
  mRow: TAtlasArchAssignmentRow;
begin
  Result := False;
  if not ValidSubsystem(AModel, AItem.Subsystem) then
  begin
    Exit;
  end;
  for mRow in AItem.Assignment do
  begin
    if not ValidSubsystem(AModel, mRow.Subsystem) then
    begin
      Exit;
    end;
  end;
  Result := True;
end;

function ValidEdges(const AModel: TAtlasArchitectureModel): Boolean;
var
  mEdge: TAtlasArchEdge;
begin
  Result := False;
  for mEdge in AModel.Edges do
  begin
    if not AModel.ValidUnit(mEdge.Source) or not AModel.ValidUnit(mEdge.Target) then
    begin
      Exit;
    end;
  end;
  Result := True;
end;

/// <summary>Units der Teilsysteme, Zyklen und Ausreißer verweisen auf vorhandene Units.</summary>
function ValidGroups(const AModel: TAtlasArchitectureModel): Boolean;
var
  mSubsystem: TAtlasArchSubsystem;
  mCycle: TAtlasArchCycle;
  mOutlier: TAtlasArchOutlier;
begin
  Result := False;
  for mSubsystem in AModel.Subsystems do
  begin
    if not ValidMembers(AModel, mSubsystem.Units) then
    begin
      Exit;
    end;
  end;
  for mCycle in AModel.Cycles do
  begin
    if not ValidMembers(AModel, mCycle.Units) or not ValidLinks(AModel, mCycle.Edges) then
    begin
      Exit;
    end;
  end;
  for mOutlier in AModel.Outliers do
  begin
    if not AModel.ValidUnit(mOutlier.Unit_) then
    begin
      Exit;
    end;
  end;
  Result := True;
end;

/// <summary>Verweise auf Units und Teilsysteme prüfen: Ein Fenster soll an fremden Daten nicht scheitern.</summary>
function Consistent(const AModel: TAtlasArchitectureModel): Boolean;
var
  mItem: TAtlasArchUnit;
begin
  Result := False;
  for mItem in AModel.Units do
  begin
    if not ValidUnitData(AModel, mItem) then
    begin
      Exit;
    end;
  end;
  Result := ValidEdges(AModel) and ValidMembers(AModel, AModel.Central) and ValidGroups(AModel)
    and ValidLinks(AModel, AModel.CrossLinks);
end;

/// <summary>"assignment" und "close" einer Unit (#1368): [Teilsystem, interface, implementation(, 0)]. False bei
/// ungültigem Aufbau.</summary>
function AssignmentOf(AItem: TJSONObject; var AUnit: TAtlasArchUnit): Boolean;
var
  mRows, mRow: TJSONArray;
  mIndex, mPart: Integer;
  mValues: array[0..cAssignmentCounts] of Integer;
begin
  Result := True;
  if AItem.GetValue('close') is TJSONNumber then
  begin
    AUnit.Close := True;
    AUnit.Missing := TJSONNumber(AItem.GetValue('close')).AsInt;
  end;
  mRows := TJsonRead.Items(AItem, 'assignment');
  if mRows = nil then
  begin
    Exit;
  end;
  SetLength(AUnit.Assignment, mRows.Count);
  for mIndex := 0 to mRows.Count - 1 do
  begin
    if not (mRows.Items[mIndex] is TJSONArray) then
    begin
      Exit(False);
    end;
    mRow := TJSONArray(mRows.Items[mIndex]);
    if (mRow.Count < cAssignmentMinParts) or (mRow.Count > cAssignmentMaxParts) then
    begin
      Exit(False);
    end;
    mValues[cAssignmentCounts] := 1;
    for mPart := 0 to mRow.Count - 1 do
    begin
      if mRow.Items[mPart] is TJSONNumber then
      begin
        mValues[mPart] := TJSONNumber(mRow.Items[mPart]).AsInt;
      end
      else
      begin
        Exit(False);
      end;
    end;
    AUnit.Assignment[mIndex].Subsystem := mValues[0];
    AUnit.Assignment[mIndex].Interfaces := mValues[1];
    AUnit.Assignment[mIndex].Implementations := mValues[2];
    AUnit.Assignment[mIndex].Counts := mValues[cAssignmentCounts] <> 0;
  end;
end;

function ChangeOf(const AModel: TAtlasArchitectureModel; const AText, AUnit: string): TAtlasArchChange;
begin
  Result := Default(TAtlasArchChange);
  Result.Text := AText;
  Result.Unit_ := AModel.IndexOf(AUnit);
end;

/// <summary>Eintrag eines Zyklus-Abschnitts; False ohne Units.</summary>
function CycleChange(const AModel: TAtlasArchitectureModel; const AItem: TJSONObject;
  out AChange: TAtlasArchChange): Boolean;
var
  mMembers: TArray<string>;
begin
  mMembers := TJsonRead.Strings(AItem, 'units');
  Result := Length(mMembers) > 0;
  if not Result then
  begin
    AChange := Default(TAtlasArchChange);
    Exit;
  end;
  AChange := ChangeOf(AModel, string.Join(' → ', mMembers) + ' → ' + mMembers[0], mMembers[0]);
  if TJsonRead.Flag(AItem, 'interfaceOnly') then
  begin
    AChange.Section := 'interface';
  end;
end;

function UnitChange(const AModel: TAtlasArchitectureModel; const AItem: TJSONObject;
  AKind: TAtlasArchChangeKind): TAtlasArchChange;
begin
  Result := ChangeOf(AModel, TJsonRead.Text(AItem, 'unit'), TJsonRead.Text(AItem, 'unit'));
  if AKind = TAtlasArchChangeKind.Growth then
  begin
    Result.From := IntToStr(TJsonRead.IntOr(AItem, 'before', 0));
    Result.To_ := IntToStr(TJsonRead.IntOr(AItem, 'after', 0));
  end
  else
  begin
    Result.From := TJsonRead.Text(AItem, 'from');
    Result.To_ := TJsonRead.Text(AItem, 'to');
  end;
end;

function LinkChange(const AModel: TAtlasArchitectureModel; const AItem: TJSONObject): TAtlasArchChange;
begin
  Result := ChangeOf(AModel, TJsonRead.Text(AItem, 'source') + ' → ' + TJsonRead.Text(AItem, 'target'),
    TJsonRead.Text(AItem, 'source'));
  Result.From := TJsonRead.Text(AItem, 'from');
  Result.To_ := TJsonRead.Text(AItem, 'to');
  Result.Section := TJsonRead.Text(AItem, 'section');
  Result.Reason := TJsonRead.Text(AItem, 'reason');
end;

/// <summary>Ein Eintrag des Abschnitts AKind (ohne neue und entfernte Units); False, wenn er wegfällt.</summary>
function ItemChange(const AModel: TAtlasArchitectureModel; const AItem: TJSONObject; AKind: TAtlasArchChangeKind;
  out AChange: TAtlasArchChange): Boolean;
begin
  Result := True;
  case AKind of
    TAtlasArchChangeKind.NewCycles, TAtlasArchChangeKind.RemovedCycles:
      begin
        Result := CycleChange(AModel, AItem, AChange);
      end;
    TAtlasArchChangeKind.Moves, TAtlasArchChangeKind.Growth:
      begin
        AChange := UnitChange(AModel, AItem, AKind);
      end;
  else
    AChange := LinkChange(AModel, AItem);
  end;
end;

/// <summary>Einträge eines Abschnitts aus "comparison"; fremde Einträge fallen weg.</summary>
function ChangesOf(const AModel: TAtlasArchitectureModel; const AData: TJSONObject;
  AKind: TAtlasArchChangeKind): TArray<TAtlasArchChange>;
const
  cNames: array[TAtlasArchChangeKind] of string = ('newCycles', 'removedCycles', 'newCrossLinks', 'removedCrossLinks',
    'newEdges', 'removedEdges', 'moves', 'growth', 'newUnits', 'removedUnits');
var
  mItems: TJSONArray;
  mIndex: Integer;
  mChange: TAtlasArchChange;
  mName: string;
begin
  Result := nil;
  mItems := TJsonRead.Items(AData, cNames[AKind]);
  if mItems = nil then
  begin
    Exit;
  end;
  if AKind in [TAtlasArchChangeKind.NewUnits, TAtlasArchChangeKind.RemovedUnits] then
  begin
    for mName in TJsonRead.Strings(mItems) do
    begin
      Result := Result + [ChangeOf(AModel, mName, mName)];
    end;
    Exit;
  end;
  for mIndex := 0 to mItems.Count - 1 do
  begin
    if (mItems.Items[mIndex] is TJSONObject)
      and ItemChange(AModel, TJSONObject(mItems.Items[mIndex]), AKind, mChange) then
    begin
      Result := Result + [mChange];
    end;
  end;
end;

/// <summary>Kanten ([Quelle, Ziel, "i"/"m"]) unter AName, deren Units es im aktuellen Stand gibt.</summary>
function MapEdgesOf(const AModel: TAtlasArchitectureModel; const AData: TJSONObject;
  const AName: string): TArray<TAtlasArchEdge>;
var
  mItems, mPair: TJSONArray;
  mIndex: Integer;
  mEdge: TAtlasArchEdge;
begin
  Result := nil;
  mItems := TJsonRead.Items(AData, AName);
  if mItems = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mItems.Count - 1 do
  begin
    if not (mItems.Items[mIndex] is TJSONArray) then
    begin
      Continue;
    end;
    mPair := TJSONArray(mItems.Items[mIndex]);
    if mPair.Count < cEdgeParts then
    begin
      Continue;
    end;
    mEdge.Source := AModel.IndexOf(mPair.Items[0].Value);
    mEdge.Target := AModel.IndexOf(mPair.Items[1].Value);
    mEdge.Interface_ := mPair.Items[2].Value = 'i';
    if (mEdge.Source >= 0) and (mEdge.Target >= 0) then
    begin
      Result := Result + [mEdge];
    end;
  end;
end;

/// <summary>"resolution" einer Angabe; 1 ohne oder bei ungültigem Wert (Server vor #1366).</summary>
function ResolutionOf(const AObject: TJSONObject): Double;
begin
  Result := 1;
  if (AObject <> nil) and (AObject.GetValue('resolution') is TJSONNumber) then
  begin
    Result := TAtlasArchResolution.Clamp(TJsonRead.Float(AObject, 'resolution'));
  end;
end;

function ComparisonOf(const AModel: TAtlasArchitectureModel; const AAnswer: TJSONObject): TAtlasArchComparison;
var
  mData, mBaseline: TJSONObject;
  mKind: TAtlasArchChangeKind;
  mSection: TAtlasArchChangeSection;
  mEdge: TAtlasArchEdge;
  mIndex: Integer;
begin
  Result := Default(TAtlasArchComparison);
  Result.Error := TJsonRead.Text(AAnswer, 'comparisonError');
  if not (AAnswer.GetValue('comparison') is TJSONObject) then
  begin
    Exit;
  end;
  Result.Baseline := TJsonRead.Text(AAnswer, 'baseline');
  mData := TJSONObject(AAnswer.GetValue('comparison'));
  if mData.GetValue('baseline') is TJSONObject then
  begin
    mBaseline := TJSONObject(mData.GetValue('baseline'));
    Result.BaselineTitle := TJsonRead.Text(mBaseline, 'title');
    Result.BaselineUnits := TJsonRead.IntOr(mBaseline, 'units', 0);
    Result.BaselineEdges := TJsonRead.IntOr(mBaseline, 'edges', 0);
    Result.BaselineResolution := ResolutionOf(mBaseline);
  end
  else
  begin
    Result.BaselineResolution := 1;
  end;
  Result.Resolution := ResolutionOf(mData);
  Result.Failed := TJsonRead.Strings(mData, 'failed');
  for mKind := Low(TAtlasArchChangeKind) to High(TAtlasArchChangeKind) do
  begin
    mSection.Kind := mKind;
    mSection.Items := ChangesOf(AModel, mData, mKind);
    Result.Sections := Result.Sections + [mSection];
  end;
  // Neue Kanten stehen im aktuellen Stand: als Nummern in Edges, damit die Karte sie wie die übrigen zeichnet.
  for mEdge in MapEdgesOf(AModel, mData, 'addedEdges') do
  begin
    for mIndex := 0 to High(AModel.Edges) do
    begin
      if (AModel.Edges[mIndex].Source = mEdge.Source) and (AModel.Edges[mIndex].Target = mEdge.Target) then
      begin
        Result.AddedEdges := Result.AddedEdges + [mIndex];
        Break;
      end;
    end;
  end;
  Result.DroppedEdges := MapEdgesOf(AModel, mData, 'droppedEdges');
end;

{ TAtlasArchitectureModel }

/// <summary>"grouping" der Daten (#1366); fehlt es, bleiben die Vorgaben.</summary>
procedure ReadGrouping(const AData: TJSONObject; var AModel: TAtlasArchitectureModel);
var
  mItem: TJSONObject;
begin
  AModel.Resolution := 1;
  AModel.MaxShare := cDefaultMaxShare;
  AModel.MinCohesion := cDefaultMinCohesion;
  AModel.Foundations := 'separate';
  if not (AData.GetValue('grouping') is TJSONObject) then
  begin
    Exit;
  end;
  mItem := TJSONObject(AData.GetValue('grouping'));
  AModel.Resolution := ResolutionOf(mItem);
  if mItem.GetValue('maxShare') is TJSONNumber then
  begin
    AModel.MaxShare := TJSONNumber(mItem.GetValue('maxShare')).AsDouble;
  end;
  if mItem.GetValue('minCohesion') is TJSONNumber then
  begin
    AModel.MinCohesion := TJSONNumber(mItem.GetValue('minCohesion')).AsDouble;
  end;
  if TJsonRead.Text(mItem, 'foundations') <> '' then
  begin
    AModel.Foundations := TJsonRead.Text(mItem, 'foundations');
  end;
end;

/// <summary>Kopfdaten, "aligned" und "summary".</summary>
procedure ReadHeader(const AAnswer, AData: TJSONObject; var AModel: TAtlasArchitectureModel);
var
  mItem: TJSONObject;
begin
  AModel.Root := TJsonRead.Text(AAnswer, 'root');
  AModel.Title := TJsonRead.Text(AData, 'title');
  AModel.Scope := TJsonRead.Text(AData, 'scope');
  AModel.Created := TJsonRead.Text(AData, 'created');
  AModel.IncludeLibrary := TJsonRead.Flag(AData, 'includeLibrary');
  AModel.DurationMs := TJsonRead.IntOr(AData, 'durationMs', 0);
  AModel.Generation := TJsonRead.Int64Or(AData, 'generation', 0);
  AModel.Explanation := TJsonRead.Text(AData, 'explanation');
  ReadGrouping(AData, AModel);
  if AData.GetValue('aligned') is TJSONObject then
  begin
    mItem := TJSONObject(AData.GetValue('aligned'));
    AModel.AlignedSource := TJsonRead.Text(mItem, 'source');
    AModel.AlignedAt := TJsonRead.Text(mItem, 'at');
    AModel.AlignedKept := TJsonRead.IntOr(mItem, 'kept', 0);
  end;
  if AData.GetValue('summary') is TJSONObject then
  begin
    mItem := TJSONObject(AData.GetValue('summary'));
    AModel.EdgeCount := TJsonRead.IntOr(mItem, 'edges', 0);
    AModel.InterfaceCycles := TJsonRead.IntOr(mItem, 'interfaceCycles', 0);
  end;
end;

/// <summary>Eintrag AIndex von AItems als Objekt; False, wenn er keins ist.</summary>
function ObjectAt(const AItems: TJSONArray; AIndex: Integer; out AItem: TJSONObject): Boolean;
begin
  Result := AItems.Items[AIndex] is TJSONObject;
  AItem := nil;
  if Result then
  begin
    AItem := TJSONObject(AItems.Items[AIndex]);
  end;
end;

function ReadUnit(const AItem: TJSONObject; var AUnit: TAtlasArchUnit): Boolean;
begin
  AUnit.Name := TJsonRead.Text(AItem, 'name');
  AUnit.FileName := TJsonRead.Text(AItem, 'file');
  AUnit.Subsystem := TJsonRead.IntOr(AItem, 'subsystem', -1);
  AUnit.Direct := TJsonRead.IntOr(AItem, 'direct', 0);
  AUnit.Total := TJsonRead.IntOr(AItem, 'total', 0);
  AUnit.Uses_ := TJsonRead.IntOr(AItem, 'uses', 0);
  AUnit.Role := TJsonRead.Text(AItem, 'role');
  AUnit.Library_ := TJsonRead.Flag(AItem, 'library');
  AUnit.X := TJsonRead.Float(AItem, 'x');
  AUnit.Y := TJsonRead.Float(AItem, 'y');
  Result := AssignmentOf(AItem, AUnit);
end;

function ReadUnits(const AData: TJSONObject; var AModel: TAtlasArchitectureModel): Boolean;
var
  mItems: TJSONArray;
  mItem: TJSONObject;
  mIndex: Integer;
begin
  Result := True;
  mItems := TJsonRead.Items(AData, 'units');
  if mItems = nil then
  begin
    Exit;
  end;
  SetLength(AModel.Units, mItems.Count);
  for mIndex := 0 to mItems.Count - 1 do
  begin
    if not ObjectAt(mItems, mIndex, mItem) or not ReadUnit(mItem, AModel.Units[mIndex]) then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Kante [Quelle, Ziel, "i"/"m"]; False bei ungültigem Aufbau.</summary>
function ReadEdge(const AValue: TJSONValue; out AEdge: TAtlasArchEdge): Boolean;
var
  mPair: TJSONArray;
begin
  AEdge := Default(TAtlasArchEdge);
  Result := False;
  if not (AValue is TJSONArray) then
  begin
    Exit;
  end;
  mPair := TJSONArray(AValue);
  if (mPair.Count < cEdgeParts) or not (mPair.Items[0] is TJSONNumber) or not (mPair.Items[1] is TJSONNumber) then
  begin
    Exit;
  end;
  AEdge.Source := TJSONNumber(mPair.Items[0]).AsInt;
  AEdge.Target := TJSONNumber(mPair.Items[1]).AsInt;
  AEdge.Interface_ := mPair.Items[2].Value = 'i';
  Result := True;
end;

function ReadEdges(const AData: TJSONObject; var AModel: TAtlasArchitectureModel): Boolean;
var
  mItems: TJSONArray;
  mIndex: Integer;
begin
  Result := True;
  mItems := TJsonRead.Items(AData, 'edges');
  if mItems = nil then
  begin
    Exit;
  end;
  SetLength(AModel.Edges, mItems.Count);
  for mIndex := 0 to mItems.Count - 1 do
  begin
    if not ReadEdge(mItems.Items[mIndex], AModel.Edges[mIndex]) then
    begin
      Exit(False);
    end;
  end;
end;

procedure ReadExcludes(const AData: TJSONObject; var AModel: TAtlasArchitectureModel);
var
  mItems: TJSONArray;
  mIndex: Integer;
begin
  mItems := TJsonRead.Items(AData, 'excludes');
  if mItems = nil then
  begin
    Exit;
  end;
  SetLength(AModel.Excludes, mItems.Count);
  for mIndex := 0 to mItems.Count - 1 do
  begin
    AModel.Excludes[mIndex] := mItems.Items[mIndex].Value;
  end;
end;

function SubsystemOf(const AItem: TJSONObject; AIndex: Integer): TAtlasArchSubsystem;
begin
  Result := Default(TAtlasArchSubsystem);
  Result.Name := TJsonRead.Text(AItem, 'name');
  Result.Units := IntsOf(AItem, 'units');
  Result.Central := TJsonRead.IntOr(AItem, 'central', -1);
  Result.Inner := TJsonRead.IntOr(AItem, 'inner', 0);
  Result.Outer := TJsonRead.IntOr(AItem, 'outer', 0);
  Result.Cohesion := TJsonRead.Float(AItem, 'cohesion');
  Result.Isolated := TJsonRead.Flag(AItem, 'isolated');
  Result.Parent := TJsonRead.Text(AItem, 'parent');
  Result.ColorSlot := TJsonRead.IntOr(AItem, 'color', AIndex);
  Result.Shade := TJsonRead.IntOr(AItem, 'shade', 0);
  Result.Foundation := TJsonRead.Flag(AItem, 'foundation');
  Result.X := TJsonRead.Float(AItem, 'x');
  Result.Y := TJsonRead.Float(AItem, 'y');
  Result.R := TJsonRead.Float(AItem, 'r');
end;

function ReadSubsystems(const AData: TJSONObject; var AModel: TAtlasArchitectureModel): Boolean;
var
  mItems: TJSONArray;
  mItem: TJSONObject;
  mIndex: Integer;
begin
  Result := True;
  mItems := TJsonRead.Items(AData, 'subsystems');
  if mItems = nil then
  begin
    Exit;
  end;
  SetLength(AModel.Subsystems, mItems.Count);
  for mIndex := 0 to mItems.Count - 1 do
  begin
    if not ObjectAt(mItems, mIndex, mItem) then
    begin
      Exit(False);
    end;
    AModel.Subsystems[mIndex] := SubsystemOf(mItem, mIndex);
  end;
end;

function ReadOutlier(const AItem: TJSONObject): TAtlasArchOutlier;
begin
  Result := Default(TAtlasArchOutlier);
  Result.Unit_ := TJsonRead.IntOr(AItem, 'unit', -1);
  Result.Suggested := TJsonRead.IntOr(AItem, 'suggested', -1);
  Result.Reason := TJsonRead.Text(AItem, 'reason');
  Result.Inside := TJsonRead.IntOr(AItem, 'inside', 0);
  Result.Toward := TJsonRead.IntOr(AItem, 'toward', 0);
end;

function ReadOutliers(const AData: TJSONObject; var AModel: TAtlasArchitectureModel): Boolean;
var
  mItems: TJSONArray;
  mItem: TJSONObject;
  mIndex: Integer;
begin
  Result := True;
  mItems := TJsonRead.Items(AData, 'outliers');
  if mItems = nil then
  begin
    Exit;
  end;
  SetLength(AModel.Outliers, mItems.Count);
  for mIndex := 0 to mItems.Count - 1 do
  begin
    if not ObjectAt(mItems, mIndex, mItem) then
    begin
      Exit(False);
    end;
    AModel.Outliers[mIndex] := ReadOutlier(mItem);
  end;
end;

/// <summary>Verweise AItems (Objekte {"source", "target", …}) als Links; False bei einem anderen Eintrag.</summary>
function ReadLinks(const AItems: TJSONArray; out ALinks: TArray<TAtlasArchLink>): Boolean;
var
  mItem: TJSONObject;
  mIndex: Integer;
begin
  Result := True;
  ALinks := nil;
  if AItems = nil then
  begin
    Exit;
  end;
  SetLength(ALinks, AItems.Count);
  for mIndex := 0 to AItems.Count - 1 do
  begin
    if not ObjectAt(AItems, mIndex, mItem) then
    begin
      Exit(False);
    end;
    ALinks[mIndex] := LinkOf(mItem);
  end;
end;

function ReadCycles(const AData: TJSONObject; var AModel: TAtlasArchitectureModel): Boolean;
var
  mItems: TJSONArray;
  mItem: TJSONObject;
  mIndex: Integer;
begin
  Result := True;
  mItems := TJsonRead.Items(AData, 'cycles');
  if mItems = nil then
  begin
    Exit;
  end;
  SetLength(AModel.Cycles, mItems.Count);
  for mIndex := 0 to mItems.Count - 1 do
  begin
    if not ObjectAt(mItems, mIndex, mItem) then
    begin
      Exit(False);
    end;
    AModel.Cycles[mIndex].InterfaceOnly := TJsonRead.Flag(mItem, 'interfaceOnly');
    AModel.Cycles[mIndex].Units := IntsOf(mItem, 'units');
    if not ReadLinks(TJsonRead.Items(mItem, 'edges'), AModel.Cycles[mIndex].Edges) then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Ausreißer und Units auf Zyklen markieren (nach Consistent).</summary>
procedure MarkUnits(var AModel: TAtlasArchitectureModel);
var
  mIndex, mMember: Integer;
begin
  for mIndex := 0 to High(AModel.Outliers) do
  begin
    AModel.Units[AModel.Outliers[mIndex].Unit_].Outlier := True;
  end;
  for mIndex := 0 to High(AModel.Cycles) do
  begin
    for mMember in AModel.Cycles[mIndex].Units do
    begin
      AModel.Units[mMember].OnCycle := True;
    end;
  end;
end;

/// <summary>Teile von "data" nacheinander; False beim ersten ungültigen.</summary>
function ReadData(const AAnswer, AData: TJSONObject; var AModel: TAtlasArchitectureModel): Boolean;
begin
  ReadHeader(AAnswer, AData, AModel);
  Result := ReadUnits(AData, AModel) and ReadEdges(AData, AModel);
  if not Result then
  begin
    Exit;
  end;
  AModel.Central := IntsOf(AData, 'central');
  ReadExcludes(AData, AModel);
  Result := ReadSubsystems(AData, AModel) and ReadOutliers(AData, AModel) and ReadCycles(AData, AModel)
    and ReadLinks(TJsonRead.Items(AData, 'crossLinks'), AModel.CrossLinks) and Consistent(AModel);
  if Result then
  begin
    MarkUnits(AModel);
    AModel.Comparison := ComparisonOf(AModel, AAnswer);
  end;
end;

{ TAtlasArchitectureModel }

class function TAtlasArchitectureAnswer.Parse(const AAnswer: string; out AModel: TAtlasArchitectureModel;
  out AEnabled: Boolean): Boolean;
var
  mRoot: TJSONValue;
  mAnswer: TJSONObject;
begin
  AModel := Default(TAtlasArchitectureModel);
  AEnabled := False;
  Result := False;
  mRoot := TJSONObject.ParseJSONValue(AAnswer);
  try
    if not (mRoot is TJSONObject) then
    begin
      Exit;
    end;
    mAnswer := TJSONObject(mRoot);
    AEnabled := TJsonRead.Flag(mAnswer, 'enabled');
    if not AEnabled then
    begin
      Exit(mAnswer.GetValue('enabled') is TJSONBool);
    end;
    Result := (mAnswer.GetValue('data') is TJSONObject)
      and (TJsonRead.IntOr(TJSONObject(mAnswer.GetValue('data')), 'format', 0) = TAtlasArchitectureModel.cFormat)
      and ReadData(mAnswer, TJSONObject(mAnswer.GetValue('data')), AModel);
  finally
    mRoot.Free;
    if not Result then
    begin
      AModel := Default(TAtlasArchitectureModel);
    end;
  end;
end;

end.
