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
/// - Mit den Schaltern und dem Läufer verbindet das Atlas.IDE.Build.Tasks.Providers.SaveRuns.
/// </remarks>
unit Atlas.IDE.Build.Tasks.Internals.SaveTrigger;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Saves;

type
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

end.
