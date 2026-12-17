/// <summary>Liest den Zeilenbericht von Measure-Coverage.sh und die Untergrenzen und rechnet Abdeckung je Bereich, je
/// Unit und je Routine.</summary>
/// <remarks>
/// Testabdeckung aus einem Bericht von Tools/Linux/Measure-Coverage.sh (#4054) für get_test_coverage und --coverage.
///
/// Coverage-Report.py legt im Ausgabeordner coverage-lines.json ab: je Unit die Zeilen mit Code und die ausgeführten
/// Zeilen (ab 1, aufsteigend), dazu Bereich und Pfad relativ zum Repository:
///   {"format": 1, "units": [{"unit": "Atlas.Text.Foo", "area": "Atlas.Text",
///                            "file": "Packages/Atlas.Text/Source/Atlas.Text.Foo.pas",
///                            "lines": [10, 11, 14], "executed": [10, 11]}]}
/// Die Untergrenzen je Bereich stehen in Tools/Linux/CoverageBaseline.json ({"tolerance", "total", "areas"}).
/// Hier wird nur gelesen und gerechnet: Bereiche mit Abstand zur Untergrenze, Units eines Bereichs und die fehlenden
/// Zeilen einer Unit je Routine (Name und Zeilenbereich aus dem Symbolindex).</remarks>
unit Atlas.Common.Testing.Coverage;

interface

uses
  System.SysUtils,
  Atlas.Common.Index.Contract;

