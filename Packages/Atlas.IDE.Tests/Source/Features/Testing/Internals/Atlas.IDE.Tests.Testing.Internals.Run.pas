/// <summary>DUnitX-Tests aus der IDE ausführen, Teil ohne VCL: Testprogramm erkennen, Ziel, Bericht und
/// Stand.</summary>
/// <remarks>
/// DUnitX-Tests aus der IDE ausführen (#69), ohne VCL und Open Tools API:
/// - Testprogramm erkennen (Hauptdatei verwendet DUnitX.TestFramework) und
///   entscheiden, ob die Tests nach einem Build laufen (Einstellungen
///   TestRun und TestsAfterBuild, nur nach einem Build, der nach der Bewertung
///   von #530 als erfolgreich gilt (build.zeroHints, build.warningsAsErrors,
///   Basislinie; Atlas.Plugin.Build.Verdict); nie nach der Hintergrundprüfung und
///   nie nach einem Build, den Atlas oder ein KI-Assistent angestoßen hat).
/// - Ergebnis aus dem XML-Bericht (Atlas.Text.TestResults) den Testmethoden
///   zuordnen: Unit der Fixture über das Projekt, darin der Methodenkopf im
///   implementation-Teil (Atlas.Text.DUnitX, gemeinsam mit dem MCP-Werkzeug
///   run_tests und #154).
/// - Daraus Probleme im Editor (Quelle "DUnitX", erwarteter und tatsächlicher
///   Wert; mit tests.failureAtAssert an der Assert-Zeile, #1771,
///   Atlas.IDE.Tests.Testing.Internals.AssertLine, und mit tests.failureInline dahinter kurz
///   „erwartet 4, erhalten 3“ in Details), den Abschnitt "tests" der
///   Projekt-Zusammenfassung (#592, Karte
///   Tests #763, mit den langsamsten Tests #1772) und den Stand je Test für die
///   Code Lens samt Dauer (#1772); veraltete Ergebnisse (#1770,
///   Atlas.IDE.Tests.Testing.Internals.Stale) zählt die Marke nicht als bestanden.
/// Dateien liest der Aufrufer (Puffer der IDE oder Platte); Zeilen sind hier
/// 0-basiert, in der Zusammenfassung 1-basiert.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Run;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Stale,
  Atlas.IDE.Tests.Testing.Internals.Flaky,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tests.Testing.Contract.Durations;

