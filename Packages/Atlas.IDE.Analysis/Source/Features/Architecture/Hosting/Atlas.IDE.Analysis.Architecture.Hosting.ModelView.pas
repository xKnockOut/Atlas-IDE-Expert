/// <summary>Ansichtsmodell des Fensters „Atlas-Architektur“ ohne Steuerelemente: Pfade, Sortieren, Filtern, Wege und
/// Farben.</summary>
/// <remarks>
/// Ansichtsmodell des Fensters „Atlas-Architektur“ (#1118) ohne Steuerelemente, als Helfer am Datenmodell aus
/// Atlas.IDE.Analysis.Architecture.Contract:
/// - FullPath macht Pfade relativ zu Root absolut.
/// - Sorted sortiert die Tabellen stabil (bei Gleichstand nach Name), Matches
///   filtert nach Teilen des Unit-Namens, ShortestPath sucht den kürzesten Weg
///   über uses wie die HTML-Karte.
/// - SubsystemColor: Farbe aus Atlas.IDE.Analysis.Architecture.Hosting.Palette; die Teile
///   eines nachgeteilten Teilsystems (#1364, "parent") teilen eine Farbe
///   ("color") in helleren und dunkleren Tönen ("shade"), das Teilsystem
///   „Fundament“ (#1365, "foundation") ist neutral.
/// - Zuordnung (#1368), Angleichung (#1367) und Legende für Statuszeile und Karte.</remarks>
unit Atlas.IDE.Analysis.Architecture.Hosting.ModelView;

interface

uses
  Atlas.IDE.Analysis.Architecture.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Spalten der Tabellen, nach denen sich sortieren lässt.</summary>
  TAtlasArchColumn = (Name, Subsystem, Direct, Total, Uses_, Role);
{$SCOPEDENUMS OFF}

  TAtlasArchitectureModelView = record helper for TAtlasArchitectureModel
  public
    /// <summary>Absoluter Pfad zu einem Pfad relativ zu Root; absolute Pfade bleiben.</summary>
    function FullPath(const AFileName: string): string;
    /// <summary>Eintrag in Outliers zur Unit, -1 ohne.</summary>
    function OutlierOf(AUnit: Integer): Integer;
    /// <summary>Jedes Wort aus AFilter kommt im Namen vor (ohne Groß-/Kleinschreibung); leer passt immer.</summary>
    function Matches(AUnit: Integer; const AFilter: string): Boolean;
    /// <summary>AUnits nach AColumn, stabil: bei Gleichstand nach Name, dann Nummer.</summary>
    function Sorted(const AUnits: TArray<Integer>; AColumn: TAtlasArchColumn; ADescending: Boolean): TArray<Integer>;
    /// <summary>Name des Teilsystems, '' bei ungültiger Nummer.</summary>
    function SubsystemName(ASubsystem: Integer): string;
    /// <summary>"A → B → A" eines Zyklus.</summary>
    function CyclePath(const ACycle: TAtlasArchCycle): string;
    /// <summary>Radius einer Unit auf der Karte (wie die HTML-Karte: wächst mit gesamt abhängig).</summary>
    function NodeRadius(AUnit: Integer): Double;
    /// <summary>Kürzester Weg über uses von AFrom nach ATo (Breitensuche in der Reihenfolge von Edges, wie
    /// die HTML-Karte und find_path mit via ["uses"]). AEdges: Nummern in Edges. Ohne AImplementation nur
    /// interface-Kanten; AHidden (je Teilsystem, nil = keins) sperrt Units ausgeblendeter Teilsysteme.
    /// False ohne Weg und bei AFrom = ATo.</summary>
    function ShortestPath(AFrom, ATo: Integer; AImplementation: Boolean; const AHidden: TArray<Boolean>;
      out AEdges: TArray<Integer>): Boolean;
    /// <summary>„A → B → C“ für einen Weg aus ShortestPath.</summary>
    function PathText(AFrom: Integer; const AEdges: TArray<Integer>): string;
    /// <summary>Weg aus „Weg zwischen Symbolen“ (#1117) auf der Karte: AUnits sind die Units der Kette nach
    /// Namen. Units außerhalb des Umfangs fallen weg, direkte Wiederholungen ebenso. Zwischen zwei Units gilt
    /// die uses-Kante in einer der beiden Richtungen; ohne direkte Kante überbrückt der kürzeste Weg über uses
    /// (mit implementation). AEdges: Nummern in Edges. False, wenn keine Unit im Umfang liegt.</summary>
    function RouteOf(const ANames: TArray<string>; out AUnits, AEdges: TArray<Integer>): Boolean;
    /// <summary>„A → B → C“ zu Units aus RouteOf.</summary>
    function RouteText(const AUnits: TArray<Integer>): string;
    /// <summary>Die Unit gehört zu einem Teilsystem, das AHidden ausblendet.</summary>
    function IsHidden(AUnit: Integer; const AHidden: TArray<Boolean>): Boolean;
    /// <summary>Teilsysteme ohne die Sammelgruppe der Units ohne uses-Beziehung (Regler „Feinheit“).</summary>
    function SubsystemCount: Integer;
    /// <summary>Farbe des Teilsystems in Karte und Legende (Farbfamilie bei Nachteilung, #1364).</summary>
    function SubsystemColor(ASubsystem: Integer; ADark: Boolean): Cardinal;
    /// <summary>Die Kante führt ins oder aus dem Teilsystem „Fundament“ (#1365).</summary>
    function TouchesFoundation(const AEdge: TAtlasArchEdge): Boolean;
    /// <summary>Es gibt ein Teilsystem „Fundament“.</summary>
    function HasFoundation: Boolean;
    /// <summary>Der Server hat die Zuordnung mitgeschickt (architecture.explainAssignment, #1368).</summary>
    function HasAssignment: Boolean;
    /// <summary>Zeitpunkt der Angleichung (#1367) als „2026-10-29 14:23“; '' ohne.</summary>
    function AlignedText: string;
    /// <summary>Zeile des eigenen bzw. des stärksten anderen zählenden Teilsystems in Units[AUnit].Assignment;
    /// -1 ohne.</summary>
    function OwnRow(AUnit: Integer): Integer;
    /// <summary>Erste Zeile der Zuordnung von AUnit zu einem anderen Teilsystem, die zählt (Rivale); -1 ohne.</summary>
    function RivalRow(AUnit: Integer): Integer;
    /// <summary>Reihenfolge der Legende: wie Subsystems, die Teile eines nachgeteilten Teilsystems (gleicher
    /// Parent) zusammen an der Stelle des ersten Teils.</summary>
    function LegendOrder: TArray<Integer>;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Defaults,
  System.Generics.Collections,
  Atlas.IDE.Analysis.Architecture.Hosting.Palette;

