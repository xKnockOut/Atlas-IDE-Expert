unit Atlas.IDE.Debugger.Debug.Providers.CallStack.Tests;

// Tests der Composition des Aufrufstapels (#3990): Jedes Feld der Logik, die das Hosting bekommt, ruft die passende
// Funktion der Internals. Eine vertauschte oder vergessene Weiterleitung fällt unter FPC sonst nicht auf, weil das
// Hosting (VCL) dort nicht übersetzt wird.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugProvidersCallStackTests = class
  private
    FLogic: IAtlasDebugCallStackLogic;
    FFrames: TAtlasDebugFrames;
    FStack: TAtlasDebugStackView;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Verlauf, eigener Code und Rahmenwahl rechnen wie TAtlasDebugOwnCode.</summary>
    [Test]
    procedure OwnCodeFollowsInternals;
    /// <summary>Parameter (Abfrage, Antwort, Ausdruck, Werttext) rechnen wie TAtlasCallStackParams.</summary>
    [Test]
    procedure ParamsFollowInternals;
    /// <summary>Einträge und Stapelansicht (Zeilen, Suche, Bereich, Kopie) rechnen wie TAtlasDebugStackView.</summary>
    [Test]
    procedure StackViewFollowsInternals;
    /// <summary>Vergleich mit dem vorigen Halt und eingefügte Herkunft ändern den Stapel wie die Internals.</summary>
    [Test]
    procedure StackChangesFollowInternals;
    /// <summary>Ablauf (Wiederholen, Annehmen, nächster Parameter, Namen, Öffnen) wie TAtlasCallStackFlow.</summary>
    [Test]
    procedure FlowFollowsInternals;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.CallStackParams,
  Atlas.IDE.Debugger.Debug.Internals.CallStackView,
  Atlas.IDE.Debugger.Debug.Internals.CallStackFlow,
  Atlas.IDE.Debugger.Debug.Internals.OwnCode,
  Atlas.IDE.Debugger.Debug.Providers.CallStack;

procedure TAtlasDebugProvidersCallStackTests.Setup;
begin
  FLogic := TAtlasDebugCallStackLogic.Create;
  FFrames := [TAtlasDebugFrame.Create(':7714C3E2 KERNELBASE.RaiseException', '', 0),
    TAtlasDebugFrame.Create('System.Classes.TList.Get(5)', 'C:\RTL\System.Classes.pas', 300),
    TAtlasDebugFrame.Create('Kunden.TImport.Lies(''a'',3)', 'C:\P\Kunden.pas', 41),
    TAtlasDebugFrame.Create('Haupt.TForm1.Button1Click($02A3F2C0)', 'C:\P\Haupt.pas', 12)];
  FFrames[2].Own := True;
  FFrames[3].Own := True;
  FStack := TAtlasDebugStackView.FromFrames(FFrames);
end;

procedure TAtlasDebugProvidersCallStackTests.TearDown;
begin
  FStack := Default(TAtlasDebugStackView);
  FFrames := nil;
  FLogic := Default(IAtlasDebugCallStackLogic);
end;

procedure TAtlasDebugProvidersCallStackTests.OwnCodeFollowsInternals;
var
  mHistory: IAtlasDebugStackHistory;
  mOwn: TAtlasDebugOwnCode;
  mPrevious: TAtlasDebugStackView;
