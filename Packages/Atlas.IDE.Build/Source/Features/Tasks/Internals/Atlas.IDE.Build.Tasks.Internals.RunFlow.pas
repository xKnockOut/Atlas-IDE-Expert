/// <summary>Ablauf der Projektaufgaben ohne VCL und Open Tools API: einzelne Läufe, Reihen und Neustarts.</summary>
/// <remarks>
/// Ablauf der Projektaufgaben (#590) ohne VCL und Open Tools API:
/// - Einzelne Läufe und Reihen („Alle Prüfungen“, Aufgaben vor dem Build).
///   Eine Reihe startet nacheinander oder gleichzeitig; eine Aufgabe, die der
///   Starter ablehnt (Refuses, etwa fehlender Kommandozeilen-Compiler), wird
///   mit Grund übersprungen. Läuft dieselbe Aufgabe im selben Projekt schon,
///   startet sie nicht noch einmal. Eine Reihe vor dem Build wartet dann auf
///   das Ende und wertet dessen Ergebnis (#4569); startet die Aufgabe danach
///   neu (nach dem Speichern), zählt der Neustart.
/// - Wirft der Starter beim Start, endet der Lauf sofort als nicht gestartet
///   (StartFailed mit dem Fehlertext): Er gilt danach nicht als laufend, und
///   eine Reihe zählt ihn wie einen Lauf, dessen Prozess nicht startete.
/// - Ist eine Reihe vor dem Build fertig, entscheidet TAtlasTaskGate über
///   Abbruch; bestandene block-Läufe melden Passed (neu bauen).
/// - Prozess, Thread und Ausgabe übernimmt IAtlasTaskLauncher (Atlas.IDE.Build.Tasks.Contract): in der IDE ein Thread
///   je Lauf, in den Tests eine Fälschung. Das Ende eines Laufs meldet der Aufrufer mit Finished im Hauptthread.
/// - Ausgelöste Läufe (#2299, nach dem Speichern): Läuft dieselbe Aufgabe schon, bricht der Ablauf sie ab und startet
///   sie nach dem Ende des abgebrochenen Laufs genau einmal neu (nie gestapelt; mehrere Auslöser davor ergeben einen
///   Neustart mit dem letzten). Gehört der laufende Lauf zu einer Reihe (Alle Prüfungen, vor dem Build), bleibt er
///   unberührt. Ein ausgelöster Lauf ersetzt nicht „Letzte Aufgabe wiederholen“; sein Auslöser steht im Ergebnis
///   (TAtlasTaskRun.Trigger).
/// - Was zu melden oder nachzuführen ist, geht als TAtlasTaskFlowNote an den
///   Rückruf; die Texte macht der Aufrufer.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Build.Tasks.Internals.RunFlow;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Internals.Runs,
  Atlas.IDE.Build.Tasks.Internals.PreBuild;

