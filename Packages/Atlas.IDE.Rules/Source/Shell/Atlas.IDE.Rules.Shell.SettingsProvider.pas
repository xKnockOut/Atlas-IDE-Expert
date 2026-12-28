/// <summary>Abschnitt „Prüfregeln“ im Optionsdialog, IDE-Teil des Moduls Prüfregeln.</summary>
/// <remarks>
/// Abschnitt „Prüfregeln“ im Optionsdialog, IDE-Teil des Moduls Prüfregeln
/// (#1755; vorher Atlas.IDE.Base.Settings.Hosting.PageOptions und Atlas.IDE.Base.Settings.Hosting.SubPages
/// in Base). TAtlasIdeRulesSettings ist der IAtlasSettingsSectionProvider, den
/// die Composition des Moduls über seinen Scope anmeldet: Für jede Optionsseite
/// entsteht ein TAtlasRulesChecksSection mit den Haken dazu. Die Wege zu den
/// Regeln öffnen die Dialoge der Einstellungsdateien (TAtlasProjectSettings von
/// Base), Baseline und Unterdrückungen laufen über TAtlasIdeRulesMaintenance.</remarks>
unit Atlas.IDE.Rules.Shell.SettingsProvider;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Rules.FalseAlarm.Adapters.Reporter;

type
  TAtlasIdeRulesSettings = class(TInterfacedObject, IAtlasSettingsSectionProvider)
  private
    FFalseAlarm: TAtlasFalseAlarmServices;
    FOpenBaselineView: TProc;
  public
    /// <summary>AFalseAlarm: die Dienste von „Fehlalarm melden …“; „Muster erkennen …“ (#2614) nutzt sie für „Muster
    /// als Fehlalarm melden“. AOpenBaselineView öffnet die Ansicht „Baseline“ (#2606); die Shell reicht sie herein.
    /// </summary>
    constructor Create(const AFalseAlarm: TAtlasFalseAlarmServices; const AOpenBaselineView: TProc);
    destructor Destroy; override;
    /// <inheritdoc/>
    function CreateSection: IAtlasSettingsSection;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Settings.Hosting.Project,
  Atlas.IDE.Rules.Baseline.Maintenance,
  Atlas.IDE.Rules.Patterns.Runner,
  Atlas.IDE.Rules.Shell.PatternServices,
  Atlas.IDE.Rules.Shell.Settings,
  Atlas.IDE.Rules.Shell.SettingsSection;

procedure OpenProject;
begin
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      TAtlasProjectSettings.Execute;
    end);
end;

procedure OpenGlobal;
begin
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      TAtlasProjectSettings.ExecuteGlobal;
    end);
end;

function BaselineInfo: string;
begin
  Result := TAtlasIdeRulesMaintenance.BaselineText;
end;

function BaselineUpdate: string;
begin
  Result := TAtlasIdeRulesMaintenance.UpdateBaseline;
end;

function BaselineDelete: string;
begin
  Result := TAtlasIdeRulesMaintenance.DeleteBaseline;
end;

function Suppressions: TArray<string>;
begin
  Result := TAtlasIdeRulesMaintenance.Suppressions;
end;

{ TAtlasIdeRulesSettings }

constructor TAtlasIdeRulesSettings.Create(const AFalseAlarm: TAtlasFalseAlarmServices;
  const AOpenBaselineView: TProc);
begin
  inherited Create;
  FFalseAlarm := AFalseAlarm;
  FOpenBaselineView := AOpenBaselineView;
end;

destructor TAtlasIdeRulesSettings.Destroy;
begin
  FFalseAlarm := Default(TAtlasFalseAlarmServices);
  FOpenBaselineView := nil;
  inherited Destroy;
end;

function TAtlasIdeRulesSettings.CreateSection: IAtlasSettingsSection;
var
  mSection: TAtlasRulesChecksSection;
  mHooks: TAtlasRulesChecksHooks;
  mPatterns: TAtlasPatternServices;
begin
  mSection := TAtlasRulesChecksSection.Create;
  Result := mSection;
  mHooks := Default(TAtlasRulesChecksHooks);
  mHooks.OpenProject := OpenProject;
  mHooks.OpenGlobal := OpenGlobal;
  mHooks.BaselineInfo := BaselineInfo;
  mHooks.BaselineUpdate := BaselineUpdate;
  mHooks.BaselineDelete := BaselineDelete;
  mHooks.Suppressions := Suppressions;
  // Der Knopf gilt nur mit eingeschalteter Funktion (ruleChecks.suppressionPatterns).
  mPatterns := TAtlasRulesPatternServices.Services(FFalseAlarm);
  if TAtlasIdePatterns.CanRun(mPatterns) then
  begin
    mHooks.Patterns :=
      procedure
      begin
        TAtlasGuard.Run(TAtlasFeature.Settings,
          procedure
          begin
            TAtlasIdePatterns.Run(mPatterns);
          end);
      end;
  end;
  // Der Knopf gilt nur mit eingeschalteter Funktion (ruleChecks.baselineView).
  if TAtlasRulesShellSettings.Current.RuleChecksBaselineView then
  begin
    mHooks.BaselineView := FOpenBaselineView;
  end;
  mSection.Hooks := mHooks;
end;

end.
