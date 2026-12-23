/// <summary>Korpusliste für --run-corpus (#3857): fremde Delphi-Projekte aus einem Ordner oder einem Repository auf
/// github.com, je mit Projektdatei oder "generate".</summary>
/// <remarks>
/// Korpusliste (JSON, Format wie im Issue #3857):
///   {"parallel": 4, "memoryBudgetMb": 8192, "samplePerRule": 5, "projects": [
///     {"name": "jvcl", "repo": "jvcl/jvcl", "dproj": "generate"},
///     {"name": "Indy", "repo": "IndySockets/Indy", "dproj": "Lib/Indy.dproj", "memoryMb": 2048},
///     {"name": "eigen", "folder": "../Eigen"}]}
/// Je Projekt genau eines von "folder" (relativ zur Liste) und "repo" ("besitzer/name", nur github.com). "dproj"
/// ist eine Projektdatei relativ zum Projekt; "generate" oder ohne Angabe prüft der Lauf den ganzen Ordner wie
/// --check mit einem Ordner. Der Symbolindex entsteht dabei nur aus einem Projekt direkt in diesem Ordner, erzeugt
/// wird keines: Liegen die Projektdateien tiefer, melden Regeln, die den Index brauchen, nichts (AWithoutIndex bei
/// FindingsOf, im Bericht "ohne Symbolindex"); dann hilft "dproj" mit der Projektdatei. "memoryMb" ist der geschätzte
/// Speicher des Prüflaufs, "memoryBudgetMb" die Obergrenze aller gleichzeitigen Läufe.
///
/// FindingsOf liest die JSON-Ausgabe von --check und behält je Befund nur Projekt, Datei (relativ zum Projekt, "/"),
/// Zeile (ab 1) und Regel: Die Ablage eines Korpuslaufs enthält keine Quelltexte und keine Meldungstexte fremder
/// Projekte. --check nennt Dateien relativ zum Ordner der Projektdatei; ohne Umrechnung hieße dieselbe Stelle mit
/// Projektdatei anders als mit "generate" und käme noch einmal in die Stichprobe.</remarks>
unit Atlas.Common.Findings.Corpus;

interface

type
  /// <summary>Ein Projekt der Korpusliste.</summary>
  TCorpusProject = record
    /// <summary>Kurzname, auch Ordnername der Kopie: Buchstaben, Ziffern, ".", "-" und "_".</summary>
    Name: string;
    /// <summary>Ordner wie angegeben (relativ zur Liste oder absolut); '' bei Repository.</summary>
    Folder: string;
    /// <summary>"besitzer/name" auf github.com; '' bei Ordner.</summary>
    Repo: string;
    /// <summary>Projektdatei relativ zum Projekt mit "/"; '' = ganzer Ordner ("generate").</summary>
    ProjectFile: string;
    /// <summary>Geschätzter Speicher des Prüflaufs in MB.</summary>
    MemoryMb: Integer;
  end;

  /// <summary>Die Korpusliste mit Vorgaben für Parallelität, Speicher und Stichprobe.</summary>
  TCorpusList = record
    Projects: TArray<TCorpusProject>;
    /// <summary>Höchstens so viele Prüfläufe gleichzeitig.</summary>
    Parallel: Integer;
    /// <summary>Obergrenze für die Summe von MemoryMb der laufenden Prüfungen.</summary>
    MemoryBudgetMb: Integer;
    /// <summary>Stichprobe je Regel zum Bewerten.</summary>
    SamplePerRule: Integer;
  end;

  /// <summary>Ein Befund eines Korpuslaufs ohne Text: Projekt, Datei relativ zum Projekt mit "/", Zeile ab 1, Regel.
  /// </summary>
  TCorpusFinding = record
    Project: string;
    FileName: string;
    Line: Integer;
    RuleId: string;
  end;

  TCorpus = class
  public const
    /// <summary>Wert von "dproj" für den ganzen Ordner.</summary>
    cGenerate = 'generate';
    cDefaultParallel = 4;
    cDefaultMemoryMb = 1024;
    cDefaultBudgetMb = 8192;
    cDefaultSample = 5;
  public
    /// <summary>Liste aus AJson; ungültige Projekte fallen mit einer Meldung in AErrors weg. Ohne Projekte ein
    /// Fehler.</summary>
    class function ParseList(const AJson: string; out AErrors: TArray<string>): TCorpusList; static;
    /// <summary>True für "besitzer/name" aus Buchstaben, Ziffern, ".", "-" und "_" (nicht "." oder "..").</summary>
    class function IsRepoName(const ARepo: string): Boolean; static;
    /// <summary>Adresse zum Klonen auf github.com.</summary>
    class function RepoUrl(const ARepo: string): string; static;
    /// <summary>Ziel der Prüfung: ARoot oder die Projektdatei darin.</summary>
    class function CheckTarget(const AProject: TCorpusProject; const ARoot: string): string; static;
    /// <summary>Befunde aus der JSON-Ausgabe von --check. Ihre Pfade gelten ab ACheckFolder (Ordner der
    /// Projektdatei oder ARoot) und werden relativ zum Projektordner ARoot, außerhalb davon mit "../". AUnits:
    /// geprüfte Dateien; AWithoutIndex: Die Prüfung fand kein Projekt für den Symbolindex. Ohne lesbare Ausgabe nil,
    /// AError dann der Anfang der Ausgabe.</summary>
    class function FindingsOf(const AProject, ARoot, ACheckFolder, ACheckJson: string; out AUnits: Integer;
      out AWithoutIndex: Boolean; out AError: string): TArray<TCorpusFinding>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Paths,
  Atlas.Text.Json;