begin
  mHistory := FLogic.NewStackHistory();
  mHistory.Remember(FStack);
  Assert.AreEqual(1, mHistory.Count);
  Assert.IsTrue(mHistory.Previous(FStack.Key, mPrevious));
  mOwn := FLogic.NewOwnCode(['C:\P']);
  Assert.IsTrue(FLogic.IsOwnFile(mOwn, 'C:\P\Kunden.pas'));
  Assert.IsFalse(FLogic.IsOwnFile(mOwn, 'D:\Lib\Fremd.pas'));
  FLogic.AddOwnFolder(mOwn, 'D:\Lib');
  Assert.IsTrue(FLogic.IsOwnFile(mOwn, 'D:\Lib\Fremd.pas'));
  Assert.AreEqual(TAtlasDebugOwnCode.LocationIndex(FFrames, True), FLogic.LocationIndex(FFrames, True));
  Assert.AreEqual(2, FLogic.LocationIndex(FFrames, True));
  Assert.AreEqual(TAtlasDebugOwnCode.JumpIndex(FFrames, True), FLogic.JumpIndex(FFrames, True));
  Assert.AreEqual(TAtlasDebugOwnCode.ShouldReturn(True, True, FFrames, 0),
    FLogic.ShouldReturn(True, True, FFrames, 0));
  Assert.AreEqual(Integer(Length(TAtlasDebugOwnCode.Rows(FFrames, True, nil))),
    Integer(Length(FLogic.OwnRows(FFrames, True, nil))));
  Assert.AreEqual(Integer(Length(TAtlasDebugOwnCode.Rows(FFrames, False, nil))),
    Integer(Length(FLogic.OwnRows(FFrames, False, nil))));
end;

procedure TAtlasDebugProvidersCallStackTests.ParamsFollowInternals;
var
  mRoutine: string;
  mDeclared: TAtlasCallStackDeclaredList;
  mParams: TAtlasCallStackParamList;
begin
  Assert.AreEqual('["file:///C:/P/Unit1.pas",41]', FLogic.ParamArguments('file:///C:/P/Unit1.pas', 41));
  Assert.IsTrue(FLogic.ReadParamAnswer('{"format":1,"routine":"TImport.Lies","parameters":' +
    '[{"name":"AName","type":"string"},{"name":"ACount","type":"Integer"}]}', mRoutine, mDeclared));
  Assert.AreEqual('TImport.Lies', mRoutine);
  Assert.AreEqual(2, Integer(Length(mDeclared)));
  mParams := TAtlasCallStackParams.FromHeader('Kunden.TImport.Lies(''a'',3)');
  Assert.AreEqual(TAtlasCallStackParams.Combine(mParams, mDeclared, False),
    FLogic.CombineParams(mParams, mDeclared, False));
  Assert.AreEqual('ACount', mParams[1].Name);
  Assert.AreEqual(TAtlasCallStackParams.ExpressionFor(mParams[1], True), FLogic.ParamExpression(mParams[1], True));
  Assert.AreEqual(TAtlasCallStackParams.ValueText('''abc''', True), FLogic.ParamValueText('''abc''', True));
  Assert.AreEqual(TAtlasCallStackParams.ObjectText('TKunde', 'Name=Meier', '$02A3F2C0'),
    FLogic.ParamObjectText('TKunde', 'Name=Meier', '$02A3F2C0'));
  Assert.IsTrue(FLogic.IsStringType('string'));
  Assert.IsFalse(FLogic.IsStringType('Integer'));
  Assert.AreEqual(TAtlasCallStackParams.IsStructure('(X: 1; Y: 2)'), FLogic.IsStructure('(X: 1; Y: 2)'));
  Assert.IsFalse(FLogic.IsStructure('42'));
end;

procedure TAtlasDebugProvidersCallStackTests.StackViewFollowsInternals;
var
  mRows: TAtlasDebugStackRows;
