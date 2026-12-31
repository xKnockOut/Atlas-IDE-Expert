unit Atlas.IDE.Base.Framework.Setup.Checklist.Tests;

// Einrichtung mit Prüfliste (#625), Teil ohne VCL: Jede Prüfung liefert für
// einen gestellten Zustand Befund, Ampel und Knopf (Server fehlt, Version
// passt nicht, Index unvollständig …), jeder gelbe oder rote Punkt hat einen
// Knopf, der Fortschritt zählt die grünen Punkte (Zustandskachel #754), der
// Start öffnet die Prüfliste nur, solange etwas fest nicht grün ist, und
// „Server-Pfad wählen“ speichert den Pfad und macht die Prüfung grün. Ein
// alter Server aus einem eingestellten Pfad, während der mitgelieferte
// anderswo liegt, bekommt „Mitgelieferten Server nehmen“ (#3164).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasSetupChecklistTests = class
  public
    [Test]
    procedure ServerMissingIsRedWithChoosePath;
    [Test]
    procedure ServerVersionMismatchIsRed;
    /// <summary>#3164: Server aus dem eingestellten Pfad passt nicht, der mitgelieferte liegt anderswo.</summary>
    [Test]
    procedure ServerVersionCustomOffersBundledServer;
    [Test]
    procedure ServerSourceComparesPaths;
    [Test]
    procedure ServerReadyWithMatchingVersion;
    [Test]
    procedure ServerPhases;
    [Test]
    procedure VersionsMatchIgnoresBuildAndPrefix;
    [Test]
    procedure DelphiVersionAndPlatform;
    [Test]
    procedure IndexIncompleteNamesMissingProjects;
    [Test]
    procedure IndexBuildingShowsProgressPerProject;
    [Test]
    procedure IndexReadyForWholeGroup;
    [Test]
    procedure IndexWithoutServerOrProjects;
    [Test]
    procedure LibraryCache;
    [Test]
    procedure ErrorInsightDuplicateMessages;
    [Test]
    procedure KeysConflictOnlyWhenLeftToOther;
    [Test]
    procedure ExtensionsOverlapIsAHintThatStaysGreen;
    /// <summary>#2993: Lücken im Index sind nur ein Hinweis mit Erklärung; die Prüfliste bleibt grün.</summary>
    [Test]
    procedure IndexGapsAreAHintThatStaysGreen;
    [Test]
    procedure KeysCoverEditorCommands;
    [Test]
    procedure EveryNonGreenPointHasAButton;
    [Test]
    procedure ProgressCountsGreenPoints;
    [Test]
    procedure StartOpensOnlyWhileNotGreen;
    [Test]
    procedure StatusParsesWorkspaces;
    /// <summary>#2993: „indexGaps“ aus atlas.server.status; ohne den Schlüssel sind die Lücken nicht erhoben.</summary>
    [Test]
    procedure StatusParsesIndexGaps;
    /// <summary>#3958: „indexResolution“ aus atlas.server.status; ohne den Schlüssel, ohne Verwendungen oder wenn alles
    /// eindeutig ist, gibt es nichts zu zeigen.</summary>
    [Test]
    procedure StatusParsesResolution;
    /// <summary>Antwort von atlas.server.indexCoverage: der Bericht; '' bei leerer oder kaputter Antwort.</summary>
    [Test]
    procedure IndexCoverageAnswerGivesMarkdown;
    /// <summary>#2142: Token und laufender Aufbau je Arbeitsbereich, Prozent live über das Token.</summary>
    [Test]
    procedure StatusParsesIndexingPerWorkspace;
    /// <summary>#2142: Prozent, Stufe und Warten je Projekt; ein neuer Aufbau macht ein fertiges Projekt
    /// gelb.</summary>
    [Test]
    procedure IndexShowsStagePerProject;
    [Test]
    procedure ReportHasLinesAndNoIdentity;
  end;

  [TestFixture]

  [Category('Atlas.IDE.Base')]
  TAtlasSetupControllerTests = class
  public
    [Test]
    procedure ChooseServerPathSavesPathAndTurnsGreen;
    [Test]
    procedure CancelledChoiceChangesNothing;
    /// <summary>#3164: Der Knopf setzt den Pfad auf die Vorgabe zurück und startet den Server neu.</summary>
    [Test]
    procedure UseBundledServerClearsPathAndRestarts;
    [Test]
    procedure FixesCallTheEnvironment;
    [Test]
    procedure VersionOnlyOnChange;
    /// <summary>#3958: Die Auflösung kommt aus dem letzten Stand und zählt nicht als Punkt der Prüfliste.</summary>
    [Test]
    procedure ResolutionFollowsTheSnapshot;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Lines,
  Atlas.Plugin.Commands.KeyConflicts,
  Atlas.IDE.Base.Framework.Setup.Checklist,
  Atlas.IDE.Base.Framework.Setup.Contract,
  Atlas.IDE.Base.Framework.Setup.Extensions;

/// <summary>Alles in Ordnung: Server 0.1.0 läuft, Delphi 13 Win64, zwei Projekte fertig indiziert.</summary>
function GoodInput: TAtlasSetupInput;
var
  mWorkspace: TAtlasSetupWorkspace;
begin
  Result := Default(TAtlasSetupInput);
  Result.ServerFound := True;
  Result.Server.Phase := TAtlasServerPhase.Running;
  Result.Server.Version := '0.1.0';
  Result.PluginVersion := '0.1.0';
  Result.BdsVersion := '37.0';
  Result.Platform := 'Win64';
  Result.Projects := ['Kunden', 'Export'];
  Result.IndexPercent := -1;
  Result.Status.Known := True;
  Result.Status.Units := 1569;
  mWorkspace := Default(TAtlasSetupWorkspace);
  mWorkspace.Name := 'Kunden';
  mWorkspace.Done := True;
  mWorkspace.LibraryCacheBytes := 5 * 1024 * 1024;
  Result.Status.Workspaces := [mWorkspace];
  mWorkspace.Name := 'Export';
  mWorkspace.LibraryCacheBytes := 0;
  Result.Status.Workspaces := Result.Status.Workspaces + [mWorkspace];
  Result.ErrorInsight := False;
  Result.AtlasProblems := True;
  Result.Keys := [TAtlasSetupKey.Create(TAtlasKeyEntry.Create(TAtlasKeyFunction.Palette, $6050, False),
    'Strg+Umschalt+P', '')];
end;

function Workspace(const AName: string; ADone: Boolean; ALibrary: Int64): TAtlasSetupWorkspace;
begin
  Result := Default(TAtlasSetupWorkspace);
  Result.Name := AName;
  Result.Done := ADone;
  Result.LibraryCacheBytes := ALibrary;
end;

{ TAtlasSetupChecklistTests }

procedure TAtlasSetupChecklistTests.ServerMissingIsRedWithChoosePath;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
begin
  mInput := GoodInput;
  mInput.ServerFound := False;
  mInput.Server := Default(TAtlasServerInfo);
  mCheck := TAtlasSetupChecklist.CheckServer(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ServerMissing), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Red), Ord(mCheck.State));
  Assert.AreEqual(Ord(TAtlasSetupFix.ChooseServerPath), Ord(mCheck.Fix), 'Knopf „Server-Pfad wählen …“');
  Assert.IsFalse(mCheck.Pending, 'Fehlender Server ist ein fester Befund');