type
  /// <summary>Zeilen einer Unit aus coverage-lines.json (ab 1, aufsteigend).</summary>
  TTestCoverageUnit = record
    UnitName: string;
    Area: string;
    /// <summary>Pfad relativ zum Repository mit "/".</summary>
    FileName: string;
    Lines: TArray<Integer>;
    Executed: TArray<Integer>;
    /// <summary>Anteil der ausgeführten Zeilen in Prozent; 0 ohne Zeilen.</summary>
    function Percent: Double;
    /// <summary>Zeilen mit Code, die nicht ausgeführt wurden, aufsteigend.</summary>
    function Missing: TArray<Integer>;
  end;

  /// <summary>Ein Bereich der Messung mit seiner Untergrenze aus CoverageBaseline.json.</summary>
  TTestCoverageArea = record
    Name: string;
    Units: Integer;
    Lines: Integer;
    Executed: Integer;
    HasFloor: Boolean;
    Floor: Double;
    /// <summary>Anteil der ausgeführten Zeilen in Prozent; 0 ohne Zeilen.</summary>
    function Percent: Double;
    /// <summary>Gemessen minus Untergrenze in Prozentpunkten; 0 ohne Untergrenze.</summary>
    function Gap: Double;
  end;

  /// <summary>Fehlende Zeilen einer Routine; Name '' für Zeilen außerhalb jeder Routine (initialization, Konstanten).
  /// </summary>
  TTestCoverageRoutine = record
    /// <summary>TFoo.Bar bzw. Bar.</summary>
    Name: string;
    /// <summary>Erste und letzte Zeile der Routine (ab 1); 0 ohne Routine.</summary>
    StartLine: Integer;
    EndLine: Integer;
    /// <summary>Zeilen mit Code in der Routine und davon ausgeführte.</summary>
    Lines: Integer;
    Executed: Integer;
    Missing: TArray<Integer>;
  end;

  /// <summary>Inhalt von CoverageBaseline.json.</summary>
  TTestCoverageBaseline = record
    Tolerance: Double;
    Total: Double;
    HasTotal: Boolean;
    Areas: TArray<string>;
    Floors: TArray<Double>;
    /// <summary>Untergrenze des Bereichs AArea (Groß-/Kleinschreibung egal); False ohne Eintrag.</summary>
    function TryFloor(const AArea: string; out AFloor: Double): Boolean;
  end;

  /// <summary>coverage-lines.json oder CoverageBaseline.json ist nicht lesbar.</summary>
  ETestCoverageError = class(Exception);

  TTestCoverage = class
  public const
    cFormat = 1;
    /// <summary>Zeilendaten im Ausgabeordner von Measure-Coverage.sh.</summary>
    cLinesFile = 'coverage-lines.json';
  public
    /// <summary>Units aus coverage-lines.json; ETestCoverageError bei kaputtem JSON oder anderem Format.</summary>
    class function ParseUnits(const AJson: string): TArray<TTestCoverageUnit>; static;
    /// <summary>Untergrenzen aus CoverageBaseline.json; ETestCoverageError bei kaputtem JSON.</summary>
    class function ParseBaseline(const AJson: string): TTestCoverageBaseline; static;
    /// <summary>Bereiche der Messung: kleinster Abstand zur Untergrenze zuerst, Bereiche ohne Untergrenze zuletzt
    /// (nach Name).</summary>
    class function Areas(const AUnits: TArray<TTestCoverageUnit>;
      const ABaseline: TTestCoverageBaseline): TArray<TTestCoverageArea>; static;
    /// <summary>Gibt es Units im Bereich AArea (Groß-/Kleinschreibung egal)?</summary>
    class function HasArea(const AUnits: TArray<TTestCoverageUnit>; const AArea: string): Boolean; static;
    /// <summary>Units des Bereichs AArea, schwächste zuerst.</summary>
    class function UnitsOfArea(const AUnits: TArray<TTestCoverageUnit>;
      const AArea: string): TArray<TTestCoverageUnit>; static;
    /// <summary>Unit mit dem Namen AName oder der Datei AName (absolut oder relativ, Endung des Pfads zählt).
    /// </summary>
    class function FindUnit(const AUnits: TArray<TTestCoverageUnit>; const AName: string;
      out AUnit: TTestCoverageUnit): Boolean; static;
    /// <summary>Aufsteigende Zeilen als Spannen: [120, 121, 122, 140] → "120-122, 140"; '' ohne Zeilen.</summary>
    class function Spans(const ALines: TArray<Integer>): string; static;
    /// <summary>Zeilennummern als Texte (für Join).</summary>
    class function LineTexts(const ALines: TArray<Integer>): TArray<string>; static;
    /// <summary>Fehlende Zeilen von AUnit je Routine aus ASymbols (Routinen und Methoden der implementation, ohne
    /// Include-Dateien): jede Zeile zählt zur innersten Routine; Zeilen außerhalb in einem Eintrag mit Name ''
    /// am Ende. Routinen ohne fehlende Zeile fehlen; sonst in Reihenfolge der Zeilen.</summary>
    class function Routines(const AUnit: TTestCoverageUnit;
      const ASymbols: TArray<TIndexSymbol>): TArray<TTestCoverageRoutine>; static;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TTestCoverageText = (BadLines, BadFormat, BadBaseline);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TTestCoverageText] of TAtlasText = (
    (De: 'coverage-lines.json ist kein gültiges JSON'; En: 'coverage-lines.json is not valid JSON'),
    (De: 'coverage-lines.json hat das Format %d, erwartet %d (Coverage-Report.py und Server passen nicht zusammen)';
     En: 'coverage-lines.json has format %d, expected %d (Coverage-Report.py and server do not match)'),
    (De: 'CoverageBaseline.json ist kein gültiges JSON'; En: 'CoverageBaseline.json is not valid JSON'));

function PercentOf(AHit, ATotal: Integer): Double;
begin
  Result := 0;
  if ATotal > 0 then
  begin
    Result := 100.0 * AHit / ATotal;
  end;
end;

function Contains(const ALines: TArray<Integer>; ALine: Integer): Boolean;
var
  mLow, mHigh, mMiddle: Integer;
