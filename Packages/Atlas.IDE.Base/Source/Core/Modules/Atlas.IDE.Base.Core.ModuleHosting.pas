/// <summary>Base startet die angemeldeten Module über seine Feature-Tabelle, je Modul ein Teil.</summary>
/// <remarks>
/// Base startet die angemeldeten Module über seine Feature-Tabelle (#1455,
/// Modulregeln 1, 2 und 5):
/// - Jedes Modul der Registry wird ein Teil der Tabelle („module:&lt;Id&gt;“) mit
///   seiner Mindeststufe des abgesicherten Starts und, falls angegeben, seinem
///   Modulschalter (#1454). Module stehen hinter den Teilen von Base: Sie
///   bauen auf dessen Diensten auf und gehen beim Abbau zuerst.
/// - Meldet sich ein Modul nach dem Start von Base an, kommt es in die Tabelle,
///   und OnChanged startet, was gewünscht ist (Regel 2). Meldet es sich ab,
///   hat die Registry es schon gestoppt; der Teil verschwindet aus der Tabelle.
/// - Gestartet wird nur über die Tabelle (Regel 1); das Modul selbst startet
///   nichts in seinem Register.
/// - Teile eines Moduls (IAtlasFeaturePart, über seinen Scope bereitgestellt)
///   kommen in Reihenfolge der Bereitstellung hinter das Modul, mit dessen
///   Modulschalter. Zieht die Registry ein Teil zurück (Abmelden des Moduls),
///   stoppt der Wirt es, falls es läuft, und nimmt es aus der Tabelle. Beim
///   Abmelden ruft die Registry erst Stop des Moduls, dann gehen seine Teile.</remarks>
unit Atlas.IDE.Base.Core.ModuleHosting;

interface

uses
  System.SysUtils,
  Atlas.Text.TestSeam,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.FeatureTable,
  Atlas.Plugin.Registration.Contract;

