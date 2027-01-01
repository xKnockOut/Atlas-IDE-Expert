/// <summary>Features hinter den Befehlen im Editor: Auswahl, Sprünge, Formatieren, Schnellbefehle, Testunit,
/// Code-Aktionen und „Sicher löschen“.</summary>
/// <remarks>Gehört zum Teil „EditorTools“ (Composition.Navigation) und verbindet Features, die einander nicht
/// importieren. Menü, Tasten und Befehlspalette rufen sie über TAtlasEditorFeatureActions.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.CommandFeatures;

interface

/// <summary>Auswahl (#399, F3), Sprünge (#399, #775, #635, #509) und qualifizierter Name (#128), Formatieren (#43),
/// Schnellbefehle (#293, #88), Testunit (#189), Code-Aktionen (#399) und
/// „Sicher löschen“ (#716); ihre Befehle starten den Server bei Bedarf.</summary>
procedure InstallCommandFeatures;
/// <summary>Baut InstallCommandFeatures ab, je Feature erst die Befehle, dann das Feature (#493).</summary>
procedure UninstallCommandFeatures;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Session.Sources,
  Atlas.IDE.Editor.CodeActions.Contract,
  Atlas.IDE.Editor.CodeActions.Composition,
  Atlas.IDE.Editor.Formatting.Contract,
  Atlas.IDE.Editor.Formatting.Composition,
  Atlas.IDE.Editor.Navigation.Contract,
  Atlas.IDE.Editor.Navigation.Composition,
  Atlas.IDE.Editor.Refactoring.Contract.Commands,
  Atlas.IDE.Editor.Refactoring.Composition,
  Atlas.IDE.Editor.Selection.Contract,
  Atlas.IDE.Editor.Selection.Composition,
  Atlas.IDE.Editor.SlashCommands.Contract,
  Atlas.IDE.Editor.SlashCommands.Composition,
  Atlas.IDE.Editor.TestUnitLens.Contract,
  Atlas.IDE.Editor.TestUnitLens.Composition,
  Atlas.IDE.Editor.Shell.Workbench,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.IDE.Editor.Shell.Composition.Placeholders,
  Atlas.IDE.Editor.Shell.Composition.Refactoring;

const
  /// <summary>Befehl des Moduls Analyse (#1455): Abhängigkeiten der Unit im Editor (#554, #593).</summary>
  cUnitDependenciesCommandId = 'Atlas.UnitDependencies';
  /// <summary>Befehl des Moduls Analyse: Dialog „Unit aufteilen“ (#2154).</summary>
  cSplitUnitCommandId = 'Atlas.SplitUnit';

/// <summary>„Nächster Befund“ geht durch die gefilterte Liste des Fensters „Atlas-Prüfung“, wenn es sichtbar ist.
/// </summary>
function StepWindow(AForward: Boolean): Boolean;
begin
  Result := TAtlasEditorWorkbench.ProblemsWindow.StepWindow(AForward);
end;

/// <summary>„Graph zeigen“ an einem Unit-Zyklus (#896): Abhängigkeiten der Unit im Editor.</summary>
procedure UnitRelations;
begin
  TAtlasIdeHost.ExecuteCommand(cUnitDependenciesCommandId);
end;

/// <summary>Dialog „Unit aufteilen“ des Moduls Analyse (#2154) über seine Befehls-Id.</summary>
procedure SplitUnit;
begin
  TAtlasIdeHost.ExecuteCommand(cSplitUnitCommandId);
end;

/// <summary>Parameter-Hint an der Einfügemarke über die eigene Taste (#1007); startet den Server bei Bedarf,
/// ohne Quelle oder Server nichts.</summary>
procedure OpenSignature;
var
  mSource: IAtlasEditorSignature;
begin
  mSource := TAtlasCodeInsightSources.Signature;
  if (mSource = nil) or TAtlasGuard.Disabled(TAtlasFeature.Signature) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Signature,
    procedure
    begin
      if TAtlasIdeHost.ActiveSession <> nil then
      begin
        mSource.Open;
      end;
    end);
end;

