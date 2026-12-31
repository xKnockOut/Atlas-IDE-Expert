/// <summary>Zeit von Setup, Test und TearDown getrennt, aus der Seitendatei des Atlas-Loggers, ohne VCL.</summary>
/// <remarks>
/// Zeit von Setup, Test und TearDown getrennt (#2619), ohne VCL und Open Tools API, auch unter FPC prüfbar. Die Dauer,
/// die DUnitX je Test meldet, verbirgt, wo die Zeit bleibt: Oft ist nicht der Test langsam, sondern [Setup], das vor
/// jedem Test der Fixture läuft, oder [SetupFixture], das einmal läuft und in keiner Testdauer erscheint.
/// - Quelle ist die Seitendatei des Atlas-Loggers im Format 3 (Atlas.IDE.Tests.Testing.Internals.Log): U+/U- und D+/D-
/// mit dem
///   Namen des Tests um Setup und TearDown, S+/S- um SetupFixture, G+/G- um TearDownFixture, T+/T- um den ganzen Test.
///   Ältere Formate teilen sich S+/S- für beide Fixture-Teile und kennen U und D nicht: Dort bleibt es bei der
///   Gesamtzeit.
/// - Parse liest je Test Setup, Test und TearDown. „Test“ ist die Zeit von T+ bis T- ohne das Setup und TearDown darin;
///   liegt eines davor oder dahinter (je nachdem, wann DUnitX den Test beginnen lässt), wird nichts abgezogen. Die Zeit
///   jeder Phase ordnet der Name im Text dem Test zu, nicht die Reihenfolge: Läuft ein Test in einem eigenen Thread,
///   überlappen sich die Marken. Ein Setup ohne Ende (der Test hing) zählt nicht.
/// - OfFixture und OfTest summieren (Test mit seinen Fällen), Hint nennt den Fall, dass Setup oder TearDown mehr als
/// die
///   Hälfte der Zeit einer Fixture mit mehreren Tests ausmachen, Lines liefert die Zeilen der Einzelheiten und AddTo
///   die Spalten der Liste „Langsamste Tests“.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Phases;

interface

uses
  Atlas.IDE.Tests.Testing.Contract.Durations;