end;

procedure TAtlasSetupChecklistTests.ServerVersionMismatchIsRed;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
begin
  mInput := GoodInput;
  mInput.Server.Version := '0.0.9';
  mCheck := TAtlasSetupChecklist.CheckServer(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ServerVersionMismatch), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Red), Ord(mCheck.State));
  Assert.AreEqual(Ord(TAtlasSetupFix.ChooseServerPath), Ord(mCheck.Fix));
  Assert.AreEqual(2, Integer(Length(mCheck.Args)));
  Assert.AreEqual('0.0.9', mCheck.Args[0]);
  Assert.AreEqual('0.1.0', mCheck.Args[1]);
end;

procedure TAtlasSetupChecklistTests.ServerVersionCustomOffersBundledServer;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
begin
  mInput := GoodInput;
  mInput.Server.Version := '0.0.9';
  mInput.BundledServerElsewhere := True;
  mCheck := TAtlasSetupChecklist.CheckServer(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ServerVersionCustom), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Red), Ord(mCheck.State));
  Assert.AreEqual(Ord(TAtlasSetupFix.UseBundledServer), Ord(mCheck.Fix));
  Assert.AreEqual(2, Integer(Length(mCheck.Args)));
  Assert.AreEqual('0.0.9', mCheck.Args[0]);
  Assert.AreEqual('0.1.0', mCheck.Args[1]);
  // Passt die Version, ist ein eigener Pfad kein Befund.
  mInput.Server.Version := '0.1.0';
  Assert.AreEqual(Ord(TAtlasSetupFinding.ServerReady), Ord(TAtlasSetupChecklist.CheckServer(mInput).Finding));
end;

procedure TAtlasSetupChecklistTests.ServerSourceComparesPaths;
begin
  Assert.IsTrue(TAtlasSetupServerSource.BundledElsewhere('D:\Paket\AtlasServer.exe', 'D:\Paket\AtlasServer.exe',
    'C:\Atlas\AtlasServer.exe', True), 'Eingestellt, anderer Ort, mitgelieferter vorhanden');
  Assert.IsFalse(TAtlasSetupServerSource.BundledElsewhere('', 'C:\Atlas\AtlasServer.exe', 'C:\Atlas\AtlasServer.exe',
    True), 'Nichts eingestellt');
  Assert.IsFalse(TAtlasSetupServerSource.BundledElsewhere('C:\Atlas\AtlasServer.exe', 'C:\ATLAS\AtlasServer.exe',
    'C:\Atlas\AtlasServer.exe', True), 'Eingestellt ist der mitgelieferte');
  Assert.IsFalse(TAtlasSetupServerSource.BundledElsewhere('D:\Paket\AtlasServer.exe', 'D:\Paket\AtlasServer.exe',
    'C:\Atlas\AtlasServer.exe', False), 'Kein mitgelieferter vorhanden');
  Assert.AreEqual('', TAtlasSetupServerSource.PathToStore(' C:\atlas\AtlasServer.exe ', 'C:\Atlas\AtlasServer.exe'),
    'Der mitgelieferte bleibt Vorgabe');
  Assert.AreEqual('D:\Paket\AtlasServer.exe', TAtlasSetupServerSource.PathToStore('D:\Paket\AtlasServer.exe',
    'C:\Atlas\AtlasServer.exe'));
  Assert.AreEqual('D:\Paket\AtlasServer.exe', TAtlasSetupServerSource.PathToStore('D:\Paket\AtlasServer.exe', ''));
end;

procedure TAtlasSetupChecklistTests.ServerReadyWithMatchingVersion;
var
  mCheck: TAtlasSetupResult;
begin
  mCheck := TAtlasSetupChecklist.CheckServer(GoodInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ServerReady), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Green), Ord(mCheck.State));
  Assert.AreEqual(Ord(TAtlasSetupFix.None), Ord(mCheck.Fix));
  Assert.AreEqual('0.1.0', mCheck.Args[0]);
end;

procedure TAtlasSetupChecklistTests.ServerPhases;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
begin
  mInput := GoodInput;
  mInput.Server.Phase := TAtlasServerPhase.NotStarted;
  mCheck := TAtlasSetupChecklist.CheckServer(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ServerNotStarted), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Yellow), Ord(mCheck.State));
  Assert.AreEqual(Ord(TAtlasSetupFix.StartServer), Ord(mCheck.Fix));
  Assert.IsTrue(mCheck.Pending, 'Der Server startet beim ersten Bedarf');
  mInput.Server.Phase := TAtlasServerPhase.Starting;
  mCheck := TAtlasSetupChecklist.CheckServer(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ServerStarting), Ord(mCheck.Finding));
  Assert.IsTrue(mCheck.Pending);
  mInput.Server.Phase := TAtlasServerPhase.Stopped;
  mCheck := TAtlasSetupChecklist.CheckServer(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ServerStopped), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Red), Ord(mCheck.State));
  Assert.AreEqual(Ord(TAtlasSetupFix.RestartServer), Ord(mCheck.Fix));
  mInput.Server.Phase := TAtlasServerPhase.Failed;
  mInput.Server.Error := 'Zeitlimit';
  mCheck := TAtlasSetupChecklist.CheckServer(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ServerFailed), Ord(mCheck.Finding));
  Assert.AreEqual('Zeitlimit', mCheck.Args[0]);
  mInput.Server.Phase := TAtlasServerPhase.Running;
  mInput.Server.Version := '';
  mCheck := TAtlasSetupChecklist.CheckServer(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ServerVersionUnknown), Ord(mCheck.Finding));
  Assert.IsTrue(mCheck.Pending, 'Version kommt mit der Antwort auf initialize');
end;

procedure TAtlasSetupChecklistTests.VersionsMatchIgnoresBuildAndPrefix;
begin
  Assert.IsTrue(TAtlasSetupChecklist.VersionsMatch('0.1.0', '0.1.0'));
  Assert.IsTrue(TAtlasSetupChecklist.VersionsMatch('v0.1.0+abc123', '0.1.0'));
  Assert.IsFalse(TAtlasSetupChecklist.VersionsMatch('0.1.1', '0.1.0'));
  Assert.IsFalse(TAtlasSetupChecklist.VersionsMatch('0.1.0-beta.1', '0.1.0'));
  Assert.IsFalse(TAtlasSetupChecklist.VersionsMatch('', ''));
end;

procedure TAtlasSetupChecklistTests.DelphiVersionAndPlatform;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
begin
  mCheck := TAtlasSetupChecklist.CheckDelphi(GoodInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.DelphiReady), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Green), Ord(mCheck.State));
  Assert.AreEqual('Delphi 13 (37.0)', mCheck.Args[0]);
  Assert.AreEqual('Win64', mCheck.Args[1]);
  mInput := GoodInput;
  mInput.Platform := '';
  mCheck := TAtlasSetupChecklist.CheckDelphi(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.DelphiNoProject), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Yellow), Ord(mCheck.State));
  Assert.IsTrue(mCheck.Pending, 'Ohne Projekt keine Plattform; das ist kein Fehler');
  mInput.BdsVersion := '';
  mCheck := TAtlasSetupChecklist.CheckDelphi(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.DelphiUnknown), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Red), Ord(mCheck.State));
