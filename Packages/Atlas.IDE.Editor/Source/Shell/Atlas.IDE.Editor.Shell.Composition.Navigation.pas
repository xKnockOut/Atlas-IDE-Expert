/// <summary>Ergebnisfenster, Editorbefehle, Auswirkungsanalyse und Erzeugen-Menü als Teil der
/// Feature-Tabelle.</summary>
/// <remarks>
/// Ergebnisfenster (#400), Editorbefehle (#399) mit ihren Haken, Auswirkungsanalyse (#1120) und das Erzeugen-Menü
/// (#719). Gehört zum Teil „EditorTools“ (Composition.EditorTools); die Haken verbinden Features, die einander nicht
/// importieren.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.Navigation;

interface

/// <summary>Ergebnisfenster, Editorbefehle, Auswirkungsanalyse und Erzeugen-Menü anmelden.</summary>
procedure InstallNavigation;
/// <summary>Erzeugen-Menü, Editorbefehle, Auswirkungsanalyse und Ergebnisfenster abmelden (umgekehrt zu
/// InstallNavigation).</summary>
procedure UninstallNavigation;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.ToolsApi.Editor.Snippets,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Session.Sources,
  Atlas.Plugin.Completion.Snippets,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.ToolsApi.Results.Commands,
  Atlas.ToolsApi.Results.Impact,
  Atlas.IDE.Editor.Formatting.Contract,
  Atlas.IDE.Editor.Formatting.Composition,
  Atlas.IDE.Editor.Navigation.Contract,
  Atlas.IDE.Editor.Navigation.Composition,
  Atlas.IDE.Editor.Selection.Contract,
  Atlas.IDE.Editor.Selection.Composition,
  Atlas.IDE.Editor.SlashCommands.Contract,
  Atlas.IDE.Editor.SlashCommands.Composition,
  Atlas.IDE.Editor.TestUnitLens.Contract,
  Atlas.IDE.Editor.TestUnitLens.Composition,
  Atlas.IDE.Editor.Adapters.CodeEdits,
  Atlas.IDE.Editor.Shell.Commands.Editor,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.ToolsApi.Generate.Commands,
  Atlas.IDE.Editor.Adapters.Workbench,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Localization.Strings;

const
  /// <summary>Befehl des Moduls Analyse (#1455): Abhängigkeiten der Unit im Editor (#554, #593).</summary>
  cUnitDependenciesCommandId = 'Atlas.UnitDependencies';
  /// <summary>Befehl des Moduls Analyse: Dialog „Unit aufteilen“ (#2154).</summary>
  cSplitUnitCommandId = 'Atlas.SplitUnit';

/// <summary>„Nächster Befund“ geht durch die gefilterte Liste des Fensters „Atlas-Prüfung“, wenn es sichtbar ist.
/// </summary>
function StepWindow(AForward: Boolean): Boolean;
begin
  Result := TAtlasProblemsCommands.StepWindow(AForward);
end;

procedure UnitRelations;
begin
  TAtlasIdeHost.ExecuteCommand(cUnitDependenciesCommandId);
end;

/// <summary>Dialog „Unit aufteilen“ des Moduls Analyse (#2154) über seine Befehls-Id.</summary>
procedure SplitUnit;
begin
  TAtlasIdeHost.ExecuteCommand(cSplitUnitCommandId);
end;

/// <summary>Tests einer Datei über den Testläufer des Moduls Tests (#69, #1455); ohne Modul ein Hinweis.</summary>
procedure RunTestsOfModule(const AFileName: string; const ATests: TArray<string>);
var
  mItem: IInterface;
  mRunner: IAtlasTestRunner;
begin
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasTestRunner) do
  begin
    if Supports(mItem, IAtlasTestRunner, mRunner) then
    begin
      mRunner.RunTests(AFileName, ATests);
      Exit;
    end;
  end;
  TAtlasIdeHost.Warning(TAtlasStrings.Text(TAtlasTextId.TestsRunOff));
end;

/// <summary>Platzhalter-Modus in der Datei AFileName: Tab springt durch die Stellen, wie bei Code-Vorlagen.</summary>
procedure StartPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
  const AExpansion: TAtlasSnippetExpansion);
var
  mEditing: IAtlasSnippetEditing;
begin
  mEditing := TAtlasCodeInsightSources.SnippetEditing;
  if mEditing <> nil then
  begin
    mEditing.StartPlaceholders(AFileName, ABefore, AOffset, AExpansion);
  end;
end;

/// <summary>Platzhalter-Modus der Editorbefehle (nach „Überladung anlegen“).</summary>
procedure Placeholders(const AView: IOTAEditView; const ABefore: string; AOffset: Integer;
  const AExpansion: TAtlasSnippetExpansion);
