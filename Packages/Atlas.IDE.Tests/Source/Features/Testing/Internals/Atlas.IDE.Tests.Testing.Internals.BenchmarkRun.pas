/// <summary>Benchmarks in der IDE: Befehl „Benchmark messen“, Läufe, Auswertung und Fenster.</summary>
/// <remarks>
/// Benchmarks mit Wiederholungen, Median und Streuung in der IDE (#2622, tests.benchmark.runs,
/// tests.benchmark.category):
/// - „Benchmark messen“ steht an der Testlinse eines Tests oder einer Fixture mit der Kategorie (nur dort), im
///   Kontextmenü einer Testunit, in der Palette und im Fenster „Atlas-Tests“. Gemessen werden die Benchmarks der
///   Auswahl: ein Aufwärmlauf und tests.benchmark.runs Läufe über den Weg der Serien
/// (Atlas.IDE.Tests.Testing.Internals.SeriesRun:
///   der erste Start baut, die übrigen nehmen dieselbe EXE; „Testserie abbrechen“ gilt auch hier).
/// - Vorher bestimmt ein Arbeiter den Stand der Arbeitskopie (Git-Hash bzw. SVN-Revision, mit „*“ bei
///   ungespeicherten Änderungen; ohne Versionsverwaltung ''): git und svn starten Prozesse.
/// - Danach wertet Atlas.IDE.Tests.Testing.Internals.BenchmarkEval die Dauern aus dem Bericht aus
///   (Atlas.IDE.Tests.Testing.Internals.Benchmark) und hängt die Messung an den Speicher des Testprojekts. Der liegt in
///   %LOCALAPPDATA%\Atlas\projects\tests-benchmarks\&lt;Schlüssel&gt;.json (Schlüssel wie die Projekt-Zusammenfassung,
///   TAtlasTestsHost.ProjectKey) und bleibt auf diesem Rechner.
/// - Ergebnis: eine Zeile in der Meldungsansicht, das Fenster „Benchmark“ und an der Marke „Median 2,12 s ±0,05“
///   (bei mehreren Tests „3 Benchmarks gemessen“) bis zum nächsten Lauf; während der Messung „Benchmark läuft … 3/8“.
/// Nur im Hauptthread (der Arbeiter für den Commit liest nichts davon).</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BenchmarkRun;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.Series,
  Atlas.IDE.Tests.Testing.Internals.SeriesRun,
  Atlas.IDE.Tests.Testing.Internals.Benchmark,
  Atlas.IDE.Tests.Testing.Contract.Benchmark,
  Atlas.IDE.Tests.Testing.Internals.Runner;

