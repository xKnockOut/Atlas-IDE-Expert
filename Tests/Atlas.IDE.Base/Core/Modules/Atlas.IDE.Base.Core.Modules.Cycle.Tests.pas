/// <summary>Module in der laufenden IDE ab- und wieder anmelden (#3926): Liste der Module, Schritte, späte Aufrufe und
/// Vergleich mit vorher.</summary>
unit Atlas.IDE.Base.Core.Modules.Cycle.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ModuleCycle,
  Atlas.IDE.Base.Core.Modules.Registry;

type
  /// <summary>Ein Testmodul mit zwei Teilen und einem Befehl an einer eigenen Registry.</summary>
  [TestFixture]
  TModuleCycleTests = class
  private
    FRegistry: TAtlasModuleRegistry;
    FRegistryRef: IAtlasModuleRegistry;
    FScope: IAtlasModuleScope;
    FCycle: IAtlasModuleCycle;
    /// <summary>Wie oft das Modul an- und abgemeldet wurde.</summary>
    FEntered: Integer;
    FLeft: Integer;
    /// <summary>Base lässt das Modul nicht zu.</summary>
    FRefused: Boolean;
    /// <summary>Fehler beim An- bzw. Abmelden.</summary>
    FFailEnter: Boolean;
    FFailLeave: Boolean;
    /// <summary>Fehler beim Anmelden erst, wenn das Modul schon in der Registry steht.</summary>
    FFailLate: Boolean;
    /// <summary>Fehler beim Abmelden, bevor das Modul die Registry verlässt.</summary>
    FRefuseLeave: Boolean;
    /// <summary>Der zweite Teil läuft nach dem Anmelden nicht.</summary>
    FSecondStays: Boolean;
    /// <summary>Der Befehl fehlt bei der nächsten Anmeldung.</summary>
    FWithoutCommands: Boolean;
    /// <summary>Package des Testmoduls: das Testprogramm.</summary>
    FHandle: NativeUInt;
    /// <summary>Teil AName, das läuft, wenn AActive es sagt.</summary>
    function Part(const AName: string; const AActive: TFunc<Boolean>): IAtlasFeaturePart;
    /// <summary>Meldet das Modul an.</summary>
    function EnterModule: Boolean;
    /// <summary>Meldet das Modul ab.</summary>
    procedure LeaveModule;
    /// <summary>EnterModule und LeaveModule über TAtlasModuleEntries.Load.</summary>
    procedure Enter;
    /// <summary>TAtlasModuleEntries.Unload.</summary>
    procedure Leave;
    /// <summary>Methode im Package des Testmoduls.</summary>
    function OwnCode: TProc;
    /// <summary>Ist AId in der Liste der Module?</summary>
    function Listed(const AId: string): Boolean;
    /// <summary>Erwartet AStep als Ergebnis AActual.</summary>
    procedure Expect(AStep, AActual: TAtlasModuleStep);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EnteredModuleIsListedUntilItLeaves;
    [Test]
    procedure RefusedModuleIsNotListed;
    [Test]
    procedure UnloadAndLoadUseTheModulesOwnWay;
    [Test]
    procedure UnknownModuleIsUnknown;
    [Test]
    procedure RepeatedStepsChangeNothing;
    [Test]
    procedure FailedUnloadIsReported;
    [Test]
    procedure RefusedLoadIsReported;
    [Test]
    procedure FailedLoadIsReported;
    /// <summary>Ein halb angemeldetes Modul gilt nicht als geladen: Der nächste Versuch meldet es ganz an.</summary>
    [Test]
    procedure HalfLoadedModuleIsTakenBack;
    /// <summary>Scheitert auch das Zurücknehmen, nimmt Base das Modul selbst aus der Registry.</summary>
    [Test]
    procedure HalfLoadedModuleGoesEvenIfLeavingFails;
    [Test]
    procedure CallsCountOnlyWhileUnloaded;
    [Test]
    procedure SecondCycleStartsAtZero;
    /// <summary>Das Package geht mitten im Szenario: Die Beobachtung endet mit ihm.</summary>
    [Test]
    procedure LeavingWhileUnloadedEndsTheWatch;
    [Test]
    procedure SameStateHasNoChanges;
    [Test]
    procedure StoppedPartIsAChange;
    [Test]
    procedure MissingContributionIsAChange;
    [Test]
    procedure UnloadedModuleIsAChange;
    [Test]
    procedure NeverUnloadedHasNoChanges;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Internals.CodeOwner,
  Atlas.Plugin.Diagnostics.Contract.LateCalls,
  Atlas.Plugin.Diagnostics.LateCalls,
  Atlas.IDE.Base.Core.Modules.Cycle,
  Atlas.IDE.Base.Core.Modules.Entries,
  Atlas.IDE.Base.Core.Modules.FeatureParts;

