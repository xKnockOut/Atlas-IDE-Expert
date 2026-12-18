/// <summary>Mausrad im Editor und Strg+Z nur für Textänderungen: meldet beide Features an bzw. ab.</summary>
/// <remarks>
/// Mausrad im Editor und Strg+Z nur für Textänderungen (#3412): meldet beide Features an bzw. ab und setzt die Befehle
/// für die Tasten (TAtlasEditorFeatureActions.TextUndo). Composition.Editing ruft es mit den Bearbeitungshilfen.
/// </remarks>
unit Atlas.IDE.Editor.Shell.Composition.WheelUndo;

interface

uses
  System.SysUtils;

/// <summary>Anmelden; ABusy: andere Bearbeitungshilfe läuft, Strg+Z bleibt dann der IDE.</summary>
procedure InstallWheelUndo(const ABusy: TFunc<Boolean>);
/// <summary>Abmelden.</summary>
procedure UninstallWheelUndo;

implementation

uses
  Atlas.IDE.Editor.TextUndo.Contract,
  Atlas.IDE.Editor.TextUndo.Composition,
  Atlas.IDE.Editor.Wheel.Composition,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions;

procedure InstallWheelUndo(const ABusy: TFunc<Boolean>);
begin
  TAtlasWheelComposition.Install;
  TAtlasTextUndoComposition.Install(ABusy);
  TAtlasEditorFeatureActions.TextUndo := TAtlasTextUndoComposition.Actions;
end;

procedure UninstallWheelUndo;
begin
  TAtlasEditorFeatureActions.TextUndo := Default(TAtlasTextUndoActions);
  TAtlasTextUndoComposition.Uninstall;
  TAtlasWheelComposition.Uninstall;
end;

end.