type
  /// <summary>Projekt eines Laufs: Datei für den Starter ('' ohne Projekt) und Schlüssel für Verlauf und
  /// „läuft schon“.</summary>
  TAtlasTaskTarget = record
    Project: string;
    Key: string;
    /// <summary>Ziel mit Projektdatei AProject und Schlüssel AKey.</summary>
    class function Create(const AProject, AKey: string): TAtlasTaskTarget; static;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Started: Lauf Name gestartet. Skipped: Aufgabe einer Reihe übersprungen (Text, Loud). Ended: Lauf Id
  /// fertig (Key, Run). Blocked/Warned: Lauf Run hält den Build an bzw. warnt. Passed: Prüfungen vor dem Build
  /// bestanden, Compile neu bauen.</summary>
  TAtlasTaskFlowNoteKind = (Started, Skipped, Ended, Blocked, Warned, Passed);
  {$SCOPEDENUMS OFF}

  /// <summary>Eine Meldung des Ablaufs; nur die Felder ihrer Art sind gesetzt.</summary>
  TAtlasTaskFlowNote = record
    Kind: TAtlasTaskFlowNoteKind;
    Id: Integer;
    Name: string;
    Key: string;
    Text: string;
    /// <summary>Meldung soll auffallen (Meldungsfenster zeigen).</summary>
    Loud: Boolean;
    Run: TAtlasTaskRun;
    Compile: TAtlasCompileProject;
  end;

  TAtlasTaskFlowNoted = reference to procedure(const ANote: TAtlasTaskFlowNote);

  {$SCOPEDENUMS ON}
  /// <summary>Started: gestartet (auch wenn der Start scheiterte; das meldet der Lauf). Restarting: läuft schon,
  /// wird abgebrochen und danach neu gestartet. Kept: läuft schon als Teil einer Reihe, nichts geschieht.</summary>
  TAtlasTaskTriggered = (Started, Restarting, Kept);
  {$SCOPEDENUMS OFF}

  TAtlasTaskFlow = class
  private type
    TJob = record
      Id: Integer;
      Name: string;
      Key: string;
      /// <summary>Reihe des Laufs; 0 = einzeln.</summary>
      Batch: Integer;
      Mode: TAtlasTaskBeforeBuild;
      /// <summary>Auslöser des Laufs (TAtlasTaskRun.Trigger); '' = von Hand.</summary>
      Trigger: string;
      /// <summary>Von CancelAll abgebrochen: Das Ergebnis zählt nicht für eine danach begonnene Reihe.</summary>
      Cancelled: Boolean;
    end;

    /// <summary>Neustart nach dem Ende des abgebrochenen Laufs.</summary>
    TRestart = record
      Target: TAtlasTaskTarget;
      Task: TAtlasTaskDefinition;
      Trigger: string;
    end;

    {$SCOPEDENUMS ON}
    /// <summary>Running: Lauf gestartet. AlreadyRunning: dieselbe Aufgabe läuft schon. Failed: der Starter warf,
    /// der Lauf ist schon als nicht gestartet beendet.</summary>
    TStart = (Running, AlreadyRunning, Failed);
    {$SCOPEDENUMS OFF}

    /// <summary>Aufgabe einer Reihe, die schon außerhalb der Reihe lief: Die Reihe wartet auf ihr Ende.</summary>
    TAwaited = record
      Task: TAtlasTaskDefinition;
      Mode: TAtlasTaskBeforeBuild;
    end;

    TBatch = class
    public
      Id: Integer;
      Target: TAtlasTaskTarget;
      PreBuild: Boolean;
      Parallel: Boolean;
      Waiting: TAtlasTaskDefinitions;
      WaitingModes: TArray<TAtlasTaskBeforeBuild>;
      /// <summary>Läufe, auf die die Reihe wartet: eigene und die in Awaited.</summary>
      Running: Integer;
      Awaited: TArray<TAwaited>;
      Entries: TArray<TAtlasTaskGateEntry>;
      /// <summary>Von CancelAll abgebrochen: Die Reihe entscheidet nicht mehr über den Build, denn inzwischen kann
      /// der nächste geprüft werden.</summary>
      Abandoned: Boolean;
    end;
  private
    FLauncher: IAtlasTaskLauncher;
    FOnNote: TAtlasTaskFlowNoted;
    FPreBuild: TAtlasTaskPreBuild;
    FJobs: TArray<TJob>;
    FRestarts: TArray<TRestart>;
    FBatches: TObjectList<TBatch>;
    FNextId: Integer;
    FLast: TAtlasTaskTarget;
    FLastName: string;
    /// <summary>Reicht ANote an den Empfänger der Meldungen weiter, wenn es einen gibt.</summary>
    procedure Note(const ANote: TAtlasTaskFlowNote);
    /// <summary>Meldet den Lauf ARun mit der Art AKind.</summary>
    procedure NoteRun(AKind: TAtlasTaskFlowNoteKind; const ARun: TAtlasTaskRun);
    /// <summary>Index des Laufs AId in der Liste der Läufe; -1 ohne.</summary>
    function JobIndex(AId: Integer): Integer;
    /// <summary>Index des laufenden Laufs von AName im Projekt AKey; -1 ohne.</summary>
    function RunningIndex(const AKey, AName: string): Integer;
    /// <summary>Index des vorgemerkten Neustarts von AName im Projekt AKey; -1 ohne.</summary>
    function RestartIndex(const AKey, AName: string): Integer;
    /// <summary>AJob ist zu Ende: ein vorgemerkter Neustart startet jetzt.</summary>
    procedure StartRestartOf(const AJob: TJob);
    /// <summary>Reihe mit der Kennung AId; nil ohne.</summary>
    function FindBatch(AId: Integer): TBatch;
    /// <summary>Startet ATask für ATarget (in der Reihe ABatch, 0 = keine); läuft sie dort schon, startet sie nicht
    /// noch einmal.</summary>
    function Start(const ATarget: TAtlasTaskTarget; const ATask: TAtlasTaskDefinition; ABatch: Integer;
      AMode: TAtlasTaskBeforeBuild; AShow: Boolean; const ATrigger: string): TStart;
    /// <summary>Der Start von AJob ist mit AError gescheitert: nicht mehr als laufend führen und als Startfehler
    /// melden.</summary>
    procedure LaunchFailed(const AJob: TJob; const ATask: TAtlasTaskDefinition; const AError: string);
    /// <summary>Hängt den Lauf ARun mit der Einstellung AMode an die Einträge der Reihe ABatch an.</summary>
    class procedure AddEntry(ABatch: TBatch; AMode: TAtlasTaskBeforeBuild; const ARun: TAtlasTaskRun); static;
    /// <summary>Reihe, die auf AName im Projekt AKey wartet, samt dem Eintrag AAwaited; sie wartet danach nicht mehr
    /// darauf. nil ohne.</summary>
    function TakeAwaiting(const AKey, AName: string; out AAwaited: TAwaited): TBatch;
    /// <summary>AJob ist mit ARun zu Ende: Reihen, die darauf warten, werten das Ergebnis und laufen weiter; läuft die
    /// Aufgabe wieder, warten sie auf deren Ende.</summary>
    procedure AwaitedEnded(const AJob: TJob; const ARun: TAtlasTaskRun);
    /// <summary>Startet die nächsten wartenden Aufgaben der Reihe ABatch.</summary>
    procedure StartNextOf(ABatch: TBatch);
    /// <summary>Die Reihe ABatch ist fertig; vor dem Build entscheidet sie über Sperre und Warnung.</summary>
    procedure BatchDone(ABatch: TBatch);
  public
    /// <summary>ALauncher startet die Prozesse; AOnNote bekommt jede Meldung.</summary>
    constructor Create(const ALauncher: IAtlasTaskLauncher; const AOnNote: TAtlasTaskFlowNoted);
    /// <summary>Gibt den Starter frei (der seine Läufe beendet); ein Lauf vor dem Build gilt als aufgegeben.</summary>
    destructor Destroy; override;
    /// <summary>Läuft AName im Projekt AKey?</summary>
    function IsRunning(const AKey, AName: string): Boolean;
    /// <summary>Läuft überhaupt etwas?</summary>
    function Busy: Boolean;
    /// <summary>Einzelner Lauf (merkt ihn für „wiederholen“); False, wenn er schon läuft. Wirft der Starter, ist
    /// der Lauf schon als nicht gestartet beendet (Ergebnis True).</summary>
    function Run(const ATarget: TAtlasTaskTarget; const ATask: TAtlasTaskDefinition): Boolean;
    /// <summary>Lauf nach einem Auslöser (#2299, ATrigger z. B. „nach Speichern von A.pas“): startet ATask, oder
    /// bricht den laufenden Lauf derselben Aufgabe ab und startet sie danach neu; zu einer Reihe gehörende Läufe
    /// bleiben unberührt.</summary>
    function RunTriggered(const ATarget: TAtlasTaskTarget; const ATask: TAtlasTaskDefinition;
      const ATrigger: string): TAtlasTaskTriggered;
    /// <summary>Reihe ATasks mit den Modi AModes (je Aufgabe); APreBuild: vor dem Build (Ausgabe nicht zeigen,
    /// am Ende entscheiden); AParallel: alle zugleich statt nacheinander.</summary>
    procedure RunBatch(const ATarget: TAtlasTaskTarget; const ATasks: TAtlasTaskDefinitions;
      const AModes: TArray<TAtlasTaskBeforeBuild>; APreBuild, AParallel: Boolean);
    /// <summary>Lauf AId ist mit ARun zu Ende (Hauptthread); unbekannte Läufe verfallen.</summary>
    procedure Finished(AId: Integer; const ARun: TAtlasTaskRun);
    /// <summary>Alle Läufe abbrechen; wartende Aufgaben der Reihen starten nicht mehr, ein Lauf vor dem Build baut
    /// nicht neu. Ergebnis: Zahl der abgebrochenen Läufe.</summary>
    function CancelAll: Integer;
    /// <summary>Entscheidung vor dem Build (Freischein, „läuft schon“).</summary>
    property PreBuild: TAtlasTaskPreBuild read FPreBuild;
    /// <summary>Zuletzt einzeln gestartete Aufgabe ('' = keine).</summary>
    property LastName: string read FLastName;
    /// <summary>Projekt der zuletzt einzeln gestarteten Aufgabe.</summary>
    property LastTarget: TAtlasTaskTarget read FLast;
  end;

