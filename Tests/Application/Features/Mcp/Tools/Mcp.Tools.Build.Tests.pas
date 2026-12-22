unit Mcp.Tools.Build.Tests;

// get_last_build, build_project, get_profile, explain_compiler_message und find_rule_gaps über den eingerichteten
// MCP-Server (ConfigureServer) an einem kleinen Projekt (Atlas.Tests.McpProject), ohne laufende IDE: Hinweise ohne
// Build und ohne Profil, falscher Build-Modus, Erklärung einer Meldung mit Stelle im Projekt als Text und JSON,
// Regellücken der Meldungen eines Baus und aus dem Speicher.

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
    /// <summary>find_rule_gaps nennt die Meldung ohne passenden Befund, nicht die gedeckte; mit store die gesammelten
    /// Lücken als Issue-Entwurf; ohne Eingabe ein Fehler.</summary>
    [Test]
    procedure FindsRuleGapsOfBuildAndStore;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Common.Compiler.RuleGaps,
  Atlas.Common.Compiler.RuleGapReport;

const
  cGappy = 'unit Gappy;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10'Rest hinter dem Ende'#13#10;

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

procedure TMcpBuildToolTests.FindsRuleGapsOfBuildAndStore;
var
  mText: string;
  mStored: TRuleGap;
begin
  FProject.WriteFile('Gappy.pas', cGappy);
  // W1011 deckt text-after-final-end in Zeile 5, H2077 kennt keine Regel.
  mText := FProject.Text('find_rule_gaps', '{"messages":[{"code":"W1011","message":"Text after final ''END.''",' +
    '"file":"Gappy.pas","line":5},{"code":"H2077","message":"Value assigned to ''X'' never used",' +
    '"file":"Gappy.pas","line":3}]}');
  Assert.Contains(mText, 'H2077');
  Assert.DoesNotContain(mText, 'W1011');
  mStored := Default(TRuleGap);
  mStored.Code := 'E2010';
  mStored.Text := 'Incompatible types';
  mStored.FileName := FProject.PathOf('Gappy.pas');
  mStored.Line := 2;
  mStored.Date := TTimeZone.Local.ToUniversalTime(Now);
  FProject.WriteFile('luecken.json', TRuleGapReport.Json([mStored]));
  mText := FProject.Text('find_rule_gaps', '{"store":"luecken.json","format":"markdown"}');
  Assert.Contains(mText, 'E2010');
  Assert.IsNotEmpty(FProject.Error('find_rule_gaps', '{}'));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpBuildToolTests);

end.