end;

procedure TAtlasSetupChecklistTests.IndexIncompleteNamesMissingProjects;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
begin
  mInput := GoodInput;
  mInput.Projects := ['Kunden', 'Export', 'Rechnung'];
  mCheck := TAtlasSetupChecklist.CheckIndex(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.IndexIncomplete), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Yellow), Ord(mCheck.State));
  Assert.AreEqual(Ord(TAtlasSetupFix.RebuildIndex), Ord(mCheck.Fix), 'Knopf „Index neu aufbauen“');
  Assert.IsFalse(mCheck.Pending);
  Assert.AreEqual('1', mCheck.Args[0]);
  Assert.AreEqual('3', mCheck.Args[1]);
  Assert.AreEqual('Rechnung', mCheck.Args[2]);
  Assert.AreEqual(3, Integer(Length(mCheck.Projects)));
  Assert.AreEqual(Ord(TAtlasSetupProjectState.Missing), Ord(mCheck.Projects[2].State));
end;

procedure TAtlasSetupChecklistTests.IndexBuildingShowsProgressPerProject;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
begin
  mInput := GoodInput;
  mInput.Status.Workspaces := [Workspace('kunden', True, 0), Workspace('Export', False, 0)];
  mInput.Indexing := True;
  mInput.IndexPercent := 45;
  mCheck := TAtlasSetupChecklist.CheckIndex(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.IndexBuilding), Ord(mCheck.Finding));
  Assert.IsTrue(mCheck.Pending);
  Assert.AreEqual('1', mCheck.Args[0], 'fertig');
  Assert.AreEqual('2', mCheck.Args[1], 'gesamt');
  Assert.AreEqual('45', mCheck.Args[2], 'Prozent');
  Assert.AreEqual(Ord(TAtlasSetupProjectState.Done), Ord(mCheck.Projects[0].State), 'Name ohne Groß-/Kleinschreibung');
  Assert.AreEqual(Ord(TAtlasSetupProjectState.Building), Ord(mCheck.Projects[1].State));
  // Vor der ersten Antwort von atlas.server.status: alles „wird aufgebaut“.
  mInput := GoodInput;
  mInput.Status := Default(TAtlasSetupServerStatus);
  mCheck := TAtlasSetupChecklist.CheckIndex(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.IndexBuilding), Ord(mCheck.Finding));
  Assert.AreEqual('', mCheck.Args[2], 'Prozent unbekannt');
end;

procedure TAtlasSetupChecklistTests.IndexReadyForWholeGroup;
var
  mCheck: TAtlasSetupResult;
  mInput: TAtlasSetupInput;
begin
  mCheck := TAtlasSetupChecklist.CheckIndex(GoodInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.IndexReady), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Green), Ord(mCheck.State));
  Assert.AreEqual('2', mCheck.Args[0]);
  Assert.AreEqual('1569', mCheck.Args[1]);
  // Ohne Projektgruppe zählen die Arbeitsbereiche des Servers.
  mInput := GoodInput;
  mInput.Projects := nil;
  mCheck := TAtlasSetupChecklist.CheckIndex(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.IndexReady), Ord(mCheck.Finding));
  Assert.AreEqual(2, Integer(Length(mCheck.Projects)));
end;

procedure TAtlasSetupChecklistTests.IndexWithoutServerOrProjects;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
begin
  mInput := GoodInput;
  mInput.Server.Phase := TAtlasServerPhase.NotStarted;
  mCheck := TAtlasSetupChecklist.CheckIndex(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.IndexNoServer), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasSetupFix.StartServer), Ord(mCheck.Fix));
  Assert.IsTrue(mCheck.Pending);
  mInput := GoodInput;
  mInput.Projects := nil;
  mInput.Status.Workspaces := nil;
  mCheck := TAtlasSetupChecklist.CheckIndex(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.IndexNoProjects), Ord(mCheck.Finding));
  Assert.IsTrue(mCheck.Pending);
end;

procedure TAtlasSetupChecklistTests.LibraryCache;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
begin
  mCheck := TAtlasSetupChecklist.CheckLibraryCache(GoodInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.LibraryReady), Ord(mCheck.Finding));
  Assert.AreEqual(IntToStr(5 * 1024 * 1024), mCheck.Args[0]);
  mInput := GoodInput;
  mInput.Status.Workspaces := [Workspace('Kunden', True, 0), Workspace('Export', True, 0)];
  mCheck := TAtlasSetupChecklist.CheckLibraryCache(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.LibraryMissing), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Yellow), Ord(mCheck.State));
  Assert.AreEqual(Ord(TAtlasSetupFix.BuildLibraryCache), Ord(mCheck.Fix), 'Knopf „Jetzt aufbauen“');
  mInput.Status.Workspaces := [Workspace('Kunden', False, 0)];
  mCheck := TAtlasSetupChecklist.CheckLibraryCache(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.LibraryPending), Ord(mCheck.Finding));
  Assert.IsTrue(mCheck.Pending);
  mInput.Server.Phase := TAtlasServerPhase.Stopped;
  mCheck := TAtlasSetupChecklist.CheckLibraryCache(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.LibraryUnknown), Ord(mCheck.Finding));
end;

procedure TAtlasSetupChecklistTests.ErrorInsightDuplicateMessages;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
begin
  mInput := GoodInput;
  mInput.ErrorInsight := True;
  mInput.AtlasProblems := True;
  mCheck := TAtlasSetupChecklist.CheckErrorInsight(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ErrorInsightDuplicate), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Yellow), Ord(mCheck.State));
  Assert.AreEqual(Ord(TAtlasSetupFix.DisableErrorInsight), Ord(mCheck.Fix), 'Knopf „Error Insight abschalten“');
  mInput.AtlasProblems := False;
  mCheck := TAtlasSetupChecklist.CheckErrorInsight(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ErrorInsightIde), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Green), Ord(mCheck.State));
  mInput.ErrorInsight := False;
  mCheck := TAtlasSetupChecklist.CheckErrorInsight(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ErrorInsightNone), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasSetupFix.EnableErrorInsight), Ord(mCheck.Fix));
  mInput.AtlasProblems := True;
  mCheck := TAtlasSetupChecklist.CheckErrorInsight(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ErrorInsightAtlas), Ord(mCheck.Finding));
  mInput.ErrorInsightRestart := True;
  mCheck := TAtlasSetupChecklist.CheckErrorInsight(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ErrorInsightRestart), Ord(mCheck.Finding), 'Wirkt erst nach dem Neustart');
  Assert.AreEqual(Ord(TAtlasStatusState.Yellow), Ord(mCheck.State));
end;

procedure TAtlasSetupChecklistTests.ExtensionsOverlapIsAHintThatStaysGreen;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
  mResults: TArray<TAtlasSetupResult>;