type
  TAtlasIdeTestBenchmark = class
  private type
    /// <summary>Lebt, solange der Ablauf lebt; der Arbeiter und die Rückrufe prüfen es.</summary>
    TAlive = class(TInterfacedObject)
    public
      Alive: Boolean;
    end;
    /// <summary>Ergebnis der letzten Messung für die Marke.</summary>
    TShown = record
      Valid: Boolean;
      Subject: TAtlasTestSeriesSubject;
      Caption: string;
      Failed: Boolean;
      /// <summary>Stand der Läufe (TAtlasIdeTests.Version) bei der Messung; ein neuer Lauf löst die Marke ab.</summary>
      Version: Integer;
    end;
  private const
    /// <summary>Aufwärmläufe vor den gemessenen.</summary>
    cWarmup = 1;
    cFolderName = 'tests-benchmarks';
    cKind = 'Benchmark-Messungen';
  private
    FTests: TAtlasIdeTests;
    FSeries: TAtlasIdeTestSeries;
    FAlive: TAlive;
    FAliveRef: IInterface;
    FWorkers: TAtlasWorkerSlot;
    /// <summary>Gespeicherte Messungen je Testprojekt (Schlüssel klein).</summary>
    FStores: TObjectDictionary<string, TAtlasBenchmarkStore>;
    /// <summary>Testprojekte (Schlüssel klein), deren Datei vorhanden, aber nicht lesbar war: nicht überschreiben.
    /// </summary>
    FKept: TArray<string>;
    FShown: TShown;
    /// <summary>Der Commit wird gerade bestimmt: keine zweite Messung.</summary>
    FStarting: Boolean;
    /// <summary>Speicher der Messungen des Projekts AProject; beim ersten Zugriff aus der Datei geladen.</summary>
    function StoreOf(const AProject: string): TAtlasBenchmarkStore;
    /// <summary>Speicher AStore des Projekts AProject in seine Datei schreiben.</summary>
    procedure Save(const AProject: string; AStore: TAtlasBenchmarkStore);
    /// <summary>Messung beginnen, sobald der Commit ACommit feststeht (Hauptthread).</summary>
    procedure Launch(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
      const ANames: TArray<string>; const ACommit: string);
    /// <summary>Die Serie ASeries ist vollständig gelaufen: auswerten, speichern, anzeigen.</summary>
    procedure Finished(const ASeries: TAtlasTestSeries; const ACommit: string);
    /// <summary>Fenster „Benchmark“ nach dem Rückruf des Ablaufs zeigen.</summary>
    procedure ShowLater(const AView: TAtlasBenchmarkView);
    /// <summary>Test oder Fixture am Cursor und die Namen ihrer Benchmarks; False ohne Benchmark.</summary>
    function AtCursor(out AFileName: string; out ASelection: TAtlasTestSelection; out ANames: TArray<string>): Boolean;
  public
    /// <summary>ATests und ASeries gehören dem Aufrufer und leben länger.</summary>
    constructor Create(ATests: TAtlasIdeTests; ASeries: TAtlasIdeTestSeries);
    destructor Destroy; override;
    /// <summary>Datei der Messungen von AProject.</summary>
    class function FileOf(const AProject: string): string; static;
    /// <summary>Texte der Auswertung in der Sprache der Oberfläche.</summary>
    class function Texts: TAtlasBenchmarkTexts; static;
    /// <summary>Befehl: Benchmarks am Cursor messen.</summary>
    procedure MeasureAtCursor;
    /// <summary>Gibt es am Cursor einen Benchmark (für die Sichtbarkeit des Befehls)?</summary>
    function BenchmarkAtCursor: Boolean;
    /// <summary>Haken Measure der Testlinse: die Benchmarks der Auswahl ASelection in der Testunit AFileName messen.
    /// </summary>
    procedure MeasureSelection(const AFileName: string; const ASelection: TAtlasTestSelection);
    /// <summary>Fenster „Atlas-Tests“: ANames (Benchmarks, Testunit AFileName) für ASubject messen.</summary>
    procedure MeasureNames(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
      const ANames: TArray<string>);
    /// <summary>Haken BenchmarkMark der Testlinse: Stand der Messung an der Marke ASelection (während der Messung
    /// „Benchmark läuft … 3/8“, danach Median und Streuung bis zum nächsten Lauf); False ohne.</summary>
    function MarkOf(const ASelection: TAtlasTestSelection; out AMark: TAtlasTestSeriesMark): Boolean;
    /// <summary>Läuft die Messung oder bestimmt sie gerade den Commit?</summary>
    function Busy: Boolean;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  Atlas.Text.DUnitX,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Tests.Testing.Internals.BenchmarkEval,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts;

/// <summary>Commit der Arbeitskopie von AFolder: Hash bzw. Revision, mit „*“ bei Änderungen an versionierten
/// Dateien; '' ohne Versionsverwaltung oder ohne Commit. Startet Prozesse: nur im Arbeiter.</summary>
function CommitOf(const AFolder: string): string;
var
  mVcs: IAtlasVersionControl;
  mHead: TAtlasVcsHead;
  mChanges: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
