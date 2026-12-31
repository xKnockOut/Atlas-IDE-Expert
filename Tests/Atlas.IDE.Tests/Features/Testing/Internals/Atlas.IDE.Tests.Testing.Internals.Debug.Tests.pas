unit Atlas.IDE.Tests.Testing.Internals.Debug.Tests;

// Tests für „Test debuggen“ (#585) ohne IDE: Auswahl an einer Zeile und zum
// vollen Namen, Namen für --run (je [TestCase]-Fall), Haltepunktzeile,
// Startparameter (vorhandene bleiben, störende Optionen fallen weg) und die
// Schalter für Lens, Befehle und Haltepunkt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestDebugTests = class
  public
    [Test]
    procedure SelectAtTestCaseAndFixture;
    [Test]
    procedure SelectAtOutsideTests;
    [Test]
    procedure SelectByNameWithAndWithoutUnit;
    [Test]
    procedure SplitArgumentsKeepsQuotes;
    [Test]
    procedure OptionNames;
    [Test]
    procedure ParametersReplaceFilterAndKeepOthers;
    [Test]
    procedure SwitchesFollowSettings;
    [Test]
    procedure ForcedBreakIgnoresStartSetting;
    [Test]
    procedure BuildStepRefusedFailedGo;
    [Test]
    procedure WaitStepAfterStart;
    [Test]
    procedure PauseDueAfterLimitOnce;
    [Test]
    procedure UnitNamesFromTheBack;
  end;

implementation

uses
  Atlas.IDE.Tests.Testing.Internals.Settings,
  System.SysUtils,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Text.DUnitX,
  Atlas.IDE.Tests.Testing.Internals.Debug;

function Sample: TArray<string>;
begin
  Result := [
    'unit Rechner.Tests;',                                      // 0
    'interface',                                                // 1
    'uses DUnitX.TestFramework;',                               // 2
    'type',                                                     // 3
    '  [TestFixture]',                                          // 4
    '  TRechnerTests = class',                                  // 5
    '  public',                                                 // 6
    '    [Test]',                                               // 7
    '    procedure Addiert;',                                   // 8
    '    [TestCase(''Klein'', ''1,2,3'')]',                     // 9
    '    [TestCase(''Gross'', ''10,20,30'')]',                  // 10
    '    procedure Summe(A, B, C: Integer);',                   // 11
    '  end;',                                                   // 12
    'implementation',                                           // 13
    'procedure TRechnerTests.Addiert;',                         // 14
    'var',                                                      // 15
    '  X: Integer;',                                            // 16
    'begin',                                                    // 17
    '  X := 1 + 2;',                                            // 18
    '  Assert.AreEqual(3, X);',                                 // 19
    'end;',                                                     // 20
    'procedure TRechnerTests.Summe(A, B, C: Integer);',         // 21
    'begin',                                                    // 22
    '  Assert.AreEqual(C, A + B);',                             // 23
    'end;',                                                     // 24
    'end.'];                                                    // 25
end;

{ TAtlasTestDebugTests }

procedure TAtlasTestDebugTests.SelectAtTestCaseAndFixture;
var
  mFound: TDUnitXUnit;
  mSelection: TAtlasTestSelection;
begin
  mFound := TDUnitXSource.Scan(Sample);
  // Im Rumpf: der Test, Haltepunkt an der ersten Anweisung.
  Assert.IsTrue(TAtlasTestDebug.SelectAt(mFound, 19, mSelection));
  Assert.AreEqual('Rechner.Tests', mSelection.UnitName);
  Assert.AreEqual('TRechnerTests', mSelection.Fixture);
  Assert.AreEqual('Addiert', mSelection.Method);
  Assert.AreEqual('', mSelection.CaseName);
  Assert.AreEqual(18, mSelection.BreakLine);
  Assert.AreEqual(1, Integer(Length(mSelection.Names)));
  Assert.AreEqual('Rechner.Tests.TRechnerTests.Addiert', mSelection.Names[0]);
  Assert.AreEqual('TRechnerTests.Addiert', mSelection.Caption);
  // Zeile eines Falls: nur dieser Fall.
  Assert.IsTrue(TAtlasTestDebug.SelectAt(mFound, 10, mSelection));
  Assert.AreEqual('Summe', mSelection.Method);
  Assert.AreEqual('Gross', mSelection.CaseName);
  Assert.AreEqual(23, mSelection.BreakLine);
  Assert.AreEqual(1, Integer(Length(mSelection.Names)));
  Assert.AreEqual('Rechner.Tests.TRechnerTests.Summe.Gross', mSelection.Names[0]);
  Assert.AreEqual('TRechnerTests.Summe.Gross', mSelection.Caption);
  // Deklaration: alle Fälle.
  Assert.IsTrue(TAtlasTestDebug.SelectAt(mFound, 11, mSelection));
  Assert.AreEqual('', mSelection.CaseName);
  Assert.AreEqual(2, Integer(Length(mSelection.Names)));
  // Fixture: ohne Methode und ohne Haltepunkt.
  Assert.IsTrue(TAtlasTestDebug.SelectAt(mFound, 4, mSelection));
  Assert.AreEqual('', mSelection.Method);
  Assert.AreEqual(-1, mSelection.BreakLine);
  Assert.AreEqual('Rechner.Tests.TRechnerTests', mSelection.Names[0]);
  Assert.AreEqual('TRechnerTests', mSelection.Caption);
