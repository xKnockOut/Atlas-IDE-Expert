/// <summary>Gemeinsame Kleinteile der Kompositions-Units der Module: Anmelden, Beschreibung, Zulassung und Abmelden.
/// </summary>
/// <remarks>
/// Gemeinsame Kleinteile der Kompositions-Units der Module (#1455): die
/// Beschreibung des Moduls (Info), die Zulassung vor dem Anmelden (Admit) und
/// das Abmelden in der Finalisierung. Sie stehen hier, damit kein Modul
/// sie kopiert.
/// Admit: Base läuft, das Modul ist noch nicht angemeldet und die
/// Vertragsversion von Base passt (Regel 7). Die erwartete Version übergibt das
/// Modul (seine übersetzte cAtlasCoreContractVersion), sonst verglichen Base
/// und Base. Ebenso seine übersetzte Produktversion (TAtlasVersion.cVersion):
/// Weicht sie von der von Base ab, meldet sich das Modul nicht an (#2372).
/// Load und Unload stehen in der Initialisierung bzw. Finalisierung jeder
/// Kompositions-Unit. Sie rufen das An- und Abmelden des Moduls und halten beide
/// Methoden, solange das Package geladen ist (TAtlasModuleEntries): So kann der
/// Selbsttest „Entladen“ (#3926) das Modul in der laufenden IDE ab- und wieder
/// anmelden.
/// Unregister hält die Reihenfolge des Abbaus an einer Stelle:
/// 1. Scope des Moduls vergessen (danach stellt das Modul nichts mehr bereit),
/// 2. nur solange Base läuft (Regel 5) das Modul bei der Registry abmelden:
///    stoppen und seine Anmeldungen rückwärts lösen (Regel 4); Fehler
///    protokollieren, nicht abbrechen,
/// 3. die modulspezifischen Schritte (ARelease), auch wenn Base schon abgebaut
///    ist: Danach erreicht nichts mehr das Modul (Regel 3),
/// 4. OnModuleReleased mit dem HInstance des Moduls, solange sein Code noch
///    geladen ist: Base nimmt Aktionen, Zeilen und Rückrufe mit Code des Moduls
///    aus seinen eigenen Listen (Benachrichtigungen, Statusfeld), auch die, die
///    das Modul nicht selbst abgemeldet hat. Sonst gäbe Base sie erst beim
///    eigenen Abbau frei, nach dem Entladen des Moduls (Zugriffsverletzung),
/// 5. zuletzt, auch ohne Scope: Laufen noch überfällige Threads aus dem Package
///    des Moduls, wartet TAtlasOverdueThreads.SettleBeforeUnload kurz und hält
///    das Package sonst im Speicher. Das wirkt nur hier, vor FreeLibrary; der
///    Rückruf beim Entladen käme zu spät.
/// ConnectRegistry hängt die Registry an TAtlasMainThread und TAtlasTimeLimit:
/// Einträge eines abgemeldeten Moduls laufen nicht mehr (Regel 3), und
/// Zeitlimit-Arbeiter, die noch in seinem Code hängen, gehen an
/// TAtlasOverdueThreads, bevor Schritt 5 sie abwartet bzw. das Package festhält.
/// Zulassen und Abmelden gehen außerdem an TAtlasHandleEvents (#4010): Im
/// Diagnosemodus steht danach im Protokoll, wie viele GDI- und USER-Objekte
/// das Modul zurückgelassen hat.
/// Base kennt dabei keine Modulnamen (Regel 9): Kennung, Name und Handle gibt
/// das Modul. Das Handle ist das HInstance des Moduls, nie das von Base
/// (Regel 8); deshalb übergibt das Modul es.</remarks>
unit Atlas.IDE.Base.Core.ModuleHost;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Handshake;

