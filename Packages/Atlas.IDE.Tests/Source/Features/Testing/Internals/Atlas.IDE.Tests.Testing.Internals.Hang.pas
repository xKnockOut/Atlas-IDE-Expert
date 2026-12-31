/// <summary>Zeitgrenze je Test ohne VCL: erkennt aus der Seitendatei des Loggers, welcher Test zu lange
/// läuft.</summary>
/// <remarks>
/// Zeitgrenze je Test (#2397, tests.testTimeoutSec), ohne VCL und Open Tools API, auch unter FPC prüfbar.
/// DUnitX kennt keine Zeitgrenze je Test, und die Test-EXE schreibt ihren Bericht erst am Ende. Atlas erkennt von
/// außen, was gerade läuft: aus der Seitendatei des Atlas-Loggers (#2168, Atlas.IDE.Tests.Testing.Internals.Log), die
/// der Logger Zeile für Zeile schreibt, „Millisekunden&lt;Tab&gt;Art&lt;Tab&gt;Text“:
/// - Running liest die Datei und nennt, was offen ist: ein Test (T+ ohne T-), das Setup bzw. TearDown der Fixture
///   (S+ ohne S-) oder nur die begonnene Fixture (F+ ohne weitere Marke). Eine unvollständige letzte Zeile zählt
///   nicht.
/// - TAtlasTestWatch fragt die Datei im Takt des Prozessläufers ab und merkt sich, seit wann derselbe Test offen ist
///   (eigene Uhr des Aufrufers, weil die Zeiten der Datei von der Uhr des Testprogramms stammen). Ist die Grenze
///   erreicht, steht der hängende Test in Hung.
/// - Partial macht aus den Marken der beendeten Tests einen Teilbericht, wenn die XML-Datei fehlt, weil die EXE
///   beendet wurde. Ergebnisse kennt nur der Logger ab Format 2 (R, RM, RS vor T-); mit Format 1 ist nur die Zahl der
///   beendeten Tests bekannt.
/// Zeilen und Zeiten sind die der Seitendatei.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Hang;

interface

uses
  System.SysUtils,
  Atlas.Text.TestResults;

