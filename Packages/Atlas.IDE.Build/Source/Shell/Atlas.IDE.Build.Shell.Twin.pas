unit Atlas.IDE.Build.Shell.Twin;

// Bau-Zwilling (#2303) in der IDE: setzt den Ablauf (Atlas.IDE.Build.Twin.Hosting.Service) mit allem zusammen, was nur
// die IDE und Windows können: das Skript Tools\Build-Ide.ps1 als eigener Prozess (stdout in eine temporäre Datei, ein
// Zeitgeber fragt ab, ob er fertig ist), das Beenden des eigenen Prozessbaums (taskkill /T auf die Prozessnummer des
// Skripts, nie eine andere IDE), das Statusfeld und das Ergebnisfenster. Nur im Hauptthread.

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellTwin = class
  public
    /// <summary>Befehl „Bau-Zwilling starten“: startet den Lauf; läuft schon einer, bricht er ihn ab.</summary>
    class procedure Run; static;
    /// <summary>Befehl und Zeitgeber freigeben (Teil der Feature-Tabelle).</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Lauf, Prozess, Zeitgeber und Statusfeld weg.</summary>
    class procedure Stop; static;
    class function Started: Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.Types,
  Vcl.ExtCtrls,
  Atlas.Text.CommandLine,
  Atlas.WinBase.Process,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Matrix,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Build.Matrix.Hosting.Dialog,
  Atlas.IDE.Build.Shell.Matrix,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Hosting.Service,
  Atlas.IDE.Build.Twin.Hosting.Texts;

type
  /// <summary>Der laufende Prozess des Skripts samt seiner Ausgabedatei.</summary>
  TTwinProcess = record
    Process: THandle;
    Pid: Cardinal;
    OutputFile: THandle;
    NulHandle: THandle;
    OutputName: string;
    Done: TAtlasTwinDone;
  end;

  TTwinTimer = class(TTimer)
  public
    procedure Tick(ASender: TObject);
  end;

const
  cStatusId = 'atlas.buildTwin';
  cScriptRelative = 'Tools\Build-Ide.ps1';
  cShells: array[0..1] of string = ('pwsh.exe', 'powershell.exe');
  cPollMs = 1000;
  cMaxFolderLevels = 8;

var
  GService: TAtlasTwinService;
  GProcess: TTwinProcess;
  GTimer: TTwinTimer;
  GStarted: Boolean;
  GLastRows: TArray<TAtlasMatrixRow>;

{ Dienste der IDE }

function ProjectToBuild: string;
begin
  Result := TAtlasIdeFiles.GroupFile;
  if Result = '' then
  begin
    Result := TAtlasIdeFiles.ActiveProjectFile;
  end;
end;

/// <summary>Build-Ide.ps1: die Einstellung, sonst Tools\Build-Ide.ps1 im Ordner des Projekts oder darüber.</summary>
function FindScript: string;
var
  mFolder, mCandidate: string;
  mLevel: Integer;
begin
  Result := TAtlasSettings.Current.BuildTwinScript;
  if (Result <> '') and FileExists(Result) then
  begin
    Exit;
  end;
  Result := '';
  mFolder := ExtractFilePath(ProjectToBuild);
  for mLevel := 1 to cMaxFolderLevels do
  begin
    if mFolder = '' then
    begin
      Exit;
    end;
    mCandidate := TPath.Combine(mFolder, cScriptRelative);
    if FileExists(mCandidate) then
    begin
      Result := mCandidate;
      Exit;
    end;
    mFolder := ExtractFilePath(ExcludeTrailingPathDelimiter(mFolder));
  end;
end;

function Targets: string;
begin
  Result := TAtlasSettings.Current.BuildTwinTargets;
end;

procedure CloseProcess;
begin
  if GProcess.Process <> 0 then
  begin
    CloseHandle(GProcess.Process);
  end;
  if GProcess.OutputFile <> 0 then
  begin
    CloseHandle(GProcess.OutputFile);
  end;
  if GProcess.NulHandle <> INVALID_HANDLE_VALUE then
  begin
    CloseHandle(GProcess.NulHandle);
  end;
  if GProcess.OutputName <> '' then
  begin
    TFile.Delete(GProcess.OutputName);
  end;
  GProcess := Default(TTwinProcess);
  GProcess.NulHandle := INVALID_HANDLE_VALUE;
