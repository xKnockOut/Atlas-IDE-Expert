unit Mcp.Tools.Editing.Tests;

// Schreibende Werkzeuge über den eingerichteten MCP-Server (ConfigureServer) an einem kleinen Projekt
// (Atlas.Tests.McpProject): rename_symbol, apply_code_action, fix_findings, format_code, extract_method und refactor
// mit dryRun (Vorgabe, Datei bleibt) und ohne (Datei geändert) sowie die Fehler der Argumente.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpProject;

type
  [TestFixture]
  TMcpEditingToolTests = class
  private
    FProject: TTestMcpProject;
    function FileText(const AName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>rename_symbol: Vorschau ändert nichts, ohne dryRun ist die Klasse umbenannt; ohne Spalte ein Fehler.
    /// </summary>
    [Test]
    procedure RenameSymbolPreviewsThenWrites;
    /// <summary>apply_code_action nennt die Korrekturen und ergänzt mit title den fehlenden case-Wert; ohne Zeile
    /// ein Fehler.</summary>
    [Test]
    procedure CodeActionAddsMissingCaseValue;
    /// <summary>fix_findings für eine Regel in einer Datei und im ganzen Projekt: Die Korrektur des case ist
    /// unsicher und wird übersprungen.</summary>
    [Test]
    procedure FixFindingsForFileAndProject;
    /// <summary>format_code für übergebenen Text, für Zeilen der Datei und mit falschem Zeilenbereich.</summary>
    [Test]
    procedure FormatCodeForTextAndLines;
    /// <summary>format_code mit startLine und endLine schreibt nur diese Zeilen um, ohne endLine nur die eine.
    /// </summary>
    [Test]
    procedure FormatCodeChangesOnlyTheGivenLines;
    /// <summary>extract_method zieht Zeilen in eine neue Methode; ohne startLine ein Fehler.</summary>
    [Test]
    procedure ExtractMethodNamesNewRoutine;
    /// <summary>refactor nennt die Umbauten an einer Stelle; falsche und fehlende Stellen sind Fehler.</summary>
    [Test]
    procedure RefactorListsKindsAndChecksPosition;
    /// <summary>refactor mit kind führt diesen Umbau aus; title muss dazu passen.</summary>
    [Test]
    procedure RefactorRunsTheNamedKindAndTitle;
    /// <summary>rename_symbol ändert nichts, wenn eine betroffene Datei Merge-Konflikte enthält.</summary>
    [Test]
    procedure RenameSymbolRefusesConflict;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

{ TMcpEditingToolTests }

procedure TMcpEditingToolTests.Setup;
begin
  FProject := TTestMcpProject.Create;
  FProject.Start;
end;

procedure TMcpEditingToolTests.TearDown;
begin
  FreeAndNil(FProject);
end;

function TMcpEditingToolTests.FileText(const AName: string): string;
begin
  Result := TFile.ReadAllText(FProject.PathOf(AName), TEncoding.UTF8);
end;

procedure TMcpEditingToolTests.RenameSymbolPreviewsThenWrites;
begin
  Assert.Contains(FProject.Text('rename_symbol', '{"file":"Lager.pas","line":4,"column":4,"newName":"TKasten"}'),
    'TKasten');
  Assert.DoesNotContain(FileText('Lager.pas'), 'TKasten', 'dryRun ist Vorgabe');
  FProject.Text('rename_symbol', '{"file":"Lager.pas","line":4,"column":4,"newName":"TKasten","dryRun":false}');
  Assert.Contains(FileText('Lager.pas'), 'TKasten = class');
  Assert.Contains(FProject.Error('rename_symbol', '{"file":"Lager.pas","line":4,"newName":"TKasten"}'), 'column');
end;

procedure TMcpEditingToolTests.CodeActionAddsMissingCaseValue;
begin
  Assert.Contains(FProject.Text('apply_code_action', '{"file":"Wahl.pas","line":15}'), 'case-missing-enum-value',
    'ohne title die Liste der Korrekturen');
  Assert.Contains(FProject.Text('apply_code_action', '{"file":"Wahl.pas","line":15,"title":"Fehlende Werte ' +
    'ergänzen (1)"}'), 'fbGruen', 'Vorschau');
  Assert.DoesNotContain(FileText('Wahl.pas'), 'fbGruen', 'dryRun ist Vorgabe');
  FProject.Text('apply_code_action', '{"file":"Wahl.pas","line":15,"title":"Fehlende Werte ergänzen (1)",' +
    '"dryRun":false}');
  Assert.Contains(FileText('Wahl.pas'), 'fbGruen');
  Assert.Contains(FProject.Error('apply_code_action', '{"file":"Wahl.pas"}'), 'line');
end;

procedure TMcpEditingToolTests.FixFindingsForFileAndProject;
begin
  Assert.Contains(FProject.Text('fix_findings', '{"rules":["case-missing-enum-value"],"file":"Wahl.pas"}'),
    '1 unsicher');
  Assert.Contains(FProject.Text('fix_findings', '{"rules":["case-missing-enum-value"],"minConfidence":"high"}'),
    '0 Korrekturen', 'ohne file das ganze Projekt');
  Assert.DoesNotContain(FileText('Wahl.pas'), 'fbGruen', 'dryRun ist Vorgabe');
end;

procedure TMcpEditingToolTests.FormatCodeForTextAndLines;
begin
  Assert.Contains(FProject.Text('format_code', '{"file":"Lager.pas","text":"unit X;\ninterface\nimplementation\n' +
    'procedure P;\nbegin\nif True then   Exit;\nend;\nend.\n"}'), 'Exit;');
  Assert.Contains(FProject.Error('format_code', '{"file":"Lager.pas","startLine":5,"endLine":3}'), 'endLine');
end;

procedure TMcpEditingToolTests.FormatCodeChangesOnlyTheGivenLines;
const
  // Zeile 6 bis 9 sind zu weit eingerückt.
  cBefore = 'unit Schief;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10 +
    '     P;'#13#10'     P;'#13#10'     P;'#13#10'     P;'#13#10'end;'#13#10'end.'#13#10;
  cTwoLines = 'unit Schief;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10 +
    '     P;'#13#10'  P;'#13#10'  P;'#13#10'     P;'#13#10'end;'#13#10'end.'#13#10;
  cThreeLines = 'unit Schief;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10 +
    '  P;'#13#10'  P;'#13#10'  P;'#13#10'     P;'#13#10'end;'#13#10'end.'#13#10;
begin
  FProject.WriteFile('Schief.pas', cBefore);
  FProject.Text('format_code', '{"file":"Schief.pas","startLine":7,"endLine":8}');
  Assert.AreEqual(cBefore, FileText('Schief.pas'), 'dryRun ist Vorgabe');
  FProject.Text('format_code', '{"file":"Schief.pas","startLine":7,"endLine":8,"dryRun":false}');
  Assert.AreEqual(cTwoLines, FileText('Schief.pas'), 'Zeile 7 und 8');
  FProject.Text('format_code', '{"file":"Schief.pas","startLine":6,"dryRun":false}');
  Assert.AreEqual(cThreeLines, FileText('Schief.pas'), 'ohne endLine nur Zeile 6');
end;

procedure TMcpEditingToolTests.ExtractMethodNamesNewRoutine;
begin
  Assert.Contains(FProject.Text('extract_method', '{"file":"Lager.pas","startLine":23,"endLine":25,' +
    '"name":"Dreimal","replaceDuplicates":false}'), 'Dreimal');
  Assert.Contains(FProject.Error('extract_method', '{"file":"Lager.pas"}'), 'startLine');
end;

procedure TMcpEditingToolTests.RefactorListsKindsAndChecksPosition;
begin
  Assert.Contains(FProject.Text('refactor', '{"file":"Lager.pas","line":4,"column":4}'), '- extractInterface');
  Assert.Contains(FProject.Text('refactor', '{"file":"Lager.pas","line":4,"column":4,"format":"json"}'),
    '"kind":"extractInterface"');
  Assert.Contains(FProject.Error('refactor', '{"file":"Lager.pas","line":4}'), 'column');
  Assert.Contains(FProject.Error('refactor', '{"file":"Lager.pas","line":4,"column":4,"endLine":3}'),
    'das Ende nicht davor');
  Assert.Contains(FProject.Error('refactor', '{"file":"Lager.pas","line":0,"column":1}'), 'ab 1');
end;

procedure TMcpEditingToolTests.RefactorRunsTheNamedKindAndTitle;
begin
  FProject.Text('refactor', '{"file":"Wahl.pas","line":15,"column":8,"kind":"case.complete","dryRun":false}');
  Assert.Contains(FileText('Wahl.pas'), 'fbGruen:');
  Assert.Contains(FProject.Error('refactor', '{"file":"Wahl.pas","line":15,"column":8,"kind":"refactor.rewrite",' +
    '"title":"Gibt es nicht","dryRun":false}'), 'In if-Kette umwandeln', 'die Umbauten der Stelle');
  FProject.Text('refactor', '{"file":"Wahl.pas","line":15,"column":8,"kind":"refactor.rewrite",' +
    '"title":"In if-Kette umwandeln","dryRun":false}');
  Assert.DoesNotContain(FileText('Wahl.pas'), 'case AFarbe');
  Assert.Contains(FileText('Wahl.pas'), 'if AFarbe = fbRot then');
end;

procedure TMcpEditingToolTests.RenameSymbolRefusesConflict;
var
  mText: string;
begin
  mText := FileText('Lager.pas') + #10'<<<<<<< HEAD'#10'======='#10'>>>>>>> x'#10;
  TFile.WriteAllText(FProject.PathOf('Lager.pas'), mText, TEncoding.UTF8);
  Assert.Contains(FProject.Error('rename_symbol',
    '{"file":"Lager.pas","line":4,"column":4,"newName":"TKasten","dryRun":false}'), 'Merge-Konflikte in Lager.pas');
  Assert.AreEqual(mText, FileText('Lager.pas'));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpEditingToolTests);

end.
