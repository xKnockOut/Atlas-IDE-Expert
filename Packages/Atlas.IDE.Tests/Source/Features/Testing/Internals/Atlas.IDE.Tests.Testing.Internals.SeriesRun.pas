/// <summary>Tests mehrfach oder in zufälliger Reihenfolge in der IDE ausführen: Befehle, Starts und Ergebnis.</summary>
/// <remarks>
/// Tests mehrfach oder in zufälliger Reihenfolge ausführen (#1782) in der IDE:
/// - Befehle „Test am Cursor N-mal ausführen …“ (Anzahl vorbelegt mit
///   tests.repeat.count), „Tests der Klasse in zufälliger Reihenfolge
///   ausführen“, „Mit dieser Reihenfolge erneut ausführen“ und „Testserie
///   abbrechen“ (Kontextmenü einer Testunit, Palette); dieselben Einträge im
///   Kontextmenü des Fensters „Atlas-Tests“ (Atlas.IDE.Tests.Testing.Internals.ExplorerController).
/// - Ablauf: Testprojekt wie beim Ausführen (ResolveProject, fragt bei
///   mehreren einmal), dann die Starts der Serie (Atlas.IDE.Tests.Testing.Internals.Series)
///   nacheinander als Läufe im Hintergrund (TAtlasIdeTests.RunQuiet): Der
///   erste baut wie mit „Vor den Tests bauen“, die übrigen nehmen die
///   vorhandene EXE. Jeder Lauf meldet sich wie sonst (Probleme, Code Lens,
///   Fenster, Verlauf über OnReported); sein Ende kommt über SendNextEndTo der
///   Ausgabe.
/// - Abbrechen: TAtlasIdeTestStop, den der Prozessläufer der Composition
///   abfragt; der laufende Prozess endet sofort.
/// - Ergebnis: Zeilen in der Meldungsansicht (Gruppe Atlas) mit den Zahlen,
///   bei zufälliger Reihenfolge mit Startwert und Reihenfolge, je Test mit
///   Fehlschlag Anzahl und letzte Meldung; an der Marke der Serie (Haken
///   Series der Lens) bis zum nächsten Lauf.
/// - Benchmark (#2622): Measure startet eine Serie mit Aufwärmlauf (TAtlasTestSeries.Benchmarking) auf demselben
///   Weg; am Ende übergibt der Ablauf die Serie an den Aufrufer (Testing.Internals.BenchmarkRun), der die
///   Dauern auswertet. Die Marke zeigt er selbst; „Testserie abbrechen“ gilt auch hier.
/// - Spuren (#2625): Trace startet eine Serie mit einem Start je Fixture (oder einem für den ganzen Lauf) und ruft vor
///   dem ersten und nach jedem Start den Haken ABetween (Testing.Internals.TracesRun): Er nimmt den Stand der
///   überwachten Orte und setzt die Serie über AProceed fort, auch später im Hauptthread; „Testserie abbrechen“ gilt
///   auch hier. Am Ende bekommt der Aufrufer die Serie wie beim Benchmark.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.SeriesRun;

interface

uses
  System.SysUtils,
  Atlas.Text.DUnitX,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.Series,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Output;