begin
  Result := '';
  mVcs := TAtlasTestsHost.VcsForFolder(AFolder);
  if (mVcs = nil) or (mVcs.Head(mHead) <> TAtlasVcsOutcome.Ok) or (mHead.Revision = '') then
  begin
    Exit;
  end;
  Result := mHead.Revision;
  if mVcs.Changes(mChanges) <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  for mChange in mChanges do
  begin
    // Unversionierte Dateien (Build-Ausgaben) ändern den Stand des Codes nicht.
    if mChange.Kind <> TAtlasVcsChangeKind.Untracked then
    begin
      Exit(Result + TAtlasBenchmarkReports.cDirtyMark);
    end;
  end;
end;

{ TAtlasIdeTestBenchmark }

constructor TAtlasIdeTestBenchmark.Create(ATests: TAtlasIdeTests; ASeries: TAtlasIdeTestSeries);
begin
  inherited Create;
  FTests := ATests;
  FSeries := ASeries;
  FAlive := TAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
  FStores := TObjectDictionary<string, TAtlasBenchmarkStore>.Create([doOwnsValues]);
end;

destructor TAtlasIdeTestBenchmark.Destroy;
begin
  // Rückrufe des Arbeiters und der Serie erreichen dieses Objekt nicht mehr.
  FAlive.Alive := False;
  FWorkers.Stop(TAtlasShutdown.cStopMs);
  FWorkers.Free;
  FStores.Free;
  FKept := nil;
  FShown := Default(TShown);
  FAliveRef := nil;
  inherited Destroy;
end;

class function TAtlasIdeTestBenchmark.FileOf(const AProject: string): string;
begin
  Result := TPath.Combine(TPath.Combine(TAtlasTestsHost.SummaryFolder, cFolderName),
    TAtlasTestsHost.ProjectKey(AProject) + '.json');
end;

class function TAtlasIdeTestBenchmark.Texts: TAtlasBenchmarkTexts;
begin
  Result := Default(TAtlasBenchmarkTexts);
  Result.Mark := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkMark);
  Result.MarkFixture := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkMarkFixture);
  Result.MarkRunning := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkMarkRunning);
  Result.Faster := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkFaster);
  Result.Slower := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkSlower);
  Result.Unchanged := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkUnchanged);
  Result.ReliableApart := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkReliableApart);
  Result.ReliableRank := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkReliableRank);
  Result.NotReliable := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkNotReliable);
  Result.SpreadLow := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkSpreadLow);
  Result.SpreadHigh := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkSpreadHigh);
  Result.BasisCommit := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkBasisCommit);
  Result.BasisLast := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkBasisLast);
  Result.BasisNone := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkBasisNone);
  Result.NoteNoVcs := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkNoteNoVcs);
  Result.NoteOutlier := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkNoteOutlier);
  Result.NoteFailed := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkNoteFailed);
  Result.Title := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkTitle);
  Result.DecimalSeparator := FormatSettings.DecimalSeparator;
end;

function TAtlasIdeTestBenchmark.StoreOf(const AProject: string): TAtlasBenchmarkStore;
var
  mKey: string;
  mStore: TAtlasBenchmarkStore;
begin
  mKey := TPathKeys.KeyOf(AProject);
  if FStores.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  mStore := TAtlasBenchmarkStore.Create;
  FStores.Add(mKey, mStore);
  // Fehlt die Datei oder ist sie unbrauchbar, beginnt der Speicher leer; eine gesperrte bleibt unangetastet.
  if not TAtlasDataFile.Writable(TAtlasDataFile.Load(FileOf(AProject), cKind,
    function(const AText: string): Boolean
    begin
      Result := mStore.LoadJson(AText);
    end)) then
  begin
    FKept := FKept + [mKey];
  end;
  Result := mStore;
end;

procedure TAtlasIdeTestBenchmark.Save(const AProject: string; AStore: TAtlasBenchmarkStore);
var
  mKey: string;
begin
  for mKey in FKept do
  begin
    if mKey = TPathKeys.KeyOf(AProject) then
    begin
      Exit;
    end;
  end;
  try
    TAtlasDataFile.Write(FileOf(AProject), AStore.ToJson(AProject));
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cKind, E);
  end;
end;

