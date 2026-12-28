unit Atlas.IDE.Editor.Completion.Providers.Expression.Tests;

// Datenquelle der Debug-Dialoge (#538): Einträge aus dem Verlauf und Anfrage an den Server über eine gefälschte
// Sitzung. Die Übersetzung der Serverantwort prüfen die Tests der Quelle Server.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Completion.Providers.Expression;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasExpressionProviderTests = class
  public
    [Test]
    procedure HistoryItemsReplaceField;
    [Test]
    procedure HistoryTriggerOffersHistory;
    [Test]
    procedure AsksServerForExpression;
    [Test]
    procedure NothingWithoutSessionFileOrLine;
    [Test]
    procedure NamedAfterDebugDialogs;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Completion.Providers.Server,
  Atlas.IDE.Editor.Completion.TestSupport,
  Atlas.Tests.LspSessionFake;

/// <summary>Quelle mit der Sitzung ASession (nil: kein Server) und dem Verlauf Kunde.Name, Summe.</summary>
function Provider(ASession: TLspSession): IAtlasCompletionProvider;
begin
  Result := TAtlasExpressionCompletionProvider.Create(
    function: TLspSession
    begin
      Result := ASession;
    end,
    function: TArray<string>
    begin
      Result := ['Kunde.Name', 'Summe'];
    end,
    function(AResponse: TJSONValue): TAtlasCompletionItems
    begin
      Result := TAtlasServerCompletionProvider.ItemsFromLsp(AResponse);
    end, 1000);
end;

/// <summary>Ausdruck AText in Zeile 4 von C:\P\A.pas, Schreibmarke am Ende.</summary>
function ExpressionContext(const AText: string): TAtlasContext;
begin
  Result := Default(TAtlasContext);
  Result.FileName := 'C:\P\A.pas';
  Result.Line := 4;
  Result.Text := AText;
  Result.Character := Length(AText);
end;

{ TAtlasExpressionProviderTests }

procedure TAtlasExpressionProviderTests.HistoryItemsReplaceField;
var
  mItems: TAtlasCompletionItems;
begin
  mItems := TAtlasExpressionCompletionProvider.HistoryItems(TArray<string>.Create('Kunde.Name', 'Summe'), 'Verlauf');
  Assert.AreEqual(2, Integer(Length(mItems)));
  Assert.AreEqual('Kunde.Name', mItems[0].Name);
  Assert.AreEqual('Verlauf', mItems[1].Signature);
  Assert.AreEqual(1, mItems[1].Rank, 'neuester zuerst');
  Assert.AreEqual(0, Integer(Length(TAtlasExpressionCompletionProvider.HistoryItems(nil, 'Verlauf'))));
end;

procedure TAtlasExpressionProviderTests.HistoryTriggerOffersHistory;
var
  mContext: TAtlasContext;
begin
  mContext := ExpressionContext('');
  mContext.Trigger := TAtlasTriggers.cHistory;
  // Der Verlauf braucht keinen Server.
  Assert.AreEqual('Kunde.Name,Summe', QueryNames(Provider(nil), mContext));
end;

procedure TAtlasExpressionProviderTests.AsksServerForExpression;
var
  mFake: TAtlasLspSessionFake;
  mSent: TJSONObject;
begin
  mFake := TAtlasLspSessionFake.Create('"result":{"isIncomplete":false,"items":[{"label":"Name","kind":10},' +
    '{"label":"Nummer","kind":5}]}');
  try
    Assert.AreEqual('Name,Nummer', QueryNames(Provider(mFake.Session), ExpressionContext('Kunde.N')));
    mSent := TJSONObject.ParseJSONValue(mFake.Sent) as TJSONObject;
    try
      Assert.AreEqual('atlas/expressionCompletion', mSent.GetValue<string>('method'));
      Assert.AreEqual('Kunde.N', mSent.GetValue<string>('params.expression'));
      Assert.AreEqual(4, mSent.GetValue<Integer>('params.position.line'));
      Assert.AreEqual(7, mSent.GetValue<Integer>('params.character'));
    finally
      mSent.Free;
    end;
  finally
    mFake.Free;
  end;
end;

procedure TAtlasExpressionProviderTests.NothingWithoutSessionFileOrLine;
var
  mFake: TAtlasLspSessionFake;
  mContext: TAtlasContext;
begin
  Assert.AreEqual('', QueryNames(Provider(nil), ExpressionContext('Kunde.N')), 'kein Server');
  mFake := TAtlasLspSessionFake.Create('"result":{"items":[{"label":"Name"}]}');
  try
    mContext := ExpressionContext('Kunde.N');
    mContext.FileName := '';
    Assert.AreEqual('', QueryNames(Provider(mFake.Session), mContext), 'ohne Datei');
    mContext := ExpressionContext('Kunde.N');
    mContext.Line := -1;
    Assert.AreEqual('', QueryNames(Provider(mFake.Session), mContext), 'ohne Bezugszeile');
    Assert.AreEqual('', mFake.Sent, 'nichts gefragt');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasExpressionProviderTests.NamedAfterDebugDialogs;
var
  mProvider: IAtlasCompletionProvider;
begin
  mProvider := Provider(nil);
  Assert.AreEqual(TAtlasExpressionCompletionProvider.ProviderTitle, (mProvider as IAtlasNamedProvider).ProviderName);
  Assert.AreNotEqual('', TAtlasExpressionCompletionProvider.ProviderTitle);
end;

end.