const
  cId = 'test.cycle';

type
  /// <summary>Das Testmodul: ein Befehl, sonst nur seine Teile.</summary>
  TCycleModule = class(TInterfacedObject, IAtlasModule, IAtlasCommandSource)
  private
    FHandle: NativeUInt;
  public
    /// <summary>Modul im Package AHandle.</summary>
    constructor Create(AHandle: NativeUInt);
    /// <inheritdoc/>
    function Info: TAtlasModuleInfo;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function IsActive: Boolean;
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
  end;

{ TCycleModule }

constructor TCycleModule.Create(AHandle: NativeUInt);
begin
  inherited Create;
  FHandle := AHandle;
end;

function TCycleModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := cId;
  Result.Name := 'Test';
  Result.Handle := FHandle;
end;

procedure TCycleModule.Start;
begin
  // Nichts zu starten.
end;

procedure TCycleModule.Stop;
begin
  // Nichts zu stoppen.
end;

function TCycleModule.IsActive: Boolean;
begin
  Result := False;
end;

function TCycleModule.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := nil;
end;

{ TModuleCycleTests }

procedure TModuleCycleTests.Setup;
var
  mOwn: TProc;
  mSource: TFunc<TAtlasModuleRegistry>;
begin
  FEntered := 0;
  FLeft := 0;
  FRefused := False;
  FFailEnter := False;
  FFailLeave := False;
  FFailLate := False;
  FRefuseLeave := False;
  FSecondStays := False;
  FWithoutCommands := False;
  mOwn := OwnCode();
  FHandle := TAtlasCodeOwner.ModuleOf(mOwn);
  FRegistry := TAtlasModuleRegistry.Create;
  FRegistryRef := FRegistry;
  mSource :=
    function: TAtlasModuleRegistry
    begin
      Result := FRegistry;
    end;
  FCycle := TAtlasModuleCycle.Create(mSource,
    procedure(AModuleId: string)
    begin
      FRegistry.UnregisterModule(AModuleId);
    end);
end;

procedure TModuleCycleTests.TearDown;
begin
  FFailLeave := False;
  Leave;
  FCycle := nil;
  FRegistryRef := nil;
  FRegistry := nil;
end;

function TModuleCycleTests.Part(const AName: string; const AActive: TFunc<Boolean>): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.AtLevel(AName, TAtlasSafeLevel.Normal, AActive, nil, nil);
end;

function TModuleCycleTests.EnterModule: Boolean;
var
  mModule: IAtlasModule;
begin
  Inc(FEntered);
  if FFailEnter then
  begin
    raise EInvalidOpException.Create('Anmelden');
  end;
  Result := not FRefused;
  if not Result then
  begin
    Exit;
  end;
  mModule := TCycleModule.Create(FHandle);
  FScope := FRegistryRef.RegisterModule(mModule);
  if FFailLate then
  begin
    raise EInvalidOpException.Create('Beiträge');
  end;
  FScope.Provide(IAtlasFeaturePart, Part('First',
    function: Boolean
    begin
      Result := True;
    end));
  FScope.Provide(IAtlasFeaturePart, Part('Second',
    function: Boolean
    begin
      Result := not FSecondStays;
    end));
  if not FWithoutCommands then
  begin
    FScope.Provide(IAtlasCommandSource, mModule);
  end;
end;

procedure TModuleCycleTests.LeaveModule;
begin
  Inc(FLeft);
  if FRefuseLeave then
  begin
    raise EInvalidOpException.Create('Abmelden');
  end;
  FScope := nil;
  Assert.AreEqual(0, Integer(Length(FRegistryRef.UnregisterModule(cId))), 'Fehler beim Abmelden');
  if FFailLeave then
  begin
    raise EInvalidOpException.Create('Abmelden');
  end;
end;

