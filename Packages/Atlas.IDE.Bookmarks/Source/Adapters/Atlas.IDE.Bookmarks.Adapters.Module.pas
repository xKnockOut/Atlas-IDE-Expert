/// <summary>Modulklasse der Lesezeichen: erfüllt IAtlasModule und reicht die Beiträge der Shell an die Composition
/// weiter.</summary>
/// <remarks>
/// Modulklasse der Lesezeichen (#1455): erfüllt IAtlasModule und die Beiträge, die die Composition
/// (Atlas.IDE.Bookmarks.Shell.Composition) über den Scope des Moduls bereitstellt: Befehle (Palette), Einträge im
/// Atlas-Menü und im Kontextmenü des Editors, Tasten, Einstellungen, Thema und die eigenen Lesezeichen der
/// Übersichtsleiste (IAtlasOverviewBookmarks). Die Tabellen und Abläufe dahinter reicht die Shell als
/// TAtlasBookmarksModuleHooks herein; die Modulklasse kennt keine Unit der Features.</remarks>
unit Atlas.IDE.Bookmarks.Adapters.Module;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Editor.Contract;

type
  /// <summary>Eigene Lesezeichen einer Datei für die Übersichtsleiste; False = keine (Art der IDE).</summary>
  TAtlasBookmarksOverviewFunc = reference to function(const AFileName: string;
    out AMarks: TAtlasOverviewMarks): Boolean;

  /// <summary>Was die Modulklasse von der Composition braucht.</summary>
  TAtlasBookmarksModuleHooks = record
    Commands: TFunc<TArray<TAtlasModuleCommand>>;
    MenuEntries: TFunc<TArray<TAtlasMenuEntry>>;
    Keys: TFunc<TArray<TAtlasModuleKey>>;
    ApplySettings: TProc;
    ThemeChanged: TProc;
    OverviewMarks: TAtlasBookmarksOverviewFunc;
  end;

  TAtlasBookmarksModule = class(TInterfacedObject, IAtlasModule, IAtlasCommandSource, IAtlasMenuSource,
    IAtlasKeySource, IAtlasAppliesSettings, IAtlasFollowsTheme, IAtlasOverviewBookmarks)
  public const
    cModuleId = 'atlas.bookmarks';
    cSwitch = 'bookmarks';
  private
    FName: string;
    FActive: Boolean;
    FHooks: TAtlasBookmarksModuleHooks;
  public
    /// <summary>AName: Name des Moduls in der Sprache der Oberfläche (Seite unter Optionen › Atlas › Module).
    /// </summary>
    constructor Create(const AName: string; const AHooks: TAtlasBookmarksModuleHooks);
    /// <summary>Kenndaten des Moduls (Kennung, Name, Version, Stufe im abgesicherten Start, Schalter).</summary>
    function Info: TAtlasModuleInfo;
    /// <summary>Startet das Modul: ab jetzt meldet IsActive True.</summary>
    procedure Start;
    /// <summary>Hält das Modul an: ab jetzt meldet IsActive False.</summary>
    procedure Stop;
    /// <summary>True zwischen Start und Stop.</summary>
    function IsActive: Boolean;
    /// <summary>Befehle der Befehlspalette aus den Hooks der Shell.</summary>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <summary>Menüeinträge aus den Hooks der Shell.</summary>
    function MenuEntries: TArray<TAtlasMenuEntry>;
    /// <summary>Tasten des Moduls aus den Hooks der Shell.</summary>
    function Keys: TArray<TAtlasModuleKey>;
    /// <summary>Reicht geänderte Einstellungen an die Shell weiter.</summary>
    procedure ApplySettings;
    /// <summary>Reicht einen Themenwechsel an die Shell weiter.</summary>
    procedure ThemeChanged;
    /// <summary>Lesezeichen von AFileName für die Übersichtsleiste; False, wenn das Modul keine eigenen
    /// liefert.</summary>
    function Marks(const AFileName: string; out AMarks: TAtlasOverviewMarks): Boolean;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.ModuleHost;

{ TAtlasBookmarksModule }

constructor TAtlasBookmarksModule.Create(const AName: string; const AHooks: TAtlasBookmarksModuleHooks);
begin
  inherited Create;
  FName := AName;
  FHooks := AHooks;
end;

function TAtlasBookmarksModule.Info: TAtlasModuleInfo;
begin
  // Notizen und benannte Lesezeichen gab es schon im abgesicherten Start (nur lokale Dateien).
  Result := TAtlasModuleHost.Info(cModuleId, FName, TAtlasVersion.cVersion, HInstance,
    TAtlasSafeLevel.Safe, cSwitch);
end;

procedure TAtlasBookmarksModule.Start;
begin
  FActive := True;
end;

procedure TAtlasBookmarksModule.Stop;
begin
  FActive := False;
end;

function TAtlasBookmarksModule.IsActive: Boolean;
begin
  Result := FActive;
end;

function TAtlasBookmarksModule.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := FHooks.Commands();
end;

function TAtlasBookmarksModule.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := FHooks.MenuEntries();
end;

function TAtlasBookmarksModule.Keys: TArray<TAtlasModuleKey>;
begin
  Result := FHooks.Keys();
end;

procedure TAtlasBookmarksModule.ApplySettings;
begin
  FHooks.ApplySettings();
end;

procedure TAtlasBookmarksModule.ThemeChanged;
begin
  FHooks.ThemeChanged();
end;

function TAtlasBookmarksModule.Marks(const AFileName: string; out AMarks: TAtlasOverviewMarks): Boolean;
begin
  Result := FHooks.OverviewMarks(AFileName, AMarks);
end;

end.
