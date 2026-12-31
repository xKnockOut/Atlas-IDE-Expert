/// <summary>Mutationslauf in der IDE: Befehle, Mutanten beim Server erfragen, Ablauf starten und Ergebnisse
/// speichern.</summary>
/// <remarks>
/// Mutationslauf in der IDE (#1460, tests.mutation, experimentell):
/// - Befehle „Mutationen der Methode prüfen“ (Methode am Cursor bzw. an der
///   zuletzt rechts geklickten Zeile der Rinne), „… der Unit“ und
///   „… geänderter Methoden“ (Routinen ohne gültiges Ergebnis).
/// - Ablauf im Hauptthread: Testprojekt wie „Tests ausführen“ wählen,
///   Mutanten beim Server erfragen (atlas.server.mutants mit den Operatoren
///   aus tests.mutation.operators), auswählen (Atlas.IDE.Tests.Testing.Internals.MutationPlan),
///   Schattenprojekt neben dem Testprojekt anlegen (Atlas.Core.Tests.
///   MutationShadow) und in der Projektgruppe öffnen
///   (Atlas.IDE.Tests.Testing.Internals.ShadowProject). Den Ablauf (erst unverändert,
///   dann je Mutant schreiben, bauen, Test-EXE mit Zeitlimit
///   tests.mutation.timeoutSec ausführen, Ausgang festhalten) führt
///   TAtlasMutationFlow (Atlas.IDE.Tests.Testing.Internals.MutationFlow).
/// - Je Mutant nur die Tests, die seine Routine erreichen (#2399, tests.mutation.tests = reaching): Nach der Wahl
///   der Mutanten fragt der Lauf den Server (atlas/coveredBy, Tiefe mindestens
///   TAtlasMutationReaches.cMinDepth, auch private Methoden); Atlas.IDE.Tests.Testing.Internals.MutationReach bestimmt
///   daraus je Routine die Tests. Mutanten ohne erreichenden Test werden nicht gebaut („ohne Abdeckung“); im
///   Zweifel oder bei tests.mutation.tests = all laufen alle Tests wie zuvor.
/// - Original und seine DCUs bleiben unberührt.
/// - Abbrechen setzt TAtlasMutationAlive.Cancelled; der Prozessläufer prüft das
///   alle 10 ms und beendet die Test-EXE. Destroy wartet mit der üblichen
///   Zeitgrenze, was dann noch läuft, übernimmt TAtlasOverdueThreads.
/// - Am Ende (oder nach „Mutationslauf abbrechen“) schließt der Lauf das
///   Schattenprojekt, merkt die Ergebnisse vollständig geprüfter Routinen in
///   .atlas-local\mutation\results.json des Testprojekts und meldet in der
///   Meldungsansicht Zahlen, Mutation-Score und je überlebendem Mutanten eine
///   anklickbare Zeile. Die Rinne (Atlas.IDE.Tests.Testing.Internals.MutationMarks) zeigt die
///   Ergebnisse, solange die Routine unverändert ist.
/// Rückrufe (Server, Build, Thread) prüfen über TAtlasMutationAlive, ob der Lauf noch lebt.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.MutationRun;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.MutationResults,
  Atlas.IDE.Tests.Testing.Internals.MutationPlan,
  Atlas.IDE.Tests.Testing.Internals.MutationReach,
  Atlas.IDE.Tests.Testing.Contract,
  Atlas.IDE.Tests.Testing.Internals.MutationFlow,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Output,
  Atlas.IDE.Tests.Testing.Internals.ShadowProjectState;

