/// <summary>Einstellungen zu Regeln und Ausgangsbestand, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Rules.Shell.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Regeln und Ausgangsbestand.</summary>
  TAtlasRulesShellValues = record
    /// <summary>Befehl „Baseline des Projekts aktualisieren“ (#97, Atlas.UpdateBaseline) in der Befehlspalette;
    /// aus = der Befehl und sein Tipp verschwinden. Die Baseline selbst wirkt weiter.</summary>
    BaselineUpdate: Boolean;
    /// <summary>„Fehlalarm melden …“ im Fenster Atlas-Prüfung und im Befund-Hover (#2604, problems.reportFalseAlarm).
    /// </summary>
    ProblemsReportFalseAlarm: Boolean;
    /// <summary>„Muster erkennen …“ auf der Seite Prüfregeln (#2614, ruleChecks.suppressionPatterns).</summary>
    RuleChecksSuppressionPatterns: Boolean;
    /// <summary>Fenster „Atlas-Baseline“ mit Abbauplan und Verlauf (#2606, ruleChecks.baselineView).</summary>
    RuleChecksBaselineView: Boolean;
    /// <summary>„Regel daraus …“ im Kontextmenü des Editors und in der Palette (#2609, rules.fromExample).</summary>
    RulesFromExample: Boolean;
    /// <summary>„Folgen prüfen …“ im Regel-Editor (#2602, rules.preview): Probelauf einer Regel vor dem Einschalten.
    /// </summary>
    RulesPreview: Boolean;
  end;

  /// <summary>Zugang zu TAtlasRulesShellValues.</summary>
  TAtlasRulesShellSettings = class(TAtlasModuleSettings<TAtlasRulesShellValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasRulesShellValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasRulesShellSettings }

class procedure TAtlasRulesShellSettings.Exchange(
  var AValues: TAtlasRulesShellValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BaselineUpdate', AValues.BaselineUpdate);
  AIo.Flag('ProblemsReportFalseAlarm', AValues.ProblemsReportFalseAlarm);
  AIo.Flag('RuleChecksSuppressionPatterns', AValues.RuleChecksSuppressionPatterns);
  AIo.Flag('RuleChecksBaselineView', AValues.RuleChecksBaselineView);
  AIo.Flag('RulesFromExample', AValues.RulesFromExample);
  AIo.Flag('RulesPreview', AValues.RulesPreview);
end;

end.
