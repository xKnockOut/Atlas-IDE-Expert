/// <summary>Ablauf des Mutationslaufs ohne VCL: erst unverändert, dann je Mutant schreiben, bauen, ausführen,
/// bewerten.</summary>
/// <remarks>
/// Ablauf des Mutationslaufs (#1460) ohne VCL und Open Tools API:
/// - Erst laufen die Tests gegen die unveränderte Kopie (sonst ist jedes
///   Ergebnis wertlos), dann je Mutant: Kopie schreiben, Schattenprojekt bauen,
///   Test-EXE ausführen, Ausgang festhalten.
/// - Öffnen, Schreiben, Bauen, Ausführen und Schließen des Schattenprojekts
///   übernimmt IAtlasMutationShadowProject (Atlas.IDE.Tests.Testing.Contract): in der
///   IDE das echte Schattenprojekt, in den Tests eine Fälschung.
/// - Ein Ende mitten im Lauf (Kopie nicht schreibbar, Build abgelehnt, keine
///   oder nicht startbare Test-EXE) behält wie „Abbrechen“ alles bis dahin
///   Bewertete: Grund, Überlebende, Schlusszeile, Ende Cancelled. Nur vor dem
///   ersten Mutanten (Öffnen, Lauf ohne Mutation) endet er mit Stopped.
/// - Wirft das Schattenprojekt beim Öffnen, Schreiben, Bauen oder Starten der
///   Test-EXE, endet der Lauf genauso mit dem Fehlertext (OpenFailed,
///   WriteFailed, BuildRefused, NotStarted); er bleibt nie als aktiv stehen.
/// - Eine Test-EXE, die nicht gestartet ist, sagt nichts über den Mutanten;
///   sie zählt nie als „erkannt“, sondern beendet den Lauf.
/// - Was zu melden ist, geht als TAtlasMutationNote an OnNote (den Text macht
///   der Aufrufer), das Ende an OnEnded. Bei Finished und Cancelled stehen
///   Jobs, Outcomes und DoneCount in beiden noch bereit (Ergebnisse merken).
/// - Rückrufe des Schattenprojekts zählen nur für den Lauf, der sie angestoßen
///   hat; spätere (nach Abbruch oder Ende) verfallen.
/// - Je Mutant nur die Tests, die seine Routine erreichen (#2399, Source.Reaches
///   aus Atlas.IDE.Tests.Testing.Internals.MutationReach): Die Test-EXE bekommt sie als
///   Filter; erreicht keiner die Routine, wird der Mutant weder geschrieben noch
///   gebaut, sondern gleich als „ohne Abdeckung“ geführt. Der Lauf ohne Mutation
///   nimmt immer alle Tests; ist kein Mutant zu bauen, entfällt er mit dem
///   Schattenprojekt. Die Meldung am Ende nennt die geschätzte gesparte Zeit.
/// Nur im Hauptthread verwenden; das Schattenprojekt ruft dort zurück.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.MutationFlow;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tests.Testing.Contract,
  Atlas.IDE.Tests.Testing.Internals.MutationResults,
  Atlas.IDE.Tests.Testing.Internals.MutationPlan,
  Atlas.IDE.Tests.Testing.Internals.MutationReach;