type
  /// <summary>Eine Benchmark-Serie ist vollständig gelaufen (nicht abgebrochen, nicht vorzeitig beendet).</summary>
  TAtlasTestSeriesFinished = reference to procedure(const ASeries: TAtlasTestSeries);

  /// <summary>Haken zwischen den Starts einer Spurensuche (#2625): vor dem ersten (Done = 0) und nach jedem Start,
  /// auch nach dem letzten. AProceed setzt die Serie fort; wer es nicht aufruft, hält sie an.</summary>
  TAtlasTestSeriesBetween = reference to procedure(const ASeries: TAtlasTestSeries; const AProceed: TProc);

  /// <summary>Abbruchwunsch einer Serie; gesetzt im Hauptthread, gelesen vom Prozessläufer im Thread des Laufs.
  /// </summary>
  TAtlasIdeTestStop = class(TInterfacedObject)
  private
    FRequested: Boolean;
  public
    /// <summary>Den Abbruch wünschen, wenn ARunning (etwas läuft); sonst meldet ATests, dass nichts zu beenden ist.
    /// </summary>
    procedure Cancel(ARunning: Boolean; ATests: TAtlasIdeTests);
    /// <summary>Wurde das Abbrechen gewünscht?</summary>
    property Requested: Boolean read FRequested write FRequested;
  end;

  TAtlasIdeTestSeries = class
  private type
    /// <summary>Lebt, solange die Serie lebt; die Wahl des Testprojekts in der Palette prüft es.</summary>
    TAlive = class(TInterfacedObject)
    public
      Alive: Boolean;
    end;
  private
    FAlive: TAlive;
    FAliveRef: IInterface;
    FTests: TAtlasIdeTests;
    FOutput: TAtlasIdeTestsOutput;
    FStop: TAtlasIdeTestStop;
    FStopRef: IInterface;
    FSeries: TAtlasTestSeries;
    FRunning: Boolean;
    /// <summary>Ergebnis der letzten Serie gilt an der Marke, solange sich der Stand der Läufe nicht geändert hat.
    /// </summary>
    FShown: Boolean;
    FShownVersion: Integer;
    /// <summary>Letzte Serie in zufälliger Reihenfolge, für „Mit dieser Reihenfolge erneut“; Kind Shuffled, sobald es
    /// eine gab.</summary>
    FLastShuffle: TAtlasTestSeries;
    /// <summary>Benchmark: bekommt die Serie am Ende; nil für alle anderen.</summary>
    FOnFinished: TAtlasTestSeriesFinished;
    /// <summary>Spuren: bekommt das Wort vor dem ersten und nach jedem Start; nil für alle anderen.</summary>
    FBetween: TAtlasTestSeriesBetween;
    /// <summary>Serie ASeries für AFileName starten; AOnFinished bekommt das Ergebnis, ABetween läuft zwischen den
    /// Starts.</summary>
    procedure Launch(const AFileName: string; const ASeries: TAtlasTestSeries;
      const AOnFinished: TAtlasTestSeriesFinished; const ABetween: TAtlasTestSeriesBetween);
    /// <summary>Beginn der Serie in der Meldungsansicht melden (Spuren melden ihn selbst).</summary>
    procedure Started;
    /// <summary>Nächster Schritt: bei Spuren erst der Haken, sonst gleich Proceed.</summary>
    procedure Advance;
    /// <summary>Nächster Start bzw. Ende der Serie.</summary>
    procedure Proceed;
    /// <summary>Nächsten Start der Serie still ausführen; nur der erste baut.</summary>
    procedure Step;
    /// <summary>Ende AEnd eines Starts zählen und den nächsten starten bzw. die Serie beenden.</summary>
    procedure Ended(const AEnd: TAtlasTestsQuietEnd);
    /// <summary>Serie beenden und das Ergebnis melden.</summary>
    procedure Finish;
    /// <summary>Ergebnis der Serie ausgeben oder an Benchmark bzw. Spuren übergeben.</summary>
    procedure Report;
    /// <summary>Zeilen für Abbruch bzw. vorzeitiges Ende.</summary>
    procedure ReportInterruption;
    /// <summary>Zeilen für das Ergebnis einer Serie (nicht Benchmark).</summary>
    procedure ReportResult;
    /// <summary>Benchmark: Serie an FOnFinished übergeben, wenn sie vollständig lief.</summary>
    procedure HandOver;
    /// <summary>Datei, Test am Cursor und gelesene Unit; False mit Meldung.</summary>
    function AtCursor(out AFileName: string; out ASelection: TAtlasTestSelection; out AUnit: TDUnitXUnit): Boolean;
  public
    /// <summary>ATests, AOutput und AStop gehören dem Aufrufer; ATests und AOutput leben länger.</summary>
    constructor Create(ATests: TAtlasIdeTests; AOutput: TAtlasIdeTestsOutput; AStop: TAtlasIdeTestStop);
    destructor Destroy; override;
    /// <summary>Gegenstand einer Serie für die Auswahl ASelection (Marke der Testlinse).</summary>
    class function SubjectOf(const ASelection: TAtlasTestSelection): TAtlasTestSeriesSubject; static;
    /// <summary>Befehl: Test (Fixture, Fall) am Cursor N-mal ausführen; fragt nach N.</summary>
    procedure RepeatAtCursor;
    /// <summary>Befehl: Tests der Fixture am Cursor einzeln in zufälliger Reihenfolge.</summary>
    procedure ShuffleAtCursor;
    /// <summary>Befehl: letzte Serie in zufälliger Reihenfolge mit demselben Startwert wiederholen.</summary>
    procedure ShuffleAgain;
    /// <summary>Befehl: laufende Serie abbrechen.</summary>
    procedure Cancel;
    /// <summary>ANames (Testunit AFileName) N-mal ausführen; fragt nach N (Fenster „Atlas-Tests“).</summary>
    procedure RepeatNames(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
      const ANames: TArray<string>);
    /// <summary>ANames (je ein Test bzw. Fall) einzeln in zufälliger Reihenfolge ausführen.</summary>
    procedure ShuffleNames(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
      const ANames: TArray<string>);
    /// <summary>Benchmark (#2622): AFileName (Testunit) AWarmup-mal zum Aufwärmen und ARuns-mal messen, mit den
    /// Namen ANames; AOnFinished bekommt die Serie, wenn sie vollständig lief.</summary>
    procedure Measure(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
      const ANames: TArray<string>; AWarmup, ARuns: Integer; const AOnFinished: TAtlasTestSeriesFinished);
    /// <summary>Spuren (#2625): je Gruppe in AGroups ein Start (Testunit AFileName), ABetween nimmt den Stand
    /// vor, zwischen und nach den Starten; AOnFinished bekommt die Serie, wenn sie vollständig lief.</summary>
    procedure Trace(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
      const AGroups: TArray<TArray<string>>; const ABetween: TAtlasTestSeriesBetween;
      const AOnFinished: TAtlasTestSeriesFinished);
    /// <summary>Läuft eine Benchmark-Serie für ASubject? ADone ist der laufende Start (ab 1), ATotal die Zahl
    /// aller Starts.</summary>
    function Progress(const ASubject: TAtlasTestSeriesSubject; out ADone, ATotal: Integer): Boolean;
    /// <summary>Haken Series der Lens: Ergebnis der Serie an der Marke ASelection (nicht Benchmark: die Marke
    /// zeigt der Benchmark-Ablauf).</summary>
    function MarkOf(const ASelection: TAtlasTestSelection; out AMark: TAtlasTestSeriesMark): Boolean;
    /// <summary>Läuft gerade eine Serie?</summary>
    function Running: Boolean;
    /// <summary>Lässt sich die letzte gemischte Serie wiederholen?</summary>
    function CanShuffleAgain: Boolean;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.Plugin.Settings.Access,
  Atlas.Text.Lines,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts;