const
  // Knotenradius in logischen Pixeln: Mindestmaß plus Zuwachs je Wurzel der abhängigen Units (gesamt).
  cMinNodeRadius = 5;
  cNodeRadiusPerRootTotal = 1.8;
  // "YYYY-MM-DD HH:MM" aus einem ISO-Zeitstempel.
  cMinuteTextLength = 16;

{ TAtlasArchitectureModelView }

function TAtlasArchitectureModelView.FullPath(const AFileName: string): string;
var
  mName: string;
begin
  mName := StringReplace(AFileName, '/', PathDelim, [rfReplaceAll]);
  mName := StringReplace(mName, '\', PathDelim, [rfReplaceAll]);
  if (mName = '') or (Root = '') or (mName[1] = PathDelim) or ((Length(mName) > 1) and (mName[2] = ':')) then
  begin
    Exit(mName);
  end;
  Result := IncludeTrailingPathDelimiter(Root) + mName;
end;

function TAtlasArchitectureModelView.OutlierOf(AUnit: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Outliers) do
  begin
    if Outliers[mIndex].Unit_ = AUnit then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasArchitectureModelView.Matches(AUnit: Integer; const AFilter: string): Boolean;
var
  mWord, mName: string;
begin
  if (AUnit < 0) or (AUnit > High(Units)) then
  begin
    Exit(False);
  end;
  mName := LowerCase(Units[AUnit].Name);
  for mWord in LowerCase(AFilter).Split([' '], TStringSplitOptions.ExcludeEmpty) do
  begin
    if Pos(mWord, mName) = 0 then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function TAtlasArchitectureModelView.Sorted(const AUnits: TArray<Integer>; AColumn: TAtlasArchColumn;
  ADescending: Boolean): TArray<Integer>;
var
  mModel: TAtlasArchitectureModel;
begin
  Result := Copy(AUnits);
  mModel := Self;
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    var
      Left, Right: TAtlasArchUnit;
    begin
      Left := mModel.Units[ALeft];
      Right := mModel.Units[ARight];
      case AColumn of
        TAtlasArchColumn.Subsystem:
          Result := CompareText(mModel.SubsystemName(Left.Subsystem), mModel.SubsystemName(Right.Subsystem));
        TAtlasArchColumn.Direct:
          Result := CompareValue(Left.Direct, Right.Direct);
        TAtlasArchColumn.Total:
          Result := CompareValue(Left.Total, Right.Total);
        TAtlasArchColumn.Uses_:
          Result := CompareValue(Left.Uses_, Right.Uses_);
        TAtlasArchColumn.Role:
          Result := CompareText(Left.Role, Right.Role);
      else
        Result := 0;
      end;
      if ADescending then
      begin
        Result := -Result;
      end;
      // Gleichstand eindeutig: TArray.Sort ist nicht stabil.
      if Result = 0 then
      begin
        Result := CompareText(Left.Name, Right.Name);
      end;
      if (Result <> 0) and ADescending and (AColumn = TAtlasArchColumn.Name) then
      begin
        Result := -Result;
      end;
      if Result = 0 then
      begin
        Result := CompareValue(ALeft, ARight);
      end;
    end));