type
  TAtlasMutationRunStates = class
  public
    /// <summary>Zustand der Test-EXE aus dem Ergebnis des Prozessläufers: fehlende oder nicht startbare EXE
    /// (ToolMissing, Failed mit Exitcode -1) und jede Ablehnung ohne Prozess gelten als NotStarted.</summary>
    class function FromRunner(AOutcome: TAtlasVcsOutcome; AExitCode: Integer): TAtlasMutationRunState; static;
  end;

  /// <summary>Was geprüft wird.</summary>
  TAtlasMutationFlowSource = record
    Jobs: TArray<TAtlasMutationJob>;
    /// <summary>Text der Unit ohne Mutation.</summary>
    Lines: TArray<string>;
    /// <summary>Welche Tests je Job nötig sind (#2399); fehlende Einträge heißen: alle Tests.</summary>
    Reaches: TArray<TAtlasMutationReach>;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Finished: alle Mutanten geprüft; Cancelled: abgebrochen; Stopped: mit Fehlermeldung beendet.</summary>
  TAtlasMutationEnd = (Finished, Cancelled, Stopped);
  /// <summary>Started: Schattenprojekt offen, Lauf ohne Mutation folgt. OpenFailed: Text = Grund. WriteFailed: Text =
  /// Fehler beim Schreiben der Kopie. BuildRefused: Text = Grund. NoExecutable: gebaut, aber keine Test-EXE.
  /// NotStarted: Test-EXE ließ sich nicht starten. BaselineFailed: Lauf ohne Mutation nicht grün (Status, By).
  /// Outcome: Ausgang des Mutanten Position (Tests, Fixtures, Filter: welche Tests liefen). Survivor: Mutant Position
  /// überlebt (am Ende). Cancelled: abgebrochen nach Done von Total. Finished: Totals, SavedMs, ElapsedMs.
  /// CloseFailed: Text = Fehler beim Schließen.</summary>
  TAtlasMutationNoteKind = (Started, OpenFailed, WriteFailed, BuildRefused, NoExecutable, NotStarted, BaselineFailed,
    Outcome, Survivor, Cancelled, Finished, CloseFailed);
  {$SCOPEDENUMS OFF}

  /// <summary>Eine Meldung des Ablaufs; nur die Felder ihrer Art sind gesetzt.</summary>
  TAtlasMutationNote = record
    Kind: TAtlasMutationNoteKind;
    Text: string;
    /// <summary>Name des Schattenprojekts.</summary>
    Shadow: string;
    Status: TAtlasMutationStatus;
    By: string;
    /// <summary>Index in Jobs.</summary>
    Position: Integer;
    Done: Integer;
    Total: Integer;
    Totals: TAtlasMutationTotals;
    /// <summary>Started: Der Lauf ohne Mutation folgt (False: kein Mutant ist zu bauen).</summary>
    Baseline: Boolean;
    /// <summary>Outcome: Zahl der gelaufenen Tests laut Bericht (-1 unbekannt, auch ohne Lauf) und ihrer Fixtures
    /// (nur bei ausgewählten Tests); Filter sagt, wie die Tests bestimmt wurden.</summary>
    Tests: Integer;
    Fixtures: Integer;
    Filter: TAtlasMutationReachKind;
    /// <summary>Finished/Cancelled: geschätzte gesparte Zeit und Dauer des Laufs in Millisekunden.</summary>
    SavedMs: Integer;
    ElapsedMs: Integer;
    /// <summary>Finished/Cancelled: Mutanten, die nur mit den erreichenden Tests liefen.</summary>
    Filtered: Integer;
  end;

  TAtlasMutationNoted = reference to procedure(const ANote: TAtlasMutationNote);
  TAtlasMutationEnded = reference to procedure(AEnd: TAtlasMutationEnd);

  TAtlasMutationFlow = class
  private
    FProject: IAtlasMutationShadowProject;
    FSource: TAtlasMutationFlowSource;
    FOutcomes: TArray<TAtlasMutationOutcome>;
    /// <summary>-1 = Lauf ohne Mutation, sonst Index in Jobs.</summary>
    FPosition: Integer;
    FStartedAt: UInt64;
    /// <summary>Zeiten und Zahl der Tests des Laufs, daraus die geschätzte gesparte Zeit.</summary>
    FSavings: TAtlasMutationSavings;
    /// <summary>Das Schattenprojekt wurde geöffnet (versucht): nur dann schließen.</summary>
    FOpened: Boolean;
    FActive: Boolean;
    FCancelled: Boolean;
    /// <summary>Zählt die Läufe; Rückrufe eines früheren verfallen.</summary>
    FRun: Integer;
    FOnNote: TAtlasMutationNoted;
    FOnEnded: TAtlasMutationEnded;
    /// <summary>Hinweis ANote mit Gesamtzahl und Schattenprojekt an OnNote melden.</summary>
    procedure Note(const ANote: TAtlasMutationNote);
    /// <summary>Hinweis der Art AKind mit AText melden.</summary>
    procedure NoteText(AKind: TAtlasMutationNoteKind; const AText: string);
    /// <summary>Schattenprojekt öffnen; scheitert das, ist der Lauf beendet (False).</summary>
    function OpenShadow: Boolean;
    /// <summary>Schattenprojekt schließen, wenn es offen ist.</summary>
    procedure CloseProject;
    /// <summary>Nächsten Schritt ausführen: Mutant schreiben und bauen; bei Abbruch oder ohne Mutant den Lauf
    /// beenden.</summary>
    procedure Step;
    /// <summary>Stand ALines ins Schattenprojekt schreiben; False, wenn das scheiterte (Lauf dann beendet).</summary>
    function WriteMutant(const ALines: TArray<string>): Boolean;
    /// <summary>Schattenprojekt bauen; lehnt es ab oder wirft es, endet der Lauf.</summary>
    procedure BuildMutant;
    /// <summary>Test-EXE AExecutable zum Lauf ARun starten; wirft das, endet der Lauf.</summary>
    procedure RunTests(ARun: Integer; const AExecutable: string);
    /// <summary>Ausgang AStatus (erkannt durch ABy) des aktuellen Schritts festhalten und melden.</summary>
    procedure Rate(AStatus: TAtlasMutationStatus; const ABy: string);
    /// <summary>Hat der Mutant FPosition keinen Test, der ihn erreicht? Dann ist er bewertet (ohne Abdeckung).
    /// </summary>
    function SkipUncovered: Boolean;
    /// <summary>Zum nächsten Mutanten gehen; Mutanten ohne Abdeckung überspringen.</summary>
    procedure Advance;
    /// <summary>Lauf beenden: Schattenprojekt schließen und das Ende melden; ACancelled: abgebrochen.</summary>
    procedure Finish(ACancelled: Boolean);
    /// <summary>Lauf mit Hinweis der Art AKind und AText beenden.</summary>
    procedure StopWith(AKind: TAtlasMutationNoteKind; const AText: string);
    /// <summary>Lauf ARun wegen eines Fehlers beenden; False, wenn er schon vorbei ist.</summary>
    function StopOnError(ARun: Integer; AKind: TAtlasMutationNoteKind; const AText: string): Boolean;
    /// <summary>Lauf als beendet markieren, späte Rückrufe verfallen lassen und AEnd an OnEnded melden.</summary>
    procedure Ended(AEnd: TAtlasMutationEnd);
    /// <summary>Zustand des Laufs vergessen.</summary>
    procedure Clear;
    /// <summary>Anzahl der erledigten Mutanten.</summary>
    function Done: Integer;
  public
    /// <summary>Lauf über ASource mit dem Schattenprojekt AProject; ohne Jobs nichts.</summary>
    procedure Start(const AProject: IAtlasMutationShadowProject; const ASource: TAtlasMutationFlowSource);
    /// <summary>Nach dem aktuellen Schritt beenden.</summary>
    procedure Cancel;
    /// <summary>Ohne OnEnded schließen (Entladen).</summary>
    procedure Abandon;
    /// <summary>Rückrufe des Schattenprojekts zum Lauf ARun.</summary>
    procedure Built(ARun: Integer; ASucceeded: Boolean; const AExecutable, AError: string);
    /// <summary>Ende ARun der Test-EXE mit Zustand AState, Exitcode und Bericht AXml auswerten; veraltete Läufe
    /// verfallen.</summary>
    procedure Ran(ARun: Integer; AState: TAtlasMutationRunState; AExitCode: Integer; const AXml: string);
    /// <summary>Läuft ein Mutationslauf?</summary>
    property Active: Boolean read FActive;
    /// <summary>Mutanten des Laufs.</summary>
    property Jobs: TArray<TAtlasMutationJob> read FSource.Jobs;
    /// <summary>Ausgänge der bisher geprüften Mutanten.</summary>
    property Outcomes: TArray<TAtlasMutationOutcome> read FOutcomes;
    /// <summary>Anzahl fertig geprüfter Mutanten.</summary>
    property DoneCount: Integer read Done;
    /// <summary>Hinweis zum Fortschritt.</summary>
    property OnNote: TAtlasMutationNoted read FOnNote write FOnNote;
    /// <summary>Ende des Laufs.</summary>
    property OnEnded: TAtlasMutationEnded read FOnEnded write FOnEnded;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Tests.Testing.Internals.Mutants;