begin
  mCheck := TAtlasSetupChecklist.CheckExtensions(GoodInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ExtensionsNone), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasSetupFix.None), Ord(mCheck.Fix));
  mInput := GoodInput;
  mInput.Overlaps := TArray<TAtlasExtensionOverlap>.Create(TAtlasExtensionOverlap.CnPackStructure,
    TAtlasExtensionOverlap.MmxStructure);
  mCheck := TAtlasSetupChecklist.CheckExtensions(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.ExtensionsOverlap), Ord(mCheck.Finding));
  // Nur ein Hinweis (#3380): Atlas weiß nicht, ob die Funktion der anderen Erweiterung an ist.
  Assert.AreEqual(Ord(TAtlasStatusState.Green), Ord(mCheck.State));
  Assert.AreEqual(Ord(TAtlasSetupFix.Explain), Ord(mCheck.Fix));
  Assert.AreEqual('2', mCheck.Args[0]);
  Assert.AreEqual(IntToStr(Ord(TAtlasExtensionOverlap.CnPackStructure)), mCheck.Args[1]);
  Assert.AreEqual(IntToStr(Ord(TAtlasExtensionOverlap.MmxStructure)), mCheck.Args[2]);
  // Öffnet die Prüfliste beim Start nicht von selbst.
  mResults := TAtlasSetupChecklist.Evaluate(mInput);
  Assert.IsTrue(TAtlasSetupChecklist.Complete(mResults));
  Assert.AreEqual(Ord(TAtlasSetupStartAction.Skip), Ord(TAtlasSetupChecklist.StartAction(True, False, mResults, 0,
    1000)));
end;

procedure TAtlasSetupChecklistTests.KeysConflictOnlyWhenLeftToOther;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
begin
  mCheck := TAtlasSetupChecklist.CheckKeys(GoodInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.KeysReady), Ord(mCheck.Finding));
  mInput := GoodInput;
  // Belegt, Atlas mit Vorrang: bewusst entschieden, kein offener Konflikt.
  mInput.Keys := [TAtlasSetupKey.Create(TAtlasKeyEntry.Create(TAtlasKeyFunction.Palette, $6050, True),
    'Strg+Umschalt+P', 'IDE: Tastaturmakro abspielen')];
  mCheck := TAtlasSetupChecklist.CheckKeys(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.KeysReady), Ord(mCheck.Finding));
  Assert.AreEqual('1', mCheck.Args[0]);
  mInput.Keys := mInput.Keys + [TAtlasSetupKey.Create(TAtlasKeyEntry.Create(TAtlasKeyFunction.Check, $C078, False),
    'Strg+Alt+F9', 'Andere Erweiterung')];
  mCheck := TAtlasSetupChecklist.CheckKeys(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.KeysConflict), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasSetupFix.OpenKeyConflicts), Ord(mCheck.Fix));
  Assert.AreEqual('1', mCheck.Args[0]);
  Assert.AreEqual('Strg+Alt+F9', mCheck.Args[1]);
  Assert.AreEqual('Andere Erweiterung', mCheck.Args[2]);
end;

procedure TAtlasSetupChecklistTests.KeysCoverEditorCommands;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
begin
  // Gemeinsame Quelle mit der Tastenkürzel-Übersicht (#520): auch die Tasten der Editorbefehle zählen.
  mInput := GoodInput;
  mInput.Keys := [TAtlasSetupKey.Create(TAtlasKeyEntry.Create(TAtlasKeyFunction.ExpandSelection, $4057, False),
    'Strg+W', 'Tastaturbelegung des Editors (CnWizards_D120)'),
    TAtlasSetupKey.Create(TAtlasKeyEntry.Create(TAtlasKeyFunction.WelcomeSearch, $4045, True), 'Strg+E',
    'Inkrementelle Suche (IDE)')];
  mCheck := TAtlasSetupChecklist.CheckKeys(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.KeysConflict), Ord(mCheck.Finding));
  Assert.AreEqual('1', mCheck.Args[0], 'das Suchfeld der Willkommensseite gewinnt dort immer');
  Assert.AreEqual('Strg+W', mCheck.Args[1]);
end;

procedure TAtlasSetupChecklistTests.EveryNonGreenPointHasAButton;
var
  mInput: TAtlasSetupInput;
  mItem: TAtlasSetupResult;
  mPhase: TAtlasServerPhase;
begin
  for mPhase := Low(TAtlasServerPhase) to High(TAtlasServerPhase) do
  begin
    mInput := GoodInput;
    mInput.Server.Phase := mPhase;
    mInput.ServerFound := mPhase <> TAtlasServerPhase.Failed;
    mInput.ErrorInsight := mPhase = TAtlasServerPhase.Running;
    mInput.Platform := '';
    for mItem in TAtlasSetupChecklist.Evaluate(mInput) do
    begin
      if mItem.State <> TAtlasStatusState.Green then
      begin
        Assert.AreNotEqual(Ord(TAtlasSetupFix.None), Ord(mItem.Fix), 'Punkt ohne Knopf: ' + IntToStr(Ord(mItem.Finding)));
      end
      else
      begin
        Assert.AreEqual(Ord(TAtlasSetupFix.None), Ord(mItem.Fix));
      end;
    end;
  end;
end;

procedure TAtlasSetupChecklistTests.ProgressCountsGreenPoints;
var
  mInput: TAtlasSetupInput;
  mDone, mTotal: Integer;
  mResults: TArray<TAtlasSetupResult>;
begin
  mResults := TAtlasSetupChecklist.Evaluate(GoodInput);
  TAtlasSetupChecklist.Progress(mResults, mDone, mTotal);
  Assert.AreEqual(8, mTotal);
  Assert.AreEqual(8, mDone);
  Assert.IsTrue(TAtlasSetupChecklist.Complete(mResults));
  mInput := GoodInput;
  mInput.ErrorInsight := True;
  mResults := TAtlasSetupChecklist.Evaluate(mInput);
  TAtlasSetupChecklist.Progress(mResults, mDone, mTotal);
  Assert.AreEqual(7, mDone, '„Einrichtung: 7 von 8 erledigt“ (#754)');
  Assert.IsFalse(TAtlasSetupChecklist.Complete(mResults));
  Assert.IsFalse(TAtlasSetupChecklist.Complete(nil));
end;

procedure TAtlasSetupChecklistTests.IndexGapsAreAHintThatStaysGreen;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
  mResults: TArray<TAtlasSetupResult>;
