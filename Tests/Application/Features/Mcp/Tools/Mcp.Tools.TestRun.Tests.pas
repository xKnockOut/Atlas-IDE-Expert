unit Mcp.Tools.TestRun.Tests;

// run_tests und get_last_tests über den eingerichteten MCP-Server (ConfigureServer) an einem kleinen Projekt
// (Atlas.Tests.McpProject): Wahl des Testprojekts (einziges DUnitX-Projekt, Name, Pfad), fehlende Test-EXE,
// unbekannte Plattform, unlesbares Projekt und get_last_tests ohne abgelegte Läufe.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpProject;

type
  [TestFixture]
  TMcpTestRunToolTests = class
  private
    FProject: TTestMcpProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne DUnitX-Projekt im Ordner nennt run_tests den Grund.</summary>
    [Test]
    procedure WithoutTestProjectNamesReason;
    /// <summary>Das einzige DUnitX-Projekt wird gewählt; ohne gebaute EXE nennt der Fehler ihren Pfad.</summary>
    [Test]
    procedure PicksOnlyTestProjectAndNeedsExe;
    /// <summary>project als Pfad mit Ordner; unbekannte Plattform und unlesbares Projekt sind Fehler.</summary>
    [Test]
    procedure ProjectPathPlatformAndUnreadableProject;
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
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cTestProgram = 'program Pruefung;'#13#10'uses'#13#10'  DUnitX.TestFramework;'#13#10'begin'#13#10'end.'#13#10;

{ TMcpTestRunToolTests }

procedure TMcpTestRunToolTests.Setup;
begin
  FProject := TTestMcpProject.Create;
end;

procedure TMcpTestRunToolTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TMcpTestRunToolTests.WithoutTestProjectNamesReason;
begin
  FProject.Start;
  Assert.Contains(FProject.Error('run_tests', '{}'), 'DUnitX');
  Assert.IsNotEmpty(FProject.Text('get_last_tests', '{}'), 'ohne abgelegte Läufe ein Hinweis');
end;

procedure TMcpTestRunToolTests.PicksOnlyTestProjectAndNeedsExe;
var
  mText: string;
begin
  FProject.WriteFile('Tests/Pruefung.dproj', cTestDproj);
  FProject.WriteFile('Tests/Pruefung.dpr', cTestProgram);
  FProject.Start;
  mText := FProject.Error('run_tests', '{"timeoutSeconds":5,"tests":["A.B"]}');
  Assert.Contains(mText, 'Pruefung', 'das einzige DUnitX-Projekt');
  Assert.Contains(mText, 'Win32');
  Assert.Contains(FProject.Error('run_tests', '{"project":"Pruefung"}'), 'Pruefung', 'nach Name');
end;

procedure TMcpTestRunToolTests.ProjectPathPlatformAndUnreadableProject;
begin
  FProject.WriteFile('Kaputt.dproj', 'kein XML');
  FProject.Start;
  Assert.Contains(FProject.Error('run_tests', '{"project":"Lauf.dproj"}'), 'Lauf');
  Assert.Contains(FProject.Error('run_tests', '{"project":"./Lauf.dproj","platform":"Win99"}'), 'Win99');
  Assert.Contains(FProject.Error('run_tests', '{"project":"Kaputt.dproj"}'), 'Kaputt');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpTestRunToolTests);

end.
