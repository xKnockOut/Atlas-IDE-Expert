/// <summary>Modulklasse des Designers: Befehle, Menüeinträge, Taste, Einstellungen und Thema des Moduls.</summary>
/// <remarks>
/// Modulklasse des Designers (#1455): erfüllt IAtlasModule und die Beiträge, die die Composition
/// (Atlas.IDE.Designer.Shell.Composition) über den Scope des Moduls bereitstellt: die Befehle „Im Designer zeigen“
/// (#511), „Eigenschaften suchen“ (#524), „Verwendungen im Code“ (#750), „Designer-Layout speichern“ (#2079) und
/// die Fenster Struktur (#609) und Ereignis-Karte (#612), ihre Menüeinträge, die Taste, übernommene Einstellungen
/// und das Thema an die Designer-Leiste (#1442). Was die Befehle tun, wann sie sichtbar sind, ihre Namen sowie
/// Start, Stopp, Einstellungen und Thema reicht die Shell als Methodenreferenzen im Konstruktor (#3093); die
/// Modulklasse kennt keine Unit des Features.</remarks>
unit Atlas.IDE.Designer.Adapters.Module;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Ein Befehl des Moduls: Name, Ausführen (abgesichert) und Sichtbarkeit.</summary>
  TAtlasDesignerCommandHooks = record
    Caption: TFunc<string>;
    Run: TProc;
    Visible: TFunc<Boolean>;
  end;

  /// <summary>Was die Shell der Modulklasse reicht.</summary>
  TAtlasDesignerModuleHooks = record
    Start: TProc;
    Stop: TProc;
    ApplySettings: TProc;
    ThemeChanged: TProc;
    /// <summary>Name des Untermenüs Designer im Atlas-Menü und unter Ansicht › Atlas.</summary>
    MenuGroup: TFunc<string>;
    ShowInDesigner: TAtlasDesignerCommandHooks;
    /// <summary>Taste für „Im Designer zeigen“ (designer.showInDesigner.key).</summary>
    ShowInDesignerKey: TFunc<Integer>;
    PropertySearch: TAtlasDesignerCommandHooks;
    Usages: TAtlasDesignerCommandHooks;
    SaveLayout: TAtlasDesignerCommandHooks;
    Structure: TAtlasDesignerCommandHooks;
    EventMap: TAtlasDesignerCommandHooks;
  end;

  TAtlasDesignerModule = class(TInterfacedObject, IAtlasModule, IAtlasCommandSource, IAtlasMenuSource,
    IAtlasKeySource, IAtlasAppliesSettings, IAtlasFollowsTheme)
  public const
    cModuleId = 'atlas.designer';
    cSwitch = 'designer';
    cShowCommandId = 'Atlas.ShowInDesigner';
    cPropertySearchCommandId = 'Atlas.PropertySearch';
    cUsagesCommandId = 'Atlas.DesignerUsages';
    cSaveLayoutCommandId = 'Atlas.SaveDesignerLayout';
    cStructureCommandId = 'Atlas.DesignerStructure';
    cEventMapCommandId = 'Atlas.DesignerEventMap';
  private
    FActive: Boolean;
    FHooks: TAtlasDesignerModuleHooks;
    function AtlasEntry(const ACommandId: string): TAtlasMenuEntry;
    function ViewEntry(const ACommandId: string): TAtlasMenuEntry;
  public
    /// <summary>Modul mit den Methodenreferenzen AHooks der Shell.</summary>
    constructor Create(const AHooks: TAtlasDesignerModuleHooks);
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

{ TAtlasDesignerModule }

