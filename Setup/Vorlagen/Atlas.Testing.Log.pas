/// <summary>Protokoll je Test für das Fenster „Atlas-Tests“ (#2168): TAtlasTestLogger schreibt Log-Meldungen,
/// Ablauf und Ergebnis jedes Tests in eine Seitendatei neben dem XML-Bericht von DUnitX, aber nur, wenn Atlas sie
/// vor dem Lauf angelegt hat. Vorlage zum Kopieren ins Testprojekt, frei verwendbar unter der MIT-Lizenz.</summary>
unit Atlas.Testing.Log;

// Protokoll je Test für Atlas (#2168). Der XML-Bericht von DUnitX enthält keine
// Log-Zeilen; dieser Logger schreibt sie in eine Seitendatei neben dem Bericht,
// damit das Fenster „Atlas-Tests“ unter „Protokoll“ genau die Zeilen eines Tests
// zeigt. Diese Unit ins Testprojekt kopieren (oder ihren Ordner in den Suchpfad
// aufnehmen); frei verwendbar unter der MIT-Lizenz.
//
//   uses Atlas.Testing.Log;
//   …
//   runner := TDUnitX.CreateRunner;
//   runner.AddLogger(TAtlasTestLogger.Create);
//
// - Aktiv nur in Läufen aus Atlas: Atlas legt vor dem Start die leere Datei
//   <Bericht>.atlas-log an (Einstellung tests.log). Ohne sie tut der Logger
//   nichts, auch nicht beim Lauf von Hand oder im Build-Server.
// - Je Zeile „Millisekunden<Tab>Art<Tab>Text“: A (Kopf), F+/F- (Fixture),
//   S+/S- (SetupFixture), G+/G- (TearDownFixture), T+/T- (Test), U+/U- (Setup
//   des Tests) und D+/D- (TearDown des Tests), jeweils mit dem Namen des Tests,
//   I/W/E (Log-Meldung mit Stufe). Mehrzeilige Meldungen stehen als mehrere Zeilen.
// - Ab Format 3 schreibt er Setup und TearDown getrennt (U, D, G; vorher teilten sich
//   SetupFixture und TearDownFixture die Marke S): Atlas zeigt daraus je Fixture und
//   je Test, wo die Zeit bleibt (#2619). Ältere Fassungen dieser Unit genügen weiter,
//   nur ohne die Aufteilung; Atlas weist dann darauf hin.
// - Ab Format 2 schreibt er vor dem Ende jedes Tests sein Ergebnis (R: P bestanden,
//   F fehlgeschlagen, E Fehler, I ignoriert, L Leck) mit Meldung (RM) und
//   Stacktrace (RS). Damit behält Atlas die Ergebnisse der beendeten Tests, wenn es
//   die Test-EXE abbrechen muss, weil ein Test die Zeitgrenze überschreitet
//   (tests.testTimeoutSec, #2397). Ältere Fassungen dieser Unit (Format 1) genügen
//   weiter, nur ohne Teilbericht.
// - Auf die Konsole schreibt er Marken um jeden Test („##atlas-test+ Name“,
//   „##atlas-test-“) und „##atlas-log“ je Meldung; so ordnet Atlas Ausgaben mit
//   System.WriteLn (etwa aus der getesteten Klasse) dem richtigen Test zu.
// Nur RTL und DUnitX, ohne Atlas-Packages; übersetzt mit Delphi 12 und neuer.

interface

uses
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  DUnitX.TestFramework;

