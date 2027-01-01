/// <summary>Dienste der Regel-Vorschau „Folgen prüfen“ (#2602).</summary>
/// <remarks>
/// Server (Befehle über den Scope des Moduls), Meldungsansicht, aktives Projekt, Dialog und Sprung in den Editor.
/// Atlas.IDE.Rules.Shell.RuleEditorParts reicht sie dem Regel-Editor, „Regel daraus …“
/// (Atlas.IDE.Rules.Shell.RuleFromExample) nutzt sie für den Probelauf.</remarks>
unit Atlas.IDE.Rules.Shell.RulePreviewServices;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Rules.RulePreview.Contract;

type
  TAtlasRulePreviewWiring = class
  public
    /// <summary>Dienste der Vorschau; Befehle über AScope.</summary>
    class function Services(const AScope: IAtlasModuleScope): TAtlasRulePreviewServices; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Results.Commands,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Rules.RulePreview.Hosting.Dialog;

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

{ TAtlasRulePreviewWiring }

class function TAtlasRulePreviewWiring.Services(const AScope: IAtlasModuleScope): TAtlasRulePreviewServices;
begin
  Result := Default(TAtlasRulePreviewServices);
  Result.Ask := ServerAsk(AScope);
  Result.Message := HostMessage;
  Result.ProjectFile := PreviewProject;
  Result.Show := ShowDialog;
  Result.Open := OpenSample;
end;

end.