begin
  // Ohne Angabe des Servers (älterer Server, index.coverage aus): nicht erhoben, kein Knopf.
  mCheck := TAtlasSetupChecklist.CheckIndexGaps(GoodInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.IndexGapsUnknown), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasSetupFix.None), Ord(mCheck.Fix));
  Assert.AreEqual(Ord(TAtlasStatusState.Green), Ord(mCheck.State));
  // Gemeldet, keine fehlt.
  mInput := GoodInput;
  mInput.Status.GapsKnown := True;
  mCheck := TAtlasSetupChecklist.CheckIndexGaps(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.IndexGapsReady), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasSetupFix.None), Ord(mCheck.Fix));
  // Drei fehlen, zwei davon genannt: Zahl, dann je Lücke Unit, Grund, Nutzer.
  mInput.Status.GapCount := 3;
  mInput.Status.Gaps := [TAtlasSetupGap.Create('Vcl.Forms', 'notOnPaths', 12),
    TAtlasSetupGap.Create('ToolsAPI', 'compiledOnly', 4)];
  mCheck := TAtlasSetupChecklist.CheckIndexGaps(mInput);
  Assert.AreEqual(Ord(TAtlasSetupFinding.IndexGapsSome), Ord(mCheck.Finding));
  Assert.AreEqual(Ord(TAtlasStatusState.Green), Ord(mCheck.State), 'Nur ein Hinweis');
  Assert.AreEqual(Ord(TAtlasSetupFix.ShowIndexGaps), Ord(mCheck.Fix), 'Knopf „Ganze Liste“');
  Assert.AreEqual(7, Integer(Length(mCheck.Args)));
  Assert.AreEqual('3', mCheck.Args[0]);
  Assert.AreEqual('Vcl.Forms', mCheck.Args[1]);
  Assert.AreEqual('notOnPaths', mCheck.Args[2]);
  Assert.AreEqual('12', mCheck.Args[3]);
  Assert.AreEqual('ToolsAPI', mCheck.Args[4]);
  // Öffnet die Prüfliste beim Start nicht von selbst und zählt als erledigt.
  mResults := TAtlasSetupChecklist.Evaluate(mInput);
  Assert.AreEqual(Ord(TAtlasSetupCheck.IndexGaps), Ord(mResults[High(mResults)].Check), 'Letzte Prüfung');
  Assert.IsTrue(TAtlasSetupChecklist.Complete(mResults));
  Assert.AreEqual(Ord(TAtlasSetupStartAction.Skip), Ord(TAtlasSetupChecklist.StartAction(True, False, mResults, 0,
    1000)));
  // Ohne Antwort des Servers (Known = False) gilt das Feld nicht.
  mInput.Status.Known := False;
  Assert.AreEqual(Ord(TAtlasSetupFinding.IndexGapsUnknown), Ord(TAtlasSetupChecklist.CheckIndexGaps(mInput).Finding));
end;

procedure TAtlasSetupChecklistTests.StartOpensOnlyWhileNotGreen;
var
  mInput: TAtlasSetupInput;
  mGood, mDuplicate, mStarting: TArray<TAtlasSetupResult>;
begin
  mGood := TAtlasSetupChecklist.Evaluate(GoodInput);
  mInput := GoodInput;
  mInput.ErrorInsight := True;
  mDuplicate := TAtlasSetupChecklist.Evaluate(mInput);
  mInput := GoodInput;
  mInput.Server.Phase := TAtlasServerPhase.Starting;
  mStarting := TAtlasSetupChecklist.Evaluate(mInput);
  // ui.setupChecklist aus: nur auf Abruf.
  Assert.AreEqual(Ord(TAtlasSetupStartAction.Skip),
    Ord(TAtlasSetupChecklist.StartAction(False, True, mDuplicate, 0, 1000)));
  // Erster Start: immer.
  Assert.AreEqual(Ord(TAtlasSetupStartAction.Open), Ord(TAtlasSetupChecklist.StartAction(True, True, mGood, 0, 1000)));
  // Alles grün: nicht mehr von selbst.
  Assert.AreEqual(Ord(TAtlasSetupStartAction.Skip), Ord(TAtlasSetupChecklist.StartAction(True, False, mGood, 0, 1000)));
  // Fest gelb: sofort.
  Assert.AreEqual(Ord(TAtlasSetupStartAction.Open),
    Ord(TAtlasSetupChecklist.StartAction(True, False, mDuplicate, 0, 1000)));
  // Nur im Gange: warten, nach der Wartezeit nicht öffnen.
  Assert.AreEqual(Ord(TAtlasSetupStartAction.Wait),
    Ord(TAtlasSetupChecklist.StartAction(True, False, mStarting, 500, 1000)));
  Assert.AreEqual(Ord(TAtlasSetupStartAction.Skip),
    Ord(TAtlasSetupChecklist.StartAction(True, False, mStarting, 1000, 1000)));
  Assert.AreEqual(Ord(TAtlasSetupStartAction.Wait), Ord(TAtlasSetupChecklist.StartAction(True, False, nil, 0, 1000)));
end;

procedure TAtlasSetupChecklistTests.StatusParsesWorkspaces;
var
  mStatus: TAtlasSetupServerStatus;
begin
  mStatus := TAtlasSetupServerStatus.Parse('{"units":42,"workspaces":[{"name":"Kunden","lastIndexMs":120,' +
    '"libraryCacheBytes":2048},{"name":"Export","lastIndexMs":-1,"libraryCacheBytes":0}],"requests":[]}');
  Assert.IsTrue(mStatus.Known);
  Assert.AreEqual(42, mStatus.Units);
  Assert.AreEqual(2, Integer(Length(mStatus.Workspaces)));
  Assert.AreEqual('Kunden', mStatus.Workspaces[0].Name);
  Assert.IsTrue(mStatus.Workspaces[0].Done);
  Assert.AreEqual(Int64(2048), mStatus.Workspaces[0].LibraryCacheBytes);
  Assert.IsFalse(mStatus.Workspaces[1].Done);
  Assert.IsFalse(TAtlasSetupServerStatus.Parse('').Known);
  Assert.IsFalse(TAtlasSetupServerStatus.Parse('kein json').Known);
  Assert.AreEqual(-1, TAtlasSetupServerStatus.Parse('[]').Units);
  Assert.AreEqual('Kunden', TAtlasSetupChecklist.ProjectName('C:\Projekte\Kunden\Kunden.dproj'));
end;

procedure TAtlasSetupChecklistTests.IndexCoverageAnswerGivesMarkdown;
begin
  Assert.AreEqual('# Index-Lücken', TAtlasSetupChecklist.IndexCoverageMarkdown('{"markdown":"# Index-Lücken"}'));
  Assert.AreEqual('', TAtlasSetupChecklist.IndexCoverageMarkdown(''));
  Assert.AreEqual('', TAtlasSetupChecklist.IndexCoverageMarkdown('kaputt'));
  Assert.AreEqual('', TAtlasSetupChecklist.IndexCoverageMarkdown('{"text":"x"}'));
end;

procedure TAtlasSetupChecklistTests.StatusParsesIndexGaps;
var
  mStatus: TAtlasSetupServerStatus;
begin
  mStatus := TAtlasSetupServerStatus.Parse('{"units":42,"workspaces":[],"indexGaps":{"missing":3,"items":[' +
    '{"unit":"Vcl.Forms","reason":"notOnPaths","users":12},{"unit":"ToolsAPI","reason":"compiledOnly","users":4}]}}');
  Assert.IsTrue(mStatus.GapsKnown);
  Assert.AreEqual(3, mStatus.GapCount);
  Assert.AreEqual(2, Integer(Length(mStatus.Gaps)));
  Assert.AreEqual('Vcl.Forms', mStatus.Gaps[0].UnitName);
  Assert.AreEqual('notOnPaths', mStatus.Gaps[0].Reason);
  Assert.AreEqual(12, mStatus.Gaps[0].Users);
  Assert.AreEqual('compiledOnly', mStatus.Gaps[1].Reason);
  // Gemeldet ohne Lücken.
  mStatus := TAtlasSetupServerStatus.Parse('{"units":42,"indexGaps":{"missing":0,"items":[]}}');
  Assert.IsTrue(mStatus.GapsKnown);
  Assert.AreEqual(0, mStatus.GapCount);
  // Älterer Server oder index.coverage aus: der Schlüssel fehlt.
  mStatus := TAtlasSetupServerStatus.Parse('{"units":42,"workspaces":[]}');
  Assert.IsTrue(mStatus.Known);
  Assert.IsFalse(mStatus.GapsKnown);
  // Bleibt beim Kopieren mit dem laufenden Fortschritt erhalten.
  mStatus := TAtlasSetupServerStatus.Parse('{"indexGaps":{"missing":1,"items":[{"unit":"A","reason":"parseError",' +
    '"users":1}]}}');
  Assert.AreEqual(1, mStatus.WithLiveProgress(nil).GapCount);