type
  TAtlasTestLogger = class(TInterfacedObject, ITestLogger)
  public const
    cSideExtension = '.atlas-log';
    cFormat = '3';
    cKindSetupFixtureBegin = 'S+';
    cKindSetupFixtureEnd = 'S-';
    cKindTearDownFixtureBegin = 'G+';
    cKindTearDownFixtureEnd = 'G-';
    cKindTestSetupBegin = 'U+';
    cKindTestSetupEnd = 'U-';
    cKindTestTearDownBegin = 'D+';
    cKindTestTearDownEnd = 'D-';
    cResultPassed = 'P';
    cResultFailed = 'F';
    cResultError = 'E';
    cResultIgnored = 'I';
    cResultLeak = 'L';
    cConsoleBegin = '##atlas-test+ ';
    cConsoleEnd = '##atlas-test-';
    cConsoleLog = '##atlas-log';
  private
    FWriter: TStreamWriter;
    FWatch: TStopwatch;
    /// <summary>Ergebnis des laufenden Tests (cResult…), seine Meldung und sein Stacktrace; '' ohne.</summary>
    FCode, FMessage, FStack: string;
    /// <summary>Schreibt einen Eintrag der Art AKind mit den Millisekunden seit Laufbeginn in die Seitendatei
    /// (mehrzeiliges AText als mehrere Zeilen, siehe Lines); ohne Seitendatei nichts.</summary>
    procedure Put(const AKind, AText: string);
    /// <summary>Hängt ALines unverändert an die Seitendatei an, gesperrt mit TMonitor auf Self, weil Meldungen aus
    /// Threads des Tests kommen können; ohne Seitendatei nichts.</summary>
    procedure PutLines(const ALines: TArray<string>);
    /// <summary>Merkt Ergebnis ACode (cResult…, '' = keins), Meldung und Stacktrace des laufenden Tests für
    /// OnEndTest; schreibt nichts.</summary>
    procedure Outcome(const ACode, AMessage, AStack: string);
    /// <summary>Schreibt die Marke AText mit System.Writeln auf die Konsole und leert die Ausgabe, damit Atlas
    /// Konsolenausgaben dem Test zuordnet; ohne Seitendatei (Lauf nicht aus Atlas) nichts.</summary>
    procedure Mark(const AText: string);
  protected
    /// <summary>Beginn des Laufs: öffnet die Seitendatei zum XML-Bericht (TDUnitX.Options.XMLOutputFile) zum
    /// Anhängen, startet die Uhr und schreibt den Kopf A mit cFormat. Ohne Bericht oder ohne die von Atlas angelegte
    /// Datei bleibt der Logger für den ganzen Lauf stumm.</summary>
    procedure OnTestingStarts(const threadId: TThreadID; testCount, testActiveCount: Cardinal);
    /// <summary>Schreibt F+ mit dem vollen Namen der Fixture.</summary>
    procedure OnStartTestFixture(const threadId: TThreadID; const fixture: ITestFixtureInfo);
    /// <summary>Schreibt S+ (Beginn von SetupFixture), ohne Text.</summary>
    procedure OnSetupFixture(const threadId: TThreadID; const fixture: ITestFixtureInfo);
    /// <summary>Schreibt S- (Ende von SetupFixture), ohne Text.</summary>
    procedure OnEndSetupFixture(const threadId: TThreadID; const fixture: ITestFixtureInfo);
    /// <summary>Beginn eines Tests: setzt das gemerkte Ergebnis zurück, schreibt T+ mit dem vollen Namen des Tests
    /// und die Konsolenmarke cConsoleBegin mit demselben Namen.</summary>
    procedure OnBeginTest(const threadId: TThreadID; const Test: ITestInfo);
    /// <summary>Schreibt U+ (Beginn von Setup des Tests) mit dem vollen Namen des Tests.</summary>
    procedure OnSetupTest(const threadId: TThreadID; const Test: ITestInfo);
    /// <summary>Schreibt U- (Ende von Setup des Tests) mit dem vollen Namen des Tests.</summary>
    procedure OnEndSetupTest(const threadId: TThreadID; const Test: ITestInfo);
    /// <summary>Tut nichts; den Beginn des Tests hält schon OnBeginTest fest.</summary>
    procedure OnExecuteTest(const threadId: TThreadID; const Test: ITestInfo);
    /// <summary>Merkt das Ergebnis P (bestanden) für OnEndTest, ohne Meldung.</summary>
    procedure OnTestSuccess(const threadId: TThreadID; const Test: ITestResult);
    /// <summary>Merkt das Ergebnis E (Fehler) mit Meldung und Stacktrace aus Error für OnEndTest.</summary>
    procedure OnTestError(const threadId: TThreadID; const Error: ITestError);
    /// <summary>Merkt das Ergebnis F (fehlgeschlagen) mit Meldung und Stacktrace aus Failure für OnEndTest.</summary>
    procedure OnTestFailure(const threadId: TThreadID; const Failure: ITestError);
    /// <summary>Merkt das Ergebnis I (ignoriert) mit dem Grund aus AIgnored.Message, ohne Stacktrace.</summary>
    procedure OnTestIgnored(const threadId: TThreadID; const AIgnored: ITestResult);
    /// <summary>Merkt das Ergebnis L (Leck) mit der Meldung aus Test, ohne Stacktrace.</summary>
    procedure OnTestMemoryLeak(const threadId: TThreadID; const Test: ITestResult);
    /// <summary>Schreibt die Meldung msg mit ihrer Stufe (I, W, E; mehrzeilig als mehrere Zeilen) und danach die
    /// Konsolenmarke cConsoleLog. Kann aus Threads des Tests kommen.</summary>
    procedure OnLog(const logType: TLogLevel; const msg: string);
    /// <summary>Schreibt D+ (Beginn von TearDown des Tests) mit dem vollen Namen des Tests.</summary>
    procedure OnTeardownTest(const threadId: TThreadID; const Test: ITestInfo);
    /// <summary>Schreibt D- (Ende von TearDown des Tests) mit dem vollen Namen des Tests.</summary>
    procedure OnEndTeardownTest(const threadId: TThreadID; const Test: ITestInfo);
    /// <summary>Ende eines Tests: schreibt das gemerkte Ergebnis (R, RM, RS; ohne Ergebnis nichts), setzt es
    /// zurück, schreibt T- und die Konsolenmarke cConsoleEnd.</summary>
    procedure OnEndTest(const threadId: TThreadID; const Test: ITestResult);
    /// <summary>Schreibt G+ (Beginn von TearDownFixture), ohne Text.</summary>
    procedure OnTearDownFixture(const threadId: TThreadID; const fixture: ITestFixtureInfo);
    /// <summary>Schreibt G- (Ende von TearDownFixture), ohne Text.</summary>
    procedure OnEndTearDownFixture(const threadId: TThreadID; const fixture: ITestFixtureInfo);
    /// <summary>Schreibt F- (Ende der Fixture), ohne Text.</summary>
    procedure OnEndTestFixture(const threadId: TThreadID; const results: IFixtureResult);
    /// <summary>Ende des Laufs: schließt die Seitendatei und gibt den Schreiber frei; danach schreibt der Logger
    /// nichts mehr.</summary>
    procedure OnTestingEnds(const RunResults: IRunResults);
  public
    destructor Destroy; override;
    /// <summary>Seitendatei zum XML-Bericht AReportFile.</summary>
    class function SideFileOf(const AReportFile: string): string; static;
    /// <summary>Zeilen der Seitendatei zu einem Eintrag: je Zeile von AText eine, Tabulatoren als Leerzeichen.
    /// </summary>
    class function Lines(AMs: Int64; const AKind, AText: string): TArray<string>; static;
    /// <summary>Art einer Log-Meldung: I, W oder E.</summary>
    class function KindOf(ALevel: TLogLevel): string; static;
    /// <summary>Zeilen des Ergebnisses ACode (cResult…) mit Meldung und Stacktrace (je Zeile eine Marke RM bzw. RS);
    /// ohne Ergebnis keine.</summary>
    class function ResultLines(AMs: Int64; const ACode, AMessage, AStack: string): TArray<string>; static;
  end;