{$SCOPEDENUMS ON}

type
  TCorpusText = (NoList, NoProjects, NoName, BadName, Duplicate, Source, BadRepo, BadProjectFile, Unreadable);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TCorpusText] of TAtlasText = (
    (De: 'Die Korpusliste ist kein JSON-Objekt'; En: 'The corpus list is not a JSON object'),
    (De: 'Die Korpusliste nennt keine Projekte'; En: 'The corpus list names no projects'),
    (De: 'Projekt %d hat keinen Namen'; En: 'Project %d has no name'),
    (De: 'Projektname "%s": nur Buchstaben, Ziffern, ".", "-" und "_"';
    En: 'Project name "%s": only letters, digits, ".", "-" and "_"'),
    (De: 'Projekt "%s" steht doppelt in der Liste'; En: 'Project "%s" is listed twice'),
    (De: 'Projekt "%s" braucht genau eines von "folder" und "repo"';
    En: 'Project "%s" needs exactly one of "folder" and "repo"'),
    (De: 'Projekt "%s": "repo" ist "besitzer/name" auf github.com, nicht "%s"';
    En: 'Project "%s": "repo" is "owner/name" on github.com, not "%s"'),
    (De: 'Projekt "%s": "dproj" muss relativ im Projekt liegen, nicht "%s"';
    En: 'Project "%s": "dproj" must be relative inside the project, not "%s"'),
    (De: 'Keine JSON-Ausgabe von --check: %s'; En: 'No JSON output from --check: %s'));
  cGithub = 'https://github.com/';

