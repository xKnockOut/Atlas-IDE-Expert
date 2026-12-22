/// <summary>Stört die laufende IDE im Auftrag eines Szenarios und stellt sie danach zurück.</summary>
/// <remarks>
/// Szenarien melden Module ab und an (#3926) und lösen Störfälle aus (#4013). Diese Unit reicht beides an Base weiter
/// und merkt sich, was zurückzustellen ist: abgemeldete Module, entladene Packages, offene Störungen. Restore geht alles
/// rückwärts durch und macht nach einem Fehler weiter, damit ein Modul, das nicht zurückkommt, die übrigen nicht
/// mitnimmt. Die Teile der IDE kommen als Erzeuger-Record (TAtlasDisruptionHost); so läuft der Ablauf auch ohne IDE.
/// Den Selbsttest selbst meldet er nie ab: Mit ihm verschwände der Lauf. Nur im Hauptthread.</remarks>
unit Atlas.IDE.SelfTest.Adapters.Disruption;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.FaultInjection,
  Atlas.IDE.Base.Foundation.ModuleCycle,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Adapters.FaultPlan,
  Atlas.IDE.SelfTest.Adapters.Texts;

type
  /// <summary>Entlädt bzw. lädt das Package des Moduls AModuleId; False und der Grund in AError, wenn es nicht gelingt.
  /// </summary>
  TAtlasPackageStep = reference to function(const AModuleId: string; out AError: string): Boolean;

  /// <summary>Was der Ablauf von der IDE braucht; setzt die Shell. Fehlt ein Teil, scheitern die Schritte damit und
  /// nennen den Grund.</summary>
  TAtlasDisruptionHost = record
    /// <summary>Kennung des Selbsttests; ihn meldet kein Schritt ab.</summary>
    OwnModule: string;
    /// <summary>Uhr in Millisekunden, aus jedem Thread lesbar.</summary>
    NowMs: TFunc<Int64>;
    /// <summary>Ab- und Anmelden über Base; nil, wenn Base das nicht anbietet.</summary>
    Cycle: TFunc<IAtlasModuleCycle>;
    /// <summary>Den Server hart beenden; nil, wenn Base das nicht anbietet.</summary>
    ServerFault: TFunc<IAtlasServerFault>;
    /// <summary>Stellt den Vorrat bei der Registry bereit; Ergebnis ist die Anmeldung.</summary>
    Provide: TFunc<IAtlasFaultInjection, IAtlasRegistration>;
    /// <summary>Entlädt das Package eines Moduls.</summary>
    UnloadPackage: TAtlasPackageStep;
    /// <summary>Lädt das zuvor entladene Package eines Moduls.</summary>
    LoadPackage: TAtlasPackageStep;
    /// <summary>Schaltet das Erkennen von Zeitgebern ein oder aus (späte Aufrufe tragen dann ihren Weg).</summary>
    WatchTimers: TProc<Boolean>;
  end;

  /// <summary>Stört die IDE und stellt sie zurück.</summary>
  TAtlasIdeDisruption = class(TInterfacedObject, IAtlasScenarioDisruption)
  private type
    /// <summary>Ein Modul, das gerade fehlt, und ob mit ihm sein ganzes Package fehlt.</summary>
    TGone = record
      ModuleId: string;
      WholePackage: Boolean;
    end;
  private
    FHost: TAtlasDisruptionHost;
    FPlan: TAtlasFaultPlan;
    FPlanRef: IAtlasFaultInjection;
    FRegistration: IAtlasRegistration;
    FGone: TArray<TGone>;
    FWatching: Boolean;
    /// <summary>Ab- und Anmelden über Base; nil ohne.</summary>
    function Cycle: IAtlasModuleCycle;
    /// <summary>Stelle von AModuleId unter den fehlenden Modulen; -1 ohne.</summary>
    function IndexOfGone(const AModuleId: string): Integer;
    /// <summary>Ist AModuleId gerade angemeldet?</summary>
    function IsRegistered(const AModuleId: string): Boolean;
    /// <summary>Merkt, dass AModuleId fehlt; ein zweites Mal ändert nichts.</summary>
    procedure Remember(const AModuleId: string; AWholePackage: Boolean);
    /// <summary>Erkennen von Zeitgebern ein- oder ausschalten; ohne Wirkung, wenn es schon so ist.</summary>
    procedure Watch(AOn: Boolean);
    /// <summary>Ergebnis AStep von Base als Rückgabe; sonst der Grund in AError.</summary>
    function Succeeded(AStep: TAtlasModuleStep; const AModuleId: string; AUnchanged: TAtlasSelfTestAdapterTextId;
      out AError: string): Boolean;
    /// <summary>Führt AStep für das Package von AModuleId aus.</summary>
    function RunPackageStep(const AStep: TAtlasPackageStep; const AModuleId: string; out AError: string): Boolean;
    /// <summary>Meldet das Modul AModuleId ab oder entlädt sein Package; merkt sich nichts.</summary>
    function RunUnload(const AModuleId: string; AWholePackage: Boolean; out AError: string): Boolean;
    /// <summary>Meldet den Vorrat an, falls er es noch nicht ist.</summary>
    function ProvidePlan(out AError: string): Boolean;
    /// <summary>Beendet den Server.</summary>
    function KillServer(out AError: string): Boolean;
    /// <summary>Holt AGone zurück; Ergebnis der Grund, wenn es nicht gelingt, sonst ''.</summary>
    function BringBack(const AGone: TGone): string;
    /// <summary>Verwirft die offenen Störungen und meldet den Vorrat ab; Ergebnis wie BringBack.</summary>
    function EndFaults: string;
  public
    /// <summary>AHost: Teile der IDE.</summary>
    constructor Create(const AHost: TAtlasDisruptionHost);
    /// <summary>Stellt zurück, was noch offen ist.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Modules: TArray<string>;
    /// <inheritdoc/>
    function UnloadModule(const AModuleId: string; AWholePackage: Boolean; out AError: string): Boolean;
    /// <inheritdoc/>
    function LoadModule(const AModuleId: string; out AError: string): Boolean;
    /// <inheritdoc/>
    function InjectFault(const AFault: TAtlasFault; out AError: string): Boolean;
    /// <inheritdoc/>
    function Restore(out AError: string): Boolean;
  end;