type
  TAtlasModuleHosting = class
  public const
    /// <summary>Vorsilbe der Teile in der Feature-Tabelle.</summary>
    cPartPrefix = 'module:';
  private type
    TPartEntry = record
      Part: IAtlasFeaturePart;
      Name: string;
    end;
  private
    FRegistry: IAtlasModuleRegistry;
    FFeatures: TAtlasFeatureTable;
    /// <summary>Anmeldung an der Registry (TAtlasRegistryWatch); Destroy löst sie, bevor der Wirt abgebaut wird.
    /// </summary>
    FSubscription: IAtlasRegistration;
    FOnChanged: TProc;
    FParts: TArray<TPartEntry>;
    FFailures: TArray<string>;
    /// <summary>Änderung der Registry: trägt ein neues Modul ein, entfernt ein abgemeldetes und gleicht bereitgestellte
    /// Teile ab.</summary>
    procedure RegistryChanged(const AChange: TAtlasRegistryChange);
    /// <summary>Neues Modul AModuleId: trägt es als Teil der Tabelle ein.</summary>
    procedure Added(const AModuleId: string);
    /// <summary>Abgemeldetes Modul AModuleId: entfernt seinen Teil; die Registry hat es schon gestoppt.</summary>
    procedure Removed(const AModuleId: string);
    /// <summary>Trägt das Modul AModule als Teil „module:Id“ in die Tabelle ein, falls noch nicht da.</summary>
    procedure AddPart(const AModule: IAtlasModule);
    /// <summary>Teile der Tabelle mit den bereitgestellten abgleichen; True, wenn eins dazukam.</summary>
    function SyncParts: Boolean;
    /// <summary>True, wenn APart (als Zeiger verglichen) in AParts steht.</summary>
    class function Contains(const AParts: TArray<IAtlasFeaturePart>; const APart: IAtlasFeaturePart): Boolean;
      static;
    /// <summary>Teile, die die Registry gerade bereitstellt, in der Reihenfolge der Bereitstellung.</summary>
    function ProvidedParts: TArray<IAtlasFeaturePart>;
    /// <summary>Trägt das letzte zurückgezogene Teil aus der Tabelle aus und gibt es in AEntry zurück; False ohne.
    /// </summary>
    function TakeWithdrawn(out AEntry: TPartEntry): Boolean;
    /// <summary>Stoppt das ausgetragene Teil AEntry, falls es läuft; ein Fehler steht in TakeFailures und im
    /// Protokoll.</summary>
    procedure StopWithdrawn(const AEntry: TPartEntry);
    /// <summary>Neuen Teil eintragen; wirft, wenn sein Name schon in der Tabelle steht.</summary>
    procedure AppendPart(const AItem: TAtlasProvided; const APart: IAtlasFeaturePart);
    /// <summary>Schalter des Moduls AOwnerId; leer ohne Modul oder Schalter.</summary>
    function SwitchOf(const AOwnerId: string): string;
    /// <summary>Index von APart in den eingetragenen Teilen; -1, wenn nicht da.</summary>
    function IndexOfPart(const APart: IAtlasFeaturePart): Integer;
    /// <summary>Abfrage „läuft“ des Moduls AModule.</summary>
    class function IsActiveOf(const AModule: IAtlasModule): TFunc<Boolean>; static;
    /// <summary>Start des Moduls AModule.</summary>
    class function StartOf(const AModule: IAtlasModule): TProc; static;
    /// <summary>Stop des Moduls AModule.</summary>
    class function StopOf(const AModule: IAtlasModule): TProc; static;
    /// <summary>Bedingung des Teils APart für eine Stufe des abgesicherten Starts.</summary>
    class function PartWanted(const APart: IAtlasFeaturePart): TAtlasFeatureWanted; static;
    /// <summary>Abfrage „läuft“ des Teils APart.</summary>
    class function PartIsActive(const APart: IAtlasFeaturePart): TFunc<Boolean>; static;
    /// <summary>Start des Teils APart.</summary>
    class function PartStart(const APart: IAtlasFeaturePart): TProc; static;
    /// <summary>Stop des Teils APart.</summary>
    class function PartStop(const APart: IAtlasFeaturePart): TProc; static;
  public
    /// <summary>ARegistry und AFeatures gehören dem Aufrufer; AFeatures muss länger leben. Schon angemeldete Module
    /// kommen sofort in die Tabelle (ohne OnChanged).</summary>
    constructor Create(const ARegistry: IAtlasModuleRegistry; AFeatures: TAtlasFeatureTable);
    destructor Destroy; override;
    /// <summary>Name des Teils zu AModuleId.</summary>
    class function PartName(const AModuleId: string): string; static;
    /// <summary>Nach jeder Änderung der Tabelle durch ein spätes An- oder Abmelden: Base startet dann, was gewünscht
    /// ist (StartWanted mit der Stufe der Sitzung).</summary>
    property OnChanged: TProc read FOnChanged write FOnChanged;
    /// <summary>Fehler beim Stoppen zurückgezogener Teile als „Name: Klasse: Meldung“ seit dem letzten Abholen
    /// (für Tests); gemeldet werden sie über TReporting.</summary>
    [TestSeam]
    function TakeFailures: TArray<string>;
  end;

implementation

uses
  Atlas.Text.LogMarks,
  Atlas.Text.Reporting,
  Atlas.IDE.Base.Core.Modules.Watch;

{ TAtlasModuleHosting }

procedure TAtlasModuleHosting.RegistryChanged(const AChange: TAtlasRegistryChange);
begin
  case AChange.Kind of
    rcModuleAdded:
      Added(AChange.ModuleId);
    rcModuleRemoved:
      Removed(AChange.ModuleId);
    rcProvided, rcRevoked:
      if IsEqualGUID(AChange.IID, IAtlasFeaturePart) and SyncParts and Assigned(FOnChanged) then
      begin
        FOnChanged();
      end;
  else
    // Die Liste bekannter Module ändert die Tabelle nicht.
  end;
