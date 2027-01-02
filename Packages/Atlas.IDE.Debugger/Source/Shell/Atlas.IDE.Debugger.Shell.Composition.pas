/// <summary>Modul Debugger: einzige Unit, die die Teile des Debuggers erzeugt und das Modul bei Base anmeldet
/// (#1455).</summary>
/// <remarks>
/// Sie meldet in ihrer Initialisierung das Modul „atlas.debugger“ (Modulschalter debug, #1454) bei der Registry von
/// Base an und stellt über dessen Scope bereit:
/// - die Teile der Feature-Tabelle (Visualisierer, eigene Darstellungen,
///   Exception-Verlauf und -Leiste, nur eigener Code, Werte im Editor,
///   „kein Zugriff“ erklären, Zugriffsverletzung, Vervollständigung in
///   Debugger-Dialogen, Fenster „Auswerten“, Schrittfilter, „Was wartet worauf?“, Speicherverlauf, Profiler;
///   die Teile für Werte und Ausdrücke stehen in Atlas.IDE.Debugger.Shell.Values, die für
///   Exceptions und Threads in Atlas.IDE.Debugger.Shell.Session),
/// - Befehle (Palette), Einträge im Atlas-Menü und im Kontextmenü des Editors,
///   die Taste von „Gezielt hineinspringen“,
/// - Hörer für Einstellungen, Thema und Ansichtswechsel sowie die Werte im
///   Tooltip,
/// - für andere Module den Bericht über die Debug-Sitzung
///   (IAtlasDebugReportSource, Atlas.IDE.Base.Foundation.DebugReport) und den Halt
///   für „Test daraus anlegen …“ (IAtlasDebugStopSource, #1873); beide stellt
///   Atlas.IDE.Debugger.Shell.Contracts bereit.
/// Start und Stop des Moduls selbst tun nichts weiter. Abmelden in der Finalisierung, solange Base
/// läuft (Regel 5); passt die Vertragsversion von Base nicht, meldet sich das
/// Modul nicht an (Regel 7).
/// Modulklasse in Atlas.IDE.Debugger.Adapters.Module, ihre eigenen Befehle, Menü und Tasten in
/// Atlas.IDE.Debugger.Shell.Commands.</remarks>
unit Atlas.IDE.Debugger.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Debugger.Debug.Composition,
  Atlas.IDE.Debugger.Debug.Composition.Objects,
  Atlas.IDE.Debugger.Adapters.Module,
  Atlas.IDE.Debugger.Shell.Activity,
  Atlas.IDE.Debugger.Shell.Commands,
  Atlas.IDE.Debugger.Shell.Contracts,
  Atlas.IDE.Debugger.Shell.Host,
  Atlas.IDE.Debugger.Shell.Parts,
  Atlas.IDE.Debugger.Shell.SettingsParts;

type
  /// <summary>Was zwischen Anmelden und Abmelden des Moduls lebt.</summary>
  TAtlasDebugShell = class
  private
    FObjects: TAtlasDebugObjects;
    FParts: TAtlasDebugPartsShell;
    FCommands: TAtlasDebugCommandsShell;
    FActivity: TAtlasDebugActivityShell;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Beiträge der Modulklasse: eigene vor denen der Teile.</summary>
    function ModuleHooks: TAtlasDebugModuleHooks;
    /// <summary>Teile, Verträge, Fenster, Schichten der Rinne und Einstellungen über AScope; AModule ist die
    /// Modulklasse.</summary>
    procedure Provide(const AScope: IAtlasModuleScope; const AModule: IInterface);
  end;

var
  GScope: IAtlasModuleScope;
  GShell: TAtlasDebugShell;

/// <summary>Scope des Moduls; nil vor dem Anmelden und danach.</summary>
function ModuleScope: IAtlasModuleScope;
begin
  Result := GScope;
end;

{ TAtlasDebugShell }

constructor TAtlasDebugShell.Create;
begin
  inherited Create;
  // Dienste von Base und Logik, die das Hosting nicht direkt nimmt (#3093).
  FObjects := TAtlasDebugObjects.Create(NewDebugHost(ModuleScope), NewDebugLogic);
  FParts := TAtlasDebugPartsShell.Create(FObjects);
  FCommands := TAtlasDebugCommandsShell.Create(FObjects);
  FActivity := TAtlasDebugActivityShell.Create(FObjects);
end;

destructor TAtlasDebugShell.Destroy;
begin
  FActivity.Free;
  FCommands.Free;
  FParts.Free;
  FObjects.Free;
  inherited Destroy;
end;

function TAtlasDebugShell.ModuleHooks: TAtlasDebugModuleHooks;
begin
  Result := FCommands.DebugModuleHooks(FParts.ModuleHooks);
end;

procedure TAtlasDebugShell.Provide(const AScope: IAtlasModuleScope; const AModule: IInterface);
begin
  FParts.Provide(AScope);
  AScope.Provide(IAtlasCommandSource, AModule);
  AScope.Provide(IAtlasMenuSource, AModule);
  AScope.Provide(IAtlasKeySource, AModule);
  AScope.Provide(IAtlasAppliesSettings, AModule);
  AScope.Provide(IAtlasFollowsTheme, AModule);
  AScope.Provide(IAtlasFollowsEditorView, AModule);
  AScope.Provide(IAtlasHoverValueSource, AModule);
  FActivity.ProvideDebugActivities(AScope);
  // Verträge zwischen Modulen: Debug-Notiz und Exception-Verlauf für „An Issue anhängen …“ (#1276), Halt für
  // „Test daraus anlegen …“ (#1873).
  ProvideDebugContracts(AScope, FObjects);
  FParts.ProvideLayers;
  ProvideSettings(AScope);
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasDebugModule;
  mRef: IInterface;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasDebugModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  GShell := TAtlasDebugShell.Create;
  mModule := TAtlasDebugModule.Create(GShell.ModuleHooks);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  GShell.Provide(GScope, mRef);
  Result := True;
end;

procedure UnregisterModule;
begin
  // Erst stoppt Base alle Teile und löst die Beiträge, dann gehen die Objekte dahinter.
  TAtlasModuleHost.Unregister(GScope, TAtlasDebugModule.cModuleId, HInstance, nil);
  FreeAndNil(GShell);
end;

initialization
  TAtlasModuleHost.Load(TAtlasDebugModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasDebugModule.cModuleId, HInstance, UnregisterModule);

end.
