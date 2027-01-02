unit Shell.Composition.AnalysisArea.Tests;

// Teilwurzel Analyse auf einem Kern ohne Ordner: Die Teile bestehen ab dem Anlegen, die betroffenen Tests sind am
// Verteiler, und die Optionen der Auswirkungsanalyse folgen Einstellungen und Zeitlimit.

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Shell.Composition.Core,
  Shell.Composition.AnalysisArea;

type
  [TestFixture]
  TShellAnalysisAreaTests = class
  private
    FDocuments: IDocumentStore;
    FDispatcher: TJsonRpcDispatcher;
    FCore: TShellCore;
    FArea: TShellAnalysisArea;
    FFolder: string;
    /// <summary>Lädt den Arbeitsbereich AName unter FFolder mit der atlas.json AConfig; Ergebnis ist die Projektdatei
    /// darin.</summary>
    function AddWorkspace(const AName, AConfig: string): string;
    /// <summary>Antwort des Suchbefehls ACommand oder der Prüfung der Änderungen auf das Argument ARequest, das dem
    /// Befehl gehört, als JSON-Text.</summary>
    function Ask(const ACommand: string; ARequest: TJSONObject): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Analysen, Übersichten und Baselines bestehen ab dem Anlegen.</summary>
    [Test]
    procedure PartsExist;
    /// <summary>Die betroffenen Tests sind am Verteiler angemeldet.</summary>
    [Test]
    procedure AffectedTestsAttached;
    /// <summary>Tiefe aus den Einstellungen, vier Fünftel des Zeitlimits, ohne Testunit keine Tests.</summary>
    [Test]
    procedure ImpactOptionsFollowSettings;
    /// <summary>Projektgruppe: atlas.server.coChange nimmt die Regeln aus der atlas.json des gefragten Projekts und
    /// fragt die Versionsverwaltung; außerhalb einer Arbeitskopie steht der Grund in der Antwort (#3921).</summary>
    [Test]
    procedure CoChangeUsesTheProjectOfTheGroup;
    /// <summary>Optionen einer Prüfregel kommen aus der atlas.json des gefragten Projekts (#4320).</summary>
    [Test]
    procedure RuleOptionsUseTheProjectOfTheGroup;
    /// <summary>Projektgruppe: Pflichtdateien (deployment.required) kommen aus der atlas.json des gefragten Projekts.
    /// </summary>
    [Test]
    procedure RequiredFilesUseTheProjectOfTheGroup;
    /// <summary>atlas.server.checkChanges ist angeschlossen (#2585): Ohne Arbeitsbereich lädt kein Index, und
    /// außerhalb einer Arbeitskopie steht der Grund in der Antwort.</summary>
    [Test]
    procedure ChangesCheckAnswers;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.JsonRpc.Providers.StreamTransport,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Semantics.Navigation.Settings,
  Editing.Contract.TestUnits,
  Atlas.Common.Testing.AffectedTests,
  Atlas.Tests.TempFolder,
  Core.Workspace,
  Core.Workspace.Setup,
  Lsp.Adapters.ChangesCheck,
  Lsp.Adapters.CoChange,
  Lsp.Adapters.Commands,
  Lsp.Adapters.LoadedLibraries,
  Lsp.Adapters.RuleOptions,
  Shell.Composition.Platform;

const
  cTimeout = 10000;

function NoIndex: ISymbolIndex;
begin
  Result := nil;
end;

function NoSelection(const AOrigin: string): string;
begin
  Result := '';
end;

function NoActive: string;
begin
  Result := '';
end;

function NoTestUnit(const AUri: string; out AProgram: TEditingTestProgram): Boolean;
begin
  AProgram := Default(TEditingTestProgram);
  Result := False;
end;

function FixedTimeout: Cardinal;
begin
  Result := cTimeout;
end;

{ TShellAnalysisAreaTests }

function TShellAnalysisAreaTests.AddWorkspace(const AName, AConfig: string): string;
var
  mRoot: string;
  mWorkspace: TCoreWorkspace;
begin
  mRoot := TPath.Combine(FFolder, AName);
  TDirectory.CreateDirectory(mRoot);
  TFile.WriteAllText(TPath.Combine(mRoot, 'atlas.json'), AConfig);
  mWorkspace := TCoreWorkspace.Create(mRoot, AName, TCoreWorkspaceServices.Create(FDocuments,
    TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create, TSymbolIndex.Create,
    'atlas-test-index', TShellPlatformAdapters.WorkspaceFactories(nil)));
  FCore.Workspaces.Add(mWorkspace);
  mWorkspace.Configuration.LoadWorkspace(mRoot);
  Result := TPath.Combine(mRoot, AName + '.dproj');
end;

function TShellAnalysisAreaTests.Ask(const ACommand: string; ARequest: TJSONObject): string;
var
  mCommands: TLspCommands;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  mArguments := TJSONArray.Create;
  mArguments.Add(ARequest);
  mCommands := TLspCommands.Create;
  try
    FArea.Search.RegisterCommands(mCommands);
    FArea.ChangesCheck.RegisterCommand(mCommands);
    mAnswer := mCommands.Execute(ACommand, mArguments);
    try
      Result := mAnswer.ToJSON([]);
    finally
      mAnswer.Free;
    end;
  finally
    mCommands.Free;
    mArguments.Free;
  end;
