/// <summary>Teil „EditorTools“ der Feature-Tabelle: Editorbefehle, Gliederungsfenster, Editorleiste und mehr.</summary>
/// <remarks>
/// In Start- und Abbaureihenfolge (#2935): Editorbefehle und Sprünge (Composition.Navigation), Gliederungsfenster
/// (#537), Atlas-Editorleiste (#1101), mitlaufender Kopf (#506), Bearbeitungshilfen (Composition.Editing),
/// Code-Vorlagen (Composition.Templates), Übersichtsleiste (#519) und Minimap (#873). Base trägt den Teil hinter seinen
/// eigenen ein, also nach Verlauf, Einblenden, Gliederungsstand, Brotkrumen und Statusleiste (Composition.EditorBars),
/// und baut ihn vor ihnen ab. Composition.Start meldet ihn über den Scope des Moduls an.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.EditorTools;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Teil „EditorTools“ über AScope anmelden; seine Beiträge meldet es beim Start ebenfalls dort an.
/// </summary>
procedure ProvideEditorTools(const AScope: IAtlasModuleScope);
/// <summary>Anmeldung zurücknehmen.</summary>
procedure RevokeEditorTools;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Editor.Shell.Composition.Templates,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Editor.Outline.Contract,
  Atlas.IDE.Editor.Outline.Composition,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.IDE.Editor.Structure.Composition,
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Composition,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Editor.Overview.Contract,
  Atlas.IDE.Editor.Overview.Composition,
  Atlas.IDE.Base.Core.Modules.BaseServices,
  Atlas.IDE.Editor.Shell.Workbench,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Editor.Shell.Composition.Navigation,
  Atlas.IDE.Editor.Shell.Composition.Editing,
  Atlas.IDE.Editor.Shell.Composition.Sources,
  Atlas.ToolsApi.Windows.Messages,
  Atlas.IDE.Editor.Shell.Composition.OutlineRefactoring;

var
  GPart: IAtlasRegistration;
  ToolsInstalled: Boolean;

/// <summary>Eigene Lesezeichen des ersten laufenden Moduls, das welche für AFileName hat (#1455); False ohne.</summary>
function ModuleBookmarks(const AFileName: string; out AMarks: TAtlasOverviewMarks): Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mItem: IInterface;
begin
  Result := False;
  AMarks := nil;
  mRegistry := AtlasModuleRegistry;
  if mRegistry = nil then
  begin
    Exit;
  end;
  for mItem in TAtlasModuleContributions.Active(mRegistry, IAtlasOverviewBookmarks) do
  begin
    if (mItem as IAtlasOverviewBookmarks).Marks(AFileName, AMarks) then
    begin
      Exit(True);
    end;
  end;
  AMarks := nil;
end;

/// <summary>Lesezeichen der Module für die Übersichtsleiste (#1455).</summary>
function NewModuleBookmarks: TAtlasOverviewModuleBookmarks;
begin
  Result :=
    function(const AFileName: string; out AMarks: TAtlasOverviewMarks): Boolean
    begin
      Result := ModuleBookmarks(AFileName, AMarks);
    end;
end;

function FindingsOf(AFileName: string): Integer;
begin
  Result := Length(TAtlasEditorWorkbench.Problems.ForFile(AFileName));
end;

function CanGoBack: Boolean;
begin
  Result := TAtlasEditorWorkbench.Navigation.CanGoBack;
end;

function CanGoForward: Boolean;
begin
  Result := TAtlasEditorWorkbench.Navigation.CanGoForward;
end;

/// <summary>Atlas-Editorleiste (#1101): Palette, Befunde, Verlauf und Meldungen über Hooks (kein Feature-Zyklus).
/// Die Palette von Base entsteht später; die Hooks fragen sie erst beim Aufruf über TAtlasIdeHost.</summary>
procedure StartEditorToolbar;
var
  mHooks: TAtlasToolbarHooks;
begin
  mHooks := Default(TAtlasToolbarHooks);
  mHooks.Commands := TAtlasIdeHost.PaletteCommands;
  mHooks.Execute :=
    procedure(AId: string)
    begin
      TAtlasIdeHost.ExecuteCommand(AId);
    end;
  mHooks.ShowPalette := TAtlasIdeHost.ShowPalette;
  mHooks.ShortCuts :=
    function: TFunc<string, string>
    begin
      Result := TAtlasBaseServices.KeyBindings.CommandShortCuts();
    end;
  mHooks.FindingsOf := FindingsOf;
  mHooks.CanGoBack := CanGoBack;
  mHooks.CanGoForward := CanGoForward;
  mHooks.Message := TAtlasIdeMessages.Sink();
  TAtlasToolbarComposition.Install(mHooks);
  TAtlasEditorFeatureActions.Toolbar := TAtlasToolbarComposition.Actions;