end;

/// <summary>Öffnet die Ausgabedatei (stdout) und NUL (stderr); False mit Grund, wenn das nicht geht.</summary>
function OpenOutput(out AReason: string): Boolean;
begin
  AReason := '';
  GProcess.OutputName := TPath.GetTempFileName;
  GProcess.OutputFile := CreateFile(PChar(GProcess.OutputName), GENERIC_WRITE, FILE_SHARE_READ, nil, CREATE_ALWAYS,
    FILE_ATTRIBUTE_TEMPORARY, 0);
  Result := GProcess.OutputFile <> INVALID_HANDLE_VALUE;
  if not Result then
  begin
    GProcess.OutputFile := 0;
    AReason := SysErrorMessage(GetLastError);
    Exit;
  end;
  GProcess.NulHandle := CreateFile('NUL', GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING,
    0, 0);
end;

/// <summary>Startet pwsh (sonst Windows PowerShell) mit AArguments.</summary>
function Launch(const AArguments: string; out AReason: string): Boolean;
var
  mInfo: TProcessInformation;
  mShell: string;
begin
  Result := False;
  AReason := '';
  for mShell in cShells do
  begin
    Result := TAtlasProcessLauncher.Launch(TAtlasProcessLaunch.Create('', mShell + ' ' + AArguments,
      ExtractFilePath(ProjectToBuild), 0, GProcess.OutputFile, GProcess.NulHandle), mInfo);
    if Result then
    begin
      CloseHandle(mInfo.hThread);
      GProcess.Process := mInfo.hProcess;
      GProcess.Pid := mInfo.dwProcessId;
      Exit;
    end;
    AReason := SysErrorMessage(GetLastError);
  end;
end;

function Run(const AArguments: string; const ADone: TAtlasTwinDone; out AReason: string): Boolean;
begin
  CloseProcess;
  Result := OpenOutput(AReason) and Launch(AArguments, AReason);
  if not Result then
  begin
    CloseProcess;
    Exit;
  end;
  GProcess.Done := ADone;
  GTimer.Enabled := True;
end;

/// <summary>Beendet den Prozessbaum des Skripts (und damit die Bau-IDE, die es gestartet hat): nur diese Prozessnummer.
/// </summary>
procedure StopProcess;
var
  mInfo: TProcessInformation;
begin
  if GProcess.Pid = 0 then
  begin
    Exit;
  end;
  if TAtlasProcessLauncher.Launch(TAtlasProcessLaunch.Create('',
    'taskkill.exe /T /F /PID ' + IntToStr(GProcess.Pid), '', 0, 0, 0), mInfo) then
  begin
    CloseHandle(mInfo.hThread);
    CloseHandle(mInfo.hProcess);
  end;
end;

procedure Progress(ADone, ATotal: Integer; const AName: string);
begin
  if ATotal = 0 then
  begin
    TAtlasIdeHost.SetStatusExtra(cStatusId, '');
    Exit;
  end;
  TAtlasIdeHost.SetStatusField(cStatusId,
    TAtlasTwinStrings.Fmt(TAtlasTwinTextId.StatusProgress, [ADone + 1, ATotal, AName]),
    TAtlasTwinStrings.Fmt(TAtlasTwinTextId.StatusTooltip, [ADone, ATotal, AName]),
    procedure(APoint: TPoint)
    begin
      TAtlasBuildShellTwin.Run;
    end);
end;

procedure ShowRows(const ARows: TArray<TAtlasMatrixRow>);
var
  mDialog: TAtlasMatrixDialog;
  mTarget: TAtlasCompilerMessage;
  mJump: Boolean;