/// <summary>Umbauten nach dem heutigen Stand der Registry, Meldungen wie die Editorbefehle.</summary>
function Refactorings: IAtlasRefactoringCommands;
begin
  Result := EditorRefactorings(TAtlasIdeHost.Warnings());
end;

/// <summary>Umbauten, Parameter-Hint und Fenster des Moduls Analyse für die Code-Aktionen.</summary>
function CodeActionServices: TAtlasCodeActionServices;
begin
  Result := Default(TAtlasCodeActionServices);
  Result.SignatureHelp := OpenSignature;
  Result.UnitRelations := UnitRelations;
  Result.SplitUnit := SplitUnit;
  Result.Refactoring :=
    function(const ACommand, AArgumentsJson: string): Boolean
    begin
      Result := Refactorings.TryRun(ACommand, AArgumentsJson);
    end;
  Result.ChooseParts :=
    function(const ATitle, AHint: string; const ATitles: TArray<string>; out AChosen: TArray<Boolean>): Boolean
    begin
      Result := Refactorings.ChooseActions(ATitle, AHint, ATitles, AChosen);
    end;
end;

procedure InstallCommandFeatures;
var
  mView: TAtlasEditorCommandView;
begin
  mView := TAtlasEditorCommandView.Create(TAtlasIdeHost.ActiveSession, TAtlasIdeHost.Warnings());
  TAtlasSelectionComposition.Install(mView);
  TAtlasEditorFeatureActions.Selection := TAtlasSelectionComposition.Actions;
  TAtlasNavigationComposition.Install(mView, TAtlasEditorWorkbench.Problems, StepWindow);
  TAtlasEditorFeatureActions.Navigation := TAtlasNavigationComposition.Actions;
  TAtlasFormattingComposition.Install(mView, TAtlasEditorWorkbench.CodeEdits);
  TAtlasEditorFeatureActions.Formatting := TAtlasFormattingComposition.Actions;
  // ///-Gerüst (#88): Tab springt durch die Beschreibungen.
  TAtlasSlashCommandsComposition.Install(mView, TAtlasEditorWorkbench.CodeEdits, StartSnippetPlaceholders);
  TAtlasEditorFeatureActions.SlashCommands := TAtlasSlashCommandsComposition.Actions;
  TAtlasTestUnitLensComposition.Install(mView, TAtlasEditorWorkbench.CodeEdits);
  TAtlasEditorFeatureActions.TestUnits := TAtlasTestUnitLensComposition.Actions;
  TAtlasCodeActionsComposition.Install(mView, TAtlasEditorWorkbench.CodeEdits, TAtlasEditorWorkbench.Problems,
    CodeActionServices);
  TAtlasEditorFeatureActions.CodeActions := TAtlasCodeActionsComposition.Actions;
  TAtlasRefactoringComposition.Install(mView, Refactorings);
  TAtlasEditorFeatureActions.Refactoring := TAtlasRefactoringComposition.Actions;
end;

procedure UninstallCommandFeatures;
begin
  TAtlasEditorFeatureActions.Refactoring := Default(TAtlasRefactoringActions);
  TAtlasRefactoringComposition.Uninstall;
  TAtlasEditorFeatureActions.CodeActions := Default(TAtlasCodeActionCommands);
  TAtlasCodeActionsComposition.Uninstall;
  TAtlasEditorFeatureActions.TestUnits := Default(TAtlasTestUnitActions);
  TAtlasTestUnitLensComposition.Uninstall;
  TAtlasEditorFeatureActions.SlashCommands := Default(TAtlasSlashCommandActions);
  TAtlasSlashCommandsComposition.Uninstall;
  TAtlasEditorFeatureActions.Formatting := Default(TAtlasFormattingActions);
  TAtlasFormattingComposition.Uninstall;
  TAtlasEditorFeatureActions.Navigation := Default(TAtlasNavigationActions);
  TAtlasNavigationComposition.Uninstall;
  TAtlasEditorFeatureActions.Selection := Default(TAtlasSelectionActions);
  TAtlasSelectionComposition.Uninstall;
end;

end.
