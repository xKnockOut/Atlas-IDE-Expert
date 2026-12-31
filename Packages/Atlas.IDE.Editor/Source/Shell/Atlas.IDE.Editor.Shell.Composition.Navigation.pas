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
  Atlas.Plugin.Problems.Contract,
  Atlas.ToolsApi.Editor.Snippets,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Session.Sources,
  Atlas.Plugin.Completion.Snippets,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.ToolsApi.Results.Commands,
  Atlas.ToolsApi.Results.Impact,
  Atlas.IDE.Editor.Shell.Commands.Editor,
  Atlas.ToolsApi.Generate.Commands,
  Atlas.IDE.Editor.Adapters.Workbench,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Localization.Strings;

const
  /// <summary>Befehl des Moduls Analyse (#1455): Abhängigkeiten der Unit im Editor (#554, #593).</summary>
  cUnitDependenciesCommandId = 'Atlas.UnitDependencies';
  /// <summary>Befehl des Moduls Analyse: Dialog „Unit aufteilen“ (#2154).</summary>
  cSplitUnitCommandId = 'Atlas.SplitUnit';

/// <summary>Nächster/vorheriger Befund (#509): alle Befunde der Datei aus dem Problemspeicher.</summary>
function ProblemsOf(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := TAtlasEditorProblems.ForFile(AFileName);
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

/// <summary>///-Gerüst (#88): Tab springt durch die Beschreibungen, wie bei Code-Vorlagen.</summary>
procedure Placeholders(const AView: IOTAEditView; const ABefore: string; AOffset: Integer;
  const AExpansion: TAtlasSnippetExpansion);
var
  mEditing: IAtlasSnippetEditing;
begin
  mEditing := TAtlasCodeInsightSources.SnippetEditing;
  if (mEditing <> nil) and (AView <> nil) and (AView.Buffer <> nil) then
  begin
    mEditing.StartPlaceholders(AView.Buffer.FileName, ABefore, AOffset, AExpansion);
  end;
end;

/// <summary>Haken der Editorbefehle zu Problemspeicher, Modulen und Vervollständigung.</summary>
procedure InstallEditorCommandHooks;
begin
  TAtlasIdeEditorCommands.OnProblemsOf := ProblemsOf;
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
  // Auswirkungsanalyse (#1120): „Betroffene Tests ausführen“ über den Testläufer des Moduls Tests (#69, #1455).
  TAtlasIdeImpact.Install(RunTestsOfModule);
  InstallEditorCommandHooks;
  InstallGenerate;
end;

procedure UninstallNavigation;
begin
  TAtlasIdeGenerate.Uninstall;
  TAtlasIdeEditorCommands.Uninstall;
  TAtlasIdeImpact.Uninstall;
  TAtlasIdeResults.Uninstall;
end;

end.