type
{$SCOPEDENUMS ON}
  /// <summary>Was in der Test-EXE gerade offen ist: nichts, nur eine begonnene Fixture, das Setup bzw. TearDown einer
  /// Fixture oder ein Test.</summary>
  TAtlasTestRunningKind = (None, Fixture, FixtureSetup, Test);
{$SCOPEDENUMS OFF}

  /// <summary>Der offene Eintrag der Seitendatei.</summary>
  TAtlasTestRunning = record
    Kind: TAtlasTestRunningKind;
    /// <summary>Voller Name des Tests bzw. der Fixture; '' bei None.</summary>
    Name: string;
    /// <summary>Voller Name der Fixture, in der ein Test läuft ('' bei None und Fixture).</summary>
    Fixture: string;
    /// <summary>Zeit der Marke, die den Eintrag öffnete (Uhr des Testprogramms).</summary>
    StartedMs: Int64;
    /// <summary>Derselbe offene Eintrag (Art, Name und Zeit der Marke)?</summary>
    function SameAs(const AOther: TAtlasTestRunning): Boolean;
  end;

  /// <summary>Teilbericht eines abgebrochenen Laufs.</summary>
  TAtlasTestPartial = record
    /// <summary>Ergebnisse der beendeten Tests; nur mit HasResults gültig.</summary>
    Run: TTestRunResult;
    /// <summary>Der Logger schreibt Ergebnisse (Format 2): Run enthält die beendeten Tests.</summary>
    HasResults: Boolean;
    /// <summary>Zahl der beendeten Tests, auch ohne Ergebnis (Format 1).</summary>
    Finished: Integer;
  end;

  /// <summary>Ein Test (bzw. eine Fixture), der die Zeitgrenze überschritten hat: der offene Eintrag und wie lange er
  /// offen war.</summary>
  TAtlasTestHung = record
    Running: TAtlasTestRunning;
    /// <summary>So lange war er offen, als Atlas die Test-EXE beendete (Sekunden, mindestens 1).</summary>
    Seconds: Integer;
    /// <summary>Stand des Codes (UTC) in der Test-EXE; 0 unbekannt.</summary>
    BuiltUtc: TDateTime;
  end;

  TAtlasTestHangs = class
  public
    /// <summary>Was in ASide (Inhalt der Seitendatei) gerade offen ist; None ohne Logger-Zeilen.</summary>
    class function Running(const ASide: string): TAtlasTestRunning; static;
    /// <summary>Teilbericht aus den beendeten Tests in ASide.</summary>
    class function Partial(const ASide: string): TAtlasTestPartial; static;
    /// <summary>Inhalt der Seitendatei ABytes als Text, soweit er aus vollständigen Zeilen besteht: Was der Logger
    /// gerade schreibt, bleibt weg. Es könnte mitten in einem UTF-8-Zeichen enden, das Delphi nicht entschlüsselt.
    /// </summary>
    class function SideText(const ABytes: TBytes): string; static;
    /// <summary>Der offene Eintrag ARunning, der AElapsedMs lang offen war, als hängend.</summary>
    class function HungOf(const ARunning: TAtlasTestRunning; AElapsedMs: Int64): TAtlasTestHung; static;
    /// <summary>AKnown (Hänger eines Testprojekts in dieser Sitzung) mit ANew am Ende; ein Hänger gleichen Namens
    /// (ohne Groß-/Kleinschreibung) wird ersetzt.</summary>
    class function Added(const AKnown: TArray<TAtlasTestHung>; const ANew: TAtlasTestHung): TArray<TAtlasTestHung>;
      static;
    /// <summary>Unit, Fixture, Methode und Fall des Hängers AHung; ohne Methode, wenn eine Fixture oder ihr Setup bzw.
    /// TearDown hängt.</summary>
    class function TestOf(const AHung: TAtlasTestHung): TTestCaseResult; static;
    /// <summary>Was von AKnown nach einem Lauf mit den Ergebnissen ACases noch hängt: Ein Test hängt nicht mehr,
    /// sobald er ein Ergebnis hat; ein Hänger im Setup bzw. in einer Fixture, sobald ein Test dieser Fixture eins
    /// hat. Ein Lauf ohne den Test (Rest-Lauf) lässt die Marke stehen. Lief seine Methode ganz (AWhole, volle Namen),
    /// gibt es den Fall nicht mehr.</summary>
    class function StillHung(const AKnown: TArray<TAtlasTestHung>; const ACases: TArray<TTestCaseResult>;
      const AWhole: TArray<string>): TArray<TAtlasTestHung>; overload; static;
    /// <summary>Wie oben ohne ganz gelaufene Methoden.</summary>
    class function StillHung(const AKnown: TArray<TAtlasTestHung>;
      const ACases: TArray<TTestCaseResult>): TArray<TAtlasTestHung>; overload; static;
  end;

  /// <summary>Zeitgrenze je Test: Update bei jeder Abfrage der Seitendatei, True, wenn derselbe Eintrag die Grenze
  /// erreicht hat.</summary>
  TAtlasTestWatch = class
  private
    FLimitMs: Int64;
    FCurrent: TAtlasTestRunning;
    FSinceMs: Int64;
    FElapsedMs: Int64;
    FHung: TAtlasTestRunning;
  public
    /// <summary>ALimitMs 0 oder weniger: aus.</summary>
    constructor Create(ALimitMs: Int64);
    /// <summary>ASide ist der aktuelle Inhalt der Seitendatei, ANowMs die Uhr des Aufrufers (Millisekunden).
    /// True, wenn derselbe Eintrag seit mindestens der Grenze offen ist.</summary>
    function Update(const ASide: string; ANowMs: Int64): Boolean;
    /// <summary>Der hängende Eintrag nach einem Update mit True; sonst Kind None.</summary>
    property Hung: TAtlasTestRunning read FHung;
    /// <summary>So lange war er offen, als Update True meldete.</summary>
    property ElapsedMs: Int64 read FElapsedMs;
    /// <summary>Zeitgrenze je Test in Millisekunden.</summary>
    property LimitMs: Int64 read FLimitMs;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  Atlas.IDE.Tests.Testing.Internals.CaseMatch,
  Atlas.IDE.Tests.Testing.Internals.Log;

const
  cMsPerSecond = 1000;
  cHalfSecondMs = 500;
  cFieldSeparator = #9;
  cFieldCount = 3;
  cFormatWithResults = 2;

