/// <summary>Dienste von Base für die Features des Moduls Prüfregeln als Records aus Methodenreferenzen.</summary>
/// <remarks>
/// Dienste von Base für die Features des Moduls Prüfregeln (#3093): Die Features sehen von Base nur die Verträge
/// (Atlas.IDE.Base.Foundation.*) und Framework; was sie darüber hinaus an Einstellungsdateien, Meldungen und
/// Werkzeugen brauchen, setzt diese Unit als Records aus Methodenreferenzen zusammen. Dienste mit Befehlen an den
/// Server stehen in Atlas.IDE.Rules.Shell.ServerServices.</remarks>
unit Atlas.IDE.Rules.Shell.Services;

interface

uses
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Rules.Baseline.Maintenance,
  Atlas.IDE.Rules.RuleEditor.Hosting.FindingActions,
  Atlas.IDE.Rules.Patterns.Apply,
  Atlas.IDE.Rules.CustomRule.Command,
  Atlas.IDE.Rules.RuleFromExample.Contract;

type
  TAtlasRulesServices = class
  public
    /// <summary>Baseline und Unterdrückungen auf der Seite Prüfregeln (#97, #147).</summary>
    class function Maintenance: TAtlasBaselineMaintenanceServices; static;
    /// <summary>Dienste der Wartung beim Anmelden einsetzen und beim Abmelden wieder lösen.</summary>
    class procedure UseMaintenance; static;
    /// <summary>Dienste der Wartung der Baseline zurücknehmen.</summary>
    class procedure ReleaseMaintenance; static;
    /// <summary>Regel einstellen, unterdrücken und abschalten am Befund (#1755).</summary>
    class function RuleActions: TAtlasRuleActionServices; static;
    /// <summary>„Übernehmen“ im Dialog „Muster in Unterdrückungen“ (#2614).</summary>
    class function PatternApply: TAtlasPatternApplyServices; static;
    /// <summary>Assistent „Eigene Prüfregel“ (#1821).</summary>
    class function CustomRule: TAtlasCustomRuleServices; static;
    /// <summary>„Regel daraus …“ (#2609) ohne die Teile mit Befehlen an den Server (Ask, NewRun, Show), die
    /// Atlas.IDE.Rules.Shell.ServerServices ergänzt.</summary>
    class function RuleFromExample: TAtlasRuleFromExampleServices; static;
    /// <summary>Änderungen am Code von Base; nil, solange Base sie nicht anbietet.</summary>
    class function CodeEdits: IAtlasCodeEdits; static;
    /// <summary>Regel-Vorschau „Folgen prüfen“ (#2602) für den Regel-Editor bereitstellen; Befehle über AScope.
    /// </summary>
    class procedure InstallRulePreview(const AScope: IAtlasModuleScope); static;
    /// <summary>Regel-Vorschau zurücknehmen (beim Abmelden des Moduls).</summary>
    class procedure UninstallRulePreview; static;
    /// <summary>„Regel daraus …“ (#2609) für Kontextmenü und Palette bereitstellen; Befehle über AScope.</summary>
    class procedure InstallRuleFromExample(const AScope: IAtlasModuleScope); static;
    /// <summary>„Regel daraus …“ zurücknehmen (beim Abmelden des Moduls).</summary>
    class procedure UninstallRuleFromExample; static;
    /// <summary>„Fehlalarm melden …“ (#2604) für Base, mit den Diensten dieses Moduls (Befehle über AScope).</summary>
    class function FalseAlarmReporter(const AScope: IAtlasModuleScope): IAtlasFalseAlarmReporter; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Settings.JsonText,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Settings.Hosting.Project,
  Atlas.IDE.Base.Settings.Hosting.ServerActions,
  Atlas.IDE.Base.Settings.Hosting.ServerTool,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Rules.FalseAlarm.Adapters.Reporter,
  Atlas.IDE.Rules.Shell.RulePreviewServices,
  Atlas.IDE.Rules.Shell.ServerServices,
  Atlas.IDE.Rules.CustomRule.Layer;

