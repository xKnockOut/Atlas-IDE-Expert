/// <summary>Code-Vorlagen mit Atlas-Platzhaltern: meldet das Feature an und stellt seine Befehle bereit.</summary>
/// <remarks>
/// Code-Vorlagen mit Atlas-Platzhaltern (#2656): meldet das Feature mit Sitzung, Meldungsansicht und dem begonnenen
/// Issue an (aus dem Modul Tracker über IAtlasIssueWorkSource der Registry; ohne Tracker bleibt es leer) und stellt
/// IAtlasCodeTemplateScripts über den Scope für die Engine von Base bereit. Composition.EditorTools ruft es mit
/// den Bearbeitungshilfen.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.Templates;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Anmelden und den Anbieter über AScope bereitstellen.</summary>
procedure InstallTemplates(const AScope: IAtlasModuleScope);
/// <summary>Anbieter zurücknehmen und abmelden.</summary>
procedure UninstallTemplates;
/// <summary>Geänderte Einstellungen: mitgelieferte Vorlagen anlegen bzw. herausnehmen.</summary>
procedure ApplyTemplateSettings;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.CodeTemplates,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Windows.Messages,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Editor.Templates.Contract,
  Atlas.IDE.Editor.Templates.Composition,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions;

var
  GScripts: IAtlasRegistration;

/// <summary>Begonnenes Issue des aktiven Projekts aus dem Modul Tracker; False ohne Tracker oder Issue.</summary>
function ActiveIssue(out AKey, ATitle: string): Boolean;
var
  mItem: IInterface;
  mSource: IAtlasIssueWorkSource;
  mIssue: TAtlasIssueWorkIssue;
begin
  AKey := '';
  ATitle := '';
  Result := False;
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasIssueWorkSource) do
  begin
    if not Result and Supports(mItem, IAtlasIssueWorkSource, mSource) and
      mSource.ActiveIssue(TAtlasIdeFiles.ActiveProjectFile, mIssue) then
    begin
      AKey := mIssue.Key;
      ATitle := mIssue.Title;
      Result := True;
    end;
  end;
end;

procedure InstallTemplates(const AScope: IAtlasModuleScope);
begin
  UninstallTemplates;
  TAtlasTemplatesComposition.Install(TAtlasIdeHost.RunningSession, ActiveIssue, TAtlasIdeMessages.Sink());
  TAtlasEditorFeatureActions.Templates := TAtlasTemplatesComposition.Actions;
  GScripts := AScope.Provide(IAtlasCodeTemplateScripts, TAtlasTemplatesComposition.Scripts);
end;

procedure UninstallTemplates;
begin
  if GScripts <> nil then
  begin
    GScripts.Revoke;
    GScripts := nil;
  end;
  TAtlasEditorFeatureActions.Templates := Default(TAtlasTemplateActions);
  TAtlasTemplatesComposition.Uninstall;
end;

procedure ApplyTemplateSettings;
begin
  TAtlasEditorFeatureActions.Run(TAtlasEditorFeatureActions.Templates.ApplySettings);
end;

end.
