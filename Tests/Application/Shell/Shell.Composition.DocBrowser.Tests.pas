unit Shell.Composition.DocBrowser.Tests;

// atlas/docTree, atlas/docPage und atlas/docSearch der Komposition (#2429): Projektdateien aus den Diensten,
// Unit und Pfad bzw. Suchtext aus der Anfrage, unbekannte Seite als null, fehlende Angaben als InvalidParams.
// atlas/docServe (#2430): Adresse der Webseiten, einmal gestartet; ohne Port keine.
// atlas/docTree im Server (TShellDocTree): erst "pending", dann der Baum; nach einer Änderung am Index der alte als
// "stale", bis der neue fertig ist; nach einem Projektwechsel (andere Dateien) kein alter Baum, sondern "pending".

interface

uses
  DUnitX.TestFramework,
  Shell.Composition.Workspaces,
  Shell.Composition.Settings,
  Shell.Composition.AffectedTests;

type
  [TestFixture]
  TShellDocBrowserRequestTests = class
  private
    FRegistry: TShellWorkspaceRegistry;
    FSettings: TShellSettings;
    FServices: TShellAffectedTestsServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Baum über die Projektdateien der Dienste.</summary>
    [Test]
    procedure TreeCoversProjectFiles;
    /// <summary>Baum im Hintergrund: sofort "pending", danach der Baum; nach einer Änderung "stale", dann neu.
    /// </summary>
    [Test]
    procedure TreeInBackgroundPendingThenStale;
    /// <summary>Andere Dateien (anderes Projekt geöffnet): "pending" statt des alten Baums.</summary>
    [Test]
    procedure OtherProjectGivesPendingNotStale;
    /// <summary>Der Baum nennt die Projekte ("projects"), ohne Arbeitsbereich leer.</summary>
    [Test]
    procedure TreeListsProjects;
    /// <summary>Seite zu Unit und Pfad; ohne Pfad die Unit; unbekannt null.</summary>
    [Test]
    procedure PageByUnitAndPath;
    /// <summary>Seite ohne Unit bzw. Suche ohne Text: InvalidParams.</summary>
    [Test]
    procedure MissingFieldsInvalidParams;
    /// <summary>Suche mit Grenze aus der Anfrage.</summary>
    [Test]
    procedure SearchUsesLimit;
    /// <summary>"visibility": "all" zeigt auch private Mitglieder.</summary>
    [Test]
    procedure VisibilityAllShowsPrivate;
    /// <summary>Webseiten: Adresse mit dem Port des Listeners, nur einmal geöffnet.</summary>
    [Test]
    procedure ServeOpensListenerOnce;
    /// <summary>Webseiten ohne Listener bzw. mit belegtem Port: keine Adresse.</summary>
    [Test]
    procedure ServeWithoutPortGivesNoUrl;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Http.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.Impact,
  Editing.Contract.TestUnits,
  Atlas.Common.Logging.Providers.Logger,
  Shell.Composition.DocBrowser;

const
  cFile = 'C:\P\Farben.pas';
  cUnit = '/// <summary>Farben.</summary>'#10'unit Farben;'#10'interface'#10'type'#10'  /// <summary>Eine Farbe.</summary>'#10 +
    '  TFarbe = class'#10'  private'#10'    procedure Geheim;'#10'  public'#10'    procedure Mische;'#10'  end;'#10 +
    'implementation'#10'procedure TFarbe.Geheim;'#10'begin'#10'end;'#10 +
    'procedure TFarbe.Mische;'#10'begin'#10'end;'#10'end.'#10;
  cPort = 47123;

type
  /// <summary>Listener ohne Verbindungen mit festem Port.</summary>
  TIdleListener = class(TInterfacedObject, IHttpListener)
  public
    function Port: Integer;
    function Accept(ATimeoutMs: Integer): IHttpConnection;
  end;

function TIdleListener.Port: Integer;
begin
  Result := cPort;
end;

function TIdleListener.Accept(ATimeoutMs: Integer): IHttpConnection;
begin
  Sleep(1);
  Result := nil;
end;

function ReadUnit(const AFileName: string; out AText: string): Boolean;
begin
  Result := SameText(AFileName, cFile);
  AText := '';
  if Result then
  begin
    AText := cUnit;
  end;
end;

function NoSelection(const AOrigin: string): string;
begin
  Result := '';
end;

function NoActive: string;
begin
  Result := '';