function TAtlasIdeTestBenchmark.AtCursor(out AFileName: string; out ASelection: TAtlasTestSelection;
  out ANames: TArray<string>): Boolean;
var
  mLine: Integer;
  mUnit: TDUnitXUnit;
begin
  AFileName := '';
  ASelection := Default(TAtlasTestSelection);
  ANames := nil;
  Result := TAtlasTestsHost.Ide.TopEditor(AFileName, mLine) and SameText(ExtractFileExt(AFileName), '.pas');
  if not Result then
  begin
    Exit;
  end;
  mUnit := TDUnitXSource.Scan(TTextLines.SplitLines(TAtlasTestsHost.CurrentText(AFileName)));
  Result := TAtlasTestDebug.SelectAt(mUnit, mLine, ASelection);
  if Result then
  begin
    ANames := TAtlasBenchmarkTargets.NamesOf(mUnit, ASelection.Fixture, ASelection.Method, ASelection.CaseName,
      TAtlasBenchmarkTargets.CategoryOfFile(AFileName));
  end;
  Result := Length(ANames) > 0;
end;

function TAtlasIdeTestBenchmark.BenchmarkAtCursor: Boolean;
var
  mFileName: string;
  mSelection: TAtlasTestSelection;
  mNames: TArray<string>;
begin
  Result := AtCursor(mFileName, mSelection, mNames);
end;

procedure TAtlasIdeTestBenchmark.MeasureAtCursor;
var
  mFileName: string;
  mSelection: TAtlasTestSelection;
  mNames: TArray<string>;
begin
  if AtCursor(mFileName, mSelection, mNames) then
  begin
    MeasureNames(mFileName, TAtlasIdeTestSeries.SubjectOf(mSelection), mNames);
  end
  else
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BenchmarkNone,
      [TAtlasBenchmarkTargets.CategoryOfFile(mFileName)]));
  end;
end;

procedure TAtlasIdeTestBenchmark.MeasureSelection(const AFileName: string; const ASelection: TAtlasTestSelection);
var
  mUnit: TDUnitXUnit;
  mCategory: string;
begin
  mUnit := TDUnitXSource.Scan(TTextLines.SplitLines(TAtlasTestsHost.CurrentText(AFileName)));
  mCategory := TAtlasBenchmarkTargets.CategoryOfFile(AFileName);
  MeasureNames(AFileName, TAtlasIdeTestSeries.SubjectOf(ASelection), TAtlasBenchmarkTargets.NamesOf(mUnit,
    ASelection.Fixture, ASelection.Method, ASelection.CaseName, mCategory));
end;

procedure TAtlasIdeTestBenchmark.MeasureNames(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
  const ANames: TArray<string>);
var
  mFileName, mFolder: string;
  mSubject: TAtlasTestSeriesSubject;
  mNames: TArray<string>;
  mAlive: TAlive;
  mKeep: IInterface;
begin
  if Length(ANames) = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BenchmarkNone,
      [TAtlasBenchmarkTargets.CategoryOfFile(AFileName)]));
    Exit;
  end;
  if Busy or FSeries.Running or FTests.Busy then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBusy));
    Exit;
  end;
  FStarting := True;
  mFileName := AFileName;
  mFolder := ExtractFilePath(AFileName);
  mSubject := ASubject;
  mNames := ANames;
  mAlive := FAlive;
  mKeep := FAliveRef;
  // git und svn starten Prozesse: den Stand der Arbeitskopie bestimmt ein Arbeiter, die Messung beginnt danach im
  // Hauptthread.
  FWorkers.Start(TThread.CreateAnonymousThread(
    procedure
    var
      mCommit: string;
    begin
      mCommit := CommitOf(mFolder);
      TAtlasMainThread.Queue(TAtlasFeature.Build,
        procedure
        begin
          if (mKeep <> nil) and mAlive.Alive then
          begin
            Launch(mFileName, mSubject, mNames, mCommit);
          end;
        end);
    end));
end;