end;

function TAtlasArchitectureModelView.SubsystemName(ASubsystem: Integer): string;
begin
  if (ASubsystem >= 0) and (ASubsystem < Length(Subsystems)) then
  begin
    Result := Subsystems[ASubsystem].Name;
  end
  else
  begin
    Result := '';
  end;
end;

function TAtlasArchitectureModelView.CyclePath(const ACycle: TAtlasArchCycle): string;
var
  mMember: Integer;
begin
  Result := '';
  for mMember in ACycle.Units do
  begin
    if (mMember >= 0) and (mMember < Length(Units)) then
    begin
      if Result <> '' then
      begin
        Result := Result + ' → ';
      end;
      Result := Result + Units[mMember].Name;
    end;
  end;
  if (Length(ACycle.Units) > 0) and (ACycle.Units[0] >= 0) and (ACycle.Units[0] < Length(Units)) then
  begin
    Result := Result + ' → ' + Units[ACycle.Units[0]].Name;
  end;
end;

function TAtlasArchitectureModelView.NodeRadius(AUnit: Integer): Double;
begin
  if (AUnit < 0) or (AUnit > High(Units)) then
  begin
    Exit(cMinNodeRadius);
  end;
  Result := cMinNodeRadius + Sqrt(Max(0, Units[AUnit].Total)) * cNodeRadiusPerRootTotal;
end;

function TAtlasArchitectureModelView.PathText(AFrom: Integer; const AEdges: TArray<Integer>): string;
var
  mEdge: Integer;
begin
  Result := '';
  if (AFrom < 0) or (AFrom > High(Units)) then
  begin
    Exit;
  end;
  Result := Units[AFrom].Name;
  for mEdge in AEdges do
  begin
    if (mEdge >= 0) and (mEdge <= High(Edges)) then
    begin
      Result := Result + ' → ' + Units[Edges[mEdge].Target].Name;
    end;
  end;
end;

/// <summary>Je Unit die Nummern der Kanten, die von ihr ausgehen.</summary>
function OutgoingOf(const AModel: TAtlasArchitectureModel): TArray<TArray<Integer>>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AModel.Units));
  for mIndex := 0 to High(AModel.Edges) do
  begin
    Result[AModel.Edges[mIndex].Source] := Result[AModel.Edges[mIndex].Source] + [mIndex];
  end;
end;

/// <summary>Kanten von AFrom nach ATo rückwärts aus APrevious (Kante, über die eine Unit erreicht wurde).</summary>
function PathBack(const AModel: TAtlasArchitectureModel; AFrom, ATo: Integer;
  const APrevious: TArray<Integer>): TArray<Integer>;
var
  mCurrent: Integer;
begin
  Result := nil;
  mCurrent := ATo;
  while mCurrent <> AFrom do
  begin
    Result := TArray<Integer>.Create(APrevious[mCurrent]) + Result;
    mCurrent := AModel.Edges[APrevious[mCurrent]].Source;
  end;
end;