begin
  mLow := 0;
  mHigh := High(ALines);
  while mLow <= mHigh do
  begin
    mMiddle := (mLow + mHigh) div 2;
    if ALines[mMiddle] = ALine then
    begin
      Exit(True);
    end;
    if ALines[mMiddle] < ALine then
    begin
      mLow := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle - 1;
    end;
  end;
  Result := False;
end;

{ TTestCoverageUnit }

function TTestCoverageUnit.Percent: Double;
begin
  Result := PercentOf(Length(Executed), Length(Lines));
end;

function TTestCoverageUnit.Missing: TArray<Integer>;
var
  mLine: Integer;
begin
  Result := nil;
  for mLine in Lines do
  begin
    if not Contains(Executed, mLine) then
    begin
      Result := Result + [mLine];
    end;
  end;
end;

{ TTestCoverageArea }

function TTestCoverageArea.Percent: Double;
begin
  Result := PercentOf(Executed, Lines);
end;

function TTestCoverageArea.Gap: Double;
begin
  Result := 0;
  if HasFloor then
  begin
    Result := Percent - Floor;
  end;
end;

{ TTestCoverageBaseline }

function TTestCoverageBaseline.TryFloor(const AArea: string; out AFloor: Double): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Areas) do
  begin
    if SameText(Areas[mIndex], AArea) then
    begin
      AFloor := Floors[mIndex];
      Exit(True);
    end;
  end;
  AFloor := 0;
  Result := False;
end;

{ TTestCoverage }

function SortedInts(const AValues: TArray<Integer>): TArray<Integer>;
begin
  Result := Copy(AValues);
  TArray.Sort<Integer>(Result);
end;

function UnitOf(AObject: TJSONObject): TTestCoverageUnit;
begin
  Result := Default(TTestCoverageUnit);
  Result.UnitName := TJsonRead.Text(AObject, 'unit');
  Result.Area := TJsonRead.Text(AObject, 'area');
  Result.FileName := TJsonRead.Text(AObject, 'file');
  Result.Lines := SortedInts(TJsonRead.Ints(AObject, 'lines'));
  Result.Executed := SortedInts(TJsonRead.Ints(AObject, 'executed'));
end;

class function TTestCoverage.ParseUnits(const AJson: string): TArray<TTestCoverageUnit>;
var
  mRoot, mItem: TJSONObject;
  mFormat: Integer;
begin
  mRoot := TJsonRead.ParseObject(AJson);
  if mRoot = nil then
  begin
    raise ETestCoverageError.Create(cTexts[TTestCoverageText.BadLines].Text);
  end;
  try
    mFormat := TJsonRead.IntOr(mRoot, 'format', 0);
    if mFormat <> cFormat then
    begin
      raise ETestCoverageError.Create(cTexts[TTestCoverageText.BadFormat].Fmt([mFormat, cFormat]));
    end;
    Result := nil;
    for mItem in TJsonRead.Objects(mRoot, 'units') do
    begin
      Result := Result + [UnitOf(mItem)];
    end;
  finally
    mRoot.Free;
  end;
end;

class function TTestCoverage.ParseBaseline(const AJson: string): TTestCoverageBaseline;
var
  mRoot, mAreas: TJSONObject;
  mIndex: Integer;
begin
  mRoot := TJsonRead.ParseObject(AJson);
  if mRoot = nil then
  begin
    raise ETestCoverageError.Create(cTexts[TTestCoverageText.BadBaseline].Text);
  end;
  try
    Result := Default(TTestCoverageBaseline);
    Result.Tolerance := TJsonRead.Float(mRoot, 'tolerance');
    Result.HasTotal := TJsonRead.Value(mRoot, 'total') <> nil;
    Result.Total := TJsonRead.Float(mRoot, 'total');
    mAreas := TJsonRead.Obj(mRoot, 'areas');
    if mAreas = nil then
    begin
      Exit;
    end;
    for mIndex := 0 to mAreas.Count - 1 do
    begin
      Result.Areas := Result.Areas + [mAreas.Pairs[mIndex].JsonString.Value];
      Result.Floors := Result.Floors + [TJsonRead.Float(mAreas, mAreas.Pairs[mIndex].JsonString.Value)];
    end;
  finally
    mRoot.Free;
  end;
