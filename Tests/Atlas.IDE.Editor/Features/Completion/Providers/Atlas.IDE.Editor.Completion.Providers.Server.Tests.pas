unit Atlas.IDE.Editor.Completion.Providers.Server.Tests;

// Quelle Server der Vervollständigung (#408) über ihren Vertrag, mit einer gefälschten Sitzung statt des Servers:
// Anfrage und Antwort von textDocument/completion, gekürzte Liste, Schalter für Code-Vorlagen, Fehler des Servers
// und Details über completionItem/resolve. Die Übersetzung einzelner Einträge prüft Atlas.IDE.Editor.Completion.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasServerProviderTests = class
  public
    [Test]
    procedure AsksServerAtCaret;
    /// <summary>Nur wegen der Sichtbarkeit fehlende Mitglieder (#2108) kommen hinter den Einträgen dazu.</summary>
    [Test]
    procedure AddsHiddenMembersBehindItems;
    /// <summary>completion.snippets aus (#51): Code-Vorlagen des Servers fallen weg, Postfix-Vorlagen bleiben.</summary>
    [Test]
    procedure SnippetsOffDropsServerSnippets;
    [Test]
    procedure WithoutFileAsksNothing;
    /// <summary>Ein Fehler des Servers lässt die Liste leer und zählt nicht als Fehler der Quelle.</summary>
    [Test]
    procedure ServerErrorLeavesListEmpty;
    /// <summary>Das Diagnoselog nennt die Dauer der Antwort (#647).</summary>
    [Test]
    procedure LogsAnswerTime;
    [Test]
    procedure ResolveAsksServerForDetails;
    [Test]
    procedure ResolveNeedsDataAndSession;
    [Test]
    procedure NamedAfterServer;
  end;

  /// <summary>Die Liste aus mehreren Quellen (TAtlasCompletionProviders) mit der Quelle Server: gekürzte Liste und
  /// Hinweis bei unvollständigem Code kommen durch, eine Quelle mit Fehler oder ohne Antwort hält die anderen nicht
  /// auf (#493).</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasCompositeServerTests = class
  private
    FFolder: string;
    FOldFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PassesIncompleteAndSyntaxNotice;
    [Test]
    procedure FailingSourceKeepsTheOthers;
    [Test]
    procedure HangingSourceIsAbandonedAndSkipped;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.IOUtils,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Editor.Completion.Providers.Composite,
  Atlas.Tests.FixedCompletion,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Completion.Providers.Server,
  Atlas.IDE.Editor.Completion.TestSupport,
  Atlas.Tests.LspSessionFake,
  Atlas.Tests.Wait;

const
  // Antwort mit einer Methode, einer Code-Vorlage, einer Postfix-Vorlage und einem verborgenen Mitglied.
  cReply = '"result":{"isIncomplete":true,"items":[' +
    '{"label":"Add","kind":2,"detail":"function Add(const S: string): Integer"},' +
    '{"label":"tryf","kind":15,"insertTextFormat":2,"insertText":"try\n  $0\nfinally\nend;"},' +
    '{"label":"ifn","kind":15,"insertTextFormat":2,"insertText":"if $0 = nil then","data":{"action":"postfix"}}' +
    '],"hiddenMembers":{"items":[{"name":"FCount","kind":5,"visibility":"private","container":"TList"}]}}';

/// <summary>Quelle über ASession (nil: kein Server).</summary>
function ServerProvider(ASession: TLspSession): TAtlasServerCompletionProvider;
begin
  Result := TAtlasServerCompletionProvider.Create(
    function: TLspSession
    begin
      Result := ASession;
    end, 1000);
end;

/// <summary>Schreibmarke hinter "List." in Zeile 2, Spalte 7 von C:\P\A.pas.</summary>
function CaretContext: TAtlasContext;
begin
  Result := Default(TAtlasContext);
  Result.FileName := 'C:\P\A.pas';
  Result.Text := 'unit A;'#13#10'begin'#13#10'  List.'#13#10'end.';
  Result.Line := 2;
  Result.Character := 7;
  Result.Kind := TAtlasContextKind.MemberAccess;
end;

{ TAtlasServerProviderTests }

procedure TAtlasServerProviderTests.AsksServerAtCaret;
var
  mFake: TAtlasLspSessionFake;
  mProvider: IAtlasCompletionProvider;
  mSent: TJSONObject;