type
  /// <summary>Zeiten eines Tests (bzw. Falls) in Millisekunden.</summary>
  TAtlasTestPhaseTimes = record
    /// <summary>Voller Name wie im Bericht (Unit.Fixture.Methode[.Fall]).</summary>
    Name: string;
    /// <summary>Name der innersten Fixture, in der der Test lief.</summary>
    Fixture: string;
    SetupMs: Int64;
    TestMs: Int64;
    TearDownMs: Int64;
  end;

  /// <summary>Zeiten von SetupFixture und TearDownFixture einer Fixture in Millisekunden.</summary>
  TAtlasTestPhaseFixture = record
    Name: string;
    SetupFixtureMs: Int64;
    TearDownFixtureMs: Int64;
  end;

  /// <summary>Zeiten eines Laufs aus der Seitendatei des Loggers.</summary>
  TAtlasTestPhaseRun = record
    /// <summary>Formatversion im Kopf der Seitendatei; 0 ohne Seitendatei.</summary>
    Format: Integer;
    Tests: TArray<TAtlasTestPhaseTimes>;
    Fixtures: TArray<TAtlasTestPhaseFixture>;
    /// <summary>Der Logger hat Setup und TearDown getrennt geschrieben (ab Format 3).</summary>
    function HasPhases: Boolean;
    /// <summary>Index des Tests AName (ohne Groß-/Kleinschreibung); -1 ohne.</summary>
    function TestIndex(const AName: string): Integer;
    /// <summary>Index der Fixture AName (ohne Groß-/Kleinschreibung); -1 ohne eigene Zeiten.</summary>
    function FixtureIndex(const AName: string): Integer;
  end;

  /// <summary>Summe der Zeiten einer Fixture bzw. eines Tests mit seinen Fällen.</summary>
  TAtlasTestPhaseSum = record
    /// <summary>Zahl der Tests (Fälle) hinter der Summe; 0: keine Zeiten bekannt.</summary>
    Tests: Integer;
    SetupFixtureMs: Int64;
    SetupMs: Int64;
    TestMs: Int64;
    TearDownMs: Int64;
    TearDownFixtureMs: Int64;
    /// <summary>Alle Teile zusammen: die Zeit der Fixture.</summary>
    function TotalMs: Int64;
  end;

  /// <summary>Texte der Zeilen: FixtureHeader (%d Tests); SetupFixture, Setup, Test, TearDown, TearDownFixture (%s
  /// Zeit); TestLine (%s Setup, %s Test, %s TearDown); SetupHint und TearDownHint (%d Prozent, %% für das Zeichen);
  /// OldFormat (Hinweis, wenn der Logger vor Format 3 schrieb); DecimalSeparator.</summary>
  TAtlasTestPhaseTexts = record
    FixtureHeader: string;
    SetupFixture: string;
    Setup: string;
    Test: string;
    TearDown: string;
    TearDownFixture: string;
    TestLine: string;
    SetupHint: string;
    TearDownHint: string;
    OldFormat: string;
    DecimalSeparator: Char;
  end;

  TAtlasTestPhases = class
  public const
    /// <summary>Ab dieser Formatversion schreibt der Logger Setup und TearDown getrennt.</summary>
    cPhasesFormat = 3;
    /// <summary>Unter dieser Zeit (alle Teile einer Fixture) gibt es keinen Hinweis: Bei wenigen Millisekunden ist
    /// ein „Setup ist der größte Teil“ kein Befund.</summary>
    cHintMinMs = 100;
  public
    /// <summary>Zeiten aus der Seitendatei ASide ('' = keine); vor Format 3 nur das Format.</summary>
    class function Parse(const ASide: string): TAtlasTestPhaseRun; static;
    /// <summary>AOld um ANew ergänzt: Zeiten der Tests und Fixtures von ANew ersetzen gleichnamige.</summary>
    class function Merged(const AOld, ANew: TAtlasTestPhaseRun): TAtlasTestPhaseRun; static;
    /// <summary>Summe der Tests der Fixture AName mit ihren Zeiten für SetupFixture und TearDownFixture.</summary>
    class function OfFixture(const ARun: TAtlasTestPhaseRun; const AName: string): TAtlasTestPhaseSum; static;
    /// <summary>Summe des Tests AName, bei [TestCase] seiner Fälle („Name.Fall“, „Name(…)“).</summary>
    class function OfTest(const ARun: TAtlasTestPhaseRun; const AName: string): TAtlasTestPhaseSum; static;
    /// <summary>Hinweis, wenn Setup oder TearDown mehr als die Hälfte der Zeit ausmacht und die Fixture mehrere Tests
    /// hat (und mindestens cHintMinMs dauert); sonst ''.</summary>
    class function Hint(const ASum: TAtlasTestPhaseSum; const ATexts: TAtlasTestPhaseTexts): string; static;
    /// <summary>Zeilen der Einzelheiten zur Fixture bzw. zum Test AName: die Zeiten, bei einer Fixture mit dem Hinweis;
    /// vor Format 3 der Hinweis auf die Vorlage; ohne Seitendatei oder Zeiten keine.</summary>
    class function Lines(const ARun: TAtlasTestPhaseRun; const AName: string; AIsFixture: Boolean;
      const ATexts: TAtlasTestPhaseTexts): TArray<string>; static;
    /// <summary>Zeiten in die Zeilen ARows eintragen; True, wenn eine Zeile Zeiten bekam.</summary>
    class function AddTo(var ARows: TArray<TAtlasTestSlowRow>; const ARun: TAtlasTestPhaseRun;
      ADecimalSeparator: Char): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Log;

const
  cFieldSeparator = #9;
  /// <summary>Felder je Zeile der Seitendatei: Millisekunden, Art, Text (mit Tabulatoren).</summary>
  cFieldCount = 3;
  cNone = -1;
  cPercent = 100;

{ TAtlasTestPhaseRun }

function TAtlasTestPhaseRun.HasPhases: Boolean;
begin
  Result := Format >= TAtlasTestPhases.cPhasesFormat;
end;

function TAtlasTestPhaseRun.TestIndex(const AName: string): Integer;
begin
  for Result := 0 to High(Tests) do
  begin
    if SameText(Tests[Result].Name, AName) then
    begin
      Exit;
    end;
  end;
  Result := cNone;
end;

function TAtlasTestPhaseRun.FixtureIndex(const AName: string): Integer;
begin
  for Result := 0 to High(Fixtures) do
  begin
    if SameText(Fixtures[Result].Name, AName) then
    begin
      Exit;
    end;
  end;
  Result := cNone;
end;

{ TAtlasTestPhaseSum }