type
{$SCOPEDENUMS ON}
  /// <summary>Stand eines Tests bzw. einer Fixture nach dem letzten Lauf. Partial: Von mehreren Tests (Fixture,
  /// [TestCase]-Methode) lief erst ein Teil, keiner schlug fehl.</summary>
  TAtlasTestStatus = (Unknown, Passed, Failed, Partial);
  /// <summary>Ende eines Laufs der Test-EXE: abgebrochen (Serie, #1782), Zeitgrenze des Laufs, ein Test hing und die
  /// EXE wurde beendet (Zeitgrenze je Test, #2397; der Teilbericht liegt vor), ohne gültigen Bericht oder mit
  /// Bericht.</summary>
  TAtlasTestFinish = (Cancelled, TimedOut, Hung, NoReport, Report);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Test, den der Lauf einer Marke ergibt: Methode und Fall ('' ohne [TestCase]).</summary>
  TAtlasTestKey = record
    Method: string;
    CaseName: string;
  end;

  /// <summary>Stand der Tests einer Marke (Fixture, Test mit Fällen) über alle bisherigen Läufe.</summary>
  TAtlasTestTally = record
    /// <summary>Tests der Marke.</summary>
    Total: Integer;
    /// <summary>Davon mit Ergebnis (bestanden, fehlgeschlagen oder übersprungen).</summary>
    Ran: Integer;
    Passed: Integer;
    Failed: Integer;
    /// <summary>Davon mit veraltetem Ergebnis: Der Test wurde seit dem Lauf geändert (#1770).</summary>
    Stale: Integer;
    /// <summary>Davon bestanden, aber veraltet.</summary>
    StalePassed: Integer;
    /// <summary>Summe der Dauer aller Tests mit Ergebnis (#1772).</summary>
    DurationMs: Int64;
    /// <summary>Dauer des langsamsten Tests der Marke; ein Test mit Fällen zählt als Summe seiner Fälle (#1772).
    /// </summary>
    SlowestMs: Int64;
    /// <summary>Davon bestanden mit Leck und die Summe ihrer nicht freigegebenen Bytes (#1774).</summary>
    Leaked: Integer;
    LeakBytes: Int64;
    /// <summary>Failed bei einem Fehlschlag; Passed erst, wenn jeder Test ein Ergebnis hat und mindestens einer
    /// bestand; Partial, wenn erst ein Teil lief; sonst Unknown. Stand des letzten Laufs, auch wenn er veraltet
    /// ist.</summary>
    function Status: TAtlasTestStatus;
    /// <summary>Mindestens ein Ergebnis ist veraltet (#1770).</summary>
    function IsStale: Boolean;
    /// <summary>Bestandene Tests ohne die veralteten: die Zählung „3/4 bestanden“.</summary>
    function FreshPassed: Integer;
    /// <summary>Stand für die Marke: wie Status, nur gilt eine Marke über mehrere Tests mit veraltetem bestandenem
    /// Ergebnis als Partial (die Zählung nimmt es nicht als bestanden).</summary>
    function Shown: TAtlasTestStatus;
    /// <summary>ACaption mit der Dauer der Marke (Summe) und „langsam“, wenn ihr langsamster Test über ASlowMs liegt
    /// (ASlow); ohne Dauer ACaption (#1772, TAtlasTestDurations.Caption).</summary>
    function WithDuration(const ACaption: string; ASlowMs: Integer; const ATexts: TAtlasTestDurationTexts;
      out ASlow: Boolean): string;
  end;

  /// <summary>Ist das Ergebnis des Tests AMethod (der Fixture der Marke) veraltet (#1770)?</summary>
  TAtlasTestStaleFunc = Atlas.IDE.Tests.Testing.Internals.Stale.TAtlasTestStaleFunc;
  /// <summary>Tests einer Unit mit veraltetem Ergebnis (#1770).</summary>
  TAtlasTestStaleKeys = Atlas.IDE.Tests.Testing.Internals.Stale.TAtlasTestStaleKeys;
  /// <summary>Stand der Tests einer Unit und seine Abfragen (#1770, #1773); deklariert in
  /// Atlas.IDE.Tests.Testing.Internals.Flaky.</summary>
  TAtlasTestUnitState = Atlas.IDE.Tests.Testing.Internals.Flaky.TAtlasTestUnitState;
  TAtlasTestStateQueries = Atlas.IDE.Tests.Testing.Internals.Flaky.TAtlasTestStateQueries;

  /// <summary>Datei der Unit AUnitName im Testprojekt; '' ohne. Deklariert in Atlas.IDE.Tests.Testing.Internals.Stale
  /// (ohne Windows-Abhängigkeiten, auch unter FPC prüfbar).</summary>
  TAtlasTestUnitFile = Atlas.IDE.Tests.Testing.Internals.Stale.TAtlasTestUnitFile;
  /// <summary>Zeilen einer Datei (ohne Zeilenende); False, wenn sie nicht lesbar ist.</summary>
  TAtlasTestReadLines = Atlas.IDE.Tests.Testing.Internals.Stale.TAtlasTestReadLines;

  /// <summary>Was läuft: Testprojekt, Ziel und Filter.</summary>
  TAtlasTestTarget = record
    /// <summary>.dproj des Testprojekts.</summary>
    Project: string;
    Configuration: string;
    Platform: string;
    /// <summary>Test-EXE (Zielname des Projekts).</summary>
    Executable: string;
    /// <summary>Namen für --run; leer = alle.</summary>
    Tests: TArray<string>;
    /// <summary>Lauf ohne Spuren (Suche nach dem Verursacher, #2400): Der Bericht geht nur an den Aufrufer (Ende im
    /// Hintergrund), nicht in Ergebnisse, Verlauf, Probleme und Meldungsansicht.</summary>
    Silent: Boolean;
    /// <summary>Beginn des Builds vor dem Lauf (UTC); 0, wenn die vorhandene EXE läuft.</summary>
    BuildUtc: TDateTime;
    /// <summary>Stand des Codes in der Test-EXE (UTC, #2053): Beginn des Builds vor dem Lauf, sonst die Zeit der EXE; 0
    /// ohne EXE. Was danach gespeichert wurde, hat der Lauf nicht geprüft.</summary>
    function BuiltUtc: TDateTime;
    /// <summary>Dasselbe Ziel mit den Namen ATests: ein weiterer Lauf derselben EXE mit demselben Stand des Codes.
    /// </summary>
    function WithTests(const ATests: TArray<string>): TAtlasTestTarget;
  end;

  /// <summary>Fehlgeschlagener Test mit Fundstelle.</summary>
  TAtlasTestFailure = record
    Test: TTestCaseResult;
    /// <summary>Datei der Testunit; '' ohne Fundstelle.</summary>
    FileName: string;
    /// <summary>Zeile des Methodenkopfs bzw. der fehlgeschlagenen Anweisung (AtAssert, 0-basiert); -1 ohne.
    /// </summary>
    Line: Integer;
    /// <summary>Line ist die Anweisung, an der der Test fehlschlug (#1771), nicht der Methodenkopf.</summary>
    AtAssert: Boolean;
    /// <summary>Erstes und letztes Zeichen des Texts in der Zeile (0-basiert) für die Markierung.</summary>
    StartCharacter: Integer;
    EndCharacter: Integer;
  end;

  TAtlasTestRun = class
  public const
    /// <summary>Zeitlimit eines Laufs.</summary>
    cTimeoutMs = 600000;
    /// <summary>Auftraggeber eines Builds vor den Tests (Compile-Ereignisse #527): löst keinen Lauf nach dem
    /// Build aus.</summary>
    cRequestedBy = 'tests';
  private
    /// <summary>ACases mit Fundstelle; liest jede Testunit höchstens einmal; AAtAssert wie bei Failures.</summary>
    class function Placed(const ACases: TArray<TTestCaseResult>; const AUnitFile: TAtlasTestUnitFile;
      const AReadLines: TAtlasTestReadLines; AAtAssert: Boolean): TArray<TAtlasTestFailure>; static;
  public
    /// <summary>Hauptdatei eines DUnitX-Testprogramms?</summary>
    class function IsTestProgram(const ALines: TArray<string>): Boolean; static;
    /// <summary>Kann Atlas eine EXE der Plattform starten (Windows)? '' gilt als Win32 der IDE.</summary>
    class function CanRun(const APlatform: string): Boolean; static;
    /// <summary>Tests nach diesem Build ausführen? ASucceeded: Der Build gilt als erfolgreich
    /// (TAtlasBuildVerdict.Effective, #530). AIsTestProgram: das gebaute Projekt ist ein Testprogramm.
    /// ARequestedBy: Auftraggeber des Builds ('' = Benutzer).</summary>
    class function ShouldRunAfterBuild(const ASettings: TAtlasPluginSettings; ASucceeded, ABackground: Boolean;
      const ARequestedBy: string; AIsTestProgram: Boolean): Boolean; static;
    /// <summary>Fehlgeschlagene Tests mit Fundstelle; liest jede Testunit höchstens einmal.</summary>
    class function Failures(const ARun: TTestRunResult; const AUnitFile: TAtlasTestUnitFile;
      const AReadLines: TAtlasTestReadLines): TArray<TAtlasTestFailure>; overload; static;
    /// <summary>Wie oben; mit AAtAssert an der Zeile der fehlgeschlagenen Anweisung, wenn sie sich bestimmen lässt
    /// (Stacktrace, eindeutiger Assert; #1771, tests.failureAtAssert).</summary>
    class function Failures(const ARun: TTestRunResult; const AUnitFile: TAtlasTestUnitFile;
      const AReadLines: TAtlasTestReadLines; AAtAssert: Boolean): TArray<TAtlasTestFailure>; overload; static;
    /// <summary>Beliebige Tests ACases mit Fundstelle am Methodenkopf (langsamste Tests, #1772).</summary>
    class function Locate(const ACases: TArray<TTestCaseResult>; const AUnitFile: TAtlasTestUnitFile;
      const AReadLines: TAtlasTestReadLines): TArray<TAtlasTestFailure>; static;
    /// <summary>Kurzer Name eines Tests für Meldungen: Fixture.Methode[.Fall].</summary>
    class function ShortName(const ACase: TTestCaseResult): string; static;
    /// <summary>Text des Problems: AValuesFormat (%s Name, %s erwartet, %s erhalten) mit erwartetem und
    /// tatsächlichem Wert, sonst AFormat (%s Name, %s Meldung).</summary>
    class function ProblemText(const ACase: TTestCaseResult; const AFormat, AValuesFormat: string): string; static;
    /// <summary>Probleme je Datei (nur Tests mit Fundstelle) für den Problem-Speicher.</summary>
    class function Problems(const AFailures: TArray<TAtlasTestFailure>; const AFormat,
      AValuesFormat: string): TArray<TPair<string, TAtlasProblem>>; overload; static;
    /// <summary>Wie oben; an der Assert-Zeile mit Werten steht AInlineFormat (%s erwartet, %s erhalten) in Details,
    /// der kurze Text hinter der Zeile (#1771, tests.failureInline); '' = ohne.</summary>
    class function Problems(const AFailures: TArray<TAtlasTestFailure>; const AFormat, AValuesFormat,
      AInlineFormat: string): TArray<TPair<string, TAtlasProblem>>; overload; static;
    /// <summary>Warnungen je Datei für bestandene Tests mit Leck ALeaks (Locate, am Methodenkopf; #1774); AFormat:
    /// %s Name, %d Bytes.</summary>
    class function LeakProblems(const ALeaks: TArray<TAtlasTestFailure>;
      const AFormat: string): TArray<TPair<string, TAtlasProblem>>; static;
    /// <summary>Abschnitt "tests" der Projekt-Zusammenfassung; höchstens TAtlasProjectTests.cMaxFailures Tests.
    /// </summary>
    class function SummaryOf(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult;
      const AFailures: TArray<TAtlasTestFailure>; AAtUtc: TDateTime): TAtlasProjectTests; overload; static;
    /// <summary>Wie oben, dazu die langsamsten Tests ASlowest (Locate, langsamster zuerst; höchstens
    /// TAtlasProjectTests.cMaxSlowest, #1772).</summary>
    class function SummaryOf(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult;
      const AFailures, ASlowest: TArray<TAtlasTestFailure>; AAtUtc: TDateTime): TAtlasProjectTests; overload;
      static;
    /// <summary>Stand eines Tests (AMethod) bzw. einer Fixture (AMethod = '') in den Ergebnissen: Failed, wenn
    /// ein Fall fehlschlug, Passed, wenn mindestens einer bestand und keiner fehlschlug, sonst Unknown.</summary>
    class function StatusOf(const ACases: TArray<TTestCaseResult>; const AUnitName, AFixture,
      AMethod: string): TAtlasTestStatus; overload; static;
    /// <summary>Wie oben, nur der Fall ACaseName eines [TestCase] (#585); ACaseName '' = alle Fälle.</summary>
    class function StatusOf(const ACases: TArray<TTestCaseResult>; const AUnitName, AFixture, AMethod,
      ACaseName: string): TAtlasTestStatus; overload; static;
    /// <summary>Tests, die der Lauf einer Marke ergibt: Fixture AFixtureIndex, Test ATestIndex (-1 = alle) und Fall
    /// ACaseIndex (-1 = alle). Tests mit [Ignore] zählen nicht.</summary>
    class function Expected(const AUnit: TDUnitXUnit; AFixtureIndex, ATestIndex,
      ACaseIndex: Integer): TArray<TAtlasTestKey>; static;
    /// <summary>Stand der Tests AKeys der Fixture AFixture in den Ergebnissen.</summary>
    class function TallyOf(const ACases: TArray<TTestCaseResult>; const AUnitName, AFixture: string;
      const AKeys: TArray<TAtlasTestKey>): TAtlasTestTally; overload; static;
    /// <summary>Wie oben; AStale nennt Tests, deren Ergebnis veraltet ist (#1770), nil = keine.</summary>
    class function TallyOf(const ACases: TArray<TTestCaseResult>; const AUnitName, AFixture: string;
      const AKeys: TArray<TAtlasTestKey>; const AStale: TAtlasTestStaleFunc): TAtlasTestTally; overload; static;
    /// <summary>Für TallyOf: Ist das Ergebnis eines Tests der Fixture AFixture in Unit AUnitName veraltet? AKeys
    /// sind die Schlüssel der veralteten Tests (TAtlasTestStamps.StaleIn, #1770); nil ohne.</summary>
    class function StaleOf(const AKeys: TArray<string>; const AUnitName, AFixture: string): TAtlasTestStaleFunc;
      static;
    /// <summary>Ergebnisse ACases, ersetzt bzw. ergänzt um AFresh (TAtlasTestCaseMatch.SameTest): der Stand nach einem
    /// weiteren Lauf.</summary>
    class function Merged(const ACases, AFresh: TArray<TTestCaseResult>): TArray<TTestCaseResult>; static;
    /// <summary>Wie Merged, ohne Ergebnisse von Tests, die nicht in AKnown stehen: Fälle, die es nicht mehr gibt, hat
    /// das Ergebnisbuch schon verworfen.</summary>
    class function MergedKnown(const ACases, AFresh, AKnown: TArray<TTestCaseResult>): TArray<TTestCaseResult>;
      static;
    /// <summary>Ergebnisse zu Unit AUnitName, Fixture AFixture, Methode AMethod ('' = alle) und Fall ACaseName
    /// ('' = alle) in Berichtsreihenfolge (Fenster „Atlas-Tests“, #1776).</summary>
    class function ResultsOf(const ACases: TArray<TTestCaseResult>; const AUnitName, AFixture, AMethod,
      ACaseName: string): TArray<TTestCaseResult>; static;
    /// <summary>Ende des Laufs mit Ausgang AOutcome des Prozessläufers; AValid: Der Bericht ließ sich lesen.
    /// </summary>
    class function FinishOf(AOutcome: TAtlasVcsOutcome; AValid: Boolean): TAtlasTestFinish; static;
    /// <summary>Lauf mit Ende AFinish und Bericht ARun ging schief (#2467): mindestens ein Test fehlgeschlagen
    /// oder mit Fehler, bzw. ohne Bericht, nach der Zeitgrenze oder mit einem hängenden Test abgebrochen. Nicht nach
    /// einem Abbruch durch den Benutzer.</summary>
    class function WentWrong(AFinish: TAtlasTestFinish; const ARun: TTestRunResult): Boolean; static;
    /// <summary>Die letzten ACount Zeilen von ALines (alle, wenn es weniger sind).</summary>
    class function LastLines(const ALines: TArray<string>; ACount: Integer): TArray<string>; static;
    /// <summary>Ist AFileName die Datei der Unit AUnitName (.pas, Name ohne Groß-/Kleinschreibung)?</summary>
    class function IsUnitFile(const AFileName, AUnitName: string): Boolean; static;
  end;