/// <summary>Rückruf des Builds an AFlow für den Lauf ARun; eigene Routine: fängt nur, was sie braucht.</summary>
function BuiltProc(AFlow: TAtlasMutationFlow; ARun: Integer): TAtlasMutationBuilt;
var
  mFlow: TAtlasMutationFlow;
  mRun: Integer;
begin
  mFlow := AFlow;
  mRun := ARun;
  Result :=
    procedure(ASucceeded: Boolean; const AExecutable, AError: string)
    begin
      mFlow.Built(mRun, ASucceeded, AExecutable, AError);
    end;
end;

/// <summary>Rückruf der Test-EXE an AFlow für den Lauf ARun.</summary>
function RanProc(AFlow: TAtlasMutationFlow; ARun: Integer): TAtlasMutationRan;
var
  mFlow: TAtlasMutationFlow;
  mRun: Integer;
begin
  mFlow := AFlow;
  mRun := ARun;
  Result :=
    procedure(AState: TAtlasMutationRunState; AExitCode: Integer; const AXml: string)
    begin
      mFlow.Ran(mRun, AState, AExitCode, AXml);
    end;
end;

{ TAtlasMutationRunStates }

class function TAtlasMutationRunStates.FromRunner(AOutcome: TAtlasVcsOutcome;
  AExitCode: Integer): TAtlasMutationRunState;
