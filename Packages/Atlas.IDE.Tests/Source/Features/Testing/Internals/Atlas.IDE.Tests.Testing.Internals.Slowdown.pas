/// <summary>Langsamer gewordene Tests ohne VCL: letzter Lauf gegen den Median vergleichbarer Läufe davor.</summary>
/// <remarks>
/// Langsamer gewordene Tests (#2398, tests.slowdown), ohne VCL und Open Tools API, auch unter FPC prüfbar:
/// - Grundlage ist der Verlauf der Läufe je Test (Atlas.IDE.Tests.Testing.Internals.Flaky) mit Dauer, Prüfsumme des
/// Rumpfs und
///   Konfiguration (Debug/Release, Plattform).
/// - Verglichen wird der letzte Lauf mit dem Median der Läufe davor, die dieselbe Prüfsumme und Konfiguration haben,
///   bestanden und mit bekannter Dauer sind. Ein geänderter Rumpf oder eine andere Konfiguration beginnt von vorn;
///   rote Läufe zählen nicht (sie enden oft früh); der letzte Lauf muss grün sein.
/// - Erst ab drei Läufen (der letzte eingeschlossen) gibt es einen Vergleich. Langsamer geworden ist ein Test, wenn
///   seine Dauer den Median um mindestens den Faktor (tests.slowdown.factor) und um mindestens tests.slowdown.minMs
///   übersteigt. „Langsamer“ ist keine Fehlermeldung und ändert den Stand nicht.
/// - Verlaufsreihe als Balken: höchstens cSeriesLength Läufe, die Höhe im Verhältnis zum längsten.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Slowdown;

interface

uses
  Atlas.Text.DUnitX,
  Atlas.IDE.Tests.Testing.Internals.Flaky,
  Atlas.IDE.Tests.Testing.Contract.Slowdown;

type
  TAtlasTestSlowdowns = class
  public const
    /// <summary>Mindestzahl Läufe mit gleicher Prüfsumme und Konfiguration (der letzte eingeschlossen).</summary>
    cMinRuns = 3;
    /// <summary>Höchstens so viele Balken in der Verlaufsreihe.</summary>
    cSeriesLength = 8;
  public
    /// <summary>Median von AValues; bei gerader Zahl das Mittel der beiden mittleren (ganzzahlig); 0 ohne Werte.
    /// </summary>
    class function Median(const AValues: TArray<Int64>): Int64; static;
    /// <summary>Vergleich des letzten Laufs in AMarks (älteste zuerst) mit den Läufen davor; False, wenn es keinen gibt
    /// (letzter Lauf rot oder ohne Dauer, weniger als cMinRuns Läufe). ATrend.Slower sagt, ob die Schwellen erreicht
    /// sind.</summary>
    class function Compare(const AMarks: TArray<TAtlasTestRunMark>; const AOptions: TAtlasSlowdownOptions;
      out ATrend: TAtlasTestTrend): Boolean; static;
    /// <summary>Langsamer gewordene Tests der Unit AUnit mit den Rümpfen aus ALines.</summary>
    class function SlowerIn(AHistory: TAtlasTestHistory; const AUnit: TDUnitXUnit; const ALines: TArray<string>;
      const AOptions: TAtlasSlowdownOptions): TArray<TAtlasTestTrend>; static;
    /// <summary>Verlaufsreihe aus Balken (▁ bis █), älteste zuerst; höchstens cSeriesLength, die letzten.</summary>
    class function Series(const ADurations: TArray<Int64>): string; static;
    /// <summary>„3,1“ aus AFactor10 (31) mit dem Dezimaltrennzeichen ADecimalSeparator.</summary>
    class function FactorText(AFactor10: Integer; ADecimalSeparator: Char): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.IDE.Tests.Testing.Internals.Stale;

const
  cBarFirst = #$2581;
  cBarLevels = 7;
  cTenths = 10;

class function TAtlasTestSlowdowns.Median(const AValues: TArray<Int64>): Int64;
var
  mSorted: TArray<Int64>;
  mMiddle: Integer;
begin
  Result := 0;
  if Length(AValues) = 0 then
  begin
    Exit;
  end;
  mSorted := Copy(AValues);
  TArray.Sort<Int64>(mSorted);
  mMiddle := Length(mSorted) div 2;
  Result := mSorted[mMiddle];
  if Length(mSorted) mod 2 = 0 then
  begin
    Result := (mSorted[mMiddle - 1] + mSorted[mMiddle]) div 2;
  end;
end;

/// <summary>Zählt der Lauf AMark als Vergleichswert zum letzten Lauf ALast (gleicher Rumpf und gleiche Konfiguration,
/// grün, Dauer bekannt)?</summary>
function Comparable(const AMark, ALast: TAtlasTestRunMark): Boolean;
begin
  Result := AMark.Passed and (AMark.DurationMs >= 0) and (AMark.Body = ALast.Body) and (AMark.Config = ALast.Config);
