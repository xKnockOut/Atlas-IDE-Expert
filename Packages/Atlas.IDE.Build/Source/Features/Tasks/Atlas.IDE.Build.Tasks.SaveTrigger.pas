/// <summary>Aufgaben nach dem Speichern ohne VCL und Open Tools API: welche Aufgaben mit runOn "save" wann
/// starten.</summary>
/// <remarks>
/// Aufgaben nach dem Speichern (#2299), Teil ohne VCL und Open Tools API: Welche Aufgaben mit runOn "save" nach
/// dem Speichern welcher Dateien starten, und wann.
/// - Saved merkt zu jeder gespeicherten Datei die Aufgaben vor, deren Masken (Atlas.IDE.Build.Tasks.Internals.Masks,
/// relativ
///   zum Ordner der Datei, aus der die Aufgabe stammt) auf sie passen. Dieselbe Aufgabe steht nur einmal da, mit
///   allen passenden Dateien: „Alle speichern“ startet jede Aufgabe einmal.
/// - Take liefert die Vorgemerkten, wenn seit dem letzten Speichern cDebounceMs vergangen sind (entprellt: jedes
///   weitere Speichern schiebt es hinaus). Ist ABlocked gesetzt (Build, Debugger, Compilerprüfung), bleibt alles
///   vorgemerkt und läuft danach einmal.
/// - Der Takt (Uhr, Zeitgeber) gehört dem Aufrufer; hier zählen nur die Millisekunden, die er übergibt.
/// - TAtlasTaskSaveRuns verbindet das mit den Schaltern und dem Läufer: FileSaved (Speicherereignis von Base),
///   Poll (Takt der Shell) und Discard; was die IDE und der Läufer können, reicht die Shell im Host-Record herein.
/// </remarks>
unit Atlas.IDE.Build.Tasks.SaveTrigger;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract;