const
  /// <summary>Höchstens so viele Namen in der Zeile „Reihenfolge: …“.</summary>
  cOrderNames = 40;

/// <summary>Kurzer Name für die Reihenfolge: ohne Unit und Fixture des Gegenstands.</summary>
function ShortName(const AName: string; const ASubject: TAtlasTestSeriesSubject): string;
var
  mPrefix: string;
begin
  Result := AName;
  mPrefix := ASubject.UnitName + '.' + ASubject.Fixture + '.';
  if (ASubject.Fixture <> '') and SameText(Copy(AName, 1, Length(mPrefix)), mPrefix) then
  begin
    Result := Copy(AName, Length(mPrefix) + 1, MaxInt);
  end;
end;

function OrderText(const ASeries: TAtlasTestSeries): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to Min(High(ASeries.Steps), cOrderNames - 1) do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + ShortName(ASeries.Steps[mIndex][0], ASeries.Subject);
  end;
  if Length(ASeries.Steps) > cOrderNames then
  begin
    Result := Result + ', …';
  end;
end;

function SeriesTexts: TAtlasTestSeriesTexts;
begin
  Result := Default(TAtlasTestSeriesTexts);
  Result.Repeated := TAtlasTestsStrings.Text(TAtlasTestsTextId.SeriesLensRepeated);
  Result.Shuffled := TAtlasTestsStrings.Text(TAtlasTestsTextId.SeriesLensShuffled);
  Result.Running := TAtlasTestsStrings.Text(TAtlasTestsTextId.SeriesLensRunning);
