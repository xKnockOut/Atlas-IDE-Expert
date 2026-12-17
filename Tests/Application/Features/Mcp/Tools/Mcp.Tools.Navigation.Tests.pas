unit Mcp.Tools.Navigation.Tests;

// Navigationswerkzeuge über den eingerichteten MCP-Server (ConfigureServer) an einem kleinen Projekt
// (Atlas.Tests.McpProject): Symbol, Deklaration, Gliederung, Hierarchien, Verweise, Auswirkungen, qualifizierter
// Name, Umsetzungen, Werte, Suche nach Bedeutung und Herkunft einer Ausgabe, je mit den Fehlern der Argumente.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpProject;

type
  [TestFixture]
  TMcpNavigationToolTests = class
  private
    FProject: TTestMcpProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>find_symbol nach Name und Signatur; beides oder keins und eine falsche Reihenfolge sind Fehler.
    /// </summary>
    [Test]
    procedure FindSymbolByNameOrSignature;
    /// <summary>get_declaration mit Rumpf, get_unit_outline, get_rationale und get_component_info.</summary>
    [Test]
    procedure DeclarationOutlineAndComponentInfo;
    /// <summary>get_type_hierarchy, find_references und get_call_hierarchy zu Symbolen des Projekts.</summary>
    [Test]
    procedure HierarchiesAndReferences;
    /// <summary>get_impact als Text und JSON mit Tiefe.</summary>
    [Test]
    procedure ImpactNamesDependentRoutine;
    /// <summary>qualified_name an der Stelle einer Klasse; ohne Zeile und Spalte ein Fehler.</summary>
    [Test]
    procedure QualifiedNameAtPosition;
    /// <summary>find_implementations nach Name und nach Stelle, als JSON; falsches Format und fehlende Angaben.
    /// </summary>
    [Test]
    procedure ImplementationsByNameAndPosition;
    /// <summary>find_value, search_meaning (Text, JSON, Grenze) und find_output_source.</summary>
    [Test]
    procedure ValueMeaningAndOutputSource;
  end;

implementation

uses
  System.SysUtils;

{ TMcpNavigationToolTests }

procedure TMcpNavigationToolTests.Setup;
begin
  FProject := TTestMcpProject.Create;
  FProject.Start;
end;

procedure TMcpNavigationToolTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TMcpNavigationToolTests.FindSymbolByNameOrSignature;
begin
  Assert.Contains(FProject.Text('find_symbol', '{"name":"TWahl"}'), 'Wahl.pas:6');
  Assert.Contains(FProject.Text('find_symbol', '{"signature":"fn(TFarbe): string","order":"fixed"}'), 'Name');
  Assert.Contains(FProject.Error('find_symbol', '{"name":"Name","signature":"()"}'), 'signature');
  Assert.Contains(FProject.Error('find_symbol', '{}'), 'name');
  Assert.Contains(FProject.Error('find_symbol', '{"signature":"()","order":"x"}'), 'fixed');
end;

procedure TMcpNavigationToolTests.DeclarationOutlineAndComponentInfo;
var
  mText: string;
begin
  mText := FProject.Text('get_declaration', '{"name":"TFarbTafel.Anzahl"}');
  Assert.Contains(mText, 'Farben.pas:7');
  Assert.Contains(mText, 'Result := 2;', 'mit Rumpf');
  mText := FProject.Text('get_unit_outline', '{"unit":"Lager"}');
  Assert.Contains(mText, 'TKiste');
  Assert.Contains(mText, 'TRegal');
  Assert.Contains(FProject.Text('get_rationale', '{"unit":"Wahl"}'), 'Wahl');
  Assert.Contains(FProject.Text('get_component_info', '{"name":"TKiste"}'), 'Lager.pas:4');
end;

procedure TMcpNavigationToolTests.HierarchiesAndReferences;
var
  mText: string;
begin
  Assert.Contains(FProject.Text('get_type_hierarchy', '{"name":"TKiste"}'), 'Lager.pas:4');
  mText := FProject.Text('find_references', '{"name":"TFarbe"}');
  Assert.Contains(mText, '2 Verwendungen');
  Assert.Contains(mText, 'Wahl.pas:10');
  Assert.Contains(FProject.Text('get_call_hierarchy', '{"name":"TFarbTafel.Anzahl","direction":"in"}'),
    'Farben.pas:7');
end;

procedure TMcpNavigationToolTests.ImpactNamesDependentRoutine;
var
  mText: string;
begin
  mText := FProject.Text('get_impact', '{"name":"TFarbe"}');
  Assert.Contains(mText, 'Name');
  Assert.Contains(mText, 'Wahl.pas:10');
  mText := FProject.Text('get_impact', '{"name":"TFarbe","format":"json","depth":1}');
  Assert.StartsWith('{"symbol":{"name":"TFarbe"', mText);
end;

procedure TMcpNavigationToolTests.QualifiedNameAtPosition;
begin
  Assert.Contains(FProject.Text('qualified_name', '{"file":"Wahl.pas","line":6,"column":4}'), 'Wahl.TWahl');
  Assert.Contains(FProject.Error('qualified_name', '{"file":"Wahl.pas"}'), 'column');
  Assert.Contains(FProject.Error('qualified_name', '{"name":"Name"}'), 'file');
end;

procedure TMcpNavigationToolTests.ImplementationsByNameAndPosition;
var
  mText: string;
begin
  Assert.Contains(FProject.Text('find_implementations', '{"name":"TFarbTafel.Anzahl"}'), 'Farben.pas:10');
  mText := FProject.Text('find_implementations', '{"file":"Farben.pas","line":7,"column":14,"format":"json",' +
    '"includeBody":true}');
  Assert.Contains(mText, 'Anzahl');
  Assert.Contains(FProject.Error('find_implementations', '{"name":"TFarbTafel.Anzahl","format":"xml"}'), 'json');
  Assert.Contains(FProject.Error('find_implementations', '{"file":"Farben.pas"}'), 'column');
end;

procedure TMcpNavigationToolTests.ValueMeaningAndOutputSource;
var
  mText: string;
begin
  Assert.Contains(FProject.Text('find_value', '{"value":"2"}'), 'Farben.pas');
  mText := FProject.Text('search_meaning', '{"query":"Farbe"}');
  Assert.Contains(mText, 'TFarbe');
  Assert.Contains(mText, '3 Treffer');
  Assert.Contains(FProject.Text('search_meaning', '{"query":"Farbe","format":"json","limit":1}'), 'TFarbe');
  Assert.Contains(FProject.Error('search_meaning', '{"query":"Farbe","format":"xml"}'), 'json');
  Assert.Contains(FProject.Text('find_output_source', '{"text":"rot"}'), 'rot');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpNavigationToolTests);

end.