implementation

uses
  System.Math,
  Atlas.Text.Files,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Problems.Store,
  Atlas.IDE.Tests.Testing.Internals.AssertLine,
  Atlas.IDE.Tests.Testing.Internals.CaseMatch,
  Atlas.IDE.Tests.Testing.Internals.Durations,
  Atlas.IDE.Tests.Testing.Internals.Settings;

{ TAtlasTestTally }

function TAtlasTestTally.Status: TAtlasTestStatus;
begin
  Result := TAtlasTestStatus.Unknown;
  if Failed > 0 then
  begin
    Result := TAtlasTestStatus.Failed;
  end
  else if (Total > 0) and (Ran >= Total) and (Passed > 0) then
  begin
    Result := TAtlasTestStatus.Passed;
  end
  else if (Ran > 0) and (Ran < Total) then
  begin
    Result := TAtlasTestStatus.Partial;
  end;
end;

function TAtlasTestTally.IsStale: Boolean;
begin
  Result := Stale > 0;
end;

function TAtlasTestTally.FreshPassed: Integer;
begin
  Result := Passed - StalePassed;
end;

function TAtlasTestTally.Shown: TAtlasTestStatus;
begin
  Result := Status;
  if (Result = TAtlasTestStatus.Passed) and (StalePassed > 0) and (Total > 1) then
  begin
    Result := TAtlasTestStatus.Partial;
  end;
