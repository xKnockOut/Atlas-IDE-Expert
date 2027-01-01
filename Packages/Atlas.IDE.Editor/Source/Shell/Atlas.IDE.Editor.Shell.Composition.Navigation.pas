/// <summary>Ergebnisfenster, Editorbefehle, Auswirkungsanalyse und Erzeugen-Menü als Teil der
/// Feature-Tabelle.</summary>
/// <remarks>
/// Zu #399, #400, #719 und #1120. Gehört zum Teil „EditorTools“ (Composition.EditorTools); die Haken verbinden
/// Features, die einander nicht importieren.</remarks>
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
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.ToolsApi.Editor.Snippets,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Session.Sources,
  Atlas.Plugin.Completion.Snippets,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.ToolsApi.Results.Commands,
  Atlas.ToolsApi.Results.Impact,
  Atlas.IDE.Editor.Shell.Workbench,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.IDE.Editor.Shell.Composition.CommandFeatures,
  Atlas.IDE.Editor.Shell.Composition.ContextMenu,
  Atlas.ToolsApi.Generate.Commands,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Localization.Strings;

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

function Snippets: TAtlasSnippetList;
begin
  Result := TAtlasIdeSnippets.Snippets;
end;

/// <summary>Wendet AEdit an, nicht geöffnete Dateien auf die Platte; Fehler oder '' (Erzeugen-Menü, #719).</summary>
function ApplyToDisk(const AEdit: TLspWorkspaceEdit; const AAction: string): string;
begin
  Result := TAtlasEditorWorkbench.CodeEdits.Apply(AEdit, TAtlasUnopenedPolicy.WriteToDisk, AAction).Error;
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
      TAtlasEditorFeatureActions.CodeActions.RunApply(AAction);
    end,
    ApplyToDisk);
end;

procedure InstallNavigation;
begin
  TAtlasIdeResults.Install(TAtlasIdeHost.ActiveSession, TAtlasIdeHost.Warnings());
  InstallContextMenu;
  InstallCommandFeatures;
  // Auswirkungsanalyse (#1120): „Betroffene Tests ausführen“ über den Testläufer des Moduls Tests (#69, #1455).
  TAtlasIdeImpact.Install(RunTestsOfModule);
  InstallGenerate;
end;

procedure UninstallNavigation;
begin
  TAtlasIdeGenerate.Uninstall;
  UninstallCommandFeatures;
  UninstallContextMenu;
  TAtlasIdeImpact.Uninstall;
  TAtlasIdeResults.Uninstall;
end;

end.
