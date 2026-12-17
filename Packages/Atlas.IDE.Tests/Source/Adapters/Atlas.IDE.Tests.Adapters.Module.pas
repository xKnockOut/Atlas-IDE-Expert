/// <summary>Modulklasse der Tests: erfüllt IAtlasModule und reicht Befehle, Menüeinträge und Tasten der Composition
/// weiter.</summary>
/// <remarks>
/// Modulklasse der Tests (#1455): erfüllt IAtlasModule und die Beiträge, die die Composition
/// (Atlas.IDE.Tests.Shell.Composition) über den Scope des Moduls bereitstellt: Befehle in Palette und Menüs, die
/// Einträge im Atlas-Menü (Untermenü „Tests“), im Kontextmenü des Editors (Testunits, normale Units, Debug-Halt
/// #1873), der Projektverwaltung (#1817, #1880) und in Datei › Neu › Weitere (#1821), die Taste der zuletzt benutzten
/// Testliste (#2167), Einstellungen und Thema. Befehle, Menüs (Atlas.IDE.Tests.Shell.Menus), Tasten, Einstellungen
/// und Thema hängen an den Teilen der Composition (Läufer, Fenster „Atlas-Tests“, Mutationslauf); sie reicht sie als
/// TAtlasTestsModuleHooks herein.
/// Läufe, Build und Speichern stehen in Atlas.IDE.Tests.Adapters.Runs, „Vergleichen“ in
/// Atlas.IDE.Tests.Adapters.Values.</remarks>
unit Atlas.IDE.Tests.Adapters.Module;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Was die Modulklasse aus den Teilen der Composition braucht.</summary>
  TAtlasTestsModuleHooks = record
    Commands: TFunc<TArray<TAtlasModuleCommand>>;
    MenuEntries: TFunc<TArray<TAtlasMenuEntry>>;
    Keys: TFunc<TArray<TAtlasModuleKey>>;
    ApplySettings: TProc;
    ThemeChanged: TProc;
  end;

  TAtlasTestsModule = class(TInterfacedObject, IAtlasModule, IAtlasCommandSource, IAtlasMenuSource,
    IAtlasAppliesSettings, IAtlasFollowsTheme, IAtlasKeySource)
  public const
    cModuleId = 'atlas.tests';
    cSwitch = 'tests';
  private
    FActive: Boolean;
    FHooks: TAtlasTestsModuleHooks;
  public
    /// <summary>Modulklasse mit den Haken AHooks anlegen, über die sie die Composition erreicht.</summary>
    constructor Create(const AHooks: TAtlasTestsModuleHooks);
    /// <inheritdoc/>
    function Info: TAtlasModuleInfo;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function IsActive: Boolean;
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <inheritdoc/>
    function MenuEntries: TArray<TAtlasMenuEntry>;
    /// <inheritdoc/>
    function Keys: TArray<TAtlasModuleKey>;
    /// <inheritdoc/>
    procedure ApplySettings;
    /// <inheritdoc/>
    procedure ThemeChanged;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.ModuleHost;

{ TAtlasTestsModule }

constructor TAtlasTestsModule.Create(const AHooks: TAtlasTestsModuleHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasTestsModule.Info: TAtlasModuleInfo;
begin
  // Der Läufer baut und startet Programme: nur im normalen Start.
  Result := TAtlasModuleHost.Info(cModuleId, 'Tests', TAtlasVersion.cVersion, HInstance,
    TAtlasSafeLevel.Normal, cSwitch);
end;

procedure TAtlasTestsModule.Start;
begin
  FActive := True;
end;

procedure TAtlasTestsModule.Stop;
begin
  FActive := False;
end;

function TAtlasTestsModule.IsActive: Boolean;
begin
  Result := FActive;
end;

function TAtlasTestsModule.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := FHooks.Commands();
end;

function TAtlasTestsModule.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := FHooks.MenuEntries();
end;

function TAtlasTestsModule.Keys: TArray<TAtlasModuleKey>;
begin
  // Zuletzt benutzte Testliste (#2167).
  Result := FHooks.Keys();
end;

procedure TAtlasTestsModule.ApplySettings;
begin
  FHooks.ApplySettings();
end;

procedure TAtlasTestsModule.ThemeChanged;
begin
  FHooks.ThemeChanged();
end;

end.