implementation

type
  TId = TAtlasSelfTestAdapterTextId;

/// <summary>AErrors ohne die leeren, mit Strichpunkt.</summary>
function Joined(const AErrors: TArray<string>): string;
var
  mError: string;
begin
  Result := '';
  for mError in AErrors do
  begin
    if (mError <> '') and (Result <> '') then
    begin
      Result := string.Join('; ', TArray<string>.Create(Result, mError));
    end
    else if mError <> '' then
    begin
      Result := mError;
    end;
  end;
end;

{ TAtlasIdeDisruption }

constructor TAtlasIdeDisruption.Create(const AHost: TAtlasDisruptionHost);
begin
  inherited Create;
  FHost := AHost;
  FPlan := TAtlasFaultPlan.Create(AHost.NowMs);
  FPlanRef := FPlan;
end;

destructor TAtlasIdeDisruption.Destroy;
var
  mError: string;
begin
  // Ein Lauf, der mittendrin wegfällt, lässt keine Module zurück; der Grund eines Fehlers steht im Protokoll von Base.
  Restore(mError);
  inherited Destroy;
end;

function TAtlasIdeDisruption.Cycle: IAtlasModuleCycle;
begin
  Result := nil;
  if Assigned(FHost.Cycle) then
  begin
    Result := FHost.Cycle();
  end;
end;

function TAtlasIdeDisruption.Modules: TArray<string>;
var
  mCycle: IAtlasModuleCycle;
  mModule: string;
begin
  Result := nil;
  mCycle := Cycle;
  if mCycle = nil then
  begin
    Exit;
  end;
  for mModule in mCycle.Modules do
  begin
    if not SameText(mModule, FHost.OwnModule) then
    begin
      Result := Result + TArray<string>.Create(mModule);
    end;
  end;
end;

function TAtlasIdeDisruption.IsRegistered(const AModuleId: string): Boolean;
var
  mCycle: IAtlasModuleCycle;
