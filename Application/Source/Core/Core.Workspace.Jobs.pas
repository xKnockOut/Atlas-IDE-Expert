/// <summary>Aufträge aus dem geladenen Projekt: Compilerlauf, Suche fehlender Units und die Baseline des
/// Ordners.</summary>
/// <remarks>
/// Host-Rolle Core: Aufträge aus dem geladenen Projekt eines Arbeitsbereichs. Compilerlauf (#40, #261), Suche
/// nach einer Unit, die der Compiler nicht fand (#550), und die atlas-baseline.json des Ordners (#97).</remarks>
unit Core.Workspace.Jobs;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.MissingUnit,
  Atlas.Common.Findings.Contract.Baseline,
  Core.Compiler,
  Core.Workspace.Setup,
  Core.Workspace.State,
  Atlas.Common.Compiler.Settings;

type
  TCoreWorkspaceJobs = class
  public
    /// <summary>Compilerlauf für AProject (#40, #261): Aufruf von dcc32/dcc64, Projekt, Plattform, Installation
    /// und ASettings. Ob dcc da und nutzbar ist, prüft der Aufrufer (TCoreCompilerEditions). False mit Grund in
    /// AError ohne Installation oder unterstützte Plattform.</summary>
    class function CompileJobOf(const AProject: TProjectInfo; const AInstall: TCoreInstallInfo;
      const ASettings: TCompilerSettings; out AJob: TCoreCompileJob; out AError: string): Boolean; static;
    /// <summary>Suche nach einer Unit, die der Compiler nicht fand (#550): AProject, alle Konfigurationen und
    /// Plattformen der .dproj, Bibliothekspfade und Ordnerzugriff. Gruppe und Index ergänzt der Aufrufer.</summary>
    class function MissingUnitSetupOf(const AProject: TProjectInfo; const AInstall: TCoreInstallInfo;
      const AFactories: TCoreWorkspaceFactories): TMissingUnitSetup; static;
  end;

  /// <summary>atlas-baseline.json eines Ordners (#97), neu gelesen, sobald sich die Datei ändert. Threadsicher.
  /// </summary>
  TCoreBaselineFile = class
  private
    FRoot: string;
    FName: string;
    FLogger: ILogger;
    FLock: TObject;
    FBaseline: IRuleBaseline;
    FTime: TDateTime;
    /// <summary>Liest die Baseline aus AFileName; ein Fehler kommt ins Protokoll.</summary>
    procedure Read(const AFileName: string);
  public
    /// <summary>Baseline des Arbeitsbereichs AName unter ARoot.</summary>
    constructor Create(const ARoot, AName: string; const ALogger: ILogger);
    destructor Destroy; override;
    /// <summary>nil ohne oder bei ungültiger Datei.</summary>
    function Current: IRuleBaseline;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.CommandLine,
  Atlas.Common.Projects.DprojReader,
  Core.Workspace.Listings,
  Atlas.Text.LogMarks,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Configuration.Files,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Documents.Contract;

type
{$SCOPEDENUMS ON}
  TWorkspaceJobText = (NoDelphi);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TWorkspaceJobText] of TAtlasText = (
    (De: 'Delphi-Installation nicht gefunden'; En: 'Delphi installation not found'));

{ TCoreWorkspaceJobs }

class function TCoreWorkspaceJobs.CompileJobOf(const AProject: TProjectInfo; const AInstall: TCoreInstallInfo;
  const ASettings: TCompilerSettings; out AJob: TCoreCompileJob; out AError: string): Boolean;
var
  mOutputDir: string;
begin
  AJob := Default(TCoreCompileJob);
  AJob.Settings := ASettings;
  AError := '';
  if AInstall.BdsRoot = '' then
  begin
    AError := cTexts[TWorkspaceJobText.NoDelphi].Text;
    Exit(False);
  end;
  // Eigener Ausgabeordner je Projekt, Plattform und Konfiguration; der Build des Entwicklers bleibt unberührt.
  mOutputDir := TPath.Combine(TPath.GetTempPath, Format('Atlas\dcc-%.8x\%s-%s',
    [Cardinal(TPathKeys.KeyOf(AProject.FileName).GetHashCode), AProject.Platform, AProject.Config]));
  try
    AJob.Request := TCompilerCommandLine.Build(AProject, AInstall.LibraryPaths, AInstall.BdsRoot, mOutputDir);
    AJob.Project := AProject.FileName;
    AJob.Platform := AProject.Platform;
    AJob.BdsRoot := AInstall.BdsRoot;
    AJob.Version := AInstall.DelphiVersion;
    // Ob dcc32/dcc64 da ist (Starter Edition, #261), prüft TCoreCompilerEditions; der Ausgabeordner
    // entsteht erst, wenn dcc wirklich läuft.
    AJob.OutputDir := mOutputDir;
    Result := True;
  except
    on E: ECompilerError do
    begin
      AError := E.Message;
      Result := False;
    end;
  end;
end;

