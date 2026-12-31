/// <summary>Die IDE für das Feature Testing: Projekte, Schreibmarke, Rückfragen, Meldungsansicht und
/// Debugger.</summary>
/// <remarks>
/// Die IDE für das Feature Testing (#3093, IAtlasTestsIde): Projekte der Projektgruppe über die Open Tools API,
/// Palette zur Wahl eines Projekts, Schreibmarke des oberen Editors, Rückfragen, Meldungsansicht und Debugger. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.Ide;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Tests.Testing.Contract.Ide;

type
  TAtlasTestsIdeAccess = class(TInterfacedObject, IAtlasTestsIde)
  public
    /// <inheritdoc/>
    function GroupProjects: TArray<string>;
    /// <inheritdoc/>
    function ProjectContains(const AProject, AFileName: string): Boolean;
    /// <inheritdoc/>
    function ModuleFiles(const AProject: string): TArray<string>;
    /// <inheritdoc/>
    function UnsavedFiles: TArray<string>;
    /// <inheritdoc/>
    function ProjectInfo(const AProject: string; out AInfo: TAtlasTestProjectInfo): Boolean;
    /// <inheritdoc/>
    function ReadOption(const AProject, AConfiguration, AOption: string; out AValue: string): Boolean;
    /// <inheritdoc/>
    procedure WriteOption(const AProject, AConfiguration, AOption, AValue: string);
    /// <inheritdoc/>
    procedure ChooseFile(const AFiles: TArray<string>; const APrompt: string; const AArea: TRect;
      const AChosen: TProc<Integer>);
    /// <inheritdoc/>
    function TopEditor(out AFileName: string; out ALine: Integer): Boolean;
    /// <inheritdoc/>
    function ActiveEditorFile: string;
    /// <inheritdoc/>
    function Confirm(const AText: string): Boolean;
    /// <inheritdoc/>
    function HasMessageView: Boolean;
    /// <inheritdoc/>
    procedure MessageTitle(const AGroup, AText: string);
    /// <inheritdoc/>
    procedure MessageJump(const AGroup, AFileName, AText, ATool: string; ALine, AColumn: Integer);
    /// <inheritdoc/>
    procedure ShowMessageView(const AGroup: string);
    /// <inheritdoc/>
    function Debugging: Boolean;
    /// <inheritdoc/>
    function ProcessStopped: Boolean;
    /// <inheritdoc/>
    procedure PauseProcess;
    /// <inheritdoc/>
    function AddBreakpoint(const AFileName: string; ALine: Integer): IInterface;
    /// <inheritdoc/>
    procedure RemoveBreakpoint(const ABreakpoint: IInterface);
    /// <inheritdoc/>
    procedure ActivateProject(const AProject: string);
    /// <inheritdoc/>
    procedure OpenProject(const AFileName: string);
    /// <inheritdoc/>
    procedure CloseProject(const AFileName: string);
    /// <inheritdoc/>
    function NewTicker(AIntervalMs: Cardinal; const ATick: TProc): IAtlasTestsTicker;
  end;

implementation

uses
  System.UITypes,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Vcl.Commands.Palette,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Windows.Messages;

/// <summary>Offenes Projekt AFileName der Projektgruppe; nil ohne.</summary>
function OpenProject(const AFileName: string): IOTAProject;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  Result := nil;
  if (AFileName = '') or not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  if mGroup = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    if (mGroup.Projects[mIndex] <> nil) and TPathKeys.Same(mGroup.Projects[mIndex].FileName, AFileName) then
    begin
      Exit(mGroup.Projects[mIndex]);
    end;
  end;
end;

/// <summary>Konfiguration AName von AProject; nil ohne.</summary>
function ConfigurationOf(const AProject: IOTAProject; const AName: string): IOTABuildConfiguration;
var
  mConfigurations: IOTAProjectOptionsConfigurations;
  mIndex: Integer;
begin
  Result := nil;
  if (AProject = nil) or not Supports(AProject.ProjectOptions, IOTAProjectOptionsConfigurations,
    mConfigurations) then
  begin
    Exit;
  end;
  for mIndex := 0 to mConfigurations.ConfigurationCount - 1 do
  begin
    if SameText(mConfigurations.Configurations[mIndex].Name, AName) then
    begin
      Exit(mConfigurations.Configurations[mIndex]);
    end;
  end;
