/// <summary>Liest die XML-Berichte von DUnitX-Läufen (NUnit 2, NUnit 3, JUnit) in ein gemeinsames Ergebnismodell
/// (#69).</summary>
/// <remarks>
/// Ergebnisse eines DUnitX-Laufs lesen, gemeinsam für Server und Plugin
/// (#69): die XML-Berichte der DUnitX-Logger.
/// - NUnit 2 (TDUnitXXMLNUnitFileLogger, Vorgabe der Vorlage von RAD Studio):
///   &lt;test-results&gt; mit verschachtelten &lt;test-suite type="Namespace|Fixture|…"&gt;
///   und &lt;test-case name="Methode" result="Success|Failure|Error|
///   Ignored|…" time="0.012"&gt; samt &lt;failure&gt;&lt;message&gt;…&lt;/message&gt;
///   &lt;stack-trace&gt;…&lt;/stack-trace&gt;&lt;/failure&gt; bzw. &lt;reason&gt;&lt;message&gt;.
///   DUnitX schreibt den Namen relativ zur Fixture der umgebenden Suite
///   („Methode“, bei [TestCase] „Methode.Fall“, bei Fällen aus Werten
///   „Methode(1, 2)“); andere Logger schreiben den vollen Namen
///   „Unit.Fixture.Methode[.Fall]“. Beides wird gelesen.
/// - NUnit 3: &lt;test-run&gt; mit &lt;test-case fullname="…" result="Passed|Failed|
///   Skipped" label="Error" duration="…"&gt;.
/// - JUnit (TDUnitXXMLJUnitFileLogger): &lt;testsuite&gt; mit &lt;testcase
///   classname="Unit.Fixture" name="Methode" time="…"&gt; und &lt;failure&gt;, &lt;error&gt;
///   bzw. &lt;skipped&gt;. DUnitX schreibt in classname nur die Fixture, die Unit
///   ist dort der Name der testsuite.
/// Der volle Name wird in Unit, Fixture, Methode und Testfall zerlegt; die
/// Fixture kommt aus der umgebenden test-suite (NUnit) bzw. aus classname
/// (JUnit), weil Unit-Namen selbst Punkte enthalten. Aus Meldungen wie
/// „Expected 3 but got 4“ (DUnitX) und „Expected: 3 But was: 4“ (NUnit)
/// werden erwarteter und tatsächlicher Wert gelesen.
/// Zeiten: Sekunden mit Punkt oder Komma (DUnitX schreibt je nach Fassung im
/// Format des Gebietsschemas). Dauer eines Tests als Text („12 ms“, „1,2 s“)
/// und die langsamsten Tests eines Laufs (#1772).
/// Lecks (#1774): Mit Leckmonitor meldet DUnitX einen Test, der Speicher nicht
/// freigibt, als Fehlschlag (NUnit result="Failure", JUnit &lt;error&gt;) mit der
/// Meldung „40 bytes were leaked in the test method“ (bzw. „… in the
/// setup/teardown methods“, „… in the setup/test/teardown methods“), dahinter
/// ggf. der Bericht des Monitors. Die Zahl steht in LeakBytes; das Ergebnis
/// bleibt, wie der Bericht es nennt.</remarks>
unit Atlas.Text.TestResults;

interface

{$SCOPEDENUMS ON}

