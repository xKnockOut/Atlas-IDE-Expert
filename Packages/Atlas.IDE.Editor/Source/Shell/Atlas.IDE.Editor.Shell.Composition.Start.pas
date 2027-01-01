/// <summary>Startpunkt der Editor-Funktionen im Modul Atlas.IDE.Editor: meldet seine Teile bei Base an.</summary>
/// <remarks>
/// Startpunkt der Editor-Funktionen im Modul Atlas.IDE.Editor (#2935, #2929): Hier melden sich seine Teile über den
/// Scope des Moduls bei Base an; die Editor-Features des CodeInsight-Managers über IAtlasEditorFeatureSource. Die
/// Anmeldung des Moduls (Atlas.IDE.Editor.Shell.Composition) ruft StartEditorComposition, sein Abmelden
/// StopEditorComposition; Base kennt keine Editor-Unit. Das Fenster „Gliederung“ ist ein Eintrag der
/// Aktivitätsleisten (#3055).</remarks>
unit Atlas.IDE.Editor.Shell.Composition.Start;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Editor-Teile über AScope anmelden: Fabriken der Fenster-Adapter, die Quelle der Editor-Features,
/// Werkzeuge und Zeichnungen als Teile der Feature-Tabelle und die Beiträge zu den Abläufen von Base samt
/// Palettenbefehlen. Beim Anmelden des Moduls; zuerst Elemente und Code-Änderungen von Base.</summary>
procedure StartEditorComposition(const AScope: IAtlasModuleScope);

/// <summary>Editor-Teile abbauen: Anmeldungen rückwärts zurücknehmen (der Scope hat sie meist schon gelöst),
/// gemerkte Favoriten der Vervollständigung und die Dienste von Base freigeben. Nach dem Abmelden des Moduls.
/// </summary>
procedure StopEditorComposition;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.EditorCommands,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Editor.Shell.Activity,
  Atlas.IDE.Base.Shell.Session.Editors,
  Atlas.IDE.Editor.Adapters.EditorContributions,
  Atlas.IDE.Editor.Adapters.EditorCommands,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.IDE.Editor.Shell.Composition.EditorAppearance,
  Atlas.IDE.Editor.Shell.Composition.EditorDrawing,
  Atlas.IDE.Editor.Shell.Composition.CompletionStores,
  Atlas.IDE.Editor.Shell.Composition.EditorPalette,
  Atlas.IDE.Editor.Shell.Composition.EditorTools,
  Atlas.IDE.Editor.Shell.Composition.Sources,
  Atlas.IDE.Editor.Shell.Workbench;

var
  GFeatureSource: IAtlasRegistration;
  /// <summary>Beiträge zu den Abläufen von Base in Anmeldereihenfolge.</summary>
  GContributions: TArray<IAtlasRegistration>;

/// <summary>Dienst von Base zu AIID; bei mehreren der zuletzt angemeldete, sonst nil.</summary>
function BaseService(const AIID: TGUID): IInterface;
var
  mFound: TArray<IInterface>;
begin
  Result := nil;
  mFound := AtlasModuleRegistry.FindAll(AIID);
  if Length(mFound) > 0 then
  begin
    Result := mFound[High(mFound)];
  end;
end;

function EditorCommandsActions: TAtlasEditorCommandsActions;
begin
  Result := Default(TAtlasEditorCommandsActions);
  Result.QualifiedNameHere :=
    function(out AName: string): Boolean
    begin
      Result := TAtlasEditorFeatureActions.Navigation.RunQualifiedNameHere(AName);
    end;
  Result.TryFindSelection :=
    function(ABackward: Boolean): Boolean
    begin
      Result := TAtlasEditorFeatureActions.Selection.RunTryFind(ABackward);
    end;
  Result.OpenTestUnitFor :=
    procedure(const AFileName: string)
    begin
      TAtlasEditorFeatureActions.TestUnits.RunOpenFor(AFileName);
    end;
end;

function ContributionHooks: TAtlasEditorContributionHooks;
begin
  Result := Default(TAtlasEditorContributionHooks);
  Result.ApplySettings := ApplyEditorSettings;
  Result.ThemeChanged := EditorThemeChanged;
  Result.Commands := EditorPaletteCommands;
end;

/// <summary>Fabrik der Editor-Features: meldet sie über AScope an.</summary>
function FeaturesFactory(const AScope: IAtlasModuleScope): TAtlasEditorFeaturesFactory;
begin
  Result :=
    function(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureParts
    begin
      Result := ProvideEditorSources(AScope, AHooks);
    end;
end;

procedure StartEditorComposition(const AScope: IAtlasModuleScope);
var
  mContributions: TAtlasEditorContributionsAdapter;
begin
  // Dienste von Base zuerst: Adapter und Teile nutzen sie schon beim Anmelden.
  TAtlasEditorWorkbench.Connect(BaseService);
  if GFeatureSource = nil then
  begin
    GFeatureSource := AScope.Provide(IAtlasEditorFeatureSource,
      TAtlasEditorFeatureSource.Create(FeaturesFactory(AScope)) as IAtlasEditorFeatureSource);
  end;
  // Teile der Feature-Tabelle in Startreihenfolge: Editorwerkzeuge, dann Zeichnungen.
  ProvideEditorTools(AScope);
  ProvideEditorDrawing(AScope);
  // Ein Adapter für alle Beiträge: Einstellungen, Thema und Befehle für Palette und Tasten.
  if GContributions = nil then
  begin
    mContributions := TAtlasEditorContributionsAdapter.Create(ContributionHooks);
    GContributions := [
      AScope.Provide(IAtlasAppliesSettings, mContributions as IAtlasAppliesSettings),
      AScope.Provide(IAtlasFollowsTheme, mContributions as IAtlasFollowsTheme),
      AScope.Provide(IAtlasCommandSource, mContributions as IAtlasCommandSource),
      // Befehle am Editor für andere Module (Symbolpfad, Suche, Testunit).
      AScope.Provide(IAtlasEditorCommands,
        TAtlasEditorCommandsAdapter.Create(EditorCommandsActions) as IAtlasEditorCommands),
      AScope.Provide(IAtlasActivityItem, OutlineActivityItem)];
  end;
end;

procedure StopEditorComposition;
var
  mIndex: Integer;
begin
  for mIndex := High(GContributions) downto 0 do
  begin
    GContributions[mIndex].Revoke;
  end;
  GContributions := nil;
  RevokeEditorDrawing;
  RevokeEditorTools;
  if GFeatureSource <> nil then
  begin
    GFeatureSource.Revoke;
    GFeatureSource := nil;
  end;
  ReleaseCompletionStores;
  TAtlasEditorWorkbench.Disconnect;
end;

end.