end;

constructor TAtlasModuleHosting.Create(const ARegistry: IAtlasModuleRegistry; AFeatures: TAtlasFeatureTable);
var
  mModule: IAtlasModule;
begin
  inherited Create;
  FRegistry := ARegistry;
  FFeatures := AFeatures;
  if FRegistry = nil then
  begin
    Exit;
  end;
  for mModule in FRegistry.Modules do
  begin
    AddPart(mModule);
  end;
  SyncParts;
  FSubscription := TAtlasRegistryWatch.Subscribe(FRegistry, RegistryChanged);
end;

destructor TAtlasModuleHosting.Destroy;
begin
  if FSubscription <> nil then
  begin
    FSubscription.Revoke;
  end;
  FSubscription := nil;
  FParts := nil;
  FRegistry := nil;
  inherited;
end;

procedure TAtlasModuleHosting.Added(const AModuleId: string);
var
  mModule: IAtlasModule;
begin
  if not FRegistry.FindModule(AModuleId, mModule) then
  begin
    Exit;
  end;
  AddPart(mModule);
  if Assigned(FOnChanged) then
  begin
    FOnChanged();
  end;
end;

procedure TAtlasModuleHosting.Removed(const AModuleId: string);
begin
  // Die Registry hat das Modul schon gestoppt und seinen Scope gelöst.
  FFeatures.Remove(PartName(AModuleId));
end;

procedure TAtlasModuleHosting.AddPart(const AModule: IAtlasModule);
var
  mInfo: TAtlasModuleInfo;
  mName: string;
begin
  mInfo := AModule.Info;
  mName := PartName(mInfo.Id);
  if FFeatures.Contains(mName) then
  begin
    Exit;
  end;
  FFeatures.Add(mName, mInfo.MinLevel, IsActiveOf(AModule), StartOf(AModule), StopOf(AModule));
  if mInfo.Switch <> '' then
  begin
    FFeatures.Join(mInfo.Switch, [mName]);
  end;
end;

function TAtlasModuleHosting.SyncParts: Boolean;
var
  mWithdrawn: TPartEntry;
  mItem: TAtlasProvided;
  mPart: IAtlasFeaturePart;
begin
  Result := False;
  // Erst austragen, dann stoppen, und jedes Mal neu suchen: Stop darf selbst Teile zurückziehen und bereitstellen
  // (der Selbsttest holt dabei Module zurück).
  while TakeWithdrawn(mWithdrawn) do
  begin
    StopWithdrawn(mWithdrawn);
  end;
  // Neu: in Reihenfolge der Bereitstellung anhängen.
  for mItem in FRegistry.Provisions(IAtlasFeaturePart) do
  begin
    if Supports(mItem.Instance, IAtlasFeaturePart, mPart) and (IndexOfPart(mPart) < 0) then
    begin
      AppendPart(mItem, mPart);
      Result := True;
    end;
  end;
end;

class function TAtlasModuleHosting.Contains(const AParts: TArray<IAtlasFeaturePart>;
  const APart: IAtlasFeaturePart): Boolean;
var
  mPart: IAtlasFeaturePart;
begin
  Result := False;
  for mPart in AParts do
  begin
    if Pointer(mPart) = Pointer(APart) then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasModuleHosting.ProvidedParts: TArray<IAtlasFeaturePart>;
var
  mItem: TAtlasProvided;
  mPart: IAtlasFeaturePart;
begin
  Result := nil;
  for mItem in FRegistry.Provisions(IAtlasFeaturePart) do
  begin
    if Supports(mItem.Instance, IAtlasFeaturePart, mPart) then
    begin
      Result := Result + [mPart];
    end;
  end;
end;

function TAtlasModuleHosting.TakeWithdrawn(out AEntry: TPartEntry): Boolean;
var
  mProvided: TArray<IAtlasFeaturePart>;
  mIndex: Integer;
