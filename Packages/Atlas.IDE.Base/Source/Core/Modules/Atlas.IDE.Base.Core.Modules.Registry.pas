/// <summary>Modul-Registry von Base: Module, Bereitstellungen und Hörer, mit gemerkter Liste bekannter
/// Module.</summary>
/// <remarks>
/// Modul-Registry von Base (#1455, Regeln 1–5, 8, 9):
/// - AtlasModuleRegistry besteht ab der Unit-Initialisierung (verzögert
///   erzeugt); nach dem Abbau in der Finalisierung liefert es nil, damit Module
///   sich in ihrer Finalisierung nur abmelden, solange Base läuft (Regel 5).
/// - Die Modulliste entsteht nur aus Anmeldungen (Regel 9). Jedes Modul, das
///   sich einmal angemeldet hat, bleibt mit Id, Name und Version bekannt und
///   steht unter „$modules.known“ in der Ablage der Einstellungen, sobald Base
///   sie mit UseStorage setzt.
/// - Abmelden stoppt ein aktives Modul und löst seinen Scope rückwärts; ein
///   Fehler hält den Abbau nicht an (wie TAtlasFeatureTable.StopAll, #886).
///   Zuerst ruft es OnModuleClosing mit Info.Handle (TAtlasModuleHost.ConnectRegistry
///   verbindet es mit TAtlasMainThread.CloseModule und TAtlasTimeLimit.ReleaseModule:
///   wartende Einträge und hängende Zeitlimit-Arbeiter des Moduls liefen sonst nach
///   dem Entladen seines Packages in nicht mehr geladenem Code),
///   Anmelden ruft OnModuleOpened. Ohne gesetzte Haken meldet die Registry
///   nur an und ab.
/// - Objekte nach Interface-GUID (Provide/FindAll); die Registry versteht
///   nicht, was dahinter steckt.
/// - Änderungsmeldung außerhalb der Sperre; ein gelöster Hörer wird auch
///   mitten in einer Meldung nicht mehr gerufen (Regel 3). Wirft ein Hörer,
///   erfahren die übrigen die Änderung trotzdem; danach meldet die Registry den
///   Fehler (EAtlasModuleRegistry), beim Abmelden im Ergebnis.</remarks>
unit Atlas.IDE.Base.Core.Modules.Registry;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Text.TestSeam,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Registration,
  Atlas.Plugin.Registration.Contract;

const
  /// <summary>Name der Liste bekannter Module in der Ablage der Einstellungen.</summary>
  cAtlasKnownModulesName = '$modules.known';

type
  /// <summary>Ablage der Liste bekannter Module: Text unter cAtlasKnownModulesName lesen und schreiben. Base
  /// verbindet sie mit der Ablage der Einstellungen; Default = ohne Ablage.</summary>
  TAtlasKnownModulesStore = record
    ReadText: TFunc<string>;
    WriteText: TProc<string>;
    /// <summary>True, wenn Lesen und Schreiben gesetzt sind.</summary>
    function Assigned: Boolean;
  end;

