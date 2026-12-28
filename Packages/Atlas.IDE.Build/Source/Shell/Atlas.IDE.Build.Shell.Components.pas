/// <summary>Fenster „Atlas Components“ in der IDE: setzt seine Dienste aus Serverbefehl, Projekt, Einstellungsdateien,
/// Explorer und Meldungen zusammen.</summary>
/// <remarks>
/// Fenster „Atlas Components“ (#3618) in der IDE: setzt die Dienste des Fensters
/// (Atlas.IDE.Build.Components.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
/// Hintergrund (nebenläufig zu anderen Befehlen, gebunden an den Scope des Moduls), das aktive Projekt mit
/// Konfiguration und Plattform, das Format der Stückliste (build.sbomFormat), die Einstellungsdateien (atlas.json des
/// Projekts, globale Datei) mit Lesen und atomarem Schreiben (BOM bleibt), das Schreiben der CSV-Datei und ihr
/// Trennzeichen (build.componentsCsvSeparator, #3886), den Explorer und die Meldungsansicht.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.Components;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellComponents = class
  public
    /// <summary>Dienste an den Teil anmelden; AScope bindet die Antworten des Servers an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Dienste zurücknehmen und das Fenster freigeben; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Atlas: Komponenten (Stückliste) …“.</summary>
    class procedure Show; static;
    /// <summary>Farben nach einem Themenwechsel neu setzen.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  Winapi.ShellAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Layers,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Build.Target,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Settings,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Build.Target,
  Atlas.IDE.Build.Components.Contract,
  Atlas.IDE.Build.Components.Hosting.Service,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.Text.AppData;

var
  GScope: IAtlasModuleScope;
  GStarted: Boolean;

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

/// <summary>Konfiguration oder Plattform des aktiven Projekts; '' = Vorgabe des Servers.</summary>
function TargetPart(APlatform: Boolean): string;
var
  mTarget: TAtlasBuildTarget;
begin
  Result := '';
  if TAtlasIdeBuildTarget.Read(mTarget) then
  begin
    Result := mTarget.Config;
    if APlatform then
    begin
      Result := mTarget.Platform;
    end;
  end;
end;

function SettingsFileOf(const AProject: string; AGlobal: Boolean): string;
begin
  if AGlobal then
  begin
    Result := TAtlasSettingsFiles.GlobalFile(TAppData.Roaming);
  end
  else
  begin
    Result := TAtlasSettingsFiles.ProjectFile(AProject);
  end;
end;

function ReadText(const AFileName: string): string;
var
  mBom: Boolean;
begin
  Result := '';
  try
    Result := TAtlasTextFile.LoadIfExists(AFileName, mBom);
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
    end;
  end;
end;

/// <summary>Schreibt UTF-8; eine Datei, die schon mit BOM gespeichert ist, behält es. Legt den Ordner an.</summary>
function WriteText(const AFileName, AText: string): Boolean;
var
  mBom: Boolean;
  mBytes: TBytes;
begin
  Result := False;
  if AFileName = '' then
  begin
    Exit;
  end;
  try
    TAtlasTextFile.LoadIfExists(AFileName, mBom);
    mBytes := TEncoding.UTF8.GetBytes(AText);
    if mBom then
    begin
      mBytes := TEncoding.UTF8.GetPreamble + mBytes;
    end;
    TDirectory.CreateDirectory(ExtractFilePath(AFileName));
    TAtlasTextFile.Replace(AFileName, mBytes);
    Result := True;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
    end;
  end;
end;

/// <summary>Schreibt die Datei des CSV-Exports atomar; ein Dateifehler kommt als Grund zurück, nicht als Ausnahme.
/// </summary>
function WriteFile(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean;
begin
  Result := False;
  AError := '';
  try
    TAtlasTextFile.Replace(AFileName, ABytes);
    Result := True;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      AError := E.Message;
    end;
  end;
end;

procedure OpenFolder(AFolder: string);
begin
  ShellExecute(0, 'open', PChar(AFolder), nil, nil, SW_SHOWNORMAL);
end;

{ TAtlasBuildShellComponents }

class procedure TAtlasBuildShellComponents.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasComponentsServices;
begin
  GScope := AScope;
  mServices := Default(TAtlasComponentsServices);
  mServices.Run := RunCommand;
  mServices.Project :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  mServices.Configuration :=
    function: string
    begin
      Result := TargetPart(False);
    end;
  mServices.Platform :=
    function: string
    begin
      Result := TargetPart(True);
    end;
  mServices.Format :=
    function: string
    begin
      Result := TAtlasBuildPipelineSettings.NormalizedSbomFormat(TAtlasIdeSettings.Current.ReleaseSbomFormat);
    end;
  mServices.SettingsFile := SettingsFileOf;
  mServices.ReadText := ReadText;
  mServices.WriteText := WriteText;
  mServices.WriteFile := WriteFile;
  mServices.CsvSeparator :=
    function: string
    begin
      Result := TAtlasBuildShellSettings.Current.BuildComponentsCsvSeparator;
    end;
  mServices.OpenFolder := OpenFolder;
  mServices.Message := HostMessage;
  TAtlasIdeComponents.Install(mServices);
  GStarted := True;
end;

class procedure TAtlasBuildShellComponents.Stop;
begin
  TAtlasIdeComponents.Uninstall;
  GScope := nil;
  GStarted := False;
end;

class function TAtlasBuildShellComponents.Started: Boolean;
begin
  Result := GStarted;
end;

class procedure TAtlasBuildShellComponents.Show;
begin
  TAtlasIdeComponents.ShowWindow;
end;

class procedure TAtlasBuildShellComponents.ThemeChanged;
begin
  TAtlasIdeComponents.ThemeChanged;
end;

end.
