/// <summary>Prüfpunkte des Selbsttests für die Notfallpfade: Server, Sicherungen und abgemeldete Module.</summary>
/// <remarks>
/// Was Base über seine Notfallpfade weiß, lesbar für den Selbsttest (#3926, #4013):
/// - server.running: „true“, wenn der Server läuft und antworten kann, sonst „false“
/// - status.server: Text der Zeile „Server“ im Statusfeld, in der Sprache der Oberfläche
/// - guard.tripped: abgeschaltete Funktionen („feature:DesignerBar“) und Datenquellen („provider:…“), als Liste
/// - guard.braked: Funktionen, deren Takt die Hänger-Sicherung (#4009) verlängert hat, als Liste
/// - module.lateCalls: Aufrufe, die das Modul nach dem Abmelden noch erreichten; Argument: Kennung des Moduls
/// - module.state: was nach dem Wieder-Anmelden anders ist als vorher; Argument: Kennung des Moduls
/// Funktionen stehen mit ihrer Kennung im Quelltext, damit ein Szenario in jeder Sprache gilt. Alle Werte liest die
/// Quelle nur; nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Adapters.SelfTestRecovery;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Base.Foundation.ModuleCycle,
  Atlas.IDE.Base.Foundation.SelfTest;

type
  /// <summary>Was die Prüfpunkte von der laufenden IDE brauchen; setzt die Kompositionswurzel. Fehlt ein Teil, ist sein
  /// Prüfpunkt nie bereit.</summary>
  TAtlasSelfTestRecoveryHost = record
    /// <summary>Läuft der Server?</summary>
    ServerRunning: TFunc<Boolean>;
    /// <summary>Text der Zeile „Server“ im Statusfeld; '' ohne Zeile.</summary>
    ServerStatus: TFunc<string>;
    /// <summary>Funktionen, die die Hänger-Sicherung bremst.</summary>
    Braked: TFunc<TAtlasFeatures>;
    /// <summary>Ab- und Anmelden von Modulen.</summary>
    Cycle: IAtlasModuleCycle;
  end;

  /// <summary>Quelle dieser Prüfpunkte.</summary>
  TAtlasSelfTestRecovery = class(TInterfacedObject, IAtlasSelfTestSource)
  private
    FHost: TAtlasSelfTestRecoveryHost;
  public
    /// <summary>Quelle mit den Teilen AHost.</summary>
    constructor Create(const AHost: TAtlasSelfTestRecoveryHost);
    /// <inheritdoc/>
    function Probes: TArray<TAtlasSelfTestProbe>;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract.LateCalls,
  Atlas.Plugin.Diagnostics.FaultPoints,
  Atlas.Plugin.Diagnostics.Guard;

const
  cRunning: array[Boolean] of string = ('false', 'true');
  cLateKinds: array[TAtlasLateCallKind] of string = ('queued', 'timer', 'notifier', 'answer');
  cFeaturePrefix = 'feature:';
  cProviderPrefix = 'provider:';

/// <summary>Bereiter Textwert.</summary>
function TextValue(const AText: string): TAtlasSelfTestValue;
begin
  Result := Default(TAtlasSelfTestValue);
  Result.Ready := True;
  Result.Text := AText;
end;

/// <summary>Bereite Liste, auch leer.</summary>
function ListValue(const AItems: TArray<string>): TAtlasSelfTestValue;
begin
  Result := Default(TAtlasSelfTestValue);
  Result.Ready := True;
  Result.IsList := True;
  Result.Items := AItems;
end;

/// <summary>AFeatures als „feature:&lt;Kennung&gt;“.</summary>
function FeatureItems(AFeatures: TAtlasFeatures): TArray<string>;
var
  mFeature: TAtlasFeature;
begin
  Result := nil;
  for mFeature in AFeatures do
  begin
    Result := Result + [cFeaturePrefix + TAtlasFaultPoints.NameOf(mFeature)];
  end;
end;

/// <summary>Kennt ACycle das Modul AModuleId?</summary>
function KnowsModule(const ACycle: IAtlasModuleCycle; const AModuleId: string): Boolean;
var
  mModule: string;
begin
  Result := False;
  if ACycle = nil then
  begin
    Exit;
  end;
  for mModule in ACycle.Modules do
  begin
    if SameText(mModule, AModuleId) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>server.running.</summary>