type
  /// <summary>Lesestand der Seitendatei.</summary>
  TSideScan = record
    Format: Integer;
    Fixtures: TArray<string>;
    InSetup: Boolean;
    SetupMs: Int64;
    FixtureMs: Int64;
    FixtureOnly: Boolean;
    InTest: Boolean;
    TestName: string;
    TestFixture: string;
    TestMs: Int64;
    Code: string;
    Failure: string;
    Trace: string;
    Finished: Integer;
    Cases: TArray<TTestCaseResult>;
    DurationMs: Int64;
    procedure Read(const ALine: string);
    procedure BeginTest(AMs: Int64; const AText: string);
    procedure EndTest(AMs: Int64);
    /// <summary>Marken der Fixture und ihres Setups bzw. TearDowns; False bei einer anderen Marke.</summary>
    function ReadScope(const AKind: string; AMs: Int64; const AText: string): Boolean;
    /// <summary>Ergebnis, Meldung und Stack des offenen Tests (Format 2).</summary>
    procedure ReadDetail(const AKind, AText: string);
  end;

/// <summary>Teil hinter dem letzten Punkt: die Klasse einer Fixture.</summary>
function ShortName(const AFullName: string): string;
var
  mAt: Integer;
begin
  Result := AFullName;
  mAt := LastDelimiter('.', AFullName);
  if mAt > 0 then
  begin
    Result := Copy(AFullName, mAt + 1, MaxInt);
  end;
end;

function OutcomeOf(const ACode: string): TTestOutcome;
begin
  Result := TTestOutcome.Failed;
  if ACode = TAtlasTestLog.cResultPassed then
  begin
    Result := TTestOutcome.Passed;
  end
  else if ACode = TAtlasTestLog.cResultError then
  begin
    Result := TTestOutcome.Error;
  end
  else if ACode = TAtlasTestLog.cResultIgnored then
  begin
    Result := TTestOutcome.Skipped;
  end;
end;

/// <summary>AText als weitere Zeile hinter ABefore.</summary>
function Joined(const ABefore, AText: string): string;
begin
  Result := AText;
  if ABefore <> '' then
  begin
    Result := ABefore + #10 + AText;
  end;
end;

procedure TSideScan.EndTest(AMs: Int64);
var
  mCase: TTestCaseResult;
begin
  Inc(Finished);
  if Code <> '' then
  begin
    mCase := Default(TTestCaseResult);
    mCase.FullName := TestName;
    TTestResults.SplitName(TestName, ShortName(TestFixture), mCase.UnitName, mCase.Fixture, mCase.Method,
      mCase.CaseName);
    mCase.Outcome := OutcomeOf(Code);
    mCase.DurationMs := Max(Int64(0), AMs - TestMs);
    mCase.Message := Failure;
    mCase.StackTrace := Trace;
    mCase.LeakBytes := TTestResults.LeakBytesOf(Failure);
    mCase.HasValues := TTestResults.SplitValues(Failure, mCase.Expected, mCase.Actual);
    Cases := Cases + [mCase];
    Inc(DurationMs, mCase.DurationMs);
  end;
  InTest := False;
  TestName := '';
  TestFixture := '';
end;

procedure TSideScan.BeginTest(AMs: Int64; const AText: string);
begin
  InTest := True;
  TestName := AText;
  TestFixture := TAtlasTestLog.InnermostOf(Fixtures);
  TestMs := AMs;
  Code := '';
  Failure := '';
  Trace := '';
  FixtureOnly := False;
end;

function TSideScan.ReadScope(const AKind: string; AMs: Int64; const AText: string): Boolean;
begin
  Result := True;
  if AKind = TAtlasTestLog.cKindFixtureBegin then
  begin
    Fixtures := Fixtures + [AText];
    FixtureMs := AMs;
    FixtureOnly := True;
  end
  else if AKind = TAtlasTestLog.cKindFixtureEnd then
  begin
    if Length(Fixtures) > 0 then
    begin
      SetLength(Fixtures, Length(Fixtures) - 1);
    end;
    FixtureOnly := False;
  end
  else if (AKind = TAtlasTestLog.cKindSetupBegin) or (AKind = TAtlasTestLog.cKindTearDownFixtureBegin) then
  begin
    InSetup := True;
    SetupMs := AMs;
    FixtureOnly := False;
  end
  else if (AKind = TAtlasTestLog.cKindSetupEnd) or (AKind = TAtlasTestLog.cKindTearDownFixtureEnd) then
  begin
    InSetup := False;
    FixtureOnly := False;
  end
  else
  begin
    Result := False;
  end;
end;

procedure TSideScan.ReadDetail(const AKind, AText: string);
begin
  if AKind = TAtlasTestLog.cKindResult then
  begin
    Code := AText;
  end
  else if AKind = TAtlasTestLog.cKindMessage then
  begin
    Failure := Joined(Failure, AText);
  end
  else if AKind = TAtlasTestLog.cKindStack then
  begin
    Trace := Joined(Trace, AText);
  end;