function IsNamePart(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := (AText <> '') and (AText <> '.') and (AText <> '..');
  for mChar in AText do
  begin
    if not CharInSet(mChar, ['A'..'Z', 'a'..'z', '0'..'9', '.', '-', '_']) then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Projektdatei relativ ohne ".." und ohne Laufwerk oder Wurzel.</summary>
function IsRelativeFile(const AFile: string): Boolean;
var
  mPart: string;
begin
  Result := not AFile.StartsWith('/') and not AFile.StartsWith('\') and not AFile.Contains(':');
  for mPart in AFile.Replace('\', '/').Split(['/']) do
  begin
    Result := Result and (mPart <> '..');
  end;
end;

/// <summary>Fehler des Projekts AProject (Nummer AIndex ab 1) oder ''.</summary>
function ProjectError(const AProject: TCorpusProject; AIndex: Integer): string;
begin
  Result := '';
  if AProject.Name = '' then
  begin
    Result := cTexts[TCorpusText.NoName].Fmt([AIndex]);
  end
  else if not IsNamePart(AProject.Name) then
  begin
    Result := cTexts[TCorpusText.BadName].Fmt([AProject.Name]);
  end
  else if (AProject.Folder = '') = (AProject.Repo = '') then
  begin
    Result := cTexts[TCorpusText.Source].Fmt([AProject.Name]);
  end
  else if (AProject.Repo <> '') and not TCorpus.IsRepoName(AProject.Repo) then
  begin
    Result := cTexts[TCorpusText.BadRepo].Fmt([AProject.Name, AProject.Repo]);
  end
  else if not IsRelativeFile(AProject.ProjectFile) then
  begin
    Result := cTexts[TCorpusText.BadProjectFile].Fmt([AProject.Name, AProject.ProjectFile]);
  end;
end;

function ProjectOf(AObject: TJSONObject): TCorpusProject;
begin
  Result.Name := TJsonRead.TrimmedText(AObject, 'name');
  Result.Folder := TJsonRead.TrimmedText(AObject, 'folder');
  Result.Repo := TJsonRead.TrimmedText(AObject, 'repo');
  Result.ProjectFile := TJsonRead.TrimmedText(AObject, 'dproj').Replace('\', '/');
  if SameText(Result.ProjectFile, TCorpus.cGenerate) then
  begin
    Result.ProjectFile := '';
  end;
  Result.MemoryMb := TJsonRead.IntOr(AObject, 'memoryMb', TCorpus.cDefaultMemoryMb);
end;

function IsKnown(const AProjects: TArray<TCorpusProject>; const AName: string): Boolean;
var
  mProject: TCorpusProject;
begin
  Result := False;
  for mProject in AProjects do
  begin
    Result := Result or SameText(mProject.Name, AName);
  end;
end;

/// <summary>Projekte aus AItems; ungültige und doppelte mit Meldung in AErrors.</summary>
function ProjectsOf(const AItems: TArray<TJSONObject>; var AErrors: TArray<string>): TArray<TCorpusProject>;
var
  mIndex: Integer;
  mProject: TCorpusProject;
  mError: string;
begin
  Result := nil;
  for mIndex := 0 to High(AItems) do
  begin
    mProject := ProjectOf(AItems[mIndex]);
    mError := ProjectError(mProject, mIndex + 1);
    if (mError = '') and IsKnown(Result, mProject.Name) then
    begin
      mError := cTexts[TCorpusText.Duplicate].Fmt([mProject.Name]);
    end;
    if mError <> '' then
    begin
      AErrors := AErrors + [mError];
    end
    else
    begin
      Result := Result + [mProject];
    end;
  end;
end;

/// <summary>Positiver Wert AName aus AObject, sonst ADefault.</summary>
function PositiveOr(AObject: TJSONObject; const AName: string; ADefault: Integer): Integer;
begin
  Result := TJsonRead.IntOr(AObject, AName, ADefault);
  if Result < 1 then
  begin
    Result := ADefault;
  end;
end;

{ TCorpus }

class function TCorpus.ParseList(const AJson: string; out AErrors: TArray<string>): TCorpusList;
var
  mRoot: TJSONObject;
begin
  AErrors := nil;
  Result := Default(TCorpusList);
  mRoot := TJsonRead.ParseObject(AJson);
  if mRoot = nil then
  begin
    AErrors := [cTexts[TCorpusText.NoList].Text];
    Exit;
  end;
  try
    Result.Parallel := PositiveOr(mRoot, 'parallel', cDefaultParallel);
    Result.MemoryBudgetMb := PositiveOr(mRoot, 'memoryBudgetMb', cDefaultBudgetMb);
    Result.SamplePerRule := PositiveOr(mRoot, 'samplePerRule', cDefaultSample);
    Result.Projects := ProjectsOf(TJsonRead.Objects(mRoot, 'projects'), AErrors);
  finally
    mRoot.Free;
  end;
  if (Result.Projects = nil) and (AErrors = nil) then
  begin
    AErrors := [cTexts[TCorpusText.NoProjects].Text];
  end;
end;

class function TCorpus.IsRepoName(const ARepo: string): Boolean;
var
  mParts: TArray<string>;
begin
  mParts := ARepo.Split(['/']);
  Result := (Length(mParts) = 2) and IsNamePart(mParts[0]) and IsNamePart(mParts[1]);
end;

class function TCorpus.RepoUrl(const ARepo: string): string;
begin
  Result := cGithub + ARepo + '.git';
end;

class function TCorpus.CheckTarget(const AProject: TCorpusProject; const ARoot: string): string;
begin
  Result := ARoot;
  if AProject.ProjectFile <> '' then
  begin
    Result := IncludeTrailingPathDelimiter(ARoot) + AProject.ProjectFile.Replace('/', PathDelim);
  end;
end;

/// <summary>APath ohne "." und "..", mit dem Trenner des Systems.</summary>
function NativePath(const APath: string): string;
begin
  Result := TProjectPaths.Normalize(APath).Replace('\', PathDelim).Replace('/', PathDelim);
end;

/// <summary>APath (absolut oder ab ACheckFolder) relativ zu ARoot mit "/".</summary>
function RelativePath(const APath, ACheckFolder, ARoot: string): string;
begin
  Result := ExtractRelativePath(IncludeTrailingPathDelimiter(NativePath(ARoot)),
    NativePath(TProjectPaths.Combine(ACheckFolder, APath))).Replace('\', '/');
end;

function LineOf(AFinding: TJSONObject): Integer;
begin
  Result := TJsonRead.IntOr(TJsonRead.Obj(TJsonRead.Obj(AFinding, 'range'), 'start'), 'line', 0) + 1;
end;

/// <summary>Hängt die Befunde der Datei AFile an; AFileName ist ihr Pfad relativ zum Projekt.</summary>
procedure AddFindings(var AFindings: TArray<TCorpusFinding>; AFile: TJSONObject; const AProject, AFileName: string);
var
  mItem: TJSONObject;
  mFinding: TCorpusFinding;
begin
  mFinding.Project := AProject;
  mFinding.FileName := AFileName;
  for mItem in TJsonRead.Objects(AFile, 'findings') do
  begin
    mFinding.RuleId := TJsonRead.Text(mItem, 'rule');
    mFinding.Line := LineOf(mItem);
    AFindings := AFindings + [mFinding];
  end;
end;

class function TCorpus.FindingsOf(const AProject, ARoot, ACheckFolder, ACheckJson: string; out AUnits: Integer;
  out AWithoutIndex: Boolean; out AError: string): TArray<TCorpusFinding>;
var
  mRoot: TJSONObject;
  mFile: TJSONObject;
begin
  Result := nil;
  AUnits := 0;
  AError := '';
  mRoot := TJsonRead.ParseObject(ACheckJson);
  try
    AWithoutIndex := TJsonRead.IntOr(mRoot, 'indexUnits', -1) = 0;
    if TJsonRead.Items(mRoot, 'files') = nil then
    begin
      AError := cTexts[TCorpusText.Unreadable].Fmt([Copy(Trim(ACheckJson), 1, 200)]);
      Exit;
    end;
    for mFile in TJsonRead.Objects(mRoot, 'files') do
    begin
      Inc(AUnits);
      AddFindings(Result, mFile, AProject, RelativePath(TJsonRead.Text(mFile, 'path'), ACheckFolder, ARoot));
    end;
  finally
    mRoot.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Findings.Corpus', cTexts);

end.
