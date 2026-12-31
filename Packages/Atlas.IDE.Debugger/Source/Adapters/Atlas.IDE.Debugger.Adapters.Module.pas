/// <summary>Modulklasse des Debuggers: IAtlasModule und die Beiträge, die die Composition als Hooks
/// hereinreicht.</summary>
/// <remarks>
/// Modulklasse des Debuggers (#1455): erfüllt IAtlasModule und die Beiträge, die die Composition
/// (Atlas.IDE.Debugger.Shell.Composition) über den Scope des Moduls bereitstellt: Befehle, Menüeinträge, Tasten,
/// Einstellungen und Thema, die Ansicht des Editors und Werte im Tooltip. Was sie beitragen, reicht die Composition als
/// TAtlasDebugModuleHooks herein (eigene Befehle der Modulklasse in Atlas.IDE.Debugger.Shell.Commands, die übrigen aus
/// den Teilen); die Modulklasse kennt kein Hosting (#3093).</remarks>
unit Atlas.IDE.Debugger.Adapters.Module;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Text eines Werts im Tooltip (eigene Regel, Visualisierer); '' ohne.</summary>
  TAtlasDebugHoverValue = reference to function(const AExpression: string; const ATypeChain: TArray<string>;
    const AText: string): string;

  /// <summary>Beiträge der Teile der Composition, die die Modulklasse anhängt.</summary>
  TAtlasDebugModuleHooks = record
    Commands: TFunc<TArray<TAtlasModuleCommand>>;
    MenuEntries: TFunc<TArray<TAtlasMenuEntry>>;
    Keys: TFunc<TArray<TAtlasModuleKey>>;
    ApplySettings: TProc;
    ThemeChanged: TProc;
    EditorViewActivated: TProc;
    HoverValue: TAtlasDebugHoverValue;
  end;

  TAtlasDebugModule = class(TInterfacedObject, IAtlasModule, IAtlasCommandSource, IAtlasMenuSource, IAtlasKeySource,
    IAtlasAppliesSettings, IAtlasFollowsTheme, IAtlasFollowsEditorView, IAtlasHoverValueSource)
  public const
    cModuleId = 'atlas.debugger';
    cSwitch = 'debug';
  private
    FActive: Boolean;
    FHooks: TAtlasDebugModuleHooks;
  public
    /// <summary>Modul mit den Beiträgen AHooks der Composition; alle Hooks müssen gesetzt sein.</summary>
    constructor Create(const AHooks: TAtlasDebugModuleHooks);
    /// <summary>Befehl unter der Sicherung des Debuggers (#493): eine Ausnahme schaltet nur die
    /// Debugger-Funktionen ab.</summary>
    class function Command(const AId: string; const ACaption: string; const ARun: TProc;
      const AVisible: TFunc<Boolean>): TAtlasModuleCommand; static;
    /// <summary>Wie Command, mit Tastenkürzel zur Anzeige. Eigener Name statt Überladung: anonyme Methoden als
    /// Argument vertragen keine Überladungen.</summary>
    class function CommandWithKey(const AId: string; const ACaption: string; const ARun: TProc;
      const AVisible: TFunc<Boolean>; const AKey: TFunc<Integer>): TAtlasModuleCommand; static;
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
    /// <inheritdoc/>
    procedure EditorViewActivated;
    /// <inheritdoc/>
    function HoverValue(const AExpression: string; const ATypeChain: TArray<string>; const AText: string): string;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.ModuleHost;

/// <summary>Befehl abgesichert ausführen (#493): eine Ausnahme schaltet nur die Debugger-Funktionen ab.</summary>
function Guarded(const AProc: TProc): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger, AProc);
    end;
end;

class function TAtlasDebugModule.Command(const AId: string; const ACaption: string; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.Run := Guarded(ARun);
  Result.Visible := AVisible;
end;

class function TAtlasDebugModule.CommandWithKey(const AId: string; const ACaption: string; const ARun: TProc;
  const AVisible: TFunc<Boolean>; const AKey: TFunc<Integer>): TAtlasModuleCommand;
begin
  Result := Command(AId, ACaption, ARun, AVisible);
  Result.Key := AKey;
end;

{ TAtlasDebugModule }

constructor TAtlasDebugModule.Create(const AHooks: TAtlasDebugModuleHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasDebugModule.Info: TAtlasModuleInfo;
begin
  // „Gezielt hineinspringen“ und die Befehle des Schrittfilters gab es schon im abgesicherten Start.
  Result := TAtlasModuleHost.Info(cModuleId, 'Debugger', TAtlasVersion.cVersion, HInstance,
    TAtlasSafeLevel.Safe, cSwitch);
end;

procedure TAtlasDebugModule.Start;
begin
  FActive := True;
end;

procedure TAtlasDebugModule.Stop;
begin
  FActive := False;
end;

function TAtlasDebugModule.IsActive: Boolean;
begin
  Result := FActive;
end;

function TAtlasDebugModule.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := FHooks.Commands();
end;

function TAtlasDebugModule.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := FHooks.MenuEntries();
end;

function TAtlasDebugModule.Keys: TArray<TAtlasModuleKey>;
begin
  Result := FHooks.Keys();
end;

procedure TAtlasDebugModule.ApplySettings;
begin
  FHooks.ApplySettings();
end;

procedure TAtlasDebugModule.ThemeChanged;
begin
  FHooks.ThemeChanged();
end;

procedure TAtlasDebugModule.EditorViewActivated;
begin
  FHooks.EditorViewActivated();
end;

function TAtlasDebugModule.HoverValue(const AExpression: string; const ATypeChain: TArray<string>;
  const AText: string): string;
begin
  Result := FHooks.HoverValue(AExpression, ATypeChain, AText);
end;

end.