end;

function CompareAreas(const A, B: TTestCoverageArea): Integer;
begin
  if A.HasFloor <> B.HasFloor then
  begin
    Exit(Ord(B.HasFloor) - Ord(A.HasFloor));
  end;
  if A.HasFloor and (Abs(A.Gap - B.Gap) > 1E-9) then
  begin
    Exit(Ord(A.Gap > B.Gap) - Ord(A.Gap < B.Gap));
  end;
  Result := CompareText(A.Name, B.Name);
end;

class function TTestCoverage.Areas(const AUnits: TArray<TTestCoverageUnit>;
  const ABaseline: TTestCoverageBaseline): TArray<TTestCoverageArea>;
var
  mAreas: TDictionary<string, TTestCoverageArea>;
  mUnit: TTestCoverageUnit;
  mArea: TTestCoverageArea;
begin
  mAreas := TDictionary<string, TTestCoverageArea>.Create;
  try
    for mUnit in AUnits do
    begin
      if not mAreas.TryGetValue(mUnit.Area, mArea) then
      begin
        mArea := Default(TTestCoverageArea);
        mArea.Name := mUnit.Area;
        mArea.HasFloor := ABaseline.TryFloor(mUnit.Area, mArea.Floor);
      end;
      Inc(mArea.Units);
      Inc(mArea.Lines, Length(mUnit.Lines));
      Inc(mArea.Executed, Length(mUnit.Executed));
      mAreas.AddOrSetValue(mUnit.Area, mArea);
    end;
    Result := mAreas.Values.ToArray;
  finally
    mAreas.Free;
  end;
  TArray.Sort<TTestCoverageArea>(Result, TComparer<TTestCoverageArea>.Construct(CompareAreas));
end;

class function TTestCoverage.HasArea(const AUnits: TArray<TTestCoverageUnit>; const AArea: string): Boolean;
var
  mUnit: TTestCoverageUnit;
begin
  for mUnit in AUnits do
  begin
    if SameText(mUnit.Area, AArea) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function CompareUnits(const A, B: TTestCoverageUnit): Integer;
begin
  if Abs(A.Percent - B.Percent) > 1E-9 then
  begin
    Exit(Ord(A.Percent > B.Percent) - Ord(A.Percent < B.Percent));
  end;
  Result := CompareText(A.UnitName, B.UnitName);
end;

class function TTestCoverage.UnitsOfArea(const AUnits: TArray<TTestCoverageUnit>;
  const AArea: string): TArray<TTestCoverageUnit>;
var
  mUnit: TTestCoverageUnit;
begin
  Result := nil;
  for mUnit in AUnits do
  begin
    if SameText(mUnit.Area, AArea) then
    begin
      Result := Result + [mUnit];
    end;
  end;
  TArray.Sort<TTestCoverageUnit>(Result, TComparer<TTestCoverageUnit>.Construct(CompareUnits));
end;

/// <summary>Endet der Pfad AName (beliebige Trenner) auf AFileName, an einer Ordnergrenze?</summary>
function SameFile(const AName, AFileName: string): Boolean;
var
  mName, mFile: string;
