unit Mcp.Tools.Check.Tests;

// Prüfwerkzeuge über den eingerichteten MCP-Server (ConfigureServer) an einem kleinen Projekt
// (Atlas.Tests.McpProject): get_metrics, get_todos mit Filtern, check_code mit neuem Text, hook_check vor und nach
// dem Schreiben, check_changes, get_dfm_info, explain_finding und search_atlas_docs, je mit den Fehlern der
// Argumente.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpProject;

type
  [TestFixture]
  TMcpCheckToolTests = class
  private
    FProject: TTestMcpProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>get_metrics für eine Datei und das ganze Projekt, als Markdown und JSON; falsches Format.</summary>
    [Test]
    procedure MetricsForFileAndProject;
    /// <summary>get_todos findet das TODO in Lager, filtert nach Unit, Marke und Kategorie; JSON; falsches Format.
    /// </summary>
    [Test]
    procedure TodosFilterByUnitKeywordAndCategory;
    /// <summary>check_code prüft den übergebenen Text statt der Datei; ohne Text ein Fehler.</summary>
    [Test]
    procedure CheckCodeChecksGivenText;
    /// <summary>#1892: get_diagnostics meldet Merge-Konflikte auch in Formularen neben den Units des Projekts und in
    /// einer genannten Formulardatei; eine ohne Marken zählt nicht mit.</summary>
    [Test]
    procedure DiagnosticsFindConflictsInForms;
    /// <summary>hook_check nach dem Schreiben meldet den fehlenden case-Wert; vor dem Schreiben nichts; Pfade
    /// außerhalb des Projekts bleiben still; falscher Zeitpunkt ist ein Fehler.</summary>
    [Test]
    procedure HookCheckReportsAfterWriting;
    /// <summary>check_changes braucht files; get_dfm_info meldet eine fehlende Formulardatei.</summary>
    [Test]
    procedure ChangesAndDfmNeedTheirFiles;
    /// <summary>explain_finding erklärt den Befund in Zeile 1 mit Regel, Code und Prüfhinweis; ohne Befund in der
    /// Zeile ein Fehler.</summary>
    [Test]
    procedure ExplainFindingDescribesRuleAndCode;
    /// <summary>search_atlas_docs findet eine Regel mit Schweregrad im Projekt und Einstellungen.</summary>
    [Test]
    procedure SearchAtlasDocsFindsRulesAndSettings;
  end;

implementation

uses
  System.SysUtils;

{ TMcpCheckToolTests }

procedure TMcpCheckToolTests.Setup;
begin
  FProject := TTestMcpProject.Create;
  FProject.Start;
end;

procedure TMcpCheckToolTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TMcpCheckToolTests.MetricsForFileAndProject;
var
  mText: string;
begin
  mText := FProject.Text('get_metrics', '{"file":"Lager.pas"}');
  Assert.Contains(mText, '| TKiste.Fuellen | Lager.pas |');
  Assert.Contains(mText, '1 Dateien, 4 Methoden');
  mText := FProject.Text('get_metrics', '{"format":"json"}');
  Assert.StartsWith('{"format": 1', mText);
  Assert.Contains(mText, '"file": "Farben.pas"', 'ohne file das ganze Projekt');
  Assert.Contains(mText, '"file": "Lager.pas"');
  Assert.Contains(FProject.Error('get_metrics', '{"format":"xml"}'), 'json');
end;

procedure TMcpCheckToolTests.TodosFilterByUnitKeywordAndCategory;
var
  mText: string;
begin
  mText := FProject.Text('get_todos', '{}');
  Assert.Contains(mText, '| TODO |');
  Assert.Contains(mText, 'Obergrenze pruefen');
  mText := FProject.Text('get_todos', '{"format":"json","unit":"Lager","keyword":"TODO","includeDone":true}');
  Assert.Contains(mText, '"unit": "Lager"');
  Assert.Contains(mText, '"open": 1');
  Assert.Contains(FProject.Text('get_todos', '{"file":"Lager.pas","category":"x"}'), '0 offene');
  Assert.Contains(FProject.Text('get_todos', '{"unit":"Wahl"}'), '0 offene');
  Assert.Contains(FProject.Error('get_todos', '{"format":"xml"}'), 'json');
