/// <summary>Prüfpunkte des Selbsttests für die Notfallpfade: Server, Sicherungen und abgemeldete Module.</summary>
/// <remarks>
/// Was Base über seine Notfallpfade weiß, lesbar für den Selbsttest (#3926, #4013):
/// - server.running: „true“, wenn der Server läuft und antworten kann, sonst „false“
/// - server.restarted: „true“, wenn Atlas den Server neu gestartet hat, seit der Selbsttest ihn beendete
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
    /// <summary>Wurde der Server neu gestartet, seit der Selbsttest ihn beendete?</summary>
    ServerRestarted: TFunc<Boolean>;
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
  cYesNo: array[Boolean] of string = ('false', 'true');
  cLateKinds: array[TAtlasLateCallKind] of string = ('queued', 'timer', 'notifier', 'answer');
  cFeaturePrefix = 'feature:';
  cProviderPrefix = 'provider:';
  // Beschreibungen für die Liste der Prüfpunkte; Kennung und Text sind wie im Szenario englisch.
  cServerRunning = 'The server is running (true or false)';
  cServerRestarted = 'The server was restarted after the self-test killed it (true or false)';
  cServerStatus = 'Text of the server line in the status field';
  cTripped = 'Features and providers switched off after errors or hangs';
  cBraked = 'Features slowed down after hangs';
  cLateCalls = 'Calls that reached an unloaded module (argument: module id)';
  cState = 'Differences after unloading and loading a module (argument: module id)';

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

/// <summary>Sucht das Modul AModuleId in ACycle, ohne auf Groß- und Kleinschreibung zu achten, und gibt in AKnownId
/// seine eigene Schreibweise zurück; False ohne.</summary>
function FindModule(const ACycle: IAtlasModuleCycle; const AModuleId: string; out AKnownId: string): Boolean;
var
  mModule: string;
begin
  Result := False;
  AKnownId := '';
  if ACycle = nil then
  begin
    Exit;
  end;
  for mModule in ACycle.Modules do
  begin
    if SameText(mModule, AModuleId) then
    begin
      AKnownId := mModule;
      Exit(True);
    end;
  end;
end;

/// <summary>server.running und server.restarted: „true“ oder „false“; ohne AState nie bereit.</summary>
function YesNoReader(const AState: TFunc<Boolean>): TAtlasSelfTestReader;
begin
  Result :=
    function(const AArgument: string): TAtlasSelfTestValue
    begin
      Result := Default(TAtlasSelfTestValue);
      if Assigned(AState) then
      begin
        Result := TextValue(cYesNo[AState()]);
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
      mModuleId: string;
    begin
      Result := Default(TAtlasSelfTestValue);
      if FindModule(ACycle, AArgument, mModuleId) then
      begin
        mItems := nil;
        for mCall in ACycle.LateCalls(mModuleId) do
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
    var
      mModuleId: string;
    begin
      Result := Default(TAtlasSelfTestValue);
      if FindModule(ACycle, AArgument, mModuleId) then
      begin
        Result := ListValue(ACycle.Changes(mModuleId));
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
    Probe('server.running', cServerRunning, YesNoReader(FHost.ServerRunning)),
    Probe('server.restarted', cServerRestarted, YesNoReader(FHost.ServerRestarted)),
    Probe('status.server', cServerStatus, ServerStatusReader(FHost.ServerStatus)),
    Probe('guard.tripped', cTripped, TrippedReader()),
    Probe('guard.braked', cBraked, BrakedReader(FHost.Braked)),
    Probe('module.lateCalls', cLateCalls, LateCallsReader(FHost.Cycle)),
    Probe('module.state', cState, StateReader(FHost.Cycle)));
end;

end.