end;

{ TAtlasIdeTestStop }

procedure TAtlasIdeTestStop.Cancel(ARunning: Boolean; ATests: TAtlasIdeTests);
begin
  if ARunning then
  begin
    FRequested := True;
  end
  else
  begin
    ATests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.SeriesNotRunning));
  end;
end;

{ TAtlasIdeTestSeries }

class function TAtlasIdeTestSeries.SubjectOf(const ASelection: TAtlasTestSelection): TAtlasTestSeriesSubject;
begin
  Result := TAtlasTestSeriesSubject.Make(ASelection.UnitName, ASelection.Fixture, ASelection.Method,
    ASelection.CaseName);
end;

constructor TAtlasIdeTestSeries.Create(ATests: TAtlasIdeTests; AOutput: TAtlasIdeTestsOutput;
  AStop: TAtlasIdeTestStop);
begin
  inherited Create;
  FTests := ATests;
  FOutput := AOutput;
  FStop := AStop;
  FStopRef := AStop;
  FAlive := TAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
end;

destructor TAtlasIdeTestSeries.Destroy;
begin
  FAlive.Alive := False;
  if FRunning then
  begin
    // Das Ende des laufenden Laufs darf dieses Objekt nicht mehr erreichen; der Prozess endet mit dem Läufer.
    FOutput.SendNextEndTo(nil);
    FStop.Requested := True;
  end;
  FStopRef := nil;
  FAliveRef := nil;
  inherited Destroy;
end;

procedure TAtlasIdeTestSeries.Launch(const AFileName: string; const ASeries: TAtlasTestSeries;
  const AOnFinished: TAtlasTestSeriesFinished; const ABetween: TAtlasTestSeriesBetween);
var
  mSeries: TAtlasTestSeries;
  mAlive: TAlive;
  mKeep: IInterface;
  mOnFinished: TAtlasTestSeriesFinished;
  mBetween: TAtlasTestSeriesBetween;
begin
  if not TAtlasTestDebug.RunWanted(TAtlasSettings.Current) then
  begin
    FTests.Say(TAtlasStrings.Text(TAtlasTextId.TestsRunOff));
    Exit;
  end;
  if FRunning or FTests.Busy then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBusy));
    Exit;
  end;
  mSeries := ASeries;
  mOnFinished := AOnFinished;
  mBetween := ABetween;
  mAlive := FAlive;
  mKeep := FAliveRef;
  FTests.ResolveProject(AFileName,
    procedure(const AProject: string)
    begin
      // Keep hält den Merker am Leben, auch wenn die Serie schon frei ist (Wahl in der Palette).
      if (mKeep = nil) or not mAlive.Alive then
      begin
        Exit;
      end;
      if FRunning or FTests.Busy then
      begin
        FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBusy));
        Exit;
      end;
      FSeries := mSeries;
      FSeries.Project := AProject;
      FOnFinished := mOnFinished;
      FBetween := mBetween;
      FRunning := True;
      FShown := False;
      FStop.Requested := False;
      Started;
      Advance;
    end);
end;