type
  /// <summary>Liste bekannter Module als Text: je Modul eine Zeile „Id Tab Name Tab Version“. Tabulatoren und
  /// Zeilenumbrüche in den Angaben werden zu Leerzeichen.</summary>
  TAtlasKnownModulesText = class
  public
    /// <summary>Text der bekannten Module AModules für die Ablage.</summary>
    class function Encode(const AModules: TArray<TAtlasModuleInfo>): string; static;
    /// <summary>Zeilen ohne Id und doppelte Ids werden übergangen; Handle ist immer 0.</summary>
    class function Decode(const AText: string): TArray<TAtlasModuleInfo>; static;
  end;

  TAtlasModuleRegistry = class(TInterfacedObject, IAtlasModuleRegistry)
  private type
    TModuleEntry = record
      Module: IAtlasModule;
      Info: TAtlasModuleInfo;
      Scope: TObject;
      ScopeRef: IAtlasModuleScope;
    end;

    TProvision = record
      IID: TGUID;
      Instance: IInterface;
      OwnerId: string;
      Item: TAtlasRegistration;
      Ref: IAtlasRegistration;
    end;

  private
    FLock: TCriticalSection;
    FModules: TList<TModuleEntry>;
    FProvisions: TList<TProvision>;
    FListeners: TAtlasListenerList<IAtlasRegistryListener>;
    FKnown: TList<TAtlasModuleInfo>;
    FStore: TAtlasKnownModulesStore;
    FShutDown: Boolean;
    FOnModuleClosing: TProc<NativeUInt>;
    FOnModuleOpened: TProc<NativeUInt>;
    FOnModuleReleased: TProc<NativeUInt>;
    /// <summary>Index des angemeldeten Moduls AModuleId; -1, wenn nicht da.</summary>
    function IndexOfModule(const AModuleId: string): Integer;
    /// <summary>Index des bekannten Moduls AModuleId; -1, wenn nicht da.</summary>
    function IndexOfKnown(const AModuleId: string): Integer;
    /// <summary>Merkt AInfo in der Liste der bekannten Module und speichert sie.</summary>
    procedure RememberModule(const AInfo: TAtlasModuleInfo);
    /// <summary>Schreibt die bekannten Module in die Ablage, falls gesetzt.</summary>
    procedure SaveKnown;
    /// <summary>Meldet die Änderung AKind zu Modul AModuleId und Schnittstelle AIID an alle Hörer; Fehler stehen im
    /// Ergebnis.</summary>
    function Notify(AKind: TAtlasRegistryChangeKind; const AModuleId: string; const AIID: TGUID): TArray<string>;
    /// <summary>Meldet die Änderung AKind zum Modul AModuleId ohne Schnittstelle.</summary>
    function NotifyModule(AKind: TAtlasRegistryChangeKind; const AModuleId: string): TArray<string>;
    /// <summary>Stellt AObject bereit und meldet es den Hörern; deren Fehler in AFailures, nicht geworfen: Der
    /// Aufrufer übernimmt die Anmeldung erst und wirft dann (ein Scope muss sie auch bei Fehlern besitzen).</summary>
    function AddProvision(const AOwnerId: string; const AIID: TGUID; const AObject: IInterface;
      out AFailures: TArray<string>): IAtlasRegistration;
    /// <summary>Meldet den Hörer AListener für das Modul AOwnerId an; nil löst eine Ausnahme aus.</summary>
    function AddListener(const AOwnerId: string; const AListener: IAtlasRegistryListener): IAtlasRegistration;
    /// <summary>Entfernt die Bereitstellung AItem und meldet das den Hörern.</summary>
    procedure RemoveProvision(AItem: TAtlasRegistration);
    /// <summary>Entfernt den Hörer AItem.</summary>
    procedure RemoveListener(AItem: TAtlasRegistration);
    /// <summary>Löst eine Ausnahme mit allen Fehlern AFailures aus; ohne Fehler nichts.</summary>
    class procedure RaiseFailures(const AFailures: TArray<string>); static;
  public
    /// <summary>Leere Registry ohne Ablage.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function RegisterModule(const AModule: IAtlasModule): IAtlasModuleScope;
    /// <inheritdoc/>
    function UnregisterModule(const AModuleId: string): TArray<string>;
    /// <inheritdoc/>
    function Modules: TArray<IAtlasModule>;
    /// <inheritdoc/>
    function FindModule(const AModuleId: string; out AModule: IAtlasModule): Boolean;
    /// <inheritdoc/>
    function Known: TArray<TAtlasKnownModule>;
    /// <summary>Entfernt ein nicht angemeldetes Modul aus der Liste der bekannten (für Tests); False, wenn es
    /// angemeldet oder unbekannt ist.</summary>
    [TestSeam]
    function ForgetModule(const AModuleId: string): Boolean;
    /// <inheritdoc/>
    function IsModuleHandle(AHandle: NativeUInt): Boolean;
    /// <inheritdoc/>
    function Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
    /// <inheritdoc/>
    function FindAll(const AIID: TGUID): TArray<IInterface>;
    /// <inheritdoc/>
    function Provisions(const AIID: TGUID): TArray<TAtlasProvided>;
    /// <summary>Schnittstellen aller Objekte, die das Modul AOwnerId gerade bereitstellt, in Reihenfolge der
    /// Bereitstellung; dieselbe so oft, wie es sie bereitstellt.</summary>
    function ProvidedBy(const AOwnerId: string): TArray<TGUID>;
    /// <inheritdoc/>
    function Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
    /// <summary>Ablage der Einstellungen setzen (Base beim Laden): Die dort gespeicherte Liste bekannter Module
    /// kommt zuerst, bisher bekannte, die dort fehlen, folgen; das Ergebnis wird zurückgeschrieben.</summary>
    procedure UseStorage(const AStore: TAtlasKnownModulesStore);
    /// <summary>Alle Module rückwärts abmelden und keine neuen mehr annehmen (Finalisierung von Base, Regel 5).
    /// Ergebnis wie UnregisterModule, über alle Module.</summary>
    function ShutDown: TArray<string>;
    /// <summary>Vor dem Stopp eines abmeldenden Moduls, mit dessen Info.Handle (auch 0); vor jedem Anmelden
    /// von Modulen gesetzt (Initialisierung der Komposition).</summary>
    property OnModuleClosing: TProc<NativeUInt> read FOnModuleClosing write FOnModuleClosing;
    /// <summary>Nach dem Anmelden eines Moduls, mit dessen Info.Handle (auch 0).</summary>
    property OnModuleOpened: TProc<NativeUInt> read FOnModuleOpened write FOnModuleOpened;
    /// <summary>Schritt 4 der Abmeldung über TAtlasModuleHost.Unregister: mit dem HInstance des Moduls, vor dem
    /// Entladen. Setzt die Komposition von Base; nil vorher und nach ihrem Abbau.</summary>
    property OnModuleReleased: TProc<NativeUInt> read FOnModuleReleased write FOnModuleReleased;
  end;