function TAtlasTestPhaseSum.TotalMs: Int64;
begin
  Result := SetupFixtureMs + SetupMs + TestMs + TearDownMs + TearDownFixtureMs;
end;

type
  /// <summary>Beginn der Phasen eines Tests, solange sie laufen (cNone: nicht offen).</summary>
  TOpenTest = record
    WindowStart: Int64;
    SetupStart: Int64;
    TearDownStart: Int64;
    /// <summary>Setup und TearDown, die im Fenster T+ bis T- lagen.</summary>
    InsideMs: Int64;
  end;

  /// <summary>Zustand beim Lesen der Seitendatei.</summary>
  TPhaseReader = record
    Run: TAtlasTestPhaseRun;
    Open: TArray<TOpenTest>;
    /// <summary>Index je Name des Tests (klein) in Run.Tests.</summary>
    Index: TDictionary<string, Integer>;
    /// <summary>Offene Fixtures (verschachtelt), die innerste zuletzt.</summary>
    Fixtures: TArray<string>;
    FixtureSetupStart: Int64;
    FixtureTearDownStart: Int64;
    /// <summary>Test mit offenem Fenster; cNone ohne.</summary>
    Current: Integer;
    /// <summary>Index des Tests AName (angelegt, wenn er fehlt); ohne Namen der Test mit offenem Fenster.</summary>
    function EntryOf(const AName: string): Integer;
    function FixtureEntry: Integer;
    procedure TestBegin(AMs: Int64; const AName: string);
    procedure TestEnd(AMs: Int64);
    procedure PhaseBegin(AMs: Int64; const AName: string; ATearDown: Boolean);
    procedure PhaseEnd(AMs: Int64; const AName: string; ATearDown: Boolean);
    procedure FixturePhase(AMs: Int64; ABegin, ATearDown: Boolean);
    procedure ReadFixtureMark(AMs: Int64; const AKind, AText: string);
    procedure ReadTestMark(AMs: Int64; const AKind, AText: string);
    procedure Read(const ALine: string);
  end;

function TPhaseReader.EntryOf(const AName: string): Integer;
var
  mTest: TAtlasTestPhaseTimes;
  mOpen: TOpenTest;
begin
  if AName = '' then
  begin
    Exit(Current);
  end;
  if Index.TryGetValue(AnsiLowerCase(AName), Result) then
  begin
    Exit;
  end;
  mTest := Default(TAtlasTestPhaseTimes);
  mTest.Name := AName;
  mTest.Fixture := TAtlasTestLog.InnermostOf(Fixtures);
  mOpen := Default(TOpenTest);
  mOpen.WindowStart := cNone;
  mOpen.SetupStart := cNone;
  mOpen.TearDownStart := cNone;
  Result := Length(Run.Tests);
  Run.Tests := Run.Tests + [mTest];
  Open := Open + [mOpen];
  Index.Add(AnsiLowerCase(AName), Result);
end;

function TPhaseReader.FixtureEntry: Integer;
var
  mFixture: TAtlasTestPhaseFixture;
begin
  Result := cNone;
  if Length(Fixtures) = 0 then
  begin
    Exit;
  end;
  Result := Run.FixtureIndex(TAtlasTestLog.InnermostOf(Fixtures));
  if Result < 0 then
  begin
    mFixture := Default(TAtlasTestPhaseFixture);
    mFixture.Name := TAtlasTestLog.InnermostOf(Fixtures);
    Result := Length(Run.Fixtures);
    Run.Fixtures := Run.Fixtures + [mFixture];
  end;
end;

procedure TPhaseReader.TestBegin(AMs: Int64; const AName: string);
var
  mAt: Integer;
begin
  mAt := EntryOf(AName);
  Open[mAt].WindowStart := AMs;
  Open[mAt].InsideMs := 0;
  Current := mAt;
end;

procedure TPhaseReader.TestEnd(AMs: Int64);
begin
  if Current < 0 then
  begin
    Exit;
  end;
  Inc(Run.Tests[Current].TestMs, Max(0, AMs - Open[Current].WindowStart - Open[Current].InsideMs));
  Open[Current].WindowStart := cNone;
  Current := cNone;
end;

procedure TPhaseReader.PhaseBegin(AMs: Int64; const AName: string; ATearDown: Boolean);
var
  mAt: Integer;
begin
  mAt := EntryOf(AName);
  if mAt < 0 then
  begin
    Exit;
  end;
  if ATearDown then
  begin
    Open[mAt].TearDownStart := AMs;
  end
  else
  begin
    Open[mAt].SetupStart := AMs;
  end;
