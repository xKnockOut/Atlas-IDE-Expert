/// <summary>Dienste von Base mit Befehlen an den Server für die Features des Moduls Prüfregeln (#3093).</summary>
/// <remarks>
/// Marke „Wer gibt das frei?“ (#1877), Sammelkorrektur (#1352), „Fehlalarm melden …“ (#2604) und die Befehle zur
/// Baseline (#97, #530). Befehle sind an den Scope des Moduls gebunden: Antworten kommen im Hauptthread und nur,
/// solange das Modul angemeldet ist (Regel 3).
/// </remarks>
unit Atlas.IDE.Rules.Shell.ServerServices;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Rules.Ownership.Hosting.Hints,
  Atlas.IDE.Rules.Baseline.Providers.Update,
  Atlas.IDE.Rules.BulkFix.Adapters.Fixer,
  Atlas.IDE.Rules.FalseAlarm.Adapters.Reporter;

type
  TAtlasRulesServerServices = class
  public
    /// <summary>Marke „Wer gibt das frei?“ (#1877); Befehle über AScope.</summary>
    class function Ownership(const AScope: IAtlasModuleScope): TAtlasOwnershipServices; static;
    /// <summary>Sammelkorrektur (#1352); Befehle über AScope.</summary>
    class function BulkFix(const AScope: IAtlasModuleScope): TAtlasBulkFixServices; static;
    /// <summary>„Fehlalarm melden …“ (#2604); Befehle über AScope.</summary>
    class function FalseAlarm(const AScope: IAtlasModuleScope): TAtlasFalseAlarmServices; static;
    /// <summary>Baseline aktualisieren (#97) und Compilermeldungen aufnehmen (#530); Befehle über AScope.</summary>
    class function Baseline(const AScope: IAtlasModuleScope): TAtlasBaselineUpdateServices; static;
  end;

implementation

uses
  Atlas.ToolsApi.Editor.Buffer,
  Winapi.Windows,
  System.SysUtils,
  System.Types,
  System.UITypes,
  Vcl.Dialogs,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.LastMessages,
  Atlas.Plugin.Projects.Baseline,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Package,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Problems.Switches,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Elements,
  Atlas.ToolsApi.Problems.Controller,
  Atlas.ToolsApi.CodeEdits.WorkspaceEdit,
  Atlas.IDE.Rules.BulkFix.Contract,
  Atlas.IDE.Rules.BulkFix.Hosting.Dialog,
  Atlas.IDE.Rules.FalseAlarm.Contract,
  Atlas.IDE.Rules.FalseAlarm.Providers.Text,
  Atlas.IDE.Rules.FalseAlarm.Hosting.Actions,
  Atlas.IDE.Rules.FalseAlarm.Hosting.Dialog,
  Atlas.IDE.Rules.Shell.Settings;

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
function BulkFixConfirm(const APreview: IAtlasBulkFixPreview): Boolean;
begin
  Result := TAtlasBulkFixDialog.Execute(APreview);
end;

function BulkFixApply(const AEdit: TLspWorkspaceEdit; const AAction: string): string;
begin
  Result := TAtlasIdeWorkspaceEdit.Apply(AEdit,
    TAtlasUnopenedPolicies.FromSetting(TAtlasIdeSettings.Current.OpenForEdits), AAction).Error;
end;

{ Fehlalarm melden }

function FalseAlarmAsk(const AScope: IAtlasModuleScope): TAtlasFalseAlarmAsk;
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

function FalseAlarmEnabled: Boolean;
begin
  Result := TAtlasRulesShellSettings.Current.ProblemsReportFalseAlarm;
end;

function FalseAlarmTopFile: string;
begin
  Result := TAtlasEditorBuffer.TopFileName;
end;

function FalseAlarmVersion: string;
begin
  Result := TAtlasPluginVersion.cVersion;
end;

/// <summary>Seite für neue Issues; ist die Einstellung keine Webadresse, die Vorgabe.</summary>
function FalseAlarmReportUrl: string;
begin
  Result := TAtlasIdeSettings.Current.WelcomePageHelpReportUrl;
  if not TAtlasDiagnosticPackage.IsWebUrl(Result) then
  begin
    Result := TAtlasPluginSettings.cDefaultHelpReportUrl;
  end;
end;

/// <summary>Dialog mit Zwischenablage, Datei und Browser dieses Rechners.</summary>
procedure FalseAlarmShow(const ASession: TAtlasFalseAlarmSession);
var
  mActions: TAtlasFalseAlarmActions;