implementation

uses
  System.SysUtils,
  System.Classes;

{ TAtlasTaskTarget }

class function TAtlasTaskTarget.Create(const AProject, AKey: string): TAtlasTaskTarget;
begin
  Result.Project := AProject;
  Result.Key := AKey;
end;

{ TAtlasTaskFlow }

constructor TAtlasTaskFlow.Create(const ALauncher: IAtlasTaskLauncher; const AOnNote: TAtlasTaskFlowNoted);
begin
  inherited Create;
  FLauncher := ALauncher;
  FOnNote := AOnNote;
  FPreBuild := TAtlasTaskPreBuild.Create;
  FBatches := TObjectList<TBatch>.Create(True);
end;

destructor TAtlasTaskFlow.Destroy;
begin
  FOnNote := nil;
  FLauncher := nil;
  FJobs := nil;
  FRestarts := nil;
  FreeAndNil(FBatches);
  if FPreBuild <> nil then
  begin
    FPreBuild.Abandon;
  end;
  FreeAndNil(FPreBuild);
  inherited Destroy;
end;

procedure TAtlasTaskFlow.Note(const ANote: TAtlasTaskFlowNote);
begin
  if Assigned(FOnNote) then
  begin
    FOnNote(ANote);
  end;
end;

procedure TAtlasTaskFlow.NoteRun(AKind: TAtlasTaskFlowNoteKind; const ARun: TAtlasTaskRun);
var
  mNote: TAtlasTaskFlowNote;
