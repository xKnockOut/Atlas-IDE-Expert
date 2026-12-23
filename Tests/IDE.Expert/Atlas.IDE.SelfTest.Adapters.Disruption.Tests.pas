unit Atlas.IDE.SelfTest.Adapters.Disruption.Tests;

// Tests für das absichtliche Stören der IDE (#3926, #4013): Module ab- und anmelden, Packages entladen, Störungen
// bereitstellen und am Ende alles zurückstellen, auch wenn etwas davon misslingt.

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.IDE.Base.Foundation.FaultInjection,
  Atlas.IDE.Base.Foundation.ModuleCycle,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Adapters.Disruption;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasIdeDisruptionTests = class
  private
    FCalls: TList<string>;
    FHost: TAtlasDisruptionHost;
    FCycle: IAtlasModuleCycle;
    FServer: IAtlasServerFault;
    FInjection: IAtlasFaultInjection;
    FDisruption: IAtlasScenarioDisruption;
    FNow: Int64;
    FPackageError: string;
    /// <summary>Legt das Ziel mit den Teilen aus FHost an.</summary>
    procedure Build;
    /// <summary>Eine Störung AKind für AName.</summary>
    function Fault(AKind: TAtlasFaultKind; const AName: string; AMs: Integer): TAtlasFault;
    /// <summary>Alle Aufrufe mit Komma.</summary>
    function CallText: string;
    /// <summary>Trägt der angemeldete Vorrat eine Störung AKind für AName?</summary>
    function Pending(AKind: TAtlasFaultKind; const AName: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Der Selbsttest nennt sich selbst nicht und lässt sich nicht abmelden.</summary>
    [Test]
    procedure OwnModuleIsLeftOut;
    /// <summary>Ohne das Angebot von Base gibt es keine Module, und Abmelden nennt den Grund.</summary>
    [Test]
    procedure WithoutCycleNothingCanBeUnloaded;
    /// <summary>Abmelden schaltet vorher die Zeitgeber-Erkennung ein; Anmelden geht denselben Weg zurück.</summary>
    [Test]
    procedure UnloadsAndLoadsThroughBase;
    /// <summary>Unbekannt, schon in diesem Zustand und gescheitert haben je einen eigenen Grund mit dem Modul.
    /// </summary>
    [Test]
    procedure EveryRefusalNamesModuleAndReason;
    /// <summary>Scheitert das Abmelden, nachdem das Modul schon weg ist, holt Restore es trotzdem zurück.</summary>
    [Test]
    procedure RestoreBringsBackAHalfUnloadedModule;
    /// <summary>„package“ entlädt das Package; dessen Modul kommt mit dem Package zurück.</summary>
    [Test]
    procedure WholePackageGoesThroughThePackage;
    /// <summary>Der Grund, aus dem ein Package sich nicht entladen lässt, kommt an.</summary>
    [Test]
    procedure PackageErrorIsPassedOn;
    /// <summary>Bricht das Entladen des Packages mittendrin ab, lädt Restore es trotzdem wieder.</summary>
    [Test]
    procedure RestoreLoadsAHalfUnloadedPackage;
    /// <summary>Die erste Störung meldet den Vorrat an, weitere nehmen denselben.</summary>
    [Test]
    procedure FirstFaultProvidesThePlanOnce;
    /// <summary>„server.kill“ beendet den Server und hebt ein Zurückhalten seiner Antworten auf.</summary>
    [Test]
    procedure ServerKillEndsTheStall;
    /// <summary>Weigert sich Base, den Server zu beenden, kommt der Grund an.</summary>
    [Test]
    procedure RefusedServerKillNamesTheReason;
    /// <summary>Lässt sich der Vorrat nicht anmelden, scheitert die Störung mit Grund.</summary>
    [Test]
    procedure FaultFailsWithoutRegistration;
    /// <summary>Restore verwirft die Störungen, meldet den Vorrat ab, holt Module und Packages zurück.</summary>
    [Test]
    procedure RestoreUndoesEverything;
    /// <summary>Ohne vorherige Störung tut Restore nichts und gelingt.</summary>
    [Test]
    procedure RestoreWithoutDisruptionIsQuiet;
    /// <summary>Misslingt ein Teil, kommen die übrigen trotzdem zurück; der Grund nennt das Modul.</summary>
    [Test]
    procedure RestoreGoesOnAfterAFailure;
    /// <summary>Was wieder da ist, rührt Restore nicht noch einmal an.</summary>
    [Test]
    procedure RestoreSkipsWhatIsBack;
    /// <summary>Eine Ausnahme beim Zurückstellen wird zum Grund und nie zur Ausnahme.</summary>
    [Test]
    procedure RestoreNeverRaises;
    /// <summary>Fällt das Ziel ohne Restore weg, stellt es vorher zurück.</summary>
    [Test]
    procedure DestroyRestores;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract.LateCalls,
  Atlas.Plugin.Registration.Contract;

const
  cOwn = 'atlas.selftest';
  cNotes = 'atlas.notes';
  cTests = 'atlas.tests';
  cBroken = 'atlas.broken';
  /// <summary>Meldet sich ab, meldet dabei aber einen Fehler.</summary>
  cHalf = 'atlas.half';

type
  /// <summary>Base ohne IDE: kennt die Module Selbsttest, Notizen, Tests, eins, das sich nicht anmelden lässt, und
  /// eins, dessen Abmelden mit einem Fehler endet.</summary>
  TFakeCycle = class(TInterfacedObject, IAtlasModuleCycle)
  private
    FCalls: TList<string>;
    FGone: TArray<string>;
    function IsKnown(const AModuleId: string): Boolean;
  public
    constructor Create(ACalls: TList<string>);
    function Modules: TArray<string>;
    function IsLoaded(const AModuleId: string): Boolean;
    function Unload(const AModuleId: string): TAtlasModuleStep;
    function Load(const AModuleId: string): TAtlasModuleStep;
    function LateCalls(const AModuleId: string): TArray<TAtlasLateCall>;
    function Changes(const AModuleId: string): TArray<string>;
  end;

  /// <summary>Beendet den Server, solange Reason leer ist.</summary>
  TFakeServer = class(TInterfacedObject, IAtlasServerFault)
  private
    FCalls: TList<string>;
    FReason: string;
  public
    constructor Create(ACalls: TList<string>; const AReason: string);
    function KillServer(out AError: string): Boolean;
    function Restarted: Boolean;
  end;

  /// <summary>Anmeldung des Vorrats, zeichnet das Lösen auf.</summary>
  TFakeRegistration = class(TInterfacedObject, IAtlasRegistration)
  private
    FCalls: TList<string>;
    FRevoked: Boolean;
  public
    constructor Create(ACalls: TList<string>);
    procedure Revoke;
    function IsRevoked: Boolean;
  end;

{ TFakeCycle }

constructor TFakeCycle.Create(ACalls: TList<string>);
begin
  inherited Create;
  FCalls := ACalls;
end;

function TFakeCycle.IsKnown(const AModuleId: string): Boolean;
var
  mModule: string;
begin
  Result := False;
  for mModule in Modules do
  begin
    Result := Result or (mModule = AModuleId);
  end;
end;

function TFakeCycle.Modules: TArray<string>;
begin
  Result := TArray<string>.Create(cOwn, cNotes, cTests, cBroken, cHalf);
end;

function TFakeCycle.IsLoaded(const AModuleId: string): Boolean;
var
  mGone: string;
begin
  Result := IsKnown(AModuleId);
  for mGone in FGone do
  begin
    Result := Result and (mGone <> AModuleId);
  end;
end;

function TFakeCycle.Unload(const AModuleId: string): TAtlasModuleStep;
begin
  FCalls.Add('unload ' + AModuleId);
  if not IsKnown(AModuleId) then
  begin
    Exit(TAtlasModuleStep.Unknown);
  end;
  if not IsLoaded(AModuleId) then
  begin
    Exit(TAtlasModuleStep.Unchanged);
  end;
  FGone := FGone + TArray<string>.Create(AModuleId);
  Result := TAtlasModuleStep.Done;
  if AModuleId = cHalf then
  begin
    Result := TAtlasModuleStep.Failed;
  end;
end;

function TFakeCycle.Load(const AModuleId: string): TAtlasModuleStep;
var
  mGone: string;
  mRest: TArray<string>;
begin
  FCalls.Add('load ' + AModuleId);
  if AModuleId = cBroken then
  begin
    Exit(TAtlasModuleStep.Failed);
  end;
  if IsLoaded(AModuleId) then
  begin
    Exit(TAtlasModuleStep.Unchanged);
  end;
  mRest := nil;
  for mGone in FGone do
  begin
    if mGone <> AModuleId then
    begin
      mRest := mRest + TArray<string>.Create(mGone);
    end;
  end;
  FGone := mRest;
  Result := TAtlasModuleStep.Done;
end;

function TFakeCycle.LateCalls(const AModuleId: string): TArray<TAtlasLateCall>;
begin
  Result := nil;
end;

function TFakeCycle.Changes(const AModuleId: string): TArray<string>;
begin
  Result := nil;
end;

{ TFakeServer }

constructor TFakeServer.Create(ACalls: TList<string>; const AReason: string);
begin
  inherited Create;
  FCalls := ACalls;
  FReason := AReason;
end;

function TFakeServer.KillServer(out AError: string): Boolean;
begin
  FCalls.Add('kill');
  AError := FReason;
  Result := FReason = '';
end;

function TFakeServer.Restarted: Boolean;
begin
  Result := False;
end;

{ TFakeRegistration }

constructor TFakeRegistration.Create(ACalls: TList<string>);
begin
  inherited Create;
  FCalls := ACalls;
end;

procedure TFakeRegistration.Revoke;
begin
  FRevoked := True;
  FCalls.Add('revoke');
end;

function TFakeRegistration.IsRevoked: Boolean;
begin
  Result := FRevoked;
end;

{ TAtlasIdeDisruptionTests }

procedure TAtlasIdeDisruptionTests.Setup;
begin
  FCalls := TList<string>.Create;
  FNow := 1000;
  FPackageError := '';
  FCycle := TFakeCycle.Create(FCalls);
  FServer := TFakeServer.Create(FCalls, '');
  FHost := Default(TAtlasDisruptionHost);
  FHost.OwnModule := cOwn;
  FHost.NowMs :=
    function: Int64
    begin
      Result := FNow;
    end;
  FHost.Cycle :=
    function: IAtlasModuleCycle
    begin
      Result := FCycle;
    end;
  FHost.ServerFault :=
    function: IAtlasServerFault
    begin
      Result := FServer;
    end;
  FHost.Provide :=
    function(AInjection: IAtlasFaultInjection): IAtlasRegistration
    begin
      FCalls.Add('provide');
      FInjection := AInjection;
      Result := TFakeRegistration.Create(FCalls);
    end;
  FHost.WatchTimers :=
    procedure(AOn: Boolean)
    begin
      FCalls.Add('watch ' + BoolToStr(AOn, True).ToLower);
    end;
  FHost.UnloadPackage :=
    function(const AModuleId: string; out AError: string): Boolean
    begin
      FCalls.Add('unload package ' + AModuleId);
      AError := FPackageError;
      Result := AError = '';
    end;
  FHost.LoadPackage :=
    function(const AModuleId: string; out AError: string): Boolean
    begin
      FCalls.Add('load package ' + AModuleId);
      AError := FPackageError;
      Result := AError = '';
    end;
  Build;
end;

procedure TAtlasIdeDisruptionTests.TearDown;
begin
  FDisruption := nil;
  FHost := Default(TAtlasDisruptionHost);
  FInjection := nil;
  FServer := nil;
  FCycle := nil;
  FreeAndNil(FCalls);
  FPackageError := '';
end;

procedure TAtlasIdeDisruptionTests.Build;
begin
  FDisruption := TAtlasIdeDisruption.Create(FHost);
end;

function TAtlasIdeDisruptionTests.Fault(AKind: TAtlasFaultKind; const AName: string; AMs: Integer): TAtlasFault;
begin
  Result := Default(TAtlasFault);
  Result.Kind := AKind;
  Result.Name := AName;
  Result.Ms := AMs;
  Result.Count := 1;
end;

function TAtlasIdeDisruptionTests.CallText: string;
begin
  Result := string.Join(',', FCalls.ToArray);
end;

function TAtlasIdeDisruptionTests.Pending(AKind: TAtlasFaultKind; const AName: string): Boolean;
var
  mFault: TAtlasFault;
begin
  Result := FInjection.Take(AKind, AName, mFault);
end;

procedure TAtlasIdeDisruptionTests.OwnModuleIsLeftOut;
var
  mError: string;
begin
  Assert.AreEqual('atlas.notes,atlas.tests,atlas.broken,atlas.half', string.Join(',', FDisruption.Modules));
  Assert.IsFalse(FDisruption.UnloadModule('Atlas.SelfTest', False, mError));
  Assert.Contains(mError, 'Atlas.SelfTest');
  Assert.IsFalse(FDisruption.UnloadModule(cOwn, True, mError));
  Assert.AreEqual('', CallText);
end;

procedure TAtlasIdeDisruptionTests.WithoutCycleNothingCanBeUnloaded;
var
  mError: string;
begin
  FCycle := nil;
  Assert.AreEqual(0, Integer(Length(FDisruption.Modules)));
  Assert.IsFalse(FDisruption.UnloadModule(cNotes, False, mError));
  Assert.AreNotEqual('', mError);
  Assert.IsFalse(FDisruption.LoadModule(cNotes, mError));
  Assert.AreNotEqual('', mError);
  Assert.AreEqual('', CallText);
end;

procedure TAtlasIdeDisruptionTests.UnloadsAndLoadsThroughBase;
var
  mError: string;
begin
  Assert.IsTrue(FDisruption.UnloadModule(cNotes, False, mError));
  Assert.AreEqual('', mError);
  Assert.AreEqual('watch true,unload atlas.notes', CallText);
  Assert.IsTrue(FDisruption.LoadModule(cNotes, mError));
  Assert.AreEqual('watch true,unload atlas.notes,load atlas.notes', CallText);
end;

procedure TAtlasIdeDisruptionTests.EveryRefusalNamesModuleAndReason;
var
  mUnknown, mUnchanged, mFailed: string;
begin
  Assert.IsFalse(FDisruption.UnloadModule('atlas.nowhere', False, mUnknown));
  Assert.IsFalse(FDisruption.LoadModule(cNotes, mUnchanged));
  Assert.IsFalse(FDisruption.LoadModule(cBroken, mFailed));
  Assert.Contains(mUnknown, 'atlas.nowhere');
  Assert.Contains(mUnchanged, cNotes);
  Assert.Contains(mFailed, cBroken);
  Assert.AreNotEqual(mUnknown.Replace('atlas.nowhere', ''), mUnchanged.Replace(cNotes, ''));
  Assert.AreNotEqual(mUnchanged.Replace(cNotes, ''), mFailed.Replace(cBroken, ''));
end;

procedure TAtlasIdeDisruptionTests.RestoreBringsBackAHalfUnloadedModule;
var
  mError: string;
begin
  Assert.IsFalse(FDisruption.UnloadModule(cHalf, False, mError));
  Assert.Contains(mError, cHalf);
  Assert.IsFalse(FCycle.IsLoaded(cHalf), 'abgemeldet');
  Assert.IsTrue(FDisruption.Restore(mError), mError);
  Assert.IsTrue(FCycle.IsLoaded(cHalf), 'zurück');
end;

procedure TAtlasIdeDisruptionTests.WholePackageGoesThroughThePackage;
var
  mError: string;
begin
  Assert.IsTrue(FDisruption.UnloadModule(cNotes, True, mError));
  Assert.IsTrue(FDisruption.LoadModule(cNotes, mError));
  Assert.AreEqual('unload package atlas.notes,load package atlas.notes', CallText);
end;

procedure TAtlasIdeDisruptionTests.PackageErrorIsPassedOn;
var
  mError: string;
begin
  FPackageError := 'still loaded';
  Assert.IsFalse(FDisruption.UnloadModule(cNotes, True, mError));
  Assert.AreEqual('still loaded', mError);
  Assert.IsTrue(FDisruption.Restore(mError), mError);
  Assert.AreEqual('unload package atlas.notes', CallText);
end;

procedure TAtlasIdeDisruptionTests.RestoreLoadsAHalfUnloadedPackage;
var
  mError: string;
begin
  FHost.UnloadPackage :=
    function(const AModuleId: string; out AError: string): Boolean
    begin
      FCycle.Unload(AModuleId);
      raise EInvalidOpException.Create('Finalisierung');
    end;
  Build;
  Assert.WillRaise(
    procedure
    begin
      FDisruption.UnloadModule(cNotes, True, mError);
    end, EInvalidOpException);
  Assert.IsTrue(FDisruption.Restore(mError), mError);
  Assert.AreEqual('unload atlas.notes,load package atlas.notes', CallText);
end;

procedure TAtlasIdeDisruptionTests.FirstFaultProvidesThePlanOnce;
var
  mError: string;
begin
  Assert.IsTrue(FDisruption.InjectFault(Fault(TAtlasFaultKind.ProviderThrow, 'Snippets', 0), mError));
  Assert.IsTrue(FDisruption.InjectFault(Fault(TAtlasFaultKind.TimerThrow, 'DesignerBar', 0), mError));
  Assert.AreEqual('provide', CallText);
  Assert.IsTrue(Pending(TAtlasFaultKind.ProviderThrow, 'Snippets'));
  Assert.IsTrue(Pending(TAtlasFaultKind.TimerThrow, 'DesignerBar'));
end;

procedure TAtlasIdeDisruptionTests.ServerKillEndsTheStall;
var
  mError: string;
begin
  Assert.IsTrue(FDisruption.InjectFault(Fault(TAtlasFaultKind.ServerStall, '', 60000), mError));
  Assert.IsTrue(Pending(TAtlasFaultKind.ServerStall, ''));
  Assert.IsTrue(FDisruption.InjectFault(Fault(TAtlasFaultKind.ServerKill, '', 0), mError));
  Assert.IsFalse(Pending(TAtlasFaultKind.ServerStall, ''));
  Assert.AreEqual('provide,kill', CallText);
end;

procedure TAtlasIdeDisruptionTests.RefusedServerKillNamesTheReason;
var
  mError: string;
begin
  FServer := TFakeServer.Create(FCalls, 'no server');
  Assert.IsFalse(FDisruption.InjectFault(Fault(TAtlasFaultKind.ServerKill, '', 0), mError));
  Assert.AreEqual('no server', mError);
  FServer := nil;
  Assert.IsFalse(FDisruption.InjectFault(Fault(TAtlasFaultKind.ServerKill, '', 0), mError));
  Assert.AreNotEqual('', mError);
end;

procedure TAtlasIdeDisruptionTests.FaultFailsWithoutRegistration;
var
  mError: string;
begin
  FHost.Provide := nil;
  Build;
  Assert.IsFalse(FDisruption.InjectFault(Fault(TAtlasFaultKind.ProviderThrow, 'Snippets', 0), mError));
  Assert.AreNotEqual('', mError);
end;

procedure TAtlasIdeDisruptionTests.RestoreUndoesEverything;
var
  mError: string;
begin
  Assert.IsTrue(FDisruption.InjectFault(Fault(TAtlasFaultKind.ProviderThrow, 'Snippets', 0), mError));
  Assert.IsTrue(FDisruption.UnloadModule(cNotes, False, mError));
  Assert.IsTrue(FDisruption.UnloadModule(cTests, True, mError));
  FCalls.Clear;
  Assert.IsTrue(FDisruption.Restore(mError), mError);
  Assert.AreEqual('revoke,load package atlas.tests,load atlas.notes,watch false', CallText);
  Assert.IsFalse(Pending(TAtlasFaultKind.ProviderThrow, 'Snippets'));
  // Eine neue Störung meldet den Vorrat wieder an.
  Assert.IsTrue(FDisruption.InjectFault(Fault(TAtlasFaultKind.ProviderThrow, 'Snippets', 0), mError));
  Assert.Contains(CallText, 'watch false,provide');
end;

procedure TAtlasIdeDisruptionTests.RestoreWithoutDisruptionIsQuiet;
var
  mError: string;
begin
  Assert.IsTrue(FDisruption.Restore(mError));
  Assert.AreEqual('', mError);
  Assert.AreEqual('', CallText);
end;

procedure TAtlasIdeDisruptionTests.RestoreGoesOnAfterAFailure;
var
  mError: string;
begin
  Assert.IsTrue(FDisruption.UnloadModule(cNotes, False, mError));
  Assert.IsTrue(FDisruption.UnloadModule(cBroken, False, mError));
  FCalls.Clear;
  Assert.IsFalse(FDisruption.Restore(mError));
  Assert.Contains(mError, cBroken);
  Assert.AreEqual('load atlas.broken,load atlas.notes,watch false', CallText);
end;

procedure TAtlasIdeDisruptionTests.RestoreSkipsWhatIsBack;
var
  mError: string;
begin
  Assert.IsTrue(FDisruption.UnloadModule(cNotes, False, mError));
  Assert.IsTrue(FDisruption.LoadModule(cNotes, mError));
  FCalls.Clear;
  Assert.IsTrue(FDisruption.Restore(mError));
  Assert.AreEqual('watch false', CallText);
end;

procedure TAtlasIdeDisruptionTests.RestoreNeverRaises;
var
  mError: string;
begin
  FHost.LoadPackage :=
    function(const AModuleId: string; out AError: string): Boolean
    begin
      raise EInvalidOpException.Create('boom');
    end;
  Build;
  Assert.IsTrue(FDisruption.UnloadModule(cTests, True, mError));
  Assert.IsTrue(FDisruption.UnloadModule(cNotes, False, mError));
  FCalls.Clear;
  Assert.IsFalse(FDisruption.Restore(mError));
  Assert.Contains(mError, 'boom');
  Assert.AreEqual('load atlas.notes,watch false', CallText);
end;

procedure TAtlasIdeDisruptionTests.DestroyRestores;
var
  mError: string;
begin
  Assert.IsTrue(FDisruption.UnloadModule(cNotes, False, mError));
  FCalls.Clear;
  FDisruption := nil;
  Assert.AreEqual('load atlas.notes,watch false', CallText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeDisruptionTests);

end.
