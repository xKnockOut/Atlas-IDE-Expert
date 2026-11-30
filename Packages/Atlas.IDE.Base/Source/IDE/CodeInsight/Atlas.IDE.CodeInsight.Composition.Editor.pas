unit Atlas.IDE.CodeInsight.Composition.Editor;

// Startpunkt der Editor-Funktionen (#2935): Hier melden sich die Teile, die mit #2929 ins Modul Atlas.IDE.Editor
// ziehen, bei Base an; die Editor-Features des CodeInsight-Managers über IAtlasEditorFeatureSource. Bis dahin ruft
// die Kompositionswurzel von Base StartEditorComposition; mit #2929 übernimmt das Register des Moduls den Aufruf,
// und Base kennt keine Editor-Unit mehr.

interface

/// <summary>Editor-Teile anmelden: Fabriken der Fenster-Adapter und die Quelle der Editor-Features. Ab der
/// Unit-Initialisierung der Wurzel, nach den Adaptern von Base.</summary>
procedure StartEditorComposition;

/// <summary>Editor-Teile abbauen: Quelle der Editor-Features zurücknehmen, gemerkte Favoriten der Vervollständigung
/// freigeben. In der Finalisierung der Wurzel, nach dem Abbau der Feature-Tabelle.</summary>
procedure StopEditorComposition;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Completion.Favorites,
  Atlas.IDE.CodeInsight.Manager.Editors,
  Atlas.IDE.CodeInsight.Composition.EditorAdapters,
  Atlas.IDE.CodeInsight.Composition.Sources;

var
  GFeatureSource: IAtlasRegistration;

procedure StartEditorComposition;
begin
  InstallEditorAdapters;
  if GFeatureSource = nil then
  begin
    GFeatureSource := AtlasModuleRegistry.Provide(IAtlasEditorFeatureSource,
      TAtlasEditorFeatureSource.Create(ProvideEditorSources) as IAtlasEditorFeatureSource);
  end;
end;

procedure StopEditorComposition;
begin
  if GFeatureSource <> nil then
  begin
    GFeatureSource.Revoke;
    GFeatureSource := nil;
  end;
  TAtlasIdeFavorites.Release;
end;

end.
