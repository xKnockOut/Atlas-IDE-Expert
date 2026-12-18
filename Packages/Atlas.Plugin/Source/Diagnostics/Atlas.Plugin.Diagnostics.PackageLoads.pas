/// <summary>Ladezeit je Package beim Start der IDE und Vergleich mit den letzten Starts.</summary>
/// <remarks>
/// Ladezeit je Package beim Start der IDE (#516), ohne Windows: ordnet die Zeitpunkte, zu denen die IDE ein Package
/// geladen hat, zu Kosten je Package, schätzt die Packages, die vor Atlas geladen wurden, und merkt sich die Werte der
/// letzten fünf Starts, damit Ausreißer auffallen.
/// - Gemessen wird mit den Zeitpunkten der Lade-Benachrichtigung des Betriebssystems: Ein Package kostet die Zeit bis
///   zum Laden des nächsten (Laden, Initialisierung und Register); das letzte kostet bis zum Ende des Starts.
/// - Was vor Atlas geladen wurde, hat keine Zeitpunkte: Die Zeit vom Prozessstart bis zum Laden von Atlas wird nach
///   der Dateigröße verteilt und als „geschätzt“ markiert.
/// - Nur Dateinamen ohne Pfad und Millisekunden (Protokolle bleiben anonym, #647).
/// </remarks>
unit Atlas.Plugin.Diagnostics.PackageLoads;

interface

uses
  System.SysUtils;

type
  /// <summary>Ein geladenes Package mit dem Zeitpunkt (ms, monoton), an dem die Benachrichtigung kam.</summary>
  TAtlasPackageLoadEvent = record
    Name: string;
    AtMs: Int64;
  end;

  /// <summary>Ein Modul, das schon vor Atlas geladen war, mit der Größe seiner Datei.</summary>
  TAtlasEarlierModule = record
    Name: string;
    Size: Int64;
    IsPackage: Boolean;
  end;

  TAtlasPackageLoad = record
    Name: string;
    Ms: Int64;
    /// <summary>Aus der Dateigröße geschätzt statt gemessen.</summary>
    Estimated: Boolean;
    /// <summary>Mittel der früheren Starts (Median); -1 ohne Werte.</summary>
    Typical: Int64;
    /// <summary>Deutlich langsamer als sonst.</summary>
    Outlier: Boolean;
  end;

  /// <summary>Was die Ansicht zeigt: alle Packages, teuerste zuerst, und woran man sie misst.</summary>
  TAtlasPackageLoadResult = record
    Rows: TArray<TAtlasPackageLoad>;
    /// <summary>Summe der gemessenen und geschätzten Kosten in ms.</summary>
    TotalMs: Int64;
    /// <summary>Anzahl früherer Starts, die in den Vergleich eingingen.</summary>
    Starts: Integer;
    /// <summary>Lief die Messung (Benachrichtigung angemeldet und mindestens ein Package gehört)?</summary>
    Measured: Boolean;
  end;

  TAtlasPackageLoadHistory = record
  private
    FStarts: TArray<TArray<TAtlasPackageLoad>>;
  public
    /// <summary>Liest Text aus Text; ungültige Zeilen entfallen.</summary>
    class function Parse(const AText: string): TAtlasPackageLoadHistory; static;
    /// <summary>Schreibt die Starts als Text.</summary>
    function Text: string;
    /// <summary>Hängt einen Start an; mehr als cKeptStarts fallen vorn heraus. Gemessene Werte zählen, geschätzte
    /// nicht.</summary>
    procedure Add(const ARows: TArray<TAtlasPackageLoad>);
    /// <summary>Anzahl der gemerkten Starts.</summary>
    function Count: Integer;
    /// <summary>Median der Werte von AName über die Starts, in denen es vorkam; -1 ohne.</summary>
    function Typical(const AName: string): Int64;
    /// <summary>Setzt Typical und Outlier an ARows; ohne Vorgänger bleibt es bei -1 und False.</summary>
    procedure Judge(var ARows: TArray<TAtlasPackageLoad>);
  end;

  TAtlasPackageLoads = record
  public const
    /// <summary>So viele Starts bleiben gespeichert.</summary>
    cKeptStarts = 5;
    /// <summary>Ein Wert ab dem Doppelten des Üblichen und mindestens so viele ms darüber ist ein Ausreißer.</summary>
    cOutlierMinMs = 50;
  public
    /// <summary>Kosten je Package aus den Ladezeitpunkten (Reihenfolge der Benachrichtigung); AEndMs ist das Ende des
    /// Starts. Ein Zeitpunkt nach AEndMs oder vor dem vorigen zählt 0.</summary>
    class function Measured(const AEvents: TArray<TAtlasPackageLoadEvent>; AEndMs: Int64): TArray<TAtlasPackageLoad>;
      static;
    /// <summary>Geschätzte Kosten der Packages unter AEarlier: ATotalMs wird nach der Größe über alle Module verteilt.
    /// </summary>
    class function Estimated(const AEarlier: TArray<TAtlasEarlierModule>; ATotalMs: Int64): TArray<TAtlasPackageLoad>;
      static;
    /// <summary>Teuerste zuerst, bei Gleichstand nach Namen.</summary>
    class procedure Rank(var ARows: TArray<TAtlasPackageLoad>); static;
    /// <summary>Summe der Kosten.</summary>
    class function Total(const ARows: TArray<TAtlasPackageLoad>): Int64; static;
    /// <summary>Gemessene Packages aus AEvents (Ende des Starts: AEndMs) und geschätzte aus AEarlier (AEarlierMs
    /// vom Prozessstart bis zur Anmeldung), mit dem Urteil nach AHistory und in der Rangfolge. Ein Package, das
    /// gemessen wurde, wird nicht noch einmal geschätzt.</summary>
    class function Build(const AEvents: TArray<TAtlasPackageLoadEvent>; AEndMs: Int64;
      const AEarlier: TArray<TAtlasEarlierModule>; AEarlierMs: Int64; const AHistory: TAtlasPackageLoadHistory):
      TAtlasPackageLoadResult; static;
  end;

