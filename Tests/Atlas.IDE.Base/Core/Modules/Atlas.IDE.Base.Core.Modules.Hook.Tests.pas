unit Atlas.IDE.Base.Core.Modules.Hook.Tests;

// Haken eines Moduls bei Base (Modulregel 4): Lösen nimmt ihn genau einmal zurück, spätestens beim Abmelden des Moduls;
// dazu die Plätze in Core, die ihre Anmeldung so liefern.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasModuleHookTests = class
  public
    [Test]
    procedure RevokeUndoesOnce;
    [Test]
    procedure UnregisterUndoesOpenHook;
    [Test]
    procedure ClosedScopeUndoesAtOnce;
    /// <summary>Marken, Haken der Zeilenhistorie und Fenster mit Verlauf sind nach dem Abmelden des Moduls weg.
    /// </summary>
    [Test]
    procedure UnregisterClearsPlacesInCore;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.MouseHistory,
  Atlas.IDE.Base.Core.LineChanges,
  Atlas.IDE.Base.Core.MouseHistory,
  Atlas.IDE.Base.Core.Modules.Hook,
  Atlas.IDE.Base.Core.Modules.Registry;

type
  TFakeModule = class(TInterfacedObject, IAtlasModule)
  private
    FId: string;
  public
    constructor Create(const AId: string);
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
  end;

  /// <summary>Zählt, wie oft der Haken zurückgenommen wurde.</summary>
  TCounter = class
  public
    Undone: Integer;
    function Undo: TProc;
  end;

{ TFakeModule }

constructor TFakeModule.Create(const AId: string);
begin
  inherited Create;
  FId := AId;
end;

function TFakeModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := FId;
end;

procedure TFakeModule.Start;
begin
end;

procedure TFakeModule.Stop;
begin
end;

function TFakeModule.IsActive: Boolean;
begin
  Result := False;
end;

{ TCounter }

function TCounter.Undo: TProc;
begin
  Result :=
    procedure
    begin
      Inc(Undone);
    end;
end;

{ TAtlasModuleHookTests }

procedure TAtlasModuleHookTests.RevokeUndoesOnce;
var
  mCounter: TCounter;
  mHook: IAtlasRegistration;
begin
  mCounter := TCounter.Create;
  try
    mHook := TAtlasModuleHook.Own(nil, mCounter.Undo());
    Assert.AreEqual(0, mCounter.Undone);
    mHook.Revoke;
    mHook.Revoke;
    Assert.AreEqual(1, mCounter.Undone);
    Assert.IsTrue(mHook.IsRevoked);
  finally
    mCounter.Free;
  end;
end;

procedure TAtlasModuleHookTests.UnregisterUndoesOpenHook;
var
  mCounter: TCounter;
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
begin
  mCounter := TCounter.Create;
  try
    mRegistry := TAtlasModuleRegistry.Create;
    mScope := mRegistry.RegisterModule(TFakeModule.Create('atlas.a') as IAtlasModule);
    TAtlasModuleHook.Own(mScope, mCounter.Undo());
    TAtlasModuleHook.Own(mScope, mCounter.Undo()).Revoke;
    Assert.AreEqual(1, mCounter.Undone, 'nur der gelöste');
    mRegistry.UnregisterModule('atlas.a');
    Assert.AreEqual(2, mCounter.Undone, 'der offene beim Abmelden, der gelöste nicht noch einmal');
  finally
    mCounter.Free;
  end;
end;

procedure TAtlasModuleHookTests.ClosedScopeUndoesAtOnce;
var
  mCounter: TCounter;
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
begin
  mCounter := TCounter.Create;
  try
    mRegistry := TAtlasModuleRegistry.Create;
    mScope := mRegistry.RegisterModule(TFakeModule.Create('atlas.a') as IAtlasModule);
    mRegistry.UnregisterModule('atlas.a');
    TAtlasModuleHook.Own(mScope, mCounter.Undo());
    Assert.AreEqual(1, mCounter.Undone);
  finally
    mCounter.Free;
  end;
end;

procedure TAtlasModuleHookTests.UnregisterClearsPlacesInCore;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mMarks: IAtlasLineChanges;
  mHooks: TAtlasBlameHooks;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mScope := mRegistry.RegisterModule(TFakeModule.Create('atlas.a') as IAtlasModule);
  mMarks := TAtlasNullLineChanges.Create;
  mHooks := Default(TAtlasBlameHooks);
  mHooks.Suffix :=
    function(AMessage: string): string
    begin
      Result := AMessage;
    end;
  TAtlasLineChangeMarks.Provide(mScope, mMarks);
  TAtlasLineChangeMarks.ProvideBlameHooks(mScope, mHooks);
  TAtlasMouseHistory.Provide(mScope,
    function(AWindow: THandle; AForward: Boolean): Boolean
    begin
      Result := True;
    end);
  Assert.IsTrue(TAtlasLineChangeMarks.Available);
  Assert.IsTrue(Assigned(TAtlasLineChangeMarks.BlameHooks.Suffix));
  Assert.IsTrue(TAtlasMouseHistory.Route(1, True));
  mRegistry.UnregisterModule('atlas.a');
  Assert.IsFalse(TAtlasLineChangeMarks.Available);
  Assert.IsFalse(Assigned(TAtlasLineChangeMarks.BlameHooks.Suffix));
  Assert.IsFalse(TAtlasMouseHistory.Route(1, True));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasModuleHookTests);

end.