type
  /// <summary>Was beim Abmelden eines Moduls freizugeben ist; nil: nichts.</summary>
  TAtlasModuleRelease = record
    /// <summary>Schritt 3: Freigabe des Moduls.</summary>
    Module: TProc;
    /// <summary>Schritt 4: Was Base noch vom Modul hält, mit dessen HInstance.</summary>
    Base: TProc<NativeUInt>;
    /// <summary>Freigabe des Moduls AModule und von Base ABase.</summary>
    constructor Create(const AModule: TProc; const ABase: TProc<NativeUInt>);
  end;

  TAtlasModuleHost = class
  public
    /// <summary>Initialisierung der Kompositions-Unit des Moduls AId: meldet es mit AEnter an und hält beide Methoden
    /// für IAtlasModuleCycle, wenn Base das Modul zulässt. Ein Fehler von AEnter steht danach im Protokoll und geht
    /// weiter: Die IDE entlädt das Package dann und meldet nur, dass es nicht geladen wurde.</summary>
    class procedure Load(const AId: string; const AEnter: TFunc<Boolean>; const ALeave: TProc); static;
    /// <summary>Finalisierung der Kompositions-Unit des Moduls AId: vergisst seine Methoden, meldet es mit ALeave ab
    /// und beendet eine Beobachtung seines Packages AInstance (das HInstance des Moduls).</summary>
    class procedure Unload(const AId: string; AInstance: HMODULE; const ALeave: TProc); static;
    /// <summary>Beschreibung eines Moduls. AVersion und AHandle (sein HInstance) gibt das Modul, damit sie zu
    /// seinem Package gehören und nicht zu Base.</summary>
    class function Info(const AId, AName, AVersion: string; AHandle: NativeUInt; AMinLevel: TAtlasSafeLevel;
      const ASwitch: string): TAtlasModuleInfo; static;
    /// <summary>Darf sich Modul AId anmelden? True mit ARegistry, wenn Base läuft, AScope noch nil ist, die
    /// Vertragsversion von Base AExpected ist und Base dieselbe Produktversion AVersion hat (Regel 7, protokolliert,
    /// wenn nicht). AExpected und AVersion sind die Konstanten, gegen die das Modul übersetzt ist.</summary>
    class function Admit(const AId: string; AExpected: Integer; const AVersion: string;
      const AScope: IAtlasModuleScope; out ARegistry: IAtlasModuleRegistry): Boolean; static;
    /// <summary>Wie Admit mit ARegistry (nil: Base ist abgebaut), dem Ergebnis ACheck des Handschlags und ALog.
    /// </summary>
    class function AdmitTo(const ARegistry: IAtlasModuleRegistry; const AId: string; ACheck: TAtlasContractCheck;
      const AScope: IAtlasModuleScope; const ALog: TProc<string>): Boolean; static;
    /// <summary>Modul AId abmelden (Finalisierung seiner Kompositions-Unit): AScope vergessen, bei der Registry
    /// abmelden, solange Base läuft, dann ARelease (darf nil sein). Ohne AScope (nie angemeldet oder schon
    /// abgemeldet) entfallen diese Schritte. Dann löst Base über OnModuleReleased, was es noch mit Code des Packages
    /// AInstance (das HInstance des Moduls; 0 = keins) hält, und zuletzt werden dessen überfällige Threads
    /// abgewartet bzw. wird das Package festgehalten.</summary>
    class procedure Unregister(var AScope: IAtlasModuleScope; const AId: string; AInstance: HMODULE;
      const ARelease: TProc); static;
    /// <summary>Wie Unregister mit ARegistry (nil: Base ist abgebaut), ARelease für Schritt 3 und 4 und ALog
    /// für die Fehler des Abbaus.</summary>
    class procedure UnregisterFrom(const ARegistry: IAtlasModuleRegistry; var AScope: IAtlasModuleScope;
      const AId: string; AInstance: HMODULE; const ARelease: TAtlasModuleRelease;
      const ALog: TProc<string>); static;
    /// <summary>Meldet Modul AId bei ARegistry ab, wenn sein eigener Weg (Unregister) gescheitert ist: Die Registry
    /// stoppt es und löst alles aus seinem Scope. Fehler dabei stehen im Protokoll.</summary>
    class procedure Withdraw(const ARegistry: IAtlasModuleRegistry; const AId: string); static;
    /// <summary>Einträge in den Hauptthread verfallen mit ihrem Modul: ARegistry meldet Ab- und Anmelden mit
    /// dem Handle des Packages an TAtlasMainThread (CloseModule, OpenModule); beim Abmelden übergibt
    /// TAtlasTimeLimit.ReleaseModule hängende Arbeiter mit Code des Moduls an TAtlasOverdueThreads. Base ruft das
    /// schon in der Initialisierung: Module können sich anmelden, bevor die IDE Register von Base ruft (Regel 1).
    /// </summary>
    class procedure ConnectRegistry(ARegistry: TAtlasModuleRegistry); static;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.GuiHandles,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.ModuleTime,
  Atlas.Plugin.Diagnostics.TimeLimit,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Base.Core.Modules.Entries;