implementation

uses
  System.Math,
  System.Generics.Defaults,
  System.Generics.Collections,
  System.Classes;

function LoadRow(const AName: string; AMs: Int64; AEstimated: Boolean): TAtlasPackageLoad;
begin
  Result := Default(TAtlasPackageLoad);
  Result.Name := AName;
  Result.Ms := AMs;
  Result.Estimated := AEstimated;
  Result.Typical := -1;
end;

{ TAtlasPackageLoads }

class function TAtlasPackageLoads.Measured(const AEvents: TArray<TAtlasPackageLoadEvent>; AEndMs: Int64):
  TArray<TAtlasPackageLoad>;
var
  mIndex: Integer;
  mNext: Int64;
begin
  Result := nil;
  SetLength(Result, Length(AEvents));
  for mIndex := 0 to High(AEvents) do
  begin
    mNext := AEndMs;
    if mIndex < High(AEvents) then
    begin
      mNext := AEvents[mIndex + 1].AtMs;
    end;
    Result[mIndex] := LoadRow(AEvents[mIndex].Name, Max(mNext - AEvents[mIndex].AtMs, Int64(0)), False);
  end;
end;

class function TAtlasPackageLoads.Estimated(const AEarlier: TArray<TAtlasEarlierModule>; ATotalMs: Int64):
  TArray<TAtlasPackageLoad>;
var
  mModule: TAtlasEarlierModule;
  mAll: Int64;
begin
  Result := nil;
  mAll := 0;
  for mModule in AEarlier do
  begin
    mAll := mAll + Max(mModule.Size, Int64(0));
  end;
  if (mAll = 0) or (ATotalMs <= 0) then
  begin
    Exit;
  end;
  for mModule in AEarlier do
  begin
    if mModule.IsPackage then
    begin
      Result := Result + [LoadRow(mModule.Name, Round(ATotalMs * (Max(mModule.Size, Int64(0)) / mAll)), True)];
    end;
  end;
end;

class procedure TAtlasPackageLoads.Rank(var ARows: TArray<TAtlasPackageLoad>);
begin
  TArray.Sort<TAtlasPackageLoad>(ARows, TComparer<TAtlasPackageLoad>.Construct(
    function(const ALeft, ARight: TAtlasPackageLoad): Integer
    begin
      Result := CompareValue(ARight.Ms, ALeft.Ms);
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Name, ARight.Name);
      end;
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Name, ARight.Name);
      end;
    end));
end;

class function TAtlasPackageLoads.Total(const ARows: TArray<TAtlasPackageLoad>): Int64;
var
  mRow: TAtlasPackageLoad;
begin
  Result := 0;
  for mRow in ARows do
  begin
    Result := Result + mRow.Ms;
  end;
end;

class function TAtlasPackageLoads.Build(const AEvents: TArray<TAtlasPackageLoadEvent>; AEndMs: Int64;
  const AEarlier: TArray<TAtlasEarlierModule>; AEarlierMs: Int64; const AHistory: TAtlasPackageLoadHistory):
  TAtlasPackageLoadResult;
var
  mGuessed: TArray<TAtlasPackageLoad>;
  mRow: TAtlasPackageLoad;
  mMeasured: Boolean;
  mIndex: Integer;