type
  /// <summary>Eine vorgemerkte Aufgabe: Name, Projekt (.dproj, '' ohne) und die gespeicherten Dateien, die auf ihre
  /// Masken passten, in der Reihenfolge des Speicherns.</summary>
  TAtlasTaskSaveStart = record
    Project: string;
    Name: string;
    Files: TArray<string>;
  end;

  TAtlasTaskSaveStarts = TArray<TAtlasTaskSaveStart>;

  /// <summary>Aufgaben des aktiven Projekts (nach dem Laden); AProject: dessen .dproj, AGroup: die geöffnete
  /// .groupproj, die es enthält, sonst ''.</summary>
  TAtlasTaskSaveTasksFunc = reference to function(out AProject, AGroup: string): TAtlasTaskDefinitions;
  /// <summary>AStart starten (mit dem Auslöser „nach Speichern von …“); False mit Grund.</summary>
  TAtlasTaskSaveRunFunc = reference to function(const AStart: TAtlasTaskSaveStart; out AReason: string): Boolean;

  /// <summary>Was TAtlasTaskSaveRuns von der IDE und vom Läufer braucht; setzt die Shell.</summary>
  TAtlasTaskSaveHost = record
    /// <summary>Gelten Aufgaben nach dem Speichern (taskRunner.enabled und taskRunner.runOnSave)?</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Läuft ein Build, der Debugger oder eine Compilerprüfung? Fehlt die Funktion, gilt nichts als
    /// laufend.</summary>
    Blocked: TFunc<Boolean>;
    /// <summary>Uhr in Millisekunden (die Shell setzt TThread.GetTickCount64, Tests eine eigene); ohne sie läuft
    /// nichts an, weil nie Zeit vergeht.</summary>
    Clock: TFunc<UInt64>;
    Tasks: TAtlasTaskSaveTasksFunc;
    Run: TAtlasTaskSaveRunFunc;
    /// <summary>Grund, warum eine Aufgabe nicht startete, leise in die Meldungsansicht.</summary>
    Say: TProc<string>;
  end;

  TAtlasTaskSaveTrigger = class
  public const
    /// <summary>So lange nach dem letzten Speichern wartet der Start.</summary>
    cDebounceMs = 2000;
  private
    FPending: TAtlasTaskSaveStarts;
    FLastSavedMs: UInt64;
    /// <summary>Index der vorgemerkten Aufgabe AName im Projekt AProject; -1 ohne.</summary>
    function IndexOf(const AProject, AName: string): Integer;
  public
    /// <summary>Ordner, auf den sich die Masken von ATask beziehen: bei einer Aufgabe der Gruppe der Ordner der
    /// .groupproj AGroup, sonst (Projekt und global) der Ordner des Projekts AProject.</summary>
    class function BaseDirOf(const ATask: TAtlasTaskDefinition; const AProject, AGroup: string): string; static;
    /// <summary>AFileName ist im Projekt AProject gespeichert (ANowMs: Uhr des Aufrufers): jede Aufgabe von ATasks
    /// mit runOn "save", deren Masken passen, vormerken. AGroup: .groupproj der Gruppe, die das Projekt enthält,
    /// sonst ''.</summary>
    procedure Saved(const AFileName, AProject, AGroup: string; const ATasks: TAtlasTaskDefinitions; ANowMs: UInt64);
    /// <summary>Ist etwas vorgemerkt?</summary>
    function Pending: Boolean;
    /// <summary>Die fälligen Aufgaben entnehmen: vorgemerkt, seit dem letzten Speichern cDebounceMs vergangen und
    /// nicht ABlocked. Sonst leer, und alles bleibt vorgemerkt.</summary>
    function Take(ANowMs: UInt64; ABlocked: Boolean): TAtlasTaskSaveStarts;
    /// <summary>Alles Vorgemerkte verwerfen (Schalter aus, Aufgaben aus).</summary>
    procedure Clear;
  end;

  /// <summary>Aufgaben nach dem Speichern (#2299) im Zusammenspiel: merkt gespeicherte Dateien vor und startet die
  /// fälligen Aufgaben. Nur im Hauptthread.</summary>
  TAtlasTaskSaveRuns = class
  private
    FHost: TAtlasTaskSaveHost;
    FTrigger: TAtlasTaskSaveTrigger;
    /// <summary>Uhr des Hosts in Millisekunden; 0 ohne Uhr.</summary>
    function ClockMs: UInt64;
  public
    /// <summary>Merkt die Dienste AHost und legt die Vormerkung an.</summary>
    constructor Create(const AHost: TAtlasTaskSaveHost);
    destructor Destroy; override;
    /// <summary>AFileName wurde in der IDE gespeichert: Aufgaben mit runOn "save" des aktiven Projekts, deren Masken
    /// passen, vormerken. Startet nichts selbst.</summary>
    procedure FileSaved(const AFileName: string);
    /// <summary>Takt der Shell (alle 500 ms): vorgemerkte Aufgaben starten, sobald das letzte Speichern
    /// cDebounceMs zurückliegt und nichts blockiert. Ist der Schalter aus, wird das Vorgemerkte verworfen.</summary>
    procedure Poll;
    /// <summary>Vorgemerktes verwerfen („Alle Aufgaben abbrechen“).</summary>
    procedure Discard;
    /// <summary>Ist etwas vorgemerkt?</summary>
    function Pending: Boolean;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.IDE.Build.Tasks.Internals.Masks;

{ TAtlasTaskSaveTrigger }

class function TAtlasTaskSaveTrigger.BaseDirOf(const ATask: TAtlasTaskDefinition; const AProject, AGroup: string):
  string;
begin
  if (ATask.Origin = TAtlasTaskOrigin.Group) and (AGroup <> '') then
  begin
    Result := ExtractFileDir(AGroup);
  end
  else
  begin
    Result := ExtractFileDir(AProject);
  end;
end;

function TAtlasTaskSaveTrigger.IndexOf(const AProject, AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FPending) do
  begin
    if SameText(FPending[mIndex].Name, AName) and SameText(FPending[mIndex].Project, AProject) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>AFile hinter den Dateien von AFiles, wenn sie dort noch nicht steht (ohne Groß-/Kleinschreibung).
/// </summary>
function WithFile(const AFiles: TArray<string>; const AFile: string): TArray<string>;
var
  mFile: string;
