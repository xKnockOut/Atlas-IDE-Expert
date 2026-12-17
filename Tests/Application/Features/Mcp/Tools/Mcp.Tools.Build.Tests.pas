unit Mcp.Tools.Build.Tests;

// get_last_build, build_project, get_profile und explain_compiler_message über den eingerichteten MCP-Server
// (ConfigureServer) an einem kleinen Projekt (Atlas.Tests.McpProject), ohne laufende IDE: Hinweise ohne Build und
// ohne Profil, falscher Build-Modus, Erklärung einer Meldung mit Stelle im Projekt als Text und JSON.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpProject;

type
  [TestFixture]
  TMcpBuildToolTests = class
  private
    FProject: TTestMcpProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Build und ohne Profilläufe nennen get_last_build und get_profile den Ordner bzw. Grund.</summary>
    [Test]
    procedure WithoutIdeRunsGiveHints;
    /// <summary>build_project mit unbekanntem Modus oder ohne IDE mit Atlas-Plugin ist ein Fehler.</summary>
    [Test]
    procedure BuildProjectNeedsModeAndIde;
    /// <summary>explain_compiler_message erklärt E2003 an einer Stelle im Projekt, als Text und als JSON; eine
    /// Stelle außerhalb des Projekts bleibt ohne Quelltext.</summary>
    [Test]
    procedure ExplainsMessageAtProjectLine;
  end;

implementation

uses
  System.SysUtils;

{ TMcpBuildToolTests }

procedure TMcpBuildToolTests.Setup;
begin
  FProject := TTestMcpProject.Create;
  FProject.Start;
end;

procedure TMcpBuildToolTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TMcpBuildToolTests.WithoutIdeRunsGiveHints;
begin
  Assert.Contains(FProject.Text('get_last_build', '{"project":"Lauf"}'), FProject.Folder);
  Assert.IsNotEmpty(FProject.Text('get_profile', '{"top":3}'));
end;

procedure TMcpBuildToolTests.BuildProjectNeedsModeAndIde;
begin
  Assert.Contains(FProject.Error('build_project', '{"mode":"zaubern"}'), 'make');
  Assert.IsNotEmpty(FProject.Error('build_project', '{"project":"Lauf.dproj"}'), 'keine IDE mit Atlas-Plugin');
end;

procedure TMcpBuildToolTests.ExplainsMessageAtProjectLine;
var
  mText: string;
begin
  mText := FProject.Text('explain_compiler_message', '{"code":"E2003","message":"Undeclared identifier: ''Foo''",' +
    '"file":"Wahl.pas","line":14,"column":3,"delphiVersion":"12"}');
  Assert.Contains(mText, 'E2003');
  mText := FProject.Text('explain_compiler_message', '{"messages":[{"code":"E2003","message":"Undeclared ' +
    'identifier: ''Foo''","file":"Wahl.pas","line":14}],"format":"json"}');
  Assert.StartsWith('{', mText.Trim);
  Assert.Contains(mText, 'E2003');
  Assert.Contains(FProject.Text('explain_compiler_message', '{"code":"E2003","file":"../Anderswo.pas","line":1}'),
    'E2003');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpBuildToolTests);

end.