end;

procedure TSideScan.Read(const ALine: string);
var
  mParts: TArray<string>;
  mMs: Int64;
  mKind, mText: string;
begin
  mParts := ALine.Split([cFieldSeparator], cFieldCount);
  if Length(mParts) < 2 then
  begin
    Exit;
  end;
  mMs := StrToInt64Def(mParts[0], 0);
  mKind := mParts[1];
  mText := '';
  if Length(mParts) > 2 then
  begin
    mText := mParts[2];
  end;
  if mKind = TAtlasTestLog.cKindHead then
  begin
    Format := StrToIntDef(mText, 1);
  end
  else if mKind = TAtlasTestLog.cKindTestBegin then
  begin
    BeginTest(mMs, mText);
  end
  else if (mKind = TAtlasTestLog.cKindTestEnd) and InTest then
  begin
    EndTest(mMs);
  end
  else if not ReadScope(mKind, mMs, mText) then
  begin
    ReadDetail(mKind, mText);
  end;
end;

/// <summary>Liest alle vollständigen Zeilen von ASide in AScan; eine letzte Zeile ohne Zeilenende kann halb
/// geschrieben sein und zählt nicht.</summary>
procedure ScanSide(const ASide: string; var AScan: TSideScan);
var
  mPos, mEnd: Integer;
  mLine: string;