const
  cLogContractMismatch = 'Module %s: contract version of Base does not match, not registered';
  cLogProductMismatch = 'Module %s: built for another Atlas version than Base, not registered';
  cLogRegisterFailed = 'Module %s not registered, its package is not loaded: %s';
  cLogUnregisterFailed = 'Module %s not unregistered cleanly: %s';
  cLogReleaseFailed = 'Module $%x: releasing its callbacks in Base failed: %s';

procedure LogToGuard(AText: string);
begin
  TAtlasGuard.Log(AText);
end;

{ TAtlasModuleRelease }

constructor TAtlasModuleRelease.Create(const AModule: TProc; const ABase: TProc<NativeUInt>);
begin
  Module := AModule;
  Base := ABase;
end;

{ TAtlasModuleHost }

class procedure TAtlasModuleHost.Load(const AId: string; const AEnter: TFunc<Boolean>; const ALeave: TProc);
begin
  try
    TAtlasModuleEntries.Load(AId, AEnter, ALeave);
  except
    on E: Exception do
    begin
      TAtlasGuard.Log(Format(cLogRegisterFailed, [AId, TAtlasGuard.ErrorText(E)], TFormatSettings.Invariant));
      raise;
    end;
  end;
end;

class procedure TAtlasModuleHost.Unload(const AId: string; AInstance: HMODULE; const ALeave: TProc);
begin
  TAtlasModuleEntries.Unload(AId, NativeUInt(AInstance), ALeave);
end;

class function TAtlasModuleHost.Info(const AId, AName, AVersion: string; AHandle: NativeUInt;
  AMinLevel: TAtlasSafeLevel; const ASwitch: string): TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := AId;
  Result.Name := AName;
  Result.Version := AVersion;
  Result.Handle := AHandle;
  Result.MinLevel := AMinLevel;
  Result.Switch := ASwitch;
end;

class function TAtlasModuleHost.Admit(const AId: string; AExpected: Integer; const AVersion: string;
  const AScope: IAtlasModuleScope; out ARegistry: IAtlasModuleRegistry): Boolean;
var
  mLog: TProc<string>;
  mCheck: TAtlasContractCheck;
begin
  ARegistry := AtlasModuleRegistry;
  if (ARegistry = nil) or (AScope <> nil) then
  begin
    Exit(False);
  end;
  mLog := LogToGuard;
  // Regel 8: Base über FindClassHInstance einer Base-Klasse, nicht über HInstance.
  mCheck := TAtlasContractHandshake.Check(FindClassHInstance(TAtlasModuleRegistry), AExpected);
  // TAtlasVersion.cVersion ist hier die Version von Base, AVersion die des Moduls.
  mCheck := TAtlasContractHandshake.WithProduct(mCheck, TAtlasVersion.cVersion, AVersion);
  Result := AdmitTo(ARegistry, AId, mCheck, AScope, mLog);
end;

class function TAtlasModuleHost.AdmitTo(const ARegistry: IAtlasModuleRegistry; const AId: string;
  ACheck: TAtlasContractCheck; const AScope: IAtlasModuleScope; const ALog: TProc<string>): Boolean;
begin
  if (ARegistry = nil) or (AScope <> nil) then
  begin
    Exit(False);
  end;
  Result := ACheck = ccMatch;
  if ACheck = ccProductMismatch then
  begin
    ALog(Format(cLogProductMismatch, [AId], TFormatSettings.Invariant));
  end
  else if not Result then
  begin
    ALog(Format(cLogContractMismatch, [AId], TFormatSettings.Invariant));
  end;
  if Result then
  begin
    TAtlasHandleEvents.Opening(TAtlasHandleOwner.Module, AId);
  end;
end;

class procedure TAtlasModuleHost.Unregister(var AScope: IAtlasModuleScope; const AId: string; AInstance: HMODULE;
  const ARelease: TProc);