end;

procedure TMcpCheckToolTests.CheckCodeChecksGivenText;
var
  mText: string;
begin
  mText := FProject.Text('check_code', '{"file":"Wahl.pas","text":"unit Wahl;\ninterface\nimplementation\nend.\n"}');
  Assert.Contains(mText, 'Wahl.pas');
  Assert.Contains(mText, 'unused-unit');
  Assert.DoesNotContain(mText, 'case-missing-enum-value', 'geprüft wird der neue Text, nicht die Datei');
  Assert.Contains(FProject.Error('check_code', '{"file":"Wahl.pas"}'), '"text"');
end;

procedure TMcpCheckToolTests.HookCheckReportsAfterWriting;
var
  mText: string;
begin
  mText := FProject.Text('hook_check', '{"file":"Wahl.pas"}');
  Assert.Contains(mText, 'PostToolUse');
  Assert.Contains(mText, 'fbGruen', 'der fehlende case-Wert');
  Assert.AreEqual('', FProject.Text('hook_check', '{"file":"Wahl.pas","mode":"pre"}'), 'vor dem Schreiben');
  Assert.AreEqual('', FProject.Text('hook_check', '{"file":"../Anderswo.pas"}'), 'außerhalb des Projekts');
  Assert.Contains(FProject.Error('hook_check', '{"file":"Wahl.pas","mode":"block"}'), 'pre');
end;

procedure TMcpCheckToolTests.ChangesAndDfmNeedTheirFiles;
begin
  Assert.Contains(FProject.Error('check_changes', '{}'), '"files"');
  Assert.Contains(FProject.Error('get_dfm_info', '{"file":"Fehlt.dfm"}'), 'Fehlt.dfm');
end;

procedure TMcpCheckToolTests.ExplainFindingDescribesRuleAndCode;
var
  mText: string;
begin
  mText := FProject.Text('explain_finding', '{"file":"Wahl.pas","line":1}');
  Assert.Contains(mText, 'unused-unit');
  Assert.Contains(mText, '>    1 | unit Wahl;', 'Code mit markierter Zeile');
  Assert.Contains(mText, 'check_code', 'Hinweis zum Nachprüfen');
  Assert.Contains(FProject.Error('explain_finding', '{"file":"Wahl.pas","line":3}'), 'Zeile 3');
end;

procedure TMcpCheckToolTests.SearchAtlasDocsFindsRulesAndSettings;
var
  mText: string;
begin
  mText := FProject.Text('search_atlas_docs', '{"query":"case-missing-enum-value"}');
  Assert.Contains(mText, '1 Treffer');
  Assert.Contains(mText, 'Im Projekt: warning');
  Assert.Contains(FProject.Text('search_atlas_docs', '{"query":"settings"}'), 'mcp.globalSettings');
end;

procedure TMcpCheckToolTests.DiagnosticsFindConflictsInForms;
begin
  FProject.WriteFile('Lager.dfm', 'object Lager: TLager'#13#10'end'#13#10);
  FProject.WriteFile('Wahl.dfm', 'object Wahl: TWahl'#13#10'<<<<<<< HEAD'#13#10'  Left = 1'#13#10'======='#13#10 +
    '  Left = 2'#13#10'>>>>>>> x'#13#10'end'#13#10);
  Assert.Contains(FProject.Text('get_diagnostics', '{}'), 'Wahl.dfm:2:');
  Assert.DoesNotContain(FProject.Text('get_diagnostics', '{}'), 'Lager.dfm:');
  Assert.Contains(FProject.Text('get_diagnostics', '{"file":"Wahl.dfm"}'), 'merge-conflict-marker');
  Assert.DoesNotContain(FProject.Text('get_diagnostics', '{"file":"Lager.dfm"}'), '[syntax]');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpCheckToolTests);

end.