end;

/// <summary>Je Datei ein Eintrag der Palette; Id ist der Index.</summary>
function FileCommands(const AFiles: TArray<string>): TArray<TAtlasCommand>;
var
  mIndex: Integer;
  mCommand: TAtlasCommand;
begin
  Result := nil;
  for mIndex := 0 to High(AFiles) do
  begin
    mCommand := Default(TAtlasCommand);
    mCommand.Id := IntToStr(mIndex);
    mCommand.Caption := ChangeFileExt(ExtractFileName(AFiles[mIndex]), '');
    mCommand.Path := ExtractFileDir(AFiles[mIndex]);
    mCommand.Description := AFiles[mIndex];
    Result := Result + [mCommand];
  end;
end;

function MessageGroup(const AMessages: IOTAMessageServices; const AName: string): IOTAMessageGroup;
begin
  Result := TAtlasIdeMessages.Group(AMessages, AName);
end;

type
  /// <summary>Zeitgeber über TTimer; der Takt läuft unter der Sicherung.</summary>
  TAtlasTestsTimer = class(TInterfacedObject, IAtlasTestsTicker)
  private
    FTimer: TTimer;
    FTick: TProc;
    procedure Tick(Sender: TObject);
  public
    constructor Create(AIntervalMs: Cardinal; const ATick: TProc);
    destructor Destroy; override;
    procedure Start;
    procedure Stop;
  end;

constructor TAtlasTestsTimer.Create(AIntervalMs: Cardinal; const ATick: TProc);
begin
  inherited Create;
  FTick := ATick;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := AIntervalMs;
  FTimer.OnTimer := Tick;
end;

destructor TAtlasTestsTimer.Destroy;
begin
  FreeAndNil(FTimer);
  FTick := nil;
  inherited Destroy;
end;

procedure TAtlasTestsTimer.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Build, FTick);
end;

procedure TAtlasTestsTimer.Start;
begin
  FTimer.Enabled := True;
end;

procedure TAtlasTestsTimer.Stop;
begin
  FTimer.Enabled := False;
end;

{ TAtlasTestsIdeAccess }

function TAtlasTestsIdeAccess.GroupProjects: TArray<string>;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  if mGroup = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    if mGroup.Projects[mIndex] <> nil then
    begin
      Result := Result + [mGroup.Projects[mIndex].FileName];
    end;
  end;
end;

function TAtlasTestsIdeAccess.ProjectContains(const AProject, AFileName: string): Boolean;
var
  mProject: IOTAProject;
begin
  mProject := Atlas.IDE.Tests.Testing.Hosting.Ide.OpenProject(AProject);
  Result := (mProject <> nil) and (TPathKeys.Same(mProject.FileName, AFileName) or
    (mProject.FindModuleInfo(AFileName) <> nil));
end;

function TAtlasTestsIdeAccess.ModuleFiles(const AProject: string): TArray<string>;
var
  mProject: IOTAProject;
  mIndex: Integer;
begin
  Result := nil;
  mProject := Atlas.IDE.Tests.Testing.Hosting.Ide.OpenProject(AProject);
  if mProject = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mProject.GetModuleCount - 1 do
  begin
    Result := Result + [mProject.GetModule(mIndex).FileName];
  end;
end;

function TAtlasTestsIdeAccess.UnsavedFiles: TArray<string>;
var
  mBuffer: IOTAEditBuffer;
begin
  Result := nil;
  for mBuffer in TAtlasIdeFiles.ModifiedBuffers do
  begin
    Result := Result + [mBuffer.FileName];
  end;
end;

function TAtlasTestsIdeAccess.ProjectInfo(const AProject: string; out AInfo: TAtlasTestProjectInfo): Boolean;
var
  mProject: IOTAProject;
  mOptions: IOTAProjectOptions;
