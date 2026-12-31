/// <summary>Was der Aufgabenläufer über Projekte und Dateien wissen muss, ohne die IDE: Aufgaben aus den atlas.json und
/// ihr Stand.</summary>
/// <remarks>
/// Projektaufgaben (#900): was der Läufer (Atlas.IDE.Build.Tasks.Providers.Runner) über Projekte und Dateien wissen
/// muss, ohne die IDE:
/// - Aufgaben eines Projekts aus atlas.json neben der .dproj, atlas.json neben der .groupproj der geöffneten
///   Projektgruppe (#2297) und der globalen %APPDATA%\Atlas\settings.json (Projekt vor Gruppe vor global) und ein
///   Stand der drei Dateien (SignatureOf), an dem der Läufer Änderungen merkt. Welche Gruppe gilt, sagt die IDE
///   (die gerade geöffnete, wenn sie das Projekt enthält); dieser Teil bekommt nur die .groupproj.
/// - Suchpfad eines Projekts für das Auflösen von Pfaden der Ausgabe (SearchPathOf).
/// - TAtlasTaskNames merkt sich die Namen der Aufgaben je Projekt, bis sich
///   eine der Dateien ändert (Schnellaktion der Willkommensseite).
/// Projektdateien, Variablen und Meldungen der IDE reicht die Shell (Atlas.IDE.Build.Shell.Tasks).</remarks>
unit Atlas.IDE.Build.Tasks.Internals.Projects;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Build.Tasks.Contract;

type
  TAtlasTaskProjects = class
  public const
    /// <summary>Schlüssel der Läufe ohne Projekt (nur globale Aufgaben).</summary>
    cNoProject = '(global)';
  public
    /// <summary>tasks.json in %APPDATA%\Atlas (Verlauf).</summary>
    class function HistoryFile: string; static;
    /// <summary>Globale settings.json in %APPDATA%\Atlas.</summary>
    class function GlobalFile: string; static;
    /// <summary>AProject, '' als NoProject.</summary>
    class function KeyOf(const AProject: string): string; static;
    /// <summary>atlas.json neben der .groupproj AGroupFile, die für das Projekt AProject gilt; '' ohne Gruppe und
    /// wenn das Projekt in demselben Ordner liegt (dann ist es die Datei des Projekts).</summary>
    class function GroupTasksFile(const AGroupFile, AProject: string): string; static;
    /// <summary>Stand von atlas.json des Projekts, der Gruppe (AGroupFile = .groupproj, '' ohne) und der globalen
    /// Datei.</summary>
    class function SignatureOf(const AProject, AGroupFile: string): string; static;
    /// <summary>Aufgaben des Projekts AProject (.dproj; '' = nur global) in der geöffneten Gruppe AGroupFile
    /// (.groupproj; '' = ohne Gruppe); AIssues nennt verworfene Einträge mit ihrer Datei in der Sprache der
    /// Oberfläche.</summary>
    class function DefinitionsOf(const AProject, AGroupFile: string; out AIssues: TArray<string>):
      TAtlasTaskDefinitions; static;
    /// <summary>Suchpfad mit Ordnern relativ zu AFolder; Makros wie $(BDS) setzt er nicht ein, solche Einträge
    /// bleiben weg.</summary>
    class function SearchPathOf(const AEntries: TArray<string>; const AFolder: string): TArray<string>; static;
  end;

  /// <summary>Namen der Aufgaben je Projekt, neu gelesen nur nach Änderung der Dateien.</summary>
  TAtlasTaskNames = class
  private
    FSignatures: TDictionary<string, string>;
    FNames: TDictionary<string, TArray<string>>;
  public
    /// <summary>Legt die leeren Merklisten an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Namen der Aufgaben von AProject mit der Gruppe AGroupFile; neu gelesen nur, wenn sich der Stand der
    /// Dateien geändert hat.</summary>
    function NamesOf(const AProject, AGroupFile: string): TArray<string>;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Settings.Layers,
  Atlas.IDE.Build.Tasks.Internals.Definitions,
  Atlas.IDE.Build.Tasks.Internals.Runs,
  Atlas.IDE.Build.Tasks.Internals.Texts,
  Atlas.Text.AppData,
  Atlas.Text.PathKeys;

function Stamp(const AFileName: string): string;
var
  mAge: TDateTime;
begin
  if (AFileName <> '') and FileAge(AFileName, mAge) then
  begin
    Result := FloatToStr(mAge, TFormatSettings.Invariant);
  end
  else
  begin
    Result := '-';
  end;
end;

{ TAtlasTaskProjects }

class function TAtlasTaskProjects.HistoryFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Roaming, 'Atlas'), TAtlasTaskHistory.cFileName);
end;

class function TAtlasTaskProjects.GlobalFile: string;
begin
  Result := TAtlasSettingsFiles.GlobalFile(TAppData.Roaming);
end;