type
  TAtlasIdeMutationRun = class
  private type
    /// <summary>Ein laufender Mutationslauf (vom Start bis zum Ende des Ablaufs).</summary>
    TState = record
      Active: Boolean;
      Scope: TAtlasMutationScope;
      FileName: string;
      Line: Integer;
      Lines: TArray<string>;
      Original: string;
      Target: TAtlasTestTarget;
    end;
  private const
    cServerTimeoutMs = 60000;
  private class var
    FCurrent: TAtlasIdeMutationRun;
  private
    FScope: IAtlasModuleScope;
    FTests: TAtlasIdeTests;
    FOutput: TAtlasIdeTestsOutput;
    FNewRunner: TAtlasTestsRunnerFactory;
    FBuild: TAtlasMutationBuildFunc;
    FNewShadow: TAtlasIdeMutationShadowFactory;
    FAlive: TAtlasMutationAlive;
    FAliveRef: IInterface;
    FFlow: TAtlasMutationFlow;
    /// <summary>Thread der Test-EXE; höchstens einer läuft, ein endender Vorgänger kann noch darin stehen.</summary>
    FThreads: TAtlasWorkerSlot;
    FResults: TAtlasMutationResults;
    FResultsProject: string;
    FVersion: Integer;
    FState: TState;
    /// <summary>Testprojekt AProject gewählt: Mutanten beim Server erfragen; läuft schon etwas, nur eine
    /// Meldung.</summary>
    procedure ProjectChosen(const AProject: string);
    /// <summary>Antwort AJson des Servers lesen und den Ablauf starten.</summary>
    procedure Answered(const AJson: string);
    /// <summary>Tests der Routinen von AJobs beim Server erfragen (tests.mutation.tests = reaching) und den Ablauf
    /// starten.</summary>
    procedure AskReach(const AJobs: TArray<TAtlasMutationJob>);
    /// <summary>Antwort AJson von atlas/coveredBy auswerten und den Ablauf über AJobs starten; ohne gültige Antwort
    /// mit allen Tests.</summary>
    procedure Reached(const AJobs: TArray<TAtlasMutationJob>; const AJson: string);
    /// <summary>Schattenprojekt für den Lauf in FState.</summary>
    function NewShadowProject: IAtlasMutationShadowProject;
    /// <summary>Ablauf mit den Mutanten AJobs und den erreichenden Tests AReaches starten.</summary>
    procedure StartFlow(const AJobs: TArray<TAtlasMutationJob>; const AReaches: TArray<TAtlasMutationReach>);
    /// <summary>Hinweis ANote des Ablaufs in der Meldungsansicht ausgeben.</summary>
    procedure FlowNote(const ANote: TAtlasMutationNote);
    /// <summary>Ende AEnd des Ablaufs: Ergebnisse merken und den Lauf beenden.</summary>
    procedure FlowEnded(AEnd: TAtlasMutationEnd);
    /// <summary>Lauf mit der Meldung AText beenden.</summary>
    procedure StopWith(const AText: string);
    /// <summary>Ausgänge des Ablaufs je Routine in die Ergebnisse übernehmen.</summary>
    procedure Remember;
    /// <summary>Ergebnisse des Projekts AProject laden, wenn sie nicht schon geladen sind.</summary>
    procedure LoadResults(const AProject: string);
    /// <summary>Ergebnisse des geladenen Projekts in seine Datei schreiben.</summary>
    procedure SaveResults;
  public
    /// <summary>ATests und AOutput gehören dem Aufrufer und leben länger; ANewShadow legt das Schattenprojekt an
    /// (Komposition: Atlas.IDE.Tests.Testing.Internals.ShadowProject).</summary>
    constructor Create(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests; AOutput: TAtlasIdeTestsOutput;
      const ANewRunner: TAtlasTestsRunnerFactory; const ABuild: TAtlasMutationBuildFunc;
      const ANewShadow: TAtlasIdeMutationShadowFactory);
    destructor Destroy; override;
    /// <summary>Lauf für AScope im oberen Editor starten.</summary>
    procedure Start(AScope: TAtlasMutationScope);
    /// <summary>Lauf für AScope in der Datei AFileName ab Zeile ALine (ab 0) starten, auch wenn sie nicht oben
    /// liegt (nach „Test vorschlagen“, #2406).</summary>
    procedure StartAt(AScope: TAtlasMutationScope; const AFileName: string; ALine: Integer);
    /// <summary>Laufenden Mutationslauf nach dem aktuellen Schritt beenden.</summary>
    procedure Cancel;
    /// <summary>Läuft ein Mutationslauf?</summary>
    function Running: Boolean;
    /// <summary>Marken der Rinne für AFileName mit dem Text ALines; liest ohne Ergebnisse die des aktiven
    /// Testprojekts.</summary>
    function MarksOf(const AFileName: string; const ALines: TArray<string>): TArray<TAtlasMutationLineMark>;
    /// <summary>Zählt jede Änderung der Ergebnisse (Neuzeichnen der Rinne).</summary>
    property Version: Integer read FVersion;
    /// <summary>Der Lauf des Moduls; nil ohne.</summary>
    class property Current: TAtlasIdeMutationRun read FCurrent;
    /// <summary>Text eines Ausgangs für Meldungsansicht und Tooltip.</summary>
    class function StatusText(AStatus: TAtlasMutationStatus; const ABy: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.IDE.Tests.Testing.Internals.MutationShadow,
  Atlas.IDE.Tests.Testing.Internals.Mutants,
  Atlas.IDE.Tests.Testing.Internals.CoveredBy,
  Atlas.IDE.Tests.Testing.Internals.CoverageMarks,
  Atlas.IDE.Tests.Testing.Internals.MutationReachTexts,
  Atlas.IDE.Tests.Testing.Internals.GutterTarget,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Tests.Testing.Internals.Projects;

function ProjectName(const AFileName: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(AFileName), '');
end;

/// <summary>Rückruf der Projektwahl, solange der Lauf lebt.</summary>
function ChosenProc(ARun: TAtlasIdeMutationRun; AAlive: TAtlasMutationAlive;
  const AKeep: IInterface): TAtlasTestsProjectProc;
var
  mRun: TAtlasIdeMutationRun;
  mAlive: TAtlasMutationAlive;
  mKeep: IInterface;
begin
  mRun := ARun;
  mAlive := AAlive;
  mKeep := AKeep;
  Result :=
    procedure(const AProject: string)
    begin
      if (mKeep <> nil) and mAlive.Alive then
      begin
        mRun.ProjectChosen(AProject);
      end;
    end;
end;

/// <summary>Durchläufe der Zeilen von AFileName laut geladenem Abdeckungsbericht (#275); -1 ohne Bericht, wenn die
/// Datei nach dem Bericht gespeichert wurde (Zeilen verschoben) oder an Zeilen ohne Code.</summary>
function HitsOf(const AFileName: string): TAtlasMutationHits;
var
  mFile: string;
begin
  mFile := AFileName;
  Result :=
    function(ALine: Integer): Integer
    begin
      Result := -1;
      if not TAtlasTestsCoverageMarks.SourceNewer(mFile) then
      begin
        Result := TAtlasTestsCoverageMarks.HitsAt(mFile, ALine);
      end;
    end;
end;

/// <summary>Abbruch der Anfrage, sobald der Lauf abgebrochen oder beendet wird.</summary>
function RequestCancelled(AAlive: TAtlasMutationAlive): TFunc<Boolean>;
var
  mAlive: TAtlasMutationAlive;
begin
  mAlive := AAlive;
  Result :=
    function: Boolean
    begin
      Result := mAlive.Cancelled or not mAlive.Alive;
    end;
end;

/// <summary>Rückruf der Antwort von atlas/coveredBy für die Mutanten AJobs, solange der Lauf lebt.</summary>
function ReachProc(ARun: TAtlasIdeMutationRun; AAlive: TAtlasMutationAlive; const AKeep: IInterface;
  const AJobs: TArray<TAtlasMutationJob>): TProc<string>;
var
  mRun: TAtlasIdeMutationRun;
  mAlive: TAtlasMutationAlive;
  mKeep: IInterface;
  mJobs: TArray<TAtlasMutationJob>;
begin
  mRun := ARun;
  mAlive := AAlive;
  mKeep := AKeep;
  mJobs := Copy(AJobs);
  Result :=
    procedure(AJson: string)
    begin
      if (mKeep <> nil) and mAlive.Alive then
      begin
        mRun.Reached(mJobs, AJson);
      end;
    end;
end;

/// <summary>Rückruf des Servers, solange der Lauf lebt.</summary>
function AnswerProc(ARun: TAtlasIdeMutationRun; AAlive: TAtlasMutationAlive;
  const AKeep: IInterface): TProc<string>;
var
  mRun: TAtlasIdeMutationRun;
  mAlive: TAtlasMutationAlive;
  mKeep: IInterface;
begin
  mRun := ARun;
  mAlive := AAlive;
  mKeep := AKeep;
  Result :=
    procedure(AJson: string)
    begin
      if (mKeep <> nil) and mAlive.Alive then
      begin
        mRun.Answered(AJson);
      end;
    end;
end;

{ TAtlasIdeMutationRun }

constructor TAtlasIdeMutationRun.Create(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests;
  AOutput: TAtlasIdeTestsOutput; const ANewRunner: TAtlasTestsRunnerFactory; const ABuild: TAtlasMutationBuildFunc;
  const ANewShadow: TAtlasIdeMutationShadowFactory);
begin
  inherited Create;
  FNewShadow := ANewShadow;
  FScope := AScope;
  FTests := ATests;
  FOutput := AOutput;
  FNewRunner := ANewRunner;
  FBuild := ABuild;
  FAlive := TAtlasMutationAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
  FResults := TAtlasMutationResults.Create;
  FThreads := TAtlasWorkerSlot.Create(HInstance);
  FFlow := TAtlasMutationFlow.Create;
  FFlow.OnNote := FlowNote;
  FFlow.OnEnded := FlowEnded;
  FCurrent := Self;
end;

destructor TAtlasIdeMutationRun.Destroy;
begin
  if FCurrent = Self then
  begin
    FCurrent := nil;
  end;
  FAlive.Alive := False;
  FAlive.Cancelled := True;
  // Der Prozessläufer sieht den Abbruch nach höchstens 10 ms und beendet die Test-EXE. Hängt der Thread trotzdem
  // (Prozess lässt sich nicht beenden), wartet die IDE nicht länger als die übliche Zeitgrenze; den Rest übernimmt
  // TAtlasOverdueThreads und wartet beim Abmelden des Moduls nach bzw. hält das Package fest.
  if FThreads <> nil then
  begin
    FThreads.Stop(TAtlasShutdown.cStopMs);
    FreeAndNil(FThreads);
  end;
  if FFlow <> nil then
  begin
    FFlow.Abandon;
    FreeAndNil(FFlow);
  end;
  FResults.Free;
  FAliveRef := nil;
  TAtlasTestsHost.InvalidateGutter;
  inherited Destroy;
end;

procedure TAtlasIdeMutationRun.ProjectChosen(const AProject: string);
var
  mOperators: TArray<string>;
begin
  if FState.Active or FTests.Busy then
  begin
    FOutput.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationBusy));
    Exit;
  end;
  if not TAtlasIdeFiles.ReadLines(FState.FileName, FState.Lines) then
  begin
    FOutput.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationNoUnit));
    Exit;
  end;
  FState.Original := AProject;
  FState.Target := TAtlasIdeTests.TargetOf(AProject, nil);
  LoadResults(FState.Target.Project);
  FState.Active := True;
  FAlive.Cancelled := False;
  Inc(FVersion);
  mOperators := TAtlasMutationPlan.OperatorsOf(TAtlasTestingSettings.Current.TestsMutationOperators);
  if not TAtlasTestsHost.RunServerCommandAsync(FScope, TAtlasFeature.Build, TAtlasMutationPlan.cCommand,
    TAtlasMutationPlan.RequestJson(TLspSessionJson.PathToUri(FState.FileName), mOperators), cServerTimeoutMs,
    AnswerProc(Self, FAlive, FAliveRef)) then
  begin
    FState.Active := False;
    FOutput.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationNoServer));
  end;
