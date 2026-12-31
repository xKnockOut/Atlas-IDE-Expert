unit Mcp.Internals.IdeConnection.Tests;

// Tests für die Verbindung des MCP-Servers zur laufenden IDE (TMcpIde) mit einem nachgestellten Plugin: Zustand der
// IDE lesen, Quelltext über den Editor oder die Platte schreiben, Bauen, Fragen und Debuggen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.IdePluginFake,
  Mcp.Contract.Process,
  Mcp.Internals.IdeConnection;

type
  [TestFixture]
  TMcpToolsIdeTests = class
  private
    FPlugin: TIdePluginFake;
    /// <summary>Hält FPlugin am Leben.</summary>
    FHost: IMcpProcessHost;
    FIde: TMcpIde;
    FFolder: string;
    FFile: string;
    /// <summary>Text der EMcpToolError aus ARun; '' ohne Ausnahme.</summary>
    function ErrorOf(const ARun: TTestLocalMethod): string;
    /// <summary>Die Datei FFile ist im Editor der IDE offen.</summary>
    procedure OpenFileInIde;
    /// <summary>Feld AName des letzten Auftrags an das Plugin.</summary>
    function Requested(const AName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Nur die laufende IDE zählt; kaputte Dateien und beendete Prozesse fallen weg.</summary>
    [Test]
    procedure ReadsStateOfRunningIdeOnly;
    /// <summary>Ist die Datei im Editor offen, ändert sie das Plugin; die Platte bleibt.</summary>
    [Test]
    procedure WriteGoesToEditor;
    /// <summary>Nicht offen bzw. inzwischen geschlossen: Der Server schreibt selbst, Zeilenenden bleiben.</summary>
    [Test]
    procedure WriteFallsBackToDisk;
    [Test]
    procedure RefusedWriteIsToolError;
    [Test]
    procedure HoldFollowsAnswer;
    [Test]
    procedure BuildReturnsResultOfIde;
    [Test]
    procedure BuildErrorsNameReason;
    /// <summary>Projekt in keiner IDE offen: geht an die IDE, wenn der Aufrufer das Öffnen erlaubt.</summary>
    [Test]
    procedure BuildMayOpenProject;
    [Test]
    procedure QuestionReachesHuman;
    [Test]
    procedure QuestionWithoutIdeOrText;
    [Test]
    procedure DebugStaysAtStartedIde;
    [Test]
    procedure DebugWithoutSessionPicksAnew;
    [Test]
    procedure DebugErrorsNameReason;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Compiler.Contract.IdeBuild,
  Atlas.Tests.TempFolder,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.Text.IdeContext.Contract,
  Atlas.Text.IdeContext,
  Mcp.Internals.EditTools,
  Mcp.Internals.IdeDebug,
  Mcp.Contract.Errors;

const
  cProject = 'C:\P\App.dproj';
  cBuildAnswer = '{"ok":true,"build":{"project":"C:\\P\\App.dproj","kind":"build","configuration":"Debug",' +
    '"platform":"Win32","success":true,"durationMs":1200,"finishedAt":"2026-10-16T10:00:00.000+02:00",' +
    '"requestedBy":"mcp","messages":[]}}';
  cProjectState = '"projects":["C:\\P\\App.dproj"],"activeProject":"C:\\P\\App.dproj"';

/// <summary>AText als JSON-Zeichenkette samt Anführungszeichen.</summary>
function Quoted(const AText: string): string;
begin
  Result := '"' + AText.Replace('\', '\\') + '"';
end;

function TestOrigin: TAtlasAssistantOrigin;
begin
  Result := TAtlasAssistantOrigin.Make('Testclient', 'abc');
end;

/// <summary>Löst Dateinamen von Haltepunkten im Ordner C:\P auf.</summary>
function PlaceIn: TMcpIdeDebugResolve;
begin
  Result :=
    function(AFileName: string): string
    begin
      Result := 'C:\P\' + AFileName;
    end;
end;

{ TMcpToolsIdeTests }

procedure TMcpToolsIdeTests.Setup;
var
  mSession: IMcpIdeDebugSession;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-McpIde-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
  FFile := TPath.Combine(FFolder, 'Datei.pas');
  TFile.WriteAllText(FFile, 'alt'#13#10, TEncoding.UTF8);
  FPlugin := TIdePluginFake.Create;
  FHost := FPlugin;
  mSession := TMcpIdeDebugSession.Create;
  FIde := TMcpIde.Create(FHost, TestOrigin).Debugging(mSession);
end;

procedure TMcpToolsIdeTests.TearDown;
begin
  FIde := Default(TMcpIde);
  FHost := nil;
  FPlugin := nil;
  TTestTempFolder.Remove(FFolder);
  FFile := '';
end;

function TMcpToolsIdeTests.ErrorOf(const ARun: TTestLocalMethod): string;
begin
  Result := '';
  try
    ARun();
  except
    on E: EMcpToolError do
      Result := E.Message;
  end;
end;

procedure TMcpToolsIdeTests.OpenFileInIde;
begin
  FPlugin.Publish('"open":["C:\\P\\Andere.pas",' + Quoted(FFile) + ']');
end;

function TMcpToolsIdeTests.Requested(const AName: string): string;
var
  mRequest: TJSONObject;
begin
  mRequest := TJSONObject.ParseJSONValue(FPlugin.LastRequest) as TJSONObject;
  try
    Result := mRequest.GetValue<string>(AName, '');
  finally
    mRequest.Free;
  end;
end;

procedure TMcpToolsIdeTests.ReadsStateOfRunningIdeOnly;
var
  mContext: TIdeContext;
  mContexts: TArray<TIdeContext>;
  mDead: string;
begin
  Assert.AreEqual(0, Integer(Length(FIde.RunningIdePids)));
  FPlugin.Publish('"files":["C:\\P\\Haupt.pas","C:\\P\\Daten.pas"]');
  mContext := Default(TIdeContext);
  mContext.Pid := FPlugin.Pid;
  mContext.Project.FileName := cProject;
  FPlugin.PublishContext(TIdeContexts.ToJson(mContext));
  mDead := TPath.Combine(TIdePluginFake.Folder, 'editor-dirty-' + UIntToStr(FPlugin.Pid) + '-tot.json');
  TFile.WriteAllText(mDead, '{"pid":1999999999,"files":["C:\\P\\Tot.pas"],"open":["C:\\P\\Tot.pas"]}');
  try
    Assert.AreEqual('C:\P\Haupt.pas|C:\P\Daten.pas', string.Join('|', FIde.EditorDirtyFiles));
    Assert.AreEqual(1, Integer(Length(FIde.RunningIdePids)));
    Assert.AreEqual(FPlugin.Pid, FIde.RunningIdePids[0]);
    mContexts := FIde.IdeContexts;
    Assert.AreEqual(1, Integer(Length(mContexts)));
    Assert.AreEqual(cProject, mContexts[0].Project.FileName);
    FPlugin.PublishContext('{halb geschrieben');
    Assert.AreEqual(0, Integer(Length(FIde.IdeContexts)));
  finally
    TFile.Delete(mDead);
  end;
end;

procedure TMcpToolsIdeTests.WriteGoesToEditor;
begin
  OpenFileInIde;
  FPlugin.Answer := '{"applied":true}';
  FIde.WriteSourceText(FFile, 'neu'#13#10);
  Assert.AreEqual('alt'#13#10, TFile.ReadAllText(FFile, TEncoding.UTF8), 'die Platte schreibt die IDE');
  Assert.AreEqual(FFile, Requested('file'));
  Assert.AreEqual('alt'#13#10, Requested('expected'));
  Assert.AreEqual('neu'#13#10, Requested('text'));
  Assert.AreEqual('Testclient', Requested('client'));
end;

procedure TMcpToolsIdeTests.WriteFallsBackToDisk;
begin
  FIde.WriteSourceText(FFile, 'neu'#13#10);
  Assert.AreEqual('neu'#13#10, TFile.ReadAllText(FFile, TEncoding.UTF8));
  Assert.AreEqual('', FPlugin.LastRequest);
  OpenFileInIde;
  FPlugin.Answer := '{"notOpen":true}';
  FIde.WriteSourceText(FFile, 'neuer'#13#10);
  Assert.AreEqual('neuer'#13#10, TFile.ReadAllText(FFile, TEncoding.UTF8));
end;

procedure TMcpToolsIdeTests.RefusedWriteIsToolError;
begin
  OpenFileInIde;
  FPlugin.Answer := '{"applied":false,"reason":"Puffer geändert"}';
  Assert.AreEqual('IDE: Puffer geändert', ErrorOf(
    procedure
    begin
      FIde.WriteSourceText(FFile, 'neu'#13#10);
    end));
  Assert.AreEqual('alt'#13#10, TFile.ReadAllText(FFile, TEncoding.UTF8));
end;

procedure TMcpToolsIdeTests.HoldFollowsAnswer;
var
  mReason: string;
begin
  Assert.AreEqual<TMcpHoldResult>(TMcpHoldResult.Refused, FIde.HoldSourceText(FFile, 'alt', 'neu', mReason));
  Assert.Contains(mReason, FFile, 'ohne IDE');
  OpenFileInIde;
  FPlugin.Answer := '{"held":true}';
  Assert.AreEqual<TMcpHoldResult>(TMcpHoldResult.Held, FIde.HoldSourceText(FFile, 'alt', 'neu', mReason));
  Assert.Contains(FPlugin.LastRequest, '"hold":true');
  FPlugin.Answer := '{"applied":true}';
  Assert.AreEqual<TMcpHoldResult>(TMcpHoldResult.Applied, FIde.HoldSourceText(FFile, 'alt', 'neu', mReason));
  FPlugin.Answer := '{"reason":"abgelehnt"}';
  Assert.AreEqual<TMcpHoldResult>(TMcpHoldResult.Refused, FIde.HoldSourceText(FFile, 'alt', 'neu', mReason));
  Assert.AreEqual('IDE: abgelehnt', mReason);
  FPlugin.Answer := '{"notOpen":true}';
  Assert.AreEqual<TMcpHoldResult>(TMcpHoldResult.Refused, FIde.HoldSourceText(FFile, 'alt', 'neu', mReason));
  Assert.Contains(mReason, FFile, 'inzwischen geschlossen');
  Assert.AreEqual('alt'#13#10, TFile.ReadAllText(FFile, TEncoding.UTF8), 'nie selbst schreiben');
end;

procedure TMcpToolsIdeTests.BuildReturnsResultOfIde;
var
  mBuild: TIdeBuild;
begin
  FPlugin.Publish(cProjectState);
  FPlugin.Answer := cBuildAnswer;
  mBuild := FIde.BuildInIde('C:\P', '', '', 'Debug', 'Win32', Default(TMcpIdeOpen));
  Assert.IsTrue(mBuild.Success);
  Assert.AreEqual(cProject, mBuild.Project);
  Assert.AreEqual(cProject, Requested('project'), 'aktives Projekt');
  Assert.AreEqual('make', Requested('mode'), 'Vorgabe');
  Assert.AreEqual('Debug', Requested('configuration'));
  Assert.AreEqual('Win32', Requested('platform'));
end;

procedure TMcpToolsIdeTests.BuildErrorsNameReason;

  function BuildError(const AMode: string): string;
  begin
    Result := ErrorOf(
      procedure
      begin
        FIde.BuildInIde('C:\P', cProject, AMode, '', '', Default(TMcpIdeOpen));
      end);
  end;

begin
  Assert.Contains(BuildError('rebuild'), '"mode"');
  Assert.Contains(BuildError('make'), 'Keine RAD-Studio-IDE mit Atlas-Plugin läuft');
  FPlugin.Publish(cProjectState);
  FPlugin.Answer := '{"ok":false,"reason":"Debugger läuft"}';
  Assert.AreEqual('Debugger läuft', BuildError('make'));
  FPlugin.Answer := '{"ok":true}';
  Assert.Contains(BuildError('make'), 'Ergebnis', 'ohne Ergebnis');
end;

procedure TMcpToolsIdeTests.BuildMayOpenProject;
var
  mOpen: TMcpIdeOpen;
  mAsked: string;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'Neu.dproj'), '<Project/>');
  FPlugin.Publish(cProjectState);
  FPlugin.Answer := cBuildAnswer;
  mOpen := Default(TMcpIdeOpen);
  mOpen.Candidates :=
    function: TArray<string>
    begin
      Result := nil;
    end;
  mOpen.MayOpen :=
    function(const AProjectFile: string; out AReason: string): Boolean
    begin
      mAsked := AProjectFile;
      AReason := '';
      Result := True;
    end;
  // Relativer Pfad: relativ zum Arbeitsordner.
  FIde.BuildInIde(FFolder, '.' + PathDelim + 'Neu.dproj', 'build', '', '', mOpen);
  Assert.AreEqual(TPath.Combine(FFolder, 'Neu.dproj'), mAsked);
  Assert.AreEqual(mAsked, Requested('project'));
  Assert.AreEqual('build', Requested('mode'));
end;

procedure TMcpToolsIdeTests.QuestionReachesHuman;
var
  mArguments: TJSONObject;
begin
  FPlugin.Publish(cProjectState);
  mArguments := TJSONObject.ParseJSONValue('{"question":"Welche?","options":["A","B"]}') as TJSONObject;
  try
    FPlugin.Answer := '{"status":"answered","answer":"B"}';
    Assert.AreEqual('Antwort des Benutzers: B', FIde.AskInIde('C:\P', mArguments));
    Assert.AreEqual('Welche?', Requested('question'));
    Assert.AreEqual('abc', Requested('session'));
    FPlugin.Answer := '{"status":"declined"}';
    // Kein aktives Projekt unter dem Arbeitsordner: die erste IDE.
    Assert.Contains(FIde.AskInIde('D:\Q', mArguments), 'abgelehnt');
    FPlugin.Answer := 'kein JSON';
    Assert.Contains(FIde.AskInIde('C:\P', mArguments), 'nicht lesbar');
  finally
    mArguments.Free;
  end;
end;

procedure TMcpToolsIdeTests.QuestionWithoutIdeOrText;
var
  mArguments: TJSONObject;
begin
  mArguments := TJSONObject.ParseJSONValue('{"question":"Welche?"}') as TJSONObject;
  try
    Assert.Contains(FIde.AskInIde('C:\P', mArguments), 'Keine IDE mit Atlas offen');
  finally
    mArguments.Free;
  end;
  Assert.AreEqual('Argument "question" fehlt.', ErrorOf(
    procedure
    begin
      FIde.AskInIde('C:\P', nil);
    end));
end;

procedure TMcpToolsIdeTests.DebugStaysAtStartedIde;
var
  mArguments: TJSONObject;
begin
  FPlugin.Publish(cProjectState);
  FPlugin.Answer := '{"ok":true,"result":{"state":"stopped"}}';
  mArguments := TJSONObject.ParseJSONValue('{"file":"Haupt.pas","line":12}') as TJSONObject;
  try
    Assert.AreEqual('{"state":"stopped"}', FIde.DebugInIde('C:\P', TMcpIdeDebug.cStart, 'App', mArguments,
      PlaceIn(), Default(TMcpIdeOpen)));
    Assert.AreEqual(cProject, Requested('project'));
    // Danach geht es an dieselbe IDE, auch ohne Projekt unter dem Arbeitsordner.
    FIde.DebugInIde('D:\Q', TMcpIdeDebug.cSetBreakpoint, '', mArguments, PlaceIn(), Default(TMcpIdeOpen));
    Assert.AreEqual(TMcpIdeDebug.cSetBreakpoint, Requested('command'));
    Assert.AreEqual('C:\P\Haupt.pas', Requested('file'));
  finally
    mArguments.Free;
  end;
end;

procedure TMcpToolsIdeTests.DebugWithoutSessionPicksAnew;
begin
  FPlugin.Publish(cProjectState);
  FPlugin.Answer := '{"ok":true,"result":{"state":"stopped"}}';
  FIde := TMcpIde.Create(FHost, TestOrigin);
  FIde.DebugInIde('C:\P', TMcpIdeDebug.cStart, 'App', nil, PlaceIn(), Default(TMcpIdeOpen));
  // Ohne Sitzung weiß der zweite Aufruf nichts vom ersten und findet unter D:\Q kein Projekt.
  Assert.IsTrue(ErrorOf(
    procedure
    begin
      FIde.DebugInIde('D:\Q', TMcpIdeDebug.cState, '', nil, PlaceIn(), Default(TMcpIdeOpen));
    end) <> '');
end;

procedure TMcpToolsIdeTests.DebugErrorsNameReason;

  function DebugError(const ATool, AProject: string): string;
  begin
    Result := ErrorOf(
      procedure
      begin
        FIde.DebugInIde('C:\P', ATool, AProject, nil, PlaceIn(), Default(TMcpIdeOpen));
      end);
  end;

begin
  // Falsche Argumente meldet das Werkzeug auch ohne IDE.
  Assert.Contains(DebugError(TMcpIdeDebug.cEvaluate, ''), '"expression"');
  Assert.AreEqual(TMcpIdeDebug.NoIdeReason, DebugError(TMcpIdeDebug.cStart, 'App'));
  FPlugin.Publish(cProjectState);
  Assert.Contains(DebugError(TMcpIdeDebug.cStart, 'Fremd'), 'Fremd');
  FPlugin.Answer := '{"ok":false,"reason":"Pause für KI"}';
  Assert.AreEqual('Pause für KI', DebugError(TMcpIdeDebug.cStart, 'App'));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpToolsIdeTests);

end.