begin
  mNote := Default(TAtlasTaskFlowNote);
  mNote.Kind := AKind;
  mNote.Name := ARun.Name;
  mNote.Run := ARun;
  Note(mNote);
end;

function TAtlasTaskFlow.JobIndex(AId: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FJobs) do
  begin
    if FJobs[mIndex].Id = AId then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasTaskFlow.FindBatch(AId: Integer): TBatch;
var
  mBatch: TBatch;
begin
  for mBatch in FBatches do
  begin
    if mBatch.Id = AId then
    begin
      Exit(mBatch);
    end;
  end;
  Result := nil;
end;

function TAtlasTaskFlow.RunningIndex(const AKey, AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FJobs) do
  begin
    if SameText(FJobs[mIndex].Name, AName) and SameText(FJobs[mIndex].Key, AKey) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasTaskFlow.RestartIndex(const AKey, AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FRestarts) do
  begin
    if SameText(FRestarts[mIndex].Task.Name, AName) and SameText(FRestarts[mIndex].Target.Key, AKey) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasTaskFlow.IsRunning(const AKey, AName: string): Boolean;
begin
  Result := RunningIndex(AKey, AName) >= 0;
end;

function TAtlasTaskFlow.Busy: Boolean;
begin
  Result := Length(FJobs) > 0;
end;

function TAtlasTaskFlow.Start(const ATarget: TAtlasTaskTarget; const ATask: TAtlasTaskDefinition; ABatch: Integer;
  AMode: TAtlasTaskBeforeBuild; AShow: Boolean; const ATrigger: string): TStart;
var
  mJob: TJob;
  mNote: TAtlasTaskFlowNote;
begin
  if IsRunning(ATarget.Key, ATask.Name) then
  begin
    Exit(TStart.AlreadyRunning);
  end;
  Inc(FNextId);
  mJob.Id := FNextId;
  mJob.Name := ATask.Name;
  mJob.Key := ATarget.Key;
  mJob.Batch := ABatch;
  mJob.Mode := AMode;
  mJob.Trigger := ATrigger;
  mJob.Cancelled := False;
  // Ein ausgelöster Lauf (#2299) ist nicht „die letzte Aufgabe“, die der Benutzer wiederholen will.
  if (ABatch = 0) and (ATrigger = '') then
  begin
    FLast := ATarget;
    FLastName := ATask.Name;
  end;
  SetLength(FJobs, Length(FJobs) + 1);
  FJobs[High(FJobs)] := mJob;
  try
    FLauncher.Launch(mJob.Id, ATarget.Project, ATask, AShow);
  except
    on E: Exception do
    begin
      LaunchFailed(mJob, ATask, E.Message);
      Exit(TStart.Failed);
    end;
  end;
  mNote := Default(TAtlasTaskFlowNote);
  mNote.Kind := TAtlasTaskFlowNoteKind.Started;
  mNote.Id := mJob.Id;
  mNote.Name := ATask.Name;
  mNote.Key := ATarget.Key;
  Note(mNote);
  Result := TStart.Running;