begin
  mPos := 1;
  while mPos <= Length(ASide) do
  begin
    mEnd := PosEx(#10, ASide, mPos);
    if mEnd = 0 then
    begin
      Break;
    end;
    mLine := Copy(ASide, mPos, mEnd - mPos);
    if (mLine <> '') and (mLine[Length(mLine)] = #13) then
    begin
      SetLength(mLine, Length(mLine) - 1);
    end;
    AScan.Read(mLine);
    mPos := mEnd + 1;
  end;
end;

{ TAtlasTestRunning }

function TAtlasTestRunning.SameAs(const AOther: TAtlasTestRunning): Boolean;
begin
  Result := (Kind = AOther.Kind) and (StartedMs = AOther.StartedMs) and (Name = AOther.Name);
end;

{ TAtlasTestHangs }

class function TAtlasTestHangs.Running(const ASide: string): TAtlasTestRunning;
var
  mScan: TSideScan;
begin
  Result := Default(TAtlasTestRunning);
  mScan := Default(TSideScan);
  ScanSide(ASide, mScan);
  if mScan.InTest then
  begin
    Result.Kind := TAtlasTestRunningKind.Test;
    Result.Name := mScan.TestName;
    Result.Fixture := mScan.TestFixture;
    Result.StartedMs := mScan.TestMs;
  end
  else if mScan.InSetup and (Length(mScan.Fixtures) > 0) then
  begin
    Result.Kind := TAtlasTestRunningKind.FixtureSetup;
    Result.Name := TAtlasTestLog.InnermostOf(mScan.Fixtures);
    Result.StartedMs := mScan.SetupMs;
  end
  else if mScan.FixtureOnly and (Length(mScan.Fixtures) > 0) then
  begin
    Result.Kind := TAtlasTestRunningKind.Fixture;
    Result.Name := TAtlasTestLog.InnermostOf(mScan.Fixtures);
    Result.StartedMs := mScan.FixtureMs;
  end;
end;

class function TAtlasTestHangs.Partial(const ASide: string): TAtlasTestPartial;
var
  mScan: TSideScan;
begin
  Result := Default(TAtlasTestPartial);
  mScan := Default(TSideScan);
  ScanSide(ASide, mScan);
  Result.Finished := mScan.Finished;
  Result.HasResults := mScan.Format >= cFormatWithResults;
  if Result.HasResults then
  begin
    Result.Run.Valid := True;
    Result.Run.Format := 'atlas-log';
    Result.Run.Cases := mScan.Cases;
    Result.Run.DurationMs := mScan.DurationMs;
  end;
end;

class function TAtlasTestHangs.SideText(const ABytes: TBytes): string;
var
  mEnd: Integer;
begin
  Result := '';
  mEnd := High(ABytes);
  // Das Zeilenende #10 kommt in keinem Mehrbyte-Zeichen von UTF-8 vor.
  while (mEnd >= 0) and (ABytes[mEnd] <> Ord(#10)) do
  begin
    Dec(mEnd);
  end;
  if mEnd >= 0 then
  begin
    Result := TEncoding.UTF8.GetString(ABytes, 0, mEnd + 1);
  end;
end;

class function TAtlasTestHangs.HungOf(const ARunning: TAtlasTestRunning; AElapsedMs: Int64): TAtlasTestHung;
begin
  Result := Default(TAtlasTestHung);
  Result.Running := ARunning;
  Result.Seconds := Integer(Max(Int64(1), (AElapsedMs + cHalfSecondMs) div cMsPerSecond));
end;

class function TAtlasTestHangs.Added(const AKnown: TArray<TAtlasTestHung>;
  const ANew: TAtlasTestHung): TArray<TAtlasTestHung>;
var
  mHung: TAtlasTestHung;
begin
  Result := nil;
  for mHung in AKnown do
  begin
    if not SameText(mHung.Running.Name, ANew.Running.Name) then
    begin
      Result := Result + [mHung];
    end;
  end;
  Result := Result + [ANew];
end;

class function TAtlasTestHangs.TestOf(const AHung: TAtlasTestHung): TTestCaseResult;
var
  mFixture: string;
begin
  Result := Default(TTestCaseResult);
  Result.FullName := AHung.Running.Name;
  if AHung.Running.Kind = TAtlasTestRunningKind.Test then
  begin
    TTestResults.SplitName(AHung.Running.Name, ShortName(AHung.Running.Fixture), Result.UnitName, Result.Fixture,
      Result.Method, Result.CaseName);
  end
  else
  begin
    mFixture := ShortName(AHung.Running.Name);
    Result.Fixture := mFixture;
    Result.UnitName := Copy(AHung.Running.Name, 1, Length(AHung.Running.Name) - Length(mFixture) - 1);
  end;
end;

/// <summary>Beendet das Ergebnis ACase den Hänger ATest (aus TestOf)? Ohne Methode genügt ein Test der Fixture.
/// </summary>
function Ends(const ATest, ACase: TTestCaseResult): Boolean;
begin
  if ATest.Method = '' then
  begin
    Result := SameText(ACase.Fixture, ATest.Fixture) and
      ((ACase.UnitName = '') or SameText(ACase.UnitName, ATest.UnitName));
  end
  else
  begin
    Result := SameText(ACase.FullName, ATest.FullName) or TAtlasTestCaseMatch.SameTest(ACase, ATest);
  end;
end;

class function TAtlasTestHangs.StillHung(const AKnown: TArray<TAtlasTestHung>;
  const ACases: TArray<TTestCaseResult>): TArray<TAtlasTestHung>;
begin
  Result := StillHung(AKnown, ACases, nil);
end;

class function TAtlasTestHangs.StillHung(const AKnown: TArray<TAtlasTestHung>; const ACases: TArray<TTestCaseResult>;
  const AWhole: TArray<string>): TArray<TAtlasTestHung>;
var
  mHung: TAtlasTestHung;
  mTest, mCase: TTestCaseResult;
  mEnded: Boolean;
begin
  Result := nil;
  for mHung in AKnown do
  begin
    mTest := TestOf(mHung);
    mEnded := MatchText(TAtlasTestCaseMatch.MethodName(mTest), AWhole);
    for mCase in ACases do
    begin
      if mEnded or Ends(mTest, mCase) then
      begin
        mEnded := True;
        Break;
      end;
    end;
    if not mEnded then
    begin
      Result := Result + [mHung];
    end;
  end;
end;

{ TAtlasTestWatch }

constructor TAtlasTestWatch.Create(ALimitMs: Int64);
begin
  inherited Create;
  FLimitMs := ALimitMs;
end;

function TAtlasTestWatch.Update(const ASide: string; ANowMs: Int64): Boolean;
var
  mRunning: TAtlasTestRunning;
begin
  Result := False;
  FHung := Default(TAtlasTestRunning);
  if FLimitMs <= 0 then
  begin
    Exit;
  end;
  mRunning := TAtlasTestHangs.Running(ASide);
  if mRunning.Kind = TAtlasTestRunningKind.None then
  begin
    FCurrent := mRunning;
    Exit;
  end;
  if not mRunning.SameAs(FCurrent) then
  begin
    FCurrent := mRunning;
    FSinceMs := ANowMs;
  end;
  FElapsedMs := ANowMs - FSinceMs;
  if FElapsedMs >= FLimitMs then
  begin
    FHung := FCurrent;
    Result := True;
  end;
end;

end.