procedure TAtlasIdeTestSeries.Started;
begin
  // Spuren: Der Ablauf meldet den Anfang selbst, mit seinen Orten.
  if FSeries.Kind = TAtlasTestSeriesKind.Traces then
  begin
    Exit;
  end;
  if FSeries.Kind = TAtlasTestSeriesKind.Shuffled then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.SeriesStartedShuffle, [FSeries.Total,
      FSeries.Subject.Caption, FSeries.Seed]));
  end
  else if FSeries.Kind = TAtlasTestSeriesKind.Benchmark then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BenchmarkStarted, [FSeries.Subject.Caption,
      FSeries.Total - FSeries.Warmup]));
  end
  else
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.SeriesStartedRepeat, [FSeries.Subject.Caption,
      FSeries.Total]));
  end;
end;

procedure TAtlasIdeTestSeries.Advance;
var
  mAlive: TAlive;
  mKeep: IInterface;
begin
  // Ohne Haken, nach Abbruch oder Fehler (der Stand nützte nichts mehr) geht es gleich weiter.
  if not Assigned(FBetween) or FSeries.Cancelled or (FSeries.Stopped <> '') or FStop.Requested then
  begin
    Proceed;
    Exit;
  end;
  mAlive := FAlive;
  mKeep := FAliveRef;
  FBetween(FSeries,
    procedure
    begin
      // Der Haken darf später fortsetzen; bis dahin kann die Serie frei sein.
      if (mKeep <> nil) and mAlive.Alive then
      begin
        Proceed;
      end;
    end);
end;

procedure TAtlasIdeTestSeries.Proceed;
begin
  if not FRunning then
  begin
    Exit;
  end;
  if FStop.Requested then
  begin
    FSeries.Cancelled := True;
  end;
  if FSeries.Finished then
  begin
    Finish;
  end
  else
  begin
    Step;
  end;
end;

procedure TAtlasIdeTestSeries.Step;
var
  mReason: string;
begin
  FOutput.SendNextEndTo(Ended);
  // Nur der erste Start baut; die übrigen nehmen dieselbe EXE.
  if not FTests.RunQuiet(FSeries.Project, FSeries.NextNames, mReason, FSeries.Done = 0) then
  begin
    FOutput.SendNextEndTo(nil);
    FSeries.Stopped := mReason;
    Finish;
  end;
end;

procedure TAtlasIdeTestSeries.Ended(const AEnd: TAtlasTestsQuietEnd);
begin
  if not FRunning then
  begin
    Exit;
  end;
  if AEnd.Reported then
  begin
    FSeries.Add(AEnd.Run);
  end
  else if not FStop.Requested then
  begin
    // Ohne Bericht (Build abgelehnt, EXE fehlt, Zeitlimit): Die übrigen Starts endeten genauso.
    FSeries.Stopped := AEnd.Text;
    if FSeries.Stopped = '' then
    begin
      FSeries.Stopped := '?';
    end;
  end;
  FSeries.Cancelled := FStop.Requested;
  Advance;
end;

procedure TAtlasIdeTestSeries.Finish;
begin
  FBetween := nil;
  FRunning := False;
  FStop.Requested := False;
  FShown := FSeries.Done > 0;
  FShownVersion := FTests.Version;
  if FSeries.Kind = TAtlasTestSeriesKind.Shuffled then
  begin
    FLastShuffle := FSeries;
  end;
  Report;
end;

procedure TAtlasIdeTestSeries.Report;
begin
  ReportInterruption;
  if FSeries.Kind in [TAtlasTestSeriesKind.Benchmark, TAtlasTestSeriesKind.Traces] then
  begin
    HandOver;
    Exit;
  end;
  FOnFinished := nil;
  ReportResult;
end;

procedure TAtlasIdeTestSeries.ReportInterruption;
begin
  if FSeries.Cancelled then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.SeriesCancelled, [FSeries.Done, FSeries.Total]));
  end
  else if FSeries.Stopped <> '' then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.SeriesStopped, [FSeries.Done, FSeries.Total,
      FSeries.Stopped]));
  end;
end;