end;

procedure TAtlasTestDebugTests.SelectAtOutsideTests;
var
  mFound: TDUnitXUnit;
  mSelection: TAtlasTestSelection;
begin
  mFound := TDUnitXSource.Scan(Sample);
  Assert.IsFalse(TAtlasTestDebug.SelectAt(mFound, 2, mSelection));
  Assert.AreEqual(0, Integer(Length(mSelection.Names)));
  Assert.AreEqual(-1, mSelection.BreakLine);
  Assert.IsFalse(TAtlasTestDebug.SelectAt(mFound, 13, mSelection));
  Assert.IsFalse(TAtlasTestDebug.SelectAt(Default(TDUnitXUnit), 0, mSelection), 'Unit ohne Tests');
end;

procedure TAtlasTestDebugTests.SelectByNameWithAndWithoutUnit;
var
  mFound: TDUnitXUnit;
  mSelection: TAtlasTestSelection;
begin
  mFound := TDUnitXSource.Scan(Sample);
  Assert.IsTrue(TAtlasTestDebug.SelectByName(mFound, 'Rechner.Tests.TRechnerTests.Addiert', mSelection));
  Assert.AreEqual('Addiert', mSelection.Method);
  Assert.AreEqual(18, mSelection.BreakLine);
  Assert.IsTrue(TAtlasTestDebug.SelectByName(mFound, 'trechnertests.summe.klein', mSelection), 'ohne Unit, klein');
  Assert.AreEqual('Summe', mSelection.Method);
  Assert.AreEqual('Klein', mSelection.CaseName);
  Assert.AreEqual('Rechner.Tests.TRechnerTests.Summe.Klein', mSelection.Names[0]);
  Assert.IsTrue(TAtlasTestDebug.SelectByName(mFound, 'Rechner.Tests.TRechnerTests.Summe', mSelection));
  Assert.AreEqual(2, Integer(Length(mSelection.Names)), 'alle Fälle');
  Assert.IsTrue(TAtlasTestDebug.SelectByName(mFound, ' Rechner.Tests.TRechnerTests ', mSelection));
  Assert.AreEqual('', mSelection.Method);
  Assert.IsFalse(TAtlasTestDebug.SelectByName(mFound, 'Rechner.Tests.TRechnerTests.Fehlt', mSelection));
  Assert.IsFalse(TAtlasTestDebug.SelectByName(mFound, 'Andere.TAndere.Addiert', mSelection));
  Assert.IsFalse(TAtlasTestDebug.SelectByName(mFound, '', mSelection));
end;

procedure TAtlasTestDebugTests.SplitArgumentsKeepsQuotes;
var
  mParts: TArray<string>;