end;

procedure TPhaseReader.PhaseEnd(AMs: Int64; const AName: string; ATearDown: Boolean);
var
  mAt: Integer;
  mStart, mMs: Int64;
begin
  mAt := EntryOf(AName);
  if mAt < 0 then
  begin
    Exit;
  end;
  mStart := Open[mAt].SetupStart;
  if ATearDown then
  begin
    mStart := Open[mAt].TearDownStart;
  end;
  if mStart < 0 then
  begin
    Exit;
  end;
  mMs := Max(0, AMs - mStart);
  if ATearDown then
  begin
    Inc(Run.Tests[mAt].TearDownMs, mMs);
    Open[mAt].TearDownStart := cNone;
  end
  else
  begin
    Inc(Run.Tests[mAt].SetupMs, mMs);
    Open[mAt].SetupStart := cNone;
  end;
  // Nur, was im Fenster des Tests begann, ist nicht mehr „Test“.
  if (Open[mAt].WindowStart >= 0) and (mStart >= Open[mAt].WindowStart) then
  begin
    Inc(Open[mAt].InsideMs, mMs);
  end;
end;

procedure TPhaseReader.FixturePhase(AMs: Int64; ABegin, ATearDown: Boolean);
var
  mAt: Integer;
  mStart: Int64;
begin
  if ABegin then
  begin
    FixtureSetupStart := AMs;
    if ATearDown then
    begin
      FixtureTearDownStart := AMs;
    end;
    Exit;
  end;
  mStart := FixtureSetupStart;
  if ATearDown then
  begin
    mStart := FixtureTearDownStart;
  end;
  mAt := FixtureEntry;
  if (mAt < 0) or (mStart < 0) then
  begin
    Exit;
  end;
  if ATearDown then
  begin
    Inc(Run.Fixtures[mAt].TearDownFixtureMs, Max(0, AMs - mStart));
  end
  else
  begin
    Inc(Run.Fixtures[mAt].SetupFixtureMs, Max(0, AMs - mStart));
  end;
end;

procedure TPhaseReader.ReadFixtureMark(AMs: Int64; const AKind, AText: string);
begin
  if AKind = TAtlasTestLog.cKindFixtureBegin then
  begin
    Fixtures := Fixtures + [AText];
  end
  else if (AKind = TAtlasTestLog.cKindFixtureEnd) and (Length(Fixtures) > 0) then
  begin
    SetLength(Fixtures, Length(Fixtures) - 1);
  end
  else if (AKind = TAtlasTestLog.cKindSetupBegin) or (AKind = TAtlasTestLog.cKindSetupEnd) then
  begin
    FixturePhase(AMs, AKind = TAtlasTestLog.cKindSetupBegin, False);
  end
  else if (AKind = TAtlasTestLog.cKindTearDownFixtureBegin) or (AKind = TAtlasTestLog.cKindTearDownFixtureEnd) then
  begin
    FixturePhase(AMs, AKind = TAtlasTestLog.cKindTearDownFixtureBegin, True);
  end;
end;

procedure TPhaseReader.ReadTestMark(AMs: Int64; const AKind, AText: string);
begin
  if AKind = TAtlasTestLog.cKindTestBegin then
  begin
    TestBegin(AMs, AText);
  end
  else if AKind = TAtlasTestLog.cKindTestEnd then
  begin
    TestEnd(AMs);
  end
  else if AKind = TAtlasTestLog.cKindTestSetupBegin then
  begin
    PhaseBegin(AMs, AText, False);
  end
  else if AKind = TAtlasTestLog.cKindTestSetupEnd then
  begin
    PhaseEnd(AMs, AText, False);
  end
  else if AKind = TAtlasTestLog.cKindTestTearDownBegin then
  begin
    PhaseBegin(AMs, AText, True);
  end
  else if AKind = TAtlasTestLog.cKindTestTearDownEnd then
  begin
    PhaseEnd(AMs, AText, True);
  end;
end;

procedure TPhaseReader.Read(const ALine: string);
var
  mParts: TArray<string>;
  mMs: Int64;
  mText: string;
begin
  mParts := ALine.Split([cFieldSeparator], cFieldCount);
  if Length(mParts) < 2 then
  begin
    Exit;
  end;
  mMs := StrToInt64Def(mParts[0], 0);
  mText := '';
  if Length(mParts) > 2 then
  begin
    mText := mParts[2];
  end;
  if mParts[1] = TAtlasTestLog.cKindHead then
  begin
    Run.Format := StrToIntDef(mText, 1);
  end
  else if Run.HasPhases then
  begin
    ReadFixtureMark(mMs, mParts[1], mText);
    ReadTestMark(mMs, mParts[1], mText);
  end;
