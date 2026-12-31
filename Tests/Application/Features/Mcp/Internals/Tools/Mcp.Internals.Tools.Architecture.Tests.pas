unit Mcp.Internals.Tools.Architecture.Tests;

// Werkzeuge get_architecture, find_path, split_unit und split_units über den eingerichteten MCP-Server
// an einem kleinen Projekt (Atlas.Tests.McpProject): Abschnitte, Steckbrief, Vergleich mit einem
// gespeicherten Stand, Wege zwischen Units, Vorschlag zum Teilen als Markdown und JSON, Stapel mit Plan, Grenze
// und Schreiben sowie die Fehler der Argumente.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpProject;

type
  [TestFixture]
  TMcpArchitectureToolTests = class
  private
    FProject: TTestMcpProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Übersicht: Zahl der Units, zentrale Units und Teilsysteme; Abschnitt cycles ohne Zyklen.</summary>
    [Test]
    procedure OverviewCountsUnitsAndSubsystems;
    /// <summary>Abschnitt subsystems mit eigener Feinheit nennt die Mitglieder je Teilsystem.</summary>
    [Test]
    procedure SubsystemsWithResolutionListMembers;
    /// <summary>unit liefert den Steckbrief mit Datei, Abhängigkeiten und Nutzern.</summary>
    [Test]
    procedure UnitProfileNamesUsesAndUsers;
    /// <summary>compareWith gegen einen Stand mit nur Farben: die übrigen Units sind neu.</summary>
    [Test]
    procedure CompareWithSavedStateNamesNewUnits;
    /// <summary>Falscher Abschnitt, Feinheit außerhalb 0,2–5 oder keine Zahl, fehlender Stand: Werkzeugfehler.
    /// </summary>
    [Test]
    procedure InvalidArchitectureArgumentsAreToolErrors;
    /// <summary>find_path: Weg Wahl → Farben über uses mit Datei:Zeile, kein Weg Farben → Lager, fehlende und
    /// falsche Argumente als Fehler.</summary>
    [Test]
    procedure FindPathFollowsUsesAndRejectsBadArguments;
    /// <summary>split_unit teilt Lager mit kleiner Grenze in zwei Gruppen, als Markdown mit Rollen und als JSON.
    /// </summary>
    [Test]
    procedure SplitUnitProposesTwoGroups;
    /// <summary>split_unit ohne Rollen, per Pfad; unbekannte Unit, fehlende Datei und falsches Format.</summary>
    [Test]
    procedure SplitUnitWithoutRolesAndErrors;
    /// <summary>split_units ohne apply plant nur; limit begrenzt und zählt den Rest; folder schränkt ein.</summary>
    [Test]
    procedure SplitUnitsPlansWithinLimitAndFolder;
    /// <summary>split_units mit apply teilt Lager in zwei Dateien (Grenze 40 aus metric-unit-length).</summary>
    [Test]
    procedure SplitUnitsApplyWritesNewUnit;
    /// <summary>folder „Unter“ erfasst keine Units aus „UnterAlt“ (#4527).</summary>
    [Test]
    procedure SplitUnitsFolderIgnoresSimilarNames;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

/// <summary>Unit AName mit zehn Funktionen, also mehr als 15 Codezeilen.</summary>
function LongUnit(const AName: string): string;
var
  mIndex: Integer;