end;

procedure TAtlasTaskFlow.LaunchFailed(const AJob: TJob; const ATask: TAtlasTaskDefinition; const AError: string);
var
  mIndex: Integer;
  mNote: TAtlasTaskFlowNote;
  mBatch: TBatch;
begin
  // Der Lauf hat nie begonnen: nicht mehr als laufend führen, sonst startet die Aufgabe bis zum Neustart nicht.
  mIndex := JobIndex(AJob.Id);
  if mIndex >= 0 then
  begin
    Delete(FJobs, mIndex, 1);
  end;
  FLauncher.Release(AJob.Id);
  mNote := Default(TAtlasTaskFlowNote);
  mNote.Kind := TAtlasTaskFlowNoteKind.Ended;
  mNote.Id := AJob.Id;
  mNote.Name := AJob.Name;
  mNote.Key := AJob.Key;
  mNote.Run.Name := ATask.Name;
  mNote.Run.CommandLine := ATask.CommandLine;
  mNote.Run.Cwd := ATask.Cwd;
  mNote.Run.Outcome := TAtlasTaskOutcome.StartFailed;
  mNote.Run.ExitCode := -1;
  mNote.Run.FinishedAt := Now;
  mNote.Run.Error := AError;
  mNote.Run.Trigger := AJob.Trigger;
  Note(mNote);
  // Nach dem Rückruf suchen: Er kann Reihen abgebrochen haben. Die Reihe zählt den Lauf mit (StartNextOf).
  mBatch := FindBatch(AJob.Batch);
  if mBatch <> nil then
  begin
    AddEntry(mBatch, AJob.Mode, mNote.Run);
  end;
  // Ein Neustart, auf den eine Reihe wartet, kam nicht zustande.
  AwaitedEnded(AJob, mNote.Run);
end;

function TAtlasTaskFlow.TakeAwaiting(const AKey, AName: string; out AAwaited: TAwaited): TBatch;
var
  mBatch: TBatch;
  mIndex: Integer;
begin
  AAwaited := Default(TAwaited);
  for mBatch in FBatches do
  begin
    for mIndex := 0 to High(mBatch.Awaited) do
    begin
      if SameText(mBatch.Awaited[mIndex].Task.Name, AName) and SameText(mBatch.Target.Key, AKey) then
      begin
        AAwaited := mBatch.Awaited[mIndex];
        Delete(mBatch.Awaited, mIndex, 1);
        Exit(mBatch);
      end;
    end;
  end;
  Result := nil;
end;

procedure TAtlasTaskFlow.AwaitedEnded(const AJob: TJob; const ARun: TAtlasTaskRun);
var
  mBatch: TBatch;
  mAwaited: TAwaited;
begin
  while not IsRunning(AJob.Key, AJob.Name) do
  begin
    // Jedes Mal neu suchen: Eine fertige Reihe ist danach freigegeben.
    mBatch := TakeAwaiting(AJob.Key, AJob.Name, mAwaited);
    if mBatch = nil then
    begin
      Exit;
    end;
    if AJob.Cancelled and not mBatch.Abandoned then
    begin
      // Die Reihe begann erst nach „alle abbrechen“: Die Aufgabe läuft für sie neu.
      mBatch.Waiting := TAtlasTaskDefinitions.Create(mAwaited.Task) + mBatch.Waiting;
      mBatch.WaitingModes := TArray<TAtlasTaskBeforeBuild>.Create(mAwaited.Mode) + mBatch.WaitingModes;
    end
    else
    begin
      AddEntry(mBatch, mAwaited.Mode, ARun);
    end;
    Dec(mBatch.Running);
    StartNextOf(mBatch);
  end;
end;