begin
  case AOutcome of
    TAtlasVcsOutcome.Ok:
      Result := TAtlasMutationRunState.Completed;
    // Failed mit echtem Exitcode: gelaufen, aber zu viel Ausgabe; -1: Pipes oder Start gescheitert.
    TAtlasVcsOutcome.Failed:
      if AExitCode = -1 then
      begin
        Result := TAtlasMutationRunState.NotStarted;
      end
      else
      begin
        Result := TAtlasMutationRunState.Completed;
      end;
    TAtlasVcsOutcome.Cancelled:
      Result := TAtlasMutationRunState.Cancelled;
    TAtlasVcsOutcome.TimedOut:
      Result := TAtlasMutationRunState.TimedOut;
  else
    // ToolMissing, MainThread und alles, was keinen Prozess gestartet hat.
    Result := TAtlasMutationRunState.NotStarted;
  end;
end;

/// <summary>Leere Meldung der Art AKind.</summary>
function NoteOf(AKind: TAtlasMutationNoteKind): TAtlasMutationNote;
begin
  Result := Default(TAtlasMutationNote);
  Result.Kind := AKind;
end;

/// <summary>Meldung „Started“; ABaseline: Der Lauf ohne Mutation folgt.</summary>
function StartedNote(ABaseline: Boolean): TAtlasMutationNote;
begin
  Result := NoteOf(TAtlasMutationNoteKind.Started);
  Result.Baseline := ABaseline;
end;

{ TAtlasMutationFlow }

procedure TAtlasMutationFlow.Note(const ANote: TAtlasMutationNote);
var
  mNote: TAtlasMutationNote;
begin
  mNote := ANote;
  mNote.Total := Length(FSource.Jobs);
  if FProject <> nil then
  begin
    mNote.Shadow := FProject.Name;
  end;
  if Assigned(FOnNote) then
  begin
    FOnNote(mNote);
  end;
end;

procedure TAtlasMutationFlow.NoteText(AKind: TAtlasMutationNoteKind; const AText: string);
var
  mNote: TAtlasMutationNote;
begin
  mNote := NoteOf(AKind);
  mNote.Text := AText;
  Note(mNote);
end;

procedure TAtlasMutationFlow.CloseProject;
begin
  if not FOpened then
  begin
    Exit;
  end;
  try
    FProject.Close;
  except
    on E: Exception do
      NoteText(TAtlasMutationNoteKind.CloseFailed, E.Message);
  end;
end;

function TAtlasMutationFlow.OpenShadow: Boolean;
var
  mProject: IAtlasMutationShadowProject;
  mProblem: string;
  mRun: Integer;