function ServerRunningReader(const ARunning: TFunc<Boolean>): TAtlasSelfTestReader;
begin
  Result :=
    function(const AArgument: string): TAtlasSelfTestValue
    begin
      Result := Default(TAtlasSelfTestValue);
      if Assigned(ARunning) then
      begin
        Result := TextValue(cRunning[ARunning()]);
      end;
    end;
end;

/// <summary>status.server.</summary>
function ServerStatusReader(const AStatus: TFunc<string>): TAtlasSelfTestReader;
begin
  Result :=
    function(const AArgument: string): TAtlasSelfTestValue
    var
      mText: string;
    begin
      Result := Default(TAtlasSelfTestValue);
      mText := '';
      if Assigned(AStatus) then
      begin
        mText := AStatus();
      end;
      if mText <> '' then
      begin
        Result := TextValue(mText);
      end;
    end;
end;

/// <summary>guard.tripped.</summary>
function TrippedReader: TAtlasSelfTestReader;
begin
  Result :=
    function(const AArgument: string): TAtlasSelfTestValue
    var
      mItems: TArray<string>;
      mProvider: string;
    begin
      mItems := FeatureItems(TAtlasGuard.DisabledSet);
      for mProvider in TAtlasGuard.DisabledProviders do
      begin
        mItems := mItems + [cProviderPrefix + mProvider];
      end;
      Result := ListValue(mItems);
    end;
end;

/// <summary>guard.braked.</summary>
function BrakedReader(const ABraked: TFunc<TAtlasFeatures>): TAtlasSelfTestReader;
begin
  Result :=
    function(const AArgument: string): TAtlasSelfTestValue
    begin
      Result := Default(TAtlasSelfTestValue);
      if Assigned(ABraked) then
      begin
        Result := ListValue(FeatureItems(ABraked()));
      end;
    end;
end;

/// <summary>module.lateCalls.</summary>
function LateCallsReader(const ACycle: IAtlasModuleCycle): TAtlasSelfTestReader;
begin
  Result :=
    function(const AArgument: string): TAtlasSelfTestValue
    var
      mItems: TArray<string>;
      mCall: TAtlasLateCall;
    begin
      Result := Default(TAtlasSelfTestValue);
      if KnowsModule(ACycle, AArgument) then
      begin
        mItems := nil;
        for mCall in ACycle.LateCalls(AArgument) do
        begin
          mItems := mItems + [Format('%s %s (%dx)', [cLateKinds[mCall.Kind], mCall.Routine, mCall.Count])];
        end;
        Result := ListValue(mItems);
      end;
    end;
end;

/// <summary>module.state.</summary>
function StateReader(const ACycle: IAtlasModuleCycle): TAtlasSelfTestReader;
begin
  Result :=
    function(const AArgument: string): TAtlasSelfTestValue
    begin
      Result := Default(TAtlasSelfTestValue);
      if KnowsModule(ACycle, AArgument) then
      begin
        Result := ListValue(ACycle.Changes(AArgument));
      end;
    end;
end;

/// <summary>Prüfpunkt aus Kennung, Beschreibung und Lesefunktion.</summary>
function Probe(const AId, ACaption: string; const ARead: TAtlasSelfTestReader): TAtlasSelfTestProbe;
begin
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.Read := ARead;
end;

{ TAtlasSelfTestRecovery }

constructor TAtlasSelfTestRecovery.Create(const AHost: TAtlasSelfTestRecoveryHost);
begin
  inherited Create;
  FHost := AHost;
end;

function TAtlasSelfTestRecovery.Probes: TArray<TAtlasSelfTestProbe>;
begin
  Result := TArray<TAtlasSelfTestProbe>.Create(
    Probe('server.running', 'The server is running (true or false)', ServerRunningReader(FHost.ServerRunning)),
    Probe('status.server', 'Text of the server line in the status field', ServerStatusReader(FHost.ServerStatus)),
    Probe('guard.tripped', 'Features and providers switched off after errors or hangs', TrippedReader()),
    Probe('guard.braked', 'Features slowed down after hangs', BrakedReader(FHost.Braked)),
    Probe('module.lateCalls', 'Calls that reached an unloaded module (argument: module id)',
      LateCallsReader(FHost.Cycle)),
    Probe('module.state', 'Differences after unloading and loading a module (argument: module id)',
      StateReader(FHost.Cycle)));
end;

end.