begin
  mFake := TAtlasLspSessionFake.Create(cReply);
  try
    mProvider := ServerProvider(mFake.Session);
    Assert.AreEqual('Add,FCount,ifn,tryf', QueryNames(mProvider, CaretContext));
    mProvider := nil;
    mSent := TJSONObject.ParseJSONValue(mFake.Sent) as TJSONObject;
    try
      Assert.AreEqual('textDocument/completion', mSent.GetValue<string>('method'));
      Assert.AreEqual(2, mSent.GetValue<Integer>('params.position.line'));
      Assert.AreEqual(7, mSent.GetValue<Integer>('params.position.character'));
      Assert.IsNull(mSent.GetValue('params.context'), 'ohne Auslösezeichen kein CompletionContext');
    finally
      mSent.Free;
    end;
  finally
    mFake.Free;
  end;
end;

procedure TAtlasServerProviderTests.AddsHiddenMembersBehindItems;
var
  mFake: TAtlasLspSessionFake;
  mProvider: IAtlasCompletionProvider;
  mContext: TAtlasContext;
  mSent: TJSONObject;
begin
  mFake := TAtlasLspSessionFake.Create(
    '"result":{"items":[],"hiddenMembers":{"items":[{"name":"FCount","kind":5,"visibility":"private"}]}}');
  try
    mProvider := ServerProvider(mFake.Session);
    mContext := CaretContext;
    mContext.Trigger := '.';
    Assert.AreEqual('FCount', QueryNames(mProvider, mContext));
    mProvider := nil;
    mSent := TJSONObject.ParseJSONValue(mFake.Sent) as TJSONObject;
    try
      Assert.AreEqual('.', mSent.GetValue<string>('params.context.triggerCharacter'));
    finally
      mSent.Free;
    end;
  finally
    mFake.Free;
  end;
end;

procedure TAtlasServerProviderTests.SnippetsOffDropsServerSnippets;
var
  mFake: TAtlasLspSessionFake;
  mServer: TAtlasServerCompletionProvider;
  mProvider: IAtlasCompletionProvider;
begin
  mFake := TAtlasLspSessionFake.Create(cReply);
  try
    mServer := ServerProvider(mFake.Session);
    mProvider := mServer;
    Assert.IsTrue(mServer.Snippets, 'Vorgabe an');
    mServer.Snippets := False;
    Assert.AreEqual('Add,FCount,ifn', QueryNames(mProvider, CaretContext));
    mProvider := nil;
  finally
    mFake.Free;
  end;
end;

procedure TAtlasServerProviderTests.WithoutFileAsksNothing;
var
  mFake: TAtlasLspSessionFake;
  mProvider: IAtlasCompletionProvider;
  mContext: TAtlasContext;
begin
  mFake := TAtlasLspSessionFake.Create(cReply);
  try
    mProvider := ServerProvider(mFake.Session);
    mContext := CaretContext;
    mContext.FileName := '';
    Assert.AreEqual('', QueryNames(mProvider, mContext));
    mProvider := nil;
    Assert.AreEqual('', mFake.Sent, 'keine Anfrage');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasServerProviderTests.ServerErrorLeavesListEmpty;
var
  mFake: TAtlasLspSessionFake;
  mProvider: IAtlasCompletionProvider;
begin
  mFake := TAtlasLspSessionFake.Create('"error":{"code":-32603,"message":"kaputt"}');
  try
    mProvider := ServerProvider(mFake.Session);
    Assert.AreEqual('', QueryNames(mProvider, CaretContext));
    mProvider := nil;
  finally
    mFake.Free;
  end;
end;

procedure TAtlasServerProviderTests.LogsAnswerTime;
var
  mFake: TAtlasLspSessionFake;
  mServer: TAtlasServerCompletionProvider;
  mProvider: IAtlasCompletionProvider;
  mLogged: string;
begin
  mFake := TAtlasLspSessionFake.Create('"result":null');
  try
    mServer := ServerProvider(mFake.Session);
    mProvider := mServer;
    mLogged := '';
    mServer.OnLog :=
      procedure(const AMessage: string)
      begin
        mLogged := mLogged + AMessage;
      end;
    Assert.AreEqual('', QueryNames(mProvider, CaretContext), 'null: keine Einträge');
    mProvider := nil;
    Assert.Contains(mLogged, ' ms');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasServerProviderTests.ResolveAsksServerForDetails;
var
  mFake: TAtlasLspSessionFake;
  mServer: TAtlasServerCompletionProvider;
  mProvider: IAtlasCompletionProvider;
  mItem: TAtlasCompletionItem;
  mDetails: TAtlasItemDetails;
  mCalled: Boolean;