end;

procedure TAtlasIdeMutationRun.Answered(const AJson: string);
var
  mList: TAtlasMutantList;
  mUnit: string;
  mJobs: TArray<TAtlasMutationJob>;
begin
  mUnit := ExtractFileName(FState.FileName);
  if not TAtlasMutants.Parse(AJson, mList) then
  begin
    StopWith(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationServerFailed, [mUnit]));
    Exit;
  end;
  mJobs := TAtlasMutationPlan.Select(mList, FState.Scope, FState.Line, FState.FileName, FState.Lines, FResults);
  if Length(mJobs) = 0 then
  begin
    case FState.Scope of
      TAtlasMutationScope.Routine:
        StopWith(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationNoRoutine, [FState.Line + 1]));
      TAtlasMutationScope.Changed:
        StopWith(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationNothingChanged, [mUnit]));
    else
      StopWith(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationNoMutants, [mUnit]));
    end;
    Exit;
  end;
  AskReach(mJobs);
end;

procedure TAtlasIdeMutationRun.AskReach(const AJobs: TArray<TAtlasMutationJob>);
var
  mSettings: TAtlasTestingValues;
begin
  mSettings := TAtlasTestingSettings.Current;
  if not TAtlasMutationReaches.Filtering(mSettings.TestsMutationTests) then
  begin
    StartFlow(AJobs, nil);
    Exit;
  end;
  FOutput.Say(TAtlasMutationReachStrings.Text(TAtlasMutationReachTextId.Mapping));
  // Alle Tests, wenn der Server nicht fragbar ist: Der Lauf bleibt, was er war.
  if not TAtlasTestsHost.RunRequestAsync(FScope, TAtlasFeature.Build,
    TAtlasTestsServerRequest.Create(TAtlasCoveredBy.cMethod, TAtlasCoveredBy.Params(TLspSessionJson.PathToUri(
    FState.FileName), TAtlasTestsHost.CurrentText(FState.FileName), TAtlasMutationReaches.DepthOf(
    mSettings.TestsCoveredByDepth), True), cServerTimeoutMs, RequestCancelled(FAlive)),
    ReachProc(Self, FAlive, FAliveRef, AJobs)) then
  begin
    Reached(AJobs, '');
  end;
