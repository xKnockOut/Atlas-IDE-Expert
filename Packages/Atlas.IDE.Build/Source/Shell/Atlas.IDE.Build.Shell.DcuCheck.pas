/// <summary>Veraltete und fremde .dcu-Dateien in der IDE: setzt die Prüfung aus Projektordnern, Server, Papierkorb,
/// Neubau und Hörer zusammen.</summary>
/// <remarks>
/// Veraltete und fremde .dcu-Dateien (#552) in der IDE: setzt die Prüfung (Atlas.IDE.Build.DcuCheck.Hosting.Service)
/// mit allem zusammen, was nur die IDE kann: die Ordner des Projekts (Suchpfade und Ausgabeordner aus den
/// Projektoptionen, Bibliothekspfade der IDE, Makros aufgelöst), den Serverbefehl im Hintergrund, den Papierkorb, den
/// Neubau, die Meldungsansicht und die Rückfrage. Dazu meldet der Teil einen Hörer auf beendete Compilerläufe über den
/// Scope des Moduls an (F2051, F2063, F2084); mit dem Teil wird er wieder gelöst (Regel 4). Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Build.Shell.DcuCheck;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellDcuCheck = class
  public
    /// <summary>Dienste und Hörer anmelden; AScope bindet den Hörer und die Serverantworten an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Hörer lösen und die Dienste zurücknehmen.</summary>
    class procedure Stop; static;
    /// <summary>Ist die Prüfung angelegt?</summary>
    class function Started: Boolean; static;
    /// <summary>Der Teil der Feature-Tabelle; der Befehl geht auch bei ausgeschalteter Prüfung nach Fehlern
    /// (build.checkDcus).</summary>
    class function Part(const AScope: IAtlasModuleScope): IAtlasFeaturePart; static;
    /// <summary>Befehl „DCUs prüfen“: prüft das aktive Projekt und bietet an, die betroffenen .dcu in den
    /// Papierkorb zu verschieben und neu zu bauen.</summary>
    class procedure Check; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.SysUtils,
  System.Classes,
  System.Variants,
  System.UITypes,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.FinishedDeferral,
  Atlas.Plugin.Build.FinishedListener,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathCheck,
  Atlas.Plugin.Registration.Contract,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Platform.Projects.Context,
  Atlas.IDE.Build.DcuCheck.Contract,
  Atlas.IDE.Build.DcuCheck.Hosting.Service,
  Atlas.IDE.Build.Shell.InternalActions,
  Atlas.IDE.Build.Shell.Settings;

const
  cCommand = 'atlas.server.dcuCheck';
  /// <summary>Viele Bibliotheksordner mit je tausenden Dateien: großzügiger als die Befehle ohne Plattenzugriff.
  /// </summary>
  cTimeoutMs = 60000;
  cDcuExt = '.dcu';
  cOutputOption = 'DCC_DcuOutput';
  cUnitOutputOption = 'UnitOutputDir';
  cMacroBds = 'BDS';

var
  GService: TAtlasDcuCheckService;
  GScope: IAtlasModuleScope;
  GRegistration: IAtlasRegistration;
  /// <summary>Installationsordner des zuletzt geprüften Projekts: Der Papierkorb-Dienst fasst darunter nichts an.
  /// </summary>
  GInstallFolder: string;

