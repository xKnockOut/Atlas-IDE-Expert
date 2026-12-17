unit Mcp.Tools.Debug.Tests;

// Debug-Werkzeuge über den eingerichteten MCP-Server (ConfigureServer) an einem kleinen Projekt
// (Atlas.Tests.McpProject) ohne laufende IDE: debug_start sucht den Test in den DUnitX-Projekten, unbekannte Tests
// sind ein Fehler; alle Debug-Werkzeuge brauchen eine IDE mit Atlas-Plugin.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpProject;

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

implementation

uses
  System.SysUtils;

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

initialization
  TDUnitX.RegisterTestFixture(TMcpDebugToolTests);

end.
