unit Atlas.IDE.Debugger.Debug.Internals.WhyHereFlow.Tests;

// Tests für „Warum bin ich hier?“ außerhalb der Blöcke (#1878, #2169, #1967): Reihenfolge der Teile, Text am
// Zeilenende, Klick auf den Text; ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasWhyHereFlowTests = class
  public
    [Test]
    procedure WhyHereBeforeForecast;
    [Test]
    procedure NothingPending;
    [Test]
    procedure LineTextJoinsBoth;
    [Test]
    procedure ClickPrefersCalls;
    /// <summary>Bedingung zerlegt (#3927): In ihren Zeilen zeigt die Vorhersage nichts, auch kein Menü.</summary>
    [Test]
    procedure ForecastGivesWayToTheBreakdown;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.WhyHere,
  Atlas.IDE.Debugger.Debug.Internals.WhyHere,
  Atlas.IDE.Debugger.Debug.Internals.Forecast,
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Internals.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Internals.WhyHereFlow;

const
  cFile = 'C:\Src\Kunden.pas';
  cCondition = '{"format":1,"condition":{"kind":"if","line":5,"endLine":6,"character":5,"fullEval":false,"parts":[' +
    '{"kind":"compare","operator":">","text":"A > 0","expression":"A > 0","parent":-1,"line":5,"character":5,' +
    '"safe":true}]}}';
  cWhy = '{"format":1,"blocks":[{"kind":"if","line":3,"branch":"then","parts":[' +
    '{"kind":"value","text":"Aktiv","parent":-1}]}]}';
  cForecast = '{"format":1,"blocks":[{"kind":"if","line":5,"parts":[' +
    '{"kind":"value","text":"Fertig","parent":-1}],' +
    '"branches":[{"name":"then","from":6,"to":6,"labels":[]}]}]}';

{ TAtlasWhyHereFlowTests }

procedure TAtlasWhyHereFlowTests.WhyHereBeforeForecast;
var
  mWhy: IAtlasWhyHere;
  mForecast: IAtlasForecast;
  mBlocks: TAtlasWhyHereBlocks;
  mBranches: TArray<TAtlasForecastBranches>;
  mRef: TAtlasWhyHereRef;
  mIsForecast: Boolean;
begin
  mWhy := TAtlasWhyHere.Create;
  mForecast := TAtlasForecast.Create;
  Assert.IsTrue(TAtlasWhyHere.ReadAnswerText(cWhy, mBlocks));
  mWhy.Start(cFile, mBlocks);
  Assert.IsTrue(TAtlasForecast.ReadAnswerText(cForecast, mBlocks, mBranches));
  mForecast.Start(cFile, mBlocks, mBranches);
  Assert.IsTrue(TAtlasWhyHereFlow.NextOf(mWhy, mForecast, mRef, mIsForecast));
  Assert.IsFalse(mIsForecast);
  Assert.AreEqual('Aktiv', mRef.Expression);
  mWhy.Put(mRef, 'True', True);
  Assert.IsTrue(TAtlasWhyHereFlow.NextOf(mWhy, mForecast, mRef, mIsForecast));
  Assert.IsTrue(mIsForecast);
  Assert.AreEqual('Fertig', mRef.Expression);
  mForecast.Put(mRef, 'False', True);
  Assert.IsFalse(TAtlasWhyHereFlow.NextOf(mWhy, mForecast, mRef, mIsForecast));
end;

procedure TAtlasWhyHereFlowTests.NothingPending;
var
  mWhy: IAtlasWhyHere;
  mForecast: IAtlasForecast;
  mRef: TAtlasWhyHereRef;
  mIsForecast: Boolean;
begin
  mWhy := TAtlasWhyHere.Create;
  mForecast := TAtlasForecast.Create;
  Assert.IsFalse(TAtlasWhyHereFlow.NextOf(mWhy, mForecast, mRef, mIsForecast));
end;

procedure TAtlasWhyHereFlowTests.LineTextJoinsBoth;
begin
  Assert.AreEqual('A  B', TAtlasWhyHereFlow.LineText('A', 'B'));
  Assert.AreEqual('A', TAtlasWhyHereFlow.LineText('A', ''));
  Assert.AreEqual('B', TAtlasWhyHereFlow.LineText('', 'B'));
  Assert.AreEqual('', TAtlasWhyHereFlow.LineText('', ''));
end;

procedure TAtlasWhyHereFlowTests.ClickPrefersCalls;
begin
  Assert.AreEqual<TAtlasWhyHereClick>(TAtlasWhyHereClick.Calls, TAtlasWhyHereFlow.Click(2, '→ then'));
  Assert.AreEqual<TAtlasWhyHereClick>(TAtlasWhyHereClick.Forecast, TAtlasWhyHereFlow.Click(0, '→ then'));
  Assert.AreEqual<TAtlasWhyHereClick>(TAtlasWhyHereClick.None, TAtlasWhyHereFlow.Click(0, ''));
end;

procedure TAtlasWhyHereFlowTests.ForecastGivesWayToTheBreakdown;
var
  mBreakdown: IAtlasConditionBreakdown;
  mCondition: TAtlasCondition;
  mCovered: TAtlasWhyHereCovered;
begin
  mBreakdown := TAtlasConditionBreakdown.Create;
  Assert.IsTrue(TAtlasConditionBreakdown.ReadAnswer(cCondition, mCondition));
  mBreakdown.Start(cFile, mCondition, nil);
  mCovered :=
    function(const AFileName: string; ALine: Integer): Boolean
    begin
      Result := mBreakdown.Covers(AFileName, ALine);
    end;
  Assert.AreEqual('', TAtlasWhyHereFlow.ForecastText('wird True', mCovered, cFile, 5));
  Assert.AreEqual('', TAtlasWhyHereFlow.ForecastText('wird True', mCovered, cFile, 6));
  Assert.AreEqual('wird True', TAtlasWhyHereFlow.ForecastText('wird True', mCovered, cFile, 7));
  Assert.AreEqual('wird True', TAtlasWhyHereFlow.ForecastText('wird True', mCovered, 'C:\Src\Andere.pas', 5));
  // Geschlossen (Kreuz, Schritt, Sitzungsende): Der Hinweis ist wieder da.
  mBreakdown.Clear;
  Assert.AreEqual('wird True', TAtlasWhyHereFlow.ForecastText('wird True', mCovered, cFile, 5));
  // Einstellung aus: Es gibt keinen Baum.
  mCovered := nil;
  Assert.AreEqual('wird True', TAtlasWhyHereFlow.ForecastText('wird True', mCovered, cFile, 5));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWhyHereFlowTests);

end.