function Canon(const APath: string): string;
begin
  Result := LowerCase(StringReplace(APath, '/', '\', [rfReplaceAll]));
  while (Result <> '') and (Result[Length(Result)] = '\') do
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

/// <summary>Liegt AFile im Ordner AFolder (oder darunter)? Ganze Ordnernamen.</summary>
function IsUnder(const AFolder, AFile: string): Boolean;
var
  mFolder: string;
begin
  mFolder := Canon(AFolder);
  Result := (mFolder <> '') and (Canon(AFile).StartsWith(mFolder + '\'));
end;

{ Dienste der IDE }

/// <summary>DCU-Ausgabeordner des Projekts, absolut; '' ohne (dann liegen die .dcu neben den Quelltexten).</summary>
function OutputFolderOf(const AProject: IOTAProject; const AContext: TAtlasProjectContext; const ADir: string;
  const AVariable: TAtlasPathVariable): string;
var
  mValue: string;
begin
  mValue := TAtlasIdeProjectContext.ConfigurationValue(AProject, AContext.Configuration, AContext.Platform,
    cOutputOption);
  if (mValue = '') and (AProject.ProjectOptions <> nil) then
  begin
    mValue := VarToStr(AProject.ProjectOptions.Values[cUnitOutputOption]);
  end;
  Result := '';
  if mValue <> '' then
  begin
    Result := TAtlasPathCheck.ExpandPath(mValue, ADir, AVariable);
  end;
end;

function ContextOf(AProjectFile: string): TAtlasDcuContext;
var
  mFile, mDir: string;
  mProject: IOTAProject;
  mIde: TAtlasProjectContext;
  mVariable: TAtlasPathVariable;
  mSkipped: TArray<string>;
begin
  Result := Default(TAtlasDcuContext);
  mFile := AProjectFile;
  if mFile = '' then
  begin
    mFile := TAtlasIdeFiles.ActiveProjectFile;
  end;
  mProject := nil;
  if mFile <> '' then
  begin
    mProject := TAtlasIdeFiles.GroupProject(mFile);
  end;
  if mProject = nil then
  begin
    Exit;
  end;
  mIde := TAtlasIdeProjectContext.Read(mProject);
  if mIde.Project = '' then
  begin
    Exit;
  end;
  // Mit (): Variable liefert eine Funktion; ohne Klammern wäre es die Methode selbst.
  mVariable := TAtlasIdeProjectContext.Macros(mIde).Variable();
  mDir := ExtractFileDir(mIde.Project);
  mSkipped := nil;
  Result.Project := mIde.Project;
  Result.Configuration := mIde.Configuration;
  Result.Platform := mIde.Platform;
  Result.SearchFolders := TAtlasPathCheck.ExpandPaths(mIde.SearchPaths, mDir, mVariable, mSkipped);
  Result.LibraryFolders := TAtlasPathCheck.ExpandPaths(mIde.LibraryPaths, mDir, mVariable, mSkipped);
  Result.OutputFolder := OutputFolderOf(mProject, mIde, mDir, mVariable);
  Result.InstallFolder := mVariable(cMacroBds);
  GInstallFolder := Result.InstallFolder;
end;

function ServerRun(const AArguments: string; const ADone: TProc<string>): Boolean;
begin
  Result := (GScope <> nil) and TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, cCommand,
    AArguments, cTimeoutMs, ADone);
end;

/// <summary>Verschiebt eine .dcu in den Papierkorb (mit Rückgängig im Explorer); nie eine andere Datei und nie eine
/// unter dem Installationsordner.</summary>
function RecycleFile(AFile: string): Boolean;
var
  mOperation: TSHFileOpStruct;
  mFrom: string;
begin
  Result := False;
  if not SameText(ExtractFileExt(AFile), cDcuExt) or IsUnder(GInstallFolder, AFile) then
  begin
    Exit;
  end;
  try
    // Doppelt nullterminiert, wie SHFileOperation es verlangt.
    mFrom := AFile + #0#0;
    FillChar(mOperation, SizeOf(mOperation), 0);
    mOperation.wFunc := FO_DELETE;
    mOperation.pFrom := PChar(mFrom);
    mOperation.fFlags := FOF_ALLOWUNDO or FOF_NOCONFIRMATION or FOF_SILENT or FOF_NOERRORUI;
    Result := (SHFileOperation(mOperation) = 0) and not mOperation.fAnyOperationsAborted;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

function Rebuild(const AContext: TAtlasDcuContext; out AReason: string): Boolean;
var
  mProject: TAtlasCompileProject;
begin
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := AContext.Project;
  mProject.Configuration := AContext.Configuration;
  mProject.Platform := AContext.Platform;
  Result := TAtlasBuildShellInternalActions.Rebuild(mProject, False, AReason);
end;

function Ask(AQuestion: string): Boolean;
begin
  Result := MessageDlg(AQuestion, TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0) = mrYes;
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

procedure Defer(AAction: TProc);
var
  mQueued: TThreadProcedure;
begin
  mQueued :=
    procedure
    begin
      AAction();
    end;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build, mQueued);
end;

function IsEnabled: Boolean;
begin
  Result := TAtlasBuildShellSettings.Current.BuildCheckDcus;
end;

function Services: TAtlasDcuServices;
begin
  Result := Default(TAtlasDcuServices);
  Result.Context := ContextOf;
  Result.Run := ServerRun;
  Result.Recycle := RecycleFile;
  Result.Rebuild := Rebuild;
  Result.Message := HostMessage;
  Result.Confirm := Ask;
  Result.Defer := Defer;
  Result.Enabled := IsEnabled;
end;

function FinishedSink: TAtlasCompileFinishedSink;
begin
  Result :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean)
    begin
      if GService <> nil then
      begin
        GService.CompileFinished(AMessages, AProject, ASucceeded);
      end;
    end;
end;

{ TAtlasBuildShellDcuCheck }

class procedure TAtlasBuildShellDcuCheck.Start(const AScope: IAtlasModuleScope);
var
  mSink: TAtlasCompileFinishedSink;
  mTarget: TAtlasCompileFinishedSink;
  mListener: IAtlasCompileFinishedListener;
begin
  GScope := AScope;
  GService := TAtlasDcuCheckService.Create(Services);
  // Erst in Variablen: direkt als Argument übergeben würde das Objekt nie freigegeben.
  mTarget := FinishedSink();
  mSink := TAtlasCompileFinishedDeferral.Wrap(TAtlasFeature.Build, mTarget);
  mListener := TAtlasCompileFinishedForwarder.Create(mSink);
  GRegistration := AScope.Provide(IAtlasCompileFinishedListener, mListener);
end;

class procedure TAtlasBuildShellDcuCheck.Stop;
begin
  if GRegistration <> nil then
  begin
    GRegistration.Revoke;
  end;
  GRegistration := nil;
  FreeAndNil(GService);
  GScope := nil;
  GInstallFolder := '';
end;

class function TAtlasBuildShellDcuCheck.Started: Boolean;
begin
  Result := GService <> nil;
end;

class function TAtlasBuildShellDcuCheck.Part(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('DcuCheck',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := ALevel = TAtlasSafeLevel.Normal;
    end, Started,
    procedure
    begin
      Start(AScope);
    end, Stop);
end;

class procedure TAtlasBuildShellDcuCheck.Check;
begin
  if GService <> nil then
  begin
    GService.Check(True);
  end;
end;

end.
