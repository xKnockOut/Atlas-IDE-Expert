unit Atlas.IDE.Debugger.Debug.Adapters.ValueDetails.Tests;

// Tests für die Ergänzungen zum Wert im Hover (#2929) ohne IDE: Reihenfolge der Aktionen, Ziel einer Aktion und
// Ergänzungen nacheinander.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract.ValueAccess;

type
  /// <summary>Nachgestellter Teil mit einer Aktion; hängt sein Zeichen an den Wert.</summary>
  TFakeHoverPart = class(TInterfacedObject, IAtlasDebugHoverPart)
  private
    FId: Integer;
    FMark: string;
  public
    Acted: Integer;
    constructor Create(AId: Integer; const AMark: string);
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
    function Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean;
    function Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
      const ARefresh: TProc): TAtlasDebugValue;
  end;

  /// <summary>Nachgestellter Rest des Hovers; Log hält die Aufrufe fest.</summary>
  TFakeHoverAccess = class(TInterfacedObject, IAtlasDebugHoverAccess)
  public
    Log: string;
    function Explain(const AValue: TAtlasDebugValue; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
    procedure Fix(const AValue: TAtlasDebugValue; AFix: Integer);
    procedure Row(ARow: Integer);
    function SideEffectsAllowed: Boolean;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugValueDetailsAdapterTests = class
  public
    [Test]
    procedure ActionsInOrderOfParts;
    [Test]
    procedure ActionGoesToItsPartOnly;
    [Test]
    procedure PartsDecorateOneAfterTheOther;
    [Test]
    procedure RestGoesToAccess;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Debugger.Debug.Adapters.ValueDetails;

{ TFakeHoverPart }

constructor TFakeHoverPart.Create(AId: Integer; const AMark: string);
begin
  inherited Create;
  FId := AId;
  FMark := AMark;
end;

function TFakeHoverPart.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
begin
  Result := TArray<TAtlasDebugValueFix>.Create(TAtlasDebugValueFix.Create(FId, FMark));
end;

function TFakeHoverPart.Act(const AValue: TAtlasDebugValue; const AFileName: string;
  ALine, AAction: Integer): Boolean;
begin
  Result := AAction = FId;
  if Result then
  begin
    Inc(Acted);
  end;
end;

function TFakeHoverPart.Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
  const ARefresh: TProc): TAtlasDebugValue;
begin
  Result := AValue;
  Result.Text := Result.Text + FMark;
end;

{ TFakeHoverAccess }

function TFakeHoverAccess.Explain(const AValue: TAtlasDebugValue;
  const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := AValue;
  Result.Note.Caption := 'erklärt';
end;

procedure TFakeHoverAccess.Fix(const AValue: TAtlasDebugValue; AFix: Integer);
begin
  Log := Log + Format('fix %d;', [AFix]);
end;

procedure TFakeHoverAccess.Row(ARow: Integer);
begin
  Log := Log + Format('row %d;', [ARow]);
end;

function TFakeHoverAccess.SideEffectsAllowed: Boolean;
begin
  Result := True;
end;

{ TAtlasDebugValueDetailsAdapterTests }

procedure TAtlasDebugValueDetailsAdapterTests.ActionsInOrderOfParts;
var
  mParts: TArray<IAtlasDebugHoverPart>;
  mDetails: IAtlasDebugValueDetails;
  mActions: TArray<TAtlasDebugValueFix>;
begin
  mParts := TArray<IAtlasDebugHoverPart>.Create(TFakeHoverPart.Create(1, 'a'), TFakeHoverPart.Create(2, 'b'));
  mDetails := TAtlasDebugValueDetailsAdapter.Create(nil, mParts);
  mActions := mDetails.Actions(TAtlasDebugValue.Evaluated('X', '1'));
  Assert.AreEqual(2, Integer(Length(mActions)));
  Assert.AreEqual(1, mActions[0].Id);
  Assert.AreEqual(2, mActions[1].Id);
end;

procedure TAtlasDebugValueDetailsAdapterTests.ActionGoesToItsPartOnly;
var
  mFirst, mSecond: TFakeHoverPart;
  mParts: TArray<IAtlasDebugHoverPart>;
  mDetails: IAtlasDebugValueDetails;
begin
  mFirst := TFakeHoverPart.Create(1, 'a');
  mSecond := TFakeHoverPart.Create(2, 'b');
  mParts := TArray<IAtlasDebugHoverPart>.Create(mFirst, mSecond);
  mDetails := TAtlasDebugValueDetailsAdapter.Create(nil, mParts);
  mDetails.Act(TAtlasDebugValue.Evaluated('X', '1'), 'Main.pas', 3, 2);
  mDetails.Act(TAtlasDebugValue.Evaluated('X', '1'), 'Main.pas', 3, 9);
  Assert.AreEqual(0, mFirst.Acted);
  Assert.AreEqual(1, mSecond.Acted);
end;

procedure TAtlasDebugValueDetailsAdapterTests.PartsDecorateOneAfterTheOther;
var
  mParts: TArray<IAtlasDebugHoverPart>;
  mDetails: IAtlasDebugValueDetails;
begin
  mParts := TArray<IAtlasDebugHoverPart>.Create(TFakeHoverPart.Create(1, 'a'), TFakeHoverPart.Create(2, 'b'));
  mDetails := TAtlasDebugValueDetailsAdapter.Create(nil, mParts);
  Assert.AreEqual('1ab', mDetails.Decorate(TAtlasDebugValue.Evaluated('X', '1'), 'Main.pas', 3, nil).Text);
end;

procedure TAtlasDebugValueDetailsAdapterTests.RestGoesToAccess;
var
  mFake: TFakeHoverAccess;
  mAccess: IAtlasDebugHoverAccess;
  mDetails: IAtlasDebugValueDetails;
  mValue: TAtlasDebugValue;
begin
  mFake := TFakeHoverAccess.Create;
  mAccess := mFake;
  mDetails := TAtlasDebugValueDetailsAdapter.Create(mAccess, nil);
  mValue := TAtlasDebugValue.Failed('X', '?');
  Assert.AreEqual('erklärt', mDetails.Explain(mValue, nil).Note.Caption);
  mDetails.Fix(mValue, 4);
  mDetails.Row(mValue, 5);
  Assert.AreEqual('fix 4;row 5;', mFake.Log);
  Assert.IsTrue(mDetails.SideEffectsAllowed);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugValueDetailsAdapterTests);

end.