begin
  Result := False;
  AEntry := Default(TPartEntry);
  mProvided := ProvidedParts;
  for mIndex := High(FParts) downto 0 do
  begin
    if not Contains(mProvided, FParts[mIndex].Part) then
    begin
      AEntry := FParts[mIndex];
      FFeatures.Remove(AEntry.Name);
      Delete(FParts, mIndex, 1);
      Result := True;
      Exit;
    end;
  end;
end;

procedure TAtlasModuleHosting.StopWithdrawn(const AEntry: TPartEntry);
begin
  try
    if AEntry.Part.IsActive then
    begin
      AEntry.Part.Stop;
    end;
  except
    on mError: Exception do
    begin
      FFailures := FFailures + [AEntry.Name + ': ' + mError.ClassName + ': ' + TLogMarks.Text(mError.Message)];
      TReporting.Failed(AEntry.Name, mError);
    end;
  end;
end;

procedure TAtlasModuleHosting.AppendPart(const AItem: TAtlasProvided; const APart: IAtlasFeaturePart);
const
  cDuplicatePart = 'Teil %s gibt es schon (Modul %s)';
var
  mEntry: TPartEntry;
  mSwitch: string;
begin
  mEntry.Part := APart;
  mEntry.Name := APart.Name;
  if FFeatures.Contains(mEntry.Name) then
  begin
    raise EAtlasModuleRegistry.CreateFmt(cDuplicatePart, [mEntry.Name, AItem.OwnerId]);
  end;
  FFeatures.AddWanted(mEntry.Name, PartWanted(APart), PartIsActive(APart), PartStart(APart), PartStop(APart));
  mSwitch := SwitchOf(AItem.OwnerId);
  if mSwitch <> '' then
  begin
    FFeatures.Join(mSwitch, [mEntry.Name]);
  end;
  FParts := FParts + [mEntry];
end;

function TAtlasModuleHosting.SwitchOf(const AOwnerId: string): string;
var
  mModule: IAtlasModule;
begin
  Result := '';
  if (AOwnerId <> '') and FRegistry.FindModule(AOwnerId, mModule) then
  begin
    Result := mModule.Info.Switch;
  end;
end;

function TAtlasModuleHosting.IndexOfPart(const APart: IAtlasFeaturePart): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FParts) do
  begin
    if Pointer(FParts[mIndex].Part) = Pointer(APart) then
    begin
      Exit(mIndex);
    end;
  end;
end;

class function TAtlasModuleHosting.IsActiveOf(const AModule: IAtlasModule): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := AModule.IsActive;
    end;
end;

class function TAtlasModuleHosting.StartOf(const AModule: IAtlasModule): TProc;
begin
  Result :=
    procedure
    begin
      AModule.Start;
    end;
end;

class function TAtlasModuleHosting.StopOf(const AModule: IAtlasModule): TProc;
begin
  Result :=
    procedure
    begin
      AModule.Stop;
    end;
end;

class function TAtlasModuleHosting.PartWanted(const APart: IAtlasFeaturePart): TAtlasFeatureWanted;
begin
  Result :=
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := APart.Wanted(ALevel);
    end;
end;

class function TAtlasModuleHosting.PartIsActive(const APart: IAtlasFeaturePart): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := APart.IsActive;
    end;
end;

class function TAtlasModuleHosting.PartStart(const APart: IAtlasFeaturePart): TProc;
begin
  Result :=
    procedure
    begin
      APart.Start;
    end;
end;

class function TAtlasModuleHosting.PartStop(const APart: IAtlasFeaturePart): TProc;
begin
  Result :=
    procedure
    begin
      APart.Stop;
    end;
end;

class function TAtlasModuleHosting.PartName(const AModuleId: string): string;
begin
  Result := cPartPrefix + AModuleId;
end;

function TAtlasModuleHosting.TakeFailures: TArray<string>;
begin
  Result := FFailures;
  FFailures := nil;
end;

end.
