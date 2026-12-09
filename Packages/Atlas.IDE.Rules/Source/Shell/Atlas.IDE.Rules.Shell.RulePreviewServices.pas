unit Atlas.IDE.Rules.Shell.RulePreviewServices;

// Dienste der Regel-Vorschau „Folgen prüfen“ (#2602): Server (Befehle über den Scope des Moduls), Meldungsansicht,
// aktives Projekt, Dialog und Sprung in den Editor. Die Composition des Moduls setzt sie beim Anmelden und nimmt sie
// beim Abmelden zurück; Atlas.IDE.Rules.Shell.RulePreview hält sie für den Regel-Editor.

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasRulePreviewWiring = class
  public
    /// <summary>Dienste für den Regel-Editor bereitstellen; Befehle über AScope.</summary>
    class procedure Install(const AScope: IAtlasModuleScope); static;
    /// <summary>Dienste zurücknehmen (beim Abmelden des Moduls).</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Platform.Results.Commands,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Rules.RulePreview.Contract,
  Atlas.IDE.Rules.RulePreview.Hosting.Dialog,
  Atlas.IDE.Rules.Shell.RulePreview;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

function ServerAsk(AScope: IAtlasModuleScope): TAtlasRulePreviewAsk;
begin
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Problems, ACommand, AArgumentsJson,
        ATimeoutMs, ADone);
    end;
end;

function PreviewProject: string;
begin
  Result := TAtlasIdeFiles.ActiveProjectFile;
end;

/// <summary>Dialog „Folgen prüfen“ (modal); der Dialog startet den Lauf beim Öffnen.</summary>
function ShowDialog(const ARun: IAtlasRulePreviewRun): TAtlasRulePreviewChoice;
begin
  Result := TAtlasRulePreviewDialog.Execute(ARun);
end;

procedure OpenSample(const ASample: TAtlasRulePreviewSample);
begin
  TAtlasIdeResults.Open(ASample.FileName, ASample.Line, ASample.Character);
end;

class procedure TAtlasRulePreviewWiring.Install(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasRulePreviewServices;
begin
  mServices := Default(TAtlasRulePreviewServices);
  mServices.Ask := ServerAsk(AScope);
  mServices.Message := HostMessage;
  mServices.ProjectFile := PreviewProject;
  mServices.Show := ShowDialog;
  mServices.Open := OpenSample;
  TAtlasRulePreviewHost.Use(mServices);
end;

class procedure TAtlasRulePreviewWiring.Uninstall;
begin
  TAtlasRulePreviewHost.Use(Default(TAtlasRulePreviewServices));
end;

end.
