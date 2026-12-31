/// <summary>Beiträge der Aktivitätsleisten für Base: Befehl zum Umschalten, Eintrag unter Ansicht › Atlas,
/// Einstellungen und Thema.</summary>
/// <remarks>
/// IAtlasCommandSource, IAtlasMenuSource, IAtlasAppliesSettings und IAtlasFollowsTheme für die Leisten (#3055). Die
/// Leisten gehören dem Hosting; die Shell reicht Befehl, Beschriftung und Aufrufe als TAtlasActivityBarSourcesHooks
/// herein und meldet die Beiträge in der Registry an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Adapters.ActivityBarSources;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Befehle, Einträge und Aufrufe der Leisten; alle Felder sind gesetzt.</summary>
  TAtlasActivityBarSourcesHooks = record
    /// <summary>Befehle für Palette und Menü; bei jedem Abruf neu gelesen (Sprache).</summary>
    Commands: TFunc<TArray<TAtlasModuleCommand>>;
    /// <summary>Einträge der Menüs; bei jedem Abruf neu gelesen (Sprache).</summary>
    MenuEntries: TFunc<TArray<TAtlasMenuEntry>>;
    ApplySettings: TProc;
    ThemeChanged: TProc;
  end;

  TAtlasActivityBarSources = class(TInterfacedObject, IAtlasCommandSource, IAtlasMenuSource, IAtlasAppliesSettings,
    IAtlasFollowsTheme)
  private
    FHooks: TAtlasActivityBarSourcesHooks;
  public
    /// <summary>Beiträge über die Aufrufe AHooks.</summary>
    constructor Create(const AHooks: TAtlasActivityBarSourcesHooks);
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <inheritdoc/>
    function MenuEntries: TArray<TAtlasMenuEntry>;
    /// <inheritdoc/>
    procedure ApplySettings;
    /// <inheritdoc/>
    procedure ThemeChanged;
  end;

implementation

{ TAtlasActivityBarSources }

constructor TAtlasActivityBarSources.Create(const AHooks: TAtlasActivityBarSourcesHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasActivityBarSources.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := FHooks.Commands();
end;

function TAtlasActivityBarSources.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := FHooks.MenuEntries();
end;

procedure TAtlasActivityBarSources.ApplySettings;
begin
  FHooks.ApplySettings();
end;

procedure TAtlasActivityBarSources.ThemeChanged;
begin
  FHooks.ThemeChanged();
end;

end.