/// <summary>Wert von "rules" aus ARoot als JSON-Text; '' ohne.</summary>
function RulesJsonOf(ARoot: TJSONObject): string;
var
  mRules: TJSONValue;
begin
  Result := '';
  if ARoot <> nil then
  begin
    mRules := ARoot.GetValue('rules');
    if mRules <> nil then
    begin
      Result := mRules.ToJSON;
    end;
  end;
end;

{ Einstellungsdateien }

function ProjectFile: string;
begin
  Result := TAtlasProjectSettings.SettingsFile;
end;

function ProjectRules: string;
var
  mRoot: TJSONObject;
begin
  mRoot := TAtlasProjectSettings.ReadProject;
  try
    Result := RulesJsonOf(mRoot);
  finally
    mRoot.Free;
  end;
end;

function WriteProject(const APath, AJson: string): Boolean;
begin
  Result := TAtlasProjectSettings.WriteValue(APath, AJson);
end;

/// <summary>Globale Datei, wenn sie sich lesen lässt; sonst ''.</summary>
function GlobalFile: string;
var
  mContent: TAtlasTextFileContent;
begin
  Result := TAtlasIdeSettings.GlobalFile;
  if (Result <> '') and not TAtlasIdeSettings.LoadGlobal(mContent) then
  begin
    Result := '';
  end;
end;

function GlobalRules: string;
var
  mContent: TAtlasTextFileContent;
  mRoot: TJSONObject;
begin
  Result := '';
  if not TAtlasIdeSettings.LoadGlobal(mContent) then
  begin
    Exit;
  end;
  mRoot := TAtlasJsonText.Parse(mContent.Text);
  try
    Result := RulesJsonOf(mRoot);
  finally
    mRoot.Free;
  end;
end;

/// <summary>Nur dieser Wert ändert sich; Kommentare und alle anderen Schlüssel bleiben.</summary>
function WriteGlobal(const APath, AJson: string): Boolean;
var
  mContent: TAtlasTextFileContent;
begin
  Result := TAtlasIdeSettings.LoadGlobal(mContent);
  if Result then
  begin
    TAtlasIdeSettings.SaveGlobal(mContent, TAtlasJsonText.SetValue(mContent.Text, APath, AJson));
  end;
end;

procedure ShowRule(ARule: string);
begin
  TAtlasProjectSettings.ShowRule(ARule);
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

function ProblemFixes: IAtlasProblemFixes;
var
  mFixes: IAtlasProblemFixes;
begin
  mFixes := nil;
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasProblemFixes, mFixes) then
  begin
    mFixes := nil;
  end;
  Result := mFixes;
end;

function CurrentProject: string;
begin
  Result := TAtlasIdeFiles.ActiveProjectFile;
end;

function ActiveUnit: string;
begin
  Result := TAtlasEditorBuffer.ActiveUnitName;
end;

/// <summary>Muster für den Namensraum der Unit im Editor (Demo.UI.Kunden → Demo.UI.*; '*' ohne Unit).</summary>
function ActiveNamespace: string;
begin
  Result := TAtlasCustomLayer.LayerFrom(ActiveUnit);
end;

/// <summary>Stelle des Cursors im aktiven Editor; False ohne Editor.</summary>
function ActiveCaret(out AFileName: string; out ALine, ACharacter: Integer): Boolean;
var
  mEditor: IAtlasActiveEditor;
  mCaret: TAtlasActiveEditorPos;
begin
  AFileName := '';
  ALine := 0;
  ACharacter := 0;
  mEditor := TAtlasIdeHost.ActiveEditor;
  Result := mEditor <> nil;
  if not Result then
  begin
    Exit;
  end;
  mCaret := mEditor.Caret;
  Result := mCaret.Present;
  if Result then
  begin
    AFileName := mCaret.FileName;
    ALine := mCaret.Line;
    ACharacter := mCaret.Character;
  end;
end;

{ Wartung der Baseline }