begin
  mDialog := TAtlasMatrixDialog.CreateDialog(nil, ARows);
  try
    mDialog.Caption := TAtlasTwinStrings.Text(TAtlasTwinTextId.Title);
    mDialog.ShowModal;
    mJump := mDialog.HasJump;
    if mJump then
    begin
      mTarget := mDialog.JumpTarget;
    end;
  finally
    mDialog.Free;
  end;
  if mJump then
  begin
    TAtlasIdeNavigation.GoToLocation(mTarget.FileName, Max(0, mTarget.Line - 1), Max(0, mTarget.Column - 1));
  end;
end;

/// <summary>Das Statusfeld bleibt nach dem Lauf mit dem Ergebnis stehen; ein Klick öffnet das Fenster.</summary>
procedure ShowResultField(const ARows: TArray<TAtlasMatrixRow>);
var
  mFailed, mIndex: Integer;
  mText: string;
begin
  mFailed := 0;
  for mIndex := 0 to High(ARows) do
  begin
    if ARows[mIndex].State <> TAtlasMatrixState.Succeeded then
    begin
      Inc(mFailed);
    end;
  end;
  mText := TAtlasTwinStrings.Text(TAtlasTwinTextId.StatusOk);
  if mFailed > 0 then
  begin
    mText := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.StatusFailed, [mFailed]);
  end;
  TAtlasIdeHost.SetStatusField(cStatusId, mText, TAtlasTwinStrings.Text(TAtlasTwinTextId.Title),
    procedure(APoint: TPoint)
    begin
      ShowRows(GLastRows);
    end);
end;

procedure Finished(const ARows: TArray<TAtlasMatrixRow>; ACancelled: Boolean);
begin
  GLastRows := ARows;
  ShowResultField(ARows);
  ShowRows(ARows);
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

function Services: TAtlasTwinServices;
begin
  Result := Default(TAtlasTwinServices);
  Result.Project := ProjectToBuild;
  Result.Script := FindScript;
  Result.Targets := Targets;
  Result.Busy := TAtlasBuildShellMatrix.OwnBuildRunning;
  Result.Run := Run;
  Result.Stop := StopProcess;
  Result.Progress := Progress;
  Result.Finished := Finished;
  Result.Message := HostMessage;
end;

{ TTwinTimer }

procedure TTwinTimer.Tick(ASender: TObject);
var
  mDone: TAtlasTwinDone;
  mOutput: string;
  mExit: Cardinal;
begin
  if (GProcess.Process = 0) or (WaitForSingleObject(GProcess.Process, 0) <> WAIT_OBJECT_0) then
  begin
    Exit;
  end;
  Enabled := False;
  mExit := High(Cardinal);
  GetExitCodeProcess(GProcess.Process, mExit);
  CloseHandle(GProcess.OutputFile);
  GProcess.OutputFile := 0;
  mOutput := '';
  if FileExists(GProcess.OutputName) then
  begin
    mOutput := TFile.ReadAllText(GProcess.OutputName, TEncoding.UTF8);
  end;
  mDone := GProcess.Done;
  CloseProcess;
  if Assigned(mDone) then
  begin
    mDone(mOutput, Integer(mExit), '');
  end;
end;

{ TAtlasBuildShellTwin }

class procedure TAtlasBuildShellTwin.Run;
begin
  if GService = nil then
  begin
    Exit;
  end;
  if GService.Running then
  begin
    GService.Cancel;
  end
  else
  begin
    GService.Start;
  end;
end;

class procedure TAtlasBuildShellTwin.Start(const AScope: IAtlasModuleScope);
begin
  GService := TAtlasTwinService.Create(Services);
  GTimer := TTwinTimer.Create(nil);
  GTimer.Interval := cPollMs;
  GTimer.OnTimer := GTimer.Tick;
  GTimer.Enabled := False;
  GStarted := True;
end;

class procedure TAtlasBuildShellTwin.Stop;
begin
  GStarted := False;
  FreeAndNil(GTimer);
  FreeAndNil(GService);
  StopProcess;
  CloseProcess;
  GLastRows := nil;
  TAtlasIdeHost.SetStatusExtra(cStatusId, '');
end;

class function TAtlasBuildShellTwin.Started: Boolean;
begin
  Result := GStarted;
end;

initialization
  GProcess.NulHandle := INVALID_HANDLE_VALUE;

end.
