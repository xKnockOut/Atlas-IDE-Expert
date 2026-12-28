unit Atlas.IDE.Base.Core.DebugSource.Tests;

// Tests zu TAtlasHoverDebugSource: Quelle und Ergänzungen der Debugwerte kommen nur von einem angemeldeten,
// laufenden Modul aus der Registry von Base; nach dem Abmelden ist nichts mehr da (Modulregel 3).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasHoverDebugSourceTests = class
  public
    [Test]
    procedure WithoutModuleNothing;
    [Test]
    procedure ModuleProvidesSourceAndDetails;
    [Test]
    procedure UnregisteredModuleIsGone;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.DebugSource;

const
  cModuleId = 'atlas.tests.debugsource';

type
  TFakeModule = class(TInterfacedObject, IAtlasModule)
  public
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
  end;

  TFakeValues = class(TInterfacedObject, IAtlasDebugValueSource, IAtlasDebugValueDetails)
  public
    function Stopped: Boolean;
    function Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
      const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
    function EvaluateNow(const AExpression, AFileName: string; ALine: Integer): TAtlasDebugValue;
    procedure Cancel;
    function Explain(const AValue: TAtlasDebugValue; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
    procedure Fix(const AValue: TAtlasDebugValue; AFix: Integer);
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
    procedure Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer);
    function Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
      const ARefresh: TProc): TAtlasDebugValue;
    procedure Row(const AValue: TAtlasDebugValue; ARow: Integer);
    function SideEffectsAllowed: Boolean;
  end;

{ TFakeModule }

function TFakeModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := cModuleId;
end;

procedure TFakeModule.Start;
begin
end;

procedure TFakeModule.Stop;
begin
end;

function TFakeModule.IsActive: Boolean;
begin
  Result := True;
end;

{ TFakeValues }

function TFakeValues.Stopped: Boolean;
begin
  Result := True;
end;

function TFakeValues.Evaluate(const AExpression, AFileName: string; ALine: Integer; ASideEffects: Boolean;
  const AOnDone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := Default(TAtlasDebugValue);
end;

function TFakeValues.EvaluateNow(const AExpression, AFileName: string; ALine: Integer): TAtlasDebugValue;
begin
  Result := Default(TAtlasDebugValue);
end;

procedure TFakeValues.Cancel;
begin
end;

function TFakeValues.Explain(const AValue: TAtlasDebugValue; const ADone: TAtlasDebugValueEvent): TAtlasDebugValue;
begin
  Result := AValue;
end;

procedure TFakeValues.Fix(const AValue: TAtlasDebugValue; AFix: Integer);
begin
end;

function TFakeValues.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
begin
  Result := nil;
end;

procedure TFakeValues.Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer);
begin
end;

function TFakeValues.Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
  const ARefresh: TProc): TAtlasDebugValue;
begin
  Result := AValue;
end;

procedure TFakeValues.Row(const AValue: TAtlasDebugValue; ARow: Integer);
begin
end;

function TFakeValues.SideEffectsAllowed: Boolean;
begin
  Result := False;
end;

/// <summary>Meldet ein Modul mit AValues als Quelle und Ergänzungen an.</summary>
procedure RegisterValues(const AValues: IInterface);
var
  mModule: IAtlasModule;
  mScope: IAtlasModuleScope;
begin
  mModule := TFakeModule.Create;
  mScope := AtlasModuleRegistry.RegisterModule(mModule);
  mScope.Provide(IAtlasDebugValueSource, AValues);
  mScope.Provide(IAtlasDebugValueDetails, AValues);
end;

/// <summary>Meldet das Modul ab und vergisst es: Die Registry merkt sich angemeldete Module über das Abmelden hinaus
/// (bekannte Module); ohne Vergessen bliebe der Eintrag bis Programmende und zählte als Leck des Tests.</summary>
procedure UnregisterValues;
begin
  AtlasModuleRegistry.UnregisterModule(cModuleId);
  AtlasModuleRegistry.ForgetModule(cModuleId);
end;

{ TAtlasHoverDebugSourceTests }

procedure TAtlasHoverDebugSourceTests.WithoutModuleNothing;
var
  mDetails: IAtlasDebugValueDetails;
begin
  Assert.IsTrue(TAtlasHoverDebugSource.Current = nil, 'ohne Modul keine Quelle');
  Assert.IsFalse(TAtlasHoverDebugSource.Details(mDetails), 'ohne Modul keine Ergänzungen');
  Assert.IsTrue(mDetails = nil);
end;

procedure TAtlasHoverDebugSourceTests.ModuleProvidesSourceAndDetails;
var
  mValues: IAtlasDebugValueSource;
  mDetails: IAtlasDebugValueDetails;
  mFound: IAtlasDebugValueSource;
begin
  mValues := TFakeValues.Create;
  RegisterValues(mValues);
  try
    mFound := TAtlasHoverDebugSource.Current;
    Assert.IsTrue(mFound = mValues, 'Quelle des Moduls');
    Assert.IsTrue(TAtlasHoverDebugSource.Details(mDetails), 'Ergänzungen des Moduls');
    Assert.IsFalse(mDetails.SideEffectsAllowed, 'Ergänzungen der Fälschung');
  finally
    mFound := nil;
    mDetails := nil;
    UnregisterValues;
  end;
end;

procedure TAtlasHoverDebugSourceTests.UnregisteredModuleIsGone;
var
  mValues: IAtlasDebugValueSource;
  mDetails: IAtlasDebugValueDetails;
begin
  mValues := TFakeValues.Create;
  RegisterValues(mValues);
  UnregisterValues;
  Assert.IsTrue(TAtlasHoverDebugSource.Current = nil, 'abgemeldet: keine Quelle');
  Assert.IsFalse(TAtlasHoverDebugSource.Details(mDetails), 'abgemeldet: keine Ergänzungen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHoverDebugSourceTests);

end.