begin
  // Eigene Referenz: Antwortet das Schattenprojekt sofort, kann der Lauf darin enden und FProject freigeben.
  mProject := FProject;
  mRun := FRun;
  FOpened := True;
  Result := False;
  try
    Result := mProject.Open(mProblem);
  except
    on E: Exception do
    begin
      if not StopOnError(mRun, TAtlasMutationNoteKind.OpenFailed, E.Message) then
      begin
        raise;
      end;
      Exit;
    end;
  end;
  if not Result then
  begin
    StopWith(TAtlasMutationNoteKind.OpenFailed, mProblem);
  end;
end;

procedure TAtlasMutationFlow.Start(const AProject: IAtlasMutationShadowProject;
  const ASource: TAtlasMutationFlowSource);
begin
  if FActive or (Length(ASource.Jobs) = 0) then
  begin
    Exit;
  end;
  Inc(FRun);
  FProject := AProject;
  FSource := ASource;
  FOutcomes := nil;
  SetLength(FOutcomes, Length(FSource.Jobs));
  FPosition := -1;
  FCancelled := False;
  FActive := True;
  FOpened := False;
  FSavings.Restart(TAtlasTicks.Now);
  // Ohne einen Mutanten, der Tests braucht, gibt es nichts zu bauen: weder Schattenprojekt noch Lauf ohne Mutation.
  if TAtlasMutationReaches.NeedsNoTest(FSource.Reaches, Length(FSource.Jobs)) then
  begin
    Note(StartedNote(False));
    Advance;
  end
  else if OpenShadow then
  begin
    Note(StartedNote(True));
    Step;
  end;
end;

procedure TAtlasMutationFlow.Step;
var
  mLines: TArray<string>;
begin
  if FCancelled then
  begin
    Finish(True);
    Exit;
  end;
  mLines := FSource.Lines;
  FSavings.NextStep;
  if (FPosition >= 0) and not TAtlasMutants.Apply(FSource.Lines, FSource.Jobs[FPosition].Mutant, mLines) then
  begin
    Rate(TAtlasMutationStatus.Invalid, '');
    Exit;
  end;
  if WriteMutant(mLines) then
  begin
    BuildMutant;
  end;
end;

function TAtlasMutationFlow.WriteMutant(const ALines: TArray<string>): Boolean;
var
  mProject: IAtlasMutationShadowProject;
  mRun: Integer;
begin
  // Eigene Referenz: Endet der Lauf im Aufruf, kann er FProject freigeben.
  mProject := FProject;
  mRun := FRun;
  Result := False;
  try
    mProject.Write(ALines);
    Result := True;
  except
    on E: Exception do
    begin
      if not StopOnError(mRun, TAtlasMutationNoteKind.WriteFailed, E.Message) then
      begin
        raise;
      end;
    end;
  end;
end;

procedure TAtlasMutationFlow.BuildMutant;
var
  mProject: IAtlasMutationShadowProject;
  mReason: string;
  mBuilds: Boolean;
  mRun: Integer;
begin
  mProject := FProject;
  mRun := FRun;
  FStartedAt := TAtlasTicks.Now;
  // Wirft der Bau, beendet StopOnError den Lauf schon; dann nicht noch einmal über StopWith.
  mBuilds := True;
  try
    mBuilds := mProject.Build(BuiltProc(Self, FRun), mReason);
  except
    on E: Exception do
    begin
      if not StopOnError(mRun, TAtlasMutationNoteKind.BuildRefused, E.Message) then
      begin
        raise;
      end;
    end;
  end;
  if not mBuilds then
  begin
    StopWith(TAtlasMutationNoteKind.BuildRefused, mReason);
  end;
end;

procedure TAtlasMutationFlow.Built(ARun: Integer; ASucceeded: Boolean; const AExecutable, AError: string);
begin
  if not FActive or (ARun <> FRun) then
  begin
    Exit;
  end;
  if AError <> '' then
  begin
    StopWith(TAtlasMutationNoteKind.BuildRefused, AError);
    Exit;
  end;
  if not ASucceeded then
  begin
    Rate(TAtlasMutationStatus.BuildFailed, '');
    Exit;
  end;
  if AExecutable = '' then
  begin
    StopWith(TAtlasMutationNoteKind.NoExecutable, '');
  end
  else
  begin
    RunTests(ARun, AExecutable);
  end;