type
  TTestOutcome = (Passed, Failed, Error, Skipped);

  TTestCaseResult = record
    /// <summary>Name wie im Bericht, z. B. Rechner.Tests.TRechnerTests.Addiert bzw. …Addiert.Fall1.</summary>
    FullName: string;
    /// <summary>Unit (Namensraum der Fixture); '' unbekannt.</summary>
    UnitName: string;
    /// <summary>Nennt der Bericht keine Unit: die Namespace-Suiten um die Fixture, mit Punkt verbunden (NUnit-Logger
    /// von DUnitX); sonst ''. Sie beginnen wie die Unit, Ebenen mit nur einem Kind lässt DUnitX weg.</summary>
    UnitScope: string;
    Fixture: string;
    Method: string;
    /// <summary>Name des Testfalls bei [TestCase]; sonst ''.</summary>
    CaseName: string;
    Outcome: TTestOutcome;
    DurationMs: Int64;
    /// <summary>Meldung des Fehlschlags bzw. Grund des Überspringens.</summary>
    Message: string;
    /// <summary>Erwarteter und tatsächlicher Wert aus Message, wenn HasValues.</summary>
    Expected: string;
    Actual: string;
    HasValues: Boolean;
    StackTrace: string;
    /// <summary>Nicht freigegebener Speicher in Bytes, wenn der Fehlschlag die Leckmeldung von DUnitX ist (#1774);
    /// sonst 0.</summary>
    LeakBytes: Int64;
    /// <summary>Fehlgeschlagen oder mit Ausnahme abgebrochen.</summary>
    function IsFailure: Boolean;
    /// <summary>Der Test meldet ein Leck (LeakBytes &gt; 0).</summary>
    function IsLeak: Boolean;
  end;

  TTestRunResult = record
    /// <summary>Bericht gelesen; sonst NoReport oder ein Grund in Error.</summary>
    Valid: Boolean;
    /// <summary>Der Text ist kein Testbericht (weder NUnit noch JUnit); den Grund nennt der Aufrufer in seiner
    /// Sprache.</summary>
    NoReport: Boolean;
    /// <summary>Grund in der Sprache der Oberfläche, gesetzt von der Seite, die den Lauf ausführt.</summary>
    Error: string;
    /// <summary>"nunit2", "nunit3" oder "junit".</summary>
    Format: string;
    /// <summary>Dauer des Laufs laut Bericht, sonst Summe der Tests.</summary>
    DurationMs: Int64;
    Cases: TArray<TTestCaseResult>;
    /// <summary>Konsolenausgabe des Laufs und Inhalt der Seitendatei des Atlas-Loggers (Protokoll je Test,
    /// #2168); '' ohne bzw. wenn der Läufer sie nicht liest. Parse setzt sie nicht.</summary>
    Output: string;
    LogFile: string;
    /// <summary>Zahl der Testfälle mit diesem Ergebnis.</summary>
    function Count(AOutcome: TTestOutcome): Integer;
    /// <summary>Zahl aller Testfälle im Bericht.</summary>
    function Total: Integer;
    /// <summary>Fehlgeschlagene und abgebrochene Tests in Berichtsreihenfolge.</summary>
    function Failures: TArray<TTestCaseResult>;
    /// <summary>Gelesen, mindestens ein Test, keiner fehlgeschlagen.</summary>
    function AllPassed: Boolean;
  end;

  TTestResults = class
  public
    /// <summary>Liest einen XML-Bericht (Format wird erkannt).</summary>
    class function Parse(const AXml: string): TTestRunResult; static;
    /// <summary>Erwarteter und tatsächlicher Wert aus einer Meldung; False, wenn sie keine nennt.</summary>
    class function SplitValues(const AMessage: string; out AExpected, AActual: string): Boolean; static;
    /// <summary>Bytes aus der Leckmeldung von DUnitX („40 bytes were leaked in the test method“, #1774); 0, wenn
    /// AMessage keine ist.</summary>
    class function LeakBytesOf(const AMessage: string): Int64; static;
    /// <summary>Zerlegt AFullName mit der bekannten Fixture AFixture ('' = unbekannt: die letzten beiden Teile
    /// gelten als Fixture und Methode). Steht AFixture nicht im Namen, ist er relativ zur Fixture
    /// („Methode“, „Methode.Fall“ oder „Methode(1, 2)“) wie im NUnit-Bericht von DUnitX.</summary>
    class procedure SplitName(const AFullName, AFixture: string; out AUnitName, AFixtureName, AMethod,
      ACaseName: string); static;
    /// <summary>Sekunden ("0.012", "0,012") in Millisekunden; 0 bei ungültigem Text.</summary>
    class function SecondsToMs(const AText: string): Int64; static;
    /// <summary>Dauer als Text (#1772): unter einer Sekunde „12 ms“, sonst Sekunden mit einer Nachkommastelle
    /// („1,2 s“ mit ADecimalSeparator ',').</summary>
    class function DurationText(AMs: Int64; ADecimalSeparator: Char): string; static;
    /// <summary>Höchstens ACount Tests mit Dauer, die langsamsten zuerst, bei gleicher Dauer nach Namen;
    /// übersprungene zählen nicht (#1772).</summary>
    class function Slowest(const ACases: TArray<TTestCaseResult>; ACount: Integer): TArray<TTestCaseResult>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.Text.Chars,
  Atlas.Text.Xml;

