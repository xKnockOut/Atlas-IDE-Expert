unit Atlas.Plugin.Lsp.UnitSummary.Tests;

// Befundzahlen einer Datei vom Server (#2571), Plugin-Seite: Argument von atlas.server.unitSummary und Lesen der
// Antwort.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasLspUnitSummaryTests = class
  public
    [Test]
    procedure ArgumentsCarryTheUri;
    [Test]
    procedure ReadyAnswerGivesBothNumbers;
    [Test]
    procedure MissingNumbersCountAsZero;
    [Test]
    procedure NotReadyIsUnknown;
    [Test]
    procedure NoAnswerOrOtherJsonIsUnknown;
    [Test]
    procedure ContractRecordKnowsItsNumbers;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Plugin.Lsp.Contract.UnitSummary,
  Atlas.Plugin.Lsp.UnitSummary;

/// <summary>Antwort als JSON lesen; Aufrufer gibt sie frei.</summary>
function Answer(const AText: string): TJSONValue;
begin
  Result := TJSONObject.ParseJSONValue(AText);
end;

procedure TAtlasLspUnitSummaryTests.ArgumentsCarryTheUri;
var
  mArguments: TJSONArray;
begin
  mArguments := TAtlasUnitFactsJson.Arguments('file:///c%3A/P/A.pas');
  try
    Assert.AreEqual(1, Integer(mArguments.Count));
    Assert.AreEqual('file:///c%3A/P/A.pas', (mArguments.Items[0] as TJSONString).Value);
  finally
    mArguments.Free;
  end;
  Assert.AreEqual('atlas.server.unitSummary', TAtlasUnitFactsJson.cCommand, 'Name wie im Server');
end;

procedure TAtlasLspUnitSummaryTests.ReadyAnswerGivesBothNumbers;
var
  mValue: TJSONValue;
  mFacts: TAtlasUnitFacts;
begin
  mValue := Answer('{"uri":"file:///a.pas","version":3,"ready":true,"fixable":9,"baselined":31}');
  try
    mFacts := TAtlasUnitFactsJson.Parse(mValue);
  finally
    mValue.Free;
  end;
  Assert.IsTrue(mFacts.Known);
  Assert.AreEqual(9, mFacts.Fixable);
  Assert.AreEqual(31, mFacts.Baselined);
end;

procedure TAtlasLspUnitSummaryTests.MissingNumbersCountAsZero;
var
  mValue: TJSONValue;
  mFacts: TAtlasUnitFacts;
begin
  mValue := Answer('{"ready":true}');
  try
    mFacts := TAtlasUnitFactsJson.Parse(mValue);
  finally
    mValue.Free;
  end;
  Assert.IsTrue(mFacts.Known, 'bereit ohne Zahlen: nichts behebbar, nichts in der Baseline');
  Assert.AreEqual(0, mFacts.Fixable);
  Assert.AreEqual(0, mFacts.Baselined);
end;

procedure TAtlasLspUnitSummaryTests.NotReadyIsUnknown;
var
  mValue: TJSONValue;
  mFacts: TAtlasUnitFacts;
begin
  mValue := Answer('{"uri":"file:///a.pas","ready":false}');
  try
    mFacts := TAtlasUnitFactsJson.Parse(mValue);
  finally
    mValue.Free;
  end;
  Assert.IsFalse(mFacts.Known, 'der Server kannte die Treffer noch nicht');
  Assert.AreEqual(0, mFacts.Fixable);
end;

procedure TAtlasLspUnitSummaryTests.NoAnswerOrOtherJsonIsUnknown;
var
  mValue: TJSONValue;
begin
  Assert.IsFalse(TAtlasUnitFactsJson.Parse(nil).Known, 'Fehler oder Zeitlimit');
  mValue := Answer('[1,2]');
  try
    Assert.IsFalse(TAtlasUnitFactsJson.Parse(mValue).Known, 'kein Objekt');
  finally
    mValue.Free;
  end;
end;

procedure TAtlasLspUnitSummaryTests.ContractRecordKnowsItsNumbers;
var
  mFacts: Atlas.Plugin.Lsp.Contract.UnitSummary.TAtlasUnitFacts;
begin
  Assert.IsFalse(Default(TAtlasUnitFacts).Known, 'ohne Antwort ist nichts bekannt');
  mFacts := Atlas.Plugin.Lsp.Contract.UnitSummary.TAtlasUnitFacts.Create(2, 5);
  Assert.IsTrue(mFacts.Known);
  Assert.AreEqual(2, mFacts.Fixable);
  Assert.AreEqual(5, mFacts.Baselined);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLspUnitSummaryTests);

end.
