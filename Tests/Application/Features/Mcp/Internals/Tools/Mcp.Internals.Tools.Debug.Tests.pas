unit Mcp.Internals.Tools.Debug.Tests;

// Debug-Werkzeuge über den eingerichteten MCP-Server an einem kleinen Projekt
// (Atlas.Tests.McpProject) ohne laufende IDE: debug_start sucht den Test in den DUnitX-Projekten, unbekannte Tests
// sind ein Fehler; alle Debug-Werkzeuge brauchen eine IDE mit Atlas-Plugin. Mit einer nachgestellten IDE
// (Atlas.Tests.McpToolBench): welcher Befehl bei ihr ankommt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpProject,
  Atlas.Tests.McpToolBench,
  Mcp.Internals.Paths;

type
  [TestFixture]
  TMcpDebugToolTests = class
  private
    FProject: TTestMcpProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>debug_start mit unbekanntem Test ohne project nennt den Test.</summary>
    [Test]
    procedure StartWithUnknownTestNamesIt;
    /// <summary>debug_start mit gefundenem Test und die übrigen Werkzeuge scheitern ohne IDE mit Grund.</summary>
    [Test]
    procedure ToolsWithoutIdeAreErrors;
  end;

  /// <summary>Debug-Werkzeuge an einer nachgestellten IDE.</summary>
  [TestFixture]
  TMcpDebugCommandTests = class
  private
    FBench: TMcpToolBench;
    FGuard: TMcpPathGuard;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Jedes Werkzeug schickt der IDE seinen eigenen Befehl.</summary>
    [Test]
    [TestCase('Start', 'debug_start')]
    [TestCase('Stopp', 'debug_stop')]
    [TestCase('Haltepunkt', 'set_breakpoint')]
    [TestCase('Haltepunkt weg', 'remove_breakpoint')]
    [TestCase('Weiter', 'debug_continue')]
    [TestCase('Schritt', 'debug_step')]
    [TestCase('Stand', 'debug_state')]
    [TestCase('Auswerten', 'debug_evaluate')]
    procedure ToolSendsItsCommand(const ATool: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Text.Json,
  Mcp.Internals.Tools.Context,
  Mcp.Internals.Tools.Debug;

const
  cTestDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Pruefung.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="KisteTests.pas"/>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cTestProgram = 'program Pruefung;'#13#10'uses'#13#10'  DUnitX.TestFramework,'#13#10 +
    '  KisteTests in ''KisteTests.pas'';'#13#10'begin'#13#10'end.'#13#10;
  cTestUnit = 'unit KisteTests;'#13#10'interface'#13#10'uses'#13#10'  DUnitX.TestFramework;'#13#10'type'#13#10 +
    '  [TestFixture]'#13#10'  TKisteTests = class'#13#10'  public'#13#10'    [Test]'#13#10 +
    '    procedure FuelltAuf;'#13#10'  end;'#13#10'implementation'#13#10'procedure TKisteTests.FuelltAuf;'#13#10 +
    'begin'#13#10'end;'#13#10'end.'#13#10;

{ TMcpDebugToolTests }

procedure TMcpDebugToolTests.Setup;
begin
  FProject := TTestMcpProject.Create;
  FProject.WriteFile('Tests/Pruefung.dproj', cTestDproj);
  FProject.WriteFile('Tests/Pruefung.dpr', cTestProgram);
  FProject.WriteFile('Tests/KisteTests.pas', cTestUnit);
  FProject.Start;
end;

procedure TMcpDebugToolTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TMcpDebugToolTests.StartWithUnknownTestNamesIt;
begin
  Assert.Contains(FProject.Error('debug_start', '{"test":"TFehlt.Nirgends"}'), 'TFehlt.Nirgends');
end;

procedure TMcpDebugToolTests.ToolsWithoutIdeAreErrors;
const
  cTools: array[0..6] of string = ('debug_stop', 'set_breakpoint', 'remove_breakpoint', 'debug_continue',
    'debug_step', 'debug_state', 'debug_evaluate');
var
  mTool: string;
begin
  Assert.IsNotEmpty(FProject.Error('debug_start', '{"test":"TKisteTests.FuelltAuf"}'));
  Assert.IsNotEmpty(FProject.Error('debug_start', '{}'));
  for mTool in cTools do
  begin
    Assert.IsNotEmpty(FProject.Error(mTool, '{"file":"Lager.pas","line":22,"expression":"FInhalt"}'), mTool);
  end;
end;

{ TMcpDebugCommandTests }

procedure TMcpDebugCommandTests.Setup;
var
  mContext: TMcpToolContext;
begin
  FBench := TMcpToolBench.Create(TServerSettings.Default);
  FGuard := TMcpPathGuard.Create(TPath.GetTempPath);
  mContext := FBench.NewContext;
  mContext.Root := FGuard.Root;
  mContext.Guard := FGuard;
  RegisterDebugTools(mContext);
end;

procedure TMcpDebugCommandTests.TearDown;
begin
  FreeAndNil(FBench);
  FreeAndNil(FGuard);
end;

procedure TMcpDebugCommandTests.ToolSendsItsCommand(const ATool: string);
var
  mProject: string;
  mRequest: TJSONObject;
begin
  mProject := TJsonText.Quote(FGuard.Resolve('App.dproj'));
  FBench.Plugin.Publish('"projects":[' + mProject + '],"activeProject":' + mProject);
  FBench.Plugin.Answer := '{"ok":true,"result":{"state":"stopped"}}';
  FBench.Text(ATool, '{"file":"Lager.pas","line":22,"id":1,"expression":"FInhalt"}');
  mRequest := TJsonRead.ParseObject(FBench.Plugin.LastRequest);
  try
    Assert.AreEqual(ATool, TJsonRead.Text(mRequest, 'command'));
  finally
    mRequest.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpDebugToolTests);
  TDUnitX.RegisterTestFixture(TMcpDebugCommandTests);

end.
