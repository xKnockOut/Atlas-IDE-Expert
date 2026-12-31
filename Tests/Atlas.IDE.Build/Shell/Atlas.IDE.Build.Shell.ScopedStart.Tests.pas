unit Atlas.IDE.Build.Shell.ScopedStart.Tests;

// Start eines Teils mit dem Scope des Moduls: gebunden wird nur, gerufen erst beim Start, und jedes Mal mit demselben
// Scope.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasScopedStartTests = class
  public
    [Test]
    procedure BindingRunsNothingYet;
    [Test]
    procedure EveryStartGetsTheBoundScope;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Build.Shell.ScopedStart;

type
  /// <summary>Scope, der nur seine Kennung nennt.</summary>
  TNamedScope = class(TInterfacedObject, IAtlasModuleScope)
  public
    function ModuleId: string;
    function IsOpen: Boolean;
    procedure Own(const ARegistration: IAtlasRegistration);
    function Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
    function Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
  end;

function TNamedScope.ModuleId: string;
begin
  Result := 'atlas.probe';
end;

function TNamedScope.IsOpen: Boolean;
begin
  Result := True;
end;

procedure TNamedScope.Own(const ARegistration: IAtlasRegistration);
begin
end;

function TNamedScope.Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
begin
  Result := nil;
end;

function TNamedScope.Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
begin
  Result := nil;
end;

/// <summary>Bindet einen Start, der die Kennung seines Scopes anhängt, ruft ihn ATimes mal und liefert die Spur.
/// </summary>
function TraceOf(ATimes: Integer): string;
var
  mTrace: string;
  mScope: IAtlasModuleScope;
  mStart: TAtlasScopeStart;
  mBound: TProc;
  mIndex: Integer;
begin
  mTrace := '';
  mScope := TNamedScope.Create;
  mStart :=
    procedure(const AScope: IAtlasModuleScope)
    begin
      mTrace := mTrace + AScope.ModuleId + ';';
    end;
  mBound := TAtlasScopedStart.Bind(mStart, mScope);
  for mIndex := 1 to ATimes do
  begin
    mBound();
  end;
  Result := mTrace;
end;

{ TAtlasScopedStartTests }

procedure TAtlasScopedStartTests.BindingRunsNothingYet;
begin
  Assert.AreEqual('', TraceOf(0));
end;

procedure TAtlasScopedStartTests.EveryStartGetsTheBoundScope;
begin
  Assert.AreEqual('atlas.probe;atlas.probe;', TraceOf(2), 'auch nach Stop und erneutem Start');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScopedStartTests);

end.