end;

procedure TAtlasSetupChecklistTests.StatusParsesResolution;
var
  mResolution: TAtlasSetupResolution;
begin
  mResolution := TAtlasSetupServerStatus.Parse('{"units":42,"indexResolution":{"usages":1000,"sure":967,' +
    '"uncertain":3,"unresolved":30,"sharePermille":967,"stale":false}}').Resolution;
  Assert.IsTrue(mResolution.HasOpen);
  Assert.AreEqual(96, mResolution.Percent, 'abgerundet');
  Assert.AreEqual(33, Integer(mResolution.Open));
  // Fast alles eindeutig: nie 100 %, solange etwas offen ist.
  mResolution := TAtlasSetupServerStatus.Parse('{"indexResolution":{"usages":100000,"sure":99999,"uncertain":0,' +
    '"unresolved":1,"sharePermille":999}}').Resolution;
  Assert.AreEqual(99, mResolution.Percent);
  Assert.IsTrue(mResolution.HasOpen);
  Assert.IsFalse(TAtlasSetupServerStatus.Parse('{"indexResolution":{"usages":10,"sure":10,"uncertain":0,' +
    '"unresolved":0,"sharePermille":1000}}').Resolution.HasOpen);
  Assert.IsFalse(TAtlasSetupServerStatus.Parse('{"indexResolution":{"usages":0}}').Resolution.HasOpen);
  Assert.IsFalse(TAtlasSetupServerStatus.Parse('{"units":42}').Resolution.HasOpen);
end;

procedure TAtlasSetupChecklistTests.StatusParsesIndexingPerWorkspace;
var
  mStatus, mLive: TAtlasSetupServerStatus;
  mIndexingOf: TAtlasSetupTokenIndexingFunc;
begin
  mStatus := TAtlasSetupServerStatus.Parse('{"workspaces":[{"name":"Kunden","lastIndexMs":120,' +
    '"progressToken":"atlas-index-1"},{"name":"Lager","lastIndexMs":-1,"progressToken":"atlas-index-1-1",' +
    '"indexing":{"percent":40,"stage":"searchPaths","waiting":true}},{"name":"Alt","lastIndexMs":-1}]}');
  Assert.AreEqual('atlas-index-1', mStatus.Workspaces[0].ProgressToken);
  Assert.IsFalse(mStatus.Workspaces[0].Indexing.Active);
  Assert.IsTrue(mStatus.Workspaces[1].Indexing.Active);
  Assert.AreEqual(40, mStatus.Workspaces[1].Indexing.Percent);
  Assert.AreEqual(Ord(TAtlasSetupIndexStage.SearchPaths), Ord(mStatus.Workspaces[1].Indexing.Stage));
  Assert.IsTrue(mStatus.Workspaces[1].Indexing.Waiting);
  Assert.AreEqual('', mStatus.Workspaces[2].ProgressToken, 'älterer Server');
  Assert.AreEqual(-1, mStatus.Workspaces[2].Indexing.Percent);
  // Live: Lager meldet 62 %, Kunden baut neu auf (10 %); ohne Token bleibt der Status.
  mIndexingOf :=
    function(const AToken: string; out APercent: Integer): Boolean
    begin
      APercent := -1;
      Result := True;
      if AToken = 'atlas-index-1-1' then
      begin
        APercent := 62;
      end
      else if AToken = 'atlas-index-1' then
      begin
        APercent := 10;
      end;
    end;
  mLive := mStatus.WithLiveProgress(mIndexingOf);
  Assert.AreEqual(62, mLive.Workspaces[1].Indexing.Percent);
  Assert.AreEqual(Ord(TAtlasSetupIndexStage.SearchPaths), Ord(mLive.Workspaces[1].Indexing.Stage), 'Stufe bleibt');
  Assert.IsTrue(mLive.Workspaces[0].Indexing.Active);
  Assert.AreEqual(10, mLive.Workspaces[0].Indexing.Percent);
  Assert.AreEqual(40, mStatus.Workspaces[1].Indexing.Percent, 'Original unverändert');
  // Läuft das Token nicht mehr, ist der Aufbau vorbei, auch wenn der Status noch älter ist.
  mIndexingOf :=
    function(const AToken: string; out APercent: Integer): Boolean
    begin
      APercent := -1;
      Result := False;
    end;
  mLive := mStatus.WithLiveProgress(mIndexingOf);
  Assert.IsFalse(mLive.Workspaces[1].Indexing.Active);
  mLive := mStatus.WithLiveProgress(nil);
  Assert.IsTrue(mLive.Workspaces[1].Indexing.Active, 'ohne Meldungen gilt der Status');
end;

procedure TAtlasSetupChecklistTests.IndexShowsStagePerProject;
var
  mInput: TAtlasSetupInput;
  mCheck: TAtlasSetupResult;
  mBuilding: TAtlasSetupWorkspace;
begin
  mInput := GoodInput;
  mBuilding := Workspace('Export', False, 0);
  mBuilding.Indexing.Active := True;
  mBuilding.Indexing.Percent := 18;
  mBuilding.Indexing.Stage := TAtlasSetupIndexStage.Library_;
  mBuilding.Indexing.Waiting := True;
  mInput.Status.Workspaces := [Workspace('Kunden', True, 0), mBuilding];
  mInput.Indexing := True;
  mCheck := TAtlasSetupChecklist.CheckIndex(mInput);
  Assert.AreEqual(Ord(TAtlasSetupProjectState.Done), Ord(mCheck.Projects[0].State));
  Assert.IsFalse(mCheck.Projects[0].Indexing.Active);
  Assert.AreEqual(Ord(TAtlasSetupProjectState.Building), Ord(mCheck.Projects[1].State));
  Assert.AreEqual(18, mCheck.Projects[1].Indexing.Percent);
  Assert.IsTrue(mCheck.Projects[1].Indexing.Waiting);
  Assert.AreEqual(Ord(TAtlasSetupIndexStage.Library_), Ord(mCheck.Projects[1].Indexing.Stage));
  // Neuer Aufbau eines schon fertigen Projekts (Index neu aufbauen): wieder gelb.
  mBuilding.Done := True;
  mInput.Status.Workspaces := [Workspace('Kunden', True, 0), mBuilding];
  mCheck := TAtlasSetupChecklist.CheckIndex(mInput);
  Assert.AreEqual(Ord(TAtlasSetupProjectState.Building), Ord(mCheck.Projects[1].State));
  // Anderer Fortschritt: andere Zeile für die Anzeige.
  mBuilding.Indexing.Percent := 19;
  mInput.Status.Workspaces := [Workspace('Kunden', True, 0), mBuilding];
  Assert.AreNotEqual(mCheck.Key, TAtlasSetupChecklist.CheckIndex(mInput).Key);
  // Projekt ohne Arbeitsbereich: fehlt, ohne Prozent.
  mInput.Projects := ['Kunden', 'Export', 'Neu'];
  mCheck := TAtlasSetupChecklist.CheckIndex(mInput);
  Assert.AreEqual(Ord(TAtlasSetupProjectState.Missing), Ord(mCheck.Projects[2].State));
  Assert.AreEqual(-1, mCheck.Projects[2].Indexing.Percent);
