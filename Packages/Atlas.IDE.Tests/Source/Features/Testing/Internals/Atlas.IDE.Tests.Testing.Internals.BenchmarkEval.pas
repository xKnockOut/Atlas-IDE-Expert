/// <summary>Auswertung einer Benchmark-Serie: Statistik je Test und Vergleich mit dem Stand des Commits.</summary>
/// <remarks>
/// Auswertung einer Benchmark-Serie (#2622), ohne VCL, Windows und Open Tools API, auch unter FPC prüfbar:
/// - Aus der Serie (Dauern je Test nach dem Aufwärmen, Atlas.IDE.Tests.Testing.Internals.Series) und dem Stand im
/// Speicher
///   (Atlas.IDE.Tests.Testing.Internals.Benchmark) entstehen je Test Statistik und Vergleich mit dem Vergleichsstand
/// des
///   Commits; danach kommt die Messung in den Speicher.
/// - Gespeichert wird nur eine Messung, deren Läufe alle bestanden: Ein roter Test misst etwas anderes (er bricht
///   früher ab), und ein späterer Vergleich damit wäre falsch. Der Fenstertext nennt die roten Läufe.
/// - Die Marke der Testlinse nach der Messung: bei einem Test „Median 2,12 s ±0,05“, bei mehreren „3 Benchmarks
///   gemessen“.
/// - Schlüssel im Speicher ist der volle Name des Tests aus dem Bericht in Kleinschreibung.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BenchmarkEval;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.Series,
  Atlas.IDE.Tests.Testing.Internals.Benchmark,
  Atlas.IDE.Tests.Testing.Contract.Benchmark;

type
  TAtlasBenchmarkEvaluation = class
  public
    /// <summary>Schlüssel eines Tests im Speicher: sein voller Name, klein geschrieben.</summary>
    class function KeyOf(const AFullName: string): string; static;
    /// <summary>Die gemessenen Tests von ASeries (nur Tests mit mindestens einer Dauer) mit dem Vergleichsstand
    /// aus AStore für den Commit ACommit ('' ohne Versionsverwaltung). Messungen, deren Läufe alle bestanden,
    /// kommen danach mit der Zeit ANowUtc (UTC) in AStore; AAdded sagt, ob dabei etwas dazukam (dann ist der
    /// Speicher neu zu schreiben).</summary>
    class function Evaluate(const ASeries: TAtlasTestSeries; const ACommit: string; ANowUtc: TDateTime;
      AStore: TAtlasBenchmarkStore; out AAdded: Boolean): TArray<TAtlasBenchmarkItem>; static;
    /// <summary>Text der Marke nach der Messung: Median und Streuung bei einem Test, sonst die Zahl der
    /// Benchmarks; '' ohne.</summary>
    class function MarkText(const AItems: TArray<TAtlasBenchmarkItem>;
      const ATexts: TAtlasBenchmarkTexts): string; static;
    /// <summary>Ist in einem der Tests ein Lauf fehlgeschlagen?</summary>
    class function AnyFailed(const AItems: TArray<TAtlasBenchmarkItem>): Boolean; static;
  end;

implementation

{ TAtlasBenchmarkEvaluation }

class function TAtlasBenchmarkEvaluation.KeyOf(const AFullName: string): string;
begin
  Result := AnsiLowerCase(AFullName);
end;

/// <summary>Eintrag des Tests ATally zum Commit ACommit zur Zeit ANowUtc.</summary>
function EntryOf(const ATally: TAtlasTestSeriesTally; const ACommit: string; ANowUtc: TDateTime):
  TAtlasBenchmarkEntry;
begin
  Result := Default(TAtlasBenchmarkEntry);
  Result.AtUtc := ANowUtc;
  Result.Commit := ACommit;
  Result.Runs := Copy(ATally.Durations);
end;

/// <summary>Messung ATally mit Vergleichsstand: AStore.BaselineOf vor dem Eintragen der Messung.</summary>
function ItemOf(const ATally: TAtlasTestSeriesTally; const ACommit: string; AStore: TAtlasBenchmarkStore):
  TAtlasBenchmarkItem;
var
  mBefore: TAtlasBenchmarkEntry;
  mBasis: TAtlasBenchmarkBasis;
begin
  Result := Default(TAtlasBenchmarkItem);
  Result.Test := ATally.FullName;
  Result.Stats := TAtlasBenchmarkStats.Measure(ATally.Durations);
  Result.Failed := ATally.MeasuredFailed;
  if AStore.BaselineOf(TAtlasBenchmarkEvaluation.KeyOf(ATally.FullName), ACommit, mBefore, mBasis) then
  begin
    Result.Before := TAtlasBenchmarkStats.Measure(mBefore.Runs);
    Result.HasBefore := Result.Before.Valid;
    Result.BeforeCommit := mBefore.Commit;
    if Result.HasBefore then
    begin
      Result.Comparison := TAtlasBenchmarkComparison.Compare(Result.Before, Result.Stats, mBasis);
    end;
  end;
end;

class function TAtlasBenchmarkEvaluation.Evaluate(const ASeries: TAtlasTestSeries; const ACommit: string;
  ANowUtc: TDateTime; AStore: TAtlasBenchmarkStore; out AAdded: Boolean): TArray<TAtlasBenchmarkItem>;
var
  mTally: TAtlasTestSeriesTally;
  mItem: TAtlasBenchmarkItem;
begin
  Result := nil;
  AAdded := False;
  for mTally in ASeries.Tests do
  begin
    if Length(mTally.Durations) = 0 then
    begin
      Continue;
    end;
    mItem := ItemOf(mTally, ACommit, AStore);
    Result := Result + [mItem];
    if (mTally.MeasuredFailed = 0) and mItem.Stats.Valid then
    begin
      AStore.Add(KeyOf(mTally.FullName), EntryOf(mTally, ACommit, ANowUtc));
      AAdded := True;
    end;
  end;
end;

class function TAtlasBenchmarkEvaluation.MarkText(const AItems: TArray<TAtlasBenchmarkItem>;
  const ATexts: TAtlasBenchmarkTexts): string;
begin
  Result := '';
  if Length(AItems) = 1 then
  begin
    Result := TAtlasBenchmarkFormat.Mark(AItems[0].Stats, ATexts);
  end
  else if Length(AItems) > 1 then
  begin
    Result := Format(ATexts.MarkFixture, [Length(AItems)]);
  end;
end;

class function TAtlasBenchmarkEvaluation.AnyFailed(const AItems: TArray<TAtlasBenchmarkItem>): Boolean;
var
  mItem: TAtlasBenchmarkItem;
begin
  Result := False;
  for mItem in AItems do
  begin
    Result := Result or (mItem.Failed > 0);
  end;
end;

end.