end;

procedure TShellAnalysisAreaTests.Setup;
var
  mCoreServices: TShellCoreServices;
  mServices: TShellAnalysisAreaServices;
begin
  FDocuments := TDocumentStore.Create;
  FDispatcher := TJsonRpcDispatcher.Create;
  mCoreServices := Default(TShellCoreServices);
  mCoreServices.Logger := TLogger.Create;
  mCoreServices.Documents := FDocuments;
  mCoreServices.Index := NoIndex;
  mCoreServices.SelectedProject := NoSelection;
  mCoreServices.ActiveProject := NoActive;
  FCore := TShellCore.Create(mCoreServices);
  mServices := Default(TShellAnalysisAreaServices);
  mServices.Logger := mCoreServices.Logger;
  mServices.Dispatcher := FDispatcher;
  mServices.Documents := FDocuments;
  mServices.TestProgramOf := NoTestUnit;
  mServices.RequestTimeout := FixedTimeout;
  FArea := TShellAnalysisArea.Create(FCore, mServices);
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-area-' + TGUID.NewGuid.ToString);
end;

procedure TShellAnalysisAreaTests.TearDown;
begin
  FreeAndNil(FArea);
  FCore.FreeWorkspaces;
  FreeAndNil(FCore);
  FreeAndNil(FDispatcher);
  FDocuments := nil;
  TTestTempFolder.Remove(FFolder);
end;

procedure TShellAnalysisAreaTests.PartsExist;
begin
  Assert.IsNotNull(FArea.Analysis);
  Assert.IsNotNull(FArea.Overviews);
  Assert.IsNotNull(FArea.Baselines);
  Assert.IsNotNull(FArea.ChangesCheck);
end;

procedure TShellAnalysisAreaTests.AffectedTestsAttached;
var
  mMethod: string;
  mFound: Boolean;
begin
  mFound := False;
  for mMethod in FDispatcher.Methods do
  begin
    if mMethod = TAffectedTests.cMethod then
    begin
      mFound := True;
    end;
  end;
  Assert.IsTrue(mFound, TAffectedTests.cMethod);
end;

procedure TShellAnalysisAreaTests.ImpactOptionsFollowSettings;
var
  mOptions: TImpactOptions;
begin
  mOptions := FArea.ImpactOptionsFor('file:///C:/Projekt/Offen.pas');
  Assert.AreEqual(TNavigationSettings.From(FCore.Settings.SettingsFor('file:///C:/Projekt/Offen.pas')).ImpactDepth,
    mOptions.Depth);
  Assert.AreEqual(cTimeout div 5 * 4, mOptions.TimeoutMs);
  Assert.AreEqual(0, Integer(Length(mOptions.Tests.Units)));
end;

procedure TShellAnalysisAreaTests.CoChangeUsesTheProjectOfTheGroup;
var
  mFirst, mSecond: string;
begin
  mFirst := AddWorkspace('Eins', '{}');
  mSecond := AddWorkspace('Zwei', '{"coChange": [{"when": "README.md", "then": ["README_DE.md"]}]}');
  Assert.AreEqual('{"files":[]}', Ask(TLspCoChange.cCommand, TJSONObject.Create.AddPair('project', mFirst)),
    'ohne Regeln keine Frage');
  Assert.Contains(Ask(TLspCoChange.cCommand, TJSONObject.Create.AddPair('project', mSecond)), '"rules":true,"note"',
    'mit Regeln steht der Grund da');
end;

procedure TShellAnalysisAreaTests.RuleOptionsUseTheProjectOfTheGroup;
var
  mFirst, mSecond: string;
begin
  mFirst := AddWorkspace('Eins', '{}');
  mSecond := AddWorkspace('Zwei', '{"rules": {"release-build-events": {"ignore": ["PostBuildEvent"]}}}');
  Assert.AreEqual('{"options":{}}', Ask(TLspRuleOptions.cCommand, TJSONObject.Create.AddPair('project',
    mFirst).AddPair('rule', 'release-build-events')));
  Assert.Contains(Ask(TLspRuleOptions.cCommand, TJSONObject.Create.AddPair('project', mSecond).AddPair('rule',
    'release-build-events')), '"ignore":["PostBuildEvent"]');
end;

procedure TShellAnalysisAreaTests.RequiredFilesUseTheProjectOfTheGroup;
var
  mFirst, mSecond: string;
begin
  mFirst := AddWorkspace('Eins', '{}');
  mSecond := AddWorkspace('Zwei', '{"deployment": {"required": {"Win32": ["app.ini"]}}}');
  Assert.Contains(Ask(TLspLoadedLibraries.cCommand, TJSONObject.Create.AddPair('platform', 'Win32').AddPair('project',
    mFirst)), '"required":[]');
  Assert.Contains(Ask(TLspLoadedLibraries.cCommand, TJSONObject.Create.AddPair('platform', 'Win32').AddPair('project',
    mSecond)), '"required":["app.ini"]');
end;

procedure TShellAnalysisAreaTests.ChangesCheckAnswers;
begin
  Assert.Contains(Ask(TLspChangesCheck.cCommand, TJSONObject.Create.AddPair('folder', FFolder)),
    '"error":"noWorkingCopy"');
end;

initialization
  TDUnitX.RegisterTestFixture(TShellAnalysisAreaTests);

end.