procedure TAtlasIdeTestBenchmark.Launch(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
  const ANames: TArray<string>; const ACommit: string);
var
  mCommit: string;
  mAlive: TAlive;
  mKeep: IInterface;
  mFinished: TAtlasTestSeriesFinished;
begin
  FStarting := False;
  FShown := Default(TShown);
  mCommit := ACommit;
  mAlive := FAlive;
  mKeep := FAliveRef;
  mFinished :=
    procedure(const ASeries: TAtlasTestSeries)
    begin
      // Die Serie gehört dem Ablauf der Serien; bis dahin kann dieser Ablauf freigegeben sein.
      if (mKeep <> nil) and mAlive.Alive then
      begin
        Finished(ASeries, mCommit);
      end;
    end;
  FSeries.Measure(AFileName, ASubject, ANames, cWarmup, TAtlasTestingSettings.Current.TestsBenchmarkRuns, mFinished);
end;

procedure TAtlasIdeTestBenchmark.Finished(const ASeries: TAtlasTestSeries; const ACommit: string);
var
  mStore: TAtlasBenchmarkStore;
  mItems: TArray<TAtlasBenchmarkItem>;
  mAdded: Boolean;
begin
  mStore := StoreOf(ASeries.Project);
  mItems := TAtlasBenchmarkEvaluation.Evaluate(ASeries, ACommit, TTimeZone.Local.ToUniversalTime(Now), mStore,
    mAdded);
  if mAdded then
  begin
    Save(ASeries.Project, mStore);
  end;
  if Length(mItems) = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BenchmarkNoData, [ASeries.Subject.Caption]));
    Exit;
  end;
  FShown.Valid := True;
  FShown.Subject := ASeries.Subject;
  FShown.Caption := TAtlasBenchmarkEvaluation.MarkText(mItems, Texts);
  FShown.Failed := TAtlasBenchmarkEvaluation.AnyFailed(mItems);
  FShown.Version := FTests.Version;
  FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BenchmarkFinished, [ASeries.Subject.Caption, Length(mItems)]));
  ShowLater(TAtlasBenchmarkReports.ViewOf(ASeries.Subject.Caption, ASeries.Warmup, ASeries.Total - ASeries.Warmup,
    mItems, Texts));
end;

procedure TAtlasIdeTestBenchmark.ShowLater(const AView: TAtlasBenchmarkView);
var
  mView: TAtlasBenchmarkView;
  mAlive: TAlive;
  mKeep: IInterface;
begin
  mView := AView;
  mAlive := FAlive;
  mKeep := FAliveRef;
  // Das Fenster ist modal: erst nach dem Ende der Serie, nicht mitten in ihrem Rückruf.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if (mKeep <> nil) and mAlive.Alive then
      begin
        TAtlasTestsHost.Dialogs.Benchmark(mView);
      end;
    end);
end;

function TAtlasIdeTestBenchmark.MarkOf(const ASelection: TAtlasTestSelection; out AMark: TAtlasTestSeriesMark): Boolean;
var
  mSubject: TAtlasTestSeriesSubject;
  mDone, mTotal: Integer;
begin
  AMark := Default(TAtlasTestSeriesMark);
  mSubject := TAtlasIdeTestSeries.SubjectOf(ASelection);
  Result := FSeries.Progress(mSubject, mDone, mTotal);
  if Result then
  begin
    AMark.Running := True;
    AMark.Caption := Format(TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkMarkRunning), [mDone, mTotal]);
    Exit;
  end;
  // Nach der Messung gilt ihr Ergebnis, bis ein anderer Lauf den Stand ändert.
  Result := FShown.Valid and (FShown.Version = FTests.Version) and FShown.Subject.Matches(mSubject);
  if Result then
  begin
    AMark.Caption := FShown.Caption;
    AMark.AnyFailed := FShown.Failed;
    AMark.AnyPassed := not FShown.Failed;
  end;
end;

function TAtlasIdeTestBenchmark.Busy: Boolean;
begin
  Result := FStarting or FSeries.Running;
end;

end.
