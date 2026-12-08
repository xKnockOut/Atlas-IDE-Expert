unit Atlas.IDE.Rules.Shell.ServerServices;

// Dienste von Base mit Befehlen an den Server für die Features des Moduls Prüfregeln (#3093): Marke „Wer gibt das
// frei?“ (#1877), Sammelkorrektur (#1352) und Regel-Vorschau „Folgen prüfen“ (#2602). Befehle sind an den Scope
// des Moduls gebunden: Antworten kommen im Hauptthread und nur, solange das Modul angemeldet ist (Regel 3).

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Rules.Ownership.Hosting.Hints,
  Atlas.IDE.Rules.BulkFix.Adapters.Fixer;

type
  TAtlasRulesServerServices = class
  public
    /// <summary>Marke „Wer gibt das frei?“ (#1877); Befehle über AScope.</summary>
    class function Ownership(const AScope: IAtlasModuleScope): TAtlasOwnershipServices; static;
    /// <summary>Sammelkorrektur (#1352); Befehle über AScope.</summary>
    class function BulkFix(const AScope: IAtlasModuleScope): TAtlasBulkFixServices; static;
    /// <summary>Regel-Vorschau „Folgen prüfen“ (#2602) für den Regel-Editor bereitstellen; Befehle über AScope.
    /// </summary>
    class procedure InstallRulePreview(const AScope: IAtlasModuleScope); static;
    /// <summary>Regel-Vorschau zurücknehmen (beim Abmelden des Moduls).</summary>
    class procedure UninstallRulePreview; static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Problems.Switches,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Platform.Elements,
  Atlas.IDE.Base.Platform.Problems.Controller,
  Atlas.IDE.Base.Platform.Results.Commands,
  Atlas.IDE.Base.Platform.WorkspaceEdit,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Rules.BulkFix.Contract,
  Atlas.IDE.Rules.BulkFix.Preview,
  Atlas.IDE.Rules.BulkFix.Providers.Preview,
  Atlas.IDE.Rules.BulkFix.Hosting.Dialog,
  Atlas.IDE.Rules.RulePreview.Contract,
  Atlas.IDE.Rules.RulePreview.Hosting.Dialog,
  Atlas.IDE.Rules.Shell.RulePreview;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

{ Marke „Wer gibt das frei?“ }

function OwnershipAsk(const AScope: IAtlasModuleScope): TAtlasOwnershipAsk;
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

function LastCheck: TAtlasOwnershipCheck;
var
  mCheck: TAtlasProblemsCheck;
begin
  mCheck := TAtlasProblemsController.LastCheck;
  Result.FileName := mCheck.FileName;
  Result.At := mCheck.At;
end;

function HiddenWhileDebugging: Boolean;
begin
  Result := TAtlasProblemSwitches.HiddenWhileDebugging(TAtlasIdeSettings.Current, TAtlasProblemsController.Paused);
end;

function OwnershipHidden(const AFileName, AAnchor: string): Boolean;
begin
  Result := TAtlasIdeElements.Hidden(TAtlasDrawnElement.OwnershipHints, AFileName, AAnchor);
end;

procedure OwnershipPainted(const AFileName: string; ALine: Integer; const AAnchor: string; const ARect: TRect;
  ATopRow, ALineHeight: Integer);
begin
  TAtlasIdeElements.Painted(TAtlasIdeElements.Target(TAtlasDrawnElement.OwnershipHints, AFileName, ALine, AAnchor),
    ARect, ATopRow, ALineHeight);
end;

{ Sammelkorrektur }

function BulkFixAsk(const AScope: IAtlasModuleScope): TAtlasBulkFixAsk;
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

/// <summary>Vorschau im Dialog; der Dialog liest sie über den Vertrag.</summary>
function BulkFixConfirm(APreview: TAtlasBulkFixPreview): Boolean;
begin
  Result := TAtlasBulkFixDialog.Execute(TAtlasBulkFixPreviewProvider.Create(APreview) as IAtlasBulkFixPreview);
end;

function BulkFixApply(const AEdit: TLspWorkspaceEdit; const AAction: string): string;
begin
  Result := TAtlasIdeWorkspaceEdit.Apply(AEdit,
    TAtlasUnopenedPolicies.FromSetting(TAtlasIdeSettings.Current.OpenForEdits), AAction).Error;
end;

{ Regel-Vorschau }

function RulePreviewAsk(const AScope: IAtlasModuleScope): TAtlasRulePreviewAsk;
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

function RulePreviewProject: string;
begin
  Result := TAtlasIdeFiles.ActiveProjectFile;
end;

/// <summary>Dialog „Folgen prüfen“ (modal); der Dialog startet den Lauf beim Öffnen.</summary>
function RulePreviewShow(const ARun: IAtlasRulePreviewRun): TAtlasRulePreviewChoice;
begin
  Result := TAtlasRulePreviewDialog.Execute(ARun);
end;

procedure RulePreviewOpen(const ASample: TAtlasRulePreviewSample);
begin
  TAtlasIdeResults.Open(ASample.FileName, ASample.Line, ASample.Character);
end;

{ TAtlasRulesServerServices }

class function TAtlasRulesServerServices.Ownership(const AScope: IAtlasModuleScope): TAtlasOwnershipServices;
begin
  Result := Default(TAtlasOwnershipServices);
  Result.Ask := OwnershipAsk(AScope);
  Result.LastCheck := LastCheck;
  Result.HiddenWhileDebugging := HiddenWhileDebugging;
  Result.Hidden := OwnershipHidden;
  Result.Painted := OwnershipPainted;
end;

class function TAtlasRulesServerServices.BulkFix(const AScope: IAtlasModuleScope): TAtlasBulkFixServices;
begin
  Result := Default(TAtlasBulkFixServices);
  Result.Ask := BulkFixAsk(AScope);
  Result.Message := HostMessage;
  Result.Confirm := BulkFixConfirm;
  Result.Apply := BulkFixApply;
end;

class procedure TAtlasRulesServerServices.InstallRulePreview(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasRulePreviewServices;
begin
  mServices := Default(TAtlasRulePreviewServices);
  mServices.Ask := RulePreviewAsk(AScope);
  mServices.Message := HostMessage;
  mServices.ProjectFile := RulePreviewProject;
  mServices.Show := RulePreviewShow;
  mServices.Open := RulePreviewOpen;
  TAtlasRulePreviewHost.Use(mServices);
end;

class procedure TAtlasRulesServerServices.UninstallRulePreview;
begin
  TAtlasRulePreviewHost.Use(Default(TAtlasRulePreviewServices));
end;

end.
