/// <summary>Prüfpunkte des Selbsttests für die Notfallpfade (#3926, #4013): Server, Sicherung, Hänger-Sicherung und
/// abgemeldete Module.</summary>
unit Atlas.IDE.Base.Adapters.SelfTestRecovery.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Base.Adapters.SelfTestRecovery;

type
  [TestFixture]
  TSelfTestRecoveryTests = class
  private
    FServerRunning: Boolean;
    FServerStatus: string;
    /// <summary>Hat Atlas den Server nach dem Beenden neu gestartet?</summary>
    FRestarted: Boolean;
    FBraked: TAtlasFeatures;
    FSource: IAtlasSelfTestSource;
    /// <summary>Wert des Prüfpunkts AId; scheitert, wenn die Quelle ihn nicht anbietet.</summary>
    function Read(const AId: string; const AArgument: string): TAtlasSelfTestValue;
    /// <summary>Prüft einen bereiten Textwert.</summary>
    procedure ExpectText(const AExpected: string; const AValue: TAtlasSelfTestValue);
    /// <summary>Prüft eine bereite Liste, Einträge mit | verbunden.</summary>
    procedure ExpectList(const AExpected: string; const AValue: TAtlasSelfTestValue);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ServerRunningIsYesOrNo;
    [Test]
    procedure ServerRestartedIsYesOrNo;
    /// <summary>Ohne Zeile im Statusfeld gibt es noch keinen Wert.</summary>
    [Test]
    procedure ServerStatusIsTheTextOfTheLine;
    /// <summary>Kennungen statt der Namen aus der Oberfläche: Ein Szenario gilt in jeder Sprache.</summary>
    [Test]
    procedure TrippedNamesFeaturesAndProviders;
    [Test]
    procedure BrakedNamesFeatures;
    [Test]
    procedure LateCallsNameModuleAndMethod;
    /// <summary>Base merkt sich Module mit ihrer eigenen Schreibweise; ein Szenario darf eine andere nehmen.</summary>
    [Test]
    procedure ModuleIdKeepsItsOwnSpelling;
    [Test]
    procedure ModuleStateListsWhatChanged;
    [Test]
    procedure UnknownModuleIsNeverReady;
    [Test]
    procedure WithoutCycleModuleProbesAreNotReady;
    [Test]
    procedure EveryProbeHasACaption;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract.LateCalls,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.ModuleCycle;

const
  cProvider = 'RecoveryTest';
  cModule = 'Atlas.IDE.Bookmarks';

type
  /// <summary>Kennt genau ein Modul mit einem späten Aufruf und einem Unterschied.</summary>
  TFakeCycle = class(TInterfacedObject, IAtlasModuleCycle)
  public
    function Modules: TArray<string>;
    function IsLoaded(const AModuleId: string): Boolean;
    function Unload(const AModuleId: string): TAtlasModuleStep;
    function Load(const AModuleId: string): TAtlasModuleStep;
    function LateCalls(const AModuleId: string): TArray<TAtlasLateCall>;
    function Changes(const AModuleId: string): TArray<string>;
  end;

{ TFakeCycle }

function TFakeCycle.Modules: TArray<string>;
begin
  Result := TArray<string>.Create(cModule);
end;

function TFakeCycle.IsLoaded(const AModuleId: string): Boolean;
begin
  Result := True;
end;

function TFakeCycle.Unload(const AModuleId: string): TAtlasModuleStep;
begin
  Result := TAtlasModuleStep.Done;
end;

function TFakeCycle.Load(const AModuleId: string): TAtlasModuleStep;
begin
  Result := TAtlasModuleStep.Done;
end;

function TFakeCycle.LateCalls(const AModuleId: string): TArray<TAtlasLateCall>;
begin
  Result := nil;
  if AModuleId <> cModule then
  begin
    Exit;
  end;
  SetLength(Result, 1);
  Result[0] := Default(TAtlasLateCall);
  Result[0].Kind := TAtlasLateCallKind.Timer;
  Result[0].Routine := 'Atlas.IDE.Bookmarks.Feed.TFeed.Refresh';
  Result[0].Count := 2;
end;

function TFakeCycle.Changes(const AModuleId: string): TArray<string>;
begin
  Result := nil;
  if AModuleId = cModule then
  begin
    Result := TArray<string>.Create('missing part Notes');
  end;
end;

{ TSelfTestRecoveryTests }

procedure TSelfTestRecoveryTests.Setup;
var
  mHost: TAtlasSelfTestRecoveryHost;
begin
  FServerRunning := False;
  FServerStatus := '';
  FRestarted := False;
  FBraked := [];
  mHost.ServerRunning :=
    function: Boolean
    begin
      Result := FServerRunning;
    end;
  mHost.ServerStatus :=
    function: string
    begin
      Result := FServerStatus;
    end;
  mHost.ServerRestarted :=
    function: Boolean
    begin
      Result := FRestarted;
    end;
  mHost.Braked :=
    function: TAtlasFeatures
    begin
      Result := FBraked;
    end;
  mHost.Cycle := TFakeCycle.Create;
  FSource := TAtlasSelfTestRecovery.Create(mHost);