begin
  AInfo := Default(TAtlasTestProjectInfo);
  mProject := Atlas.IDE.Tests.Testing.Hosting.Ide.OpenProject(AProject);
  Result := mProject <> nil;
  if not Result then
  begin
    Exit;
  end;
  AInfo.Configuration := mProject.CurrentConfiguration;
  AInfo.Platform := mProject.CurrentPlatform;
  mOptions := mProject.ProjectOptions;
  if mOptions <> nil then
  begin
    AInfo.Executable := mOptions.TargetName;
  end;
end;

function TAtlasTestsIdeAccess.ReadOption(const AProject, AConfiguration, AOption: string;
  out AValue: string): Boolean;
var
  mConfiguration: IOTABuildConfiguration;
begin
  AValue := '';
  mConfiguration := ConfigurationOf(TAtlasIdeFiles.GroupProject(AProject), AConfiguration);
  Result := mConfiguration <> nil;
  if Result then
  begin
    AValue := mConfiguration.GetValue(AOption, False);
  end;
end;

procedure TAtlasTestsIdeAccess.WriteOption(const AProject, AConfiguration, AOption, AValue: string);
var
  mProject: IOTAProject;
  mConfiguration: IOTABuildConfiguration;
begin
  mProject := TAtlasIdeFiles.GroupProject(AProject);
  mConfiguration := ConfigurationOf(mProject, AConfiguration);
  if mConfiguration = nil then
  begin
    raise EArgumentException.CreateFmt('%s: %s', [ExtractFileName(AProject), AConfiguration]);
  end;
  mConfiguration.SetValue(AOption, AValue);
  mProject.MarkModified;
end;

procedure TAtlasTestsIdeAccess.ChooseFile(const AFiles: TArray<string>; const APrompt: string;
  const AArea: TRect; const AChosen: TProc<Integer>);
var
  mWindow: TAtlasPaletteWindow;
  mCount: Integer;
  mChosen: TProc<Integer>;
begin
  mCount := Length(AFiles);
  mChosen := AChosen;
  mWindow := TAtlasPaletteWindow.CreatePalette(Application, FileCommands(AFiles), nil, TAtlasIdeStyle.Colors);
  mWindow.KeepOrder := True;
  mWindow.Prompt := APrompt;
  mWindow.OnExecute :=
    procedure(ACommand: TAtlasCommand)
    var
      mIndex: Integer;
    begin
      mIndex := StrToIntDef(ACommand.Id, -1);
      if (mIndex < 0) or (mIndex >= mCount) then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.Build,
        procedure
        begin
          mChosen(mIndex);
        end);
    end;
  mWindow.ShowOver(AArea);
end;

function TAtlasTestsIdeAccess.TopEditor(out AFileName: string; out ALine: Integer): Boolean;
var
  mView: IOTAEditView;
begin
  AFileName := '';
  ALine := -1;
  mView := TAtlasEditorBuffer.TopView;
  Result := (mView <> nil) and (mView.Buffer <> nil);
  if Result then
  begin
    AFileName := mView.Buffer.FileName;
    ALine := mView.CursorPos.Line - 1;
  end;
end;

function TAtlasTestsIdeAccess.ActiveEditorFile: string;
begin
  Result := TAtlasEditorBuffer.ActiveFileName;
end;

function TAtlasTestsIdeAccess.Confirm(const AText: string): Boolean;
begin
  Result := MessageDlg(AText, TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0) = mrYes;
end;

function TAtlasTestsIdeAccess.HasMessageView: Boolean;
begin
  Result := Supports(BorlandIDEServices, IOTAMessageServices);
end;

procedure TAtlasTestsIdeAccess.MessageTitle(const AGroup, AText: string);
var
  mMessages: IOTAMessageServices;
begin
  if Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    mMessages.AddTitleMessage(AText, MessageGroup(mMessages, AGroup));
  end;
end;

procedure TAtlasTestsIdeAccess.MessageJump(const AGroup, AFileName, AText, ATool: string; ALine, AColumn: Integer);
var
  mMessages: IOTAMessageServices;
  mLineRef: Pointer;
begin
  if Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    mMessages.AddToolMessage(AFileName, AText, ATool, ALine, AColumn, nil, mLineRef,
      MessageGroup(mMessages, AGroup));
  end;
