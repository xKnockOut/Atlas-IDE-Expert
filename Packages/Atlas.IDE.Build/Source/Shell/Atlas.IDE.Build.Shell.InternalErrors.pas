/// <summary>Hilfe bei internen Compilerfehlern in der IDE: setzt die Dienste aus Server, Aktionen, Gedächtnis und
/// Einstellung zusammen.</summary>
/// <remarks>
/// Hilfe bei internen Compilerfehlern (#566) in der IDE: setzt die Dienste des Dialogs
/// (Atlas.IDE.Build.InternalErrors.Hosting.Service) mit allem zusammen, was nur die IDE kann:
/// - abhängige Units über den Serverbefehl atlas.unitRelations (alle Ebenen, im Hintergrund, gebunden an den Scope des
///   Moduls),
/// - .dcu-Dateien und Löschen (Shell.DcuFiles), Neubau (Shell.BuildJobs) und Neustart der IDE
///   (Atlas.IDE.Build.InternalErrors.Hosting.Restart),
/// - Fehlerbericht und Gedächtnis der Schritte je Projekt in %LOCALAPPDATA%\Atlas
///   (Atlas.IDE.Build.InternalErrors.Providers.Files), der Bericht im Explorer geöffnet,
/// - die Einstellung build.internalErrorHelp und die Meldungsansicht.
/// Dazu meldet der Teil den Hörer auf beendete Compilerläufe über den Scope des Moduls an; mit dem Teil wird er wieder
/// gelöst (Regel 4). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.InternalErrors;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellInternalErrors = class
  public
    /// <summary>Dienste und Hörer anmelden; AScope bindet den Hörer und die Serverantworten an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Hörer lösen und die Dienste zurücknehmen.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste übernommen?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Hilfe bei internem Compilerfehler …“.</summary>
    class procedure Show; static;
    /// <summary>Zeigt der Befehl etwas, weil es in dieser Sitzung einen internen Compilerfehler gab?</summary>
    class function HasError: Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.SysUtils,
  System.IOUtils,
  ToolsAPI,
  Atlas.Text.AppData,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.FinishedDeferral,
  Atlas.Plugin.Build.FinishedListener,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Registration.Contract,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Problems.IdeErrors,
  Atlas.IDE.Build.InternalErrors.Contract,
  Atlas.IDE.Build.InternalErrors.Hosting.Restart,
  Atlas.IDE.Build.InternalErrors.Hosting.Service,
  Atlas.IDE.Build.InternalErrors.Providers.Dependents,
  Atlas.IDE.Build.InternalErrors.Providers.Files,
  Atlas.IDE.Build.Shell.BuildJobs,
  Atlas.IDE.Build.Shell.DcuFiles,
  Atlas.IDE.Build.Shell.Settings;

const
  cUnitRelations = 'atlas.unitRelations';
  cTimeoutMs = 20000;

var
  GScope: IAtlasModuleScope;
  GRegistration: IAtlasRegistration;
  /// <summary>Dienst des Fensters; nil, solange der Teil nicht läuft.</summary>
  GService: IAtlasInternalErrorService;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Namen der Units, die AUnitFile verwenden, vom Server (alle Ebenen); False ohne laufenden Server.</summary>
function AskDependents(const AUnitFile: string; const ADone: TAtlasInternalDependentsDone): Boolean;
var
  mReader: IAtlasInternalDependentsReader;
begin
  mReader := TAtlasInternalDependentsReader.Create;
  Result := (TAtlasIdeHost.ActiveSession <> nil) and
    TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, cUnitRelations,
      mReader.Arguments(TLspSession.PathToUri(AUnitFile)), cTimeoutMs,
      procedure(AReply: string)
      var
        mNames: TArray<string>;
        mKnown: Boolean;
      begin
        mKnown := mReader.Read(AReply, mNames);
        ADone(mKnown, mNames);
      end);
end;

/// <summary>Neubau als Schritt der Hilfe: Der Auftraggeber sagt dem Hörer, dass bei einem Fehler kein neuer Dialog
/// kommen soll.</summary>
function RebuildStep(const AProject: TAtlasCompileProject; AClean: Boolean; out AReason: string): Boolean;
begin
  Result := TAtlasBuildShellJobs.Rebuild(AProject, AClean, cAtlasInternalFixRequestedBy, AReason);