begin
  Result := 'unit ' + AName + ';'#10'interface'#10'implementation'#10;
  for mIndex := 1 to 10 do
  begin
    Result := Result + Format('procedure Tu%d;'#10'begin'#10'end;'#10, [mIndex]);
  end;
  Result := Result + 'end.'#10;
end;

{ TMcpArchitectureToolTests }

procedure TMcpArchitectureToolTests.Setup;
begin
  FProject := TTestMcpProject.Create;
end;

procedure TMcpArchitectureToolTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TMcpArchitectureToolTests.OverviewCountsUnitsAndSubsystems;
var
  mText: string;
begin
  FProject.Start;
  mText := FProject.Text('get_architecture', '{}');
  Assert.Contains(mText, 'Units: 4 ');
  Assert.Contains(mText, 'Zyklen: 0');
  Assert.Contains(mText, 'Farben: 2 gesamt abhängig', 'Farben ist die zentrale Unit');
  Assert.Contains(mText, 'Teilsysteme:');
  Assert.Contains(FProject.Text('get_architecture', '{"section":"cycles"}'), 'Keine Zyklen.');
end;

procedure TMcpArchitectureToolTests.SubsystemsWithResolutionListMembers;
var
  mText: string;
begin
  FProject.Start;
  mText := FProject.Text('get_architecture', '{"section":"subsystems","resolution":1.5}');
  Assert.Contains(mText, 'γ = 1');
  Assert.Contains(mText, 'Farben, Wahl');
  Assert.Contains(mText, 'Lager, Lauf');
end;

procedure TMcpArchitectureToolTests.UnitProfileNamesUsesAndUsers;
var
  mText: string;
begin
  FProject.Start;
  mText := FProject.Text('get_architecture', '{"unit":"Wahl"}');
  Assert.StartsWith('Wahl (Wahl.pas)', mText);
  Assert.Contains(mText, 'verwendet: Farben');
  Assert.Contains(mText, 'verwendet von: Lauf');
end;

procedure TMcpArchitectureToolTests.CompareWithSavedStateNamesNewUnits;
var
  mText: string;
begin
  FProject.WriteFile('stand.json', '{"format": 2, "kind": "atlas.architecture", "units": [{"name": "Farben", ' +
    '"subsystem": "Farben"}], "edges": [], "subsystems": [{"name": "Farben", "units": ["Farben"]}]}');
  FProject.Start;
  mText := FProject.Text('get_architecture', '{"compareWith":"stand.json"}');
  Assert.Contains(mText, 'Wahl');
  Assert.Contains(mText, 'Lager');
end;

procedure TMcpArchitectureToolTests.InvalidArchitectureArgumentsAreToolErrors;
begin
  FProject.Start;
  Assert.Contains(FProject.Error('get_architecture', '{"section":"x"}'), 'crossLinks');
  Assert.Contains(FProject.Error('get_architecture', '{"resolution":9}'), 'resolution');
  Assert.Contains(FProject.Error('get_architecture', '{"resolution":"a"}'), 'resolution');
  Assert.Contains(FProject.Error('get_architecture', '{"compareWith":"fehlt.json"}'), 'fehlt.json');
end;

procedure TMcpArchitectureToolTests.FindPathFollowsUsesAndRejectsBadArguments;
var
  mText: string;
begin
  FProject.Start;
  mText := FProject.Text('find_path', '{"from":"Wahl","to":"Farben"}');
  Assert.Contains(mText, '1 Schritt');
  Assert.Contains(mText, 'Wahl.pas:4');
  Assert.Contains(FProject.Text('find_path', '{"from":"Farben","to":"Lager"}'), 'Kein Weg');
  Assert.Contains(FProject.Error('find_path', '{"from":"TWahl"}'), '"to"');
  Assert.Contains(FProject.Error('find_path', '{"from":"Wahl","to":"Farben","maxSteps":0}'), 'maxSteps');
end;

procedure TMcpArchitectureToolTests.SplitUnitProposesTwoGroups;
var
  mText: string;
begin
  FProject.Start;
  mText := FProject.Text('split_unit', '{"unit":"Lager","maxLines":40}');
  Assert.Contains(mText, '→ 2 Units');
  Assert.Contains(mText, 'TKiste');
  Assert.Contains(mText, 'TRegal');
  Assert.Contains(mText, '| Rolle |', 'Rollenvorschlag ist Vorgabe');
  mText := FProject.Text('split_unit', '{"unit":"Lager","maxLines":40,"format":"json"}');
  Assert.StartsWith('{"unit":"Lager"', mText);
  Assert.Contains(mText, '"maxLines":40');
  Assert.Contains(mText, '"roles":');
end;

procedure TMcpArchitectureToolTests.SplitUnitWithoutRolesAndErrors;
var
  mText: string;
begin
  FProject.Start;
  mText := FProject.Text('split_unit', '{"unit":"Lager.pas","maxLines":40,"roles":false}');
  Assert.Contains(mText, 'TKiste');
  Assert.DoesNotContain(mText, '| Rolle |');
  Assert.DoesNotContain(FProject.Text('split_unit', '{"unit":"Lager","maxLines":40,"format":"json","roles":false}'),
    '"roles":');
  Assert.Contains(FProject.Error('split_unit', '{"unit":"Fehlt"}'), 'Fehlt');
  Assert.Contains(FProject.Error('split_unit', '{"unit":"Fehlt.pas"}'), 'Fehlt.pas');
  Assert.Contains(FProject.Error('split_unit', '{"unit":"Lager","format":"xml"}'), 'json');
end;

procedure TMcpArchitectureToolTests.SplitUnitsPlansWithinLimitAndFolder;
var
  mText: string;
begin
  FProject.Start;
  mText := FProject.Text('split_units', '{"maxLines":15}');
  Assert.Contains(mText, '| Lager |');
  Assert.Contains(mText, '1 geplant');
  Assert.AreEqual(3, Integer(Length(TDirectory.GetFiles(FProject.Folder, '*.pas'))), 'ohne apply keine neue Unit');
  mText := FProject.Text('split_units', '{"maxLines":15,"limit":1}');
  Assert.Contains(mText, ': 1 ');
  Assert.Contains(mText, '| Lager |', 'größte zuerst');
  Assert.DoesNotContain(mText, '| Wahl |');
  Assert.Contains(FProject.Text('split_units', '{"maxLines":15,"folder":"Unter"}'), '15');
  Assert.Contains(FProject.Text('split_units', '{}'), '2000');
  // Lager hat 75 Zeilen, aber eine davon ist ein Kommentar: wie metric-unit-length zählen nur Codezeilen (#4158).
  Assert.Contains(FProject.Text('split_units', '{"maxLines":75}'), 'Keine Unit über 75 Codezeilen.');
end;

procedure TMcpArchitectureToolTests.SplitUnitsApplyWritesNewUnit;
var
  mText: string;
begin
  // refactor bietet splitUnit nur über der Grenze der Regel an; maxLines allein reicht dafür nicht.
  FProject.WriteFile('atlas.json', '{"rules": {"metric-unit-length": {"max": 40}}}');
  FProject.Start;
  mText := FProject.Text('split_units', '{"apply":true}');
  Assert.Contains(mText, '1 geteilt', mText);
  Assert.AreEqual(4, Integer(Length(TDirectory.GetFiles(FProject.Folder, '*.pas'))), 'Lager in zwei Units geteilt');
end;

procedure TMcpArchitectureToolTests.SplitUnitsFolderIgnoresSimilarNames;
var
  mText: string;
begin
  FProject.WriteFile('Unter/Nah.pas', LongUnit('Nah'));
  FProject.WriteFile('UnterAlt/Fern.pas', LongUnit('Fern'));
  FProject.WriteFile('Lauf.dproj', StringReplace(TFile.ReadAllText(TPath.Combine(FProject.Folder, 'Lauf.dproj')),
    '<DCCReference Include="Lager.pas"/>',
    '<DCCReference Include="Unter\Nah.pas"/><DCCReference Include="UnterAlt\Fern.pas"/>', []));
  FProject.Start;
  mText := FProject.Text('split_units', '{"maxLines":15,"folder":"Unter"}');
  Assert.Contains(mText, '| Nah |', mText);
  Assert.DoesNotContain(mText, 'Fern', mText);
  Assert.Contains(FProject.Text('split_units', '{"maxLines":15}'), '| Fern |');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpArchitectureToolTests);

end.