class procedure TAtlasTaskFlow.AddEntry(ABatch: TBatch; AMode: TAtlasTaskBeforeBuild; const ARun: TAtlasTaskRun);
var
  mEntry: TAtlasTaskGateEntry;
begin
  mEntry.Mode := AMode;
  mEntry.Run := ARun;
  SetLength(ABatch.Entries, Length(ABatch.Entries) + 1);
  ABatch.Entries[High(ABatch.Entries)] := mEntry;
end;

function TAtlasTaskFlow.Run(const ATarget: TAtlasTaskTarget; const ATask: TAtlasTaskDefinition): Boolean;
begin
  Result := Start(ATarget, ATask, 0, TAtlasTaskBeforeBuild.Off, True, '') <> TStart.AlreadyRunning;
end;

function TAtlasTaskFlow.RunTriggered(const ATarget: TAtlasTaskTarget; const ATask: TAtlasTaskDefinition;
  const ATrigger: string): TAtlasTaskTriggered;
var
  mJob, mRestart: Integer;
  mEntry: TRestart;
begin
  mJob := RunningIndex(ATarget.Key, ATask.Name);
  if mJob < 0 then
  begin
    Start(ATarget, ATask, 0, TAtlasTaskBeforeBuild.Off, True, ATrigger);
    Exit(TAtlasTaskTriggered.Started);
  end;
  if FJobs[mJob].Batch <> 0 then
  begin
    Exit(TAtlasTaskTriggered.Kept);
  end;
  mEntry.Target := ATarget;
  mEntry.Task := ATask;
  mEntry.Trigger := ATrigger;
  mRestart := RestartIndex(ATarget.Key, ATask.Name);
  if mRestart >= 0 then
  begin
    // Der Lauf ist schon abgebrochen: nur den Neustart auf den letzten Stand bringen.
    FRestarts[mRestart] := mEntry;
  end
  else
  begin
    FRestarts := FRestarts + [mEntry];
    FLauncher.Cancel(FJobs[mJob].Id);
  end;
  Result := TAtlasTaskTriggered.Restarting;
end;

procedure TAtlasTaskFlow.StartRestartOf(const AJob: TJob);
var
  mIndex: Integer;
  mEntry: TRestart;
begin
  mIndex := RestartIndex(AJob.Key, AJob.Name);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mEntry := FRestarts[mIndex];
  Delete(FRestarts, mIndex, 1);
  Start(mEntry.Target, mEntry.Task, 0, TAtlasTaskBeforeBuild.Off, True, mEntry.Trigger);
end;

procedure TAtlasTaskFlow.RunBatch(const ATarget: TAtlasTaskTarget; const ATasks: TAtlasTaskDefinitions;
  const AModes: TArray<TAtlasTaskBeforeBuild>; APreBuild, AParallel: Boolean);
var
  mBatch: TBatch;
begin
  Inc(FNextId);
  mBatch := TBatch.Create;
  mBatch.Id := FNextId;
  mBatch.Target := ATarget;
  mBatch.PreBuild := APreBuild;
  mBatch.Parallel := AParallel;
  mBatch.Waiting := Copy(ATasks);
  mBatch.WaitingModes := Copy(AModes);
  FBatches.Add(mBatch);
  StartNextOf(mBatch);
end;

procedure TAtlasTaskFlow.StartNextOf(ABatch: TBatch);
var
  mTask: TAtlasTaskDefinition;
  mMode: TAtlasTaskBeforeBuild;
  mNote: TAtlasTaskFlowNote;
  mStart: TStart;
  mAwaited: TAwaited;
begin
  while Length(ABatch.Waiting) > 0 do
  begin
    mTask := ABatch.Waiting[0];
    mMode := TAtlasTaskBeforeBuild.Off;
    if Length(ABatch.WaitingModes) > 0 then
    begin
      mMode := ABatch.WaitingModes[0];
      Delete(ABatch.WaitingModes, 0, 1);
    end;
    Delete(ABatch.Waiting, 0, 1);
    mNote := Default(TAtlasTaskFlowNote);
    if FLauncher.Refuses(mTask, mNote.Text) then
    begin
      mNote.Kind := TAtlasTaskFlowNoteKind.Skipped;
      mNote.Name := mTask.Name;
      mNote.Key := ABatch.Target.Key;
      mNote.Loud := not ABatch.PreBuild;
      Note(mNote);
      Continue;
    end;
    mStart := Start(ABatch.Target, mTask, ABatch.Id, mMode, not ABatch.PreBuild, '');
    if ABatch.PreBuild and (mStart = TStart.AlreadyRunning) then
    begin
      // Vor dem Build zählt auch das Ergebnis des Laufs, der schon unterwegs ist.
      mAwaited.Task := mTask;
      mAwaited.Mode := mMode;
      ABatch.Awaited := ABatch.Awaited + [mAwaited];
      mStart := TStart.Running;
    end;
    if mStart = TStart.Running then
    begin
      Inc(ABatch.Running);
      if not ABatch.Parallel then
      begin
        Exit;
      end;
    end;
  end;
  if ABatch.Running = 0 then
  begin
    BatchDone(ABatch);
  end;
