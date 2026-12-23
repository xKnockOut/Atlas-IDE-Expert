/// <summary>Meldet Module in der laufenden IDE ab und wieder an, zählt späte Aufrufe und vergleicht mit vorher.
/// </summary>
/// <remarks>
/// Umsetzung von IAtlasModuleCycle für den Selbsttest „Entladen“ (#3926):
/// - Unload merkt den Zustand des Moduls in der Registry (läuft es, welche Teile laufen, was es bereitstellt), ruft das
///   Abmelden des Moduls (TAtlasModuleEntries, derselbe Weg wie in seiner Finalisierung) und beobachtet danach dessen
///   Package (TAtlasLateCalls). Vorher ist nichts zu zählen: Beim Abmelden selbst läuft noch Code des Moduls.
/// - Load beendet die Beobachtung, merkt ihre Zahlen und ruft das Anmelden des Moduls. Scheitert es mittendrin, wird
///   das halb angemeldete Modul wieder abgemeldet: Der nächste Versuch meldet es ganz an.
/// - Changes vergleicht den jetzigen Zustand mit dem gemerkten. Teile starten nach dem Anmelden erst im nächsten
///   Durchlauf der Nachrichtenschleife; der Aufrufer fragt darum, bis nichts mehr übrig ist oder seine Zeit um ist.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Core.Modules.Cycle;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Contract.LateCalls,
  Atlas.IDE.Base.Foundation.ModuleCycle,
  Atlas.IDE.Base.Core.Modules.Entries,
  Atlas.IDE.Base.Core.Modules.Registry;

type
  /// <summary>Zustand eines Moduls in der Registry.</summary>
  TAtlasModuleState = record
    /// <summary>Angemeldet?</summary>
    Registered: Boolean;
    /// <summary>HInstance seines Packages; 0 unbekannt.</summary>
    Handle: NativeUInt;
    /// <summary>„module“, wenn das Modul läuft, „part Name“ je laufendem Teil, „contribution {IID}“ je Beitrag.
    /// </summary>
    Items: TArray<string>;
    /// <summary>Zustand des Moduls AModuleId in ARegistry.</summary>
    class function Read(ARegistry: TAtlasModuleRegistry; const AModuleId: string): TAtlasModuleState; static;
    /// <summary>Was gegenüber ABefore fehlt („missing …“) oder dazukam („extra …“).</summary>
    function ChangesSince(const ABefore: TAtlasModuleState): TArray<string>;
  end;

  /// <summary>Ab- und Anmelden über die Einträge in TAtlasModuleEntries.</summary>
  TAtlasModuleCycle = class(TInterfacedObject, IAtlasModuleCycle)
  private type
    /// <summary>Zustand vor dem letzten Abmelden und die späten Aufrufe bis zum Anmelden.</summary>
    TRecord = record
      Before: TAtlasModuleState;
      Calls: TArray<TAtlasLateCall>;
    end;
  private
    FRegistry: TFunc<TAtlasModuleRegistry>;
    /// <summary>Meldet ein Modul (Kennung) bei der Registry ab, wenn sein eigener Weg gescheitert ist.</summary>
    FWithdraw: TProc<string>;
    FRecords: TDictionary<string, TRecord>;
    /// <summary>Führt ABody zum Modul AModuleId aus; bei einem Fehler Failed und eine Zeile im Protokoll.</summary>
    function Guarded(const AModuleId: string; const ABody: TFunc<Boolean>): TAtlasModuleStep;
    /// <summary>Meldet das Modul AModuleId ab, dessen Anmelden mittendrin gescheitert ist (AEntry: sein Eintrag), und
    /// beobachtet sein Package weiter.</summary>
    procedure TakeBack(const AModuleId: string; const AEntry: TAtlasModuleEntry);
  public
    /// <summary>ARegistry: die Registry von Base, bei jedem Aufruf neu gelesen; nil nach ihrem Abbau. AWithdraw:
    /// meldet das Modul mit dieser Kennung bei der Registry ab, wenn sein eigener Weg gescheitert ist.</summary>
    constructor Create(const ARegistry: TFunc<TAtlasModuleRegistry>; const AWithdraw: TProc<string>);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Modules: TArray<string>;
    /// <inheritdoc/>
    function IsLoaded(const AModuleId: string): Boolean;
    /// <inheritdoc/>
    function Unload(const AModuleId: string): TAtlasModuleStep;
    /// <inheritdoc/>
    function Load(const AModuleId: string): TAtlasModuleStep;
    /// <inheritdoc/>
    function LateCalls(const AModuleId: string): TArray<TAtlasLateCall>;
    /// <inheritdoc/>
    function Changes(const AModuleId: string): TArray<string>;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.LateCalls,
  Atlas.IDE.Base.Foundation.Modules;

