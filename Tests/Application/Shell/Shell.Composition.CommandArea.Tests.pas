unit Shell.Composition.CommandArea.Tests;

// Teilwurzel Befehle auf Kern, Editor und den Teilwurzeln Code und Analyse ohne Ordner: Die Teile bestehen ab dem
// Anlegen, workspace/executeCommand ist am Verteiler, und die Befehle der Teile stehen in der Befehlsliste.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Shell.Composition.Core,
  Shell.Composition.Editing,
  Shell.Composition.CodeArea,
  Shell.Composition.AnalysisArea,
  Shell.Composition.CommandArea;

type
  [TestFixture]
  TShellCommandAreaTests = class
  private
    FDocuments: IDocumentStore;
    FDispatcher: TJsonRpcDispatcher;
    FCore: TShellCore;
    FEditing: TShellEditing;
    FCode: TShellCodeArea;
    FAnalysis: TShellAnalysisArea;
    FArea: TShellCommandArea;
    procedure CreateAreas;
    function CommandList: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Befehlsliste, Status, Befehle am Server und am Editor und die Unit-Suche bestehen ab dem
    /// Anlegen.</summary>
    [Test]
    procedure PartsExist;
    /// <summary>workspace/executeCommand ist am Verteiler angemeldet.</summary>
    [Test]
    procedure ExecuteCommandAttached;
    /// <summary>Befehle am Server und die Berichte der Analysen stehen in der Befehlsliste.</summary>
    [Test]
    procedure CommandsOfPartsListed;
    /// <summary>atlas.server.indexCoverage nennt den Namensindex der Bibliothek (#4020) des ausgewählten Projekts, wie
    /// ihn die Symbolsuche benutzt, nicht den des ersten.</summary>
    [Test]
    procedure IndexCoverageFollowsTheSelectedProject;
    /// <summary>Ändert ein Befehl ein offenes Dokument mit Merge-Konflikt, lehnt ihn die Befehlsliste ab.</summary>
    [Test]
    procedure CommandsRefuseConflictedDocuments;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.JsonRpc.ApplyEdit,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.StreamTransport,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Lsp.Adapters.Commands,
  Lsp.Adapters.Metrics,
  Core.Workspace,
  Core.Workspace.Setup,
  Shell.Composition.Platform,
  Shell.Composition.Status,
  Shell.Composition.ServerCommands;

const
  /// <summary>Ausgewähltes Projekt der Herkunft cOrigin.</summary>
  cSelectedProject = 'C:\P\Zwei.dproj';
  cOrigin = 'gruppe';

function NoIndex: ISymbolIndex;
begin
  Result := nil;
end;

/// <summary>cSelectedProject für cOrigin, sonst keine Auswahl.</summary>
function SelectionOf(const AOrigin: string): string;
begin
  Result := '';
  if AOrigin = cOrigin then
  begin
    Result := cSelectedProject;
  end;
end;

function NoActive: string;
begin
  Result := '';
end;

{ TShellCommandAreaTests }

procedure TShellCommandAreaTests.CreateAreas;
var
  mLogger: ILogger;
  mCode: TShellCodeAreaServices;
  mAnalysis: TShellAnalysisAreaServices;
  mServices: TShellCommandAreaServices;
begin
  mLogger := TLogger.Create;
  mCode := Default(TShellCodeAreaServices);
  mCode.Logger := mLogger;
  mCode.Dispatcher := FDispatcher;
  mCode.Documents := FDocuments;
  mCode.Editing := FEditing;
  FCode := TShellCodeArea.Create(FCore, mCode);
  mAnalysis := Default(TShellAnalysisAreaServices);
  mAnalysis.Logger := mLogger;
  mAnalysis.Dispatcher := FDispatcher;
  mAnalysis.Documents := FDocuments;
  FAnalysis := TShellAnalysisArea.Create(FCore, mAnalysis);
  mServices := Default(TShellCommandAreaServices);
  mServices.Logger := mLogger;
  mServices.Dispatcher := FDispatcher;
  mServices.Editor.Documents := FDocuments;
  mServices.Status.Index := TSymbolIndex.Create;
  mServices.Status.ActiveProject := NoActive;
  FArea := TShellCommandArea.Create(FCore, FCode, FAnalysis, FEditing, mServices);
end;

function TShellCommandAreaTests.CommandList: string;
var
  mCapability: TJSONObject;
begin
  mCapability := FArea.Commands.Capability;
  try
    Result := mCapability.ToJSON;
  finally
    mCapability.Free;
  end;
end;

procedure TShellCommandAreaTests.Setup;
var
  mCoreServices: TShellCoreServices;
  mEditing: TShellEditingServices;