end;

{ TAtlasTestPhases }

class function TAtlasTestPhases.Parse(const ASide: string): TAtlasTestPhaseRun;
var
  mReader: TPhaseReader;
  mLine: string;
begin
  mReader := Default(TPhaseReader);
  mReader.Current := cNone;
  mReader.FixtureSetupStart := cNone;
  mReader.FixtureTearDownStart := cNone;
  mReader.Index := TDictionary<string, Integer>.Create;
  try
    for mLine in TTextLines.SplitLikeStrings(ASide) do
    begin
      mReader.Read(mLine);
    end;
    Result := mReader.Run;
  finally
    mReader.Index.Free;
  end;
end;

class function TAtlasTestPhases.Merged(const AOld, ANew: TAtlasTestPhaseRun): TAtlasTestPhaseRun;
var
  mIndex: TDictionary<string, Integer>;
  mTest: TAtlasTestPhaseTimes;
  mFixture: TAtlasTestPhaseFixture;
  mAt: Integer;
begin
  Result := ANew;
  Result.Format := Max(AOld.Format, ANew.Format);
  Result.Tests := Copy(AOld.Tests);
  Result.Fixtures := Copy(AOld.Fixtures);
  mIndex := TDictionary<string, Integer>.Create;
  try
    for mAt := 0 to High(Result.Tests) do
    begin
      mIndex.AddOrSetValue(AnsiLowerCase(Result.Tests[mAt].Name), mAt);
    end;
    for mTest in ANew.Tests do
    begin
      if mIndex.TryGetValue(AnsiLowerCase(mTest.Name), mAt) then
      begin
        Result.Tests[mAt] := mTest;
      end
      else
      begin
        mIndex.Add(AnsiLowerCase(mTest.Name), Length(Result.Tests));
        Result.Tests := Result.Tests + [mTest];
      end;
    end;
  finally
    mIndex.Free;
  end;
  for mFixture in ANew.Fixtures do
  begin
    mAt := Result.FixtureIndex(mFixture.Name);
    if mAt >= 0 then
    begin
      Result.Fixtures[mAt] := mFixture;
    end
    else
    begin
      Result.Fixtures := Result.Fixtures + [mFixture];
    end;
  end;
end;

/// <summary>Zeiten des Tests ATest zur Summe ASum.</summary>
procedure AddTest(var ASum: TAtlasTestPhaseSum; const ATest: TAtlasTestPhaseTimes);
begin
  Inc(ASum.Tests);
  Inc(ASum.SetupMs, ATest.SetupMs);
  Inc(ASum.TestMs, ATest.TestMs);
  Inc(ASum.TearDownMs, ATest.TearDownMs);
end;

class function TAtlasTestPhases.OfFixture(const ARun: TAtlasTestPhaseRun; const AName: string): TAtlasTestPhaseSum;
var
  mTest: TAtlasTestPhaseTimes;
  mAt: Integer;
begin
  Result := Default(TAtlasTestPhaseSum);
  for mTest in ARun.Tests do
  begin
    if SameText(mTest.Fixture, AName) then
    begin
      AddTest(Result, mTest);
    end;
  end;
  mAt := ARun.FixtureIndex(AName);
  if mAt >= 0 then
  begin
    Result.SetupFixtureMs := ARun.Fixtures[mAt].SetupFixtureMs;
    Result.TearDownFixtureMs := ARun.Fixtures[mAt].TearDownFixtureMs;
  end;
end;

class function TAtlasTestPhases.OfTest(const ARun: TAtlasTestPhaseRun; const AName: string): TAtlasTestPhaseSum;
var
  mTest: TAtlasTestPhaseTimes;
  mAt: Integer;
begin
  Result := Default(TAtlasTestPhaseSum);
  mAt := ARun.TestIndex(AName);
  if mAt >= 0 then
  begin
    AddTest(Result, ARun.Tests[mAt]);
    Exit;
  end;
  for mTest in ARun.Tests do
  begin
    // Fälle heißen „Methode.Fall“ bzw. „Methode(1,2)“ (AutoNameTestCase).
    if StartsText(AName + '.', mTest.Name) or StartsText(AName + '(', mTest.Name) then
    begin
      AddTest(Result, mTest);
    end;
  end;