const
  // Zeilen für den Bericht des Selbsttests und das Protokoll (nie übersetzt).
  cRunning = 'module';
  cPart = 'part ';
  cContribution = 'contribution ';
  cMissing = 'missing ';
  cExtra = 'extra ';
  cNotRegistered = 'not registered';
  cLogFailed = 'Module %s: unregistering or registering in the running IDE failed: %s';

/// <summary>Hängt an ATarget jede Zeile aus AFrom an, die in AOther fehlt, mit APrefix davor; mehrfache zählen
/// einzeln.</summary>
procedure AppendRest(const AFrom, AOther: TArray<string>; const APrefix: string; ATarget: TList<string>);
var
  mRest: TList<string>;
  mItem: string;
begin
  mRest := TList<string>.Create;
  try
    mRest.AddRange(AOther);
    for mItem in AFrom do
    begin
      if mRest.Remove(mItem) < 0 then
      begin
        ATarget.Add(APrefix + mItem);
      end;
    end;
  finally
    mRest.Free;
  end;
end;

{ TAtlasModuleState }

class function TAtlasModuleState.Read(ARegistry: TAtlasModuleRegistry; const AModuleId: string): TAtlasModuleState;
var
  mItems: TList<string>;
  mModule: IAtlasModule;
  mProvided: TAtlasProvided;
  mPart: IAtlasFeaturePart;
  mIID: TGUID;
begin
  Result := Default(TAtlasModuleState);
  Result.Registered := (ARegistry <> nil) and ARegistry.FindModule(AModuleId, mModule);
  if not Result.Registered then
  begin
    Exit;
  end;
  Result.Handle := mModule.Info.Handle;
  mItems := TList<string>.Create;
  try
    if mModule.IsActive then
    begin
      mItems.Add(cRunning);
    end;
    for mProvided in ARegistry.Provisions(IAtlasFeaturePart) do
    begin
      if (mProvided.OwnerId = AModuleId) and Supports(mProvided.Instance, IAtlasFeaturePart, mPart)
        and mPart.IsActive then
      begin
        mItems.Add(cPart + mPart.Name);
      end;
    end;
    for mIID in ARegistry.ProvidedBy(AModuleId) do
    begin
      mItems.Add(cContribution + GUIDToString(mIID));
    end;
    Result.Items := mItems.ToArray;
  finally
    mItems.Free;
  end;
end;

function TAtlasModuleState.ChangesSince(const ABefore: TAtlasModuleState): TArray<string>;
var
  mChanges: TList<string>;
begin
  if not Registered then
  begin
    Result := TArray<string>.Create(cNotRegistered);
    Exit;
  end;
  mChanges := TList<string>.Create;
  try
    AppendRest(ABefore.Items, Items, cMissing, mChanges);
    AppendRest(Items, ABefore.Items, cExtra, mChanges);
    Result := mChanges.ToArray;
  finally
    mChanges.Free;
  end;
end;

{ TAtlasModuleCycle }

constructor TAtlasModuleCycle.Create(const ARegistry: TFunc<TAtlasModuleRegistry>;
  const AWithdraw: TProc<string>);
begin
  inherited Create;
  FRegistry := ARegistry;
  FWithdraw := AWithdraw;
  FRecords := TDictionary<string, TRecord>.Create;
end;

destructor TAtlasModuleCycle.Destroy;
begin
  FRecords.Free;
  inherited Destroy;
end;