end;

function NoLanguageLevel(const AUri: string): string;
begin
  Result := '';
end;

var
  // Dateien, die ProjectFiles meldet; '' = keine (Projekt gewechselt, noch nicht geladen).
  GFile: string;

function OneFile: TArray<string>;
begin
  Result := nil;
  if GFile <> '' then
  begin
    Result := [GFile];
  end;
end;

function NoContext(const AUri: string; out AProgram: TEditingTestProgram): Boolean;
begin
  AProgram := Default(TEditingTestProgram);
  Result := False;
end;

function DefaultImpact(const AUri: string): TImpactOptions;
begin
  Result := TImpactOptions.Default;
end;

/// <summary>Antwort von AMethod auf AJson als Text; 'error:N' bei EJsonRpcError.</summary>
function Answer(const AServices: TShellAffectedTestsServices; const AMethod, AJson: string): string;
var
  mParams, mResult: TJSONValue;
begin
  mParams := TJSONObject.ParseJSONValue(AJson);
  try
    try
      mResult := TShellDocBrowserRequest.Handle(AServices, AMethod, mParams);
      try
        Result := mResult.ToJSON([]);
      finally
        mResult.Free;
      end;
    except
      on E: EJsonRpcError do
        Result := 'error:' + IntToStr(E.Code);
    end;
  finally
    mParams.Free;
  end;
end;

{ TShellDocBrowserRequestTests }

procedure TShellDocBrowserRequestTests.Setup;
var
  mRegistry: TShellWorkspaceRegistryServices;