procedure TAtlasIdeTestSeries.HandOver;
var
  mDone: TAtlasTestSeriesFinished;
begin
  mDone := FOnFinished;
  FOnFinished := nil;
  if Assigned(mDone) and not FSeries.Cancelled and (FSeries.Stopped = '') then
  begin
    mDone(FSeries);
  end;
end;

procedure TAtlasIdeTestSeries.ReportResult;
var
  mTally: TAtlasTestSeriesTally;
begin
  if FSeries.Kind = TAtlasTestSeriesKind.Shuffled then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.SeriesFinishedShuffle, [FSeries.Subject.Caption,
      FSeries.Seed, FSeries.PassedSteps, FSeries.FailedSteps]));
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.SeriesOrder, [OrderText(FSeries)]));
  end
  else
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.SeriesFinishedRepeat, [FSeries.Subject.Caption,
      FSeries.Done, FSeries.PassedSteps, FSeries.FailedSteps]));
  end;
  for mTally in FSeries.Failing do
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.SeriesFailingTest, [ShortName(mTally.FullName,
      FSeries.Subject), mTally.Failed, mTally.Failed + mTally.Passed, mTally.Message]));
  end;
  FOutput.ShowView;
end;

function TAtlasIdeTestSeries.AtCursor(out AFileName: string; out ASelection: TAtlasTestSelection;
  out AUnit: TDUnitXUnit): Boolean;
var
  mLine: Integer;
begin
  ASelection := Default(TAtlasTestSelection);
  AUnit := Default(TDUnitXUnit);
  Result := TAtlasTestsHost.Ide.TopEditor(AFileName, mLine) and SameText(ExtractFileExt(AFileName), '.pas');
  if Result then
  begin
    AUnit := TDUnitXSource.Scan(TTextLines.SplitLines(TAtlasTestsHost.CurrentText(AFileName)));
    Result := TAtlasTestDebug.SelectAt(AUnit, mLine, ASelection) and (Length(ASelection.Names) > 0);
  end
  else
  begin
    AFileName := '';
  end;
  if not Result then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsNoTestAtCursor));
  end;
end;

procedure TAtlasIdeTestSeries.RepeatAtCursor;
var
  mFileName: string;
  mSelection: TAtlasTestSelection;
  mUnit: TDUnitXUnit;
begin
  if AtCursor(mFileName, mSelection, mUnit) then
  begin
    RepeatNames(mFileName, SubjectOf(mSelection), mSelection.Names);
  end;
end;

procedure TAtlasIdeTestSeries.ShuffleAtCursor;
var
  mFileName: string;
  mSelection: TAtlasTestSelection;
  mUnit: TDUnitXUnit;
  mFixture, mTest: Integer;
begin
  if not AtCursor(mFileName, mSelection, mUnit) then
  begin
    Exit;
  end;
  // Immer die ganze Fixture am Cursor, auch wenn er in einem ihrer Tests steht.
  if mUnit.Find(mSelection.Fixture, '', mFixture, mTest) then
  begin
    ShuffleNames(mFileName, TAtlasTestSeriesSubject.Make(mSelection.UnitName, mSelection.Fixture, '', ''),
      TAtlasTestShuffle.SingleNames(mUnit, mFixture, -1, -1));
  end;
end;

procedure TAtlasIdeTestSeries.ShuffleAgain;
begin
  if not CanShuffleAgain then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.SeriesNoOrder));
    Exit;
  end;
  Launch(FLastShuffle.Project, TAtlasTestSeries.Shuffling(FLastShuffle.Subject, FLastShuffle.Names,
    FLastShuffle.Seed), nil, nil);
end;

procedure TAtlasIdeTestSeries.Cancel;
begin
  FStop.Cancel(FRunning, FTests);
end;

procedure TAtlasIdeTestSeries.RepeatNames(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
  const ANames: TArray<string>);
var
  mText: string;
  mCount: Integer;