end;

procedure TAtlasTestsIdeAccess.ShowMessageView(const AGroup: string);
var
  mMessages: IOTAMessageServices;
begin
  if Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    mMessages.ShowMessageView(MessageGroup(mMessages, AGroup));
  end;
end;

function TAtlasTestsIdeAccess.Debugging: Boolean;
var
  mDebugger: IOTADebuggerServices;
begin
  Result := Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) and (mDebugger.ProcessCount > 0);
end;

function TAtlasTestsIdeAccess.ProcessStopped: Boolean;
var
  mDebugger: IOTADebuggerServices;
  mProcess: IOTAProcess;
begin
  Result := False;
  if Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) and (mDebugger.ProcessCount > 0) then
  begin
    mProcess := mDebugger.CurrentProcess;
    Result := (mProcess <> nil) and (mProcess.ProcessState in [psStopped, psFault, psException]);
  end;
end;

procedure TAtlasTestsIdeAccess.PauseProcess;
var
  mDebugger: IOTADebuggerServices;
begin
  if Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) and (mDebugger.ProcessCount > 0) and
    (mDebugger.CurrentProcess <> nil) then
  begin
    mDebugger.CurrentProcess.Pause;
  end;
end;

function TAtlasTestsIdeAccess.AddBreakpoint(const AFileName: string; ALine: Integer): IInterface;
var
  mDebugger: IOTADebuggerServices;
  mIndex: Integer;
  mExisting: IOTASourceBreakpoint;
begin
  Result := nil;
  if (AFileName = '') or (ALine < 1) or not Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) then
  begin
    Exit;
  end;
  // Ein Haltepunkt des Benutzers an derselben Stelle bleibt, wie er ist.
  for mIndex := 0 to mDebugger.SourceBkptCount - 1 do
  begin
    mExisting := mDebugger.SourceBkpts[mIndex];
    if (mExisting <> nil) and TPathKeys.Same(mExisting.FileName, AFileName) and (mExisting.LineNumber = ALine) then
    begin
      Exit;
    end;
  end;
  try
    Result := mDebugger.NewSourceBreakpoint(AFileName, ALine, nil);
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Tests: Haltepunkt nicht gesetzt: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      Result := nil;
    end;
  end;
end;

procedure TAtlasTestsIdeAccess.RemoveBreakpoint(const ABreakpoint: IInterface);
var
  mDebugger: IOTADebuggerServices;
  mBreakpoint: IOTABreakpoint;
begin
  if Supports(ABreakpoint, IOTABreakpoint, mBreakpoint) and
    Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) then
  begin
    mDebugger.RemoveBreakpoint(mBreakpoint);
  end;
end;

procedure TAtlasTestsIdeAccess.ActivateProject(const AProject: string);
var
  mServices: IOTAModuleServices;
  mProject: IOTAProject;
begin
  if (AProject = '') or not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  if Supports(mServices.FindModule(AProject), IOTAProject, mProject) and (mServices.MainProjectGroup <> nil) and
    (mServices.MainProjectGroup.ActiveProject <> mProject) then
  begin
    mServices.MainProjectGroup.ActiveProject := mProject;
  end;
end;

function TAtlasTestsIdeAccess.NewTicker(AIntervalMs: Cardinal; const ATick: TProc): IAtlasTestsTicker;
begin
  Result := TAtlasTestsTimer.Create(AIntervalMs, ATick);
end;

procedure TAtlasTestsIdeAccess.OpenProject(const AFileName: string);
var
  mActions: IOTAActionServices;
begin
  if (AFileName <> '') and Supports(BorlandIDEServices, IOTAActionServices, mActions) then
  begin
    mActions.OpenProject(AFileName, False);
  end;
end;

procedure TAtlasTestsIdeAccess.CloseProject(const AFileName: string);
var
  mModules: IOTAModuleServices;
  mModule: IOTAModule;
begin
  if (AFileName = '') or not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mModule := mModules.FindModule(AFileName);
  if mModule <> nil then
  begin
    mModule.CloseModule(True);
  end;
end;

end.
