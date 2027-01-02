unit Atlas.Tests.McpProject;

// Testhilfe: MCP-Server wie im MCP-Modus (ServerHost: alle Werkzeuge, batch, Konventionen, Nachladen vor
// jedem Aufruf) über einem kleinen Projekt in einem Temp-Ordner. Lauf.dproj mit den Units Farben (Aufzählung und
// Klasse), Wahl (nutzt Farben) und Lager (zwei unabhängige Klassen, teilbar, ein TODO). Für die Tests der Werkzeuggruppen
// Mcp.Internals.Tools.* und der Einrichtung in Shell.Mcp.*.

interface

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.Logging.Contract,
  Mcp.Internals.Server,
  Shell.Mcp.Services,
  Mcp.Internals.Runtime;

type
  /// <summary>Projektordner mit MCP-Server. Nach Create liegen die Dateien im Ordner; Start richtet den Server ein
  /// und lädt den Index. Weitere Dateien vor Start mit WriteFile.</summary>
  TTestMcpProject = class
  private
    FFolder: string;
    FLogger: ILogger;
    FServices: TMcpServices;
    FRuntime: TMcpRuntime;
    FStarted: Boolean;
    FLanguage: TTextLanguage;
    /// <summary>Hält Server und Dienste an und gibt sie frei.</summary>
    procedure Stop;
    function GetServer: TMcpServer;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Absoluter Pfad von AName im Projektordner.</summary>
    function PathOf(const AName: string): string;
    /// <summary>Schreibt AText (UTF-8 ohne BOM) nach AName im Projektordner; Unterordner entstehen.</summary>
    procedure WriteFile(const AName, AText: string);
    /// <summary>Dienste, Server mit ServerHost (ARestricted), Laden der Gruppe mit den globalen Einstellungen
    /// AGlobalSettings (JSON wie settings.json) und Warten auf den Index.</summary>
    procedure Start(ARestricted: Boolean = False; const AGlobalSettings: string = '');
    /// <summary>Neuer Server auf demselben Ordner samt Index-Cache, wie nach einem Neustart.</summary>
    procedure Restart;
    /// <summary>Text der Antwort von AName mit AArguments (JSON); AIsError aus isError.</summary>
    function Call(const AName, AArguments: string; out AIsError: Boolean): string;
    /// <summary>Text der Antwort; der Aufruf muss gelingen.</summary>
    function Text(const AName, AArguments: string): string;
    /// <summary>Text der Antwort; der Aufruf muss als Fehler enden.</summary>
    function Error(const AName, AArguments: string): string;
    property Folder: string read FFolder;
    property Server: TMcpServer read GetServer;
    property Services: TMcpServices read FServices;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.TestFramework,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Projects.ConditionalSymbols,
  Core.Workspace.Listings,
  Shell.Mcp.ServerSetup,
  {$IFNDEF FPC}
  System.Classes,
  Atlas.Tests.LeakMonitor,
  {$ENDIF}
  Atlas.Tests.McpToolBench,
  Atlas.Tests.TempFolder,
  Atlas.Tests.McpRuntime;

{$IFNDEF FPC}
const
  /// <summary>Höchstens so lange wartet Start auf das Ende der Threads, die das Laden begonnen hat.</summary>
  cThreadsEndMs: UInt64 = 10000;

/// <summary>Wartet, bis kein Thread mit Nummer ab AFirst mehr läuft; False nach cThreadsEndMs.</summary>
function AwaitThreadsEnd(AFirst: Int64): Boolean;
var
  mStarted: UInt64;
begin
  mStarted := TThread.GetTickCount64;
  while ThreadsRunningSince(AFirst) and (TThread.GetTickCount64 - mStarted < cThreadsEndMs) do
  begin
    TThread.Sleep(1);
  end;
  Result := not ThreadsRunningSince(AFirst);
end;
{$ENDIF}

const
  cDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Lauf.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="Farben.pas"/>'#13#10'    <DCCReference Include="Wahl.pas"/>'#13#10 +
    '    <DCCReference Include="Lager.pas"/>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cProgramm = 'program Lauf;'#13#10'uses'#13#10'  Farben in ''Farben.pas'','#13#10'  Wahl in ''Wahl.pas'','#13#10 +
    '  Lager in ''Lager.pas'';'#13#10'begin'#13#10'end.'#13#10;
  cFarben = 'unit Farben;'#13#10'interface'#13#10'type'#13#10'  TFarbe = (fbRot, fbGruen);'#13#10 +
    '  TFarbTafel = class'#13#10'  public'#13#10'    function Anzahl: Integer;'#13#10'  end;'#13#10 +
    'implementation'#13#10'function TFarbTafel.Anzahl: Integer;'#13#10'begin'#13#10'  Result := 2;'#13#10 +
    'end;'#13#10'end.'#13#10;
  cWahl = 'unit Wahl;'#13#10'interface'#13#10'uses'#13#10'  Farben;'#13#10'type'#13#10 +
    '  TWahl = class'#13#10'  private'#13#10'    FTafel: TFarbTafel;'#13#10'  end;'#13#10 +
    'function Name(AFarbe: TFarbe): string;'#13#10'implementation'#13#10 +
    'function Name(AFarbe: TFarbe): string;'#13#10'begin'#13#10'  Result := '''';'#13#10 +
    '  case AFarbe of'#13#10'    fbRot:'#13#10'      Result := ''rot'';'#13#10'  end;'#13#10'end;'#13#10'end.'#13#10;