function RunTool(const AArguments: string; out AOutput: string): string;
begin
  Result := TAtlasIdeServerActions.RunTool(AArguments, TAtlasServerTool.cCheckTimeoutMs, AOutput);
end;

{ TAtlasRulesServices }

class function TAtlasRulesServices.Maintenance: TAtlasBaselineMaintenanceServices;
begin
  Result := Default(TAtlasBaselineMaintenanceServices);
  Result.SettingsFile := ProjectFile;
  Result.CurrentProject := CurrentProject;
  Result.RunTool := RunTool;
end;

class procedure TAtlasRulesServices.UseMaintenance;
begin
  TAtlasIdeRulesMaintenance.Use(Maintenance);
end;

class procedure TAtlasRulesServices.ReleaseMaintenance;
begin
  TAtlasIdeRulesMaintenance.Use(Default(TAtlasBaselineMaintenanceServices));
end;

class function TAtlasRulesServices.RuleActions: TAtlasRuleActionServices;
begin
  Result := Default(TAtlasRuleActionServices);
  Result.ProjectFile := ProjectFile;
  Result.ProjectRules := ProjectRules;
  Result.WriteProject := WriteProject;
  Result.GlobalFile := GlobalFile;
  Result.GlobalRules := GlobalRules;
  Result.WriteGlobal := WriteGlobal;
  Result.ShowRule := ShowRule;
  Result.ProblemFixes := ProblemFixes;
  Result.Message := HostMessage;
end;

class function TAtlasRulesServices.PatternApply: TAtlasPatternApplyServices;
begin
  Result := Default(TAtlasPatternApplyServices);
  Result.ProjectFile := ProjectFile;
  Result.ProjectRules := ProjectRules;
  Result.WriteProject := WriteProject;
end;

class function TAtlasRulesServices.CustomRule: TAtlasCustomRuleServices;
begin
  Result := Default(TAtlasCustomRuleServices);
  Result.SettingsFile := ProjectFile;
  Result.ProjectRules := ProjectRules;
  Result.ActiveUnit := ActiveUnit;
  Result.Write := WriteProject;
  Result.ShowRule := ShowRule;
  Result.Message := HostMessage;
end;

class function TAtlasRulesServices.RuleFromExample: TAtlasRuleFromExampleServices;
begin
  Result := Default(TAtlasRuleFromExampleServices);
  Result.Caret := ActiveCaret;
  Result.ActiveNamespace := ActiveNamespace;
  Result.ProjectFile := ProjectFile;
  Result.ProjectRules := ProjectRules;
  Result.WriteProject := WriteProject;
  Result.GlobalFile := GlobalFile;
  Result.GlobalRules := GlobalRules;
  Result.WriteGlobal := WriteGlobal;
  Result.ShowRule := ShowRule;
  Result.Message := HostMessage;
end;

class function TAtlasRulesServices.CodeEdits: IAtlasCodeEdits;
var
  mEdits: IAtlasCodeEdits;
begin
  mEdits := nil;
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasCodeEdits, mEdits) then
  begin
    mEdits := nil;
  end;
  Result := mEdits;
end;

class procedure TAtlasRulesServices.InstallRulePreview(const AScope: IAtlasModuleScope);
begin
  TAtlasRulePreviewWiring.Install(AScope);
end;

class procedure TAtlasRulesServices.UninstallRulePreview;
begin
  TAtlasRulePreviewWiring.Uninstall;
end;

class procedure TAtlasRulesServices.InstallRuleFromExample(const AScope: IAtlasModuleScope);
begin
  TAtlasRuleExampleWiring.Install(AScope, RuleFromExample);
end;

class procedure TAtlasRulesServices.UninstallRuleFromExample;
begin
  TAtlasRuleExampleWiring.Uninstall;
end;

class function TAtlasRulesServices.FalseAlarmReporter(const AScope: IAtlasModuleScope): IAtlasFalseAlarmReporter;
begin
  Result := TAtlasIdeFalseAlarm.Create(TAtlasRulesServerServices.FalseAlarm(AScope));
end;

end.