begin
  mRegistry := Default(TShellWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := ReadUnit;
  FRegistry := TShellWorkspaceRegistry.Create(mRegistry);
  FSettings := TShellSettings.Create(FRegistry, NoLanguageLevel);
  FServices := Default(TShellAffectedTestsServices);
  FServices.Workspaces := FRegistry;
  FServices.Settings := FSettings;
  FServices.Index := TSymbolIndex.Create;
  FServices.Index.AddUnit(TIndexExtractor.ExtractText(cUnit, cFile, nil));
  FServices.ReadText := ReadUnit;
  GFile := cFile;
  FServices.ProjectFiles := OneFile;
  FServices.TestProgramOf := NoContext;
  FServices.ImpactOptions := DefaultImpact;
end;

procedure TShellDocBrowserRequestTests.TearDown;
begin
  FServices := Default(TShellAffectedTestsServices);
  GFile := '';
  FreeAndNil(FSettings);
  FreeAndNil(FRegistry);
end;

procedure TShellDocBrowserRequestTests.TreeCoversProjectFiles;
begin
  Assert.Contains(Answer(FServices, TShellDocBrowserRequest.cTreeMethod, '{}'),
    '"name":"Farben","file":"C:/P/Farben.pas","total":2,"documented":1');
end;

/// <summary>Antwort von ATree auf AJson als Text.</summary>
function TreeAnswer(ATree: TShellDocTree; const AJson: string): string;
var
  mParams, mResult: TJSONValue;
begin
  mParams := TJSONObject.ParseJSONValue(AJson);
  try
    mResult := ATree.Answer(mParams);
    try
      Result := mResult.ToJSON([]);
    finally
      mResult.Free;
    end;
  finally
    mParams.Free;
  end;
end;

procedure TShellDocBrowserRequestTests.TreeInBackgroundPendingThenStale;
var
  mTree: TShellDocTree;
  mText: string;
begin
  mTree := TShellDocTree.Create(FServices);
  try
    Assert.AreEqual('{"pending":true}', TreeAnswer(mTree, '{}'));
    mTree.WaitIdle;
    mText := TreeAnswer(mTree, '{}');
    Assert.Contains(mText, '"name":"Farben","file":"C:/P/Farben.pas","total":2,"documented":1');
    Assert.IsFalse(Pos('stale', mText) > 0, mText);
    // Neuer Stand des Index: der alte Baum, markiert, bis der neue fertig ist.
    FServices.Index.AddUnit(TIndexExtractor.ExtractText(cUnit, cFile, nil));
    mText := TreeAnswer(mTree, '{}');
    Assert.Contains(mText, '"name":"Farben"');
    Assert.Contains(mText, '"stale":true');
    mTree.WaitIdle;
    Assert.IsFalse(Pos('stale', TreeAnswer(mTree, '{}')) > 0);
  finally
    mTree.Free;
  end;
end;

procedure TShellDocBrowserRequestTests.OtherProjectGivesPendingNotStale;
var
  mTree: TShellDocTree;
begin
  mTree := TShellDocTree.Create(FServices);
  try
    TreeAnswer(mTree, '{}');
    mTree.WaitIdle;
    Assert.Contains(TreeAnswer(mTree, '{}'), '"name":"Farben"');
    GFile := 'C:\Q\Andere.pas';
    Assert.AreEqual('{"pending":true}', TreeAnswer(mTree, '{}'));
    mTree.WaitIdle;
    Assert.IsFalse(Pos('Farben', TreeAnswer(mTree, '{}')) > 0);
  finally
    mTree.Free;
  end;
end;

procedure TShellDocBrowserRequestTests.TreeListsProjects;
begin
  Assert.Contains(Answer(FServices, TShellDocBrowserRequest.cTreeMethod, '{}'), '"projects":[]');
end;

procedure TShellDocBrowserRequestTests.PageByUnitAndPath;
begin
  Assert.Contains(Answer(FServices, TShellDocBrowserRequest.cPageMethod, '{"unit":"Farben","path":"TFarbe"}'),
    'Eine Farbe.');
  Assert.Contains(Answer(FServices, TShellDocBrowserRequest.cPageMethod, '{"unit":"Farben"}'),
    '"kind":"unit","name":"Farben"');
  Assert.AreEqual('null', Answer(FServices, TShellDocBrowserRequest.cPageMethod, '{"unit":"Blau"}'));
end;

procedure TShellDocBrowserRequestTests.MissingFieldsInvalidParams;
var
  mInvalid: string;
begin
  mInvalid := 'error:' + IntToStr(TJsonRpcErrorCode.cInvalidParams);
  Assert.AreEqual(mInvalid, Answer(FServices, TShellDocBrowserRequest.cPageMethod, '{}'));
  Assert.AreEqual(mInvalid, Answer(FServices, TShellDocBrowserRequest.cSearchMethod, '{}'));
end;

procedure TShellDocBrowserRequestTests.SearchUsesLimit;
var
  mText: string;
begin
  mText := Answer(FServices, TShellDocBrowserRequest.cSearchMethod, '{"query":"f","limit":1}');
  Assert.Contains(mText, '"name":"TFarbe"');
  Assert.Contains(mText, '"more":false');
end;

procedure TShellDocBrowserRequestTests.VisibilityAllShowsPrivate;
var
  mText: string;
begin
  mText := Answer(FServices, TShellDocBrowserRequest.cPageMethod, '{"unit":"Farben","path":"TFarbe"}');
  Assert.IsFalse(Pos('Geheim', mText) > 0, mText);
  mText := Answer(FServices, TShellDocBrowserRequest.cPageMethod,
    '{"unit":"Farben","path":"TFarbe","visibility":"all"}');
  Assert.Contains(mText, '{"name":"Geheim","kind":"procedure"');
  Assert.Contains(mText, '"visibility":"private"');
end;

procedure TShellDocBrowserRequestTests.ServeOpensListenerOnce;
var
  mServer: TShellDocServer;
  mOpened: Integer;
  mFactory: THttpListenerFactory;
begin
  mOpened := 0;
  mFactory :=
    function(APort: Integer): IHttpListener
    begin
      Inc(mOpened);
      Result := TIdleListener.Create;
    end;
  mServer := TShellDocServer.Create(FServices, mFactory, nil);
  try
    Assert.AreEqual('http://127.0.0.1:47123/', mServer.Url);
    Assert.AreEqual('http://127.0.0.1:47123/', mServer.Url);
    Assert.AreEqual(1, mOpened);
  finally
    mServer.Free;
  end;
end;

procedure TShellDocBrowserRequestTests.ServeWithoutPortGivesNoUrl;
var
  mServer: TShellDocServer;
  mFactory: THttpListenerFactory;
begin
  mServer := TShellDocServer.Create(FServices, nil, nil);
  try
    Assert.AreEqual('', mServer.Url);
  finally
    mServer.Free;
  end;
  mFactory :=
    function(APort: Integer): IHttpListener
    begin
      raise EHttpListenError.Create('belegt');
    end;
  mServer := TShellDocServer.Create(FServices, mFactory, nil);
  try
    Assert.AreEqual('', mServer.Url);
  finally
    mServer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellDocBrowserRequestTests);

end.