end;

procedure OpenFolder(const AFolder: string);
begin
  ShellExecute(0, 'open', 'explorer.exe', PChar('"' + AFolder + '"'), nil, SW_SHOWNORMAL);
end;

/// <summary>Hat ein geöffnetes Modul ungespeicherte Änderungen?</summary>
function AnyModified(const AServices: IOTAModuleServices): Boolean;
var
  mIndex, mFile: Integer;
  mModule: IOTAModule;
begin
  Result := False;
  for mIndex := 0 to AServices.ModuleCount - 1 do
  begin
    mModule := AServices.Modules[mIndex];
    for mFile := 0 to mModule.ModuleFileCount - 1 do
    begin
      Result := Result or mModule.ModuleFileEditors[mFile].Modified;
    end;
  end;
end;

/// <summary>Schritt „IDE neu starten“ mit den geöffneten Dateien der IDE; False auch ohne die Dienste der IDE.
/// </summary>
function RestartIde(const AProject: string): Boolean;
var
  mModules: IOTAModuleServices;
  mFiles: TAtlasInternalOpenFiles;
begin
  Result := False;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mFiles.AnyModified :=
    function: Boolean
    begin
      Result := AnyModified(mModules);
    end;
  mFiles.SaveAll :=
    procedure
    begin
      mModules.SaveAll;
    end;
  mFiles.GroupFile :=
    function: string
    begin
      Result := TAtlasIdeFiles.GroupFile;
    end;
  Result := TAtlasInternalRestarter.Restart(AProject, mFiles);
end;

/// <summary>Reicht das Ende eines Compilerlaufs an den Dienst; nach dem Abmelden ohne Wirkung.</summary>
procedure Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
  ASucceeded: Boolean);
begin
  if GService <> nil then
  begin
    GService.Evaluate(AMessages, AProject, ASucceeded);
  end;
end;

{ TAtlasBuildShellInternalErrors }

class procedure TAtlasBuildShellInternalErrors.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasInternalErrorServices;
  mSink: TAtlasCompileFinishedSink;
  mTarget: TAtlasCompileFinishedSink;
  mListener: IAtlasCompileFinishedListener;
begin
  GScope := AScope;
  mServices := Default(TAtlasInternalErrorServices);
  mServices.Dependents := AskDependents;
  mServices.ListDcus := TAtlasBuildShellDcuFiles.ListDcus;
  mServices.DeleteFile := TAtlasBuildShellDcuFiles.RemoveFile;
  mServices.Rebuild := RebuildStep;
  mServices.Restart := RestartIde;
  mServices.Files := TAtlasInternalFiles.Create(TPath.Combine(TAppData.Local, 'Atlas'), OpenFolder);
  mServices.CompilerVersion :=
    function: string
    begin
      Result := 'Delphi ' + TAtlasIdeErrorSource.IdeVersion;
    end;
  mServices.Enabled :=
    function: Boolean
    begin
      Result := TAtlasBuildShellSettings.Current.BuildInternalErrorHelp;
    end;
  mServices.Message := HostMessage;
  GService := TAtlasInternalErrorService.Create(mServices);
  // Erst in Variablen: direkt als Argument übergeben würde das Objekt nie freigegeben.
  mTarget := Evaluate;
  mSink := TAtlasCompileFinishedDeferral.Wrap(TAtlasFeature.Build, mTarget);
  mListener := TAtlasCompileFinishedForwarder.Create(mSink);
  GRegistration := AScope.Provide(IAtlasCompileFinishedListener, mListener);
end;

class procedure TAtlasBuildShellInternalErrors.Stop;
begin
  if GRegistration <> nil then
  begin
    GRegistration.Revoke;
  end;
  GRegistration := nil;
  if GService <> nil then
  begin
    GService.Close;
    GService := nil;
  end;
  GScope := nil;
end;

class function TAtlasBuildShellInternalErrors.Started: Boolean;
begin
  Result := GService <> nil;
end;

class procedure TAtlasBuildShellInternalErrors.Show;
begin
  if GService <> nil then
  begin
    GService.Execute;
  end;
end;

class function TAtlasBuildShellInternalErrors.HasError: Boolean;
begin
  Result := (GService <> nil) and GService.HasError;
end;

end.