end;

procedure TAtlasIdeMutationRun.Reached(const AJobs: TArray<TAtlasMutationJob>; const AJson: string);
var
  mCovered: TAtlasCoveredUnit;
begin
  if FAlive.Cancelled then
  begin
    StopWith(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationCancelled, [0, Length(AJobs)]));
    Exit;
  end;
  if (AJson <> '') and TAtlasCoveredBy.FromJson(AJson, nil, mCovered) then
  begin
    StartFlow(AJobs, TAtlasMutationReaches.ForJobs(AJobs, mCovered, HitsOf(FState.FileName)));
    Exit;
  end;
  FOutput.Say(TAtlasMutationReachStrings.Text(TAtlasMutationReachTextId.MappingFailed));
  StartFlow(AJobs, nil);
end;

function TAtlasIdeMutationRun.NewShadowProject: IAtlasMutationShadowProject;
var
  mSetup: TAtlasIdeMutationShadowSetup;
begin
  mSetup := Default(TAtlasIdeMutationShadowSetup);
  mSetup.Original := FState.Original;
  mSetup.Target := FState.Target;
  mSetup.UnitFile := FState.FileName;
  mSetup.Build := FBuild;
  mSetup.NewRunner := FNewRunner;
  mSetup.Threads := FThreads;
  mSetup.Alive := FAlive;
  Result := nil;
  if Assigned(FNewShadow) then
  begin
    Result := FNewShadow(mSetup);
  end;
