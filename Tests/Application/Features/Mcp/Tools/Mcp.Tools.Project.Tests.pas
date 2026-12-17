unit Mcp.Tools.Project.Tests;

// Projektwerkzeuge über den eingerichteten MCP-Server (ConfigureServer) an einem kleinen Projekt
// (Atlas.Tests.McpProject): get_server_status als Text und JSON, query_code mit Tabelle und Syntaxfehler,
// find_unused_code als Text und JSON und get_unit_dependencies mit Richtung, JSON und unbekannter Unit.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpProject;

type
  [TestFixture]
  TMcpProjectToolTests = class
  private
    FProject: TTestMcpProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>get_server_status nennt Units und Symbole des eigenen Prozesses, als Text und als JSON.</summary>
    [Test]
    procedure ServerStatusCountsOwnIndex;
    /// <summary>query_code listet die Klassen mit Unit und Zeile; ein Syntaxfehler zeigt die Stelle.</summary>
    [Test]
    procedure QueryCodeListsClasses;
    /// <summary>find_unused_code nennt das ungenutzte private Feld, als Text und als JSON.</summary>
    [Test]
    procedure UnusedCodeNamesPrivateField;
    /// <summary>get_unit_dependencies: uses und Nutzer von Wahl, nur Nutzer von Farben als JSON, unbekannte Unit
    /// und falsche Richtung.</summary>
    [Test]
    procedure UnitDependenciesInBothDirections;
  end;

implementation

uses
  System.SysUtils;

{ TMcpProjectToolTests }

procedure TMcpProjectToolTests.Setup;
begin
  FProject := TTestMcpProject.Create;
  FProject.Start;
end;

procedure TMcpProjectToolTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TMcpProjectToolTests.ServerStatusCountsOwnIndex;
var
  mText: string;
begin
  mText := FProject.Text('get_server_status', '{}');
  Assert.Contains(mText, 'Index: 4 Units');
  Assert.Contains(mText, 'dieser MCP-Prozess');
  mText := FProject.Text('get_server_status', '{"format":"json"}');
  Assert.Contains(mText, '"units": 4');
  Assert.Contains(mText, '"budgetBytes"');
end;

procedure TMcpProjectToolTests.QueryCodeListsClasses;
var
  mText: string;
begin
  mText := FProject.Text('query_code', '{"query":"classes"}');
  Assert.Contains(mText, '4 Treffer');
  Assert.Contains(mText, '| TKiste | Lager | 4 | Lager.pas:4 |');
  Assert.Contains(mText, '| TWahl | Wahl | 6 | Wahl.pas:6 |');
  Assert.Contains(FProject.Error('query_code', '{"query":"x y z"}'), 'Spalte 1');
end;

procedure TMcpProjectToolTests.UnusedCodeNamesPrivateField;
var
  mText: string;
begin
  mText := FProject.Text('find_unused_code', '{}');
  Assert.Contains(mText, '## Wahl.pas');
  Assert.Contains(mText, 'FTafel');
  Assert.Contains(mText, 'unused-private-member');
  mText := FProject.Text('find_unused_code', '{"format":"json"}');
  Assert.StartsWith('{"findings":[', mText);
  Assert.Contains(mText, '"rule":"unused-private-member"');
end;

procedure TMcpProjectToolTests.UnitDependenciesInBothDirections;
var
  mText: string;
begin
  mText := FProject.Text('get_unit_dependencies', '{"unit":"Wahl"}');
  Assert.StartsWith('# Wahl', mText);
  Assert.Contains(mText, '- Farben (interface)');
  Assert.Contains(mText, '- Lauf (implementation)');
  mText := FProject.Text('get_unit_dependencies', '{"unit":"Farben","direction":"usedBy","format":"json"}');
  Assert.Contains(mText, 'Wahl');
  Assert.Contains(FProject.Text('get_unit_dependencies', '{"unit":"Fehlt"}'), 'Fehlt');
  Assert.Contains(FProject.Error('get_unit_dependencies', '{"unit":"Farben","direction":"in"}'), 'usedBy');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpProjectToolTests);

end.