end;

function TAtlasTestTally.WithDuration(const ACaption: string; ASlowMs: Integer;
  const ATexts: TAtlasTestDurationTexts; out ASlow: Boolean): string;
begin
  Result := TAtlasTestDurations.Caption(ACaption, DurationMs, SlowestMs, ASlowMs, ATexts, ASlow);
end;

{ TAtlasTestTarget }

function TAtlasTestTarget.BuiltUtc: TDateTime;
begin
  Result := BuildUtc;
  if (Result = 0) and not TTextFiles.LastWriteUtc(Executable, Result) then
  begin
    Result := 0;
  end;
end;

function TAtlasTestTarget.WithTests(const ATests: TArray<string>): TAtlasTestTarget;
begin
  Result := Self;
  Result.Tests := ATests;
end;

{ TAtlasTestRun }

class function TAtlasTestRun.IsTestProgram(const ALines: TArray<string>): Boolean;
begin
  Result := TDUnitXSource.UsesDUnitX(ALines);
end;

class function TAtlasTestRun.CanRun(const APlatform: string): Boolean;
begin
  Result := (APlatform = '') or SameText(APlatform, 'Win32') or SameText(APlatform, 'Win64') or
    SameText(APlatform, 'Win64x');
end;

class function TAtlasTestRun.ShouldRunAfterBuild(const ASettings: TAtlasPluginSettings; ASucceeded,
  ABackground: Boolean; const ARequestedBy: string; AIsTestProgram: Boolean): Boolean;
