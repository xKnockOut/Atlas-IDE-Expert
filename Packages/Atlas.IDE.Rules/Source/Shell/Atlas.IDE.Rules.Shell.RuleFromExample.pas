/// <summary>„Regel daraus …“ (#2609): Dienste zusammensetzen und den Ablauf starten.</summary>
/// <remarks>
/// „Regel daraus …“ (#2609) im Kontextmenü des Editors und in der Befehlspalette: ergänzt die Dienste zu
/// Einstellungsdateien, Cursor und Meldungen (Atlas.IDE.Rules.Shell.Services) um Server, Probelauf und Dialog und
/// startet damit den Ablauf (Atlas.IDE.Rules.RuleFromExample.Providers.Command). Die Composition des Moduls reicht den
/// Aufruf an die Befehle (Atlas.IDE.Rules.Shell.Commands).</remarks>
unit Atlas.IDE.Rules.Shell.RuleFromExample;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasRuleFromExampleHost = class
  public
    /// <summary>Befehl ausführen: Stelle des Cursors an den Server, Dialog, Eintragen; Befehle an den Server über
    /// AScope.</summary>
    class procedure Run(const AScope: IAtlasModuleScope); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Rules.RulePreview.Contract,
  Atlas.IDE.Rules.RulePreview.Providers.Previews,
  Atlas.IDE.Rules.RuleFromExample.Contract,
  Atlas.IDE.Rules.RuleFromExample.Providers.Command,
  Atlas.IDE.Rules.RuleFromExample.Hosting.Dialog,
  Atlas.IDE.Rules.Adapters.RuleDraftRun,
  Atlas.IDE.Rules.Shell.RulePreviewServices,
  Atlas.IDE.Rules.Shell.Services;

function ExampleAsk(const AScope: IAtlasModuleScope): TAtlasRuleExampleAsk;
var
  mScope: IAtlasModuleScope;
begin
  mScope := AScope;
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunServerCommandAsync(mScope, TAtlasFeature.Problems, ACommand, AArgumentsJson,
        ATimeoutMs, ADone);
    end;
end;

/// <summary>Probelauf des Entwurfs: der Lauf der Regel-Vorschau (#2602) mit einem Eintrag nur aus dem Entwurf.
/// </summary>
function ExampleNewRun(const AScope: IAtlasModuleScope): TAtlasRuleProbeStart;
var
  mServices: TAtlasRulePreviewServices;
  mPreviews: IAtlasRulePreviews;
begin
  mServices := TAtlasRulePreviewWiring.Services(AScope);
  mPreviews := TAtlasRulePreviews.Create;
  Result :=
    function(const ARule, AEntryJson: string): IAtlasRuleDraftRun
    var
      mRun: IAtlasRulePreviewRun;
    begin
      mRun := mPreviews.NewRun(ARule, mServices.ProjectFile(), AEntryJson, mServices.Ask, mServices.Open);
      Result := TAtlasRuleDraftRun.Create(mRun);
    end;
end;

function ExampleShow(const AExample: TAtlasRuleExample; var ADraft: TAtlasRuleDraft;
  const ATarget: TAtlasRuleDraftTarget; const ANewRun: TAtlasRuleDraftNewRun): TAtlasRuleDraftChoice;
begin
  Result := TAtlasRuleFromExampleDialog.Execute(AExample, ADraft, ATarget, ANewRun);
end;

{ TAtlasRuleFromExampleHost }

class procedure TAtlasRuleFromExampleHost.Run(const AScope: IAtlasModuleScope);
var
  mCommand: IAtlasRuleFromExampleCommand;
  mServices: TAtlasRuleFromExampleServices;
begin
  mServices := TAtlasRulesServices.RuleFromExample;
  mServices.Ask := ExampleAsk(AScope);
  mServices.NewRun := ExampleNewRun(AScope);
  mServices.Show := ExampleShow;
  mCommand := TAtlasRuleFromExampleCommand.Create;
  mCommand.Run(mServices);
end;

end.
