/// <summary>Projektaufgaben einrichten, Teil ohne VCL: der Ablauf von der Suche bis zum Schreiben der
/// atlas.json.</summary>
/// <remarks>
/// Projektaufgaben einrichten (#2298), Teil ohne VCL: der Ablauf von der Suche bis zum Schreiben.
/// - Scan: Kandidaten im Ordner der geöffneten Projektgruppe (gilt eine Gruppe für das Projekt, #2297: Aufgaben der
///   Gruppe in der atlas.json neben der .groupproj), sonst im Ordner des Projekts; Ziele sind die atlas.json der
///   Gruppe (Vorgabe) und die des Projekts, sonst nur die des Projekts. Der Arbeitsordner der Aufgaben ist bei der
///   Gruppe ${groupDir}, sonst der Projektordner.
/// - Offered: Die Schnellaktion der Willkommensseite erscheint, wenn es Kandidaten und noch keine Aufgabe gibt.
/// - Apply: nur Aufgaben, deren Name es (in der Datei oder in einer anderen Quelle des Projekts) noch nicht gibt;
///   der Rest der Datei bleibt erhalten (Atlas.IDE.Build.Tasks.Setup.Json).
/// - Preview: der JSON-Text der Einträge, die Apply schreiben würde.</remarks>
unit Atlas.IDE.Build.Tasks.Setup.Flow;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Setup.Contract,
  Atlas.IDE.Build.Tasks.Setup.Json;

type
  TAtlasTaskSetupTarget = record
    /// <summary>atlas.json, in die geschrieben wird.</summary>
    FileName: string;
    /// <summary>Gruppe (neben der .groupproj) oder Projekt (neben der .dproj).</summary>
    Origin: TAtlasTaskOrigin;
    /// <summary>Die .groupproj bzw. .dproj, neben der die atlas.json liegt.</summary>
    Beside: string;
  end;

  TAtlasTaskSetupTargets = TArray<TAtlasTaskSetupTarget>;

  /// <summary>Was Scan findet.</summary>
  TAtlasTaskSetupPlan = record
    Project: string;
    /// <summary>Ordner, in dem gesucht wurde.</summary>
    Root: string;
    /// <summary>Mögliche Ziele; das erste ist die Vorgabe.</summary>
    Targets: TAtlasTaskSetupTargets;
    Candidates: TAtlasTaskCandidates;
    /// <summary>Namen der Aufgaben, die das Projekt schon hat (alle Quellen).</summary>
    Existing: TArray<string>;
    /// <summary>Gibt es AName noch nicht (ohne Groß-/Kleinschreibung)?</summary>
    function IsNew(const AName: string): Boolean;
    /// <summary>Zahl der Kandidaten mit neuem Namen.</summary>
    function NewCount: Integer;
  end;

  /// <summary>Ergebnis von Apply.</summary>
  TAtlasTaskSetupResult = record
    Succeeded: Boolean;
    /// <summary>Namen der angelegten Aufgaben.</summary>
    Written: TArray<string>;
    /// <summary>Namen, die es schon gab.</summary>
    Skipped: TArray<string>;
    /// <summary>Die Datei, in die geschrieben werden sollte.</summary>
    FileName: string;
    /// <summary>Die Datei gibt es, ließ sich aber nicht lesen: nichts geändert.</summary>
    Unreadable: Boolean;
    JsonError: TAtlasTaskJsonError;
    JsonPosition: Integer;
    /// <summary>Grund, wenn das Schreiben scheiterte (JsonError = None, nicht Unreadable).</summary>
    FileError: string;
  end;

  TAtlasTaskSetup = class
  public
    /// <summary>Kandidaten für AProject (.dproj) in der Gruppe AGroupFile (.groupproj; '' ohne); AExisting sind
    /// die Namen der vorhandenen Aufgaben.</summary>
    class function Scan(const AProject, AGroupFile: string; const AExisting: TArray<string>;
      const AFiles: TAtlasTaskSetupFiles): TAtlasTaskSetupPlan; static;
    /// <summary>Gibt es Kandidaten und noch keine einzige Aufgabe?</summary>
    class function Offered(const APlan: TAtlasTaskSetupPlan): Boolean; static;
    /// <summary>Die gewählten ASelected in das Ziel ATarget (Index in APlan.Targets) schreiben.</summary>
    class function Apply(const APlan: TAtlasTaskSetupPlan; ATarget: Integer; const ASelected: TAtlasTaskCandidates;
      ABeforeBuildWarn: Boolean; const AFiles: TAtlasTaskSetupFiles): TAtlasTaskSetupResult; static;
    /// <summary>JSON der Einträge, die Apply schreiben würde (ohne die schon vorhandenen Namen); Zeilenumbruch #10.
    /// </summary>
    class function Preview(const APlan: TAtlasTaskSetupPlan; const ASelected: TAtlasTaskCandidates;
      ABeforeBuildWarn: Boolean): string; static;
  end;

