/// <summary>Kategorie „Atlas“ in Datei › Neu › Weitere: entscheidet, welche Assistenten der Module angemeldet
/// werden.</summary>
/// <remarks>
/// Kategorie „Atlas“ in Datei › Neu › Weitere (#1821, generate.galleryWizards).
/// Die Assistenten bieten die Module als Menüeinträge mit
/// TAtlasMenuPlace.Gallery an (Atlas.IDE.Base.Core.Generate.GalleryItems). Dieser Ablauf
/// entscheidet, welche Assistenten gelten, und baut die Liste neu, wenn sich die Registry ändert
/// (Modul an- oder abgemeldet, Beitrag bereitgestellt oder zurückgezogen) und
/// nach geänderten Einstellungen (Modulschalter, generate.galleryWizards; aus
/// = keine Assistenten und keine Kategorie). Das Anmelden in der IDE (IOTARepositoryWizard80 unter der
/// Kategorie „Atlas“) übernimmt Atlas.IDE.Base.Adapters.GalleryWizards, das die Shell als
/// IAtlasGalleryIde hereinreicht. Ein Assistent sucht beim
/// Ausführen seinen Befehl über die Id neu: Ein abgemeldetes Modul erreicht er
/// nicht mehr (Regel 3). Die Freigabe des Objekts meldet alle Assistenten ab und löscht die
/// Kategorie, damit die Galerie nach dem Entladen keine toten Einträge behält.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Core.Generate.Gallery;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Gallery,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Angemeldete Assistenten der laufenden Module; die Freigabe meldet sie ab.</summary>
  TAtlasIdeGallery = class
  private
    FIde: IAtlasGalleryIde;
    FItems: TArray<TAtlasGalleryItem>;
    /// <summary>Zahl der in der IDE angemeldeten Assistenten (Reihenfolge von FItems).</summary>
    FWizardCount: Integer;
    FSubscription: IAtlasRegistration;
    /// <summary>Gilt bis zur Freigabe; die Assistenten der IDE halten nur diese Marke.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Assistenten der laufenden Module; leer, wenn die Einstellung aus ist.</summary>
    class function CurrentItems: TArray<TAtlasGalleryItem>; static;
    /// <summary>Befehl des Assistenten ausführen, solange AAlive gilt; der Befehl wird neu gesucht.</summary>
    class procedure RunCommand(const AAlive: IAtlasRequestAlive; const ACommandId: string); static;
    /// <summary>Ausführung der Assistenten; eigene Routine, damit sie nur AAlive einfängt.</summary>
    class function RunnerFor(const AAlive: IAtlasRequestAlive): TProc<string>; static;
    /// <summary>Alle Assistenten in der IDE abmelden und die Liste leeren.</summary>
    procedure RemoveWizards;
    /// <summary>Gleicht die Assistenten nach einer Änderung der Registry an.</summary>
    procedure RegistryChanged(const AChange: TAtlasRegistryChange);
  public
    /// <summary>Auf die Registry hören und angleichen (Refresh); AIde meldet in der IDE an.</summary>
    constructor Create(const AIde: IAtlasGalleryIde);
    /// <summary>Assistenten abmelden, Kategorie löschen, nicht mehr hören.</summary>
    destructor Destroy; override;
    /// <summary>Assistenten an die laufenden Module und die Einstellung angleichen (nur bei geänderter Liste neu
    /// anmelden); ohne Assistenten auch ohne Kategorie.</summary>
    procedure Refresh;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Generate.GalleryItems,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Watch,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.Plugin.Settings.Access;

{ TAtlasIdeGallery }

constructor TAtlasIdeGallery.Create(const AIde: IAtlasGalleryIde);
begin
  inherited Create;
  FIde := AIde;
  FAlive := TAtlasRequestAlive.Create;
  FSubscription := TAtlasRegistryWatch.Subscribe(AtlasModuleRegistry, RegistryChanged);
  Refresh;
end;

destructor TAtlasIdeGallery.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  if FSubscription <> nil then
  begin
    FSubscription.Revoke;
    FSubscription := nil;
  end;
  if FIde <> nil then
  begin
    RemoveWizards;
    FIde.DeleteCategory;
  end;
  inherited Destroy;
end;

class function TAtlasIdeGallery.CurrentItems: TArray<TAtlasGalleryItem>;
begin
  Result := nil;
  if not TAtlasSettings.Current.Enabled or not TAtlasSettings.Current.GalleryWizards or
    TAtlasGuard.Disabled(TAtlasFeature.Generate) then
  begin
    Exit;
  end;
  Result := TAtlasGallery.Items(TAtlasModuleContributions.MenuEntries(AtlasModuleRegistry, TAtlasMenuPlace.Gallery),
    TAtlasModuleContributions.Commands(AtlasModuleRegistry));
end;

procedure TAtlasIdeGallery.RemoveWizards;
begin
  FIde.RemoveWizards;
  FWizardCount := 0;
  FItems := nil;
end;

class procedure TAtlasIdeGallery.RunCommand(const AAlive: IAtlasRequestAlive; const ACommandId: string);
var
  mCommand: TAtlasModuleCommand;
begin
  if not AAlive.Alive or not TAtlasModuleContributions.FindCommand(AtlasModuleRegistry, ACommandId, mCommand) or
    not Assigned(mCommand.Run) then
  begin
    TAtlasGuard.Log('Gallery: command ' + ACommandId + ' is gone');
    Exit;
  end;
  TAtlasCommandScope.Run(TAtlasFeature.Generate, mCommand.Caption, mCommand.Run);
end;

class function TAtlasIdeGallery.RunnerFor(const AAlive: IAtlasRequestAlive): TProc<string>;
var
  mAlive: IAtlasRequestAlive;
begin
  mAlive := AAlive;
  Result :=
    procedure(ACommandId: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.Generate,
        procedure
        begin
          RunCommand(mAlive, ACommandId);
        end);
    end;
end;

procedure TAtlasIdeGallery.RegistryChanged(const AChange: TAtlasRegistryChange);
begin
  if AChange.Kind in [rcModuleAdded, rcModuleRemoved, rcProvided, rcRevoked] then
  begin
    TAtlasGuard.Run(TAtlasFeature.Generate, Refresh);
  end;
end;

procedure TAtlasIdeGallery.Refresh;
var
  mItems: TArray<TAtlasGalleryItem>;
begin
  mItems := CurrentItems;
  if TAtlasGallery.Same(mItems, FItems) and (FWizardCount = Length(FItems)) then
  begin
    Exit;
  end;
  RemoveWizards;
  if mItems = nil then
  begin
    FIde.DeleteCategory;
    Exit;
  end;
  FItems := mItems;
  FWizardCount := FIde.Add(mItems, RunnerFor(FAlive));
end;

end.