/// <summary>Installation zu AVersion; nil ohne oder wenn sie nicht lesbar ist (dann ohne Bibliothek und ohne
/// $(BDS) in den Suchpfaden).</summary>
function InstallationOf(const AFactories: TCoreWorkspaceFactories; const AVersion: string): ILibraryPathProvider;
begin
  try
    Result := AFactories.InstallationOf(AVersion);
  except
    on EProjectError do
      Result := nil;
  end;
end;

/// <summary>Jede Konfiguration mit jeder Plattform, wie der Compiler sie sähe; nicht lesbare fehlen.</summary>
function TargetsOf(const AProject: TProjectInfo; const AInstallation: ILibraryPathProvider;
  const AEncodings: IFileEncodings): TArray<TMissingUnitTarget>;
var
  mOptions: TDprojOptions;
  mConfig, mPlatform: string;
  mTarget: TMissingUnitTarget;
begin
  Result := nil;
  mOptions := Default(TDprojOptions);
  mOptions.FileExists := TCoreFileAccess.ExistsFunc();
  if AInstallation <> nil then
  begin
    mOptions.Variables := AInstallation.Variables;
  end;
  for mConfig in AProject.Configs do
  begin
    for mPlatform in AProject.Platforms do
    begin
      mOptions.Config := mConfig;
      mOptions.Platform := mPlatform;
      mTarget := Default(TMissingUnitTarget);
      try
        mTarget.SearchPaths := TDprojReader.Load(AProject.FileName, mOptions, AEncodings).SearchPaths;
      except
        on EProjectError do
          Continue;
      end;
      mTarget.Config := mConfig;
      mTarget.Platform := mPlatform;
      Result := Result + [mTarget];
    end;
  end;
end;

/// <summary>Bibliothekspfade je Plattform; nicht installierte Plattformen haben keine.</summary>
function LibraryPathsOf(const AInstallation: ILibraryPathProvider): TFunc<string, TArray<string>>;
begin
  Result :=
    function(APlatform: string): TArray<string>
    begin
      try
        Result := AInstallation.LibraryPaths(APlatform);
      except
        on EProjectError do
          Result := nil;
      end;
    end;
end;

class function TCoreWorkspaceJobs.MissingUnitSetupOf(const AProject: TProjectInfo;
  const AInstall: TCoreInstallInfo; const AFactories: TCoreWorkspaceFactories): TMissingUnitSetup;
var
  mInstallation: ILibraryPathProvider;
begin
  Result := Default(TMissingUnitSetup);
  Result.ActiveLibraryPaths := AInstall.LibraryPaths;
  Result.Project := AProject;
  Result.Namespaces := AProject.Namespaces;
  mInstallation := InstallationOf(AFactories, AInstall.DelphiVersion);
  Result.Targets := TargetsOf(AProject, mInstallation, AFactories.Encodings);
  if mInstallation <> nil then
  begin
    Result.Platforms := TMissingUnitSearch.KnownPlatforms;
    Result.LibraryPaths := LibraryPathsOf(mInstallation);
  end;
  Result.ListFiles := TSharedUnitListings.ListUnitFilesFunc();
  Result.ListFolders := TCoreFileAccess.FoldersFunc();
end;

{ TCoreBaselineFile }

constructor TCoreBaselineFile.Create(const ARoot, AName: string; const ALogger: ILogger);
begin
  inherited Create;
  FRoot := ARoot;
  FName := AName;
  FLogger := ALogger;
  FLock := TObject.Create;
end;

destructor TCoreBaselineFile.Destroy;
begin
  FLock.Free;
  FLogger := nil;
  inherited;
end;

procedure TCoreBaselineFile.Read(const AFileName: string);
var
  mFormat: TFileFormat;
begin
  try
    FBaseline := TRuleBaseline.FromJson(TFileEncoding.LoadFromFile(AFileName, nil, mFormat));
    FLogger.Info(Format('Baseline für %s geladen: %d bekannte Treffer', [TLogMarks.Name(FName), FBaseline.Count]));
  except
    on E: Exception do
    begin
      FBaseline := nil;
      FLogger.Error(Format('Baseline %s nicht lesbar: %s', [TLogMarks.Path(AFileName), TLogMarks.Text(E.Message)]));
    end;
  end;
end;

function TCoreBaselineFile.Current: IRuleBaseline;
var
  mFileName: string;
  mTime: TDateTime;
begin
  mFileName := ExistingOrLegacyFile(FRoot, cBaselineFileName, cLegacyBaselineFileName);
  TMonitor.Enter(FLock);
  try
    if not TFile.Exists(mFileName) then
    begin
      FBaseline := nil;
      FTime := 0;
      Exit(nil);
    end;
    mTime := TFile.GetLastWriteTime(mFileName);
    if mTime <> FTime then
    begin
      FTime := mTime;
      Read(mFileName);
    end;
    Result := FBaseline;
  finally
    TMonitor.Exit(FLock);
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Workspace.Jobs', cTexts);

end.