begin
  mName := LowerCase(AName.Replace('\', '/'));
  mFile := LowerCase(AFileName);
  Result := (mFile <> '') and ((mName = mFile) or mName.EndsWith('/' + mFile));
end;

class function TTestCoverage.FindUnit(const AUnits: TArray<TTestCoverageUnit>; const AName: string;
  out AUnit: TTestCoverageUnit): Boolean;
var
  mUnit: TTestCoverageUnit;
begin
  for mUnit in AUnits do
  begin
    if SameText(mUnit.UnitName, Trim(AName)) or SameFile(Trim(AName), mUnit.FileName) then
    begin
      AUnit := mUnit;
      Exit(True);
    end;
  end;
  AUnit := Default(TTestCoverageUnit);
  Result := False;
end;

class function TTestCoverage.Spans(const ALines: TArray<Integer>): string;
var
  mIndex, mStart: Integer;
begin
  Result := '';
  mIndex := 0;
  while mIndex <= High(ALines) do
  begin
    mStart := mIndex;
    while (mIndex < High(ALines)) and (ALines[mIndex + 1] = ALines[mIndex] + 1) do
    begin
      Inc(mIndex);
    end;
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + IntToStr(ALines[mStart]);
    if mIndex > mStart then
    begin
      Result := Result + '-' + IntToStr(ALines[mIndex]);
    end;
    Inc(mIndex);
  end;
end;

class function TTestCoverage.LineTexts(const ALines: TArray<Integer>): TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(ALines));
  for mIndex := 0 to High(ALines) do
  begin
    Result[mIndex] := IntToStr(ALines[mIndex]);
  end;
end;

/// <summary>Routinen der implementation aus ASymbols als Einträge ohne Zeilen, nach Anfang sortiert.</summary>
function RoutineFrames(const ASymbols: TArray<TIndexSymbol>): TArray<TTestCoverageRoutine>;
var
  mSymbol: TIndexSymbol;
  mRoutine: TTestCoverageRoutine;
begin
  Result := nil;
  for mSymbol in ASymbols do
  begin
    if (mSymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine]) and
      not mSymbol.InInterface and (mSymbol.FileName = '') then
    begin
      mRoutine := Default(TTestCoverageRoutine);
      mRoutine.Name := mSymbol.QualifiedName;
      mRoutine.StartLine := mSymbol.Range.StartPos.Line + 1;
      mRoutine.EndLine := mSymbol.Range.EndPos.Line + 1;
      Result := Result + [mRoutine];
    end;
  end;
  TArray.Sort<TTestCoverageRoutine>(Result, TComparer<TTestCoverageRoutine>.Construct(
    function(const A, B: TTestCoverageRoutine): Integer
    begin
      Result := A.StartLine - B.StartLine;
    end));
end;

/// <summary>Index der innersten der ersten ACount Routinen, die ALine enthält; ACount für Zeilen außerhalb.
/// </summary>
function RoutineOf(const ARoutines: TArray<TTestCoverageRoutine>; ACount, ALine: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := ACount;
  for mIndex := 0 to ACount - 1 do
  begin
    if (ARoutines[mIndex].StartLine <= ALine) and (ALine <= ARoutines[mIndex].EndLine) and
      ((Result = ACount) or (ARoutines[mIndex].StartLine >= ARoutines[Result].StartLine)) then
    begin
      Result := mIndex;
    end;
  end;
end;

class function TTestCoverage.Routines(const AUnit: TTestCoverageUnit;
  const ASymbols: TArray<TIndexSymbol>): TArray<TTestCoverageRoutine>;
var
  mAll: TArray<TTestCoverageRoutine>;
  mLine, mAt: Integer;
  mRoutine: TTestCoverageRoutine;
begin
  mAll := RoutineFrames(ASymbols) + [Default(TTestCoverageRoutine)];
  for mLine in AUnit.Lines do
  begin
    mAt := RoutineOf(mAll, High(mAll), mLine);
    Inc(mAll[mAt].Lines);
    if Contains(AUnit.Executed, mLine) then
    begin
      Inc(mAll[mAt].Executed);
    end
    else
    begin
      mAll[mAt].Missing := mAll[mAt].Missing + [mLine];
    end;
  end;
  Result := nil;
  for mRoutine in mAll do
  begin
    if mRoutine.Missing <> nil then
    begin
      Result := Result + [mRoutine];
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Testing.Coverage', cTexts);

end.