/// <summary>Unit Lager: TKiste und TRegal ohne Verbindung, je eine Methode mit 20 Füllzeilen (zusammen etwa 70
/// Zeilen, mit maxLines 40 in zwei Units teilbar); ein TODO in TKiste.Fuellen.</summary>
function LagerText: string;
var
  mFiller: string;
  mIndex: Integer;
begin
  mFiller := '';
  for mIndex := 1 to 20 do
  begin
    mFiller := mFiller + '  Inc(FInhalt);'#13#10;
  end;
  Result := 'unit Lager;'#13#10'interface'#13#10'type'#13#10 +
    '  TKiste = class'#13#10'  private'#13#10'    FInhalt: Integer;'#13#10'  public'#13#10 +
    '    procedure Fuellen(AMenge: Integer);'#13#10'    function Inhalt: Integer;'#13#10'  end;'#13#10 +
    '  TRegal = class'#13#10'  private'#13#10'    FInhalt: Integer;'#13#10'  public'#13#10 +
    '    procedure Erweitern;'#13#10'    function Faecher: Integer;'#13#10'  end;'#13#10 +
    'implementation'#13#10'procedure TKiste.Fuellen(AMenge: Integer);'#13#10'begin'#13#10 +
    '  // TODO: Obergrenze pruefen'#13#10'  FInhalt := FInhalt + AMenge;'#13#10 + mFiller + 'end;'#13#10 +
    'function TKiste.Inhalt: Integer;'#13#10'begin'#13#10'  Result := FInhalt;'#13#10'end;'#13#10 +
    'procedure TRegal.Erweitern;'#13#10'begin'#13#10 + mFiller + 'end;'#13#10 +
    'function TRegal.Faecher: Integer;'#13#10'begin'#13#10'  Result := FInhalt;'#13#10'end;'#13#10'end.'#13#10;
end;

{ TTestMcpProject }

constructor TTestMcpProject.Create;
begin
  inherited Create;
  // Die Tests prüfen deutsche Antworten; die Sprache des Prozesses kommt im Destruktor zurück.
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-mcpproject-' +
    TGUID.NewGuid.ToString.Replace('{', '').Replace('}', ''));
  TDirectory.CreateDirectory(FFolder);
  WriteFile('Lauf.dproj', cDproj);
  WriteFile('Lauf.dpr', cProgramm);
  WriteFile('Farben.pas', cFarben);
  WriteFile('Wahl.pas', cWahl);
  WriteFile('Lager.pas', LagerText);
end;

procedure TTestMcpProject.Stop;
begin
  if FStarted then
  begin
    FServices.Group.Stop;
    FreeAndNil(FRuntime);
    FServices.Free;
    FServices := Default(TMcpServices);
    FStarted := False;
  end;
end;

function TTestMcpProject.GetServer: TMcpServer;
begin
  Result := FRuntime.Server;
end;

procedure TTestMcpProject.Restart;
begin
  Stop;
  Start;
end;

destructor TTestMcpProject.Destroy;
begin
  Stop;
  FLogger := nil;
  // Die Ordnerlisten teilen alle Arbeitsbereiche des Prozesses; je Testordner bliebe sonst ein Eintrag stehen.
  TSharedUnitListings.Clear;
  // Ebenso die gemerkten Symbole der Projektdatei (Regel undefined-conditional).
  TProjectConditionals.Forget;
  TTestTempFolder.Remove(FFolder);
  TAtlasLocale.Use(FLanguage);
  inherited Destroy;
end;

function TTestMcpProject.PathOf(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName.Replace('/', PathDelim));
end;

procedure TTestMcpProject.WriteFile(const AName, AText: string);
begin
  TDirectory.CreateDirectory(ExtractFileDir(PathOf(AName)));
  // Ohne BOM: Auch Map-Dateien und ZIP-Kennungen gehen so unverändert auf die Platte.
  TFile.WriteAllBytes(PathOf(AName), TEncoding.UTF8.GetBytes(AText));
end;

procedure TTestMcpProject.Start(ARestricted: Boolean; const AGlobalSettings: string);
{$IFNDEF FPC}
var
  mFirstThread: Int64;
{$ENDIF}
begin
  {$IFNDEF FPC}
  mFirstThread := StartedThreads + 1;
  {$ENDIF}
  FLogger := TLogger.Create;
  FServices := TMcpServices.Create(FFolder, FLogger);
  FStarted := True;
  FServices.Group.CacheRoot := PathOf('Cache');
  FRuntime := TTestMcpRuntime.Over(FServices, ServerHost(FServices, ARestricted, FLogger, nil));
  FServices.Group.Load(AGlobalSettings);
  Assert.IsTrue(FServices.Group.WaitForIndex(60000), 'Index fertig');
  {$IFNDEF FPC}
  // Der Index ist schon fertig gemeldet, während sein Thread noch aufräumt. Diese Freigaben gehören zum Setup;
  // fielen sie in den Test, meldete der Leckmonitor ein Leck (#4703).
  Assert.IsTrue(AwaitThreadsEnd(mFirstThread), 'Threads des Ladens sind beendet');
  {$ENDIF}
end;

function TTestMcpProject.Call(const AName, AArguments: string; out AIsError: Boolean): string;
begin
  Result := TMcpToolCalls.Call(Server, AName, AArguments, AIsError);
end;

function TTestMcpProject.Text(const AName, AArguments: string): string;
begin
  Result := TMcpToolCalls.Text(Server, AName, AArguments);
end;

function TTestMcpProject.Error(const AName, AArguments: string): string;
begin
  Result := TMcpToolCalls.Error(Server, AName, AArguments);
end;

end.