begin
  if (AView <> nil) and (AView.Buffer <> nil) then
  begin
    StartPlaceholders(AView.Buffer.FileName, ABefore, AOffset, AExpansion);
  end;
end;

/// <summary>Auswahl (#399, F3), Sprünge (#399, #775, #635, #509) und qualifizierter Name (#128), Formatieren (#43),
/// Schnellbefehle (#293, #88) und Testunit (#189); ihre Befehle starten den Server bei Bedarf.</summary>
procedure InstallCommandFeatures;
var
  mView: TAtlasEditorCommandView;
begin
  mView := TAtlasEditorCommandView.Create(TAtlasIdeHost.ActiveSession, TAtlasIdeHost.Warnings());
  TAtlasSelectionComposition.Install(mView);
  TAtlasEditorFeatureActions.Selection := TAtlasSelectionComposition.Actions;
  TAtlasNavigationComposition.Install(mView, TAtlasEditorProblems.Proxy, StepWindow);
  TAtlasEditorFeatureActions.Navigation := TAtlasNavigationComposition.Actions;
  TAtlasFormattingComposition.Install(mView, TAtlasCodeEdits.Proxy);
  TAtlasEditorFeatureActions.Formatting := TAtlasFormattingComposition.Actions;
  // ///-Gerüst (#88): Tab springt durch die Beschreibungen.
  TAtlasSlashCommandsComposition.Install(mView, TAtlasCodeEdits.Proxy, StartPlaceholders);
  TAtlasEditorFeatureActions.SlashCommands := TAtlasSlashCommandsComposition.Actions;
  TAtlasTestUnitLensComposition.Install(mView, TAtlasCodeEdits.Proxy);
  TAtlasEditorFeatureActions.TestUnits := TAtlasTestUnitLensComposition.Actions;
end;

/// <summary>Baut InstallCommandFeatures ab, je Feature erst die Befehle, dann das Feature (#493).</summary>
procedure UninstallCommandFeatures;
begin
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

/// <summary>Haken der Editorbefehle zu Modulen und Vervollständigung.</summary>
procedure InstallEditorCommandHooks;
begin
  // „Graph zeigen“ als Code-Aktion an einem Unit-Zyklus (#896, atlas.showUnitRelations).
  TAtlasIdeEditorCommands.OnUnitRelations := UnitRelations;
  // „Unit aufteilen …“ als Code-Aktion auf der Zeile unit (#2154, atlas.splitUnit).
  TAtlasIdeEditorCommands.OnSplitUnit := SplitUnit;
  TAtlasIdeEditorCommands.OnPlaceholders := Placeholders;
end;

function Snippets: TAtlasSnippetList;
begin
  Result := TAtlasIdeSnippets.Snippets;
end;

/// <summary>Erzeugen-Menü (#719): Vorlagen und ihr Einsetzen mit Platzhaltern kommen aus der Vervollständigung.
/// </summary>
procedure InstallGenerate;
begin
  TAtlasIdeGenerate.Install(TAtlasIdeHost.ActiveSession, TAtlasIdeHost.Warnings(), Snippets,
    procedure(AView: IOTAEditView; ASnippet: TAtlasSnippet)
    var
      mEditing: IAtlasSnippetEditing;
    begin
      mEditing := TAtlasCodeInsightSources.SnippetEditing;
      if (mEditing <> nil) and (AView <> nil) and (AView.Buffer <> nil) then
      begin
        mEditing.Insert(AView.Buffer.FileName, ASnippet);
      end;
    end,
    procedure(AAction: TLspCodeAction)
    begin
      TAtlasIdeEditorCommands.ApplyAction(AAction);
    end,
    TAtlasIdeEditorCommands.ApplyEditToDisk);
end;

procedure InstallNavigation;
begin
  TAtlasIdeResults.Install(TAtlasIdeHost.ActiveSession, TAtlasIdeHost.Warnings());
  TAtlasIdeEditorCommands.Install(TAtlasIdeHost.ActiveSession, TAtlasIdeHost.Warnings());
  InstallCommandFeatures;
  // Auswirkungsanalyse (#1120): „Betroffene Tests ausführen“ über den Testläufer des Moduls Tests (#69, #1455).
  TAtlasIdeImpact.Install(RunTestsOfModule);
  InstallEditorCommandHooks;
  InstallGenerate;
end;

procedure UninstallNavigation;
begin
  TAtlasIdeGenerate.Uninstall;
  UninstallCommandFeatures;
  TAtlasIdeEditorCommands.Uninstall;
  TAtlasIdeImpact.Uninstall;
  TAtlasIdeResults.Uninstall;
end;

end.
