/// <summary>Die eingebauten Prüfregeln für --check und --fix.</summary>
/// <remarks>
/// Rules.Providers.LinterChecks setzt den Vertrag um; Shell.Composition.LinterRules bildet ihn auf Core.Linter ab.
/// </remarks>
unit Rules.Contract.Linter;

interface

uses
  Atlas.Common.Checks.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Pascal.Contract;

type
  /// <summary>Prüft AText (Datei ARelativePath) mit Projekt und Symbolen; AScopes für die Baseline.</summary>
  TRuleLinterCheck = reference to function(const ASettings: TServerSettings; const ARelativePath, AText: string;
    const AProject: TCheckProject; const ASource: TPascalSource; out AScopes: TFindingScopes): TArray<TRuleFinding>;

  /// <summary>Prüfungen der Kommandozeile mit den eingebauten Regeln.</summary>
  IRuleLinterChecks = interface
    ['{F36A8D05-7E2B-4C91-A4F7-18D5B0E9632C}']
    /// <summary>Prüfung mit allen Regeln.</summary>
    function CheckAll: TRuleLinterCheck;
    /// <summary>Prüfung nur mit den Regeln ab der Reichweite AReach (Befund-Cache, #3957); liefert nur deren Befunde,
    /// wie CheckAll sie liefert.</summary>
    function CheckFrom(AReach: TRuleReach): TRuleLinterCheck;
    /// <summary>Prüfung für die Durchgänge von --fix mit den Kennungen AFixRules ("all" bzw. eine Kennung, die nur im
    /// Checker oder in der Engine entsteht: alle).</summary>
    function FixCheck(const AFixRules: TArray<string>): TRuleLinterCheck;
    /// <summary>Kennungen (klein) der Regeln mit sicherer Korrektur im Katalog.</summary>
    function SafeFixRules: TArray<string>;
    /// <summary>Beschreibung aller Regeln: syntax, Sprachstand, die eingebauten und mit AWithIndex die gespeicherten
    /// Abfragen mit failIfAny aus ASettings (#1351).</summary>
    function RuleInfos(const ASettings: TServerSettings; AWithIndex: Boolean): TArray<TFindingRuleInfo>;
  end;

implementation

end.