begin
  Assert.AreEqual(FStack.Entries[2].Text, FLogic.EntryText(FStack.Entries[2]));
  Assert.AreEqual(FStack.Entries[2].Location, FLogic.EntryLocation(FStack.Entries[2]));
  Assert.AreEqual(FStack.Entries[2].ParamsChanged, FLogic.EntryParamsChanged(FStack.Entries[2]));
  Assert.AreEqual(FStack.Key, FLogic.StackKey(FLogic.StackFromFrames(FFrames)));
  mRows := FLogic.StackRows(FStack, nil);
  Assert.AreEqual(Integer(Length(FStack.Rows(nil))), Integer(Length(mRows)));
  Assert.AreEqual(FStack.Hits(mRows[0], 'TList'), FLogic.StackHits(FStack, mRows[0], 'TList'));
  Assert.AreEqual(FStack.Area(mRows[High(mRows)]), FLogic.StackArea(FStack, mRows[High(mRows)]));
  Assert.AreEqual(FStack.Hint(mRows[0]), FLogic.StackHint(FStack, mRows[0]));
  Assert.AreEqual(FStack.CopyText(True, False), FLogic.StackCopyText(FStack, True, False));
  Assert.AreEqual(FStack.CopyText(False, True), FLogic.StackCopyText(FStack, False, True));
  Assert.AreEqual(Integer(Length(FStack.Unnamed(mRows))), Integer(Length(FLogic.StackUnnamed(FStack, mRows))));
  Assert.AreEqual(Integer(Length(FFrames)), Integer(Length(FLogic.StackFrames(FStack))));
  Assert.AreEqual(FFrames[3].Header, FLogic.StackFrames(FStack)[3].Header);
end;

procedure TAtlasDebugProvidersCallStackTests.StackChangesFollowInternals;
var
  mExpected, mActual: TAtlasDebugStackView;
begin
  mExpected := TAtlasDebugStackView.FromFrames(FFrames);
  mActual := TAtlasDebugStackView.FromFrames(FFrames);
  mExpected.CompareWith(TAtlasDebugStackView.FromFrames([FFrames[3]]));
  FLogic.CompareStacks(mActual, TAtlasDebugStackView.FromFrames([FFrames[3]]));
  Assert.AreEqual(mExpected.Entries[2].Changed, mActual.Entries[2].Changed);
  Assert.AreEqual(mExpected.Entries[3].Changed, mActual.Entries[3].Changed);
  FLogic.InsertOrigin(mActual, 2, 'Herkunft', [FFrames[3]]);
  Assert.AreEqual(Integer(Length(FFrames)) + 2, mActual.Count);
  Assert.AreEqual('Herkunft', mActual.Entries[3].Caption);
  Assert.IsTrue(mActual.Entries[4].Origin);
end;

procedure TAtlasDebugProvidersCallStackTests.FlowFollowsInternals;
var
  mRetries: Integer;
  mRows: TAtlasDebugStackRows;
  mFrame, mParam, mExpectedFrame, mExpectedParam: Integer;
begin
  mRetries := 0;
  Assert.IsTrue(FLogic.RetryRead(mRetries, 2));
  Assert.AreEqual(1, mRetries);
  mRetries := 2;
  Assert.IsFalse(FLogic.RetryRead(mRetries, 2));
  Assert.AreEqual(TAtlasCallStackFlow.Accepts(3, 3, True, 2, FStack), FLogic.AcceptsParam(3, 3, True, 2, FStack));
  Assert.IsFalse(FLogic.AcceptsParam(2, 3, True, 2, FStack));
  mRows := FStack.Rows(nil);
  Assert.AreEqual(TAtlasCallStackFlow.NextParam(FStack, mRows, mExpectedFrame, mExpectedParam),
    FLogic.NextParam(FStack, mRows, mFrame, mParam));
  Assert.AreEqual(mExpectedFrame, mFrame);
  Assert.AreEqual(mExpectedParam, mParam);
  Assert.IsFalse(FLogic.AsksName('3', 2));
  Assert.AreEqual('''Meier''', FLogic.NameOf(True, '''Meier'''));
  Assert.AreEqual('', FLogic.NameOf(False, '''Meier'''));
  Assert.AreEqual(TAtlasCallStackFlow.AsksName('$02A3F2C0', 2), FLogic.AsksName('$02A3F2C0', 2));
  Assert.IsTrue(FLogic.AsksName('3', 0));
  Assert.IsTrue(FLogic.CanOpenFrame(FStack, 2));
  Assert.IsFalse(FLogic.CanOpenFrame(FStack, 0));
  Assert.IsFalse(FLogic.CanOpenFrame(FStack, 9));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugProvidersCallStackTests);

end.