begin
  mActions := TAtlasFalseAlarmHostActions.Machine;
  TAtlasFalseAlarmDialog.Execute(ASession, mActions);
end;

{ Baseline }

function BaselineAsk(const AScope: IAtlasModuleScope): TAtlasBaselineAsk;
var
  mScope: IAtlasModuleScope;
begin
  mScope := AScope;
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunCommandAsync(mScope, TAtlasFeature.Menu, ACommand, AArgumentsJson, ATimeoutMs, ADone);
    end;
end;

function BaselineAskParallel(const AScope: IAtlasModuleScope): TAtlasBaselineAsk;
var
  mScope: IAtlasModuleScope;
begin
  mScope := AScope;
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunServerCommandAsync(mScope, TAtlasFeature.Menu, ACommand, AArgumentsJson,
        ATimeoutMs, ADone);
    end;
end;

function BaselineEnabled: Boolean;
begin
  Result := TAtlasRulesShellSettings.Current.BaselineUpdate;
end;

function BaselineProject: string;
begin
  Result := TAtlasIdeFiles.ActiveProjectFile;
end;

function BaselineServerReady: Boolean;
begin
  Result := TAtlasIdeHost.ActiveSession <> nil;
end;

procedure HostWarning(AText: string);
begin
  TAtlasIdeHost.Warning(AText);
end;

function BaselineConfirm(AText: string): Boolean;
begin
  Result := MessageDlg(AText, mtConfirmation, [mbYes, mbNo], 0) = mrYes;
end;

function BaselineMessages(const AProject: string; out AMessages: TArray<TAtlasCompilerMessage>): Boolean;
begin
  AMessages := nil;
  Result := TAtlasIdeLastBuildMessages.Current <> nil;
  if Result then
  begin
    AMessages := TAtlasIdeLastBuildMessages.Current.Baselinable(AProject);
  end;
end;

/// <summary>Neuer Stand der Baseline in die Projekt-Zusammenfassung (Projektverlauf #758).</summary>
procedure BaselineRecorded(const AProject: string; const AState: TAtlasBaselineState;
  const AUpdate: TAtlasBaselineUpdate);
begin
  if TAtlasIdeProjectSummaries.Current <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Palette,
      procedure
      begin
        TAtlasIdeProjectSummaries.Current.RecordBaseline(AProject, AState, AUpdate,
          TAtlasIdeProjectSummaries.StampUtc);
      end);
  end;
end;

/// <summary>Der Server schrieb außerhalb des Projektordners: nur der Stand im Projektordner.</summary>
procedure BaselineMeasured(const AProject: string; const AState: TAtlasBaselineState);
begin
  if TAtlasIdeProjectSummaries.Current <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Palette,
      procedure
      begin
        TAtlasIdeProjectSummaries.Current.RecordBaseline(AProject, AState, TAtlasIdeProjectSummaries.StampUtc);
      end);
  end;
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

class function TAtlasRulesServerServices.FalseAlarm(const AScope: IAtlasModuleScope): TAtlasFalseAlarmServices;
begin
  Result := Default(TAtlasFalseAlarmServices);
  Result.Ask := FalseAlarmAsk(AScope);
  Result.Message := HostMessage;
  Result.Show := FalseAlarmShow;
  Result.Text := TAtlasFalseAlarmReportText.Create;
  Result.TopFile := FalseAlarmTopFile;
  Result.Version := FalseAlarmVersion;
  Result.ReportUrl := FalseAlarmReportUrl;
  Result.Enabled := FalseAlarmEnabled;
end;

class function TAtlasRulesServerServices.Baseline(const AScope: IAtlasModuleScope): TAtlasBaselineUpdateServices;
begin
  Result := Default(TAtlasBaselineUpdateServices);
  Result.Enabled := BaselineEnabled;
  Result.ActiveProject := BaselineProject;
  Result.ServerReady := BaselineServerReady;
  Result.Ask := BaselineAsk(AScope);
  Result.AskParallel := BaselineAskParallel(AScope);
  Result.Message := HostMessage;
  Result.Warning := HostWarning;
  Result.Confirm := BaselineConfirm;
  Result.Messages := BaselineMessages;
  Result.Recorded := BaselineRecorded;
  Result.Measured := BaselineMeasured;
end;

end.
