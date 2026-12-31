/// <summary>Projektaufgaben einrichten, Teil ohne VCL: der Ablauf von der Suche bis zum Schreiben der atlas.json
/// (#2298).</summary>
/// <remarks>
/// - Scan: Kandidaten im Ordner der geöffneten Projektgruppe (gilt eine Gruppe für das Projekt, #2297: Aufgaben der
///   Gruppe in der atlas.json neben der .groupproj), sonst im Ordner des Projekts; Ziele sind die atlas.json der
///   Gruppe (Vorgabe) und die des Projekts, sonst nur die des Projekts. Der Arbeitsordner der Aufgaben ist bei der
///   Gruppe ${groupDir}, sonst der Projektordner.
/// - Offered: Die Schnellaktion der Willkommensseite erscheint, wenn es Kandidaten und noch keine Aufgabe gibt.
/// - Apply: nur Aufgaben, deren Name es (in der Datei oder in einer anderen Quelle des Projekts) noch nicht gibt;
///   der Rest der Datei bleibt erhalten (Atlas.IDE.Build.Tasks.Internals.Setup.Json).
/// - NewModel: der Stand des Dialogs; er zeigt als Vorschau den JSON-Text, den Apply schreiben würde.</remarks>
unit Atlas.IDE.Build.Tasks.Providers.Setup;

interface

uses
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Setup;

type
  TAtlasTaskSetup = class(TInterfacedObject, IAtlasTaskSetup)
  public
    /// <inheritdoc/>
    function Scan(const AProject, AGroupFile: string; const AExisting: TArray<string>;
      const AFiles: TAtlasTaskSetupFiles): TAtlasTaskSetupPlan;
    /// <inheritdoc/>
    function Offered(const APlan: TAtlasTaskSetupPlan): Boolean;
    /// <inheritdoc/>
    function Apply(const APlan: TAtlasTaskSetupPlan; ATarget: Integer; const ASelected: TAtlasTaskCandidates;
      ABeforeBuildWarn: Boolean; const AFiles: TAtlasTaskSetupFiles): TAtlasTaskSetupResult;
    /// <inheritdoc/>
    function Locations(const ACandidates: TAtlasTaskCandidates): TAtlasTaskLocations;
    /// <inheritdoc/>
    function NewModel(const APlan: TAtlasTaskSetupPlan): IAtlasTaskSetupModel;
    /// <inheritdoc/>
    function GroupName(AGroup: TAtlasTaskGroup): string;
    /// <inheritdoc/>
    function MatcherName(AKind: TAtlasTaskMatcherKind): string;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Layers,
  Atlas.IDE.Build.Tasks.Internals.Projects,
  Atlas.IDE.Build.Tasks.Internals.Setup.Candidates,
  Atlas.IDE.Build.Tasks.Internals.Setup.Json,
  Atlas.IDE.Build.Tasks.Internals.Setup.Model,
  Atlas.IDE.Build.Tasks.Internals.Setup.Selection;

/// <summary>Ziele: Gruppe zuerst (wenn eine gilt), dann Projekt.</summary>
function TargetsOf(const AProject, AGroupFile, AGroupTasksFile: string): TAtlasTaskSetupTargets;
begin
  Result := nil;
  if AGroupTasksFile <> '' then
  begin
    SetLength(Result, 1);
    Result[0].FileName := AGroupTasksFile;
    Result[0].Origin := TAtlasTaskOrigin.Group;
    Result[0].Beside := AGroupFile;
  end;
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)].FileName := TAtlasSettingsFiles.ProjectFile(AProject);
  Result[High(Result)].Origin := TAtlasTaskOrigin.Project;
  Result[High(Result)].Beside := AProject;
end;

{ TAtlasTaskSetup }

function TAtlasTaskSetup.Scan(const AProject, AGroupFile: string; const AExisting: TArray<string>;
  const AFiles: TAtlasTaskSetupFiles): TAtlasTaskSetupPlan;
var
  mGroupTasks: string;
  mCwd: string;
begin
  Result := Default(TAtlasTaskSetupPlan);
  Result.Project := AProject;
  Result.Existing := AExisting;
  mGroupTasks := TAtlasTaskProjects.GroupTasksFile(AGroupFile, AProject);
  Result.Targets := TargetsOf(AProject, AGroupFile, mGroupTasks);
  Result.Root := ExtractFileDir(AProject);
  mCwd := '';
  if mGroupTasks <> '' then
  begin
    Result.Root := ExtractFileDir(AGroupFile);
    mCwd := '${groupDir}';
  end;
  Result.Candidates := TAtlasTaskCandidateSearch.Find(Result.Root, mCwd, AFiles);
end;

function TAtlasTaskSetup.Offered(const APlan: TAtlasTaskSetupPlan): Boolean;
begin
  Result := (Length(APlan.Existing) = 0) and (APlan.NewCount > 0);
end;

function TAtlasTaskSetup.Apply(const APlan: TAtlasTaskSetupPlan; ATarget: Integer;
  const ASelected: TAtlasTaskCandidates; ABeforeBuildWarn: Boolean; const AFiles: TAtlasTaskSetupFiles):
  TAtlasTaskSetupResult;
var
  mFile: string;
  mText: string;
  mNew: TAtlasTaskCandidates;
  mCandidate: TAtlasTaskCandidate;
  mResult: string;
begin
  Result := Default(TAtlasTaskSetupResult);
  mFile := APlan.Targets[ATarget].FileName;
  Result.FileName := mFile;
  mText := '';
  // Eine Datei, die es gibt und die sich nicht lesen lässt, wird nie durch eine neue ersetzt.
  if AFiles.FileExists(mFile) and not AFiles.ReadText(mFile, mText) then
  begin
    Result.Unreadable := True;
    Exit;
  end;
  TAtlasTaskSetupSelection.Split(ASelected, APlan.Existing + TAtlasTaskSetupJson.TaskNames(mText), mNew,
    Result.Skipped);
  if Length(mNew) = 0 then
  begin
    Result.Succeeded := True;
    Exit;
  end;
  if not TAtlasTaskSetupJson.Insert(mText, mNew, ABeforeBuildWarn, mResult, Result.JsonError,
    Result.JsonPosition) then
  begin
    Exit;
  end;
  Result.Succeeded := AFiles.WriteText(mFile, mResult, Result.FileError);
  if Result.Succeeded then
  begin
    for mCandidate in mNew do
    begin
      Result.Written := Result.Written + [mCandidate.Name];
    end;
  end;
end;

function TAtlasTaskSetup.Locations(const ACandidates: TAtlasTaskCandidates): TAtlasTaskLocations;
begin
  Result := TAtlasTaskCandidateSearch.Locations(ACandidates);
end;

function TAtlasTaskSetup.NewModel(const APlan: TAtlasTaskSetupPlan): IAtlasTaskSetupModel;
begin
  Result := TAtlasTaskSetupModel.Create(APlan);
end;

function TAtlasTaskSetup.GroupName(AGroup: TAtlasTaskGroup): string;
begin
  Result := TAtlasTaskSetupJson.GroupName(AGroup);
end;

function TAtlasTaskSetup.MatcherName(AKind: TAtlasTaskMatcherKind): string;
begin
  Result := TAtlasTaskSetupJson.MatcherName(AKind);
end;

end.
