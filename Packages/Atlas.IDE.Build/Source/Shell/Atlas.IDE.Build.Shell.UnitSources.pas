/// <summary>Suchpfad-Doktor in der IDE: setzt die Dienste aus Serverbefehl, Projekt, Explorer, Suchpfad und Löschen
/// zusammen.</summary>
/// <remarks>
/// Suchpfad-Doktor (#2624) in der IDE: setzt die Dienste des Fensters „Suchpfad-Doktor“
/// (Atlas.IDE.Build.UnitSources.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
/// Hintergrund (nebenläufig zu anderen Befehlen, gebunden an den Scope des Moduls), das aktive Projekt, den Ordner im
/// Explorer, den Suchpfad des Projekts über die Projektoptionen der IDE (rückgängig machbar; Makros je Ebene wie der
/// Pfad-Editor), das Löschen einer .dcu und die Meldungsansicht. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.UnitSources;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellUnitSources = class
  public
    /// <summary>Dienste an den Teil anmelden; AScope bindet die Antworten des Servers an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Dienste zurücknehmen; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Suchpfad-Doktor …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Winapi.ShellAPI,
  ToolsAPI,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.IDE.Build.Framework.Paths.List,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Projects.Context,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Files.ProjectPaths,
  Atlas.IDE.Build.UnitSources.Contract,
  Atlas.IDE.Build.UnitSources.Providers.Logic,
  Atlas.IDE.Build.UnitSources.Hosting.Service;

const
  /// <summary>Option, deren Wert der Suchpfad ist.</summary>
  cSearchOption = 'DCC_UnitSearchPath';

var
  GScope: IAtlasModuleScope;
  /// <summary>Dienst des Fensters; nil, solange der Teil nicht läuft.</summary>
  GService: IAtlasDialogCommand;

/// <summary>Nebenläufig zu einem Hintergrundbefehl; startet den Server bei Bedarf.</summary>
function RunCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and
    TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

procedure OpenFolder(const AFolder: string);
begin
  if AFolder <> '' then
  begin
    ShellExecute(0, 'open', 'explorer.exe', PChar('"' + AFolder + '"'), nil, SW_SHOWNORMAL);
  end;
end;

function DeleteCompiled(const AFileName: string): Boolean;
begin
  Result := (AFileName <> '') and System.SysUtils.DeleteFile(AFileName);
end;

/// <summary>Einträge der Ebene mit eingesetzten Makros (Plattform und Konfiguration der Ebene, sonst die des
/// Projekts), in derselben Reihenfolge.</summary>
function ResolvedEntries(const AFolder: string; const ABase: TAtlasProjectContext; const ALevel: TAtlasIdePathLevel;
  const AEntries: TArray<string>): TArray<string>;
var
  mContext: TAtlasProjectContext;
  mVariable: TAtlasPathVariable;
  mUnknown: string;
  mIndex: Integer;
begin
  mContext := ABase;
  if ALevel.Platform <> '' then
  begin
    mContext.Platform := ALevel.Platform;
  end;
  if ALevel.Config <> '' then
  begin
    mContext.Configuration := ALevel.Config;
  end;
  mVariable := TAtlasIdeProjectContext.Macros(mContext).Variable();
  Result := nil;
  SetLength(Result, Length(AEntries));
  for mIndex := 0 to High(AEntries) do
  begin
    Result[mIndex] := TAtlasPathExpansion.ExpandPath(AEntries[mIndex], AFolder, mVariable, mUnknown);
  end;
end;

/// <summary>Baut eine Ebene um und schreibt sie; ANeeded sagt, ob sich an ihr etwas ändert.</summary>
function ChangeLevel(const AProject, AFolder: string; const ABase: TAtlasProjectContext;
  const ALevel: TAtlasIdePathLevel; AAction: TAtlasSearchPathAction; out ANeeded: Boolean): Boolean;
var
  mLogic: IAtlasUnitSourcesLogic;
  mEntries, mNew: TArray<string>;
  mLevel: TAtlasIdePathLevel;
begin
  mLogic := TAtlasUnitSourcesReader.Create;
  mEntries := TAtlasPathList.Split(ALevel.Value);
  mLevel := ALevel;
  ANeeded := mLogic.ApplyPath(mEntries, ResolvedEntries(ExtractFileDir(AProject), ABase, ALevel,
    mEntries), AFolder, AAction, mNew);
  Result := True;
  if ANeeded then
  begin
    mLevel.Value := TAtlasPathList.Join(mNew);
    Result := TAtlasIdeProjectPaths.Write(AProject, cSearchOption, mLevel);
  end;
end;

function ChangeSearchPath(const AProject, AFolder: string; AAction: TAtlasSearchPathAction):
  TAtlasSearchPathOutcome;
var
  mProject: IOTAProject;
  mLevels: TAtlasIdePathLevels;
  mActive, mIndex: Integer;
  mBase: TAtlasProjectContext;
  mNeeded, mAny, mFailed: Boolean;
begin
  Result := TAtlasSearchPathOutcome.Failed;
  mProject := TAtlasIdeFiles.GroupProject(AProject);
  if (mProject = nil) or not TAtlasIdeProjectPaths.Levels(AProject, cSearchOption, mLevels, mActive) then
  begin
    Exit;
  end;
  mBase := TAtlasIdeProjectContext.Read(mProject);
  mAny := False;
  mFailed := False;
  for mIndex := 0 to High(mLevels) do
  begin
    if not ChangeLevel(AProject, AFolder, mBase, mLevels[mIndex], AAction, mNeeded) then
    begin
      mFailed := True;
    end;
    mAny := mAny or mNeeded;
  end;
  if mFailed then
  begin
    Exit;
  end;
  Result := TAtlasSearchPathOutcome.NotInPath;
  if mAny then
  begin
    Result := TAtlasSearchPathOutcome.Done;
  end;
end;

{ TAtlasBuildShellUnitSources }

class procedure TAtlasBuildShellUnitSources.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasUnitSourcesServices;
begin
  GScope := AScope;
  mServices := Default(TAtlasUnitSourcesServices);
  mServices.Logic := TAtlasUnitSourcesReader.Create;
  mServices.Run := RunCommand;
  mServices.Project :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  mServices.OpenFolder := OpenFolder;
  mServices.ChangePath := ChangeSearchPath;
  mServices.DeleteFile := DeleteCompiled;
  mServices.Message := HostMessage;
  GService := TAtlasUnitSourcesService.Create(mServices);
end;

class procedure TAtlasBuildShellUnitSources.Stop;
begin
  if GService <> nil then
  begin
    GService.Close;
    GService := nil;
  end;
  GScope := nil;
end;

class function TAtlasBuildShellUnitSources.Started: Boolean;
begin
  Result := GService <> nil;
end;

class procedure TAtlasBuildShellUnitSources.Show;
begin
  if GService <> nil then
  begin
    GService.Execute;
  end;
end;

end.
