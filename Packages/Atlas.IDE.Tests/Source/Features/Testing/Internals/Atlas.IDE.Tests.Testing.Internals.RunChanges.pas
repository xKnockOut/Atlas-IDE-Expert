/// <summary>Vergleich zum letzten Lauf ohne VCL: Einteilung je Test in neu rot, wieder grün, geändert und
/// neu.</summary>
/// <remarks>
/// Vergleich zum letzten Lauf (#2404, tests.runChanges), ohne VCL und Open Tools API, auch unter FPC prüfbar:
/// - Einteilung: Je Test des Laufs steht, wie sein Ergebnis zum Lauf davor steht, in dem er lief (auch ein Teillauf):
///   neu rot, wieder grün, weiter rot, unverändert grün. Ändert sich der Rumpf (Prüfsumme, #1770), heißt der Test
///   „geändert“; ein Test ohne früheren Lauf „neu“; ein wackelnder (#1773) „wackelig“, damit er nicht ständig „neu
///   rot“ meldet. Übersprungene Tests fehlen. Ohne jeden Verlauf (erster Lauf) gibt es nichts zu vergleichen.
/// - Compare liest den Verlauf (TAtlasTestHistory) VOR dem Merken des Laufs.
/// - Stand: TAtlasTestChangeBook behält je Test die letzte Einteilung des Testprojekts in dieser Sitzung; Tests,
///   die ein späterer Lauf nicht enthielt, behalten ihre Einteilung.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.RunChanges;

interface

uses
  System.Generics.Collections,
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Contract.Changes,
  Atlas.IDE.Tests.Testing.Internals.Flaky;

type
  TAtlasTestRunChanges = class
  public
    /// <summary>Einteilung eines Tests: AHasBefore/ABefore der Lauf davor, ANowPassed/ANowBody das Ergebnis jetzt,
    /// AFlaky: wackelt mit dem Rumpf von jetzt.</summary>
    class function Classify(AHasBefore: Boolean; const ABefore: TAtlasTestRunMark; ANowPassed: Boolean;
      const ANowBody: string; AFlaky: Boolean): TAtlasTestChange; static;
    /// <summary>Einteilung der Tests der Unit AUnit (Text ALines), die ACases enthält, gegen AHistory (noch ohne
    /// diesen Lauf); leer ohne jeden Verlauf.</summary>
    class function Compare(AHistory: TAtlasTestHistory; const AUnit: TDUnitXUnit; const ALines: TArray<string>;
      const ACases: TArray<TTestCaseResult>): TArray<TAtlasTestChangeEntry>; static;
    /// <summary>Text der Einteilung von AEntry aus ATexts, %s = ABefore (Zeitpunkt des Laufs davor, TimeText); ''
    /// ohne Text.</summary>
    class function Line(const AEntry: TAtlasTestChangeEntry; const ABefore: string;
      const ATexts: TAtlasTestChangeTexts): string; static;
    /// <summary>Zeitpunkt ABefore (Ortszeit) für „war grün um …“: am selben Tag wie ANow nur die Uhrzeit, sonst mit
    /// Datum.</summary>
    class function TimeText(ABefore, ANow: TDateTime): string; static;
  end;

  /// <summary>Letzte Einteilung je Test eines Testprojekts.</summary>
  TAtlasTestChangeBook = class
  private
    FEntries: TDictionary<string, TAtlasTestChangeEntry>;
  public
    /// <summary>Leeres Buch der Vergleiche anlegen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Einteilungen AEntries übernehmen; sie ersetzen die früheren der Tests.</summary>
    procedure Apply(const AEntries: TArray<TAtlasTestChangeEntry>);
    /// <summary>Eintrag zum Schlüssel AKey; False ohne.</summary>
    function Find(const AKey: string; out AEntry: TAtlasTestChangeEntry): Boolean;
    /// <summary>Einteilungen der Tests der Unit AUnit in ihrer Reihenfolge (Fixtures, Tests); ohne Einteilung fehlt
    /// der Test.</summary>
    function ForUnit(const AUnit: TDUnitXUnit): TArray<TAtlasTestChangeEntry>;
    /// <summary>Anzahl der Einträge.</summary>
    function Count: Integer;
    /// <summary>Alle Einträge vergessen.</summary>
    procedure Clear;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.Stale;

{ TAtlasTestRunChanges }

class function TAtlasTestRunChanges.Classify(AHasBefore: Boolean; const ABefore: TAtlasTestRunMark;
  ANowPassed: Boolean; const ANowBody: string; AFlaky: Boolean): TAtlasTestChange;
begin
  if not AHasBefore then
  begin
    Result := TAtlasTestChange.Added;
  end
  else if (ABefore.Body <> '') and (ANowBody <> '') and (ABefore.Body <> ANowBody) then
  begin
    Result := TAtlasTestChange.Changed;
  end
  else if ABefore.Passed = ANowPassed then
  begin
    Result := TAtlasTestChange.StillGreen;
    if not ANowPassed then
    begin
      Result := TAtlasTestChange.StillRed;
    end;
  end
  else if AFlaky then
  begin
    Result := TAtlasTestChange.Flaky;
  end
  else
  begin
    Result := TAtlasTestChange.Fixed;
    if not ANowPassed then
    begin
      Result := TAtlasTestChange.NewRed;
    end;
  end;