end;

procedure TAtlasTaskFlow.BatchDone(ABatch: TBatch);
var
  mDecision: TAtlasTaskGateDecision;
  mRun: TAtlasTaskRun;
  mProject: TAtlasCompileProject;
  mNote: TAtlasTaskFlowNote;
  mAbandoned: Boolean;
begin
  if not ABatch.PreBuild then
  begin
    FBatches.Remove(ABatch);
    Exit;
  end;
  mDecision := TAtlasTaskGate.Decide(ABatch.Entries);
  mAbandoned := ABatch.Abandoned;
  FBatches.Remove(ABatch);
  for mRun in mDecision.Blocking do
  begin
    NoteRun(TAtlasTaskFlowNoteKind.Blocked, mRun);
  end;
  for mRun in mDecision.Warnings do
  begin
    NoteRun(TAtlasTaskFlowNoteKind.Warned, mRun);
  end;
  if mAbandoned then
  begin
    Exit;
  end;
  mProject := FPreBuild.Project;
  if not FPreBuild.Finish(not mDecision.Block, Int64(TThread.GetTickCount64)) then
  begin
    Exit;
  end;
  mNote := Default(TAtlasTaskFlowNote);
  mNote.Kind := TAtlasTaskFlowNoteKind.Passed;
  mNote.Compile := mProject;
  Note(mNote);
end;

procedure TAtlasTaskFlow.Finished(AId: Integer; const ARun: TAtlasTaskRun);
var
  mIndex: Integer;
  mJob: TJob;
  mBatch: TBatch;
  mNote: TAtlasTaskFlowNote;
begin
  mIndex := JobIndex(AId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mJob := FJobs[mIndex];
  Delete(FJobs, mIndex, 1);
  FLauncher.Release(AId);
  mNote := Default(TAtlasTaskFlowNote);
  mNote.Kind := TAtlasTaskFlowNoteKind.Ended;
  mNote.Id := AId;
  mNote.Name := mJob.Name;
  mNote.Key := mJob.Key;
  mNote.Run := ARun;
  mNote.Run.Trigger := mJob.Trigger;
  Note(mNote);
  if mJob.Batch = 0 then
  begin
    StartRestartOf(mJob);
  end;
  // Nach dem Rückruf neu suchen: Er kann Reihen gestartet oder abgebrochen haben.
  mBatch := FindBatch(mJob.Batch);
  if mBatch <> nil then
  begin
    AddEntry(mBatch, mJob.Mode, ARun);
    Dec(mBatch.Running);
    StartNextOf(mBatch);
  end;
  AwaitedEnded(mJob, ARun);
end;

function TAtlasTaskFlow.CancelAll: Integer;
var
  mJobs: TArray<TJob>;
  mJob: TJob;
  mBatch: TBatch;
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 0 to High(FJobs) do
  begin
    FJobs[mIndex].Cancelled := True;
  end;
  mJobs := Copy(FJobs);
  for mJob in mJobs do
  begin
    FLauncher.Cancel(mJob.Id);
    Inc(Result);
  end;
  // Wartende Aufgaben einer Reihe starten nicht mehr; ein abgebrochener Lauf vor dem Build baut nicht neu.
  for mBatch in FBatches do
  begin
    mBatch.Waiting := nil;
    mBatch.WaitingModes := nil;
    mBatch.Abandoned := True;
  end;
  // Auch ein vorgemerkter Neustart nach dem Speichern (#2299) entfällt.
  FRestarts := nil;
  if FPreBuild.Running then
  begin
    FPreBuild.Abandon;
  end;
end;

end.