end;

procedure TAtlasMutationFlow.RunTests(ARun: Integer; const AExecutable: string);
var
  mProject: IAtlasMutationShadowProject;
begin
  mProject := FProject;
  FSavings.RunStartedAt := TAtlasTicks.Now;
  try
    mProject.Run(AExecutable, TAtlasMutationReaches.NamesOf(FSource.Reaches, FPosition), RanProc(Self, ARun));
  except
    on E: Exception do
    begin
      if not StopOnError(ARun, TAtlasMutationNoteKind.NotStarted, E.Message) then
      begin
        raise;
      end;
    end;
  end;
end;

procedure TAtlasMutationFlow.Ran(ARun: Integer; AState: TAtlasMutationRunState; AExitCode: Integer;
  const AXml: string);
var
  mBy: string;
  mStatus: TAtlasMutationStatus;
begin
  if not FActive or (ARun <> FRun) then
  begin
    Exit;
  end;
  if AState = TAtlasMutationRunState.Cancelled then
  begin
    Finish(True);
    Exit;
  end;
  // Nicht gestartet ist nicht „erkannt“: Der Exitcode -1 stammt dann vom Läufer, nicht von den Tests.
  if AState = TAtlasMutationRunState.NotStarted then
  begin
    StopWith(TAtlasMutationNoteKind.NotStarted, '');
    Exit;
  end;
  FSavings.RunMs := Integer(TAtlasTicks.SinceMs(FSavings.RunStartedAt));
  FSavings.TestsRun := TAtlasMutationPlan.TestsIn(AXml);
  mStatus := TAtlasMutationPlan.StatusOf(AState = TAtlasMutationRunState.TimedOut, AExitCode, AXml, mBy);
  Rate(mStatus, mBy);
end;

procedure TAtlasMutationFlow.Rate(AStatus: TAtlasMutationStatus; const ABy: string);
var
  mNote: TAtlasMutationNote;
begin
  mNote := Default(TAtlasMutationNote);
  mNote.Status := AStatus;
  mNote.By := ABy;
  mNote.Position := FPosition;
  // Rot, nicht gebaut oder nicht bewertbar schon ohne Mutation: Jeder Mutant wäre „erkannt“.
  if TAtlasMutationSteps.BaselineFailed(FPosition, AStatus) then
  begin
    mNote.Kind := TAtlasMutationNoteKind.BaselineFailed;
    Note(mNote);
    StopWith(TAtlasMutationNoteKind.BaselineFailed, '');
    Exit;
  end;
  FSavings.Account(FPosition, TAtlasMutationReaches.At(FSource.Reaches, FPosition).Kind,
    Integer(TAtlasTicks.SinceMs(FStartedAt)));
  if FPosition >= 0 then
  begin
    FOutcomes[FPosition] := TAtlasMutationSteps.OutcomeOf(FSource.Jobs[FPosition], AStatus, ABy,
      Integer(TAtlasTicks.SinceMs(FStartedAt)));
    mNote.Kind := TAtlasMutationNoteKind.Outcome;
    mNote.Tests := FSavings.TestsRun;
    mNote.Fixtures := TAtlasMutationReaches.At(FSource.Reaches, FPosition).Fixtures;
    mNote.Filter := TAtlasMutationReaches.At(FSource.Reaches, FPosition).Kind;
    Note(mNote);
  end;
  Advance;
end;

function TAtlasMutationFlow.SkipUncovered: Boolean;
var
  mNote: TAtlasMutationNote;
begin
  Result := not FCancelled and (FPosition <= High(FSource.Jobs)) and
    (TAtlasMutationReaches.At(FSource.Reaches, FPosition).Kind = TAtlasMutationReachKind.None);
  if not Result then
  begin
    Exit;
  end;
  FSavings.NextStep;
  FOutcomes[FPosition] := TAtlasMutationSteps.OutcomeOf(FSource.Jobs[FPosition], TAtlasMutationStatus.NoCoverage,
    '', 0);
  FSavings.Account(FPosition, TAtlasMutationReachKind.None, 0);
  mNote := NoteOf(TAtlasMutationNoteKind.Outcome);
  mNote.Status := TAtlasMutationStatus.NoCoverage;
  mNote.Position := FPosition;
  mNote.Tests := -1;
  mNote.Filter := TAtlasMutationReachKind.None;
  Note(mNote);