implementation

const
  cKinds: array[TLogLevel] of string = ('I', 'W', 'E');

{ TAtlasTestLogger }

destructor TAtlasTestLogger.Destroy;
begin
  FreeAndNil(FWriter);
  inherited;
end;

procedure TAtlasTestLogger.PutLines(const ALines: TArray<string>);
var
  mLine: string;
begin
  if FWriter = nil then
  begin
    Exit;
  end;
  // Meldungen können aus Threads des Tests kommen.
  System.TMonitor.Enter(Self);
  try
    for mLine in ALines do
    begin
      FWriter.WriteLine(mLine);
    end;
  finally
    System.TMonitor.Exit(Self);
  end;
end;

procedure TAtlasTestLogger.Put(const AKind, AText: string);
begin
  if FWriter = nil then
  begin
    Exit;
  end;
  PutLines(Lines(FWatch.ElapsedMilliseconds, AKind, AText));
end;

procedure TAtlasTestLogger.Outcome(const ACode, AMessage, AStack: string);
begin
  FCode := ACode;
  FMessage := AMessage;
  FStack := AStack;
end;

procedure TAtlasTestLogger.Mark(const AText: string);
begin
  if FWriter = nil then
  begin
    Exit;
  end;
  // System.WriteLn: In Klassen leitet DUnitX WriteLn auf die Logger um.
  System.Writeln(System.Output, AText); // lsp-ignore: forbidden-symbol
  System.Flush(System.Output);