procedure TModuleCycleTests.Enter;
begin
  TAtlasModuleEntries.Load(cId,
    function: Boolean
    begin
      Result := EnterModule;
    end,
    procedure
    begin
      LeaveModule;
    end);
end;

procedure TModuleCycleTests.Leave;
begin
  TAtlasModuleEntries.Unload(cId, FHandle,
    procedure
    begin
      LeaveModule;
    end);
end;

function TModuleCycleTests.OwnCode: TProc;
begin
  Result :=
    procedure
    begin
      Inc(FEntered);
    end;
end;

function TModuleCycleTests.Listed(const AId: string): Boolean;
var
  mId: string;
begin
  Result := False;
  for mId in FCycle.Modules do
  begin
    Result := Result or (mId = AId);
  end;
end;

procedure TModuleCycleTests.Expect(AStep, AActual: TAtlasModuleStep);
begin
  Assert.AreEqual(Ord(AStep), Ord(AActual));
end;

procedure TModuleCycleTests.EnteredModuleIsListedUntilItLeaves;
begin
  Assert.IsFalse(Listed(cId));
  Enter;
  Assert.IsTrue(Listed(cId));
  Assert.IsTrue(FCycle.IsLoaded(cId));
  Leave;
  Assert.IsFalse(Listed(cId));
  Assert.IsFalse(FCycle.IsLoaded(cId));
  Assert.AreEqual(1, FEntered);
  Assert.AreEqual(1, FLeft);
end;

procedure TModuleCycleTests.RefusedModuleIsNotListed;
begin
  FRefused := True;
  Enter;
  Assert.IsFalse(Listed(cId));
end;

procedure TModuleCycleTests.UnloadAndLoadUseTheModulesOwnWay;
begin
  Enter;
  Expect(TAtlasModuleStep.Done, FCycle.Unload(cId));
  Assert.IsFalse(FCycle.IsLoaded(cId));
  Assert.IsTrue(Listed(cId), 'abgemeldet, aber weiter bekannt');
  Assert.AreEqual(1, FLeft);
  Expect(TAtlasModuleStep.Done, FCycle.Load(cId));
  Assert.IsTrue(FCycle.IsLoaded(cId));
  Assert.AreEqual(2, FEntered);
end;

procedure TModuleCycleTests.UnknownModuleIsUnknown;
begin
  Expect(TAtlasModuleStep.Unknown, FCycle.Unload('test.none'));
  Expect(TAtlasModuleStep.Unknown, FCycle.Load('test.none'));
  Assert.AreEqual(0, Integer(Length(FCycle.LateCalls('test.none'))));
  Assert.AreEqual(0, Integer(Length(FCycle.Changes('test.none'))));
end;

procedure TModuleCycleTests.RepeatedStepsChangeNothing;
begin
  Enter;
  Expect(TAtlasModuleStep.Unchanged, FCycle.Load(cId));
  FCycle.Unload(cId);
  Expect(TAtlasModuleStep.Unchanged, FCycle.Unload(cId));
  Assert.AreEqual(1, FEntered);
  Assert.AreEqual(1, FLeft);
end;

procedure TModuleCycleTests.FailedUnloadIsReported;
begin
  Enter;
  FFailLeave := True;
  Expect(TAtlasModuleStep.Failed, FCycle.Unload(cId));
  FFailLeave := False;
  Expect(TAtlasModuleStep.Done, FCycle.Load(cId));
  Assert.IsTrue(FCycle.IsLoaded(cId));
end;

procedure TModuleCycleTests.RefusedLoadIsReported;
begin
  Enter;
  FCycle.Unload(cId);
  FRefused := True;
  Expect(TAtlasModuleStep.Failed, FCycle.Load(cId));
  FRefused := False;
  Expect(TAtlasModuleStep.Done, FCycle.Load(cId));
end;

procedure TModuleCycleTests.FailedLoadIsReported;
begin
  Enter;
  FCycle.Unload(cId);
  FFailEnter := True;
  Expect(TAtlasModuleStep.Failed, FCycle.Load(cId));
  Assert.IsFalse(FCycle.IsLoaded(cId));
end;

