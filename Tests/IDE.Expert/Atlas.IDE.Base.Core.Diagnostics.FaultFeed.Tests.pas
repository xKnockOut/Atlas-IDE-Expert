/// <summary>Störungen des Selbsttests in Base (#4013): wirken nur, solange der Vertrag angemeldet ist, und danach ist
/// alles wieder wie vorher.</summary>
unit Atlas.IDE.Base.Core.Diagnostics.FaultFeed.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry;

type
  [TestFixture]
  TFaultFeedTests = class
  private
    FRegistry: TAtlasModuleRegistry;
    FRegistryRef: IAtlasModuleRegistry;
    FFeed: IAtlasRegistration;
    /// <summary>Funktionen, deren Bremse gelöst wurde.</summary>
    FReleased: TArray<TAtlasFeature>;
    /// <summary>Meldet einen Vorrat mit ACount Störungen AKind für AName an.</summary>
    function Inject(AKind: TAtlasFaultKind; const AName: string; ACount: Integer): IAtlasRegistration;
    /// <summary>Leere Arbeit.</summary>
    function Nothing: TProc;
    /// <summary>Eine Anfrage an die Datenquelle AName, wie die Vervollständigung sie stellt: Ein Fehler zählt für ihre
    /// Sicherung.</summary>
    procedure AskProvider(const AName: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne das Modul Selbsttest wirkt keine Störung.</summary>
    [Test]
    procedure WithoutContractNothingIsAsked;
    [Test]
    procedure ProvidedContractFeedsTheGuard;
    [Test]
    procedure ContractProvidedBeforeCounts;
    /// <summary>Mit dem Vertrag gehen auch seine Folgen: Abgeschaltetes läuft wieder.</summary>
    [Test]
    procedure RevokedContractSwitchesBackOn;
    [Test]
    procedure WhatWasOffBeforeStaysOff;
    /// <summary>Ausgelöste Fehler unter der Grenze der Sicherung verfallen mit ihrem Vertrag: Ein echter Fehler danach
    /// schaltet nichts ab, und was vorher aus war, bleibt aus.</summary>
    [Test]
    procedure InjectedFailuresAreForgotten;
    [Test]
    procedure StalledFeatureGetsItsPaceBack;
    [Test]
    procedure RevokedFeedDoesNotListenAnyMore;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.FaultPoints,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.FaultInjection,
  Atlas.IDE.Base.Core.Diagnostics.FaultFeed;

const
  /// <summary>Datenquellen dieses Tests.</summary>
  cProvider = 'FaultFeedTest';
  cOther = 'FaultFeedOther';

type
  /// <summary>Vorrat mit einer Störung.</summary>
  TFakeInjection = class(TInterfacedObject, IAtlasFaultInjection)
  public
    Fault: TAtlasFault;
    function Take(AKind: TAtlasFaultKind; const AName: string; out AFault: TAtlasFault): Boolean;
  end;

{ TFakeInjection }

function TFakeInjection.Take(AKind: TAtlasFaultKind; const AName: string; out AFault: TAtlasFault): Boolean;
begin
  AFault := Fault;
  Result := (Fault.Kind = AKind) and (Fault.Name = AName) and (Fault.Count > 0);
  if Result then
  begin
    Dec(Fault.Count);
  end;
end;

{ TFaultFeedTests }

procedure TFaultFeedTests.Setup;
begin
  FReleased := nil;
  FRegistry := TAtlasModuleRegistry.Create;
  FRegistryRef := FRegistry;
  FFeed := TAtlasFaultFeed.Create(FRegistryRef,
    procedure(AFeature: TAtlasFeature)
    begin
      SetLength(FReleased, Length(FReleased) + 1);
      FReleased[High(FReleased)] := AFeature;
    end);
end;

procedure TFaultFeedTests.TearDown;
begin
  FFeed.Revoke;
  FFeed := nil;
  FRegistryRef := nil;
  FRegistry := nil;
  FReleased := nil;
  TAtlasGuard.EnableProvider(cProvider);
  TAtlasGuard.EnableProvider(cOther);
  TAtlasGuard.Enable(TAtlasFeature.DesignerBar);
end;

function TFaultFeedTests.Inject(AKind: TAtlasFaultKind; const AName: string; ACount: Integer): IAtlasRegistration;
var
  mFake: TFakeInjection;
  mInjection: IAtlasFaultInjection;
begin
  mFake := TFakeInjection.Create;
  mInjection := mFake;
  mFake.Fault := Default(TAtlasFault);
  mFake.Fault.Kind := AKind;
  mFake.Fault.Name := AName;
  mFake.Fault.Ms := 1;
  mFake.Fault.Count := ACount;
  Result := FRegistryRef.Provide(IAtlasFaultInjection, mInjection);
end;

function TFaultFeedTests.Nothing: TProc;
begin
  Result :=
    procedure
    begin
      // Nichts zu tun.
    end;
end;

procedure TFaultFeedTests.AskProvider(const AName: string);
begin
  try
    TAtlasFaultPoints.BeforeProvider(AName);
  except
    on E: EAtlasInjectedFault do
    begin
      TAtlasGuard.ReportProvider(AName, E);
    end;
  end;
end;

procedure TFaultFeedTests.WithoutContractNothingIsAsked;
begin
  Assert.IsFalse(TAtlasFaultPoints.Active);
  Assert.IsTrue(TAtlasGuard.Run(TAtlasFeature.DesignerBar, Nothing()));
end;

procedure TFaultFeedTests.ProvidedContractFeedsTheGuard;
var
  mProvided: IAtlasRegistration;
begin
  mProvided := Inject(TAtlasFaultKind.TimerThrow, 'DesignerBar', 1);
  Assert.IsTrue(TAtlasFaultPoints.Active);
  Assert.IsFalse(TAtlasGuard.Run(TAtlasFeature.DesignerBar, Nothing()), 'ausgelöst');
  Assert.IsTrue(TAtlasGuard.Run(TAtlasFeature.DesignerBar, Nothing()), 'verbraucht');
  mProvided.Revoke;
  Assert.IsFalse(TAtlasFaultPoints.Active);
end;

procedure TFaultFeedTests.ContractProvidedBeforeCounts;
var
  mFeed: IAtlasRegistration;
begin
  FFeed.Revoke;
  Inject(TAtlasFaultKind.TimerThrow, 'DesignerBar', 1);
  Assert.IsFalse(TAtlasFaultPoints.Active, 'niemand hört zu');
  mFeed := TAtlasFaultFeed.Create(FRegistryRef, nil);
  try
    Assert.IsTrue(TAtlasFaultPoints.Active);
  finally
    mFeed.Revoke;
  end;
  Assert.IsFalse(TAtlasFaultPoints.Active);
end;

procedure TFaultFeedTests.RevokedContractSwitchesBackOn;
var
  mProvided: IAtlasRegistration;
  mCall: Integer;
begin
  mProvided := Inject(TAtlasFaultKind.ProviderThrow, cProvider, 3);
  for mCall := 1 to 3 do
  begin
    AskProvider(cProvider);
  end;
  TAtlasGuard.Disable(TAtlasFeature.DesignerBar);
  Assert.IsTrue(TAtlasGuard.ProviderDisabled(cProvider));
  mProvided.Revoke;
  Assert.IsFalse(TAtlasGuard.ProviderDisabled(cProvider), 'Datenquelle');
  Assert.IsFalse(TAtlasGuard.Disabled(TAtlasFeature.DesignerBar), 'Funktion');
end;

procedure TFaultFeedTests.WhatWasOffBeforeStaysOff;
var
  mProvided: IAtlasRegistration;
  mCall: Integer;
begin
  for mCall := 1 to 3 do
  begin
    TAtlasGuard.ReportProvider(cOther, 'broken');
  end;
  TAtlasGuard.Disable(TAtlasFeature.DesignerBar);
  mProvided := Inject(TAtlasFaultKind.ProviderThrow, cOther, 1);
  AskProvider(cOther);
  mProvided.Revoke;
  Assert.IsTrue(TAtlasGuard.ProviderDisabled(cOther), 'Datenquelle');
  Assert.IsTrue(TAtlasGuard.Disabled(TAtlasFeature.DesignerBar), 'Funktion');
end;

procedure TFaultFeedTests.InjectedFailuresAreForgotten;
var
  mProvided: IAtlasRegistration;
  mCall: Integer;
begin
  mProvided := Inject(TAtlasFaultKind.TimerThrow, 'DesignerBar', 1);
  TAtlasGuard.Run(TAtlasFeature.DesignerBar, Nothing());
  mProvided.Revoke;
  for mCall := 1 to TAtlasFuse.cLimit - 1 do
  begin
    // Unmittelbar an der Sicherung: Denselben Fehler zählt der geschützte Aufruf nur einmal je Sekunde.
    Assert.IsFalse(TAtlasGuard.Fuse.Failed(TAtlasFeature.DesignerBar), 'Funktion');
  end;
  mProvided := Inject(TAtlasFaultKind.ProviderThrow, cProvider, 2);
  for mCall := 1 to 2 do
  begin
    AskProvider(cProvider);
  end;
  mProvided.Revoke;
  TAtlasGuard.ReportProvider(cProvider, 'broken');
  Assert.IsFalse(TAtlasGuard.ProviderDisabled(cProvider), 'Datenquelle');
end;

procedure TFaultFeedTests.StalledFeatureGetsItsPaceBack;
var
  mProvided: IAtlasRegistration;
begin
  mProvided := Inject(TAtlasFaultKind.TimerStall, 'DesignerBar', 2);
  TAtlasGuard.Run(TAtlasFeature.DesignerBar, Nothing());
  TAtlasGuard.Run(TAtlasFeature.DesignerBar, Nothing());
  Assert.AreEqual(0, Integer(Length(FReleased)), 'erst am Ende');
  mProvided.Revoke;
  Assert.AreEqual(1, Integer(Length(FReleased)), 'einmal');
  Assert.IsTrue(FReleased[0] = TAtlasFeature.DesignerBar);
end;

procedure TFaultFeedTests.RevokedFeedDoesNotListenAnyMore;
begin
  FFeed.Revoke;
  Inject(TAtlasFaultKind.TimerThrow, 'DesignerBar', 1);
  Assert.IsFalse(TAtlasFaultPoints.Active);
  Assert.IsTrue(TAtlasGuard.Run(TAtlasFeature.DesignerBar, Nothing()));
end;

end.