constructor TAtlasDesignerModule.Create(const AHooks: TAtlasDesignerModuleHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasDesignerModule.Info: TAtlasModuleInfo;
begin
  // Die Leiste lief mit den Editorbefehlen schon im abgesicherten Start.
  Result := TAtlasModuleHost.Info(cModuleId, 'Designer', TAtlasVersion.cVersion, HInstance,
    TAtlasSafeLevel.Safe, cSwitch);
end;

procedure TAtlasDesignerModule.Start;
begin
  FActive := True;
  FHooks.Start();
end;

procedure TAtlasDesignerModule.Stop;
begin
  FActive := False;
  FHooks.Stop();
end;

function TAtlasDesignerModule.IsActive: Boolean;
begin
  Result := FActive;
end;

function Command(const AId: string; const AHooks: TAtlasDesignerCommandHooks;
  const AKey: TFunc<Integer>): TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := AHooks.Caption();
  Result.Run := AHooks.Run;
  Result.Visible := AHooks.Visible;
  Result.Key := AKey;
end;

function MenuEntry(const ACommandId: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := APlace;
end;

/// <summary>Eintrag im eigenen Untermenü des Atlas-Menüs („-“ = Trennlinie).</summary>
function TAtlasDesignerModule.AtlasEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.AtlasMenu);
  Result.Section := FHooks.MenuGroup();
end;

/// <summary>Eintrag im Untermenü Designer unter Ansicht › Atlas.</summary>
function TAtlasDesignerModule.ViewEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.ViewMenu);
  Result.Section := FHooks.MenuGroup();
end;

/// <summary>Hat die Unit ein Formular?</summary>
function WithForm(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := AContext.HasForm;
end;

/// <summary>„Im Designer zeigen“ im Kontextmenü des Editors; nur in Units mit Formular.</summary>
function ShowInDesignerContextEntry: TAtlasMenuEntry;
begin
  Result := MenuEntry(TAtlasDesignerModule.cShowCommandId, TAtlasMenuPlace.EditorContext);
  Result.When := WithForm;
end;

function TAtlasDesignerModule.Commands: TArray<TAtlasModuleCommand>;
begin
  // Im Designer zeigen (#511): nur sichtbar mit designer.showInDesigner.
  Result := [Command(cShowCommandId, FHooks.ShowInDesigner, FHooks.ShowInDesignerKey),
    // Eigenschaften suchen (#524): ohne eigene Taste.
    Command(cPropertySearchCommandId, FHooks.PropertySearch, nil),
    // Verwendungen im Code (#750): die Taste gilt nur im Designer (designer.usages.key), nicht im Code-Editor.
    Command(cUsagesCommandId, FHooks.Usages, nil),
    // Eigenes Desktop-Layout (#2079): öffnet den Dialog „Desktop speichern“ der IDE.
    Command(cSaveLayoutCommandId, FHooks.SaveLayout, nil),
    // Andockbare Fenster der Leiste (#609, #612) auch aus dem Hauptmenü.
    Command(cStructureCommandId, FHooks.Structure, nil),
    Command(cEventMapCommandId, FHooks.EventMap, nil)];
end;

function TAtlasDesignerModule.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := [ShowInDesignerContextEntry,
    AtlasEntry(cShowCommandId),
    AtlasEntry(cPropertySearchCommandId),
    AtlasEntry(cUsagesCommandId),
    AtlasEntry('-'),
    AtlasEntry(cStructureCommandId),
    AtlasEntry(cEventMapCommandId),
    AtlasEntry('-'),
    AtlasEntry(cSaveLayoutCommandId),
    ViewEntry(cStructureCommandId),
    ViewEntry(cEventMapCommandId)];
end;

function TAtlasDesignerModule.Keys: TArray<TAtlasModuleKey>;
var
  mKey: TAtlasModuleKey;
begin
  Result := nil;
  // Gewöhnlicher Editorbefehl: Umschalt+F12 ist in der IDE „Formulare anzeigen“; ohne keys.editorPriority behält
  // die IDE die Taste.
  if not FHooks.ShowInDesigner.Visible() then
  begin
    Exit;
  end;
  mKey := Default(TAtlasModuleKey);
  mKey.Id := cShowCommandId;
  mKey.Caption := FHooks.ShowInDesigner.Caption();
  mKey.Key := FHooks.ShowInDesignerKey();
  mKey.Priority := TAtlasKeyPriority.Shared;
  mKey.Run := FHooks.ShowInDesigner.Run;
  SetLength(Result, 1);
  Result[0] := mKey;
end;

procedure TAtlasDesignerModule.ApplySettings;
begin
  // editor.designerBar.* (#1442).
  FHooks.ApplySettings();
end;

procedure TAtlasDesignerModule.ThemeChanged;
begin
  FHooks.ThemeChanged();
end;

end.
