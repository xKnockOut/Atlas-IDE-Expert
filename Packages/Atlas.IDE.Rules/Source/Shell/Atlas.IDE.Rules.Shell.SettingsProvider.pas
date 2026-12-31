/// <summary>Abschnitt „Prüfregeln“ im Optionsdialog, IDE-Teil des Moduls Prüfregeln.</summary>
/// <remarks>
/// Abschnitt „Prüfregeln“ im Optionsdialog, IDE-Teil des Moduls Prüfregeln
/// (#1755; vorher Atlas.IDE.Base.Settings.Hosting.PageOptions und Atlas.IDE.Base.Settings.Hosting.SubPages
/// in Base). TAtlasIdeRulesSettings legt je Optionsseite ein TAtlasRulesChecksSection mit den Haken dazu an; die
/// Composition des Moduls meldet das über TAtlasSettingsSectionSource an. Die Wege zu den
/// Regeln öffnen die Dialoge der Einstellungsdateien (TAtlasProjectSettings von
/// Base), Baseline und Unterdrückungen laufen über TAtlasRulesServices.Maintenance.</remarks>
unit Atlas.IDE.Rules.Shell.SettingsProvider;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Rules.FalseAlarm.Adapters.Reporter;

type
  TAtlasIdeRulesSettings = class
  public
    /// <summary>Legt einen neuen Abschnitt „Prüfregeln“ an. AFalseAlarm: die Dienste von „Fehlalarm melden …“;
    /// „Muster erkennen …“ (#2614) nutzt sie für „Muster als Fehlalarm melden“. AOpenBaselineView öffnet die Ansicht
    /// „Baseline“ (#2606); die Shell reicht sie herein.</summary>
    class function NewSection(const AFalseAlarm: TAtlasFalseAlarmServices;
      const AOpenBaselineView: TProc): IAtlasSettingsSection; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Settings.Hosting.Project,
  Atlas.IDE.Rules.Patterns.Contract,
  Atlas.IDE.Rules.Patterns.Providers.Runner,
  Atlas.IDE.Rules.Shell.PatternServices,
  Atlas.IDE.Rules.Shell.Services,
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
  Result := TAtlasRulesServices.Maintenance.BaselineText;
end;

function BaselineUpdate: string;
begin
  Result := TAtlasRulesServices.Maintenance.UpdateBaseline;
end;

function BaselineDelete: string;
begin
  Result := TAtlasRulesServices.Maintenance.DeleteBaseline;
end;

function Suppressions: TArray<string>;
begin
  Result := TAtlasRulesServices.Maintenance.Suppressions;
end;

{ TAtlasIdeRulesSettings }

class function TAtlasIdeRulesSettings.NewSection(const AFalseAlarm: TAtlasFalseAlarmServices;
  const AOpenBaselineView: TProc): IAtlasSettingsSection;
var
  mSection: TAtlasRulesChecksSection;
  mHooks: TAtlasRulesChecksHooks;
  mPatterns: TAtlasPatternServices;
  mRunner: IAtlasPatternRunner;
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
  mPatterns := TAtlasRulesPatternServices.Services(AFalseAlarm);
  mRunner := TAtlasPatternRunner.Create;
  if mRunner.CanRun(mPatterns) then
  begin
    mHooks.Patterns :=
      procedure
      begin
        TAtlasGuard.Run(TAtlasFeature.Settings,
          procedure
          begin
            mRunner.Run(mPatterns);
          end);
      end;
  end;
  // Der Knopf gilt nur mit eingeschalteter Funktion (ruleChecks.baselineView).
  if TAtlasRulesShellSettings.Current.RuleChecksBaselineView then
  begin
    mHooks.BaselineView := AOpenBaselineView;
  end;
  mSection.Hooks := mHooks;
end;

end.