begin
  mParts := TAtlasTestDebug.SplitArguments('  -a  "--xmlfile:C:\Mit Leer\r.xml"'#9'b"c d"e ');
  Assert.AreEqual(3, Integer(Length(mParts)));
  Assert.AreEqual('-a', mParts[0]);
  Assert.AreEqual('"--xmlfile:C:\Mit Leer\r.xml"', mParts[1]);
  Assert.AreEqual('b"c d"e', mParts[2]);
  Assert.AreEqual(0, Integer(Length(TAtlasTestDebug.SplitArguments('   '))));
end;

procedure TAtlasTestDebugTests.OptionNames;
begin
  Assert.AreEqual('run', TAtlasTestDebug.OptionName('--RUN:A.B'));
  Assert.AreEqual('r', TAtlasTestDebug.OptionName('-r:A.B'));
  Assert.AreEqual('xmlfile', TAtlasTestDebug.OptionName('/xmlfile:x.xml'));
  Assert.AreEqual('xmlfile', TAtlasTestDebug.OptionName('"--xmlfile:C:\Mit Leer\r.xml"'));
  Assert.AreEqual('exitbehavior', TAtlasTestDebug.OptionName('--exitbehavior:Pause'));
  Assert.AreEqual('', TAtlasTestDebug.OptionName('Datei.txt'), 'kein Optionszeichen');
end;

procedure TAtlasTestDebugTests.ParametersReplaceFilterAndKeepOthers;
begin
  Assert.AreEqual('--run:U.T.A,U.T.B --exitbehavior:Continue --xmlfile:r.xml',
    TAtlasTestDebug.Parameters('', ['U.T.A', '', 'U.T.B'], 'r.xml'));
  Assert.AreEqual('-cfg "C:\Mit Leer\a.ini" --run:U.T.A --exitbehavior:Continue',
    TAtlasTestDebug.Parameters('-cfg "C:\Mit Leer\a.ini" --run:Alt -exit:Pause /xml:alt.xml -i:Langsam -e:X -h',
    ['U.T.A'], ''));
  Assert.AreEqual('--exitbehavior:Continue "--xmlfile:C:\Mit Leer\r.xml"',
    TAtlasTestDebug.Parameters('--runlist:liste.txt -rl:x --include:A --exclude:B', nil, 'C:\Mit Leer\r.xml'));
  Assert.AreEqual('"--run:U.T.Fall mit Leer" --exitbehavior:Continue',
    TAtlasTestDebug.Parameters('', ['U.T.Fall mit Leer'], ''), 'Fallname mit Leerzeichen');
end;

procedure TAtlasTestDebugTests.SwitchesFollowSettings;
var
  mSettings: TAtlasPluginSettings;
  mTesting: TAtlasTestingValues;
  mSelection: TAtlasTestSelection;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(TAtlasTestDebug.DebugWanted(mSettings));
  Assert.IsTrue(TAtlasTestDebug.RunWanted(mSettings));
  Assert.IsTrue(TAtlasTestDebug.LensWanted(mSettings));
  Assert.IsTrue(TAtlasTestDebug.LensDebugWanted(mSettings));
  // codeLens.tests aus: keine Lens, weder „Test ausführen“ noch „Debuggen“, auch nicht über Befehl und
  // Kontextmenü (#585: Atlas verhält sich wie ohne die Funktion).
  PutSetting(mSettings, 'CodeLensTests', False);
  Assert.IsFalse(TAtlasTestDebug.LensWanted(mSettings));
  Assert.IsFalse(TAtlasTestDebug.LensDebugWanted(mSettings));
  Assert.IsFalse(TAtlasTestDebug.DebugWanted(mSettings));
  Assert.IsFalse(TAtlasTestDebug.RunWanted(mSettings));
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'TestDebug', False);
  Assert.IsFalse(TAtlasTestDebug.DebugWanted(mSettings));
  Assert.IsFalse(TAtlasTestDebug.LensDebugWanted(mSettings));
  Assert.IsTrue(TAtlasTestDebug.LensWanted(mSettings), 'Test ausführen bleibt');
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.TestRun := False;
  Assert.IsFalse(TAtlasTestDebug.DebugWanted(mSettings), 'braucht Tests ausführen');
  Assert.IsFalse(TAtlasTestDebug.RunWanted(mSettings));
  Assert.IsFalse(TAtlasTestDebug.LensWanted(mSettings));
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.Enabled := False;
  Assert.IsFalse(TAtlasTestDebug.DebugWanted(mSettings));
  Assert.IsFalse(TAtlasTestDebug.RunWanted(mSettings));
  // Haltepunkt: Einstellung, Methode und Zeile.
  mTesting := TAtlasTestingSettings.Defaults;
  mSelection := Default(TAtlasTestSelection);
  mSelection.Method := 'Addiert';
  mSelection.BreakLine := 18;
  Assert.IsTrue(TAtlasTestDebug.BreakWanted(mTesting, mSelection));
  mSelection.BreakLine := -1;
  Assert.IsFalse(TAtlasTestDebug.BreakWanted(mTesting, mSelection), 'Rumpf unbekannt');
  mSelection.BreakLine := 18;
  mSelection.Method := '';
  Assert.IsFalse(TAtlasTestDebug.BreakWanted(mTesting, mSelection), 'ganze Fixture');
  mSelection.Method := 'Addiert';
  mTesting.TestBreakAtStart := False;
  Assert.IsFalse(TAtlasTestDebug.BreakWanted(mTesting, mSelection));
end;

procedure TAtlasTestDebugTests.ForcedBreakIgnoresStartSetting;
var
  mTesting: TAtlasTestingValues;
  mSelection: TAtlasTestSelection;