begin
  // build.zeroHints und build.warningsAsErrors stecken in ASucceeded (eine Bewertung, #530).
  Result := ASettings.Enabled and ASettings.TestRun and TAtlasTestingSettings.From(ASettings).TestsAfterBuild and
    ASucceeded and
    not ABackground and (ARequestedBy = '') and AIsTestProgram;
end;

/// <summary>Zeile und Spalten des Tests in ALines eintragen; ohne Fundstelle Zeile -1. AAtAssert: an der
/// fehlgeschlagenen Anweisung, wenn sie sich bestimmen lässt (#1771).</summary>
procedure PlaceFailure(var AFailure: TAtlasTestFailure; const AFound: TDUnitXUnit; const ALines: TArray<string>;
  AAtAssert: Boolean);
var
  mText: string;
  mIndex: Integer;
begin
  if AAtAssert then
  begin
    AFailure.Line := TAtlasAssertLine.Find(AFailure.Test, AFound, ALines, AFailure.FileName);
    if AFailure.Line >= 0 then
    begin
      AFailure.AtAssert := True;
      TAtlasAssertLine.Statement(ALines[AFailure.Line], AFailure.StartCharacter, AFailure.EndCharacter);
      Exit;
    end;
  end;
  AFailure.Line := AFound.LineOf(AFailure.Test.Fixture, AFailure.Test.Method);
  if (AFailure.Line < 0) or (AFailure.Line > High(ALines)) then
  begin
    AFailure.Line := -1;
    Exit;
  end;
  mText := ALines[AFailure.Line];
  mIndex := 0;
  while (mIndex < Length(mText)) and ((mText[mIndex + 1] = ' ') or (mText[mIndex + 1] = #9)) do
  begin
    Inc(mIndex);
  end;
  AFailure.StartCharacter := mIndex;
  AFailure.EndCharacter := Length(TrimRight(mText));
end;

/// <summary>Unit einmal je Datei lesen und durchsuchen; das Ergebnis bleibt in AUnits und ATexts.</summary>
procedure ScanOnce(const AFileName: string; const AReadLines: TAtlasTestReadLines;
  AUnits: TDictionary<string, TDUnitXUnit>; ATexts: TDictionary<string, TArray<string>>;
  out AFound: TDUnitXUnit; out ALines: TArray<string>);
var
  mKey: string;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  if not AUnits.TryGetValue(mKey, AFound) then
  begin
    if not Assigned(AReadLines) or not AReadLines(AFileName, ALines) then
    begin
      ALines := nil;
    end;
    AFound := TDUnitXSource.Scan(ALines);
    AUnits.Add(mKey, AFound);
    ATexts.Add(mKey, ALines);
  end;
  ALines := ATexts[mKey];
end;

class function TAtlasTestRun.Placed(const ACases: TArray<TTestCaseResult>; const AUnitFile: TAtlasTestUnitFile;
  const AReadLines: TAtlasTestReadLines; AAtAssert: Boolean): TArray<TAtlasTestFailure>;
var
  mUnits: TDictionary<string, TDUnitXUnit>;
  mTexts: TDictionary<string, TArray<string>>;
  mItem: TTestCaseResult;
  mFailure: TAtlasTestFailure;
  mFound: TDUnitXUnit;
  mLines: TArray<string>;
begin
  Result := nil;
  mUnits := TDictionary<string, TDUnitXUnit>.Create;
  mTexts := TDictionary<string, TArray<string>>.Create;
  try
    for mItem in ACases do
    begin
      mFailure := Default(TAtlasTestFailure);
      mFailure.Test := mItem;
      mFailure.Line := -1;
      if (mItem.UnitName <> '') and Assigned(AUnitFile) then
      begin
        mFailure.FileName := AUnitFile(mItem.UnitName);
      end;
      if mFailure.FileName <> '' then
      begin
        ScanOnce(mFailure.FileName, AReadLines, mUnits, mTexts, mFound, mLines);
        if Length(mLines) = 0 then
        begin
          // Datei nicht lesbar: keine Fundstelle.
          mFailure.FileName := '';
        end
        else
        begin
          PlaceFailure(mFailure, mFound, mLines, AAtAssert);
        end;
      end;
      Result := Result + [mFailure];
    end;
  finally
    mTexts.Free;
    mUnits.Free;
  end;
end;

class function TAtlasTestRun.Failures(const ARun: TTestRunResult; const AUnitFile: TAtlasTestUnitFile;
  const AReadLines: TAtlasTestReadLines): TArray<TAtlasTestFailure>;
begin
  Result := Failures(ARun, AUnitFile, AReadLines, False);
end;

class function TAtlasTestRun.Failures(const ARun: TTestRunResult; const AUnitFile: TAtlasTestUnitFile;
  const AReadLines: TAtlasTestReadLines; AAtAssert: Boolean): TArray<TAtlasTestFailure>;
begin
  Result := Placed(ARun.Failures, AUnitFile, AReadLines, AAtAssert);
end;

class function TAtlasTestRun.Locate(const ACases: TArray<TTestCaseResult>; const AUnitFile: TAtlasTestUnitFile;
  const AReadLines: TAtlasTestReadLines): TArray<TAtlasTestFailure>;
begin
  Result := Placed(ACases, AUnitFile, AReadLines, False);
end;

class function TAtlasTestRun.ShortName(const ACase: TTestCaseResult): string;
begin
  Result := ACase.Method;
  if ACase.Fixture <> '' then
  begin
    Result := ACase.Fixture + '.' + Result;
  end;
  if ACase.CaseName <> '' then
  begin
    Result := Result + '.' + ACase.CaseName;
  end;
  if Result = '' then
  begin
    Result := ACase.FullName;
  end;
end;

class function TAtlasTestRun.ProblemText(const ACase: TTestCaseResult; const AFormat, AValuesFormat: string): string;
var
  mMessage: string;
  mIndex: Integer;
begin
  if ACase.HasValues then
  begin
    Exit(Format(AValuesFormat, [ShortName(ACase), ACase.Expected, ACase.Actual]));
  end;
  // Nur die erste Zeile: Die Liste der Probleme zeigt eine Zeile je Eintrag.
  mMessage := Trim(ACase.Message);
  mIndex := Pos(#10, mMessage);
  if mIndex > 0 then
  begin
    mMessage := TrimRight(Copy(mMessage, 1, mIndex - 1));
  end;
  Result := Format(AFormat, [ShortName(ACase), mMessage]);
end;

class function TAtlasTestRun.Problems(const AFailures: TArray<TAtlasTestFailure>; const AFormat,
  AValuesFormat: string): TArray<TPair<string, TAtlasProblem>>;
begin
  Result := Problems(AFailures, AFormat, AValuesFormat, '');
end;

/// <summary>Problem an der Fundstelle von ATest (Quelle DUnitX, ohne Code: kein Regeltreffer für
/// Projekt-Zusammenfassung und Baseline).</summary>
function ProblemAt(const ATest: TAtlasTestFailure; ASeverity: TAtlasProblemSeverity;
  const AMessage: string): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.StartLine := ATest.Line;
  Result.EndLine := ATest.Line;
  Result.StartCharacter := ATest.StartCharacter;
  Result.EndCharacter := ATest.EndCharacter;
  Result.Severity := ASeverity;
  Result.Code := '';
  Result.Source := TAtlasProblemStore.cTestSource;
  Result.Message := AMessage;
end;

class function TAtlasTestRun.Problems(const AFailures: TArray<TAtlasTestFailure>; const AFormat, AValuesFormat,
  AInlineFormat: string): TArray<TPair<string, TAtlasProblem>>;
var
  mFailure: TAtlasTestFailure;
  mProblem: TAtlasProblem;
begin
  Result := nil;
  for mFailure in AFailures do
  begin
    if (mFailure.FileName = '') or (mFailure.Line < 0) then
    begin
      Continue;
    end;
    mProblem := ProblemAt(mFailure, TAtlasProblemSeverity.Error, ProblemText(mFailure.Test, AFormat,
      AValuesFormat));
    // Kurzer Text hinter der Assert-Zeile (#1771); der Fehlertext am Zeilenende zeigt ihn statt der Meldung.
    if mFailure.AtAssert and mFailure.Test.HasValues and (AInlineFormat <> '') then
    begin
      mProblem.Details := Format(AInlineFormat, [mFailure.Test.Expected, mFailure.Test.Actual]);
    end;
    Result := Result + [TPair<string, TAtlasProblem>.Create(mFailure.FileName, mProblem)];
  end;
end;

class function TAtlasTestRun.LeakProblems(const ALeaks: TArray<TAtlasTestFailure>;
  const AFormat: string): TArray<TPair<string, TAtlasProblem>>;
var
  mLeak: TAtlasTestFailure;
begin
  Result := nil;
  for mLeak in ALeaks do
  begin
    if (mLeak.FileName = '') or (mLeak.Line < 0) then
    begin
      Continue;
    end;
    Result := Result + [TPair<string, TAtlasProblem>.Create(mLeak.FileName, ProblemAt(mLeak,
      TAtlasProblemSeverity.Warning, Format(AFormat, [ShortName(mLeak.Test), mLeak.Test.LeakBytes])))];
  end;
end;

class function TAtlasTestRun.SummaryOf(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult;
  const AFailures: TArray<TAtlasTestFailure>; AAtUtc: TDateTime): TAtlasProjectTests;
begin
  Result := SummaryOf(ATarget, ARun, AFailures, nil, AAtUtc);
end;

/// <summary>Eintrag der langsamsten Tests aus einem Test mit Fundstelle (Zeile ab 1).</summary>
function SlowTestOf(const ATest: TAtlasTestFailure): TAtlasProjectSlowTest;
begin
  Result := Default(TAtlasProjectSlowTest);
  Result.Test := ATest.Test.FullName;
  Result.FileName := ATest.FileName;
  if ATest.Line >= 0 then
  begin
    Result.Line := ATest.Line + 1;
  end;
  Result.DurationMs := Integer(Min(ATest.Test.DurationMs, Int64(MaxInt)));
end;

class function TAtlasTestRun.SummaryOf(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult;
  const AFailures, ASlowest: TArray<TAtlasTestFailure>; AAtUtc: TDateTime): TAtlasProjectTests;
var
  mFailure: TAtlasTestFailure;
  mItem: TAtlasProjectTestFailure;
  mIndex: Integer;
begin
  Result := TAtlasProjectTests.Empty;
  Result.Known := True;
  Result.At := AAtUtc;
  Result.Project := ATarget.Project;
  Result.Configuration := ATarget.Configuration;
  Result.Platform := ATarget.Platform;
  Result.Passed := ARun.Count(TTestOutcome.Passed);
  Result.Failed := ARun.Count(TTestOutcome.Failed);
  Result.Errors := ARun.Count(TTestOutcome.Error);
  Result.Skipped := ARun.Count(TTestOutcome.Skipped);
  Result.DurationMs := Integer(ARun.DurationMs);
  for mFailure in AFailures do
  begin
    if Length(Result.Failures) >= TAtlasProjectTests.cMaxFailures then
    begin
      Break;
    end;
    mItem := Default(TAtlasProjectTestFailure);
    mItem.Test := mFailure.Test.FullName;
    mItem.Message := mFailure.Test.Message;
    mItem.FileName := mFailure.FileName;
    if mFailure.Line >= 0 then
    begin
      mItem.Line := mFailure.Line + 1;
    end;
    Result.Failures := Result.Failures + [mItem];
  end;
  for mIndex := 0 to Min(High(ASlowest), TAtlasProjectTests.cMaxSlowest - 1) do
  begin
    Result.Slowest := Result.Slowest + [SlowTestOf(ASlowest[mIndex])];
  end;
end;

/// <summary>Gehört das Ergebnis AItem zu Unit, Fixture, Methode ('' = alle) und Fall ('' = alle)?</summary>
function Matches(const AItem: TTestCaseResult; const AUnitName, AFixture, AMethod, ACaseName: string): Boolean;
begin
  Result := SameText(AItem.Fixture, AFixture) and ((AUnitName = '') or (AItem.UnitName = '') or
    SameText(AItem.UnitName, AUnitName)) and ((AMethod = '') or SameText(AItem.Method, AMethod)) and
    ((ACaseName = '') or SameText(AItem.CaseName, ACaseName));
end;

class function TAtlasTestRun.StatusOf(const ACases: TArray<TTestCaseResult>; const AUnitName, AFixture,
  AMethod: string): TAtlasTestStatus;
begin
  Result := StatusOf(ACases, AUnitName, AFixture, AMethod, '');
end;

class function TAtlasTestRun.StatusOf(const ACases: TArray<TTestCaseResult>; const AUnitName, AFixture, AMethod,
  ACaseName: string): TAtlasTestStatus;
var
  mItem: TTestCaseResult;
begin
  Result := TAtlasTestStatus.Unknown;
  for mItem in ACases do
  begin
    if not Matches(mItem, AUnitName, AFixture, AMethod, ACaseName) then
    begin
      Continue;
    end;
    if mItem.IsFailure then
    begin
      Exit(TAtlasTestStatus.Failed);
    end;
    if mItem.Outcome = TTestOutcome.Passed then
    begin
      Result := TAtlasTestStatus.Passed;
    end;
  end;
end;

class function TAtlasTestRun.TallyOf(const ACases: TArray<TTestCaseResult>; const AUnitName, AFixture: string;
  const AKeys: TArray<TAtlasTestKey>): TAtlasTestTally;
begin
  Result := TallyOf(ACases, AUnitName, AFixture, AKeys, nil);
end;

/// <summary>Schlüssel des Tests ATest anhängen: alle Fälle (ACaseIndex -1), ein Fall oder der Test ohne Fälle.
/// </summary>
procedure AddKeys(var AKeys: TArray<TAtlasTestKey>; const ATest: TDUnitXTest; ACaseIndex: Integer);
var
  mCase, mCount: Integer;
begin
  if ATest.Ignored then
  begin
    Exit;
  end;
  mCount := Length(AKeys);
  if Length(ATest.Cases) = 0 then
  begin
    SetLength(AKeys, mCount + 1);
    AKeys[mCount].Method := ATest.Method;
    AKeys[mCount].CaseName := '';
  end
  else if (ACaseIndex >= 0) and (ACaseIndex <= High(ATest.Cases)) then
  begin
    SetLength(AKeys, mCount + 1);
    AKeys[mCount].Method := ATest.Method;
    AKeys[mCount].CaseName := ATest.Cases[ACaseIndex];
  end
  else
  begin
    SetLength(AKeys, mCount + Length(ATest.Cases));
    for mCase := 0 to High(ATest.Cases) do
    begin
      AKeys[mCount + mCase].Method := ATest.Method;
      AKeys[mCount + mCase].CaseName := ATest.Cases[mCase];
    end;
  end;
end;

class function TAtlasTestRun.Expected(const AUnit: TDUnitXUnit; AFixtureIndex, ATestIndex,
  ACaseIndex: Integer): TArray<TAtlasTestKey>;
var
  mTests: TArray<TDUnitXTest>;
  mTest: Integer;
begin
  Result := nil;
  if (AFixtureIndex < 0) or (AFixtureIndex > High(AUnit.Fixtures)) then
  begin
    Exit;
  end;
  mTests := AUnit.Fixtures[AFixtureIndex].Tests;
  if ATestIndex < 0 then
  begin
    for mTest := 0 to High(mTests) do
    begin
      AddKeys(Result, mTests[mTest], -1);
    end;
  end
  else if ATestIndex <= High(mTests) then
  begin
    AddKeys(Result, mTests[ATestIndex], ACaseIndex);
  end;
end;

/// <summary>Gibt es ein Ergebnis (auch übersprungen) zum Test AKey?</summary>
function HasResult(const ACases: TArray<TTestCaseResult>; const AUnitName, AFixture: string;
  const AKey: TAtlasTestKey): Boolean;
var
  mItem: TTestCaseResult;
begin
  Result := False;
  for mItem in ACases do
  begin
    if Matches(mItem, AUnitName, AFixture, AKey.Method, AKey.CaseName) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Nicht freigegebene Bytes der bestandenen Ergebnisse zum Test AKey (alle Fälle ohne CaseName, #1774).
/// </summary>
function LeakOf(const ACases: TArray<TTestCaseResult>; const AUnitName, AFixture: string;
  const AKey: TAtlasTestKey): Int64;
var
  mItem: TTestCaseResult;
begin
  Result := 0;
  for mItem in ACases do
  begin
    if (mItem.Outcome = TTestOutcome.Passed) and
      Matches(mItem, AUnitName, AFixture, AKey.Method, AKey.CaseName) then
    begin
      Inc(Result, mItem.LeakBytes);
    end;
  end;
end;

/// <summary>Dauer des Tests AKey: Summe aller passenden Ergebnisse (alle Fälle ohne CaseName, #1772).</summary>
function DurationOf(const ACases: TArray<TTestCaseResult>; const AUnitName, AFixture: string;
  const AKey: TAtlasTestKey): Int64;
var
  mItem: TTestCaseResult;
begin
  Result := 0;
  for mItem in ACases do
  begin
    if Matches(mItem, AUnitName, AFixture, AKey.Method, AKey.CaseName) then
    begin
      Inc(Result, mItem.DurationMs);
    end;
  end;
end;

class function TAtlasTestRun.TallyOf(const ACases: TArray<TTestCaseResult>; const AUnitName, AFixture: string;
  const AKeys: TArray<TAtlasTestKey>; const AStale: TAtlasTestStaleFunc): TAtlasTestTally;
var
  mKey: TAtlasTestKey;
  mStatus: TAtlasTestStatus;
  mStale: Boolean;
  mDuration, mLeak: Int64;
begin
  Result := Default(TAtlasTestTally);
  Result.Total := Length(AKeys);
  for mKey in AKeys do
  begin
    if not HasResult(ACases, AUnitName, AFixture, mKey) then
    begin
      Continue;
    end;
    Inc(Result.Ran);
    mDuration := DurationOf(ACases, AUnitName, AFixture, mKey);
    Inc(Result.DurationMs, mDuration);
    Result.SlowestMs := Max(Result.SlowestMs, mDuration);
    mStatus := StatusOf(ACases, AUnitName, AFixture, mKey.Method, mKey.CaseName);
    mStale := Assigned(AStale) and AStale(mKey.Method);
    if mStale then
    begin
      Inc(Result.Stale);
    end;
    if mStatus = TAtlasTestStatus.Failed then
    begin
      Inc(Result.Failed);
    end
    else if mStatus = TAtlasTestStatus.Passed then
    begin
      Inc(Result.Passed);
      if mStale then
      begin
        Inc(Result.StalePassed);
      end;
      mLeak := LeakOf(ACases, AUnitName, AFixture, mKey);
      if mLeak > 0 then
      begin
        Inc(Result.Leaked);
        Inc(Result.LeakBytes, mLeak);
      end;
    end;
  end;
end;

class function TAtlasTestRun.StaleOf(const AKeys: TArray<string>; const AUnitName,
  AFixture: string): TAtlasTestStaleFunc;
var
  mKeys: TArray<string>;
  mUnitName, mFixture: string;
begin
  Result := nil;
  if Length(AKeys) = 0 then
  begin
    Exit;
  end;
  mKeys := AKeys;
  mUnitName := AUnitName;
  mFixture := AFixture;
  Result :=
    function(const AMethod: string): Boolean
    begin
      Result := TAtlasTestStamps.Listed(mKeys, TAtlasTestStamps.KeyOf(mUnitName, mFixture, AMethod));
    end;
end;

class function TAtlasTestRun.Merged(const ACases, AFresh: TArray<TTestCaseResult>): TArray<TTestCaseResult>;
begin
  Result := TAtlasTestCaseMatch.Merged(ACases, AFresh, nil);
end;

class function TAtlasTestRun.MergedKnown(const ACases, AFresh,
  AKnown: TArray<TTestCaseResult>): TArray<TTestCaseResult>;
begin
  Result := TAtlasTestCaseMatch.Among(Merged(ACases, AFresh), AKnown);
end;

class function TAtlasTestRun.ResultsOf(const ACases: TArray<TTestCaseResult>; const AUnitName, AFixture, AMethod,
  ACaseName: string): TArray<TTestCaseResult>;
var
  mItem: TTestCaseResult;
begin
  Result := nil;
  for mItem in ACases do
  begin
    if Matches(mItem, AUnitName, AFixture, AMethod, ACaseName) then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

class function TAtlasTestRun.FinishOf(AOutcome: TAtlasVcsOutcome; AValid: Boolean): TAtlasTestFinish;
begin
  if AOutcome = TAtlasVcsOutcome.Cancelled then
  begin
    Result := TAtlasTestFinish.Cancelled;
  end
  else if AOutcome = TAtlasVcsOutcome.TimedOut then
  begin
    Result := TAtlasTestFinish.TimedOut;
  end
  else if (AOutcome <> TAtlasVcsOutcome.Ok) or not AValid then
  begin
    Result := TAtlasTestFinish.NoReport;
  end
  else
  begin
    Result := TAtlasTestFinish.Report;
  end;
end;

class function TAtlasTestRun.WentWrong(AFinish: TAtlasTestFinish; const ARun: TTestRunResult): Boolean;
begin
  case AFinish of
    TAtlasTestFinish.TimedOut, TAtlasTestFinish.Hung, TAtlasTestFinish.NoReport:
      Result := True;
    TAtlasTestFinish.Report:
      Result := Length(ARun.Failures) > 0;
  else
    Result := False;
  end;
end;

class function TAtlasTestRun.LastLines(const ALines: TArray<string>; ACount: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := Max(0, Length(ALines) - ACount) to High(ALines) do
  begin
    Result := Result + [ALines[mIndex]];
  end;
end;

class function TAtlasTestRun.IsUnitFile(const AFileName, AUnitName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.pas') and
    SameText(ChangeFileExt(ExtractFileName(AFileName), ''), AUnitName);
end;

end.
