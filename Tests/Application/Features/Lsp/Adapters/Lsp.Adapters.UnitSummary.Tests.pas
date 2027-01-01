unit Lsp.Adapters.UnitSummary.Tests;

// Befehl atlas.server.unitSummary (#2571): wie viele der angezeigten Treffer source.fixAll korrigiert und wie viele
// die Baseline abzieht; ohne abgelegte Treffer, ohne Regeln oder ohne die Datei ist die Antwort nicht bereit.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspUnitSummaryTests = class
  public
    [Test]
    procedure CountsFixableAndBaselinedHits;
    [Test]
    procedure NotReadyBeforeTheCheckRan;
    [Test]
    procedure NotReadyWithoutRulesOrDocument;
    [Test]
    procedure UriMayBeTextOrObject;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Findings.Contract.Memo,
  Atlas.Common.Findings.Providers.Memo,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.TreeCache,
  Rules.Contract,
  Rules.Contract.CheckContext,
  Rules.Internals.CheckContext,
  Atlas.Tests.LspRules,
  Lsp.Contract,
  Lsp.Adapters.UnitSummary,
  Atlas.Common.Severity.Contract;

const
  cUri = 'file:///C:/P/A.pas';
  cText = 'unit A;' + #10 + 'interface' + #10 + 'implementation' + #10 + 'end.';

type
  /// <summary>Zwei Treffer: Zeile 0 mit sicherer Korrektur, Zeile 1 ohne.</summary>
  TTwoHitsRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

function TTwoHitsRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('zwei-treffer', TRuleSeverity.Warning, 'Zwei Treffer');
end;

procedure TTwoHitsRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mRange: TTextRange;
begin
  mRange := TTextRange.Create(0, 0, 0, 4);
  AReport.Add(mRange, 'Mit Korrektur', [TRuleFix.Create('Korrigieren', [TTextEdit.Create(mRange, 'UNIT')], True)]);
  AReport.Add(TTextRange.Create(1, 0, 1, 9), 'Ohne Korrektur');
end;

/// <summary>Umfeld für A.pas mit der Regel; mit ABaselineSecond steht der zweite Treffer in der Baseline.</summary>
function ContextOf(const AMemo: IRuleFindingsMemo; ABaselineSecond: Boolean;
  const ADocument: ITextDocument): TRuleCheckContext;
var
  mSource: TBaselineSource;
  mAll: TArray<TRuleFinding>;
begin
  Result := Default(TRuleCheckContext);
  Result.Rules := [TTwoHitsRule.Create as IRule];
  Result.Settings := TServerSettings.Default;
  Result.RelativePath := 'A.pas';
  Result.FileName := 'C:\P\A.pas';
  Result.Memo := AMemo;
  if ABaselineSecond then
  begin
    mAll := Result.Findings(cText, TSyntaxTreeCache.Get(ADocument, nil).Tree);
    mSource.Path := Result.RelativePath;
    mSource.Text := cText;
    mSource.Findings := [mAll[1]];
    Result.Baseline := TRuleBaseline.FromJson(TRuleBaseline.Build([mSource]));
  end;
end;

function ArgumentsOf(const AUri: string): TJSONArray;
begin
  Result := TJSONArray.Create;
  Result.Add(AUri);
end;

function AnswerOf(const ASummary: TLspUnitSummary; const AUri: string): TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := ArgumentsOf(AUri);
  try
    Result := ASummary.Execute(mArguments) as TJSONObject;
  finally
    mArguments.Free;
  end;
end;

{ TLspUnitSummaryTests }

procedure TLspUnitSummaryTests.CountsFixableAndBaselinedHits;
var
  mStore: IDocumentStore;
  mDocument: ITextDocument;
  mActions: ILspRuleActions;
  mSummary: TLspUnitSummary;
  mAnswer: TJSONObject;
