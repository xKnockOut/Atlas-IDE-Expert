/// <summary>Teil der Feature-Tabelle mit einem eigenen Scope: Mit dem Stoppen des Teils enden seine Serverantworten und
/// Anmeldungen.</summary>
/// <remarks>
/// Beim Ausschalten des Moduls hält die Feature-Tabelle nur die Teile an; der Scope des Moduls bleibt offen und stellte
/// Antworten weiter an Objekte zu, die der Teil schon freigegeben hat (#4556). Jeder Start bekommt deshalb einen
/// eigenen Scope unter dem des Moduls. Er schließt, wenn der Teil stoppt oder das Modul geht, und löst dabei
/// rückwärts, was der Teil darüber angemeldet hat. Verzögerte Arbeit reiht der Teil mit Deferral ein: Ist er bis dahin
/// gestoppt, läuft sie nicht mehr. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.ScopedPart;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Start einer Shell-Unit, der einen Scope braucht.</summary>
  TAtlasScopeStart = reference to procedure(const AScope: IAtlasModuleScope);

  /// <summary>Baut Teile mit eigenem Scope.</summary>
  TAtlasScopedPart = class
  public
    /// <summary>Teil AName wie TAtlasFeaturePart.When; AStart bekommt je Start einen neuen Scope unter AScope, der nach
    /// AStop schließt.</summary>
    class function When(const AName: string; const AWanted: TAtlasFeatureWanted; const AIsActive: TFunc<Boolean>;
      const AStart: TAtlasScopeStart; const AStop: TProc; const AScope: IAtlasModuleScope): IAtlasFeaturePart; static;
    /// <summary>AAction, die nur läuft, solange AScope offen ist.</summary>
    class function Guarded(const AScope: IAtlasModuleScope; const AAction: TProc): TProc; static;
    /// <summary>Dienst „später im Hauptthread“: reiht eine Aktion ein, die nur läuft, solange AScope offen
    /// ist.</summary>
    class function Deferral(const AScope: IAtlasModuleScope): TProc<TProc>; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Teardown,
  Atlas.Plugin.Registration,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Core.Modules.FeatureParts;

type
  /// <summary>Scope eines Teils unter dem des Moduls. Für das Modul ist er eine einzige Anmeldung: Löst das Modul sie,
  /// schließt er wie beim Stoppen des Teils.</summary>
  TAtlasPartScope = class(TAtlasRegistration, IAtlasModuleScope)
  private
    FParent: IAtlasModuleScope;
    FOwned: TList<IAtlasRegistration>;
  protected
    /// <summary>Schließen: löst jede Anmeldung rückwärts; ein Fehler hält die übrigen nicht auf.</summary>
    procedure DoRevoke; override;
  public
    /// <summary>Offener Scope unter AParent.</summary>
    constructor Create(const AParent: IAtlasModuleScope);
    destructor Destroy; override;
    /// <inheritdoc/>
    function ModuleId: string;
    /// <inheritdoc/>
    function IsOpen: Boolean;
    /// <inheritdoc/>
    procedure Own(const ARegistration: IAtlasRegistration);
    /// <inheritdoc/>
    function Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
    /// <inheritdoc/>
    function Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
  end;

{ TAtlasPartScope }

constructor TAtlasPartScope.Create(const AParent: IAtlasModuleScope);
begin
  inherited Create;
  FParent := AParent;
  FOwned := TList<IAtlasRegistration>.Create;
end;

destructor TAtlasPartScope.Destroy;
begin
  FOwned.Free;
  inherited Destroy;
end;

procedure TAtlasPartScope.DoRevoke;
var
  mTeardown: TAtlasTeardown;
  mOwned: TArray<IAtlasRegistration>;
  mItem: IAtlasRegistration;
  mIndex: Integer;
begin
  mOwned := FOwned.ToArray;
  FOwned.Clear;
  mTeardown := TAtlasTeardown.Create;
  for mIndex := High(mOwned) downto 0 do
  begin
    mItem := mOwned[mIndex];
    mTeardown.Step(ModuleId,
      procedure
      begin
        mItem.Revoke;
      end);
  end;
end;

function TAtlasPartScope.ModuleId: string;
begin
  Result := FParent.ModuleId;
end;

function TAtlasPartScope.IsOpen: Boolean;
begin
  Result := not IsRevoked and FParent.IsOpen;
end;

procedure TAtlasPartScope.Own(const ARegistration: IAtlasRegistration);
var
  mIndex: Integer;
begin
  if ARegistration = nil then
  begin
    Exit;
  end;
  if not IsOpen then
  begin
    ARegistration.Revoke;
    Exit;
  end;
  // Schon gelöste Anmeldungen (gelieferte Antworten) fallen weg, damit die Liste nicht wächst.
  for mIndex := FOwned.Count - 1 downto 0 do
  begin
    if FOwned[mIndex].IsRevoked then
    begin
      FOwned.Delete(mIndex);
    end;
  end;
  FOwned.Add(ARegistration);
end;

function TAtlasPartScope.Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
begin
  Result := FParent.Provide(AIID, AObject);
  Own(Result);
end;

function TAtlasPartScope.Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
begin
  Result := FParent.Subscribe(AListener);
  Own(Result);
end;

/// <summary>Öffnet einen Scope unter AParent; mit dem Modul schließt auch er.</summary>
function OpenPartScope(const AParent: IAtlasModuleScope; out AClosing: IAtlasRegistration): IAtlasModuleScope;
var
  mScope: TAtlasPartScope;
begin
  mScope := TAtlasPartScope.Create(AParent);
  Result := mScope;
  AClosing := mScope;
  AParent.Own(AClosing);
end;

/// <summary>Schließt den Scope des laufenden Teils, wenn es einen gibt.</summary>
procedure ClosePartScope(var AClosing: IAtlasRegistration);
var
  mClosing: IAtlasRegistration;
begin
  mClosing := AClosing;
  AClosing := nil;
  if mClosing <> nil then
  begin
    mClosing.Revoke;
  end;
end;

{ TAtlasScopedPart }

class function TAtlasScopedPart.When(const AName: string; const AWanted: TAtlasFeatureWanted;
  const AIsActive: TFunc<Boolean>; const AStart: TAtlasScopeStart; const AStop: TProc;
  const AScope: IAtlasModuleScope): IAtlasFeaturePart;
var
  mClosing: IAtlasRegistration;
begin
  mClosing := nil;
  Result := TAtlasFeaturePart.When(AName, AWanted, AIsActive,
    procedure
    begin
      // Ein Start, der ohne laufenden Teil endete, ließ seinen Scope offen.
      ClosePartScope(mClosing);
      AStart(OpenPartScope(AScope, mClosing));
    end,
    procedure
    begin
      try
        AStop();
      finally
        ClosePartScope(mClosing);
      end;
    end);
end;

class function TAtlasScopedPart.Guarded(const AScope: IAtlasModuleScope; const AAction: TProc): TProc;
begin
  Result :=
    procedure
    begin
      if (AScope <> nil) and AScope.IsOpen then
      begin
        AAction();
      end;
    end;
end;

class function TAtlasScopedPart.Deferral(const AScope: IAtlasModuleScope): TProc<TProc>;
begin
  Result :=
    procedure(AAction: TProc)
    var
      mGuarded: TProc;
    begin
      mGuarded := Guarded(AScope, AAction);
      TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
        procedure
        begin
          mGuarded();
        end);
    end;
end;

end.