end;

procedure TAtlasSetupChecklistTests.ReportHasLinesAndNoIdentity;
var
  mInput: TAtlasSetupReportInput;
  mReport: string;
begin
  mInput := Default(TAtlasSetupReportInput);
  mInput.Title := 'Atlas-Einrichtung';
  mInput.Summary := '5 von 6 erledigt';
  mInput.AtlasVersion := '0.1.0';
  mInput.IdeVersion := '37.0';
  mInput.Platform := 'Win64';
  mInput.Created := EncodeDate(2026, 10, 15) + EncodeTime(14, 30, 0, 0);
  mInput.Identity := ['marco', 'WS-MARCO'];
  mInput.Lines := [TAtlasSetupReportLine.Create(TAtlasStatusState.Green, 'Server gefunden, Version 0.1.0', False),
    TAtlasSetupReportLine.Create(TAtlasStatusState.Yellow, 'Projektgruppe von marco wird indiziert', False),
    TAtlasSetupReportLine.Create(TAtlasStatusState.Yellow, 'Export: wird aufgebaut', True),
    TAtlasSetupReportLine.Create(TAtlasStatusState.Red, 'Server WS-MARCO fehlt', False)];
  mReport := TAtlasSetupChecklist.Report(mInput);
  Assert.Contains(mReport, 'Atlas-Einrichtung');
  Assert.Contains(mReport, 'Atlas 0.1.0, IDE 37.0, Win64');
  Assert.Contains(mReport, '2026-10-15 14:30');
  Assert.Contains(mReport, '5 von 6 erledigt');
  Assert.Contains(mReport, '[ok] Server gefunden, Version 0.1.0');
  Assert.Contains(mReport, '[!]  Projektgruppe von <benutzer> wird indiziert');
  Assert.Contains(mReport, '       - Export: wird aufgebaut');
  Assert.Contains(mReport, '[x]  Server <benutzer> fehlt');
  Assert.IsFalse(mReport.ToLower.Contains('marco'), 'Benutzer- und Rechnername ersetzt');
end;

type
  TFakeEnvironment = class(TInterfacedObject, IAtlasSetupEnvironment)
  public
    Path: string;
    /// <summary>Mitgelieferter Server ('' = keiner): Ohne Pfad läuft er; ein Pfad daneben ist ein alter Server.
    /// </summary>
    Bundled: string;
    Chosen: string;
    Choose: Boolean;
    Starts: Integer;
    Restarts: Integer;
    Rebuilds: Integer;
    ErrorInsight: Boolean;
    KeysOpened: Integer;
    GapsShown: Integer;
    ResolutionShown: Integer;
    Resolution: TAtlasSetupResolution;
    function Snapshot: TAtlasSetupInput;
    /// <summary>Snapshot als Funktionsreferenz für den Controller. Über eine anonyme Funktion statt
    /// "Create(..., mFake.Snapshot)": FPC trunk ruft eine in eine Funktionsreferenz umgewandelte Methode mit
    /// Record-Ergebnis mit falschem Self auf, der Controller sah dann nie den aktuellen Stand (#3990).</summary>
    function SnapshotFunction: TAtlasSetupSnapshot;
    function ChooseServerPath(out APath: string): Boolean;
    procedure SaveServerPath(const APath: string);
    function StartServer(ARestart: Boolean): Boolean;
    function RebuildIndex: Boolean;
    function SetErrorInsight(AEnabled: Boolean): Boolean;
    procedure OpenKeyConflicts;
    function ShowIndexGaps: Boolean;
    function ShowResolution: Boolean;
  end;

{ TFakeEnvironment }

function TFakeEnvironment.Snapshot: TAtlasSetupInput;
begin
  Result := GoodInput;
  Result.Status.Resolution := Resolution;
  Result.ErrorInsight := ErrorInsight;
  // Ohne gespeicherten Pfad kein Server (außer dem mitgelieferten); mit Pfad läuft er erst nach dem (Neu-)Start.
  Result.ServerFound := (Path <> '') or (Bundled <> '');
  if (Bundled <> '') and (Path <> '') then
  begin
    Result.Server.Version := '0.0.9';
    Result.BundledServerElsewhere := True;
  end;
  if not Result.ServerFound then
  begin
    Result.Server.Phase := TAtlasServerPhase.Failed;
  end
  else if Starts + Restarts = 0 then
  begin
    Result.Server.Phase := TAtlasServerPhase.NotStarted;
  end;
end;

function TFakeEnvironment.SnapshotFunction: TAtlasSetupSnapshot;
begin
  Result :=
    function: TAtlasSetupInput
    begin
      Result := Snapshot;
    end;
end;

function TFakeEnvironment.ChooseServerPath(out APath: string): Boolean;
begin
  APath := Chosen;
  Result := Choose;
end;

procedure TFakeEnvironment.SaveServerPath(const APath: string);
begin
  Path := APath;
end;

function TFakeEnvironment.StartServer(ARestart: Boolean): Boolean;
begin
  if ARestart then
  begin
    Inc(Restarts);
  end
  else
  begin
    Inc(Starts);
  end;
  Result := (Path <> '') or (Bundled <> '');
end;

function TFakeEnvironment.RebuildIndex: Boolean;
begin
  Inc(Rebuilds);
  Result := True;
end;

function TFakeEnvironment.SetErrorInsight(AEnabled: Boolean): Boolean;
begin
  ErrorInsight := AEnabled;
  Result := True;
end;

procedure TFakeEnvironment.OpenKeyConflicts;
begin
  Inc(KeysOpened);
end;

function TFakeEnvironment.ShowIndexGaps: Boolean;
begin
  Inc(GapsShown);
  Result := True;
end;

function TFakeEnvironment.ShowResolution: Boolean;
begin
  Inc(ResolutionShown);
  Result := True;
end;

{ TAtlasSetupControllerTests }

procedure TAtlasSetupControllerTests.ChooseServerPathSavesPathAndTurnsGreen;
var
  mFake: TFakeEnvironment;
  mEnvironment: IAtlasSetupEnvironment;
  mController: TAtlasSetupController;