/// <summary>Die Registry von Base; nil nach dem Abbau in der Finalisierung (Regel 5).</summary>
function AtlasModuleRegistry: IAtlasModuleRegistry;
/// <summary>Dieselbe Registry für Base selbst (UseStorage); nil nach dem Abbau.</summary>
function AtlasModuleRegistryInstance: TAtlasModuleRegistry;

implementation

uses
  Atlas.Text.LogMarks,
  Atlas.Text.Lines;

const
  // Ausnahme- und Protokolltexte für Entwickler von Modulen (nie übersetzt).
  cScopeClosed = 'Modul %s ist abgemeldet; es kann nichts mehr anmelden';
  cListenerOf = 'Hörer von ';
  cNotSupported = 'Objekt unterstützt %s nicht';
  cNoListener = 'Kein Hörer angegeben';
  cNoModule = 'Kein Modul angegeben';
  cNoModuleId = 'Modul ohne Id';
  cShutDown = 'Base ist abgebaut; Modul %s wird nicht angemeldet';
  cAlreadyRegistered = 'Modul %s ist schon angemeldet';

type
  TAtlasModuleScope = class(TInterfacedObject, IAtlasModuleScope)
  private
    FLock: TCriticalSection;
    FRegistry: TAtlasModuleRegistry;
    FModuleId: string;
    FOpen: Boolean;
    FOwned: TList<IAtlasRegistration>;
    function Registry: TAtlasModuleRegistry;
  public
    constructor Create(ARegistry: TAtlasModuleRegistry; const AModuleId: string);
    destructor Destroy; override;
    function ModuleId: string;
    function IsOpen: Boolean;
    procedure Own(const ARegistration: IAtlasRegistration);
    function Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
    function Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
    /// <summary>Schließen und jede Anmeldung rückwärts lösen; Ergebnis: fehlgeschlagene als „Klasse:
    /// Meldung“.</summary>
    function Close: TArray<string>;
    /// <summary>Registry abgebaut: schließen, ohne die Anmeldungen zu lösen (sie sind schon abgetrennt).</summary>
    procedure Detach;
  end;

  TAtlasProvisionRegistration = class(TAtlasRegistration)
  private
    FRegistry: TAtlasModuleRegistry;
  protected
    procedure DoRevoke; override;
  public
    constructor Create(ARegistry: TAtlasModuleRegistry);
  end;

  TAtlasListenerRegistration = class(TAtlasRegistration)
  private
    FRegistry: TAtlasModuleRegistry;
  protected
    procedure DoRevoke; override;
  public
    constructor Create(ARegistry: TAtlasModuleRegistry);
  end;

const
  cNoIID: TGUID = '{00000000-0000-0000-0000-000000000000}';

var
  GRegistry: IAtlasModuleRegistry;
  GRegistryInstance: TAtlasModuleRegistry;
  GTornDown: Boolean;

function AtlasModuleRegistry: IAtlasModuleRegistry;
begin
  if (GRegistry = nil) and not GTornDown then
  begin
    GRegistryInstance := TAtlasModuleRegistry.Create;
    GRegistry := GRegistryInstance;
  end;
  Result := GRegistry;
end;

