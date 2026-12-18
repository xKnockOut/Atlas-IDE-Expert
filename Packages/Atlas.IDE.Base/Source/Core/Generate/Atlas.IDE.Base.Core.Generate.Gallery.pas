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
/// Kategorie „Atlas“) übernimmt der Adapter Atlas.IDE.Base.Adapters.Gallery, den die Shell über
/// TAtlasGalleryIde hereinreicht. Ein Assistent sucht beim
/// Ausführen seinen Befehl über die Id neu: Ein abgemeldetes Modul erreicht er
/// nicht mehr (Regel 3). Uninstall meldet alle Assistenten ab und löscht die
/// Kategorie, damit die Galerie nach dem Entladen keine toten Einträge behält.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Core.Generate.Gallery;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Generate.GalleryItems;

type
  /// <summary>Assistenten AItems in der Kategorie „Atlas“ anmelden (Kategorie bei Bedarf anlegen); ARun führt den
  /// Befehl eines Assistenten über seine Id aus. Liefert die Zahl der angemeldeten Assistenten.</summary>
  TAtlasGalleryAdd = reference to function(const AItems: TArray<TAtlasGalleryItem>;
    const ARun: TProc<string>): Integer;

  /// <summary>Zugang zur Galerie der IDE; ohne Einträge (Tests, ohne IDE) meldet der Ablauf nichts an.</summary>
  TAtlasGalleryIde = record
    Add: TAtlasGalleryAdd;
    /// <summary>Alle angemeldeten Assistenten abmelden.</summary>
    RemoveWizards: TProc;
    /// <summary>Kategorie „Atlas“ löschen.</summary>
    DeleteCategory: TProc;
  end;

  TAtlasIdeGallery = class
  public
    /// <summary>Auf die Registry hören und angleichen (Refresh); AIde meldet in der IDE an.</summary>
    class procedure Install(const AIde: TAtlasGalleryIde); static;
    /// <summary>Assistenten an die laufenden Module und die Einstellung angleichen (nur bei geänderter Liste neu
    /// anmelden); ohne Assistenten auch ohne Kategorie.</summary>
    class procedure Refresh; static;
    /// <summary>Assistenten abmelden, Kategorie löschen, nicht mehr hören.</summary>
    class procedure Uninstall; static;
    /// <summary>True, solange die Assistenten in der Galerie angemeldet sind.</summary>
    class function Installed: Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Watch,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Registration.Contract;

var
  GInstalled: Boolean;
  GIde: TAtlasGalleryIde;
  GItems: TArray<TAtlasGalleryItem>;
  /// <summary>Zahl der in der IDE angemeldeten Assistenten (Reihenfolge von GItems).</summary>
  GWizardCount: Integer;
  GSubscription: IAtlasRegistration;

/// <summary>Assistenten der laufenden Module; leer, wenn die Einstellung aus ist.</summary>
function CurrentItems: TArray<TAtlasGalleryItem>;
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

procedure RemoveWizards;
begin
  if Assigned(GIde.RemoveWizards) then
  begin
    GIde.RemoveWizards();
  end;
  GWizardCount := 0;
  GItems := nil;
end;

procedure DeleteCategory;
begin
  if Assigned(GIde.DeleteCategory) then
  begin
    GIde.DeleteCategory();
  end;
end;

/// <summary>Befehl des Assistenten ausführen; der Befehl wird neu gesucht.</summary>
procedure RunCommand(const ACommandId: string);
var
  mCommand: TAtlasModuleCommand;
begin
  if not GInstalled or not TAtlasModuleContributions.FindCommand(AtlasModuleRegistry, ACommandId, mCommand) or
    not Assigned(mCommand.Run) then
  begin
    TAtlasGuard.Log('Gallery: command ' + ACommandId + ' is gone');
    Exit;
  end;
  TAtlasCommandScope.Run(TAtlasFeature.Generate, mCommand.Caption, mCommand.Run);
end;

procedure AddWizards(const AItems: TArray<TAtlasGalleryItem>);
begin
  GItems := AItems;
  if Assigned(GIde.Add) then
  begin
    GWizardCount := GIde.Add(AItems,
      procedure(ACommandId: string)
      begin
        TAtlasGuard.Run(TAtlasFeature.Generate,
          procedure
          begin
            RunCommand(ACommandId);
          end);
      end);
  end;
end;

procedure RefreshGallery;
begin
  TAtlasIdeGallery.Refresh;
end;

/// <summary>Hört auf die Registry und gleicht die Assistenten an.</summary>
procedure GalleryRegistryChanged(const AChange: TAtlasRegistryChange);
begin
  if AChange.Kind in [rcModuleAdded, rcModuleRemoved, rcProvided, rcRevoked] then
  begin
    TAtlasGuard.Run(TAtlasFeature.Generate, RefreshGallery);
  end;
end;

{ TAtlasIdeGallery }

class procedure TAtlasIdeGallery.Install(const AIde: TAtlasGalleryIde);
begin
  if GInstalled then
  begin
    Exit;
  end;
  GInstalled := True;
  GIde := AIde;
  GSubscription := TAtlasRegistryWatch.Subscribe(AtlasModuleRegistry, GalleryRegistryChanged);
  Refresh;
end;

class procedure TAtlasIdeGallery.Refresh;
var
  mItems: TArray<TAtlasGalleryItem>;
begin
  if not GInstalled then
  begin
    Exit;
  end;
  mItems := CurrentItems;
  if TAtlasGallery.Same(mItems, GItems) and (GWizardCount = Length(GItems)) then
  begin
    Exit;
  end;
  RemoveWizards;
  if mItems = nil then
  begin
    DeleteCategory;
    Exit;
  end;
  AddWizards(mItems);
end;

class procedure TAtlasIdeGallery.Uninstall;
begin
  if not GInstalled then
  begin
    Exit;
  end;
  GInstalled := False;
  if GSubscription <> nil then
  begin
    GSubscription.Revoke;
    GSubscription := nil;
  end;
  RemoveWizards;
  DeleteCategory;
  GIde := Default(TAtlasGalleryIde);
end;

class function TAtlasIdeGallery.Installed: Boolean;
begin
  Result := GInstalled;
end;

end.
