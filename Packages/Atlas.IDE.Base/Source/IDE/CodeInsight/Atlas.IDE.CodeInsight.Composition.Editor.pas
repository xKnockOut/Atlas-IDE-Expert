unit Atlas.IDE.CodeInsight.Composition.Editor;

// Startpunkt der Editor-Funktionen (#2935): Hier melden sich die Teile, die mit #2929 ins Modul Atlas.IDE.Editor
// ziehen, bei Base an. Bis dahin ruft die Kompositionswurzel von Base StartEditorComposition; mit #2929 übernimmt
// das Register des Moduls den Aufruf, und Base kennt keine Editor-Unit mehr.

interface

/// <summary>Editor-Teile anmelden: Fabriken der Fenster-Adapter. Ab der Unit-Initialisierung der Wurzel, nach den
/// Adaptern von Base.</summary>
procedure StartEditorComposition;

/// <summary>Editor-Teile abbauen: gemerkte Favoriten der Vervollständigung freigeben. In der Finalisierung der
/// Wurzel, nach dem Abbau der Feature-Tabelle.</summary>
procedure StopEditorComposition;

implementation

uses
  Atlas.IDE.Completion.Favorites,
  Atlas.IDE.CodeInsight.Composition.EditorAdapters;

procedure StartEditorComposition;
begin
  InstallEditorAdapters;
end;

procedure StopEditorComposition;
begin
  TAtlasIdeFavorites.Release;
end;

end.