begin
  FDocuments := TDocumentStore.Create;
  FDispatcher := TJsonRpcDispatcher.Create;
  mCoreServices := Default(TShellCoreServices);
  mCoreServices.Logger := TLogger.Create;
  mCoreServices.Documents := FDocuments;
  mCoreServices.Index := NoIndex;
  mCoreServices.SelectedProject := SelectionOf;
  mCoreServices.ActiveProject := NoActive;
  FCore := TShellCore.Create(mCoreServices);
  mEditing := Default(TShellEditingServices);
  mEditing.Documents := FDocuments;
  FEditing := TShellEditing.Create(mEditing);
  CreateAreas;
end;

procedure TShellCommandAreaTests.TearDown;
begin
  FreeAndNil(FArea);
  FreeAndNil(FAnalysis);
  FreeAndNil(FCode);
  FreeAndNil(FEditing);
  FCore.FreeWorkspaces;
  FreeAndNil(FCore);
  FreeAndNil(FDispatcher);
  FDocuments := nil;
end;

procedure TShellCommandAreaTests.PartsExist;
begin
  Assert.IsNotNull(FArea.Commands);
  Assert.IsNotNull(FArea.StatusReports);
  Assert.IsNotNull(FArea.ServerCommands);
  Assert.IsNotNull(FArea.EditorCommands);
  Assert.IsNotNull(FArea.UnitSearch);
end;

procedure TShellCommandAreaTests.ExecuteCommandAttached;
var
  mMethod: string;
  mFound: Boolean;
begin
  mFound := False;
  for mMethod in FDispatcher.Methods do
  begin
    if mMethod = TLspCommands.cMethod then
    begin
      mFound := True;
    end;
  end;
  Assert.IsTrue(mFound, TLspCommands.cMethod);
end;

procedure TShellCommandAreaTests.CommandsOfPartsListed;
var
  mText: string;
begin
  mText := CommandList;
  Assert.IsTrue(Pos('"' + TShellServerCommands.cCompileCommand + '"', mText) > 0, TShellServerCommands.cCompileCommand);
  Assert.IsTrue(Pos('"' + TLspMetrics.cCommand + '"', mText) > 0, TLspMetrics.cCommand);
end;

/// <summary>Arbeitsbereich ohne Ordner zum Projekt AProjectFile der Herkunft cOrigin mit den
/// Editor-Einstellungen ASettings.</summary>
function NewWorkspace(const AProjectFile, ASettings: string): TCoreWorkspace;
begin
  Result := TCoreWorkspace.Create('', 'Ordner', TCoreWorkspaceServices.Create(TDocumentStore.Create,
    TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create, TSymbolIndex.Create,
    'atlas-test-index', TShellPlatformAdapters.WorkspaceFactories));
  Result.Setup.ProjectFile := AProjectFile;
  Result.Setup.Origin := cOrigin;
  Result.Configuration.SetEditorSettings(ASettings);
end;

procedure TShellCommandAreaTests.IndexCoverageFollowsTheSelectedProject;
var
  mAnswer: TJSONValue;
  mText: string;
begin
  FCore.Workspaces.Add(NewWorkspace('C:\P\Eins.dproj', ''));
  FCore.Workspaces.Add(NewWorkspace(cSelectedProject, '{"index": {"libraryNames": false}}'));
  mAnswer := FArea.Commands.Execute(TShellStatusReports.cIndexCoverageCommand, nil);
  try
    mText := mAnswer.ToJSON([]);
  finally
    mAnswer.Free;
  end;
  Assert.IsTrue(Pos('index.libraryNames', mText) > 0, mText);
end;

procedure TShellCommandAreaTests.CommandsRefuseConflictedDocuments;
const
  cFile = 'C:\P\Konflikt.pas';
var
  mUri, mReason: string;
begin
  mUri := TDocumentUris.FromPath(cFile);
  FDocuments.Open(mUri, 'delphi', 1, 'unit Konflikt;'#10'<<<<<<< HEAD'#10'======='#10'>>>>>>> x'#10'end.');
  FArea.Commands.Register('atlas.server.probe',
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := TJSONObject.Create.AddPair('edit', TApplyEdit.TextEdits(cFile, [TTextEdit.Create(
        TTextRange.Create(0, 0, 0, 0), 'x')]));
    end);
  mReason := '';
  try
    FArea.Commands.Execute('atlas.server.probe', nil).Free;
  except
    on E: EJsonRpcError do
    begin
      mReason := E.Message;
    end;
  end;
  Assert.Contains(mReason, 'Konflikt.pas');
end;

initialization
  TDUnitX.RegisterTestFixture(TShellCommandAreaTests);

end.
