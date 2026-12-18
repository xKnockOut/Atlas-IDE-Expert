/// <summary>Dauer der Tests an der Testlinse und langsame Tests, ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Dauer der Tests an der Testlinse und langsame Tests (#1772), ohne VCL und
/// Open Tools API:
/// - Marke: nach einem Lauf „Test ausführen · bestanden · 12 ms“ (unter einer
///   Sekunde in ms, darüber in s mit einer Nachkommastelle,
///   TTestResults.DurationText); die Klassenmarke zeigt die Summe ihrer Tests.
/// - Langsam: Liegt der langsamste Test der Marke über tests.slowMs, folgt
///   „· langsam“ und die Marke wird gelb, auch wenn er bestand. Fehlgeschlagen
///   bleibt rot: Der Aufrufer gibt dann keine Grenze mit.
/// - Liste „Langsamste Tests zeigen“: alle Tests mit Dauer, der langsamste
///   zuerst (TTestResults.Slowest), höchstens cMaxListed.
/// - Vergleich mit den Läufen davor (#2398): je Test (nicht je Fall; der Verlauf gilt je Methode) der Median davor, die
///   Verlaufsreihe und, wenn der Test langsamer geworden ist, „3,1× langsamer“; der Filter „Langsamer
/// geworden“.</remarks>
unit Atlas.IDE.Tests.Testing.Durations;

interface

uses
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Contract.Slowdown,
  Atlas.IDE.Tests.Testing.Contract.Durations;

type
  /// <summary>Vergleich der Dauer des Tests ACase mit seinen Läufen davor (#2398); False ohne.</summary>
  TAtlasTestTrendOf = reference to function(const ACase: TTestCaseResult; out ATrend: TAtlasTestTrend): Boolean;

  /// <summary>Wie TAtlasTestTrendOf, für ein Testprojekt AProject (#2398).</summary>
  TAtlasTestProjectTrendOf = reference to function(const AProject: string; const ACase: TTestCaseResult;
    out ATrend: TAtlasTestTrend): Boolean;

  TAtlasTestDurations = class
  public const
    /// <summary>Höchstens so viele Zeilen in „Langsamste Tests zeigen“.</summary>
    cMaxListed = 50;
  public
    /// <summary>Liegt AMs über der Grenze ASlowMs? ASlowMs 0 oder kleiner: nie.</summary>
    class function IsSlow(AMs: Int64; ASlowMs: Integer): Boolean; static;
    /// <summary>ACaption mit Dauer ADurationMs und, wenn ASlowestMs über ASlowMs liegt, „langsam“ (ASlow). Ohne
    /// Dauer (0) bleibt ACaption.</summary>
    class function Caption(const ACaption: string; ADurationMs, ASlowestMs: Int64; ASlowMs: Integer;
      const ATexts: TAtlasTestDurationTexts; out ASlow: Boolean): string; static;
    /// <summary>Die langsamsten Tests aus ACases als Zeilen, höchstens cMaxListed. ATrendOf (nil = keiner) liefert den
    /// Vergleich mit den Läufen davor, ASlowerText die Marke („%s× langsamer“, %s der Faktor).</summary>
    class function Rows(const ACases: TArray<TTestCaseResult>; ASlowMs: Integer; ADecimalSeparator: Char;
      const ATrendOf: TAtlasTestTrendOf; const ASlowerText: string): TArray<TAtlasTestSlowRow>; static;
    /// <summary>Zeilen mit Marke „langsamer geworden“ in ARows.</summary>
    class function SlowerCount(const ARows: TArray<TAtlasTestSlowRow>): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Slowdown;

{ TAtlasTestDurations }

class function TAtlasTestDurations.IsSlow(AMs: Int64; ASlowMs: Integer): Boolean;
begin
  Result := (ASlowMs > 0) and (AMs > ASlowMs);
end;

class function TAtlasTestDurations.Caption(const ACaption: string; ADurationMs, ASlowestMs: Int64; ASlowMs: Integer;
  const ATexts: TAtlasTestDurationTexts; out ASlow: Boolean): string;
begin
  ASlow := False;
  if ADurationMs <= 0 then
  begin
    Exit(ACaption);
  end;
  Result := Format(ATexts.Duration, [ACaption, TTestResults.DurationText(ADurationMs, ATexts.DecimalSeparator)]);
  ASlow := IsSlow(ASlowestMs, ASlowMs);
  if ASlow then
  begin
    Result := Format(ATexts.Slow, [Result]);
  end;
end;

/// <summary>Vergleich mit den Läufen davor in ARow eintragen, wenn ATrendOf einen für ACase kennt. Fälle eines
/// [TestCase] werden nicht verglichen: Der Verlauf gilt für die Methode.</summary>
procedure AddTrend(var ARow: TAtlasTestSlowRow; const ACase: TTestCaseResult; const ATrendOf: TAtlasTestTrendOf;
  const ASlowerText: string; ADecimalSeparator: Char);
var
  mTrend: TAtlasTestTrend;
begin
  if not Assigned(ATrendOf) or (ACase.CaseName <> '') or not ATrendOf(ACase, mTrend) then
  begin
    Exit;
  end;
  ARow.BeforeText := TTestResults.DurationText(mTrend.MedianMs, ADecimalSeparator);
  ARow.Series := TAtlasTestSlowdowns.Series(mTrend.Durations);
  ARow.Slower := mTrend.Slower;
  if mTrend.Slower then
  begin
    ARow.SlowerText := Format(ASlowerText, [TAtlasTestSlowdowns.FactorText(mTrend.Factor10, ADecimalSeparator)]);
  end;
end;

class function TAtlasTestDurations.Rows(const ACases: TArray<TTestCaseResult>; ASlowMs: Integer;
  ADecimalSeparator: Char; const ATrendOf: TAtlasTestTrendOf; const ASlowerText: string): TArray<TAtlasTestSlowRow>;
var
  mSlowest: TArray<TTestCaseResult>;
  mIndex: Integer;
begin
  mSlowest := TTestResults.Slowest(ACases, cMaxListed);
  SetLength(Result, Length(mSlowest));
  for mIndex := 0 to High(mSlowest) do
  begin
    Result[mIndex] := Default(TAtlasTestSlowRow);
    Result[mIndex].Test := mSlowest[mIndex].FullName;
    Result[mIndex].UnitName := mSlowest[mIndex].UnitName;
    Result[mIndex].DurationMs := mSlowest[mIndex].DurationMs;
    Result[mIndex].DurationText := TTestResults.DurationText(mSlowest[mIndex].DurationMs, ADecimalSeparator);
    Result[mIndex].Slow := IsSlow(mSlowest[mIndex].DurationMs, ASlowMs);
    AddTrend(Result[mIndex], mSlowest[mIndex], ATrendOf, ASlowerText, ADecimalSeparator);
  end;
end;

class function TAtlasTestDurations.SlowerCount(const ARows: TArray<TAtlasTestSlowRow>): Integer;
var
  mRow: TAtlasTestSlowRow;
begin
  Result := 0;
  for mRow in ARows do
  begin
    if mRow.Slower then
    begin
      Inc(Result);
    end;
  end;
end;


end.