function TAtlasArchitectureModelView.ShortestPath(AFrom, ATo: Integer; AImplementation: Boolean;
  const AHidden: TArray<Boolean>; out AEdges: TArray<Integer>): Boolean;
var
  mOutgoing: TArray<TArray<Integer>>;
  mPrevious, mQueue: TArray<Integer>;
  mHead, mTail, mEdge, mTarget: Integer;
  mReached: TArray<Boolean>;
begin
  AEdges := nil;
  Result := False;
  if not ValidUnit(AFrom) or not ValidUnit(ATo) or (AFrom = ATo) then
  begin
    Exit;
  end;
  mOutgoing := OutgoingOf(Self);
  SetLength(mPrevious, Length(Units));
  SetLength(mReached, Length(Units));
  SetLength(mQueue, Length(Units));
  mReached[AFrom] := True;
  mPrevious[AFrom] := -1;
  mQueue[0] := AFrom;
  mHead := 0;
  mTail := 1;
  while (mHead < mTail) and not mReached[ATo] do
  begin
    for mEdge in mOutgoing[mQueue[mHead]] do
    begin
      mTarget := Edges[mEdge].Target;
      if not mReached[mTarget] and (AImplementation or Edges[mEdge].Interface_) and not IsHidden(mTarget, AHidden) then
      begin
        mReached[mTarget] := True;
        mPrevious[mTarget] := mEdge;
        mQueue[mTail] := mTarget;
        Inc(mTail);
      end;
    end;
    Inc(mHead);
  end;
  Result := mReached[ATo];
  if Result then
  begin
    AEdges := PathBack(Self, AFrom, ATo, mPrevious);
  end;
end;

function TAtlasArchitectureModelView.RouteText(const AUnits: TArray<Integer>): string;
var
  mUnit_: Integer;
begin
  Result := '';
  for mUnit_ in AUnits do
  begin
    if (mUnit_ >= 0) and (mUnit_ <= High(Units)) then
    begin
      if Result <> '' then
      begin
        Result := Result + ' → ';
      end;
      Result := Result + Units[mUnit_].Name;
    end;
  end;
end;