{ TTestCaseResult }

function TTestCaseResult.IsFailure: Boolean;
begin
  Result := Outcome in [TTestOutcome.Failed, TTestOutcome.Error];
end;

function TTestCaseResult.IsLeak: Boolean;
begin
  Result := LeakBytes > 0;
end;

{ TTestRunResult }

function TTestRunResult.Count(AOutcome: TTestOutcome): Integer;
var
  mItem: TTestCaseResult;
begin
  Result := 0;
  for mItem in Cases do
  begin
    if mItem.Outcome = AOutcome then
    begin
      Inc(Result);
    end;
  end;
end;

function TTestRunResult.Total: Integer;
begin
  Result := Length(Cases);
end;

function TTestRunResult.Failures: TArray<TTestCaseResult>;
var
  mItem: TTestCaseResult;
begin
  Result := nil;
  for mItem in Cases do
  begin
    if mItem.IsFailure then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

function TTestRunResult.AllPassed: Boolean;
begin
  Result := Valid and (Total > 0) and (Length(Failures) = 0);
end;

{ TTestResults }

class function TTestResults.SplitValues(const AMessage: string; out AExpected, AActual: string): Boolean;
const
  // Meldungen der Frameworks, englisch und klein geschrieben verglichen.
  cNUnitExpected = 'expected:';
  cNUnitActual = 'but was:';
  cDUnitXExpected = 'expected ';
  cDUnitXActual = ' but got ';
