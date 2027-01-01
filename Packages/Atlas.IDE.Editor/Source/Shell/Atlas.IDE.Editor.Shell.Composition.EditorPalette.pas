/// <summary>Befehle der Editor-Funktionen für Palette und Tasten (#502, #520), die Base über IAtlasCommandSource fragt
/// (#2935).</summary>
/// <remarks>
/// Bearbeiten (PaletteEditing), Gliederung (#537), Atlas-Editorleiste (#1101) und Editorbefehle (#399, #509, #628).
/// Bei jedem Aufruf neu gebaut, damit die Texte der aktuellen Sprache folgen. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.EditorPalette;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Alle Befehle der Editor-Funktionen in der Reihenfolge, in der die Palette sie bei Gleichstand zeigt.
/// </summary>
function EditorPaletteCommands: TArray<TAtlasModuleCommand>;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.Settings,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.IDE.Editor.Shell.Composition.CommandList,
  Atlas.IDE.Editor.Shell.Composition.CompletionStores,
  Atlas.IDE.Editor.Shell.Composition.PaletteEditing;

function OutlineVisible: Boolean;
begin
  Result := TAtlasEditorSettings.Current.Outline;
end;

procedure ShowOutline;
begin
  TAtlasEditorFeatureActions.Outline.RunShowWindow;
end;

/// <summary>Gliederungsfenster (#537); nur sichtbar, solange outline.enabled an ist.</summary>
procedure AddOutlineCommands(var AList: TAtlasEditorCommandList);
begin
  AList.Add('Atlas.Outline', TAtlasTextId.OutlineCommand,
    TAtlasGuard.Wrap(TAtlasFeature.Outline, ShowOutline), OutlineVisible);
end;

/// <summary>Atlas-Editorleiste (#1101): Abschnittssprünge, Rücksprung und „Methode suchen“ auch ohne Leiste.
/// </summary>
procedure AddToolbarCommands(var AList: TAtlasEditorCommandList);
begin
  AList.Add('Atlas.GotoInterface', TAtlasTextId.GotoInterfaceCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorToolbar, TAtlasEditorFeatureActions.ToolbarGotoInterface));
  AList.Add('Atlas.GotoImplementation', TAtlasTextId.GotoImplementationCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorToolbar, TAtlasEditorFeatureActions.ToolbarGotoImplementation));
  AList.Add('Atlas.GotoUses', TAtlasTextId.GotoUsesCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorToolbar, TAtlasEditorFeatureActions.ToolbarGotoUses));
  AList.Add('Atlas.GotoInitialization', TAtlasTextId.GotoInitializationCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorToolbar, TAtlasEditorFeatureActions.ToolbarGotoInitialization));
  AList.Add('Atlas.ReturnFromSection', TAtlasTextId.ReturnFromSectionCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorToolbar, TAtlasEditorFeatureActions.ToolbarReturnFromSection));
  AList.Add('Atlas.FindMethod', TAtlasTextId.FindMethodCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorToolbar, TAtlasEditorFeatureActions.ToolbarFindMethod));
  AList.Add('Atlas.EditorToolbarCustomize', TAtlasTextId.EditorToolbarCustomizeCommand,
    TAtlasGuard.Wrap(TAtlasFeature.EditorToolbar, TAtlasEditorFeatureActions.ToolbarCustomize));
end;

procedure NextProblem;
begin
  TAtlasEditorFeatureActions.Navigation.RunStepProblem(True);
end;

procedure PreviousProblem;
begin
  TAtlasEditorFeatureActions.Navigation.RunStepProblem(False);
end;

/// <summary>Auswahl um einen Schritt erweitern (#399).</summary>
procedure ExpandSelection;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Selection.Expand);
end;

/// <summary>Auswahl um einen Schritt verkleinern.</summary>
procedure ShrinkSelection;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Selection.Shrink);
end;

/// <summary>Gehe zu Typdefinition (#399).</summary>
procedure GoToTypeDefinition;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Navigation.TypeDefinition);
end;

/// <summary>Deklaration ⇄ Implementierung (#775).</summary>
procedure ToggleMethod;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Navigation.ToggleMethod);
end;

procedure CopyQualifiedName;
begin
  TAtlasEditorFeatureActions.Navigation.RunCopyQualifiedName(False);
end;

procedure CopyQualifiedNameParams;
begin
  TAtlasEditorFeatureActions.Navigation.RunCopyQualifiedName(True);
end;

/// <summary>Zwischen Unit und Testunit wechseln (#189).</summary>
procedure SwitchTestUnit;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.TestUnits.Switch);
end;

/// <summary>Ausblenden am Element (#628) über die Befehle des Features.</summary>
procedure HideForCommand;
begin
  TAtlasEditorFeatureActions.Hide.RunForCommand;
end;

/// <summary>Code-Aktionen an der Auswahl (#399).</summary>
procedure ShowCodeActions;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.CodeActions.Show);
end;

/// <summary>Editorbefehle (#399): Code-Aktionen, Ausblenden, Befunde, Auswahl, Typ, Methode, Namen, Testunit.
/// </summary>
procedure AddEditorCommands(var AList: TAtlasEditorCommandList);
begin
  AList.Add('Atlas.CodeActions', TAtlasTextId.EditorActions, ShowCodeActions);
  // Ausblenden am Element (#628).
  AList.Add('Atlas.HideElement', TAtlasTextId.HideElementCommand,
    TAtlasGuard.Wrap(TAtlasFeature.Hide, HideForCommand));
  // Nächster/vorheriger Befund (#509).
  AList.Add('Atlas.NextProblem', TAtlasTextId.ProblemNextCommand, NextProblem);
  AList.Add('Atlas.PreviousProblem', TAtlasTextId.ProblemPreviousCommand, PreviousProblem);
  AList.Add('Atlas.ExpandSelection', TAtlasTextId.EditorExpand, ExpandSelection);
  AList.Add('Atlas.ShrinkSelection', TAtlasTextId.EditorShrink, ShrinkSelection);
  AList.Add('Atlas.TypeDefinition', TAtlasTextId.EditorTypeDefinition, GoToTypeDefinition);
  AList.Add('Atlas.ToggleMethod', TAtlasTextId.EditorMethodToggle, ToggleMethod);
  AList.Add('Atlas.CopyQualifiedName', TAtlasTextId.EditorCopyQualified, CopyQualifiedName);
  AList.Add('Atlas.CopyQualifiedNameParams', TAtlasTextId.EditorCopyQualifiedParams, CopyQualifiedNameParams);
  AList.Add('Atlas.SwitchTestUnit', TAtlasTextId.EditorTestUnit, SwitchTestUnit);
end;

/// <summary>Verlauf der lernenden Gewichtung (#418) leeren.</summary>
procedure AddCompletionCommands(var AList: TAtlasEditorCommandList);
begin
  AList.Add('Atlas.ResetHistory', TAtlasTextId.PaletteResetHistory, ResetCompletionHistory);
end;

function EditorPaletteCommands: TArray<TAtlasModuleCommand>;
var
  mList: TAtlasEditorCommandList;
begin
  mList := Default(TAtlasEditorCommandList);
  AddOutlineCommands(mList);
  AddToolbarCommands(mList);
  AddEditingCommands(mList);
  AddEditorCommands(mList);
  AddCompletionCommands(mList);
  Result := mList.Items;
end;

end.