end;

procedure TAtlasMutationFlow.Advance;
begin
  Inc(FPosition);
  while SkipUncovered do
  begin
    Inc(FPosition);
  end;
  if FPosition > High(FSource.Jobs) then
  begin
    Finish(False);
    Exit;
  end;
  Step;
end;

procedure TAtlasMutationFlow.Finish(ACancelled: Boolean);
var
  mNote: TAtlasMutationNote;
  mIndex: Integer;
begin
  if not FActive then
  begin
    Exit;
  end;
  CloseProject;
  for mIndex in TAtlasMutationSteps.Survivors(FOutcomes, Done) do
  begin
    mNote := NoteOf(TAtlasMutationNoteKind.Survivor);
    mNote.Position := mIndex;
    Note(mNote);
  end;
  if ACancelled then
  begin
    mNote := NoteOf(TAtlasMutationNoteKind.Cancelled);
    mNote.Done := Done;
    Note(mNote);
  end;
  mNote := NoteOf(TAtlasMutationNoteKind.Finished);
  mNote.Done := Done;
  mNote.Totals := TAtlasMutationSteps.Totals(FOutcomes, Done);
  mNote.SavedMs := FSavings.SavedMs;
  mNote.ElapsedMs := Integer(TAtlasTicks.SinceMs(FSavings.BeganAt));
  mNote.Filtered := TAtlasMutationReaches.CountOf(Copy(FSource.Reaches, 0, Done), TAtlasMutationReachKind.Tests);
  Note(mNote);
  if ACancelled then
  begin
    Ended(TAtlasMutationEnd.Cancelled);
  end
  else
  begin
    Ended(TAtlasMutationEnd.Finished);
  end;
end;

procedure TAtlasMutationFlow.StopWith(AKind: TAtlasMutationNoteKind; const AText: string);
begin
  // BaselineFailed hat Rate schon gemeldet.
  if AKind <> TAtlasMutationNoteKind.BaselineFailed then
  begin
    NoteText(AKind, AText);
  end;
  // Mitten im Lauf (nach dem Lauf ohne Mutation): Was bis hierher bewertet ist, zählt wie nach „Abbrechen“.
  if FActive and (FPosition >= 0) then
  begin
    Finish(True);
    Exit;
  end;
  if FActive then
  begin
    CloseProject;
  end;
  Ended(TAtlasMutationEnd.Stopped);
end;

function TAtlasMutationFlow.StopOnError(ARun: Integer; AKind: TAtlasMutationNoteKind; const AText: string): Boolean;
begin
  // Nur, wenn der Lauf noch derselbe ist: Kam die Ausnahme aus einem Rückruf, nachdem er schon endete, gehört sie
  // dem Aufrufer.
  Result := FActive and (ARun = FRun);
  if Result then
  begin
    StopWith(AKind, AText);
  end;
end;

procedure TAtlasMutationFlow.Ended(AEnd: TAtlasMutationEnd);
begin
  FActive := False;
  // Rückrufe dieses Laufs verfallen ab jetzt.
  Inc(FRun);
  if Assigned(FOnEnded) then
  begin
    FOnEnded(AEnd);
  end;
  Clear;
end;

procedure TAtlasMutationFlow.Clear;
begin
  FProject := nil;
  FSource := Default(TAtlasMutationFlowSource);
  FOutcomes := nil;
  FPosition := -1;
end;

procedure TAtlasMutationFlow.Cancel;
begin
  if FActive then
  begin
    FCancelled := True;
  end;
end;

procedure TAtlasMutationFlow.Abandon;
begin
  if FActive then
  begin
    FActive := False;
    Inc(FRun);
    CloseProject;
  end;
  Clear;
end;

function TAtlasMutationFlow.Done: Integer;
begin
  Result := TAtlasMutationSteps.Done(FPosition);
end;

end.
