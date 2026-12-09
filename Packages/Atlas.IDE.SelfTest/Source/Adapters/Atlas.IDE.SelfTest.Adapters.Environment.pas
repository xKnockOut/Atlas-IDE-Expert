unit Atlas.IDE.SelfTest.Adapters.Environment;

// Was die Sitzung des Selbsttests sonst von der IDE braucht (#3638): erfüllt IAtlasSelfTestEnvironment. Den Ordner der
// Szenarien findet es neben der Projektgruppe (Atlas.IDE.SelfTest.Adapters.Folders), Berichte liegen unter
// %LOCALAPPDATA%\Atlas\selftest und werden atomar geschrieben, der Dialog „Bericht speichern“ ist der Windows-Dialog,
// Szenariodateien öffnet die IDE über TAtlasIdeNavigation. Der Zeitgeber ruft alle 100 ms OnTick, solange ein Lauf
// besteht; eine Ausnahme dort hält ihn an und steht im Protokoll (sie darf nicht in die Nachrichtenschleife der IDE
// gelangen). Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TAtlasIdeSelfTestEnvironment = class(TInterfacedObject, IAtlasSelfTestEnvironment)
  private const
    cTickMs = 100;
  private
    FTimer: TTimer;
    FOnTick: TProc;
    procedure TimerFired(ASender: TObject);
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ordner der Berichte: %LOCALAPPDATA%\Atlas\selftest.</summary>
    class function DefaultReportFolder: string; static;
    function ScenarioFolder: string;
    function AtlasVersion: string;
    function Now: TDateTime;
    function NowUtc: TDateTime;
    function ChooseReportFile(const ADefaultName: string; out AFileName: string): Boolean;
    function WriteReport(const AFileName, AText: string; out AError: string): Boolean;
    procedure OpenAt(const AFileName: string; ALine: Integer);
    procedure SetTicking(AOn: Boolean);
    function ReportFolder: string;
    function IdeReady: Boolean;
    procedure CloseIde;
    /// <summary>Wird vom Zeitgeber gerufen, solange ein Lauf besteht (die Sitzung setzt ihr Tick ein).</summary>
    property OnTick: TProc read FOnTick write FOnTick;
  end;

implementation

uses
  System.IOUtils,
  System.Math,
  System.DateUtils,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Forms,
  Vcl.Dialogs,
  Atlas.Text.Product.Version,
  Atlas.Text.SelfTestFile,
  Atlas.Plugin.Files.DataFile,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.SelfTest.Adapters.Folders,
  Atlas.IDE.SelfTest.Adapters.Texts;

{ TAtlasIdeSelfTestEnvironment }

constructor TAtlasIdeSelfTestEnvironment.Create;
begin
  inherited Create;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := TimerFired;
end;

destructor TAtlasIdeSelfTestEnvironment.Destroy;
begin
  FOnTick := nil;
  FreeAndNil(FTimer);
  inherited Destroy;
end;

class function TAtlasIdeSelfTestEnvironment.DefaultReportFolder: string;
begin
  Result := TSelfTestFiles.Folder(TPath.Combine(TPath.GetCachePath, 'Atlas'));
end;

function TAtlasIdeSelfTestEnvironment.ReportFolder: string;
begin
  Result := DefaultReportFolder;
end;

function TAtlasIdeSelfTestEnvironment.IdeReady: Boolean;
begin
  Result := not Application.Terminated and (Application.MainForm <> nil) and Application.MainForm.Visible;
end;

procedure TAtlasIdeSelfTestEnvironment.CloseIde;
begin
  // Wie ein Klick auf das Kreuz: Die IDE fragt bei Ungespeichertem nach und beendet sich sonst regulär.
  if (Application.MainForm <> nil) and Application.MainForm.HandleAllocated then
  begin
    PostMessage(Application.MainForm.Handle, WM_CLOSE, 0, 0);
  end;
end;

procedure TAtlasIdeSelfTestEnvironment.TimerFired(ASender: TObject);
begin
  if not Assigned(FOnTick) then
  begin
    Exit;
  end;
  try
    FOnTick();
  except
    on E: Exception do
    begin
      FTimer.Enabled := False;
      TAtlasIdeHost.Log('Selbsttest: ' + E.ClassName + ': ' + E.Message);
    end;
  end;
end;

function TAtlasIdeSelfTestEnvironment.ScenarioFolder: string;
begin
  Result := TAtlasSelfTestFolders.ScenarioFolder(GetEnvironmentVariable(TAtlasSelfTestFolders.cEnvironmentVariable),
    TAtlasHostIdeAccess.ProjectGroup,
    function(const APath: string): Boolean
    begin
      Result := DirectoryExists(APath);
    end);
end;

function TAtlasIdeSelfTestEnvironment.AtlasVersion: string;
begin
  Result := TAtlasVersion.cVersion;
end;

function TAtlasIdeSelfTestEnvironment.Now: TDateTime;
begin
  Result := System.SysUtils.Now;
end;

function TAtlasIdeSelfTestEnvironment.NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(System.SysUtils.Now);
end;

function TAtlasIdeSelfTestEnvironment.ChooseReportFile(const ADefaultName: string; out AFileName: string): Boolean;
var
  mDialog: TSaveDialog;
begin
  AFileName := '';
  mDialog := TSaveDialog.Create(nil);
  try
    mDialog.Title := TAtlasSelfTestAdapterTexts.Text(TAtlasSelfTestAdapterTextId.ReportDialogTitle);
    mDialog.Filter := TAtlasSelfTestAdapterTexts.Text(TAtlasSelfTestAdapterTextId.ReportDialogFilter);
    mDialog.DefaultExt := 'json';
    // Der Ordner entsteht erst mit dem ersten Bericht; ohne ihn öffnet der Dialog irgendwo anders.
    ForceDirectories(ReportFolder);
    mDialog.InitialDir := ReportFolder;
    mDialog.FileName := ADefaultName;
    mDialog.Options := mDialog.Options + [ofOverwritePrompt, ofPathMustExist];
    Result := mDialog.Execute;
    if Result then
    begin
      AFileName := mDialog.FileName;
    end;
  finally
    mDialog.Free;
  end;
end;

function TAtlasIdeSelfTestEnvironment.WriteReport(const AFileName, AText: string; out AError: string): Boolean;
begin
  AError := '';
  try
    TAtlasDataFile.Write(AFileName, AText);
    Result := True;
  except
    on E: Exception do
    begin
      Result := False;
      AError := E.Message;
    end;
  end;
end;

procedure TAtlasIdeSelfTestEnvironment.OpenAt(const AFileName: string; ALine: Integer);
begin
  TAtlasIdeNavigation.GoToLocation(AFileName, Max(ALine - 1, 0), 0);
end;

procedure TAtlasIdeSelfTestEnvironment.SetTicking(AOn: Boolean);
begin
  FTimer.Enabled := AOn;
end;

end.