end;

procedure TAtlasIdeMutationRun.StartFlow(const AJobs: TArray<TAtlasMutationJob>;
  const AReaches: TArray<TAtlasMutationReach>);
var
  mSource: TAtlasMutationFlowSource;
begin
  mSource := Default(TAtlasMutationFlowSource);
  mSource.Jobs := AJobs;
  mSource.Lines := FState.Lines;
  mSource.Reaches := AReaches;
  FFlow.Start(NewShadowProject, mSource);
end;

/// <summary>Score der Zahlen ATotals für die Schlussmeldung.</summary>
function ScoreText(const ATotals: TAtlasMutationTotals): string;
begin
  Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationNoScore);
  if ATotals.Score >= 0 then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationScore, [ATotals.Score]);
  end;
end;

/// <summary>Zeile nach „Mutation: n Mutanten …“: der Lauf ohne Mutation folgt (ABaseline), sonst ist nichts zu
/// bauen (#2399).</summary>
function StartedHint(ABaseline: Boolean): string;
begin
  if ABaseline then
  begin
    Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationBaseline);
  end
  else
  begin
    Result := TAtlasMutationReachStrings.Text(TAtlasMutationReachTextId.NothingToBuild);
  end;
end;

/// <summary>Zeile des Ausgangs ANote von AJob: mit der Zahl der gelaufenen Tests (#2399), ohne sie wie bisher.
/// </summary>
function OutcomeText(const ANote: TAtlasMutationNote; const AJob: TAtlasMutationJob): string;
var
  mStatus: string;