begin
  // „Debuggen bis zum Fehlschlag“ (#2403) hält auch ohne debug.testBreakAtStart: der Benutzer hat es gewählt.
  mTesting := TAtlasTestingSettings.Defaults;
  mTesting.TestBreakAtStart := False;
  mSelection := Default(TAtlasTestSelection);
  mSelection.Method := 'Addiert';
  mSelection.BreakLine := 19;
  Assert.IsFalse(TAtlasTestDebug.BreakWanted(mTesting, mSelection));
  mSelection.BreakForced := True;
  Assert.IsTrue(TAtlasTestDebug.BreakWanted(mTesting, mSelection));
  // Ohne bekannte Zeile oder Methode gibt es nichts zu setzen.
  mSelection.BreakLine := -1;
  Assert.IsFalse(TAtlasTestDebug.BreakWanted(mTesting, mSelection));
  mSelection.BreakLine := 19;
  mSelection.Method := '';
  Assert.IsFalse(TAtlasTestDebug.BreakWanted(mTesting, mSelection));
end;

procedure TAtlasTestDebugTests.BuildStepRefusedFailedGo;
begin
  Assert.AreEqual<TAtlasTestBuildStep>(TAtlasTestBuildStep.Go, TAtlasTestDebug.BuildStep(True, ''));
  Assert.AreEqual<TAtlasTestBuildStep>(TAtlasTestBuildStep.Failed, TAtlasTestDebug.BuildStep(False, ''));
  // Abgelehnt geht vor dem Ergebnis: Der Build lief gar nicht.
  Assert.AreEqual<TAtlasTestBuildStep>(TAtlasTestBuildStep.Refused, TAtlasTestDebug.BuildStep(True, 'belegt'));
  Assert.AreEqual<TAtlasTestBuildStep>(TAtlasTestBuildStep.Refused, TAtlasTestDebug.BuildStep(False, 'belegt'));
end;

procedure TAtlasTestDebugTests.WaitStepAfterStart;
const
  cLate = TAtlasTestDebug.cStartTimeoutMs + 1;
begin
  Assert.AreEqual<TAtlasTestDebugWait>(TAtlasTestDebugWait.Wait, TAtlasTestDebug.WaitStep(0, False, 10));
  Assert.AreEqual<TAtlasTestDebugWait>(TAtlasTestDebugWait.Running, TAtlasTestDebug.WaitStep(1, True, cLate),
    'Prozess geht vor');
  Assert.AreEqual<TAtlasTestDebugWait>(TAtlasTestDebugWait.Finished, TAtlasTestDebug.WaitStep(0, True, cLate),
    'Bericht schon da');
  Assert.AreEqual<TAtlasTestDebugWait>(TAtlasTestDebugWait.TimedOut, TAtlasTestDebug.WaitStep(0, False, cLate));
  Assert.AreEqual<TAtlasTestDebugWait>(TAtlasTestDebugWait.Wait,
    TAtlasTestDebug.WaitStep(0, False, TAtlasTestDebug.cStartTimeoutMs), 'Grenze selbst wartet noch');
end;

procedure TAtlasTestDebugTests.PauseDueAfterLimitOnce;
begin
  // „Mit Debugger erneut“ (#2397): Nach der Zeitgrenze hält Atlas den Test an, damit der Stapel zeigt, worauf er
  // wartet.
  Assert.IsFalse(TAtlasTestDebug.PauseDue(0, 999999, False, False), 'ohne Grenze nie');
  Assert.IsFalse(TAtlasTestDebug.PauseDue(60000, 59999, False, False), 'vor der Grenze');
  Assert.IsTrue(TAtlasTestDebug.PauseDue(60000, 60000, False, False), 'an der Grenze');
  Assert.IsFalse(TAtlasTestDebug.PauseDue(60000, 70000, True, False), 'hält schon (Haltepunkt, Fehler, Ausnahme)');
  Assert.IsFalse(TAtlasTestDebug.PauseDue(60000, 70000, False, True), 'nur einmal anhalten');
end;

procedure TAtlasTestDebugTests.UnitNamesFromTheBack;
var
  mNames: TArray<string>;
begin
  mNames := TAtlasTestDebug.UnitNamesOf(' Rechner.Tests.TRechnerTests.Summe ');
  Assert.AreEqual(3, Integer(Length(mNames)));
  Assert.AreEqual('Rechner.Tests.TRechnerTests', mNames[0]);
  Assert.AreEqual('Rechner.Tests', mNames[1]);
  Assert.AreEqual('Rechner', mNames[2]);
  Assert.AreEqual(0, Integer(Length(TAtlasTestDebug.UnitNamesOf('OhnePunkt'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestDebugTests);

end.