class function TAtlasTaskProjects.KeyOf(const AProject: string): string;
begin
  Result := AProject;
  if Result = '' then
  begin
    Result := cNoProject;
  end;
end;

class function TAtlasTaskProjects.GroupTasksFile(const AGroupFile, AProject: string): string;
begin
  Result := '';
  if (AGroupFile = '') or (AProject = '') then
  begin
    Exit;
  end;
  Result := TPath.Combine(ExtractFileDir(AGroupFile), TAtlasSettingsFiles.cProjectName);
  // Gruppe und Projekt in einem Ordner: dieselbe Datei, die zählt als die des Projekts.
  if SameText(Result, TAtlasSettingsFiles.ProjectFile(AProject)) then
  begin
    Result := '';
  end;
end;

class function TAtlasTaskProjects.SignatureOf(const AProject, AGroupFile: string): string;
var
  mGroupFile: string;
begin
  mGroupFile := GroupTasksFile(AGroupFile, AProject);
  Result := TPathKeys.KeyOf(AProject) + '|' + Stamp(TAtlasSettingsFiles.ProjectFile(AProject)) + '|' +
    TPathKeys.KeyOf(mGroupFile) + '|' + Stamp(mGroupFile) + '|' + Stamp(GlobalFile);
end;

/// <summary>Aufgaben aus der Datei AFileName als AOrigin; die verworfenen Einträge kommen mit AFileLabel an
/// AIssues.</summary>
function ReadSource(const AFileName: string; AOrigin: TAtlasTaskOrigin; const AFileLabel: string;
  var AIssues: TArray<string>): TAtlasTaskDefinitions;
var
  mHasBom: Boolean;
  mIssues: TAtlasTaskIssues;
  mIssue: TAtlasTaskIssue;
begin
  mIssues := nil;
  Result := TAtlasTasks.Parse(TAtlasTextFile.LoadIfExists(AFileName, mHasBom), AOrigin, mIssues);
  for mIssue in mIssues do
  begin
    AIssues := AIssues + [TAtlasTaskTexts.IssueLine(AFileLabel, mIssue)];
  end;
end;

class function TAtlasTaskProjects.DefinitionsOf(const AProject, AGroupFile: string; out AIssues: TArray<string>):
  TAtlasTaskDefinitions;
var
  mOwn, mGroup, mGlobal: TAtlasTaskDefinitions;
  mGroupFile: string;
begin
  AIssues := nil;
  mGroupFile := GroupTasksFile(AGroupFile, AProject);
  mOwn := ReadSource(TAtlasSettingsFiles.ProjectFile(AProject), TAtlasTaskOrigin.Project,
    TAtlasTaskTexts.ProjectFileLabel(AProject), AIssues);
  mGroup := ReadSource(mGroupFile, TAtlasTaskOrigin.Group, TAtlasTaskTexts.GroupFileLabel(AGroupFile), AIssues);
  mGlobal := ReadSource(GlobalFile, TAtlasTaskOrigin.Global, TAtlasTaskTexts.GlobalFileLabel, AIssues);
  Result := TAtlasTasks.Merge(mOwn, mGroup, mGlobal);
end;

class function TAtlasTaskProjects.SearchPathOf(const AEntries: TArray<string>; const AFolder: string):
  TArray<string>;
var
  mEntry: string;
begin
  Result := nil;
  for mEntry in AEntries do
  begin
    if (mEntry = '') or (Pos('$(', mEntry) > 0) then
    begin
      Continue;
    end;
    if TPath.IsPathRooted(mEntry) then
    begin
      Result := Result + [mEntry];
    end
    else
    begin
      Result := Result + [TPath.Combine(AFolder, mEntry)];
    end;
  end;
end;

{ TAtlasTaskNames }

constructor TAtlasTaskNames.Create;
begin
  inherited Create;
  FSignatures := TDictionary<string, string>.Create;
  FNames := TDictionary<string, TArray<string>>.Create;
end;

destructor TAtlasTaskNames.Destroy;
begin
  FreeAndNil(FNames);
  FreeAndNil(FSignatures);
  inherited Destroy;
end;

function TAtlasTaskNames.NamesOf(const AProject, AGroupFile: string): TArray<string>;
var
  mKey, mSignature, mKnown: string;
  mIssues: TArray<string>;
  mTask: TAtlasTaskDefinition;
begin
  mKey := TPathKeys.KeyOf(AProject);
  mSignature := TAtlasTaskProjects.SignatureOf(AProject, AGroupFile);
  if FSignatures.TryGetValue(mKey, mKnown) and (mKnown = mSignature) and FNames.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := nil;
  for mTask in TAtlasTaskProjects.DefinitionsOf(AProject, AGroupFile, mIssues) do
  begin
    Result := Result + [mTask.Name];
  end;
  FSignatures.AddOrSetValue(mKey, mSignature);
  FNames.AddOrSetValue(mKey, Result);
end;

end.