begin
  mStatus := TAtlasIdeMutationRun.StatusText(ANote.Status, ANote.By);
  Result := TAtlasMutationReachStrings.OutcomeLine(ANote, AJob, mStatus);
  if Result = '' then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationOutcome, [ANote.Position + 1, ANote.Total,
      AJob.Routine.Name, AJob.Mutant.Line, AJob.Mutant.Original, AJob.Mutant.Replacement, mStatus]);
  end;
end;

/// <summary>Schlusszeile: mit Mutanten ohne Abdeckung (#2399), sonst wie bisher.</summary>
function FinishedText(const ANote: TAtlasMutationNote; const AUnit: string): string;
begin
  if ANote.Totals.NoCoverage > 0 then
  begin
    Result := TAtlasMutationReachStrings.FinishedLine(ANote, AUnit, ScoreText(ANote.Totals));
    Exit;
  end;
  Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationFinished, [AUnit,
    ANote.Totals.Killed + ANote.Totals.TimedOut, ANote.Totals.Survived,
    ANote.Totals.BuildFailed + ANote.Totals.Invalid, ScoreText(ANote.Totals)]);
end;

/// <summary>Text der Meldung ANote zum Mutanten AJob; Unit AUnit, Testprojekt mit Ziel ATarget.</summary>
function NoteText(const ANote: TAtlasMutationNote; const AJob: TAtlasMutationJob; const AUnit: string;
  const ATarget: TAtlasTestTarget): string;
begin
  case ANote.Kind of
    TAtlasMutationNoteKind.Started:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationStarted, [ANote.Total, AUnit,
        ProjectName(ATarget.Project), ATarget.Configuration, ATarget.Platform]);
    TAtlasMutationNoteKind.WriteFailed:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationShadowFailed, [AUnit, ANote.Text]);
    TAtlasMutationNoteKind.BuildRefused:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationBuildRefused, [ANote.Shadow, ANote.Text]);
    TAtlasMutationNoteKind.NoExecutable:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationNoExe, [ANote.Shadow]);
    TAtlasMutationNoteKind.BaselineFailed:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationBaselineFailed, [ProjectName(ATarget.Project),
        TAtlasIdeMutationRun.StatusText(ANote.Status, ANote.By)]);
    TAtlasMutationNoteKind.Outcome:
      Result := OutcomeText(ANote, AJob);
    TAtlasMutationNoteKind.Survivor:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationSurvivor, [AJob.Routine.Name, AJob.Mutant.Line,
        AJob.Mutant.Original, AJob.Mutant.Replacement, AJob.Mutant.OperatorId]);
    TAtlasMutationNoteKind.Cancelled:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationCancelled, [ANote.Done, ANote.Total]);
    TAtlasMutationNoteKind.Finished:
      Result := FinishedText(ANote, AUnit);
    TAtlasMutationNoteKind.NotStarted:
      // Text: Fehler, wenn schon der Start der Test-EXE warf.
      Result := Trim(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationTestsNotStarted, [ANote.Shadow]) + ' ' +
        ANote.Text);
    TAtlasMutationNoteKind.CloseFailed:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationShadowNotClosed, [ANote.Shadow, ANote.Text]);
  else
    // OpenFailed: Der Grund ist schon der Text.
    Result := ANote.Text;
  end;