function AtlasModuleRegistryInstance: TAtlasModuleRegistry;
begin
  AtlasModuleRegistry;
  Result := GRegistryInstance;
end;

function FailureOf(const AStep: string; AError: Exception): string;
begin
  Result := AStep + ': ' + AError.ClassName + ': ' + TLogMarks.Text(AError.Message);
end;

procedure AppendFailures(var AList: TArray<string>; const AMore: TArray<string>);
var
  mItem: string;
begin
  for mItem in AMore do
  begin
    AList := AList + [mItem];
  end;
end;

function CleanField(const AText: string): string;
begin
  Result := TTextLines.NormalizeLineBreaks(StringReplace(AText, #9, ' ', [rfReplaceAll]), ' ');
end;

{ TAtlasKnownModulesText }

class function TAtlasKnownModulesText.Encode(const AModules: TArray<TAtlasModuleInfo>): string;
var
  mInfo: TAtlasModuleInfo;
begin
  Result := '';
  for mInfo in AModules do
  begin
    if Result <> '' then
    begin
      Result := Result + #10;
    end;
    Result := Result + CleanField(mInfo.Id) + #9 + CleanField(mInfo.Name) + #9 + CleanField(mInfo.Version);
  end;
end;

class function TAtlasKnownModulesText.Decode(const AText: string): TArray<TAtlasModuleInfo>;
var
  mLines: TArray<string>;
  mFields: TArray<string>;
  mLine: string;
  mInfo: TAtlasModuleInfo;
  mSeen: THashSet<string>;
begin
  Result := nil;
  mLines := StringReplace(AText, #13, '', [rfReplaceAll]).Split([#10]);
  mSeen := THashSet<string>.Create;
  try
    for mLine in mLines do
    begin
      mFields := mLine.Split([#9]);
      if (Length(mFields) = 0) or (Trim(mFields[0]) = '') or mSeen.Contains(Trim(mFields[0])) then
      begin
        Continue;
      end;
      mInfo := Default(TAtlasModuleInfo);
      mInfo.Id := Trim(mFields[0]);
      if Length(mFields) > 1 then
      begin
        mInfo.Name := mFields[1];
      end;
      if Length(mFields) > 2 then
      begin
        mInfo.Version := mFields[2];
      end;
      mSeen.Add(mInfo.Id);
      Result := Result + [mInfo];
    end;
  finally
    mSeen.Free;
  end;
end;

{ TAtlasModuleScope }

constructor TAtlasModuleScope.Create(ARegistry: TAtlasModuleRegistry; const AModuleId: string);
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FRegistry := ARegistry;
  FModuleId := AModuleId;
  FOpen := True;
  FOwned := TList<IAtlasRegistration>.Create;
end;

destructor TAtlasModuleScope.Destroy;
begin
  FOwned.Free;
  FLock.Free;
  inherited;
end;

function TAtlasModuleScope.Registry: TAtlasModuleRegistry;
begin
  FLock.Acquire;
  try
    if not FOpen then
    begin
      raise EAtlasModuleRegistry.CreateFmt(cScopeClosed, [FModuleId]);
    end;
    Result := FRegistry;
  finally
    FLock.Release;
  end;
end;

function TAtlasModuleScope.ModuleId: string;
begin
  Result := FModuleId;
end;

function TAtlasModuleScope.IsOpen: Boolean;
begin
  FLock.Acquire;
  try
    Result := FOpen;
  finally
    FLock.Release;
  end;
end;

procedure TAtlasModuleScope.Own(const ARegistration: IAtlasRegistration);
var
  mOpen: Boolean;
  mIndex: Integer;
begin
  if ARegistration = nil then
  begin
    Exit;
  end;
  FLock.Acquire;
  try
    mOpen := FOpen;
    if mOpen then
    begin
      // Schon gelöste Anmeldungen (etwa gelieferte Antworten) fallen weg, damit die Liste nicht wächst.
      for mIndex := FOwned.Count - 1 downto 0 do
      begin
        if FOwned[mIndex].IsRevoked then
        begin
          FOwned.Delete(mIndex);
        end;
      end;
      FOwned.Add(ARegistration);
    end;
  finally
    FLock.Release;
  end;
  if not mOpen then
  begin
    ARegistration.Revoke;
  end;
end;

function TAtlasModuleScope.Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
var
  mFailures: TArray<string>;
begin
  Result := Registry.AddProvision(FModuleId, AIID, AObject, mFailures);
  // Erst übernehmen, dann den Fehler eines Hörers melden: Sonst bliebe die Bereitstellung nach dem Abmelden des
  // Moduls in der Registry, mit einem Objekt aus seinem entladenen Package.
  Own(Result);
  TAtlasModuleRegistry.RaiseFailures(mFailures);
end;

function TAtlasModuleScope.Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
begin
  Result := Registry.AddListener(FModuleId, AListener);
  Own(Result);
end;

function TAtlasModuleScope.Close: TArray<string>;
var
  mOwned: TArray<IAtlasRegistration>;
  mIndex: Integer;
begin
  Result := nil;
  FLock.Acquire;
  try
    FOpen := False;
    mOwned := FOwned.ToArray;
    FOwned.Clear;
  finally
    FLock.Release;
  end;
  for mIndex := High(mOwned) downto 0 do
  begin
    try
      mOwned[mIndex].Revoke;
    except
      on mError: Exception do
        Result := Result + [FailureOf(FModuleId + ' Anmeldung ' + IntToStr(mIndex + 1), mError)];
    end;
  end;
end;

procedure TAtlasModuleScope.Detach;
begin
  FLock.Acquire;
  try
    FOpen := False;
    FOwned.Clear;
    FRegistry := nil;
  finally
    FLock.Release;
  end;
end;

{ TAtlasProvisionRegistration }

constructor TAtlasProvisionRegistration.Create(ARegistry: TAtlasModuleRegistry);
begin
  inherited Create;
  FRegistry := ARegistry;
end;

procedure TAtlasProvisionRegistration.DoRevoke;
begin
  FRegistry.RemoveProvision(Self);
end;

{ TAtlasListenerRegistration }

constructor TAtlasListenerRegistration.Create(ARegistry: TAtlasModuleRegistry);
begin
  inherited Create;
  FRegistry := ARegistry;
end;

procedure TAtlasListenerRegistration.DoRevoke;
begin
  FRegistry.RemoveListener(Self);
end;

{ TAtlasKnownModulesStore }

function TAtlasKnownModulesStore.Assigned: Boolean;
begin
  Result := System.Assigned(ReadText) and System.Assigned(WriteText);
end;

{ TAtlasModuleRegistry }

constructor TAtlasModuleRegistry.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FModules := TList<TModuleEntry>.Create;
  FProvisions := TList<TProvision>.Create;
  FListeners := TAtlasListenerList<IAtlasRegistryListener>.Create;
  FKnown := TList<TAtlasModuleInfo>.Create;
end;

destructor TAtlasModuleRegistry.Destroy;
var
  mModule: TModuleEntry;
  mProvision: TProvision;
begin
  // Was noch angemeldet ist, verweist auf diese Registry: abtrennen, damit ein späteres Revoke ins Leere geht.
  for mModule in FModules do
  begin
    TAtlasModuleScope(mModule.Scope).Detach;
  end;
  for mProvision in FProvisions do
  begin
    mProvision.Item.Detach;
  end;
  // Trennt auch die Anmeldungen der Hörer ab.
  FListeners.Free;
  FKnown.Free;
  FProvisions.Free;
  FModules.Free;
  FLock.Free;
  inherited;
end;

function TAtlasModuleRegistry.IndexOfModule(const AModuleId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to FModules.Count - 1 do
  begin
    if SameText(FModules[mIndex].Info.Id, AModuleId) then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasModuleRegistry.IndexOfKnown(const AModuleId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to FKnown.Count - 1 do
  begin
    if SameText(FKnown[mIndex].Id, AModuleId) then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TAtlasModuleRegistry.RememberModule(const AInfo: TAtlasModuleInfo);
var
  mInfo: TAtlasModuleInfo;
  mIndex: Integer;
begin
  mInfo := AInfo;
  mInfo.Handle := 0;
  mIndex := IndexOfKnown(AInfo.Id);
  if mIndex < 0 then
  begin
    FKnown.Add(mInfo);
  end
  else
  begin
    FKnown[mIndex] := mInfo;
  end;
  SaveKnown;
end;

procedure TAtlasModuleRegistry.SaveKnown;
begin
  if FStore.Assigned then
  begin
    FStore.WriteText(TAtlasKnownModulesText.Encode(FKnown.ToArray));
  end;
end;

function TAtlasModuleRegistry.Notify(AKind: TAtlasRegistryChangeKind; const AModuleId: string;
  const AIID: TGUID): TArray<string>;
var
  mChange: TAtlasRegistryChange;
  mFailures: TArray<string>;
begin
  mChange.Kind := AKind;
  mChange.ModuleId := AModuleId;
  mChange.IID := AIID;
  mFailures := nil;
  FListeners.Visit(
    procedure(AListener: IAtlasRegistryListener; AOwnerId: string)
    begin
      try
        AListener.RegistryChanged(mChange);
      except
        on mError: Exception do
          mFailures := mFailures + [FailureOf(cListenerOf + AOwnerId, mError)];
      end;
    end);
  Result := mFailures;
end;

function TAtlasModuleRegistry.NotifyModule(AKind: TAtlasRegistryChangeKind; const AModuleId: string): TArray<string>;
begin
  Result := Notify(AKind, AModuleId, cNoIID);
end;

function TAtlasModuleRegistry.AddProvision(const AOwnerId: string; const AIID: TGUID;
  const AObject: IInterface; out AFailures: TArray<string>): IAtlasRegistration;
var
  mProvision: TProvision;
  mItem: TAtlasProvisionRegistration;
begin
  if (AObject = nil) or not Supports(AObject, AIID) then
  begin
    raise EAtlasModuleRegistry.CreateFmt(cNotSupported, [GUIDToString(AIID)]);
  end;
  mItem := TAtlasProvisionRegistration.Create(Self);
  mProvision.IID := AIID;
  mProvision.Instance := AObject;
  mProvision.OwnerId := AOwnerId;
  mProvision.Item := mItem;
  mProvision.Ref := mItem;
  FLock.Acquire;
  try
    FProvisions.Add(mProvision);
  finally
    FLock.Release;
  end;
  Result := mProvision.Ref;
  AFailures := Notify(rcProvided, AOwnerId, AIID);
end;

function TAtlasModuleRegistry.AddListener(const AOwnerId: string;
  const AListener: IAtlasRegistryListener): IAtlasRegistration;
begin
  if AListener = nil then
  begin
    raise EAtlasModuleRegistry.Create(cNoListener);
  end;
  Result := FListeners.Add(AListener, AOwnerId, TAtlasListenerRegistration.Create(Self));
end;

procedure TAtlasModuleRegistry.RemoveProvision(AItem: TAtlasRegistration);
var
  mIndex: Integer;
  mProvision: TProvision;
  mFound: Boolean;
begin
  mFound := False;
  FLock.Acquire;
  try
    for mIndex := 0 to FProvisions.Count - 1 do
    begin
      if FProvisions[mIndex].Item = AItem then
      begin
        mProvision := FProvisions[mIndex];
        FProvisions.Delete(mIndex);
        mFound := True;
        Break;
      end;
    end;
  finally
    FLock.Release;
  end;
  if mFound then
  begin
    RaiseFailures(Notify(rcRevoked, mProvision.OwnerId, mProvision.IID));
  end;
end;

procedure TAtlasModuleRegistry.RemoveListener(AItem: TAtlasRegistration);
begin
  FListeners.Remove(AItem);
end;

class procedure TAtlasModuleRegistry.RaiseFailures(const AFailures: TArray<string>);
begin
  if Length(AFailures) > 0 then
  begin
    raise EAtlasModuleRegistry.Create(string.Join(sLineBreak, AFailures));
  end;
end;

function TAtlasModuleRegistry.RegisterModule(const AModule: IAtlasModule): IAtlasModuleScope;
var
  mEntry: TModuleEntry;
  mScope: TAtlasModuleScope;
begin
  if AModule = nil then
  begin
    raise EAtlasModuleRegistry.Create(cNoModule);
  end;
  mEntry.Module := AModule;
  mEntry.Info := AModule.Info;
  mEntry.Info.Id := Trim(mEntry.Info.Id);
  if mEntry.Info.Id = '' then
  begin
    raise EAtlasModuleRegistry.Create(cNoModuleId);
  end;
  FLock.Acquire;
  try
    if FShutDown then
    begin
      raise EAtlasModuleRegistry.CreateFmt(cShutDown, [mEntry.Info.Id]);
    end;
    if IndexOfModule(mEntry.Info.Id) >= 0 then
    begin
      raise EAtlasModuleRegistry.CreateFmt(cAlreadyRegistered, [mEntry.Info.Id]);
    end;
    mScope := TAtlasModuleScope.Create(Self, mEntry.Info.Id);
    mEntry.Scope := mScope;
    mEntry.ScopeRef := mScope;
    FModules.Add(mEntry);
    RememberModule(mEntry.Info);
  finally
    FLock.Release;
  end;
  Result := mEntry.ScopeRef;
  if Assigned(FOnModuleOpened) then
  begin
    FOnModuleOpened(mEntry.Info.Handle);
  end;
  RaiseFailures(NotifyModule(rcModuleAdded, mEntry.Info.Id));
end;

function TAtlasModuleRegistry.UnregisterModule(const AModuleId: string): TArray<string>;
var
  mIndex: Integer;
  mEntry: TModuleEntry;
begin
  Result := nil;
  FLock.Acquire;
  try
    mIndex := IndexOfModule(AModuleId);
    if mIndex < 0 then
    begin
      Exit;
    end;
    mEntry := FModules[mIndex];
    FModules.Delete(mIndex);
  finally
    FLock.Release;
  end;
  // Was jetzt noch für das Modul wartet oder eingereiht wird, liefe nach dem Entladen seines Packages.
  if Assigned(FOnModuleClosing) then
  begin
    FOnModuleClosing(mEntry.Info.Handle);
  end;
  // Erst stoppen, dann die Anmeldungen lösen: Stop darf noch auf eigene Anmeldungen zugreifen.
  try
    if mEntry.Module.IsActive then
    begin
      mEntry.Module.Stop;
    end;
  except
    on mError: Exception do
      Result := Result + [FailureOf(mEntry.Info.Id + ' Stop', mError)];
  end;
  AppendFailures(Result, TAtlasModuleScope(mEntry.Scope).Close);
  AppendFailures(Result, NotifyModule(rcModuleRemoved, mEntry.Info.Id));
end;

function TAtlasModuleRegistry.Modules: TArray<IAtlasModule>;
var
  mEntry: TModuleEntry;
begin
  Result := nil;
  FLock.Acquire;
  try
    for mEntry in FModules do
    begin
      Result := Result + [mEntry.Module];
    end;
  finally
    FLock.Release;
  end;
end;

function TAtlasModuleRegistry.FindModule(const AModuleId: string; out AModule: IAtlasModule): Boolean;
var
  mIndex: Integer;
begin
  AModule := nil;
  FLock.Acquire;
  try
    mIndex := IndexOfModule(AModuleId);
    Result := mIndex >= 0;
    if Result then
    begin
      AModule := FModules[mIndex].Module;
    end;
  finally
    FLock.Release;
  end;
end;

function TAtlasModuleRegistry.Known: TArray<TAtlasKnownModule>;
var
  mIndex: Integer;
  mModule: Integer;
  mKnown: TAtlasKnownModule;
begin
  Result := nil;
  FLock.Acquire;
  try
    SetLength(Result, FKnown.Count);
    for mIndex := 0 to FKnown.Count - 1 do
    begin
      mModule := IndexOfModule(FKnown[mIndex].Id);
      mKnown.Installed := mModule >= 0;
      if mKnown.Installed then
      begin
        mKnown.Info := FModules[mModule].Info;
      end
      else
      begin
        mKnown.Info := FKnown[mIndex];
      end;
      Result[mIndex] := mKnown;
    end;
  finally
    FLock.Release;
  end;
end;

function TAtlasModuleRegistry.ForgetModule(const AModuleId: string): Boolean;
var
  mIndex: Integer;
begin
  FLock.Acquire;
  try
    mIndex := IndexOfKnown(AModuleId);
    Result := (mIndex >= 0) and (IndexOfModule(AModuleId) < 0);
    if Result then
    begin
      FKnown.Delete(mIndex);
      SaveKnown;
    end;
  finally
    FLock.Release;
  end;
  if Result then
  begin
    RaiseFailures(NotifyModule(rcKnownChanged, AModuleId));
  end;
end;

function TAtlasModuleRegistry.IsModuleHandle(AHandle: NativeUInt): Boolean;
var
  mEntry: TModuleEntry;
begin
  Result := False;
  if AHandle = 0 then
  begin
    Exit;
  end;
  FLock.Acquire;
  try
    for mEntry in FModules do
    begin
      if mEntry.Info.Handle = AHandle then
      begin
        Exit(True);
      end;
    end;
  finally
    FLock.Release;
  end;
end;

function TAtlasModuleRegistry.Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
var
  mFailures: TArray<string>;
begin
  Result := AddProvision('', AIID, AObject, mFailures);
  RaiseFailures(mFailures);
end;

function TAtlasModuleRegistry.FindAll(const AIID: TGUID): TArray<IInterface>;
var
  mProvision: TProvision;
begin
  Result := nil;
  FLock.Acquire;
  try
    for mProvision in FProvisions do
    begin
      if IsEqualGUID(mProvision.IID, AIID) then
      begin
        Result := Result + [mProvision.Instance];
      end;
    end;
  finally
    FLock.Release;
  end;
end;

function TAtlasModuleRegistry.Provisions(const AIID: TGUID): TArray<TAtlasProvided>;
var
  mProvision: TProvision;
  mItem: TAtlasProvided;
begin
  Result := nil;
  FLock.Acquire;
  try
    for mProvision in FProvisions do
    begin
      if IsEqualGUID(mProvision.IID, AIID) then
      begin
        mItem.OwnerId := mProvision.OwnerId;
        mItem.Instance := mProvision.Instance;
        Result := Result + [mItem];
      end;
    end;
  finally
    FLock.Release;
  end;
end;

function TAtlasModuleRegistry.ProvidedBy(const AOwnerId: string): TArray<TGUID>;
var
  mProvision: TProvision;
  mCount: Integer;
begin
  Result := nil;
  FLock.Acquire;
  try
    SetLength(Result, FProvisions.Count);
    mCount := 0;
    for mProvision in FProvisions do
    begin
      if mProvision.OwnerId = AOwnerId then
      begin
        Result[mCount] := mProvision.IID;
        Inc(mCount);
      end;
    end;
    SetLength(Result, mCount);
  finally
    FLock.Release;
  end;
end;

function TAtlasModuleRegistry.Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
begin
  Result := AddListener('', AListener);
end;

/// <summary>AInfo in AList ersetzen oder anhängen: Angaben eines in dieser Sitzung angemeldeten Moduls sind neuer
/// als die gespeicherten.</summary>
procedure PutKnown(AList: TList<TAtlasModuleInfo>; const AInfo: TAtlasModuleInfo);
var
  mIndex: Integer;
begin
  for mIndex := 0 to AList.Count - 1 do
  begin
    if SameText(AList[mIndex].Id, AInfo.Id) then
    begin
      AList[mIndex] := AInfo;
      Exit;
    end;
  end;
  AList.Add(AInfo);
end;

procedure TAtlasModuleRegistry.UseStorage(const AStore: TAtlasKnownModulesStore);
var
  mMerged: TList<TAtlasModuleInfo>;
  mInfo: TAtlasModuleInfo;
begin
  FLock.Acquire;
  try
    FStore := AStore;
    if not FStore.Assigned then
    begin
      Exit;
    end;
    mMerged := TList<TAtlasModuleInfo>.Create;
    try
      mMerged.AddRange(TAtlasKnownModulesText.Decode(FStore.ReadText()));
      for mInfo in FKnown do
      begin
        PutKnown(mMerged, mInfo);
      end;
      FKnown.Clear;
      FKnown.AddRange(mMerged);
    finally
      mMerged.Free;
    end;
    SaveKnown;
  finally
    FLock.Release;
  end;
end;

function TAtlasModuleRegistry.ShutDown: TArray<string>;
var
  mIds: TArray<string>;
  mEntry: TModuleEntry;
  mIndex: Integer;
begin
  Result := nil;
  FLock.Acquire;
  try
    FShutDown := True;
    mIds := nil;
    for mEntry in FModules do
    begin
      mIds := mIds + [mEntry.Info.Id];
    end;
  finally
    FLock.Release;
  end;
  for mIndex := High(mIds) downto 0 do
  begin
    AppendFailures(Result, UnregisterModule(mIds[mIndex]));
  end;
end;

initialization
  AtlasModuleRegistry;

finalization
  // Regel 5: zuerst alle Module stoppen und abmelden, dann die Registry abbauen. Base ruft ShutDown mit der
  // Verdrahtung (#1456) schon vorher und protokolliert die Fehler; das hier ist nur das Sicherheitsnetz für den
  // Fall, dass die Finalisierung ohne diesen Schritt erreicht wird.
  if GRegistryInstance <> nil then
  begin
    GRegistryInstance.ShutDown;
  end;
  GTornDown := True;
  GRegistryInstance := nil;
  GRegistry := nil;

end.