function TAtlasModuleCycle.Guarded(const AModuleId: string; const ABody: TFunc<Boolean>): TAtlasModuleStep;
begin
  Result := TAtlasModuleStep.Failed;
  try
    if ABody() then
    begin
      Result := TAtlasModuleStep.Done;
    end;
  except
    on E: Exception do
    begin
      TAtlasGuard.Log(Format(cLogFailed, [AModuleId, TAtlasGuard.ErrorText(E)], TFormatSettings.Invariant));
    end;
  end;
end;

procedure TAtlasModuleCycle.TakeBack(const AModuleId: string; const AEntry: TAtlasModuleEntry);
var
  mRecord: TRecord;
begin
  Guarded(AModuleId,
    function: Boolean
    begin
      AEntry.Leave();
      Result := True;
    end);
  if IsLoaded(AModuleId) then
  begin
    // Der eigene Weg des Moduls reicht nicht: Die Registry löst alles, was über seinen Scope angemeldet ist.
    FWithdraw(AModuleId);
  end;
  if FRecords.TryGetValue(AModuleId, mRecord) then
  begin
    TAtlasLateCalls.Watch(mRecord.Before.Handle);
  end;
end;

function TAtlasModuleCycle.Modules: TArray<string>;
begin
  Result := TAtlasModuleEntries.Ids;
end;

function TAtlasModuleCycle.IsLoaded(const AModuleId: string): Boolean;
begin
  Result := TAtlasModuleState.Read(FRegistry(), AModuleId).Registered;
end;

function TAtlasModuleCycle.Unload(const AModuleId: string): TAtlasModuleStep;
var
  mEntry: TAtlasModuleEntry;
  mRecord: TRecord;
begin
  if not TAtlasModuleEntries.Find(AModuleId, mEntry) then
  begin
    Result := TAtlasModuleStep.Unknown;
    Exit;
  end;
  mRecord := Default(TRecord);
  mRecord.Before := TAtlasModuleState.Read(FRegistry(), AModuleId);
  if not mRecord.Before.Registered then
  begin
    Result := TAtlasModuleStep.Unchanged;
    Exit;
  end;
  FRecords.AddOrSetValue(AModuleId, mRecord);
  Result := Guarded(AModuleId,
    function: Boolean
    begin
      mEntry.Leave();
      Result := not IsLoaded(AModuleId);
    end);
  if not IsLoaded(AModuleId) then
  begin
    TAtlasLateCalls.Watch(mRecord.Before.Handle);
  end;
end;

function TAtlasModuleCycle.Load(const AModuleId: string): TAtlasModuleStep;
var
  mEntry: TAtlasModuleEntry;
  mRecord: TRecord;
begin
  if not TAtlasModuleEntries.Find(AModuleId, mEntry) then
  begin
    Result := TAtlasModuleStep.Unknown;
    Exit;
  end;
  if IsLoaded(AModuleId) then
  begin
    Result := TAtlasModuleStep.Unchanged;
    Exit;
  end;
  if FRecords.TryGetValue(AModuleId, mRecord) then
  begin
    mRecord.Calls := mRecord.Calls + TAtlasLateCalls.Unwatch(mRecord.Before.Handle);
    FRecords.AddOrSetValue(AModuleId, mRecord);
  end;
  Result := Guarded(AModuleId, mEntry.Enter);
  if (Result = TAtlasModuleStep.Failed) and IsLoaded(AModuleId) then
  begin
    TakeBack(AModuleId, mEntry);
  end;
end;

function TAtlasModuleCycle.LateCalls(const AModuleId: string): TArray<TAtlasLateCall>;
var
  mRecord: TRecord;
begin
  Result := nil;
  if FRecords.TryGetValue(AModuleId, mRecord) then
  begin
    Result := mRecord.Calls + TAtlasLateCalls.Calls(mRecord.Before.Handle);
  end;
end;

function TAtlasModuleCycle.Changes(const AModuleId: string): TArray<string>;
var
  mRecord: TRecord;
begin
  Result := nil;
  if FRecords.TryGetValue(AModuleId, mRecord) then
  begin
    Result := TAtlasModuleState.Read(FRegistry(), AModuleId).ChangesSince(mRecord.Before);
  end;
end;

end.