begin
  mCycle := Cycle;
  Result := (mCycle <> nil) and mCycle.IsLoaded(AModuleId);
end;

function TAtlasIdeDisruption.IndexOfGone(const AModuleId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FGone) do
  begin
    if SameText(FGone[mIndex].ModuleId, AModuleId) then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TAtlasIdeDisruption.Remember(const AModuleId: string; AWholePackage: Boolean);
var
  mCount: Integer;
begin
  if IndexOfGone(AModuleId) >= 0 then
  begin
    Exit;
  end;
  mCount := Length(FGone);
  SetLength(FGone, mCount + 1);
  FGone[mCount].ModuleId := AModuleId;
  FGone[mCount].WholePackage := AWholePackage;
end;

procedure TAtlasIdeDisruption.Watch(AOn: Boolean);
begin
  if (AOn <> FWatching) and Assigned(FHost.WatchTimers) then
  begin
    FWatching := AOn;
    FHost.WatchTimers(AOn);
  end;
end;

function TAtlasIdeDisruption.Succeeded(AStep: TAtlasModuleStep; const AModuleId: string;
  AUnchanged: TAtlasSelfTestAdapterTextId; out AError: string): Boolean;
begin
  AError := '';
  case AStep of
    TAtlasModuleStep.Done: ;
    TAtlasModuleStep.Unknown: AError := TAtlasSelfTestAdapterTexts.Fmt(TId.ModuleUnknown, [AModuleId]);
    TAtlasModuleStep.Unchanged: AError := TAtlasSelfTestAdapterTexts.Fmt(AUnchanged, [AModuleId]);
    TAtlasModuleStep.Failed: AError := TAtlasSelfTestAdapterTexts.Fmt(TId.ModuleFailed, [AModuleId]);
  end;
  Result := AError = '';
end;

function TAtlasIdeDisruption.RunPackageStep(const AStep: TAtlasPackageStep; const AModuleId: string;
  out AError: string): Boolean;
begin
  AError := TAtlasSelfTestAdapterTexts.Text(TId.UnloadUnavailable);
  Result := Assigned(AStep) and AStep(AModuleId, AError);
end;

function TAtlasIdeDisruption.RunUnload(const AModuleId: string; AWholePackage: Boolean; out AError: string): Boolean;
var
  mCycle: IAtlasModuleCycle;
begin
  mCycle := Cycle;
  if AWholePackage then
  begin
    Result := RunPackageStep(FHost.UnloadPackage, AModuleId, AError);
  end
  else if mCycle = nil then
  begin
    AError := TAtlasSelfTestAdapterTexts.Text(TId.UnloadUnavailable);
    Result := False;
  end
  else
  begin
    Watch(True);
    Result := Succeeded(mCycle.Unload(AModuleId), AModuleId, TId.ModuleNotRegistered, AError);
  end;
end;

function TAtlasIdeDisruption.UnloadModule(const AModuleId: string; AWholePackage: Boolean;
  out AError: string): Boolean;
var
  mWasRegistered: Boolean;
begin
  if SameText(AModuleId, FHost.OwnModule) then
  begin
    AError := TAtlasSelfTestAdapterTexts.Fmt(TId.OwnModule, [AModuleId]);
    Exit(False);
  end;
  mWasRegistered := IsRegistered(AModuleId);
  Result := False;
  try
    Result := RunUnload(AModuleId, AWholePackage, AError);
  finally
    // Auch ein Fehler mittendrin kann das Modul schon abgemeldet haben: Restore holt es dann ebenso zurück.
    if Result or (mWasRegistered and not IsRegistered(AModuleId)) then
    begin
      Remember(AModuleId, AWholePackage);
    end;
  end;
end;

function TAtlasIdeDisruption.LoadModule(const AModuleId: string; out AError: string): Boolean;
var
  mCycle: IAtlasModuleCycle;
  mIndex: Integer;