begin
  mStore := TDocumentStore.Create;
  mDocument := mStore.Open(cUri, 'objectpascal', 3, cText);
  mActions := TTestLspRules.Actions(TTestLspRules.Fixed(ContextOf(TRuleFindingsMemo.Create, True, mDocument)));
  mActions.ForDocument(cUri, nil).SharedRuleFindings(mDocument);
  mSummary := TLspUnitSummary.Create(mStore, mActions);
  try
    mAnswer := AnswerOf(mSummary, cUri);
    try
      Assert.IsTrue(mAnswer.GetValue<Boolean>('ready'));
      Assert.AreEqual(3, mAnswer.GetValue<Integer>('version'));
      Assert.AreEqual(1, mAnswer.GetValue<Integer>('fixable'), 'die Korrektur in Zeile 0');
      Assert.AreEqual(1, mAnswer.GetValue<Integer>('baselined'), 'der Treffer in Zeile 1');
    finally
      mAnswer.Free;
    end;
  finally
    mSummary.Free;
  end;
end;

procedure TLspUnitSummaryTests.NotReadyBeforeTheCheckRan;
var
  mStore: IDocumentStore;
  mDocument: ITextDocument;
  mSummary: TLspUnitSummary;
  mAnswer: TJSONObject;
begin
  mStore := TDocumentStore.Create;
  mDocument := mStore.Open(cUri, 'objectpascal', 1, cText);
  mSummary := TLspUnitSummary.Create(mStore,
    TTestLspRules.Actions(TTestLspRules.Fixed(ContextOf(TRuleFindingsMemo.Create, False, mDocument))));
  try
    mAnswer := AnswerOf(mSummary, cUri);
    try
      Assert.IsFalse(mAnswer.GetValue<Boolean>('ready'), 'noch nichts abgelegt');
      Assert.IsNull(mAnswer.GetValue('fixable'));
    finally
      mAnswer.Free;
    end;
  finally
    mSummary.Free;
  end;
end;

procedure TLspUnitSummaryTests.NotReadyWithoutRulesOrDocument;
var
  mStore: IDocumentStore;
  mSummary: TLspUnitSummary;
  mAnswer: TJSONObject;
begin
  mStore := TDocumentStore.Create;
  mStore.Open(cUri, 'objectpascal', 1, cText);
  mSummary := TLspUnitSummary.Create(mStore, nil);
  try
    mAnswer := AnswerOf(mSummary, cUri);
    try
      Assert.IsFalse(mAnswer.GetValue<Boolean>('ready'), 'ohne Regeln');
    finally
      mAnswer.Free;
    end;
  finally
    mSummary.Free;
  end;
  mSummary := TLspUnitSummary.Create(mStore, TTestLspRules.PlainActions);
  try
    mAnswer := AnswerOf(mSummary, 'file:///C:/P/Andere.pas');
    try
      Assert.IsFalse(mAnswer.GetValue<Boolean>('ready'), 'unbekannte Datei');
    finally
      mAnswer.Free;
    end;
    mAnswer := AnswerOf(mSummary, '');
    try
      Assert.IsFalse(mAnswer.GetValue<Boolean>('ready'), 'ohne Uri');
    finally
      mAnswer.Free;
    end;
  finally
    mSummary.Free;
  end;
end;

procedure TLspUnitSummaryTests.UriMayBeTextOrObject;
var
  mStore: IDocumentStore;
  mDocument: ITextDocument;
  mActions: ILspRuleActions;
  mSummary: TLspUnitSummary;
  mArguments: TJSONArray;
  mObject: TJSONObject;
  mAnswer: TJSONValue;
begin
  mStore := TDocumentStore.Create;
  mDocument := mStore.Open(cUri, 'objectpascal', 1, cText);
  mActions := TTestLspRules.Actions(TTestLspRules.Fixed(ContextOf(TRuleFindingsMemo.Create, False, mDocument)));
  mActions.ForDocument(cUri, nil).SharedRuleFindings(mDocument);
  mSummary := TLspUnitSummary.Create(mStore, mActions);
  mArguments := TJSONArray.Create;
  try
    mObject := TJSONObject.Create;
    mObject.AddPair('uri', cUri);
    mArguments.AddElement(mObject);
    mAnswer := mSummary.Execute(mArguments);
    try
      Assert.IsTrue((mAnswer as TJSONObject).GetValue<Boolean>('ready'), 'Objekt mit uri');
      Assert.AreEqual(0, (mAnswer as TJSONObject).GetValue<Integer>('baselined'), 'ohne Baseline');
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
    mSummary.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspUnitSummaryTests);

end.
