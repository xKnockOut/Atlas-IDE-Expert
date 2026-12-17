/// <summary>Modulklasse der Build-Werkzeuge: reicht Befehle, Menüeinträge, Einstellungen, Startprofile und
/// Projektaufgaben an die Hooks der Shell weiter.</summary>
/// <remarks>
/// Modulklasse der Build-Werkzeuge (#1455): erfüllt IAtlasModule und die Beiträge, die die Composition
/// (Atlas.IDE.Build.Shell.Composition) über den Scope des Moduls bereitstellt: Befehle (Palette), Einträge im
/// Atlas-Menü, Einstellungen und Thema und für andere Module Startprofile und Projektaufgaben
/// (IAtlasBuildToolsSource) und die Zusatzquelle „option:“ der Befehlspalette (#792). Was dahinter steht, reicht die
/// Shell als TAtlasBuildModuleHooks herein
/// (Atlas.IDE.Build.Shell.Commands); die Modulklasse kennt nur die Verträge von Base.</remarks>
unit Atlas.IDE.Build.Adapters.Module;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.BuildTools;

type
  /// <summary>Namen der Startprofile von AProject und das aktive.</summary>
  TAtlasBuildProfilesFunc = reference to function(const AProject: string; out AActive: string): TArray<string>;
  /// <summary>AName in AProject starten; False mit Grund.</summary>
  TAtlasBuildRunFunc = reference to function(const AProject, AName: string; out AReason: string): Boolean;
  /// <summary>Den Dialog „Projektaufgaben einrichten“ für AProject zeigen; False mit Grund (#2298).</summary>
  TAtlasBuildSetupFunc = reference to function(const AProject: string; out AReason: string): Boolean;

  /// <summary>Was die Modulklasse von der Shell braucht.</summary>
  TAtlasBuildModuleHooks = record
    Info: TFunc<TAtlasModuleInfo>;
    Commands: TFunc<TArray<TAtlasModuleCommand>>;
    MenuEntries: TFunc<TArray<TAtlasMenuEntry>>;
    ApplySettings: TProc;
    ThemeChanged: TProc;
    StartProfiles: TAtlasBuildProfilesFunc;
    RunStartProfile: TAtlasBuildRunFunc;
    TaskNames: TFunc<string, TArray<string>>;
    RunTask: TAtlasBuildRunFunc;
    TaskSetupOffered: TFunc<string, Boolean>;
    SetupTasks: TAtlasBuildSetupFunc;
    /// <summary>Datei gespeichert (#2299): Aufgaben mit runOn "save" vormerken.</summary>
    FileSaved: TProc<string>;
    /// <summary>Zusatzquelle der Befehlspalette (Optionssuche, #792); nil, solange sie nicht läuft.</summary>
    PaletteSource: TFunc<IAtlasPaletteSource>;
  end;

  TAtlasBuildModule = class(TInterfacedObject, IAtlasModule, IAtlasCommandSource, IAtlasMenuSource,
    IAtlasAppliesSettings, IAtlasFollowsTheme, IAtlasFollowsSaves, IAtlasBuildToolsSource,
    IAtlasPaletteSourceProvider)
  public const
    cModuleId = 'atlas.build';
    cSwitch = 'buildTools';
  private
    FActive: Boolean;
    FHooks: TAtlasBuildModuleHooks;
  public
    /// <summary>Merkt die Hooks, hinter denen die Shell die Build-Werkzeuge bereitstellt.</summary>
    constructor Create(const AHooks: TAtlasBuildModuleHooks);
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
    procedure ApplySettings;
    /// <inheritdoc/>
    procedure ThemeChanged;
    /// <inheritdoc/>
    procedure FileSaved(const AFileName: string);
    /// <inheritdoc/>
    function StartProfiles(const AProject: string; out AActive: string): TArray<string>;
    /// <inheritdoc/>
    function RunStartProfile(const AProject, AProfile: string; out AReason: string): Boolean;
    /// <inheritdoc/>
    function TaskNames(const AProject: string): TArray<string>;
    /// <inheritdoc/>
    function RunTask(const AProject, AName: string; out AReason: string): Boolean;
    /// <inheritdoc/>
    function TaskSetupOffered(const AProject: string): Boolean;
    /// <inheritdoc/>
    function SetupTasks(const AProject: string; out AReason: string): Boolean;
    /// <inheritdoc/>
    function PaletteSource: IAtlasPaletteSource;
  end;

implementation

{ TAtlasBuildModule }

constructor TAtlasBuildModule.Create(const AHooks: TAtlasBuildModuleHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasBuildModule.Info: TAtlasModuleInfo;
begin
  Result := FHooks.Info();
end;

procedure TAtlasBuildModule.Start;
begin
  FActive := True;
end;

procedure TAtlasBuildModule.Stop;
begin
  FActive := False;
end;

function TAtlasBuildModule.IsActive: Boolean;
begin
  Result := FActive;
end;

function TAtlasBuildModule.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := FHooks.Commands();
end;

function TAtlasBuildModule.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := FHooks.MenuEntries();
end;

procedure TAtlasBuildModule.ApplySettings;
begin
  FHooks.ApplySettings();
end;

procedure TAtlasBuildModule.ThemeChanged;
begin
  FHooks.ThemeChanged();
end;

procedure TAtlasBuildModule.FileSaved(const AFileName: string);
begin
  if Assigned(FHooks.FileSaved) then
  begin
    FHooks.FileSaved(AFileName);
  end;
end;

function TAtlasBuildModule.StartProfiles(const AProject: string; out AActive: string): TArray<string>;
begin
  Result := FHooks.StartProfiles(AProject, AActive);
end;

function TAtlasBuildModule.RunStartProfile(const AProject, AProfile: string; out AReason: string): Boolean;
begin
  Result := FHooks.RunStartProfile(AProject, AProfile, AReason);
end;

function TAtlasBuildModule.TaskNames(const AProject: string): TArray<string>;
begin
  Result := FHooks.TaskNames(AProject);
end;

function TAtlasBuildModule.RunTask(const AProject, AName: string; out AReason: string): Boolean;
begin
  Result := FHooks.RunTask(AProject, AName, AReason);
end;

function TAtlasBuildModule.TaskSetupOffered(const AProject: string): Boolean;
begin
  Result := FHooks.TaskSetupOffered(AProject);
end;

function TAtlasBuildModule.SetupTasks(const AProject: string; out AReason: string): Boolean;
begin
  Result := FHooks.SetupTasks(AProject, AReason);
end;

function TAtlasBuildModule.PaletteSource: IAtlasPaletteSource;
begin
  Result := nil;
  if FActive and Assigned(FHooks.PaletteSource) then
  begin
    Result := FHooks.PaletteSource();
  end;
end;

end.