var
  mText: string;
  mExpectedAt, mActualAt, mLineEnd: Integer;

  function Unquote(const AValue: string): string;
  begin
    Result := Trim(AValue);
    if (Length(Result) >= 2) and CharInSet(Result[1], ['"', '''', '<']) and
      (Result[Length(Result)] = Result[1]) then
    begin
      Result := Copy(Result, 2, Length(Result) - 2);
    end
    else if (Length(Result) >= 2) and (Result[1] = '<') and (Result[Length(Result)] = '>') then
    begin
      Result := Copy(Result, 2, Length(Result) - 2);
    end;
  end;

begin
  AExpected := '';
  AActual := '';
  mText := StringReplace(AMessage, #13, '', [rfReplaceAll]);
  // NUnit: "Expected: 3" und in der nächsten Zeile "But was: 4".
  mExpectedAt := Pos(cNUnitExpected, LowerCase(mText));
  mActualAt := Pos(cNUnitActual, LowerCase(mText));
  if (mExpectedAt > 0) and (mActualAt > mExpectedAt) then
  begin
    AExpected := Unquote(Copy(mText, mExpectedAt + Length(cNUnitExpected),
      mActualAt - mExpectedAt - Length(cNUnitExpected)));
    AActual := Copy(mText, mActualAt + Length(cNUnitActual), MaxInt);
    mLineEnd := Pos(#10, AActual);
    if mLineEnd > 0 then
    begin
      AActual := Copy(AActual, 1, mLineEnd - 1);
    end;
    AActual := Unquote(AActual);
    Exit(True);
  end;
  // DUnitX: "Expected 3 but got 4" (dahinter ggf. die eigene Meldung des Tests).
  mExpectedAt := Pos(cDUnitXExpected, LowerCase(mText));
  if mExpectedAt > 0 then
  begin
    mActualAt := PosEx(cDUnitXActual, LowerCase(mText), mExpectedAt + Length(cDUnitXExpected));
  end
  else
  begin
    mActualAt := 0;
  end;
  if (mExpectedAt > 0) and (mActualAt > 0) then
  begin
    AExpected := Unquote(Copy(mText, mExpectedAt + Length(cDUnitXExpected),
      mActualAt - mExpectedAt - Length(cDUnitXExpected)));
    AActual := Copy(mText, mActualAt + Length(cDUnitXActual), MaxInt);
    mLineEnd := Pos(#10, AActual);
    if mLineEnd > 0 then
    begin
      AActual := Copy(AActual, 1, mLineEnd - 1);
    end;
    AActual := Unquote(AActual);
    Exit(True);
  end;
  Result := False;
end;

class function TTestResults.LeakBytesOf(const AMessage: string): Int64;
const
  cLeaked = ' bytes were leaked in the ';
var
  mText: string;
  mAt: Integer;
begin
  Result := 0;
  mText := TrimLeft(AMessage);
  mAt := Pos(cLeaked, LowerCase(mText));
  // Die Zahl steht allein vor dem Text, sonst ist es eine andere Meldung.
  if (mAt <= 1) or not TryStrToInt64(Copy(mText, 1, mAt - 1), Result) or (Result < 0) then
  begin
    Result := 0;
  end;
end;

/// <summary>Kommt AA in der Liste der langsamsten vor AB?</summary>
function SlowerFirst(const AA, AB: TTestCaseResult): Boolean;
begin
  Result := (AA.DurationMs > AB.DurationMs) or ((AA.DurationMs = AB.DurationMs) and
    (CompareText(AA.FullName, AB.FullName) < 0));
end;

/// <summary>Zerlegt „Methode“, „Methode.Fall“ oder „Methode(1, 2)“ (Name von TDUnitXTestCase) in Methode und Fall;
/// der Fall mit Klammer behält sie wie in TDUnitXCommandLine.CaseName.</summary>
procedure SplitMethodName(const AName: string; out AMethod, ACaseName: string);
var
  mDot, mParen: Integer;
begin
  mDot := Pos('.', AName);
  mParen := Pos('(', AName);
  if (mParen > 0) and ((mDot = 0) or (mParen < mDot)) then
  begin
    AMethod := Copy(AName, 1, mParen - 1);
    ACaseName := Copy(AName, mParen, MaxInt);
  end
  else if mDot > 0 then
  begin
    AMethod := Copy(AName, 1, mDot - 1);
    ACaseName := Copy(AName, mDot + 1, MaxInt);
  end
  else
  begin
    AMethod := AName;
    ACaseName := '';
  end;
end;

class procedure TTestResults.SplitName(const AFullName, AFixture: string; out AUnitName, AFixtureName, AMethod,
  ACaseName: string);
var
  mParts: TArray<string>;
  mAt: Integer;
  mRest: string;
begin
  AUnitName := '';
  AFixtureName := AFixture;
  AMethod := '';
  ACaseName := '';
  if AFixture <> '' then
  begin
    // Die Fixture steht als eigener Teil im Namen: Unit.Fixture.Methode[.Fall].
    mAt := Pos(LowerCase('.' + AFixture + '.'), LowerCase('.' + AFullName));
    if mAt > 0 then
    begin
      AUnitName := Copy(AFullName, 1, mAt - 2);
      mRest := Copy(AFullName, mAt + Length(AFixture) + 1, MaxInt);
      AFixtureName := Copy(AFullName, mAt, Length(AFixture));
      SplitMethodName(mRest, AMethod, ACaseName);
      Exit;
    end;
    // DUnitX (NUnit-Logger): Name relativ zur Fixture, Unit unbekannt.
    SplitMethodName(AFullName, AMethod, ACaseName);
    Exit;
  end;
  mParts := AFullName.Split(['.']);
  if Length(mParts) >= 2 then
  begin
    AFixtureName := mParts[High(mParts) - 1];
    AMethod := mParts[High(mParts)];
    AUnitName := string.Join('.', mParts, 0, Length(mParts) - 2);
  end
  else
  begin
    AMethod := AFullName;
  end;
end;

class function TTestResults.SecondsToMs(const AText: string): Int64;
var
  mValue: Double;
  mSettings: TFormatSettings;
begin
  mSettings := TFormatSettings.Invariant;
  if not TryStrToFloat(StringReplace(Trim(AText), ',', '.', []), mValue, mSettings) or (mValue < 0) then
  begin
    Exit(0);
  end;
  Result := Round(mValue * 1000);
end;

class function TTestResults.DurationText(AMs: Int64; ADecimalSeparator: Char): string;
const
  cMsPerSecond = 1000;
  cMsPerTenth = 100;
  cTenthsPerSecond = 10;
var
  mTenths: Int64;
begin
  if AMs < cMsPerSecond then
  begin
    Exit(IntToStr(Max(AMs, 0)) + ' ms');
  end;
  // Auf Zehntel runden: 1250 ms ergibt „1,3 s“.
  mTenths := (AMs + cMsPerTenth div 2) div cMsPerTenth;
  Result := IntToStr(mTenths div cTenthsPerSecond) + ADecimalSeparator + IntToStr(mTenths mod cTenthsPerSecond) +
    ' s';
end;

class function TTestResults.Slowest(const ACases: TArray<TTestCaseResult>;
  ACount: Integer): TArray<TTestCaseResult>;
var
  mCase: TTestCaseResult;
  mIndex: Integer;
begin
  Result := nil;
  for mCase in ACases do
  begin
    if (mCase.DurationMs <= 0) or (mCase.Outcome = TTestOutcome.Skipped) then
    begin
      Continue;
    end;
    // Einfügen an der richtigen Stelle: stabil und ohne Sortierung der ganzen Liste.
    mIndex := Length(Result);
    while (mIndex > 0) and SlowerFirst(mCase, Result[mIndex - 1]) do
    begin
      Dec(mIndex);
    end;
    if mIndex < ACount then
    begin
      Insert(mCase, Result, mIndex);
      if Length(Result) > ACount then
      begin
        SetLength(Result, ACount);
      end;
    end;
  end;
end;

type
  /// <summary>Liest einen Bericht Knoten für Knoten; der Zustand gilt für einen Aufruf von Read.</summary>
  TReportReader = class
  private type
    /// <summary>Art einer test-suite (NUnit): Fixture, Namensraum oder etwas anderes (Assembly, Projekt).</summary>
    TSuiteKind = (Other, Namespace, Fixture);
  private
    FCursor: TXmlCursor;
    FResult: TTestRunResult;
    /// <summary>Fixture der umgebenden test-suite je Ebene (NUnit).</summary>
    FFixtures: TArray<string>;
    /// <summary>Namensraum der umgebenden test-suite je Ebene (NUnit).</summary>
    FNamespaces: TArray<string>;
    /// <summary>Art jeder offenen test-suite.</summary>
    FSuites: TArray<TSuiteKind>;
    /// <summary>Name der offenen testsuite (JUnit); '' ohne.</summary>
    FJUnitSuite: string;
    FCurrent: TTestCaseResult;
    FInCase: Boolean;
    FInMessage: Boolean;
    FInStack: Boolean;
    FInFailure: Boolean;
    FRunTimeKnown: Boolean;
    FSumMs: Int64;
    procedure SetRunTime(const ASeconds: string);
    procedure DetectFormat(const AElement: string);
    /// <summary>Unit der Fixture AFixture nach dem Namen der offenen testsuite (JUnit); '' ohne.</summary>
    function JUnitUnitOf(const AFixture: string): string;
    procedure StartSuite;
    procedure EndSuite;
    procedure StartJUnitCase;
    procedure StartNUnitCase;
    procedure StartCase;
    procedure EndCase;
    procedure TakeMessageAttribute;
    procedure StartFailure(const AElement: string);
    procedure StartCaseChild(const AElement: string);
    procedure OpenElement(const AElement: string);
    procedure CloseElement(const AElement: string);
    procedure ReadTextNode;
  public
    function Read(const AXml: string): TTestRunResult;
  end;

function IsCaseElement(const AElement: string): Boolean;
begin
  Result := (AElement = 'test-case') or (AElement = 'testcase');
end;

function IsFailureElement(const AElement: string): Boolean;
begin
  Result := (AElement = 'failure') or (AElement = 'error');
end;

/// <summary>Kann AText der Name einer Unit sein: Bezeichner, mit Punkten verbunden?</summary>
function IsUnitName(const AText: string): Boolean;
var
  mPart: string;
  mIndex: Integer;
begin
  Result := AText <> '';
  for mPart in AText.Split(['.']) do
  begin
    Result := Result and (mPart <> '') and TTextChars.IsIdentStart(mPart[1]);
    for mIndex := 2 to Length(mPart) do
    begin
      Result := Result and TTextChars.IsIdentChar(mPart[mIndex]);
    end;
  end;
end;

// Ergebnis eines NUnit-Testfalls aus den Attributen result und label (klein geschrieben).
function NUnitOutcome(const AResult, ALabel: string): TTestOutcome;
begin
  if MatchStr(AResult, ['success', 'passed']) then
  begin
    Result := TTestOutcome.Passed;
  end
  else if MatchStr(AResult, ['failure', 'failed']) then
  begin
    Result := TTestOutcome.Failed;
    if (ALabel = 'error') or (ALabel = 'cancelled') then
    begin
      Result := TTestOutcome.Error;
    end;
  end
  else if AResult = 'error' then
  begin
    Result := TTestOutcome.Error;
  end
  else
  begin
    // Ignored, Skipped, Inconclusive, NotRunnable
    Result := TTestOutcome.Skipped;
  end;
end;

{ TReportReader }

procedure TReportReader.SetRunTime(const ASeconds: string);
begin
  FResult.DurationMs := TTestResults.SecondsToMs(ASeconds);
  FRunTimeKnown := True;
end;

procedure TReportReader.DetectFormat(const AElement: string);
begin
  if AElement = 'test-results' then
  begin
    FResult.Format := 'nunit2';
  end
  else if AElement = 'test-run' then
  begin
    FResult.Format := 'nunit3';
  end
  else if MatchStr(AElement, ['testsuites', 'testsuite']) then
  begin
    FResult.Format := 'junit';
  end
  else
  begin
    Exit;
  end;
  if FCursor.SelfClosing then
  begin
    Exit;
  end;
  // Gesamtdauer: NUnit 3 "duration", JUnit "time" an der Wurzel.
  if FCursor.Attribute('duration') <> '' then
  begin
    SetRunTime(FCursor.Attribute('duration'));
  end
  else if (FResult.Format = 'junit') and (FCursor.Attribute('time') <> '') then
  begin
    SetRunTime(FCursor.Attribute('time'));
  end;
end;

procedure TReportReader.StartSuite;
var
  mType: string;
  mKind: TSuiteKind;
begin
  // Äußerste Suite (Assembly): Dauer des ganzen Laufs (NUnit 2).
  if not FRunTimeKnown and (FCursor.Attribute('time') <> '') then
  begin
    SetRunTime(FCursor.Attribute('time'));
  end;
  if FCursor.SelfClosing then
  begin
    Exit;
  end;
  mType := LowerCase(FCursor.Attribute('type'));
  mKind := TSuiteKind.Other;
  if Pos('fixture', mType) > 0 then
  begin
    mKind := TSuiteKind.Fixture;
    FFixtures := FFixtures + [FCursor.Attribute('name')];
  end
  else if mType = 'namespace' then
  begin
    mKind := TSuiteKind.Namespace;
    FNamespaces := FNamespaces + [FCursor.Attribute('name')];
  end;
  FSuites := FSuites + [mKind];
end;

procedure TReportReader.EndSuite;
begin
  if Length(FSuites) = 0 then
  begin
    Exit;
  end;
  if FSuites[High(FSuites)] = TSuiteKind.Fixture then
  begin
    SetLength(FFixtures, Length(FFixtures) - 1);
  end
  else if FSuites[High(FSuites)] = TSuiteKind.Namespace then
  begin
    SetLength(FNamespaces, Length(FNamespaces) - 1);
  end;
  SetLength(FSuites, Length(FSuites) - 1);
end;

function TReportReader.JUnitUnitOf(const AFixture: string): string;
begin
  Result := FJUnitSuite;
  if EndsText('.' + AFixture, Result) then
  begin
    SetLength(Result, Length(Result) - Length(AFixture) - 1);
  end;
  if SameText(Result, AFixture) or not IsUnitName(Result) then
  begin
    Result := '';
  end;
end;

procedure TReportReader.StartJUnitCase;
var
  mClassName, mName: string;
  mDot: Integer;
begin
  mClassName := FCursor.Attribute('classname');
  mName := FCursor.Attribute('name');
  FCurrent.FullName := mClassName + '.' + mName;
  mDot := LastDelimiter('.', mClassName);
  FCurrent.UnitName := Copy(mClassName, 1, mDot - 1);
  FCurrent.Fixture := Copy(mClassName, mDot + 1, MaxInt);
  if mDot = 0 then
  begin
    FCurrent.UnitName := JUnitUnitOf(mClassName);
    if FCurrent.UnitName <> '' then
    begin
      FCurrent.FullName := FCurrent.UnitName + '.' + FCurrent.FullName;
    end;
  end;
  // Testfall: "Methode.Fall" bzw. "Methode(1, 2)" im Namen.
  SplitMethodName(mName, FCurrent.Method, FCurrent.CaseName);
  FCurrent.DurationMs := TTestResults.SecondsToMs(FCursor.Attribute('time'));
  FCurrent.Outcome := TTestOutcome.Passed;
end;

procedure TReportReader.StartNUnitCase;
var
  mSuiteFixture, mDuration: string;
begin
  FCurrent.FullName := FCursor.Attribute('fullname');
  if FCurrent.FullName = '' then
  begin
    FCurrent.FullName := FCursor.Attribute('name');
  end;
  mSuiteFixture := '';
  if Length(FFixtures) > 0 then
  begin
    mSuiteFixture := FFixtures[High(FFixtures)];
  end;
  TTestResults.SplitName(FCurrent.FullName, mSuiteFixture, FCurrent.UnitName, FCurrent.Fixture, FCurrent.Method,
    FCurrent.CaseName);
  if FCurrent.UnitName = '' then
  begin
    FCurrent.UnitScope := string.Join('.', FNamespaces);
  end;
  mDuration := FCursor.Attribute('duration');
  if mDuration = '' then
  begin
    mDuration := FCursor.Attribute('time');
  end;
  FCurrent.DurationMs := TTestResults.SecondsToMs(mDuration);
  FCurrent.Outcome := NUnitOutcome(LowerCase(FCursor.Attribute('result')), LowerCase(FCursor.Attribute('label')));
  // executed="False"
  if SameText(FCursor.Attribute('executed'), 'False') and (FCurrent.Outcome = TTestOutcome.Passed) then
  begin
    FCurrent.Outcome := TTestOutcome.Skipped;
  end;
end;

procedure TReportReader.StartCase;
begin
  FCurrent := Default(TTestCaseResult);
  FInCase := True;
  FInFailure := False;
  if FResult.Format = 'junit' then
  begin
    StartJUnitCase;
  end
  else
  begin
    StartNUnitCase;
  end;
end;

procedure TReportReader.EndCase;
var
  mExpected, mActual: string;
begin
  FCurrent.Message := Trim(FCurrent.Message);
  FCurrent.StackTrace := Trim(FCurrent.StackTrace);
  // JUnit ohne Attribut "message": erste Zeile des Texts.
  if (FCurrent.Message = '') and FCurrent.IsFailure and (FCurrent.StackTrace <> '') then
  begin
    FCurrent.Message := FCurrent.StackTrace;
    if Pos(#10, FCurrent.Message) > 0 then
    begin
      FCurrent.Message := Trim(Copy(FCurrent.Message, 1, Pos(#10, FCurrent.Message) - 1));
    end;
  end;
  if FCurrent.IsFailure then
  begin
    FCurrent.LeakBytes := TTestResults.LeakBytesOf(FCurrent.Message);
  end;
  if FCurrent.IsFailure and TTestResults.SplitValues(FCurrent.Message, mExpected, mActual) then
  begin
    FCurrent.Expected := mExpected;
    FCurrent.Actual := mActual;
    FCurrent.HasValues := True;
  end;
  Inc(FSumMs, FCurrent.DurationMs);
  FResult.Cases := FResult.Cases + [FCurrent];
  FInCase := False;
  FInMessage := False;
  FInStack := False;
end;

procedure TReportReader.TakeMessageAttribute;
begin
  if FCursor.Attribute('message') <> '' then
  begin
    FCurrent.Message := FCursor.Attribute('message');
  end;
end;

procedure TReportReader.StartFailure(const AElement: string);
begin
  FInFailure := True;
  if AElement = 'error' then
  begin
    FCurrent.Outcome := TTestOutcome.Error;
  end
  else if FCurrent.Outcome = TTestOutcome.Passed then
  begin
    FCurrent.Outcome := TTestOutcome.Failed;
  end;
  // JUnit: Meldung im Attribut, der Text ist die Aufrufliste.
  TakeMessageAttribute;
  FInStack := (FResult.Format = 'junit') and not FCursor.SelfClosing;
end;

procedure TReportReader.StartCaseChild(const AElement: string);
begin
  if IsFailureElement(AElement) then
  begin
    StartFailure(AElement);
  end
  else if AElement = 'skipped' then
  begin
    FCurrent.Outcome := TTestOutcome.Skipped;
    TakeMessageAttribute;
  end
  else if not FCursor.SelfClosing then
  begin
    FInMessage := FInMessage or (AElement = 'message');
    FInStack := FInStack or (AElement = 'stack-trace');
  end;
end;

procedure TReportReader.OpenElement(const AElement: string);
begin
  if FResult.Format = '' then
  begin
    DetectFormat(AElement);
  end;
  if AElement = 'test-suite' then
  begin
    StartSuite;
  end
  else if (AElement = 'testsuite') and not FCursor.SelfClosing then
  begin
    FJUnitSuite := FCursor.Attribute('name');
  end
  else if IsCaseElement(AElement) then
  begin
    StartCase;
    if FCursor.SelfClosing then
    begin
      EndCase;
    end;
  end
  else if FInCase then
  begin
    StartCaseChild(AElement);
  end;
end;

procedure TReportReader.CloseElement(const AElement: string);
begin
  if AElement = 'test-suite' then
  begin
    EndSuite;
  end
  else if AElement = 'testsuite' then
  begin
    FJUnitSuite := '';
  end
  else if FInCase and IsCaseElement(AElement) then
  begin
    EndCase;
  end
  else if AElement = 'message' then
  begin
    FInMessage := False;
  end
  else if AElement = 'stack-trace' then
  begin
    FInStack := False;
  end
  else if IsFailureElement(AElement) then
  begin
    FInFailure := False;
    FInStack := False;
  end;
end;

procedure TReportReader.ReadTextNode;
begin
  if not FInCase then
  begin
    Exit;
  end;
  if FInMessage then
  begin
    FCurrent.Message := FCurrent.Message + FCursor.Value;
  end
  else if FInStack then
  begin
    FCurrent.StackTrace := FCurrent.StackTrace + FCursor.Value;
  end
  else if FInFailure and (Trim(FCursor.Value) <> '') and (FCurrent.Message = '') then
  begin
    FCurrent.Message := FCursor.Value;
  end;
end;

function TReportReader.Read(const AXml: string): TTestRunResult;
begin
  FResult := Default(TTestRunResult);
  FCursor.Init(AXml);
  while FCursor.Next do
  begin
    case FCursor.Kind of
      TXmlNodeKind.StartTag:
        OpenElement(LowerCase(FCursor.Name));
      TXmlNodeKind.EndTag:
        CloseElement(LowerCase(FCursor.Name));
      TXmlNodeKind.Text:
        ReadTextNode;
      TXmlNodeKind.Done: ;
    end;
  end;
  if FResult.Format = '' then
  begin
    FResult.NoReport := True;
  end
  else
  begin
    FResult.Valid := True;
    if not FRunTimeKnown then
    begin
      FResult.DurationMs := FSumMs;
    end;
  end;
  Result := FResult;
end;

class function TTestResults.Parse(const AXml: string): TTestRunResult;
var
  mReader: TReportReader;
begin
  mReader := TReportReader.Create;
  try
    Result := mReader.Read(AXml);
  finally
    mReader.Free;
  end;
end;

end.
