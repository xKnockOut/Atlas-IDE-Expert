unit Atlas.IDE.Rules.Shell.ServerServices;

// Dienste von Base mit Befehlen an den Server für die Features des Moduls Prüfregeln (#3093): Marke „Wer gibt das
// frei?“ (#1877), Sammelkorrektur (#1352), „Fehlalarm melden …“ (#2604) und „Muster erkennen …“ (#2614). Befehle sind
// an den Scope des Moduls gebunden: Antworten kommen im Hauptthread und nur, solange das Modul angemeldet ist
// (Regel 3).

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Rules.Ownership.Hosting.Hints,
  Atlas.IDE.Rules.BulkFix.Adapters.Fixer,
  Atlas.IDE.Rules.FalseAlarm.Adapters.Reporter,
  Atlas.IDE.Rules.Patterns.Adapters.Runner;

type
  TAtlasRulesServerServices = class
  public
    /// <summary>Marke „Wer gibt das frei?“ (#1877); Befehle über AScope.</summary>
    class function Ownership(const AScope: IAtlasModuleScope): TAtlasOwnershipServices; static;
    /// <summary>Sammelkorrektur (#1352); Befehle über AScope.</summary>
    class function BulkFix(const AScope: IAtlasModuleScope): TAtlasBulkFixServices; static;
    /// <summary>„Fehlalarm melden …“ (#2604); Befehle über AScope.</summary>
    class function FalseAlarm(const AScope: IAtlasModuleScope): TAtlasFalseAlarmServices; static;
    /// <summary>„Muster erkennen …“ (#2614): Auswertung über AtlasServer, Dialog mit Übernehmen, Zwischenablage und
    /// „Muster als Fehlalarm melden“.</summary>
    class function Patterns: TAtlasPatternServices; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.SysUtils,
  System.Types,
  System.IOUtils,
  Vcl.Clipbrd,
  Vcl.Dialogs,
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
  Atlas.IDE.Base.Platform.Elements,
  Atlas.IDE.Base.Platform.Problems.Controller,
  Atlas.IDE.Base.Platform.WorkspaceEdit,
  Atlas.IDE.Rules.BulkFix.Contract,
  Atlas.IDE.Rules.BulkFix.Preview,
  Atlas.IDE.Rules.BulkFix.Providers.Preview,
  Atlas.IDE.Rules.BulkFix.Hosting.Dialog,
  Atlas.IDE.Rules.FalseAlarm.Contract,
  Atlas.IDE.Rules.FalseAlarm.Report,
  Atlas.IDE.Rules.FalseAlarm.Hosting.Dialog,
  Atlas.IDE.Rules.Baseline.Maintenance,
  Atlas.IDE.Rules.RuleEditor.Providers.Table,
  Atlas.IDE.Rules.Patterns.Contract,
  Atlas.IDE.Rules.Patterns.Report,
  Atlas.IDE.Rules.Patterns.Adapters.Apply,
  Atlas.IDE.Rules.Patterns.Hosting.Dialog,
  Atlas.IDE.Rules.Shell.Services;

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
  Result := TAtlasIdeSettings.Current.ProblemsReportFalseAlarm;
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

procedure FalseAlarmCopy(AText: string);
begin
  Clipboard.AsText := AText;
end;

procedure FalseAlarmOpen(AUrl: string);
begin
  // Nur Webadressen; der Dialog hat sie schon geprüft.
  if TAtlasDiagnosticPackage.IsWebUrl(AUrl) then
  begin
    ShellExecute(0, 'open', PChar(AUrl), nil, nil, SW_SHOWNORMAL);
  end;
end;

/// <summary>Text in eine Datei nach Wahl des Nutzers (UTF-8 ohne BOM); der Pfad, '' ohne Wahl.</summary>
function FalseAlarmSave(AName, AText: string): string;
var
  mDialog: TSaveDialog;
begin
  Result := '';
  mDialog := TSaveDialog.Create(nil);
  try
    mDialog.FileName := AName;
    mDialog.DefaultExt := 'md';
    mDialog.Filter := 'Markdown|*.md';
    mDialog.Options := [ofOverwritePrompt, ofPathMustExist, ofHideReadOnly];
    if mDialog.Execute then
    begin
      TFile.WriteAllBytes(mDialog.FileName, TEncoding.UTF8.GetBytes(AText));
      Result := mDialog.FileName;
    end;
  finally
    mDialog.Free;
  end;
end;

/// <summary>Dialog mit Zwischenablage, Datei und Browser dieses Rechners.</summary>
procedure FalseAlarmShow(const ASession: TAtlasFalseAlarmSession);
var
  mActions: TAtlasFalseAlarmActions;
begin
  mActions := Default(TAtlasFalseAlarmActions);
  mActions.CopyText := FalseAlarmCopy;
  mActions.SaveText := FalseAlarmSave;
  mActions.OpenUrl := FalseAlarmOpen;
  TAtlasFalseAlarmDialog.Execute(ASession, mActions);
end;

{ Muster erkennen }

function PatternsEnabled: Boolean;
begin
  Result := TAtlasIdeSettings.Current.RuleChecksSuppressionPatterns;
end;

function PatternsFetch(out AAnswer: string): string;
begin
  Result := TAtlasIdeRulesMaintenance.Patterns(AAnswer);
end;

/// <summary>„Muster als Fehlalarm melden“: der Dialog aus #2604 ohne Fall, mit den Merkmalen der Gruppe als Grund.
/// </summary>
procedure PatternsReportFalseAlarm(AGroup: TAtlasPatternGroup);
var
  mSession: TAtlasFalseAlarmSession;
begin
  mSession := Default(TAtlasFalseAlarmSession);
  mSession.Rule := AGroup.Rule;
  mSession.Version := FalseAlarmVersion;
  mSession.ReportUrl := FalseAlarmReportUrl;
  mSession.Text := TAtlasFalseAlarmReportText.Create;
  mSession.Pattern := True;
  mSession.Reason := TAtlasPatternReport.ReasonText(AGroup);
  FalseAlarmShow(mSession);
end;

/// <summary>Dialog mit Übernehmen (atlas.json des Projekts), Zwischenablage und Melden dieses Rechners.</summary>
procedure PatternsShow(const ASession: TAtlasPatternSession);
var
  mActions: TAtlasPatternActions;
begin
  mActions := Default(TAtlasPatternActions);
  mActions.Apply := TAtlasIdePatternApply.Action(TAtlasRuleTableProvider.Create as IAtlasRuleTable,
    TAtlasRulesServices.PatternApply);
  mActions.CopyText := FalseAlarmCopy;
  // „Muster als Fehlalarm melden“ gibt es nur, wo auch „Fehlalarm melden …“ eingeschaltet ist.
  if FalseAlarmEnabled then
  begin
    mActions.ReportFalseAlarm := PatternsReportFalseAlarm;
  end;
  TAtlasPatternDialog.Execute(ASession, mActions);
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
  Result.TopFile := FalseAlarmTopFile;
  Result.Version := FalseAlarmVersion;
  Result.ReportUrl := FalseAlarmReportUrl;
  Result.Enabled := FalseAlarmEnabled;
end;

class function TAtlasRulesServerServices.Patterns: TAtlasPatternServices;
begin
  Result := Default(TAtlasPatternServices);
  Result.Fetch := PatternsFetch;
  Result.Message := HostMessage;
  Result.Show := PatternsShow;
  Result.Enabled := PatternsEnabled;
end;

end.