end;

/// <summary>AMs in Prozent von ATotal, gerundet; 0 bei ATotal 0.</summary>
function PercentOf(AMs, ATotal: Int64): Integer;
begin
  Result := 0;
  if ATotal > 0 then
  begin
    Result := Integer((AMs * cPercent + ATotal div 2) div ATotal);
  end;
end;

class function TAtlasTestPhases.Hint(const ASum: TAtlasTestPhaseSum; const ATexts: TAtlasTestPhaseTexts): string;
var
  mTotal: Int64;
begin
  Result := '';
  mTotal := ASum.TotalMs;
  if (ASum.Tests < 2) or (mTotal < cHintMinMs) then
  begin
    Exit;
  end;
  if ASum.SetupMs * 2 > mTotal then
  begin
    Result := Format(ATexts.SetupHint, [PercentOf(ASum.SetupMs, mTotal)]);
  end
  else if ASum.TearDownMs * 2 > mTotal then
  begin
    Result := Format(ATexts.TearDownHint, [PercentOf(ASum.TearDownMs, mTotal)]);
  end;
end;

/// <summary>Zeilen zu einer Fixture: Überschrift mit der Zahl der Tests, die fünf Zeiten und der Hinweis.</summary>
function FixtureLines(const ASum: TAtlasTestPhaseSum; const ATexts: TAtlasTestPhaseTexts): TArray<string>;
var
  mHint: string;
begin
  Result := [Format(ATexts.FixtureHeader, [ASum.Tests]),
    Format(ATexts.SetupFixture, [TTestResults.DurationText(ASum.SetupFixtureMs, ATexts.DecimalSeparator)]),
    Format(ATexts.Setup, [TTestResults.DurationText(ASum.SetupMs, ATexts.DecimalSeparator)]),
    Format(ATexts.Test, [TTestResults.DurationText(ASum.TestMs, ATexts.DecimalSeparator)]),
    Format(ATexts.TearDown, [TTestResults.DurationText(ASum.TearDownMs, ATexts.DecimalSeparator)]),
    Format(ATexts.TearDownFixture, [TTestResults.DurationText(ASum.TearDownFixtureMs, ATexts.DecimalSeparator)])];
  mHint := TAtlasTestPhases.Hint(ASum, ATexts);
  if mHint <> '' then
  begin
    Result := Result + [mHint];
  end;
end;

class function TAtlasTestPhases.Lines(const ARun: TAtlasTestPhaseRun; const AName: string; AIsFixture: Boolean;
  const ATexts: TAtlasTestPhaseTexts): TArray<string>;
var
  mSum: TAtlasTestPhaseSum;
begin
  Result := nil;
  if ARun.Format = 0 then
  begin
    Exit;
  end;
  if not ARun.HasPhases then
  begin
    Result := [ATexts.OldFormat];
    Exit;
  end;
  if AIsFixture then
  begin
    mSum := OfFixture(ARun, AName);
  end
  else
  begin
    mSum := OfTest(ARun, AName);
  end;
  if mSum.Tests = 0 then
  begin
    Exit;
  end;
  if AIsFixture then
  begin
    Result := FixtureLines(mSum, ATexts);
    Exit;
  end;
  Result := [Format(ATexts.TestLine, [TTestResults.DurationText(mSum.SetupMs, ATexts.DecimalSeparator),
    TTestResults.DurationText(mSum.TestMs, ATexts.DecimalSeparator),
    TTestResults.DurationText(mSum.TearDownMs, ATexts.DecimalSeparator)])];
end;

class function TAtlasTestPhases.AddTo(var ARows: TArray<TAtlasTestSlowRow>; const ARun: TAtlasTestPhaseRun;
  ADecimalSeparator: Char): Boolean;
var
  mIndex, mAt: Integer;
begin
  Result := False;
  if not ARun.HasPhases then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ARows) do
  begin
    mAt := ARun.TestIndex(ARows[mIndex].Test);
    if mAt < 0 then
    begin
      Continue;
    end;
    ARows[mIndex].SetupText := TTestResults.DurationText(ARun.Tests[mAt].SetupMs, ADecimalSeparator);
    ARows[mIndex].TestText := TTestResults.DurationText(ARun.Tests[mAt].TestMs, ADecimalSeparator);
    ARows[mIndex].TearDownText := TTestResults.DurationText(ARun.Tests[mAt].TearDownMs, ADecimalSeparator);
    Result := True;
  end;
end;

end.