end;

/// <summary>Einteilung des Tests AKey mit dem Ergebnis ANowPassed und dem Rumpf ANowBody gegen den Verlauf.</summary>
function EntryOf(AHistory: TAtlasTestHistory; const AKey, ANowBody: string; ANowPassed: Boolean):
  TAtlasTestChangeEntry;
var
  mMarks: TArray<TAtlasTestRunMark>;
  mSame: TAtlasFlakyTest;
  mFlaky: Boolean;
begin
  Result := Default(TAtlasTestChangeEntry);
  Result.Key := AKey;
  Result.Passed := ANowPassed;
  mMarks := AHistory.MarksOf(AKey);
  mFlaky := AHistory.Check(AKey, ANowBody, mSame) and
    TAtlasTestHistory.Wobbles(mSame.Results + [ANowPassed]);
  if Length(mMarks) > 0 then
  begin
    Result.BeforeUtc := mMarks[High(mMarks)].AtUtc;
    Result.BeforePassed := mMarks[High(mMarks)].Passed;
    Result.Change := TAtlasTestRunChanges.Classify(True, mMarks[High(mMarks)], ANowPassed, ANowBody, mFlaky);
  end
  else
  begin
    Result.Change := TAtlasTestRunChanges.Classify(False, Default(TAtlasTestRunMark), ANowPassed, ANowBody, mFlaky);
  end;
end;

class function TAtlasTestRunChanges.Compare(AHistory: TAtlasTestHistory; const AUnit: TDUnitXUnit;
  const ALines: TArray<string>; const ACases: TArray<TTestCaseResult>): TArray<TAtlasTestChangeEntry>;
var
  mFixture, mTest: Integer;
  mKey, mMessage: string;
  mPassed: Boolean;
begin
  Result := nil;
  if AHistory.Count = 0 then
  begin
    Exit;
  end;
  for mFixture := 0 to High(AUnit.Fixtures) do
  begin
    for mTest := 0 to High(AUnit.Fixtures[mFixture].Tests) do
    begin
      mKey := TAtlasTestStamps.KeyOf(AUnit.UnitName, AUnit.Fixtures[mFixture].Name,
        AUnit.Fixtures[mFixture].Tests[mTest].Method);
      if TAtlasTestHistory.OutcomeOf(ACases, mKey, mPassed, mMessage) then
      begin
        Result := Result + [EntryOf(AHistory, mKey, TAtlasTestStamps.BodyOf(AUnit, ALines, mFixture, mTest), mPassed)];
      end;
    end;
  end;
end;

class function TAtlasTestRunChanges.Line(const AEntry: TAtlasTestChangeEntry; const ABefore: string;
  const ATexts: TAtlasTestChangeTexts): string;
begin
  Result := '';
  if ATexts[AEntry.Change] <> '' then
  begin
    Result := Format(ATexts[AEntry.Change], [ABefore]);
  end;
end;

class function TAtlasTestRunChanges.TimeText(ABefore, ANow: TDateTime): string;
begin
  if Trunc(ABefore) = Trunc(ANow) then
  begin
    Result := FormatDateTime('hh":"nn', ABefore);
  end
  else
  begin
    Result := FormatDateTime('dd.mm. hh":"nn', ABefore);
  end;
end;

{ TAtlasTestChangeBook }

constructor TAtlasTestChangeBook.Create;
begin
  inherited Create;
  FEntries := TDictionary<string, TAtlasTestChangeEntry>.Create;
end;

destructor TAtlasTestChangeBook.Destroy;
begin
  FEntries.Free;
  inherited Destroy;
end;

procedure TAtlasTestChangeBook.Apply(const AEntries: TArray<TAtlasTestChangeEntry>);
var
  mEntry: TAtlasTestChangeEntry;
begin
  for mEntry in AEntries do
  begin
    FEntries.AddOrSetValue(mEntry.Key, mEntry);
  end;
end;

function TAtlasTestChangeBook.Find(const AKey: string; out AEntry: TAtlasTestChangeEntry): Boolean;
begin
  Result := FEntries.TryGetValue(AKey, AEntry);
  if not Result then
  begin
    AEntry := Default(TAtlasTestChangeEntry);
  end;
end;

function TAtlasTestChangeBook.ForUnit(const AUnit: TDUnitXUnit): TArray<TAtlasTestChangeEntry>;
var
  mFixture, mTest: Integer;
  mEntry: TAtlasTestChangeEntry;
begin
  Result := nil;
  for mFixture := 0 to High(AUnit.Fixtures) do
  begin
    for mTest := 0 to High(AUnit.Fixtures[mFixture].Tests) do
    begin
      if Find(TAtlasTestStamps.KeyOf(AUnit.UnitName, AUnit.Fixtures[mFixture].Name,
        AUnit.Fixtures[mFixture].Tests[mTest].Method), mEntry) then
      begin
        Result := Result + [mEntry];
      end;
    end;
  end;
end;

function TAtlasTestChangeBook.Count: Integer;
begin
  Result := FEntries.Count;
end;

procedure TAtlasTestChangeBook.Clear;
begin
  FEntries.Clear;
end;

end.