end;

procedure TAtlasIdeMutationRun.FlowNote(const ANote: TAtlasMutationNote);
var
  mJob: TAtlasMutationJob;
  mText: string;
begin
  mJob := Default(TAtlasMutationJob);
  if (ANote.Position >= 0) and (ANote.Position < Length(FFlow.Jobs)) then
  begin
    mJob := FFlow.Jobs[ANote.Position];
  end;
  mText := NoteText(ANote, mJob, ExtractFileName(FState.FileName), FState.Target);
  if ANote.Kind = TAtlasMutationNoteKind.Survivor then
  begin
    FOutput.Jump(FState.FileName, mText, mJob.Mutant.Line - 1, mJob.Mutant.Character - 1);
    Exit;
  end;
  FOutput.Say(mText);
  if ANote.Kind = TAtlasMutationNoteKind.Started then
  begin
    FOutput.Say(StartedHint(ANote.Baseline));
  end
  else if ANote.Kind = TAtlasMutationNoteKind.Finished then
  begin
    mText := TAtlasMutationReachStrings.SavingLine(ANote);
    if mText <> '' then
    begin
      FOutput.Say(mText);
    end;
  end;
end;

procedure TAtlasIdeMutationRun.FlowEnded(AEnd: TAtlasMutationEnd);
begin
  if AEnd = TAtlasMutationEnd.Stopped then
  begin
    FState := Default(TState);
    Inc(FVersion);
    Exit;
  end;
  Remember;
  SaveResults;
  FOutput.ShowView;
  FState := Default(TState);
  Inc(FVersion);
  TAtlasTestsHost.InvalidateGutter;
end;

procedure TAtlasIdeMutationRun.StopWith(const AText: string);
begin
  FOutput.Say(AText);
  FState := Default(TState);
  Inc(FVersion);
end;

procedure TAtlasIdeMutationRun.Start(AScope: TAtlasMutationScope);
var
  mFileName: string;
  mLine: Integer;
begin
  if FState.Active or FTests.Busy then
  begin
    FOutput.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationBusy));
    Exit;
  end;
  if not TAtlasGutterTarget.TopUnit(mFileName, mLine) then
  begin
    FOutput.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationNoUnit));
    Exit;
  end;
  StartAt(AScope, mFileName, mLine);
end;

procedure TAtlasIdeMutationRun.StartAt(AScope: TAtlasMutationScope; const AFileName: string; ALine: Integer);
begin
  if FState.Active or FTests.Busy then
  begin
    FOutput.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationBusy));
    Exit;
  end;
  if not TAtlasTestsHost.ServerReady then
  begin
    FOutput.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationNoServer));
    Exit;
  end;
  FState := Default(TState);
  FState.Scope := AScope;
  FState.FileName := AFileName;
  FState.Line := ALine;
  FTests.ResolveProject(AFileName, ChosenProc(Self, FAlive, FAliveRef));
end;

procedure TAtlasIdeMutationRun.Remember;
var
  mIndex: Integer;
  mResult: TAtlasMutationRoutineResult;
  mComplete: Boolean;
  mJobs: TArray<TAtlasMutationJob>;