var
  mLog: TProc<string>;
  mReleased: TProc<NativeUInt>;
  mRegistry: TAtlasModuleRegistry;
begin
  mLog := LogToGuard;
  mReleased := nil;
  // Regel 5: Die Registry ist nil, wenn Base das Modul in seiner Finalisierung schon abgemeldet hat.
  mRegistry := AtlasModuleRegistryInstance;
  if mRegistry <> nil then
  begin
    mReleased := mRegistry.OnModuleReleased;
  end;
  UnregisterFrom(AtlasModuleRegistry, AScope, AId, AInstance, TAtlasModuleRelease.Create(ARelease, mReleased), mLog);
end;

/// <summary>Meldet AId bei ARegistry ab; Fehler gehen an ALog.</summary>
procedure UnregisterAt(const ARegistry: IAtlasModuleRegistry; const AId: string; const ALog: TProc<string>);
var
  mFailure: string;
begin
  for mFailure in ARegistry.UnregisterModule(AId) do
  begin
    ALog(Format(cLogUnregisterFailed, [AId, mFailure], TFormatSettings.Invariant));
  end;
end;

class procedure TAtlasModuleHost.Withdraw(const ARegistry: IAtlasModuleRegistry; const AId: string);
var
  mLog: TProc<string>;
begin
  mLog := LogToGuard;
  UnregisterAt(ARegistry, AId, mLog);
end;

/// <summary>Schritte 1 bis 3 der Abmeldung (siehe Unit-Kopf); AScope ist zugewiesen.</summary>
procedure ReleaseScope(const ARegistry: IAtlasModuleRegistry; var AScope: IAtlasModuleScope; const AId: string;
  const ARelease: TProc; const ALog: TProc<string>);
begin
  AScope := nil;
  if ARegistry <> nil then
  begin
    UnregisterAt(ARegistry, AId, ALog);
  end;
  if Assigned(ARelease) then
  begin
    ARelease;
  end;
end;

/// <summary>Schritt 4 der Abmeldung über AReleased; ein Fehler darf das Entladen nicht aufhalten.</summary>
procedure ReleaseModuleCode(AInstance: HMODULE; const AReleased: TProc<NativeUInt>; const ALog: TProc<string>);
begin
  if not Assigned(AReleased) then
  begin
    Exit;
  end;
  try
    AReleased(NativeUInt(AInstance));
  except
    on E: Exception do
      ALog(Format(cLogReleaseFailed, [NativeUInt(AInstance), E.ClassName], TFormatSettings.Invariant));
  end;
end;

class procedure TAtlasModuleHost.UnregisterFrom(const ARegistry: IAtlasModuleRegistry;
  var AScope: IAtlasModuleScope; const AId: string; AInstance: HMODULE;
  const ARelease: TAtlasModuleRelease; const ALog: TProc<string>);
begin
  if AScope <> nil then
  begin
    ReleaseScope(ARegistry, AScope, AId, ARelease.Module, ALog);
    TAtlasHandleEvents.Closed(TAtlasHandleOwner.Module, AId);
  end;
  if AInstance = 0 then
  begin
    Exit;
  end;
  // Schritt 4: Was Base noch vom Modul hält, jetzt lösen, solange sein Code geladen ist.
  ReleaseModuleCode(AInstance, ARelease.Base, ALog);
  // Schritt 5, auch ohne Scope: ARelease kann eben noch Threads an TAtlasOverdueThreads übergeben haben.
  TAtlasOverdueThreads.SettleBeforeUnload(AInstance);
end;

class procedure TAtlasModuleHost.ConnectRegistry(ARegistry: TAtlasModuleRegistry);
begin
  ARegistry.OnModuleClosing :=
    procedure(AHandle: NativeUInt)
    begin
      TAtlasMainThread.CloseModule(AHandle);
      TAtlasModuleTime.CloseModule(AHandle);
      TAtlasTimeLimit.ReleaseModule(AHandle);
    end;
  ARegistry.OnModuleOpened :=
    procedure(AHandle: NativeUInt)
    begin
      TAtlasMainThread.OpenModule(AHandle);
      TAtlasModuleTime.OpenModule(AHandle);
    end;
end;

end.