implementation

uses
  Atlas.Plugin.Settings.Layers,
  Atlas.IDE.Build.Tasks.Projects,
  Atlas.IDE.Build.Tasks.Setup.Candidates;

function Contains(const ANames: TArray<string>; const AName: string): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in ANames do
  begin
    if SameText(mName, AName) then
    begin
      Result := True;
    end;
  end;
end;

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

/// <summary>ASelected aufteilen: neue Aufgaben (in der Reihenfolge von ASelected) und die Namen, die in AExisting
/// schon stehen.</summary>
procedure SplitSelection(const ASelected: TAtlasTaskCandidates; const AExisting: TArray<string>;
  out ANew: TAtlasTaskCandidates; out ASkipped: TArray<string>);
var
  mCandidate: TAtlasTaskCandidate;
begin
  ANew := nil;
  ASkipped := nil;
  for mCandidate in ASelected do
  begin
    if Contains(AExisting, mCandidate.Name) then
    begin
      ASkipped := ASkipped + [mCandidate.Name];
    end
    else
    begin
      ANew := ANew + [mCandidate];
    end;
  end;
end;

{ TAtlasTaskSetupPlan }

function TAtlasTaskSetupPlan.IsNew(const AName: string): Boolean;
begin
  Result := not Contains(Existing, AName);
end;

function TAtlasTaskSetupPlan.NewCount: Integer;
var
  mCandidate: TAtlasTaskCandidate;
begin
  Result := 0;
  for mCandidate in Candidates do
  begin
    if IsNew(mCandidate.Name) then
    begin
      Inc(Result);
    end;
  end;
end;

{ TAtlasTaskSetup }

class function TAtlasTaskSetup.Scan(const AProject, AGroupFile: string; const AExisting: TArray<string>;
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

class function TAtlasTaskSetup.Offered(const APlan: TAtlasTaskSetupPlan): Boolean;
begin
  Result := (Length(APlan.Existing) = 0) and (APlan.NewCount > 0);
end;

class function TAtlasTaskSetup.Apply(const APlan: TAtlasTaskSetupPlan; ATarget: Integer;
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
  SplitSelection(ASelected, APlan.Existing + TAtlasTaskSetupJson.TaskNames(mText), mNew, Result.Skipped);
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

class function TAtlasTaskSetup.Preview(const APlan: TAtlasTaskSetupPlan; const ASelected: TAtlasTaskCandidates;
  ABeforeBuildWarn: Boolean): string;
var
  mNew: TAtlasTaskCandidates;
  mSkipped: TArray<string>;
begin
  SplitSelection(ASelected, APlan.Existing, mNew, mSkipped);
  Result := TAtlasTaskSetupJson.Render(mNew, ABeforeBuildWarn, TAtlasTaskSetupJson.cDefaultIndent, #10, 0);
end;

end.