end;

procedure TAtlasTestLogger.OnTestingStarts(const threadId: TThreadID; testCount, testActiveCount: Cardinal);
var
  mFile: string;
  mStream: TFileStream;
begin
  FreeAndNil(FWriter);
  mFile := '';
  if TDUnitX.Options.XMLOutputFile <> '' then
  begin
    mFile := SideFileOf(ExpandFileName(TDUnitX.Options.XMLOutputFile));
  end;
  if (mFile = '') or not FileExists(mFile) then
  begin
    Exit;
  end;
  mStream := TFileStream.Create(mFile, fmOpenReadWrite or fmShareDenyWrite);
  mStream.Seek(0, soEnd);
  FWriter := TStreamWriter.Create(mStream, TEncoding.UTF8);
  FWriter.OwnStream;
  FWriter.AutoFlush := True;
  FWatch := TStopwatch.StartNew;
  Put('A', cFormat);
end;

procedure TAtlasTestLogger.OnStartTestFixture(const threadId: TThreadID; const fixture: ITestFixtureInfo);
begin
  Put('F+', fixture.FullName);
end;

procedure TAtlasTestLogger.OnSetupFixture(const threadId: TThreadID; const fixture: ITestFixtureInfo);
begin
  Put(cKindSetupFixtureBegin, '');
end;

procedure TAtlasTestLogger.OnEndSetupFixture(const threadId: TThreadID; const fixture: ITestFixtureInfo);
begin
  Put(cKindSetupFixtureEnd, '');
end;

procedure TAtlasTestLogger.OnBeginTest(const threadId: TThreadID; const Test: ITestInfo);
begin
  Outcome('', '', '');
  Put('T+', Test.FullName);
  Mark(cConsoleBegin + Test.FullName);
end;

procedure TAtlasTestLogger.OnSetupTest(const threadId: TThreadID; const Test: ITestInfo);
begin
  Put(cKindTestSetupBegin, Test.FullName);
end;

procedure TAtlasTestLogger.OnEndSetupTest(const threadId: TThreadID; const Test: ITestInfo);
begin
  Put(cKindTestSetupEnd, Test.FullName);
end;

procedure TAtlasTestLogger.OnExecuteTest(const threadId: TThreadID; const Test: ITestInfo);
begin
end;