begin
  mFake := TAtlasLspSessionFake.Create(
    '"result":{"data":{"atlas":{"declaration":"function Add: Integer","summary":"Zählt."}}}');
  try
    mServer := ServerProvider(mFake.Session);
    mProvider := mServer;
    mItem := Default(TAtlasCompletionItem);
    mItem.Name := 'Add';
    mItem.ResolveData := '{"id":7}';
    mItem.Lossy := 'Int64';
    mItem.ExpectedType := 'Integer';
    mCalled := False;
    Assert.IsTrue((mProvider as IAtlasCompletionResolver).Resolve(mItem,
      procedure(const ADetails: TAtlasItemDetails)
      begin
        mDetails := ADetails;
        mCalled := True;
      end));
    Assert.IsTrue(TTestWait.Synchronized(
      function: Boolean
      begin
        Result := mCalled;
      end), 'Rückruf kam nicht');
    mServer.Shutdown;
    mProvider := nil;
    Assert.AreEqual('function Add: Integer', mDetails.Declaration);
    Assert.AreEqual('Zählt.', mDetails.Summary);
    // Was der Eintrag selbst weiß, kommt dazu.
    Assert.AreEqual('Int64', mDetails.LossyFrom);
    Assert.AreEqual('Integer', mDetails.LossyTo);
    Assert.Contains(mFake.Sent, 'completionItem/resolve');
    Assert.Contains(mFake.Sent, '"id":7');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasServerProviderTests.ResolveNeedsDataAndSession;
var
  mFake: TAtlasLspSessionFake;
  mProvider: IAtlasCompletionProvider;
  mItem: TAtlasCompletionItem;
  mCallback: TAtlasDetailsCallback;
begin
  mItem := Default(TAtlasCompletionItem);
  mItem.Name := 'Add';
  mCallback :=
    procedure(const ADetails: TAtlasItemDetails)
    begin
    end;
  mFake := TAtlasLspSessionFake.Create('"result":null');
  try
    mProvider := ServerProvider(mFake.Session);
    Assert.IsFalse((mProvider as IAtlasCompletionResolver).Resolve(mItem, mCallback), 'ohne Daten');
    mProvider := nil;
    Assert.AreEqual('', mFake.Sent);
  finally
    mFake.Free;
  end;
  mItem.ResolveData := '{"id":7}';
  mProvider := ServerProvider(nil);
  Assert.IsFalse((mProvider as IAtlasCompletionResolver).Resolve(mItem, mCallback), 'ohne Server');
end;

procedure TAtlasServerProviderTests.NamedAfterServer;
var
  mProvider: IAtlasCompletionProvider;
begin
  mProvider := ServerProvider(nil);
  Assert.AreEqual(TAtlasServerCompletionProvider.ProviderTitle, (mProvider as IAtlasNamedProvider).ProviderName);
  Assert.AreNotEqual('', TAtlasServerCompletionProvider.ProviderTitle);
end;

type
  /// <summary>Quelle, deren Query eine Ausnahme auslöst.</summary>
  TFailingSource = class(TInterfacedObject, IAtlasCompletionProvider, IAtlasNamedProvider)
  public
    procedure Query(const AContext: TAtlasContext; const ASink: IAtlasCompletionSink);
    procedure Cancel;
    function ProviderName: string;
  end;

  /// <summary>Quelle, deren Query hängt, bis Release gesetzt ist; Returned zählt die beendeten Aufrufe.</summary>
  THangingSource = class(TInterfacedObject, IAtlasCompletionProvider, IAtlasNamedProvider)
  private
    FRelease: TEvent;
    FReturned: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Query(const AContext: TAtlasContext; const ASink: IAtlasCompletionSink);
    procedure Cancel;
    function ProviderName: string;
    function Returned: Integer;
    property Release: TEvent read FRelease;
  end;

procedure TFailingSource.Query(const AContext: TAtlasContext; const ASink: IAtlasCompletionSink);
begin
  raise Exception.Create('failing source');
end;

procedure TFailingSource.Cancel;
begin
end;

function TFailingSource.ProviderName: string;
begin
  Result := 'Test: failing source';
end;

constructor THangingSource.Create;
begin
  inherited Create;
  FRelease := TEvent.Create(nil, True, False, '');
end;

destructor THangingSource.Destroy;
begin
  FRelease.Free;
  inherited;
end;

procedure THangingSource.Query(const AContext: TAtlasContext; const ASink: IAtlasCompletionSink);
begin
  FRelease.WaitFor(5000);
  TInterlocked.Increment(FReturned);
end;

procedure THangingSource.Cancel;
begin
end;

function THangingSource.ProviderName: string;
begin
  Result := 'Test: hanging source';
end;