begin
  mIndex := IndexOfGone(AModuleId);
  mCycle := Cycle;
  if (mIndex >= 0) and FGone[mIndex].WholePackage then
  begin
    Result := RunPackageStep(FHost.LoadPackage, AModuleId, AError);
  end
  else if mCycle = nil then
  begin
    AError := TAtlasSelfTestAdapterTexts.Text(TId.UnloadUnavailable);
    Result := False;
  end
  else
  begin
    Result := Succeeded(mCycle.Load(AModuleId), AModuleId, TId.ModuleRegistered, AError);
  end;
  if Result and (mIndex >= 0) then
  begin
    Delete(FGone, mIndex, 1);
  end;
end;

function TAtlasIdeDisruption.ProvidePlan(out AError: string): Boolean;
begin
  AError := '';
  if (FRegistration = nil) and Assigned(FHost.Provide) then
  begin
    FRegistration := FHost.Provide(FPlanRef);
  end;
  Result := FRegistration <> nil;
  if not Result then
  begin
    AError := TAtlasSelfTestAdapterTexts.Text(TId.FaultsUnavailable);
  end;
end;

function TAtlasIdeDisruption.KillServer(out AError: string): Boolean;
var
  mServer: IAtlasServerFault;
begin
  mServer := nil;
  if Assigned(FHost.ServerFault) then
  begin
    mServer := FHost.ServerFault();
  end;
  if mServer = nil then
  begin
    AError := TAtlasSelfTestAdapterTexts.Text(TId.FaultsUnavailable);
    Exit(False);
  end;
  Result := mServer.KillServer(AError);
  if Result then
  begin
    // Hält der Lese-Thread noch eine Antwort zurück, bemerkte er das Ende des Servers erst danach.
    FPlan.EndStall;
  end;
end;

function TAtlasIdeDisruption.InjectFault(const AFault: TAtlasFault; out AError: string): Boolean;
begin
  Result := ProvidePlan(AError);
  if Result and (AFault.Kind = TAtlasFaultKind.ServerKill) then
  begin
    Result := KillServer(AError);
  end
  else if Result then
  begin
    FPlan.Add(AFault);
  end;
end;

function TAtlasIdeDisruption.EndFaults: string;
var
  mRegistration: IAtlasRegistration;
begin
  Result := '';
  FPlan.Clear;
  mRegistration := FRegistration;
  FRegistration := nil;
  if mRegistration <> nil then
  begin
    try
      mRegistration.Revoke;
    except
      on E: Exception do
      begin
        Result := TAtlasSelfTestAdapterTexts.Fmt(TId.FaultsNotEnded, [E.Message]);
      end;
    end;
  end;
end;

function TAtlasIdeDisruption.BringBack(const AGone: TGone): string;
var
  mCycle: IAtlasModuleCycle;
begin
  Result := '';
  try
    if AGone.WholePackage then
    begin
      RunPackageStep(FHost.LoadPackage, AGone.ModuleId, Result);
      Exit;
    end;
    mCycle := Cycle;
    if mCycle = nil then
    begin
      Result := TAtlasSelfTestAdapterTexts.Fmt(TId.ModuleFailed, [AGone.ModuleId]);
    end
    else if mCycle.Load(AGone.ModuleId) in [TAtlasModuleStep.Unknown, TAtlasModuleStep.Failed] then
    begin
      Result := TAtlasSelfTestAdapterTexts.Fmt(TId.ModuleFailed, [AGone.ModuleId]);
    end;
  except
    on E: Exception do
    begin
      Result := string.Join(' ', TArray<string>.Create(
        TAtlasSelfTestAdapterTexts.Fmt(TId.ModuleFailed, [AGone.ModuleId]), E.Message));
    end;
  end;
end;

function TAtlasIdeDisruption.Restore(out AError: string): Boolean;
var
  mErrors: TArray<string>;
  mGone: TArray<TGone>;
  mIndex: Integer;
begin
  mGone := FGone;
  FGone := nil;
  SetLength(mErrors, Length(mGone) + 1);
  mErrors[0] := EndFaults;
  for mIndex := High(mGone) downto 0 do
  begin
    mErrors[Length(mGone) - mIndex] := BringBack(mGone[mIndex]);
  end;
  Watch(False);
  AError := Joined(mErrors);
  Result := AError = '';
end;

end.