begin
  for mFile in AFiles do
  begin
    if TPathKeys.Same(mFile, AFile) then
    begin
      Exit(AFiles);
    end;
  end;
  Result := AFiles + [AFile];
end;

procedure TAtlasTaskSaveTrigger.Saved(const AFileName, AProject, AGroup: string;
  const ATasks: TAtlasTaskDefinitions; ANowMs: UInt64);
var
  mTask: TAtlasTaskDefinition;
  mIndex: Integer;
  mStart: TAtlasTaskSaveStart;
begin
  for mTask in ATasks do
  begin
    if (mTask.RunOn <> TAtlasTaskRunOn.Save) or
      not TAtlasTaskMasks.Matches(mTask.Files, BaseDirOf(mTask, AProject, AGroup), AFileName) then
    begin
      Continue;
    end;
    FLastSavedMs := ANowMs;
    mIndex := IndexOf(AProject, mTask.Name);
    if mIndex >= 0 then
    begin
      FPending[mIndex].Files := WithFile(FPending[mIndex].Files, AFileName);
      Continue;
    end;
    mStart.Project := AProject;
    mStart.Name := mTask.Name;
    mStart.Files := TArray<string>.Create(AFileName);
    FPending := FPending + [mStart];
  end;
end;

function TAtlasTaskSaveTrigger.Pending: Boolean;
begin
  Result := Length(FPending) > 0;
end;

function TAtlasTaskSaveTrigger.Take(ANowMs: UInt64; ABlocked: Boolean): TAtlasTaskSaveStarts;
begin
  Result := nil;
  if ABlocked or (Length(FPending) = 0) or (ANowMs < FLastSavedMs) or (ANowMs - FLastSavedMs < cDebounceMs) then
  begin
    Exit;
  end;
  Result := FPending;
  FPending := nil;
end;

procedure TAtlasTaskSaveTrigger.Clear;
begin
  FPending := nil;
end;

{ TAtlasTaskSaveRuns }

constructor TAtlasTaskSaveRuns.Create(const AHost: TAtlasTaskSaveHost);
begin
  inherited Create;
  FHost := AHost;
  FTrigger := TAtlasTaskSaveTrigger.Create;
end;

destructor TAtlasTaskSaveRuns.Destroy;
begin
  FreeAndNil(FTrigger);
  FHost := Default(TAtlasTaskSaveHost);
  inherited Destroy;
end;

function TAtlasTaskSaveRuns.ClockMs: UInt64;
begin
  Result := 0;
  if Assigned(FHost.Clock) then
  begin
    Result := FHost.Clock();
  end;
end;

procedure TAtlasTaskSaveRuns.FileSaved(const AFileName: string);
var
  mProject, mGroup: string;
  mTasks: TAtlasTaskDefinitions;
begin
  if not Assigned(FHost.Enabled) or not FHost.Enabled() or not Assigned(FHost.Tasks) then
  begin
    Exit;
  end;
  mTasks := FHost.Tasks(mProject, mGroup);
  FTrigger.Saved(AFileName, mProject, mGroup, mTasks, ClockMs);
end;

procedure TAtlasTaskSaveRuns.Poll;
var
  mStart: TAtlasTaskSaveStart;
  mReason: string;
  mBlocked: Boolean;
begin
  if not FTrigger.Pending then
  begin
    Exit;
  end;
  if not Assigned(FHost.Enabled) or not FHost.Enabled() then
  begin
    FTrigger.Clear;
    Exit;
  end;
  mBlocked := Assigned(FHost.Blocked) and FHost.Blocked();
  for mStart in FTrigger.Take(ClockMs, mBlocked) do
  begin
    mReason := '';
    if not FHost.Run(mStart, mReason) and (mReason <> '') and Assigned(FHost.Say) then
    begin
      FHost.Say(mReason);
    end;
  end;
end;

procedure TAtlasTaskSaveRuns.Discard;
begin
  FTrigger.Clear;
end;

function TAtlasTaskSaveRuns.Pending: Boolean;
begin
  Result := FTrigger.Pending;
end;

end.
