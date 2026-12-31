/// <summary>Dienste der Regel-Vorschau „Folgen prüfen“ (#2602) und von „Regel daraus …“ (#2609).</summary>
/// <remarks>
/// Server (Befehle über den Scope des Moduls), Meldungsansicht, aktives Projekt, Dialoge und Sprung in den Editor. Die
/// Composition des Moduls setzt sie beim Anmelden und nimmt sie beim Abmelden zurück;
/// Atlas.IDE.Rules.Shell.RulePreview hält die der Vorschau für den Regel-Editor, Atlas.IDE.Rules.Shell.RuleFromExample
/// die von „Regel daraus …“.</remarks>
unit Atlas.IDE.Rules.Shell.RulePreviewServices;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Rules.RuleFromExample.Contract;

type
  TAtlasRulePreviewWiring = class
  public
    /// <summary>Dienste für den Regel-Editor bereitstellen; Befehle über AScope.</summary>
    class procedure Install(const AScope: IAtlasModuleScope); static;
    /// <summary>Dienste zurücknehmen (beim Abmelden des Moduls).</summary>
    class procedure Uninstall; static;
  end;

  TAtlasRuleExampleWiring = class
  public
    /// <summary>Dienste für „Regel daraus …“ bereitstellen: ABase (Einstellungsdateien, Cursor, Meldungen) um die
    /// Befehle an den Server über AScope ergänzt.</summary>
    class procedure Install(const AScope: IAtlasModuleScope; const ABase: TAtlasRuleFromExampleServices); static;
    /// <summary>Dienste zurücknehmen (beim Abmelden des Moduls).</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Results.Commands,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Rules.RulePreview.Contract,
  Atlas.IDE.Rules.RulePreview.Providers.Previews,
  Atlas.IDE.Rules.RulePreview.Hosting.Dialog,
  Atlas.IDE.Rules.RuleFromExample.Hosting.Dialog,
  Atlas.IDE.Rules.Shell.RulePreview,
  Atlas.IDE.Rules.Adapters.RuleDraftRun,
  Atlas.IDE.Rules.Shell.RuleFromExample;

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

{ Regel daraus … }

function ExampleAsk(AScope: IAtlasModuleScope): TAtlasRuleExampleAsk;
begin
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Problems, ACommand, AArgumentsJson,
        ATimeoutMs, ADone);
    end;
end;

/// <summary>Probelauf des Entwurfs: der Lauf der Regel-Vorschau (#2602) mit einem Eintrag nur aus dem Entwurf.
/// </summary>
function ExampleNewRun(AScope: IAtlasModuleScope): TAtlasRuleProbeStart;
var
  mAsk: TAtlasRulePreviewAsk;
  mPreviews: IAtlasRulePreviews;
begin
  mAsk := ServerAsk(AScope);
  mPreviews := TAtlasRulePreviews.Create;
  Result :=
    function(const ARule, AEntryJson: string): IAtlasRuleDraftRun
    var
      mRun: IAtlasRulePreviewRun;
    begin
      mRun := mPreviews.NewRun(ARule, PreviewProject, AEntryJson, mAsk, OpenSample);
      Result := TAtlasRuleDraftRun.Create(mRun);
    end;
end;

function ExampleShow(const AExample: TAtlasRuleExample; var ADraft: TAtlasRuleDraft;
  const ATarget: TAtlasRuleDraftTarget; const ANewRun: TAtlasRuleDraftNewRun): TAtlasRuleDraftChoice;
begin
  Result := TAtlasRuleFromExampleDialog.Execute(AExample, ADraft, ATarget, ANewRun);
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

class procedure TAtlasRuleExampleWiring.Install(const AScope: IAtlasModuleScope;
  const ABase: TAtlasRuleFromExampleServices);
var
  mServices: TAtlasRuleFromExampleServices;
begin
  mServices := ABase;
  mServices.Ask := ExampleAsk(AScope);
  mServices.NewRun := ExampleNewRun(AScope);
  mServices.Show := ExampleShow;
  TAtlasRuleFromExampleHost.Use(mServices);
end;

class procedure TAtlasRuleExampleWiring.Uninstall;
begin
  TAtlasRuleFromExampleHost.Use(Default(TAtlasRuleFromExampleServices));
end;

end.