procedure TAtlasTestLogger.OnTestSuccess(const threadId: TThreadID; const Test: ITestResult);
begin
  Outcome(cResultPassed, '', '');
end;

procedure TAtlasTestLogger.OnTestError(const threadId: TThreadID; const Error: ITestError);
begin
  Outcome(cResultError, Error.Message, Error.StackTrace);
end;

procedure TAtlasTestLogger.OnTestFailure(const threadId: TThreadID; const Failure: ITestError);
begin
  Outcome(cResultFailed, Failure.Message, Failure.StackTrace);
end;

procedure TAtlasTestLogger.OnTestIgnored(const threadId: TThreadID; const AIgnored: ITestResult);
begin
  Outcome(cResultIgnored, AIgnored.Message, '');
end;

procedure TAtlasTestLogger.OnTestMemoryLeak(const threadId: TThreadID; const Test: ITestResult);
begin
  Outcome(cResultLeak, Test.Message, '');
end;

procedure TAtlasTestLogger.OnLog(const logType: TLogLevel; const msg: string);
begin
  Put(KindOf(logType), msg);
  Mark(cConsoleLog);
end;

procedure TAtlasTestLogger.OnTeardownTest(const threadId: TThreadID; const Test: ITestInfo);
begin
  Put(cKindTestTearDownBegin, Test.FullName);
end;

procedure TAtlasTestLogger.OnEndTeardownTest(const threadId: TThreadID; const Test: ITestInfo);
begin
  Put(cKindTestTearDownEnd, Test.FullName);
end;

procedure TAtlasTestLogger.OnEndTest(const threadId: TThreadID; const Test: ITestResult);
begin
  if FWriter <> nil then
  begin
    PutLines(ResultLines(FWatch.ElapsedMilliseconds, FCode, FMessage, FStack));
  end;
  Outcome('', '', '');
  Put('T-', '');
  Mark(cConsoleEnd);
end;

procedure TAtlasTestLogger.OnTearDownFixture(const threadId: TThreadID; const fixture: ITestFixtureInfo);
begin
  Put(cKindTearDownFixtureBegin, '');
end;

procedure TAtlasTestLogger.OnEndTearDownFixture(const threadId: TThreadID; const fixture: ITestFixtureInfo);
begin
  Put(cKindTearDownFixtureEnd, '');
end;

procedure TAtlasTestLogger.OnEndTestFixture(const threadId: TThreadID; const results: IFixtureResult);
begin
  Put('F-', '');
end;

procedure TAtlasTestLogger.OnTestingEnds(const RunResults: IRunResults);
begin
  FreeAndNil(FWriter);
end;

class function TAtlasTestLogger.SideFileOf(const AReportFile: string): string;
begin
  Result := ChangeFileExt(AReportFile, cSideExtension);
end;

class function TAtlasTestLogger.Lines(AMs: Int64; const AKind, AText: string): TArray<string>;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  mParts := AText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  if Length(mParts) = 0 then
  begin
    mParts := TArray<string>.Create('');
  end;
  SetLength(Result, Length(mParts));
  for mIndex := 0 to High(mParts) do
  begin
    Result[mIndex] := IntToStr(AMs) + #9 + AKind + #9 + mParts[mIndex].Replace(#9, ' ');
  end;
end;

class function TAtlasTestLogger.KindOf(ALevel: TLogLevel): string;
begin
  Result := cKinds[ALevel];
end;

class function TAtlasTestLogger.ResultLines(AMs: Int64; const ACode, AMessage, AStack: string): TArray<string>;
begin
  Result := nil;
  if ACode = '' then
  begin
    Exit;
  end;
  Result := Lines(AMs, 'R', ACode);
  if AMessage <> '' then
  begin
    Result := Result + Lines(AMs, 'RM', AMessage);
  end;
  if AStack <> '' then
  begin
    Result := Result + Lines(AMs, 'RS', AStack);
  end;
end;

end.