end;

/// <summary>Serverbefehle der Gliederung im Hintergrund, gebunden an AScope (#2580).</summary>
function OutlineCommands(const AScope: IAtlasModuleScope): TAtlasOutlineRunCommand;
begin
  Result :=
    procedure(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>)
    begin
      if not TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Outline, ACommand, AArgumentsJson,
        ATimeoutMs, ADone) then
      begin
        ADone('');
      end;
    end;
end;

/// <summary>Dienste des Gliederungsfensters: Code-Änderungen, Meldungszeilen, Serverbefehle und
/// Änderungsmarken.</summary>
function OutlineServices(const AScope: IAtlasModuleScope): TAtlasOutlineServices;
begin
  Result := Default(TAtlasOutlineServices);
  Result.CodeEdits := TAtlasEditorWorkbench.CodeEdits;
  Result.Message := TAtlasIdeMessages.Sink();
  Result.RunCommand := OutlineCommands(AScope);
  Result.RunRefactoring := RunOutlineRefactoring;
  Result.LineChanges := TAtlasEditorWorkbench.LineChanges;
end;

/// <summary>Laufende Sitzung von Base für das Gliederungsfenster.</summary>
function OutlineSession: TFunc<TLspSession>;
begin
  Result :=
    function: TLspSession
    begin
      Result := TAtlasIdeHost.ActiveSession;
    end;
end;

procedure StartEditorTools(const AScope: IAtlasModuleScope);
begin
  ToolsInstalled := True;
  InstallNavigation;
  // Gliederungsfenster (#537) aus dem gemeinsamen Stand der Gliederung; Rümpfe anlegen (#2577) über die
  // Code-Änderungen des Moduls und die Sitzung von Base.
  TAtlasOutlineComposition.Install(OutlineServices(AScope), OutlineSession());
  TAtlasEditorFeatureActions.Outline := TAtlasOutlineComposition.Actions;
  // Dieselbe Gliederung in der Strukturansicht der IDE (#2655), Zahlen aus den Befunden.
  TAtlasOutlineComposition.StartStructureView(TAtlasEditorWorkbench.Problems);
  // Atlas-Editorleiste (#1101) nach den Brotkrumen (Position „in der Brotkrumenzeile“).
  StartEditorToolbar;
  // Mitlaufender Kopf (#506) aus demselben Gliederungsstand.
  InstallStickyScroll;
  ConnectEditorBars(AScope);
  InstallEditing(AScope);
  // Code-Vorlagen mit Atlas-Platzhaltern (#2656): Anbieter für die Skript-Engine „atlas“ von Base.
  InstallTemplates(AScope);
  // Übersichtsleiste (#519) und Minimap (#873, fragt die Gliederung über TAtlasIdeOutlineCache).
  TAtlasOverviewComposition.Install(NewModuleBookmarks(), TAtlasEditorWorkbench.Problems,
    TAtlasEditorWorkbench.LineChanges);
end;

procedure StopEditorTools;
begin
  DisconnectEditorBars;
  TAtlasStructureComposition.Uninstall;
  TAtlasEditorFeatureActions.Toolbar := Default(TAtlasToolbarActions);
  TAtlasToolbarComposition.Uninstall;
  TAtlasOverviewComposition.Uninstall;
  UninstallTemplates;
  UninstallEditing;
  TAtlasEditorFeatureActions.Outline := Default(TAtlasOutlineActions);
  TAtlasOutlineComposition.StopStructureView;
  TAtlasOutlineComposition.Uninstall;
  UninstallNavigation;
  ToolsInstalled := False;
end;

/// <summary>Start des Teils mit AScope für seine Anmeldungen.</summary>
function EditorToolsStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      StartEditorTools(AScope);
    end;
end;

function EditorToolsStarted: Boolean;
begin
  Result := ToolsInstalled;
end;

procedure ProvideEditorTools(const AScope: IAtlasModuleScope);
begin
  if GPart = nil then
  begin
    GPart := AScope.Provide(IAtlasFeaturePart, TAtlasFeaturePart.AtLevel('EditorTools',
      TAtlasSafeLevel.Safe, EditorToolsStarted, EditorToolsStarter(AScope), StopEditorTools));
  end;
end;

procedure RevokeEditorTools;
begin
  if GPart <> nil then
  begin
    GPart.Revoke;
    GPart := nil;
  end;
  // Im abgesicherten Start läuft dieser Teil nicht, eine Einstellungsänderung legt Übersichtsleiste und Minimap aber
  // trotzdem an; ihre Zeitgeber dürfen das Modul nicht überleben.
  TAtlasOverviewComposition.Uninstall;
end;

end.
