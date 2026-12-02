unit Atlas.IDE.Build.Tasks.Projects;

// Projektaufgaben (#900): was der Läufer (Atlas.IDE.Build.Tasks.Runner) über Projekte und Dateien wissen muss,
// ohne die IDE:
// - Aufgaben eines Projekts aus atlas.json neben der .dproj und der globalen
//   %APPDATA%\Atlas\settings.json (Projekt vor global) und ein Stand der
//   beiden Dateien (SignatureOf), an dem der Läufer Änderungen merkt.
// - Suchpfad eines Projekts für das Auflösen von Pfaden der Ausgabe (SearchPathOf).
// - TAtlasTaskNames merkt sich die Namen der Aufgaben je Projekt, bis sich
//   eine der Dateien ändert (Schnellaktion der Willkommensseite).
// Projektdateien, Variablen und Meldungen der IDE reicht die Shell (Atlas.IDE.Build.Shell.Tasks).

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
    /// <summary>Stand von atlas.json des Projekts und der globalen Datei.</summary>
    class function SignatureOf(const AProject: string): string; static;
    /// <summary>Aufgaben des Projekts AProject (.dproj; '' = nur global); AIssues nennt verworfene Einträge in
    /// der Sprache der Oberfläche.</summary>
    class function DefinitionsOf(const AProject: string; out AIssues: TArray<string>): TAtlasTaskDefinitions;
      static;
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
    constructor Create;
    destructor Destroy; override;
    function NamesOf(const AProject: string): TArray<string>;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Settings.Layers,
  Atlas.IDE.Build.Tasks.Definitions,
  Atlas.IDE.Build.Tasks.Runs,
  Atlas.IDE.Build.Tasks.Texts;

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
  Result := TPath.Combine(TPath.Combine(GetEnvironmentVariable('APPDATA'), 'Atlas'), TAtlasTaskHistory.cFileName);
end;

class function TAtlasTaskProjects.GlobalFile: string;
begin
  Result := TAtlasSettingsFiles.GlobalFile(GetEnvironmentVariable('APPDATA'));
end;

class function TAtlasTaskProjects.KeyOf(const AProject: string): string;
begin
  Result := AProject;
  if Result = '' then
  begin
    Result := cNoProject;
  end;
end;

class function TAtlasTaskProjects.SignatureOf(const AProject: string): string;
var
  mProjectFile: string;
begin
  mProjectFile := '';
  if AProject <> '' then
  begin
    mProjectFile := TPath.Combine(ExtractFileDir(AProject), TAtlasSettingsFiles.cProjectName);
  end;
  Result := AnsiLowerCase(AProject) + '|' + Stamp(mProjectFile) + '|' + Stamp(GlobalFile);
end;

class function TAtlasTaskProjects.DefinitionsOf(const AProject: string; out AIssues: TArray<string>):
  TAtlasTaskDefinitions;
var
  mHasBom: Boolean;
  mOwn, mGlobal: TAtlasTaskDefinitions;
  mIssues: TAtlasTaskIssues;
  mIssue: TAtlasTaskIssue;
begin
  AIssues := nil;
  mIssues := nil;
  mOwn := nil;
  if AProject <> '' then
  begin
    mOwn := TAtlasTasks.Parse(TAtlasTextFile.LoadIfExists(TPath.Combine(ExtractFileDir(AProject),
      TAtlasSettingsFiles.cProjectName), mHasBom), False, mIssues);
  end;
  mGlobal := TAtlasTasks.Parse(TAtlasTextFile.LoadIfExists(GlobalFile, mHasBom), True, mIssues);
  Result := TAtlasTasks.Merge(mOwn, mGlobal);
  for mIssue in mIssues do
  begin
    AIssues := AIssues + [TAtlasTaskTexts.Issue(mIssue)];
  end;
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

function TAtlasTaskNames.NamesOf(const AProject: string): TArray<string>;
var
  mKey, mSignature, mKnown: string;
  mIssues: TArray<string>;
  mTask: TAtlasTaskDefinition;
begin
  mKey := AnsiLowerCase(AProject);
  mSignature := TAtlasTaskProjects.SignatureOf(AProject);
  if FSignatures.TryGetValue(mKey, mKnown) and (mKnown = mSignature) and FNames.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := nil;
  for mTask in TAtlasTaskProjects.DefinitionsOf(AProject, mIssues) do
  begin
    Result := Result + [mTask.Name];
  end;
  FSignatures.AddOrSetValue(mKey, mSignature);
  FNames.AddOrSetValue(mKey, Result);
end;

end.