begin
  if Length(ANames) = 0 then
  begin
    Exit;
  end;
  if not TAtlasTestsHost.Dialogs.AskRepeatCount(TAtlasTestingSettings.Current.TestsRepeatCount,
    TAtlasTestingSettings.cMinTestsRepeatCount, TAtlasTestingSettings.cMaxTestsRepeatCount, mText) then
  begin
    Exit;
  end;
  if not TAtlasTestShuffle.CountOf(mText, TAtlasTestingSettings.cMinTestsRepeatCount,
    TAtlasTestingSettings.cMaxTestsRepeatCount, mCount) then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.SeriesBadCount, [mText,
      TAtlasTestingSettings.cMinTestsRepeatCount, TAtlasTestingSettings.cMaxTestsRepeatCount]));
    Exit;
  end;
  Launch(AFileName, TAtlasTestSeries.Repeating(ASubject, ANames, mCount), nil, nil);
end;

procedure TAtlasIdeTestSeries.ShuffleNames(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
  const ANames: TArray<string>);
begin
  if Length(ANames) = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsNoTestAtCursor));
    Exit;
  end;
  Launch(AFileName, TAtlasTestSeries.Shuffling(ASubject, ANames, TAtlasTestShuffle.SeedOf(TAtlasTicks.Now)), nil,
    nil);
end;

function TAtlasIdeTestSeries.MarkOf(const ASelection: TAtlasTestSelection; out AMark: TAtlasTestSeriesMark): Boolean;
begin
  AMark := Default(TAtlasTestSeriesMark);
  // Nach der Serie gilt ihr Ergebnis bis zum nächsten Lauf (der Läufer zählt Version weiter).
  Result := (FRunning or (FShown and (FTests.Version = FShownVersion))) and
    not (FSeries.Kind in [TAtlasTestSeriesKind.Benchmark, TAtlasTestSeriesKind.Traces]) and
    FSeries.Subject.Matches(SubjectOf(ASelection));
  if Result then
  begin
    AMark.Caption := FSeries.Caption(SeriesTexts, FRunning);
    AMark.Running := FRunning;
    AMark.AnyPassed := FSeries.PassedSteps > 0;
    AMark.AnyFailed := FSeries.FailedSteps > 0;
  end;
end;

procedure TAtlasIdeTestSeries.Measure(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
  const ANames: TArray<string>; AWarmup, ARuns: Integer; const AOnFinished: TAtlasTestSeriesFinished);
begin
  if Length(ANames) = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsNoTestAtCursor));
    Exit;
  end;
  Launch(AFileName, TAtlasTestSeries.Benchmarking(ASubject, ANames, AWarmup, ARuns), AOnFinished, nil);
end;

procedure TAtlasIdeTestSeries.Trace(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
  const AGroups: TArray<TArray<string>>; const ABetween: TAtlasTestSeriesBetween;
  const AOnFinished: TAtlasTestSeriesFinished);
var
  mSeries: TAtlasTestSeries;
begin
  mSeries := TAtlasTestSeries.Tracing(ASubject, AGroups);
  if mSeries.Total = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsNoTestAtCursor));
    Exit;
  end;
  Launch(AFileName, mSeries, AOnFinished, ABetween);
end;

function TAtlasIdeTestSeries.Progress(const ASubject: TAtlasTestSeriesSubject; out ADone, ATotal: Integer): Boolean;
begin
  Result := FRunning and (FSeries.Kind = TAtlasTestSeriesKind.Benchmark) and FSeries.Subject.Matches(ASubject);
  ADone := 0;
  ATotal := 0;
  if Result then
  begin
    // Der laufende Start zählt mit: „1/8“ beim ersten.
    ADone := FSeries.Done + 1;
    ATotal := FSeries.Total;
  end;
end;

function TAtlasIdeTestSeries.Running: Boolean;
begin
  Result := FRunning;
end;

function TAtlasIdeTestSeries.CanShuffleAgain: Boolean;
begin
  Result := FLastShuffle.Kind = TAtlasTestSeriesKind.Shuffled;
end;

end.