procedure TModuleCycleTests.HalfLoadedModuleIsTakenBack;
begin
  Enter;
  FCycle.Unload(cId);
  FFailLate := True;
  Expect(TAtlasModuleStep.Failed, FCycle.Load(cId));
  Assert.IsFalse(FCycle.IsLoaded(cId), 'zurückgenommen');
  FFailLate := False;
  Expect(TAtlasModuleStep.Done, FCycle.Load(cId));
  Assert.AreEqual('', string.Join('|', FCycle.Changes(cId)));
end;

procedure TModuleCycleTests.HalfLoadedModuleGoesEvenIfLeavingFails;
begin
  Enter;
  FCycle.Unload(cId);
  FFailLate := True;
  FRefuseLeave := True;
  Expect(TAtlasModuleStep.Failed, FCycle.Load(cId));
  FRefuseLeave := False;
  FScope := nil;
  Assert.IsFalse(FCycle.IsLoaded(cId));
end;

procedure TModuleCycleTests.CallsCountOnlyWhileUnloaded;
var
  mOwn: TProc;
  mCalls: TArray<TAtlasLateCall>;
begin
  mOwn := OwnCode();
  Enter;
  TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mOwn);
  FCycle.Unload(cId);
  Assert.AreEqual(0, Integer(Length(FCycle.LateCalls(cId))), 'vor dem Abmelden');
  TAtlasLateCalls.Note(TAtlasLateCallKind.Answer, mOwn);
  Assert.AreEqual(1, Integer(Length(FCycle.LateCalls(cId))), 'während es abgemeldet ist');
  FCycle.Load(cId);
  TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mOwn);
  mCalls := FCycle.LateCalls(cId);
  Assert.AreEqual(1, Integer(Length(mCalls)), 'nach dem Anmelden bleibt das Ergebnis');
  Assert.AreEqual(Ord(TAtlasLateCallKind.Answer), Ord(mCalls[0].Kind));
  Assert.IsFalse(TAtlasLateCalls.Watching);
end;

procedure TModuleCycleTests.SecondCycleStartsAtZero;
var
  mOwn: TProc;
begin
  mOwn := OwnCode();
  Enter;
  FCycle.Unload(cId);
  TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mOwn);
  FCycle.Load(cId);
  FCycle.Unload(cId);
  Assert.AreEqual(0, Integer(Length(FCycle.LateCalls(cId))));
  FCycle.Load(cId);
  Assert.AreEqual(0, Integer(Length(FCycle.LateCalls(cId))));
end;

procedure TModuleCycleTests.LeavingWhileUnloadedEndsTheWatch;
begin
  Enter;
  FCycle.Unload(cId);
  Assert.IsTrue(TAtlasLateCalls.Watching);
  Leave;
  Assert.IsFalse(TAtlasLateCalls.Watching);
  Expect(TAtlasModuleStep.Unknown, FCycle.Load(cId));
end;

procedure TModuleCycleTests.SameStateHasNoChanges;
begin
  Enter;
  FCycle.Unload(cId);
  FCycle.Load(cId);
  Assert.AreEqual('', string.Join('|', FCycle.Changes(cId)));
end;

procedure TModuleCycleTests.StoppedPartIsAChange;
begin
  Enter;
  FCycle.Unload(cId);
  FSecondStays := True;
  FCycle.Load(cId);
  Assert.AreEqual('missing part Second', string.Join('|', FCycle.Changes(cId)));
end;

procedure TModuleCycleTests.MissingContributionIsAChange;
begin
  Enter;
  FCycle.Unload(cId);
  FWithoutCommands := True;
  FCycle.Load(cId);
  Assert.AreEqual('missing contribution ' + GUIDToString(IAtlasCommandSource), string.Join('|', FCycle.Changes(cId)));
  FCycle.Unload(cId);
  FWithoutCommands := False;
  FCycle.Load(cId);
  Assert.AreEqual('extra contribution ' + GUIDToString(IAtlasCommandSource), string.Join('|', FCycle.Changes(cId)));
end;

procedure TModuleCycleTests.UnloadedModuleIsAChange;
begin
  Enter;
  FCycle.Unload(cId);
  Assert.AreEqual('not registered', string.Join('|', FCycle.Changes(cId)));
end;

procedure TModuleCycleTests.NeverUnloadedHasNoChanges;
begin
  Enter;
  Assert.AreEqual(0, Integer(Length(FCycle.Changes(cId))));
end;

initialization
  TDUnitX.RegisterTestFixture(TModuleCycleTests);

end.