/// <summary>Nummer der Kante ASource → ATarget, -1 ohne.</summary>
function EdgeFromTo(const AModel: TAtlasArchitectureModel; ASource, ATarget: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AModel.Edges) do
  begin
    if (AModel.Edges[mIndex].Source = ASource) and (AModel.Edges[mIndex].Target = ATarget) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Schritt von APrevious zu AUnit an den Weg hängen: direkte Kante (vorwärts zuerst; ein Weg über
/// Vererbung oder Umsetzung kann auch gegen die uses-Richtung laufen), sonst die kürzeste Brücke.</summary>
procedure AppendStep(const AModel: TAtlasArchitectureModel; APrevious, AUnit: Integer;
  var AUnits, AEdges: TArray<Integer>);
var
  mDirect, mEdge: Integer;
  mBridge: TArray<Integer>;
begin
  mDirect := EdgeFromTo(AModel, APrevious, AUnit);
  if mDirect < 0 then
  begin
    mDirect := EdgeFromTo(AModel, AUnit, APrevious);
  end;
  if mDirect >= 0 then
  begin
    AEdges := AEdges + [mDirect];
    Exit;
  end;
  if not AModel.ShortestPath(APrevious, AUnit, True, nil, mBridge) then
  begin
    Exit;
  end;
  for mEdge in mBridge do
  begin
    AEdges := AEdges + [mEdge];
    // Zwischen-Units der Brücke gehören zum Weg (Ziel der letzten Kante ist AUnit selbst).
    if AModel.Edges[mEdge].Target <> AUnit then
    begin
      AUnits := AUnits + [AModel.Edges[mEdge].Target];
    end;
  end;
end;

function TAtlasArchitectureModelView.RouteOf(const ANames: TArray<string>; out AUnits,
  AEdges: TArray<Integer>): Boolean;
var
  mName: string;
  mUnit: Integer;
begin
  AUnits := nil;
  AEdges := nil;
  for mName in ANames do
  begin
    mUnit := IndexOf(mName);
    if (mUnit < 0) or ((Length(AUnits) > 0) and (AUnits[High(AUnits)] = mUnit)) then
    begin
      Continue;
    end;
    if Length(AUnits) > 0 then
    begin
      AppendStep(Self, AUnits[High(AUnits)], mUnit, AUnits, AEdges);
    end;
    AUnits := AUnits + [mUnit];
  end;
  Result := Length(AUnits) > 0;
end;

function TAtlasArchitectureModelView.IsHidden(AUnit: Integer; const AHidden: TArray<Boolean>): Boolean;
var
  mSubsystem: Integer;
begin
  Result := False;
  if (AUnit < 0) or (AUnit > High(Units)) then
  begin
    Exit;
  end;
  mSubsystem := Units[AUnit].Subsystem;
  Result := (mSubsystem >= 0) and (mSubsystem < Length(AHidden)) and AHidden[mSubsystem];
end;

function TAtlasArchitectureModelView.SubsystemCount: Integer;
var
  mSubsystem: TAtlasArchSubsystem;
begin
  Result := 0;
  for mSubsystem in Subsystems do
  begin
    if not mSubsystem.Isolated then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasArchitectureModelView.SubsystemColor(ASubsystem: Integer; ADark: Boolean): Cardinal;
begin
  if (ASubsystem >= 0) and (ASubsystem < Length(Subsystems)) and Subsystems[ASubsystem].Foundation then
  begin
    Result := TAtlasArchitecturePalette.FoundationColor(ADark);
  end
  else if (ASubsystem >= 0) and (ASubsystem < Length(Subsystems)) then
  begin
    Result := TAtlasArchitecturePalette.Color(Subsystems[ASubsystem].ColorSlot, Subsystems[ASubsystem].Shade, ADark);
  end
  else
  begin
    Result := TAtlasArchitecturePalette.Color(ASubsystem, ADark);
  end;
end;

function TAtlasArchitectureModelView.TouchesFoundation(const AEdge: TAtlasArchEdge): Boolean;

  function InFoundation(AUnit: Integer): Boolean;
  begin
    Result := (AUnit >= 0) and (AUnit < Length(Units)) and (Units[AUnit].Subsystem >= 0) and
      (Units[AUnit].Subsystem < Length(Subsystems)) and Subsystems[Units[AUnit].Subsystem].Foundation;
  end;

begin
  Result := InFoundation(AEdge.Source) or InFoundation(AEdge.Target);
end;

function TAtlasArchitectureModelView.HasFoundation: Boolean;
var
  mSubsystem: TAtlasArchSubsystem;
begin
  Result := False;
  for mSubsystem in Subsystems do
  begin
    if mSubsystem.Foundation then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasArchitectureModelView.HasAssignment: Boolean;
var
  mUnit: TAtlasArchUnit;
begin
  Result := False;
  for mUnit in Units do
  begin
    if Length(mUnit.Assignment) > 0 then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasArchitectureModelView.AlignedText: string;
begin
  Result := '';
  if AlignedSource <> '' then
  begin
    Result := Copy(StringReplace(AlignedAt, 'T', ' ', []), 1, cMinuteTextLength);
  end;
end;

function TAtlasArchitectureModelView.OwnRow(AUnit: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if (AUnit < 0) or (AUnit >= Length(Units)) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Units[AUnit].Assignment) do
  begin
    if Units[AUnit].Assignment[mIndex].Subsystem = Units[AUnit].Subsystem then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasArchitectureModelView.RivalRow(AUnit: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if (AUnit < 0) or (AUnit >= Length(Units)) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Units[AUnit].Assignment) do
  begin
    if (Units[AUnit].Assignment[mIndex].Subsystem <> Units[AUnit].Subsystem) and
      Units[AUnit].Assignment[mIndex].Counts then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasArchitectureModelView.LegendOrder: TArray<Integer>;
var
  mIndex, mOther: Integer;
  mDone: TArray<Boolean>;
begin
  Result := nil;
  SetLength(mDone, Length(Subsystems));
  for mIndex := 0 to High(Subsystems) do
  begin
    if mDone[mIndex] then
    begin
      Continue;
    end;
    Result := Result + [mIndex];
    mDone[mIndex] := True;
    if Subsystems[mIndex].Parent = '' then
    begin
      Continue;
    end;
    for mOther := mIndex + 1 to High(Subsystems) do
    begin
      if not mDone[mOther] and SameText(Subsystems[mOther].Parent, Subsystems[mIndex].Parent) then
      begin
        Result := Result + [mOther];
        mDone[mOther] := True;
      end;
    end;
  end;
end;

end.