begin
  Result := Default(TAtlasPackageLoadResult);
  Result.Rows := Measured(AEvents, AEndMs);
  Result.Measured := Result.Rows <> nil;
  mGuessed := Estimated(AEarlier, AEarlierMs);
  for mRow in mGuessed do
  begin
    mMeasured := False;
    for mIndex := 0 to High(Result.Rows) do
    begin
      if SameText(Result.Rows[mIndex].Name, mRow.Name) then
      begin
        mMeasured := True;
        Break;
      end;
    end;
    if not mMeasured then
    begin
      Result.Rows := Result.Rows + [mRow];
    end;
  end;
  AHistory.Judge(Result.Rows);
  Rank(Result.Rows);
  Result.TotalMs := Total(Result.Rows);
  Result.Starts := AHistory.Count;
end;

{ TAtlasPackageLoadHistory }

class function TAtlasPackageLoadHistory.Parse(const AText: string): TAtlasPackageLoadHistory;
var
  mLines, mParts: TStringList;
  mLine: string;
  mPart: string;
  mRows: TArray<TAtlasPackageLoad>;
  mSplit: Integer;
  mMs: Int64;
begin
  Result := Default(TAtlasPackageLoadHistory);
  mLines := TStringList.Create;
  mParts := TStringList.Create;
  try
    mLines.Text := AText;
    mParts.Delimiter := ';';
    mParts.StrictDelimiter := True;
    for mLine in mLines do
    begin
      mParts.DelimitedText := mLine;
      mRows := nil;
      for mPart in mParts do
      begin
        mSplit := mPart.LastIndexOf('=');
        if (mSplit > 0) and TryStrToInt64(mPart.Substring(mSplit + 1), mMs) and (mMs >= 0) then
        begin
          mRows := mRows + [LoadRow(mPart.Substring(0, mSplit), mMs, False)];
        end;
      end;
      if mRows <> nil then
      begin
        Result.FStarts := Result.FStarts + [mRows];
      end;
    end;
    while Length(Result.FStarts) > TAtlasPackageLoads.cKeptStarts do
    begin
      Delete(Result.FStarts, 0, 1);
    end;
  finally
    mParts.Free;
    mLines.Free;
  end;
end;

function TAtlasPackageLoadHistory.Text: string;
var
  mStart: TArray<TAtlasPackageLoad>;
  mRow: TAtlasPackageLoad;
  mLine: TStringBuilder;
begin
  Result := '';
  for mStart in FStarts do
  begin
    mLine := TStringBuilder.Create;
    try
      for mRow in mStart do
      begin
        if mLine.Length > 0 then
        begin
          mLine.Append(';');
        end;
        mLine.Append(mRow.Name.Replace('=', '_').Replace(';', '_')).Append('=').Append(mRow.Ms);
      end;
      Result := Result + mLine.ToString + sLineBreak;
    finally
      mLine.Free;
    end;
  end;
end;

procedure TAtlasPackageLoadHistory.Add(const ARows: TArray<TAtlasPackageLoad>);
var
  mRow: TAtlasPackageLoad;
  mKept: TArray<TAtlasPackageLoad>;
begin
  mKept := nil;
  for mRow in ARows do
  begin
    if not mRow.Estimated then
    begin
      mKept := mKept + [mRow];
    end;
  end;
  if mKept = nil then
  begin
    Exit;
  end;
  FStarts := FStarts + [mKept];
  while Length(FStarts) > TAtlasPackageLoads.cKeptStarts do
  begin
    Delete(FStarts, 0, 1);
  end;
end;

function TAtlasPackageLoadHistory.Count: Integer;
begin
  Result := Length(FStarts);
end;

function TAtlasPackageLoadHistory.Typical(const AName: string): Int64;
var
  mStart: TArray<TAtlasPackageLoad>;
  mRow: TAtlasPackageLoad;
  mValues: TArray<Int64>;
  mMiddle: Integer;
begin
  mValues := nil;
  for mStart in FStarts do
  begin
    for mRow in mStart do
    begin
      if SameText(mRow.Name, AName) then
      begin
        mValues := mValues + [mRow.Ms];
        Break;
      end;
    end;
  end;
  if mValues = nil then
  begin
    Exit(-1);
  end;
  TArray.Sort<Int64>(mValues);
  mMiddle := Length(mValues) div 2;
  Result := mValues[mMiddle];
  if Length(mValues) mod 2 = 0 then
  begin
    Result := (mValues[mMiddle - 1] + mValues[mMiddle]) div 2;
  end;
end;

procedure TAtlasPackageLoadHistory.Judge(var ARows: TArray<TAtlasPackageLoad>);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ARows) do
  begin
    ARows[mIndex].Typical := Typical(ARows[mIndex].Name);
    ARows[mIndex].Outlier := (not ARows[mIndex].Estimated) and (ARows[mIndex].Typical >= 0) and
      (ARows[mIndex].Ms >= 2 * ARows[mIndex].Typical) and
      (ARows[mIndex].Ms - ARows[mIndex].Typical >= TAtlasPackageLoads.cOutlierMinMs);
  end;
end;

end.