end;

procedure TSelfTestRecoveryTests.TearDown;
begin
  FSource := nil;
  FServerStatus := '';
  TAtlasGuard.EnableProvider(cProvider);
  TAtlasGuard.Enable(TAtlasFeature.DesignerBar);
end;

function TSelfTestRecoveryTests.Read(const AId: string; const AArgument: string): TAtlasSelfTestValue;
var
  mProbe: TAtlasSelfTestProbe;
begin
  Result := Default(TAtlasSelfTestValue);
  for mProbe in FSource.Probes do
  begin
    if mProbe.Id = AId then
    begin
      Result := mProbe.Read(AArgument);
      Exit;
    end;
  end;
  Assert.Fail('Prüfpunkt fehlt: ' + AId);
end;

procedure TSelfTestRecoveryTests.ExpectText(const AExpected: string; const AValue: TAtlasSelfTestValue);
begin
  Assert.IsTrue(AValue.Ready, 'bereit');
  Assert.IsFalse(AValue.IsList, 'Text');
  Assert.AreEqual(AExpected, AValue.Text);
end;

procedure TSelfTestRecoveryTests.ExpectList(const AExpected: string; const AValue: TAtlasSelfTestValue);
begin
  Assert.IsTrue(AValue.Ready, 'bereit');
  Assert.IsTrue(AValue.IsList, 'Liste');
  Assert.AreEqual(AExpected, string.Join('|', AValue.Items));
end;

procedure TSelfTestRecoveryTests.ServerRunningIsYesOrNo;
begin
  ExpectText('false', Read('server.running', ''));
  FServerRunning := True;
  ExpectText('true', Read('server.running', ''));
end;

procedure TSelfTestRecoveryTests.ServerRestartedIsYesOrNo;
begin
  ExpectText('false', Read('server.restarted', ''));
  FRestarted := True;
  ExpectText('true', Read('server.restarted', ''));
end;

procedure TSelfTestRecoveryTests.ServerStatusIsTheTextOfTheLine;
begin
  Assert.IsFalse(Read('status.server', '').Ready);
  FServerStatus := 'Server: läuft';
  ExpectText('Server: läuft', Read('status.server', ''));
end;

procedure TSelfTestRecoveryTests.TrippedNamesFeaturesAndProviders;
var
  mCall: Integer;
begin
  TAtlasGuard.Disable(TAtlasFeature.DesignerBar);
  for mCall := 1 to 3 do
  begin
    TAtlasGuard.ReportProvider(cProvider, 'broken');
  end;
  ExpectList('feature:DesignerBar|provider:' + cProvider, Read('guard.tripped', ''));
end;

procedure TSelfTestRecoveryTests.BrakedNamesFeatures;
begin
  ExpectList('', Read('guard.braked', ''));
  FBraked := [TAtlasFeature.DesignerBar];
  ExpectList('feature:DesignerBar', Read('guard.braked', ''));
end;

procedure TSelfTestRecoveryTests.LateCallsNameModuleAndMethod;
begin
  ExpectList('timer Atlas.IDE.Bookmarks.Feed.TFeed.Refresh (2x)', Read('module.lateCalls', cModule));
end;

procedure TSelfTestRecoveryTests.ModuleIdKeepsItsOwnSpelling;
begin
  ExpectList('timer Atlas.IDE.Bookmarks.Feed.TFeed.Refresh (2x)', Read('module.lateCalls', 'atlas.ide.bookmarks'));
  ExpectList('missing part Notes', Read('module.state', 'ATLAS.IDE.Bookmarks'));
end;

procedure TSelfTestRecoveryTests.ModuleStateListsWhatChanged;
begin
  ExpectList('missing part Notes', Read('module.state', 'Atlas.IDE.Bookmarks'));
end;

procedure TSelfTestRecoveryTests.UnknownModuleIsNeverReady;
begin
  Assert.IsFalse(Read('module.lateCalls', 'Atlas.IDE.Gibtsnicht').Ready);
  Assert.IsFalse(Read('module.state', '').Ready);
end;

procedure TSelfTestRecoveryTests.WithoutCycleModuleProbesAreNotReady;
var
  mHost: TAtlasSelfTestRecoveryHost;
begin
  mHost := Default(TAtlasSelfTestRecoveryHost);
  FSource := TAtlasSelfTestRecovery.Create(mHost);
  Assert.IsFalse(Read('module.lateCalls', 'Atlas.IDE.Bookmarks').Ready);
  Assert.IsFalse(Read('server.running', '').Ready);
  Assert.IsFalse(Read('server.restarted', '').Ready);
  Assert.IsFalse(Read('status.server', '').Ready);
  Assert.IsFalse(Read('guard.braked', '').Ready);
end;

procedure TSelfTestRecoveryTests.EveryProbeHasACaption;
var
  mProbe: TAtlasSelfTestProbe;
begin
  Assert.AreEqual(7, Integer(Length(FSource.Probes)));
  for mProbe in FSource.Probes do
  begin
    Assert.AreNotEqual('', mProbe.Caption, mProbe.Id);
  end;
end;

end.