begin
  mFake := TFakeEnvironment.Create;
  mEnvironment := mFake;
  mFake.Choose := True;
  mFake.Chosen := ' C:\Atlas\AtlasServer.exe ';
  mController := TAtlasSetupController.Create(mEnvironment, mFake.SnapshotFunction());
  try
    mController.Refresh;
    Assert.AreEqual(Ord(TAtlasSetupFinding.ServerMissing), Ord(mController.Results[0].Finding));
    Assert.IsTrue(mController.Apply(mController.Results[0].Fix));
    Assert.AreEqual('C:\Atlas\AtlasServer.exe', mFake.Path, 'Pfad gespeichert');
    Assert.AreEqual(1, mFake.Restarts, 'Mit dem neuen Pfad neu gestartet');
    Assert.AreEqual(Ord(TAtlasSetupFinding.ServerReady), Ord(mController.Results[0].Finding));
    Assert.AreEqual(Ord(TAtlasStatusState.Green), Ord(mController.Results[0].State), 'Prüfung danach grün');
    Assert.IsTrue(mController.Complete);
  finally
    mController.Free;
  end;
end;

procedure TAtlasSetupControllerTests.CancelledChoiceChangesNothing;
var
  mFake: TFakeEnvironment;
  mEnvironment: IAtlasSetupEnvironment;
  mController: TAtlasSetupController;
begin
  mFake := TFakeEnvironment.Create;
  mEnvironment := mFake;
  mFake.Choose := False;
  mFake.Chosen := 'C:\Atlas\AtlasServer.exe';
  mController := TAtlasSetupController.Create(mEnvironment, mFake.SnapshotFunction());
  try
    mController.Refresh;
    Assert.IsFalse(mController.Apply(TAtlasSetupFix.ChooseServerPath));
    Assert.AreEqual('', mFake.Path);
    Assert.AreEqual(0, mFake.Restarts);
    Assert.AreEqual(Ord(TAtlasStatusState.Red), Ord(mController.Results[0].State));
    Assert.IsFalse(mController.Apply(TAtlasSetupFix.Explain), 'Erklären tut nichts in der Umgebung');
  finally
    mController.Free;
  end;
end;

procedure TAtlasSetupControllerTests.UseBundledServerClearsPathAndRestarts;
var
  mFake: TFakeEnvironment;
  mEnvironment: IAtlasSetupEnvironment;
  mController: TAtlasSetupController;
begin
  mFake := TFakeEnvironment.Create;
  mEnvironment := mFake;
  mFake.Path := 'D:\Paket\AtlasServer.exe';
  mFake.Bundled := 'C:\Atlas\AtlasServer.exe';
  mFake.Starts := 1;
  mController := TAtlasSetupController.Create(mEnvironment, mFake.SnapshotFunction());
  try
    mController.Refresh;
    Assert.AreEqual(Ord(TAtlasSetupFinding.ServerVersionCustom), Ord(mController.Results[0].Finding));
    Assert.IsTrue(mController.Apply(mController.Results[0].Fix));
    Assert.AreEqual('', mFake.Path, 'Pfad auf die Vorgabe zurückgesetzt');
    Assert.AreEqual(1, mFake.Restarts, 'Mit dem mitgelieferten Server neu gestartet');
    Assert.AreEqual(Ord(TAtlasSetupFinding.ServerReady), Ord(mController.Results[0].Finding));
  finally
    mController.Free;
  end;
end;

procedure TAtlasSetupControllerTests.FixesCallTheEnvironment;
var
  mFake: TFakeEnvironment;
  mEnvironment: IAtlasSetupEnvironment;
  mController: TAtlasSetupController;
  mDone, mTotal: Integer;
begin
  mFake := TFakeEnvironment.Create;
  mEnvironment := mFake;
  mFake.Path := 'C:\Atlas\AtlasServer.exe';
  mFake.ErrorInsight := True;
  mController := TAtlasSetupController.Create(mEnvironment, mFake.SnapshotFunction());
  try
    mController.Refresh;
    mController.Progress(mDone, mTotal);
    // Grün sind Delphi, Tasten und die beiden Hinweise (Erweiterungen, Indexlücken); offen Server, Index, Cache und
    // Error Insight (doppelt).
    Assert.AreEqual(4, mDone, 'Server nicht gestartet, Index und Cache unbekannt, Error Insight doppelt');
    Assert.IsTrue(mController.Apply(TAtlasSetupFix.StartServer));
    Assert.AreEqual(1, mFake.Starts);
    Assert.IsTrue(mController.Apply(TAtlasSetupFix.DisableErrorInsight));
    Assert.IsFalse(mFake.ErrorInsight);
    Assert.IsTrue(mController.Complete);
    mController.Apply(TAtlasSetupFix.RebuildIndex);
    mController.Apply(TAtlasSetupFix.BuildLibraryCache);
    Assert.AreEqual(2, mFake.Rebuilds);
    mController.Apply(TAtlasSetupFix.OpenKeyConflicts);
    Assert.AreEqual(1, mFake.KeysOpened);
    mController.Apply(TAtlasSetupFix.RestartServer);
    Assert.AreEqual(1, mFake.Restarts);
    mController.Apply(TAtlasSetupFix.EnableErrorInsight);
    Assert.IsTrue(mFake.ErrorInsight);
    Assert.IsTrue(mController.Apply(TAtlasSetupFix.ShowIndexGaps));
    Assert.AreEqual(1, mFake.GapsShown);
    Assert.IsTrue(mController.ShowResolution);
    Assert.AreEqual(1, mFake.ResolutionShown);
  finally
    mController.Free;
  end;
end;

procedure TAtlasSetupControllerTests.ResolutionFollowsTheSnapshot;
var
  mFake: TFakeEnvironment;
  mEnvironment: IAtlasSetupEnvironment;
  mController: TAtlasSetupController;
  mDone, mTotal, mBefore: Integer;
begin
  mFake := TFakeEnvironment.Create;
  mEnvironment := mFake;
  mController := TAtlasSetupController.Create(mEnvironment, mFake.SnapshotFunction());
  try
    Assert.IsFalse(mController.Resolution.HasOpen, 'vor der ersten Prüfung');
    mController.Refresh;
    mController.Progress(mDone, mBefore);
    mFake.Resolution.Usages := 200;
    mFake.Resolution.Open := 50;
    mFake.Resolution.Percent := 75;
    mController.Refresh;
    mController.Progress(mDone, mTotal);
    Assert.AreEqual(75, mController.Resolution.Percent);
    Assert.AreEqual(mBefore, mTotal, 'kein eigener Punkt');
  finally
    mController.Free;
  end;
end;

procedure TAtlasSetupControllerTests.VersionOnlyOnChange;
var
  mFake: TFakeEnvironment;
  mEnvironment: IAtlasSetupEnvironment;
  mController: TAtlasSetupController;
  mVersion: Integer;
begin
  mFake := TFakeEnvironment.Create;
  mEnvironment := mFake;
  mFake.Path := 'C:\Atlas\AtlasServer.exe';
  mController := TAtlasSetupController.Create(mEnvironment, mFake.SnapshotFunction());
  try
    mController.Refresh;
    mVersion := mController.Version;
    mController.Refresh;
    Assert.AreEqual(mVersion, mController.Version, 'Gleicher Stand: keine neue Version');
    mFake.ErrorInsight := True;
    mController.Refresh;
    Assert.AreEqual(mVersion + 1, mController.Version);
  finally
    mController.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSetupChecklistTests);
  TDUnitX.RegisterTestFixture(TAtlasSetupControllerTests);

end.