end;

class function TAtlasTestSlowdowns.Compare(const AMarks: TArray<TAtlasTestRunMark>;
  const AOptions: TAtlasSlowdownOptions; out ATrend: TAtlasTestTrend): Boolean;
var
  mLast: TAtlasTestRunMark;
  mIndex: Integer;
  mBefore: TArray<Int64>;
begin
  ATrend := Default(TAtlasTestTrend);
  Result := False;
  if Length(AMarks) = 0 then
  begin
    Exit;
  end;
  mLast := AMarks[High(AMarks)];
  if not mLast.Passed or (mLast.DurationMs < 0) then
  begin
    Exit;
  end;
  mBefore := nil;
  for mIndex := 0 to High(AMarks) - 1 do
  begin
    if Comparable(AMarks[mIndex], mLast) then
    begin
      mBefore := mBefore + [AMarks[mIndex].DurationMs];
    end;
  end;
  if Length(mBefore) + 1 < cMinRuns then
  begin
    Exit;
  end;
  ATrend.DurationMs := mLast.DurationMs;
  ATrend.MedianMs := Median(mBefore);
  ATrend.Before := Length(mBefore);
  ATrend.Durations := mBefore + [mLast.DurationMs];
  ATrend.Factor10 := Integer((mLast.DurationMs * cTenths + Max(ATrend.MedianMs, 1) div 2) div Max(ATrend.MedianMs, 1));
  ATrend.Slower := (mLast.DurationMs >= ATrend.MedianMs * AOptions.Factor) and
    (mLast.DurationMs - ATrend.MedianMs >= AOptions.MinMs);
  Result := True;
end;

/// <summary>Vergleich für den Test AKey, nur wenn sein Rumpf noch der ist, mit dem der letzte Lauf entstand (ABody;
/// sonst gehört die Dauer zu einem anderen Test); True nur bei langsamer gewordenem Test.</summary>
function SlowedTrend(AHistory: TAtlasTestHistory; const AKey, ABody: string; const AOptions: TAtlasSlowdownOptions;
  out ATrend: TAtlasTestTrend): Boolean;
var
  mMarks: TArray<TAtlasTestRunMark>;
begin
  Result := False;
  mMarks := AHistory.MarksOf(AKey);
  if (Length(mMarks) = 0) or (mMarks[High(mMarks)].Body <> ABody) then
  begin
    Exit;
  end;
  Result := TAtlasTestSlowdowns.Compare(mMarks, AOptions, ATrend) and ATrend.Slower;
  ATrend.Key := AKey;
end;

class function TAtlasTestSlowdowns.SlowerIn(AHistory: TAtlasTestHistory; const AUnit: TDUnitXUnit;
  const ALines: TArray<string>; const AOptions: TAtlasSlowdownOptions): TArray<TAtlasTestTrend>;
var
  mFixture, mTest: Integer;
  mTrend: TAtlasTestTrend;
begin
  Result := nil;
  for mFixture := 0 to High(AUnit.Fixtures) do
  begin
    for mTest := 0 to High(AUnit.Fixtures[mFixture].Tests) do
    begin
      if SlowedTrend(AHistory, TAtlasTestStamps.KeyOf(AUnit.UnitName, AUnit.Fixtures[mFixture].Name,
        AUnit.Fixtures[mFixture].Tests[mTest].Method), TAtlasTestStamps.BodyOf(AUnit, ALines, mFixture, mTest),
        AOptions, mTrend) then
      begin
        Result := Result + [mTrend];
      end;
    end;
  end;
end;

class function TAtlasTestSlowdowns.Series(const ADurations: TArray<Int64>): string;
var
  mFirst, mIndex: Integer;
  mLongest, mValue: Int64;
begin
  Result := '';
  mFirst := Max(Length(ADurations) - cSeriesLength, 0);
  mLongest := 0;
  for mIndex := mFirst to High(ADurations) do
  begin
    mLongest := Max(mLongest, ADurations[mIndex]);
  end;
  for mIndex := mFirst to High(ADurations) do
  begin
    mValue := 0;
    if mLongest > 0 then
    begin
      mValue := (ADurations[mIndex] * cBarLevels + mLongest div 2) div mLongest;
    end;
    Result := Result + Char(Ord(cBarFirst) + Integer(mValue));
  end;
end;

class function TAtlasTestSlowdowns.FactorText(AFactor10: Integer; ADecimalSeparator: Char): string;
begin
  Result := IntToStr(AFactor10 div cTenths) + ADecimalSeparator + IntToStr(AFactor10 mod cTenths);
end;

end.
