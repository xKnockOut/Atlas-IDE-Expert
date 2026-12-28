unit Atlas.IDE.SelfTest.Shell.TestEnvironment;

// Attrappe der Umgebung des Selbsttests (#3638) für die Tests der Sitzung und des Laufs ohne Bedienung: Ordner,
// Uhr (UtcNow, von Hand zu verstellen), Bereitschaft der IDE, geschriebene Berichte, geöffnete Stellen, Zeitgeber
// und die Aufforderung, die IDE zu beenden. Ohne VCL.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TFakeEnvironment = class(TInterfacedObject, IAtlasSelfTestEnvironment)
  public
    Folder: string;
    Ticking: Boolean;
    TickChanges: Integer;
    ReportFile: string;
    ReportDir: string;
    UtcNow: TDateTime;
    Ready: Boolean;
    Closed: Integer;
    WriteFails: Boolean;
    Written: TDictionary<string, string>;
    Opened: TList<string>;
    constructor Create(const AFolder: string);
    destructor Destroy; override;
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
  end;

implementation

{ TFakeEnvironment }

constructor TFakeEnvironment.Create(const AFolder: string);
begin
  inherited Create;
  Folder := AFolder;
  ReportDir := 'reports';
  UtcNow := EncodeDate(2026, 12, 8) + EncodeTime(14, 42, 0, 0);
  Ready := True;
  Written := TDictionary<string, string>.Create;
  Opened := TList<string>.Create;
end;

destructor TFakeEnvironment.Destroy;
begin
  Opened.Free;
  Written.Free;
  inherited Destroy;
end;

function TFakeEnvironment.ScenarioFolder: string;
begin
  Result := Folder;
end;

function TFakeEnvironment.AtlasVersion: string;
begin
  Result := '2.5.0';
end;

function TFakeEnvironment.Now: TDateTime;
begin
  Result := EncodeDate(2026, 12, 8) + EncodeTime(15, 42, 0, 0);
end;

function TFakeEnvironment.NowUtc: TDateTime;
begin
  Result := UtcNow;
end;

function TFakeEnvironment.ChooseReportFile(const ADefaultName: string; out AFileName: string): Boolean;
begin
  AFileName := ReportFile;
  Result := ReportFile <> '';
end;

function TFakeEnvironment.WriteReport(const AFileName, AText: string; out AError: string): Boolean;
begin
  AError := '';
  Result := not WriteFails;
  if Result then
  begin
    Written.AddOrSetValue(AFileName, AText);
  end
  else
  begin
    AError := 'disk full';
  end;
end;

procedure TFakeEnvironment.OpenAt(const AFileName: string; ALine: Integer);
begin
  Opened.Add(AFileName + '|' + IntToStr(ALine));
end;

procedure TFakeEnvironment.SetTicking(AOn: Boolean);
begin
  Ticking := AOn;
  Inc(TickChanges);
end;

function TFakeEnvironment.ReportFolder: string;
begin
  Result := ReportDir;
end;

function TFakeEnvironment.IdeReady: Boolean;
begin
  Result := Ready;
end;

procedure TFakeEnvironment.CloseIde;
begin
  Inc(Closed);
end;

end.
