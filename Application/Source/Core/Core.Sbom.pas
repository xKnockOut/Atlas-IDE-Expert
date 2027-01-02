/// <summary>Stückliste eines Projekts für --sbom und get_sbom.</summary>
/// <remarks>
/// Host-Rolle Core: Stückliste eines Projekts (#3613) für --sbom und get_sbom. Lädt das Projekt (.dproj) oder die
/// Projekte einer Gruppe (.groupproj) mit Konfiguration und Plattform, wählt die Delphi-Installation wie der Index
/// (delphiVersion, ProjectVersion, neueste), lässt das Framework-Feature Sbom die Stückliste bilden und schreibt sie
/// in die Zieldatei. Der Dateizugriff kommt von der Shell (TCoreSbomHost.Files, Adapters.Sbom.Files).</remarks>
unit Core.Sbom;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Sbom.Contract,
  Core.Workspace.Setup,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Was die Stückliste vom Host braucht, als Core aber nicht selbst erzeugt (docs/Architektur.md,
  /// „Importregeln“).</summary>
  TCoreSbomHost = record
    /// <summary>Installierte Delphi-Versionen und ihre Pfade.</summary>
    Factories: TCoreWorkspaceFactories;
    /// <summary>Dateizugriff der Stückliste (Platte).</summary>
    Files: TFunc<ISbomFiles>;
    /// <summary>Version der Bibliotheken aus Git (#3614): nach vcs.git.path ('' = suchen) und vcs.timeoutSeconds;
    /// nil = keine Version aus Git.</summary>
    Repository: TFunc<string, Integer, ISbomRepository>;
    /// <summary>Jetzt in UTC; nil = die Uhr des Rechners.</summary>
    Clock: TFunc<TDateTime>;
    /// <summary>Netzzugriff für den Abgleich mit OSV.dev (#3616), gemeinsam für alle Projekte des Laufs
    /// (TSbomOutageHttp); nil = nur gemerkte Antworten.</summary>
    Http: ISbomHttp;
    /// <summary>Gemerkte Antworten von OSV.dev; nil = keine.</summary>
    Cache: TFunc<ISbomVulnerabilityCache>;
    /// <summary>Jetzt in UTC, nach Clock oder der Uhr des Rechners.</summary>
    function UtcNow: TDateTime;
  end;

  /// <summary>Auftrag aus --sbom bzw. den Argumenten von get_sbom.</summary>
  TCoreSbomRequest = record
    /// <summary>.dproj, .groupproj, .dpr/.dpk neben einer .dproj oder ein Ordner mit genau einer Projektdatei.
    /// </summary>
    Target: string;
    /// <summary>Konfiguration; '' = Release, sonst die Vorgabe der Projektdatei.</summary>
    Config: string;
    /// <summary>Plattform; '' = Win32, sonst die Vorgabe der Projektdatei.</summary>
    Platform: string;
    /// <summary>Map-Datei; '' = neben der exe suchen. Nur für ein einzelnes Projekt.</summary>
    MapFile: string;
    /// <summary>Zieldatei bei einem Projekt (ein Ordner oder eine Endung auf \ bzw. / nimmt den Vorgabenamen);
    /// bei einer Gruppe der Ordner; '' = neben der exe.</summary>
    OutputFile: string;
    Format: TSbomFormat;
    /// <summary>Nur bilden und berichten, nichts schreiben.</summary>
    DryRun: Boolean;
  end;

  /// <summary>Ergebnis je Projekt.</summary>
  TCoreSbomEntry = record
    ProjectFile: string;
    Document: TSbomDocument;
    /// <summary>Text der Stückliste im gewählten Format.</summary>
    Content: string;
    /// <summary>Zieldatei (auch bei DryRun: wohin sie käme).</summary>
    FileName: string;
    Written: Boolean;
    /// <summary>Wurzel der Delphi-Installation, mit der das Projekt ausgewertet wurde; '' ohne (#573).</summary>
    BdsRoot: string;
    /// <summary>Abgleich mit OSV.dev (TCoreSbomVulnerabilities); Done = False ohne.</summary>
    Vulnerabilities: TSbomVulnerabilityReport;
    /// <summary>Zusammenfassung für den Menschen (TSbom.Summary), nach einem Abgleich gefolgt von dessen Ergebnis.
    /// </summary>
    function Summary(AFormat: TSbomFormat): string;
    /// <summary>Dieselben Angaben als JSON (TSbom.Json).</summary>
    function Json(AFormat: TSbomFormat): string;
  end;

  TCoreSbom = class
  public
    /// <summary>Projektdateien (.dproj) zu ATarget; AIsGroup bei einer .groupproj. False mit Grund in AError.
    /// </summary>
    class function ProjectsOf(const ATarget: string; const AEncodings: IFileEncodings; out AProjects: TArray<string>;
      out AIsGroup: Boolean;
      out AError: string): Boolean; static;
    /// <summary>Einträge aus sbom.components mit aufgelösten Makros ($(Name) aus AVariables) in der Maske; die
    /// Reihenfolge bleibt.</summary>
    class function ExpandedSettings(const AEntries: TArray<TSbomComponentSetting>;
      const AVariables: TArray<TPair<string, string>>): TArray<TSbomComponentSetting>; static;
    /// <summary>Setzt die noch leeren Angaben AConfig und APlatform so, wie die Stückliste des Projekts AProject sie
    /// ohne Angabe wählt: Release und Win32, wenn das Projekt sie hat; sonst bleiben sie leer (Vorgabe der Datei).
    /// </summary>
    class procedure DefaultTarget(const AProject: TProjectInfo; var AConfig, APlatform: string); static;
    /// <summary>Stückliste je Projekt bilden und, außer bei DryRun, schreiben. False mit Grund in AError, wenn das
    /// Ziel fehlt, ein Projekt sich nicht lesen oder die Zieldatei sich nicht schreiben lässt; AEntries enthält
    /// dann, was bis dahin entstand.</summary>
    class function Run(const ARequest: TCoreSbomRequest; const ASettings: TServerSettings;
      const AHost: TCoreSbomHost; out AEntries: TArray<TCoreSbomEntry>; out AError: string): Boolean; static;
    /// <summary>DLLs, die nur neben der exe einer anderen aktivierten Windows-Plattform des Projekts AProjectFile
    /// liegen (oder dort in anderer Fassung) und in der Stückliste ADocument deshalb fehlen. Die Quelltexte liest das
    /// nicht noch einmal: Die ladende Unit kommt aus ADocument.</summary>
    class function LibrariesOfOtherPlatforms(const AProjectFile: string; const ADocument: TSbomDocument;
      const ASettings: TServerSettings; const AHost: TCoreSbomHost): TArray<TSbomComponent>; static;
  end;

implementation

uses
  System.DateUtils,
  System.IOUtils,
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Index.ProjectFiles,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Product.Version,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Sbom.Root,
  Atlas.Common.Sbom.Vulnerabilities,
  Core.Bootstrap,
  Core.ProjectInstallation,
  Atlas.Common.Sbom.Settings;

{$SCOPEDENUMS ON}

type
  TCoreSbomText = (TargetMissing, NoProject, SeveralProjects, EmptyGroup, MapForGroup, OutputForGroup,
    NotWritten, NotReadable);

const
  cTexts: array[TCoreSbomText] of TAtlasText = (
    (De: 'Ziel nicht gefunden: %s'; En: 'Target not found: %s'),
    (De: 'Keine Projektdatei (.dproj) zu %s'; En: 'No project file (.dproj) for %s'),
    (De: 'Mehrere Projektdateien in %s; die gewünschte nennen'; En: 'Several project files in %s; name the one wanted'),
    (De: 'Die Projektgruppe %s enthält kein Projekt'; En: 'The project group %s contains no project'),
    (De: 'Eine Map-Datei gilt für ein einzelnes Projekt, nicht für eine Projektgruppe';
    En: 'A map file applies to a single project, not to a project group'),
    (De: 'Für eine Projektgruppe ist das Ziel ein Ordner; "%s" ist eine Datei';
    En: 'For a project group the target is a folder; "%s" is a file'),
    (De: 'Stückliste nicht geschrieben (%s): %s'; En: 'SBOM not written (%s): %s'),
    (De: 'Projekt nicht lesbar: %s'; En: 'Project not readable: %s'));

  cDefaultConfig = 'Release';
  cDefaultPlatform = 'Win32';
  /// <summary>So beginnen die Namen der Windows-Plattformen (Win32, Win64, Win64x, WinARM64EC).</summary>
  cWindowsPrefix = 'Win';
  /// <summary>Makro für den Ordner des Katalogs von GetIt; in den Variablen der Installation steht es nicht.</summary>
  cCatalogRepository = 'BDSCatalogRepository';

type
  /// <summary>Ein Lauf: der Auftrag, die Einstellungen und der Host; ein Projekt nach dem anderen.</summary>
  TSbomJob = class
  private
    FRequest: TCoreSbomRequest;
    FSettings: TServerSettings;
    FHost: TCoreSbomHost;
    FIsGroup: Boolean;
    /// <summary>Installation zum gerade bearbeiteten Projekt.</summary>
    FInstallation: TProjectInstallation;
    FConfig: string;
    FPlatform: string;
    function ReadProject(const AFile: string): TProjectInfo;
    function ChooseTarget(const AProjectFile: string; out AError: string): Boolean;
    function InputsFor(const AProjectFile: string; const AGroup: TArray<string>): TSbomInputs;
    function MacroVariables: TArray<TPair<string, string>>;
    function SettingsFor: TArray<TSbomComponentSetting>;
    function TargetFor(const AProject: TProjectInfo; const ADocument: TSbomDocument): string;
  public
    constructor Create(const ARequest: TCoreSbomRequest; const ASettings: TServerSettings;
      const AHost: TCoreSbomHost; AIsGroup: Boolean);
    function Prepare(const AProjectFile: string; out AError: string): Boolean;
    function Build(const AProjectFile: string; const AGroup: TArray<string>; out AEntry: TCoreSbomEntry;
      out AError: string): Boolean;
    /// <summary>Siehe TCoreSbom.LibrariesOfOtherPlatforms.</summary>
    function OtherLibraries(const AProjectFile: string; const ADocument: TSbomDocument): TArray<TSbomComponent>;
  end;

function ProjectOfFolder(const AFolder: string; out AProject: string; out AError: string): Boolean;
var
  mGroups, mProjects: TArray<string>;
begin
  Result := True;
  AProject := '';
  mGroups := TDirectory.GetFiles(AFolder, '*.groupproj');
  mProjects := TDirectory.GetFiles(AFolder, '*.dproj');
  if Length(mGroups) = 1 then
  begin
    AProject := mGroups[0];
  end
  else if (Length(mGroups) = 0) and (Length(mProjects) = 1) then
  begin
    AProject := mProjects[0];
  end
  else
  begin
    Result := False;
    if Length(mGroups) + Length(mProjects) = 0 then
    begin
      AError := cTexts[TCoreSbomText.NoProject].Fmt([AFolder]);
    end
    else
    begin
      AError := cTexts[TCoreSbomText.SeveralProjects].Fmt([AFolder]);
    end;
  end;
end;

/// <summary>Die .dproj zu einer .dpr oder .dpk gleichen Namens.</summary>
function ProjectOfSource(const ASource: string): string;
begin
  Result := ChangeFileExt(ASource, '.dproj');
end;

{ TCoreSbomHost }

function TCoreSbomHost.UtcNow: TDateTime;
begin
  if Assigned(Clock) then
  begin
    Result := Clock();
  end
  else
  begin
    Result := TTimeZone.Local.ToUniversalTime(Now);
  end;
end;

{ TCoreSbomEntry }

function TCoreSbomEntry.Summary(AFormat: TSbomFormat): string;
begin
  Result := TSbom.Summary(Document, AFormat, FileName, Written);
  if Vulnerabilities.Done then
  begin
    Result := Result + sLineBreak + TSbomVulnerabilities.Text(Vulnerabilities);
  end;
end;

function TCoreSbomEntry.Json(AFormat: TSbomFormat): string;
begin
  Result := TSbom.Json(Document, AFormat, FileName, Written, Vulnerabilities);
end;

{ TCoreSbom }

class function TCoreSbom.ExpandedSettings(const AEntries: TArray<TSbomComponentSetting>;
  const AVariables: TArray<TPair<string, string>>): TArray<TSbomComponentSetting>;
var
  mEntry, mExpanded: TSbomComponentSetting;
begin
  Result := nil;
  for mEntry in AEntries do
  begin
    mExpanded := mEntry;
    mExpanded.Match := TProjectPaths.ExpandVariables(mEntry.Match, AVariables);
    Result := Result + [mExpanded];
  end;
end;

class procedure TCoreSbom.DefaultTarget(const AProject: TProjectInfo; var AConfig, APlatform: string);
begin
  if (AConfig = '') and (IndexText(cDefaultConfig, AProject.Configs) >= 0) then
  begin
    AConfig := cDefaultConfig;
  end;
  if (APlatform = '') and (IndexText(cDefaultPlatform, AProject.Platforms) >= 0) then
  begin
    APlatform := cDefaultPlatform;
  end;
end;

class function TCoreSbom.ProjectsOf(const ATarget: string; const AEncodings: IFileEncodings;
  out AProjects: TArray<string>; out AIsGroup: Boolean;
  out AError: string): Boolean;
var
  mTarget, mExtension, mFound: string;
begin
  AProjects := nil;
  AIsGroup := False;
  AError := '';
  mTarget := TPath.GetFullPath(ATarget);
  if TDirectory.Exists(mTarget) then
  begin
    if not ProjectOfFolder(mTarget, mFound, AError) then
    begin
      Exit(False);
    end;
    mTarget := mFound;
  end;
  mExtension := LowerCase(ExtractFileExt(mTarget));
  if (mExtension = '.dpr') or (mExtension = '.dpk') then
  begin
    mTarget := ProjectOfSource(mTarget);
    mExtension := '.dproj';
  end;
  if not TFile.Exists(mTarget) then
  begin
    AError := cTexts[TCoreSbomText.TargetMissing].Fmt([ATarget]);
    Exit(False);
  end;
  AIsGroup := mExtension = '.groupproj';
  if AIsGroup then
  begin
    AProjects := TCoreBootstrap.LoadGroup(mTarget, AEncodings, nil);
    if Length(AProjects) = 0 then
    begin
      AError := cTexts[TCoreSbomText.EmptyGroup].Fmt([ATarget]);
    end;
  end
  else
  begin
    AProjects := TArray<string>.Create(mTarget);
  end;
  Result := Length(AProjects) > 0;
end;

class function TCoreSbom.Run(const ARequest: TCoreSbomRequest; const ASettings: TServerSettings;
  const AHost: TCoreSbomHost; out AEntries: TArray<TCoreSbomEntry>; out AError: string): Boolean;
var
  mProjects: TArray<string>;
  mIsGroup: Boolean;
  mJob: TSbomJob;
  mProject: string;
  mEntry: TCoreSbomEntry;
begin
  AEntries := nil;
  Result := ProjectsOf(ARequest.Target, AHost.Factories.Encodings, mProjects, mIsGroup, AError);
  if not Result then
  begin
    Exit;
  end;
  if mIsGroup and (ARequest.MapFile <> '') then
  begin
    AError := cTexts[TCoreSbomText.MapForGroup].Text;
    Exit(False);
  end;
  if mIsGroup and (ARequest.OutputFile <> '') and TFile.Exists(ARequest.OutputFile) then
  begin
    AError := cTexts[TCoreSbomText.OutputForGroup].Fmt([ARequest.OutputFile]);
    Exit(False);
  end;
  mJob := TSbomJob.Create(ARequest, ASettings, AHost, mIsGroup);
  try
    for mProject in mProjects do
    begin
      if not mJob.Build(mProject, mProjects, mEntry, AError) then
      begin
        Exit(False);
      end;
      AEntries := AEntries + [mEntry];
    end;
  finally
    mJob.Free;
  end;
end;

class function TCoreSbom.LibrariesOfOtherPlatforms(const AProjectFile: string; const ADocument: TSbomDocument;
  const ASettings: TServerSettings; const AHost: TCoreSbomHost): TArray<TSbomComponent>;
var
  mRequest: TCoreSbomRequest;
  mJob: TSbomJob;
begin
  mRequest := Default(TCoreSbomRequest);
  mRequest.Config := ADocument.Config;
  mRequest.Platform := ADocument.Platform;
  mJob := TSbomJob.Create(mRequest, ASettings, AHost, False);
  try
    Result := mJob.OtherLibraries(AProjectFile, ADocument);
  finally
    mJob.Free;
  end;
end;

{ TSbomJob }

constructor TSbomJob.Create(const ARequest: TCoreSbomRequest; const ASettings: TServerSettings;
  const AHost: TCoreSbomHost; AIsGroup: Boolean);
begin
  inherited Create;
  FRequest := ARequest;
  FSettings := ASettings;
  FHost := AHost;
  FIsGroup := AIsGroup;
end;

function TSbomJob.ReadProject(const AFile: string): TProjectInfo;
begin
  Result := FInstallation.ReadProject(AFile, FConfig, FPlatform);
end;

/// <summary>Konfiguration und Plattform: wie angegeben, sonst Release und Win32, wenn das Projekt sie hat, sonst
/// die Vorgabe der Datei.</summary>
function TSbomJob.ChooseTarget(const AProjectFile: string; out AError: string): Boolean;
var
  mProject: TProjectInfo;
begin
  FConfig := '';
  FPlatform := '';
  mProject := ReadProject(AProjectFile);
  FConfig := FRequest.Config;
  FPlatform := FRequest.Platform;
  TCoreSbom.DefaultTarget(mProject, FConfig, FPlatform);
  AError := TDprojReader.CheckTarget(mProject, FConfig, FPlatform);
  Result := AError = '';
end;

function TSbomJob.Prepare(const AProjectFile: string; out AError: string): Boolean;
begin
  // Ohne lesbare Installation bleiben Fundort und Namen der Units; Version und Wurzel der Installation fehlen.
  FInstallation := TProjectInstallation.Choose(AProjectFile, FSettings.DelphiVersion, FHost.Factories);
  Result := ChooseTarget(AProjectFile, AError);
end;

function TSbomJob.InputsFor(const AProjectFile: string; const AGroup: TArray<string>): TSbomInputs;
var
  mOther: string;
begin
  Result := Default(TSbomInputs);
  Result.Project := ReadProject(AProjectFile);
  Result.Defines := TIndexProjectFiles.Defines(Result.Project, FInstallation.Version);
  Result.LibraryDefines := TIndexProjectFiles.LibraryDefines(Result.Project, FInstallation.Version);
  if FInstallation.Paths <> nil then
  begin
    Result.LibraryPaths := FInstallation.Paths.LibraryPaths(Result.Project.Platform) +
      FInstallation.Paths.BrowsingPaths(Result.Project.Platform);
    Result.BdsRoot := FInstallation.BdsRoot;
    Result.BdsVersion := FInstallation.Version;
  end;
  for mOther in AGroup do
  begin
    if not TPathKeys.Same(TPath.GetFullPath(mOther), TPath.GetFullPath(AProjectFile)) then
    begin
      Result.GroupProjects := Result.GroupProjects + [ReadProject(mOther)];
    end;
  end;
  Result.MapFile := FRequest.MapFile;
  Result.Files := FHost.Files();
  if Assigned(FHost.Repository) then
  begin
    Result.Repository := FHost.Repository(FSettings.VcsGitPath, FSettings.VcsTimeoutSeconds);
  end;
  Result.Settings := SettingsFor;
  Result.ToolName := TProductVersion.cName;
  Result.ToolVersion := TProductVersion.cVersion;
  Result.Timestamp := FHost.UtcNow;
end;

/// <summary>Variablen für die Masken aus sbom.components: die der Installation und der Ordner des Katalogs von GetIt
/// (BDSCatalogRepository), den nur die IDE selbst setzt.</summary>
function TSbomJob.MacroVariables: TArray<TPair<string, string>>;
var
  mPair: TPair<string, string>;
  mKnown: Boolean;
begin
  Result := nil;
  if FInstallation.Paths <> nil then
  begin
    Result := FInstallation.Paths.Variables;
  end;
  mKnown := False;
  for mPair in Result do
  begin
    mKnown := mKnown or SameText(mPair.Key, cCatalogRepository);
  end;
  if (FInstallation.Version <> '') and not mKnown then
  begin
    Result := Result + [TPair<string, string>.Create(cCatalogRepository,
      IncludeTrailingPathDelimiter(TPath.GetDocumentsPath) + 'Embarcadero' + PathDelim + 'Studio' + PathDelim +
      FInstallation.Version + PathDelim + 'CatalogRepository')];
  end;
end;

/// <summary>Einträge aus sbom.components (Projekt vor global, schon in dieser Reihenfolge) mit aufgelösten Makros
/// in der Maske.</summary>
function TSbomJob.SettingsFor: TArray<TSbomComponentSetting>;
begin
  Result := TCoreSbom.ExpandedSettings(TSbomSettings.From(FSettings).Components, MacroVariables);
end;

/// <summary>Zieldatei: bei einer Gruppe oder einem Ordner als Ziel der Vorgabename dort, sonst die genannte Datei;
/// ohne Angabe der Vorgabename neben der exe.</summary>
function TSbomJob.TargetFor(const AProject: TProjectInfo; const ADocument: TSbomDocument): string;
var
  mTarget, mName: string;
begin
  mName := TSbom.DefaultFileName(ADocument, FRequest.Format);
  mTarget := FRequest.OutputFile;
  if mTarget = '' then
  begin
    Exit(TPath.Combine(TSbom.OutputFolder(AProject), mName));
  end;
  mTarget := TPath.GetFullPath(mTarget);
  if FIsGroup or TDirectory.Exists(mTarget) or EndsText(PathDelim, FRequest.OutputFile) or
    EndsText('/', FRequest.OutputFile) then
  begin
    Result := TPath.Combine(mTarget, mName);
  end
  else
  begin
    Result := mTarget;
  end;
end;

function TSbomJob.Build(const AProjectFile: string; const AGroup: TArray<string>; out AEntry: TCoreSbomEntry;
  out AError: string): Boolean;
var
  mInputs: TSbomInputs;
begin
  AEntry := Default(TCoreSbomEntry);
  AEntry.ProjectFile := AProjectFile;
  try
    Result := Prepare(AProjectFile, AError);
    if not Result then
    begin
      Exit;
    end;
    mInputs := InputsFor(AProjectFile, AGroup);
  except
    on E: EProjectError do
    begin
      AError := cTexts[TCoreSbomText.NotReadable].Fmt([E.Message]);
      Exit(False);
    end;
  end;
  AEntry.BdsRoot := mInputs.BdsRoot;
  AEntry.Document := TSbom.Build(mInputs);
  AEntry.Content := TSbom.Render(AEntry.Document, FRequest.Format);
  AEntry.FileName := TargetFor(mInputs.Project, AEntry.Document);
  if FRequest.DryRun then
  begin
    Exit(True);
  end;
  ForceDirectories(ExtractFileDir(AEntry.FileName));
  Result := TAtomicFile.TryWriteBytes(AEntry.FileName, TEncoding.UTF8.GetBytes(AEntry.Content), AError);
  AEntry.Written := Result;
  if not Result then
  begin
    AError := cTexts[TCoreSbomText.NotWritten].Fmt([ExtractFileName(AEntry.FileName), AError]);
  end;
end;

/// <summary>AComponents enthält die DLL ALibrary schon in derselben Fassung; sonst bekommt ALibrary die ladende Unit
/// der gleichnamigen DLL.</summary>
function KnownLibrary(const AComponents: TArray<TSbomComponent>; var ALibrary: TSbomComponent): Boolean;
var
  mComponent: TSbomComponent;
begin
  Result := False;
  for mComponent in AComponents do
  begin
    if (mComponent.Kind = ALibrary.Kind) and SameText(mComponent.Name, ALibrary.Name) then
    begin
      ALibrary.LoadedBy := mComponent.LoadedBy;
      Result := Result or (mComponent.Version = ALibrary.Version);
    end;
  end;
end;

function TSbomJob.OtherLibraries(const AProjectFile: string; const ADocument: TSbomDocument): TArray<TSbomComponent>;
var
  mProject: TProjectInfo;
  mPlatform, mError: string;
  mFiles: ISbomFiles;
  mLibrary, mFound: TSbomComponent;
begin
  Result := nil;
  if not Prepare(AProjectFile, mError) then
  begin
    Exit;
  end;
  mFiles := FHost.Files();
  mProject := ReadProject(AProjectFile);
  for mPlatform in mProject.Platforms do
  begin
    if not StartsText(cWindowsPrefix, mPlatform) or SameText(mPlatform, ADocument.Platform) then
    begin
      Continue;
    end;
    FPlatform := mPlatform;
    for mFound in TSbom.LibrariesBesideExe(mFiles, ReadProject(AProjectFile)) do
    begin
      mLibrary := mFound;
      if not KnownLibrary(ADocument.Components + Result, mLibrary) then
      begin
        Result := Result + [mLibrary];
      end;
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Sbom', cTexts);

end.
