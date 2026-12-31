unit Atlas.IDE.Debugger.Debug.Adapters.ValueSource.Tests;

// Tests für die Werte an Base ohne IDE: Aufträge gehen unverändert weiter, und mit der Quelle endet die ausstehende
// Auswertung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract.ValueAccess;

type
  /// <summary>Nachgestellte Auswertung; Log hält die Aufrufe fest.</summary>
  TFakeValueAccess = class(TInterfacedObject, IAtlasDebugValueAccess)
  public
    Log: string;
    function Stopped: Boolean;
    function Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
      const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
    function EvaluateNow(const AExpression, AFileName: string; ALine: Integer): TAtlasDebugValue;
    procedure Cancel;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugValueSourceAdapterTests = class
  public
    [Test]
    procedure EvaluatesThroughAccess;
    [Test]
    procedure ReleasingCancelsPending;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Debugger.Debug.Adapters.ValueSource;

{ TFakeValueAccess }

function TFakeValueAccess.Stopped: Boolean;
begin
  Result := True;
end;

function TFakeValueAccess.Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
  const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Log := Log + Format('%s@%s:%d %d;', [AExpression, AFileName, ALine, Ord(ASideEffects)]);
  Result := TAtlasDebugValue.Pending(AExpression);
end;

function TFakeValueAccess.EvaluateNow(const AExpression, AFileName: string; ALine: Integer): TAtlasDebugValue;
begin
  Result := TAtlasDebugValue.Evaluated(AExpression, '7');
end;

procedure TFakeValueAccess.Cancel;
begin
  Log := Log + 'cancel;';
end;

{ TAtlasDebugValueSourceAdapterTests }

procedure TAtlasDebugValueSourceAdapterTests.EvaluatesThroughAccess;
var
  mFake: TFakeValueAccess;
  mAccess: IAtlasDebugValueAccess;
  mSource: IAtlasDebugValueSource;
begin
  mFake := TFakeValueAccess.Create;
  mAccess := mFake;
  mSource := TAtlasDebugValueSourceAdapter.Create(mAccess);
  Assert.IsTrue(mSource.Stopped);
  Assert.IsTrue(mSource.Evaluate('A.B', 'Main.pas', 4, True, nil).State = TAtlasDebugValueState.Pending);
  Assert.AreEqual('A.B@Main.pas:4 1;', mFake.Log);
  Assert.AreEqual('7', mSource.EvaluateNow('A', 'Main.pas', 4).Text);
end;

procedure TAtlasDebugValueSourceAdapterTests.ReleasingCancelsPending;
var
  mFake: TFakeValueAccess;
  mAccess: IAtlasDebugValueAccess;
  mSource: IAtlasDebugValueSource;
begin
  mFake := TFakeValueAccess.Create;
  mAccess := mFake;
  mSource := TAtlasDebugValueSourceAdapter.Create(mAccess);
  mSource := nil;
  Assert.AreEqual('cancel;', mFake.Log);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugValueSourceAdapterTests);

end.