function THangingSource.Returned: Integer;
begin
  Result := TInterlocked.CompareExchange(FReturned, 0, 0);
end;

function NamedItems(const ANames: array of string): TAtlasCompletionItems;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result[mIndex] := Default(TAtlasCompletionItem);
    Result[mIndex].Name := ANames[mIndex];
  end;
end;

{ TAtlasCompositeServerTests }

procedure TAtlasCompositeServerTests.Setup;
begin
  // Meldungen der Sicherung landen in einem eigenen Ordner, nicht im Protokoll des Benutzers.
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasCompositeServerTests' + TGUID.NewGuid.ToString);
  FOldFolder := TAtlasGuard.RotatingLog.Folder;
  TAtlasGuard.RotatingLog.Folder := FFolder;
  TAtlasGuard.Fuse.ResetAll;
end;

procedure TAtlasCompositeServerTests.TearDown;
begin
  TAtlasGuard.Fuse.ResetAll;
  TAtlasGuard.RotatingLog.Folder := FOldFolder;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FOldFolder := '';
end;

procedure TAtlasCompositeServerTests.PassesIncompleteAndSyntaxNotice;
var
  mFake: TAtlasLspSessionFake;
  mProviders: TAtlasCompletionProviders;
  mProvider: IAtlasCompletionProvider;
  mSink: TCollectingSink;
  mSinkRef: IAtlasCompletionSink;
begin
  mFake := TAtlasLspSessionFake.Create('"result":{"isIncomplete":true,"items":[{"label":"Add","kind":2}],' +
    '"syntaxNotice":{"trust":"limited","line":3,"character":4,"message":"expected"}}');
  try
    mProviders := TAtlasCompletionProviders.Create;
    mProvider := mProviders;
    mProviders.Add(ServerProvider(mFake.Session));
    mProviders.Add(TAtlasFixedCompletionProvider.Create(NamedItems(['Zeta'])));
    mSink := TCollectingSink.Create;
    mSinkRef := mSink;
    mProvider.Query(CaretContext, mSinkRef);
    Assert.IsTrue(mSink.WaitDone(3000), 'Complete kam nicht');
    mProvider := nil;
    Assert.AreEqual('Add,Zeta', mSink.Names);
    Assert.IsTrue(mSink.Incomplete, 'gekürzte Liste');
    Assert.AreEqual(Ord(TAtlasSyntaxTrust.Limited), Ord(mSink.Syntax.Trust));
    Assert.AreEqual(3, mSink.Syntax.Line);
    Assert.AreEqual('expected', mSink.Syntax.Message);
  finally
    mFake.Free;
  end;
end;

procedure TAtlasCompositeServerTests.FailingSourceKeepsTheOthers;
var
  mProviders: TAtlasCompletionProviders;
  mProvider: IAtlasCompletionProvider;
begin
  mProviders := TAtlasCompletionProviders.Create;
  mProvider := mProviders;
  mProviders.Add(TFailingSource.Create);
  mProviders.Add(TAtlasFixedCompletionProvider.Create(NamedItems(['Alpha'])));
  Assert.AreEqual('Alpha', QueryNames(mProvider, CaretContext));
end;

procedure TAtlasCompositeServerTests.HangingSourceIsAbandonedAndSkipped;
var
  mProviders: TAtlasCompletionProviders;
  mProvider: IAtlasCompletionProvider;
  mHanging: THangingSource;
  mHangingRef: IAtlasCompletionProvider;
begin
  mHanging := THangingSource.Create;
  mHangingRef := mHanging;
  mProviders := TAtlasCompletionProviders.Create;
  mProvider := mProviders;
  mProviders.TimeLimitMs := 250;
  mProviders.Add(mHangingRef);
  mProviders.Add(TAtlasFixedCompletionProvider.Create(NamedItems(['Alpha'])));
  // Nach dem Zeitlimit gilt die hängende Quelle als fertig.
  Assert.AreEqual('Alpha', QueryNames(mProvider, CaretContext));
  // Ihr voriger Aufruf läuft noch: diesmal ohne sie, ohne zu warten.
  Assert.AreEqual('Alpha', QueryNames(mProvider, CaretContext));
  Assert.AreEqual(0, mHanging.Returned, 'die Quelle hängt noch');
  mHanging.Release.SetEvent;
  Assert.IsTrue(TTestWait.Reached(
    function: Boolean
    begin
      Result := mHanging.Returned = 1;
    end, 3000), 'die Quelle kehrt zurück');
  mProvider := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasServerProviderTests);
  TDUnitX.RegisterTestFixture(TAtlasCompositeServerTests);

end.