begin
  mJobs := FFlow.Jobs;
  for mIndex := 0 to High(mJobs) do
  begin
    if not TAtlasMutationSteps.FirstOfRoutine(mJobs, mIndex) then
    begin
      Continue;
    end;
    mResult := TAtlasMutationSteps.RoutineResult(mJobs, FFlow.Outcomes, mIndex, FFlow.DoneCount, mComplete);
    mResult.FileName := FState.FileName;
    mResult.Body := TAtlasMutants.RoutineBody(FState.Lines, mJobs[mIndex].Routine);
    mResult.AtUtc := TTimeZone.Local.ToUniversalTime(Now);
    // Abgebrochen: nur ganz geprüfte Routinen gelten, sonst fehlten „geänderten Methoden“ Mutanten.
    if mComplete then
    begin
      FResults.Put(mResult);
    end;
  end;
end;

procedure TAtlasIdeMutationRun.Cancel;
begin
  if FState.Active then
  begin
    FAlive.Cancelled := True;
    FFlow.Cancel;
  end;
end;

function TAtlasIdeMutationRun.Running: Boolean;
begin
  Result := FState.Active;
end;

function ResultsFileOf(const AProject: string): string;
begin
  Result := TPath.Combine(TAtlasMutationShadows.DataFolderOf(AProject), TAtlasMutationResults.cFileName);
end;

procedure TAtlasIdeMutationRun.LoadResults(const AProject: string);
var
  mFile: string;
begin
  if SameText(AProject, FResultsProject) then
  begin
    Exit;
  end;
  FResultsProject := AProject;
  FResults.Forget('');
  mFile := ResultsFileOf(AProject);
  if FileExists(mFile) then
  begin
    try
      FResults.LoadJson(TAtlasTextFile.LoadText(mFile));
    except
      on E: Exception do
      begin
        if not TAtlasTextFile.IsReadError(E) then
        begin
          raise;
        end;
        FResults.Forget('');
      end;
    end;
  end;
  Inc(FVersion);
end;

procedure TAtlasIdeMutationRun.SaveResults;
var
  mFile: string;
begin
  if FResultsProject = '' then
  begin
    Exit;
  end;
  mFile := ResultsFileOf(FResultsProject);
  try
    ForceDirectories(ExtractFileDir(mFile));
    // UTF-8 ohne BOM wie im Format beschrieben.
    TFile.WriteAllBytes(mFile, TEncoding.UTF8.GetBytes(FResults.ToJson(FResultsProject)));
  except
    on E: Exception do
      FOutput.Say(E.Message);
  end;
end;

function TAtlasIdeMutationRun.MarksOf(const AFileName: string;
  const ALines: TArray<string>): TArray<TAtlasMutationLineMark>;
var
  mProject: string;
begin
  // Ohne Lauf seit dem Start: die Ergebnisse des aktiven Testprojekts.
  if FResultsProject = '' then
  begin
    mProject := TAtlasIdeFiles.ActiveProjectFile;
    if TAtlasIdeTestProjects.IsTestProject(mProject) then
    begin
      LoadResults(mProject);
    end;
  end;
  Result := FResults.MarksOf(AFileName, ALines);
end;

class function TAtlasIdeMutationRun.StatusText(AStatus: TAtlasMutationStatus; const ABy: string): string;
begin
  case AStatus of
    TAtlasMutationStatus.Killed:
      case TAtlasMutationSteps.KilledText(ABy) of
        // Ohne Bericht: der Exitcode (Absturz).
        TAtlasMutationKilledText.ExitCode:
          Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationStatusKilledExit, [ABy]);
        TAtlasMutationKilledText.ByTest:
          Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationStatusKilledBy, [ABy]);
      else
        Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationStatusKilled);
      end;
    TAtlasMutationStatus.Survived:
      Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationStatusSurvived);
    TAtlasMutationStatus.TimedOut:
      Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationStatusTimedOut);
    TAtlasMutationStatus.BuildFailed:
      Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationStatusBuildFailed);
    TAtlasMutationStatus.NoCoverage:
      Result := TAtlasMutationReachStrings.Text(TAtlasMutationReachTextId.StatusNoCoverage);
  else
    Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.MutationStatusInvalid);
  end;
end;

end.
