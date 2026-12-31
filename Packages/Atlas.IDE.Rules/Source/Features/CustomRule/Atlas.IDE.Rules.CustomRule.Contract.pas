/// <summary>Verträge für den Assistenten „Eigene Prüfregel“ im Modul Prüfregeln.</summary>
/// <remarks>
/// Assistent „Eigene Prüfregel“ (#1821): was der Befehl von der IDE braucht und was er der Shell anbietet. Umgesetzt in
/// Atlas.IDE.Rules.CustomRule.Providers.Command.</remarks>
unit Atlas.IDE.Rules.CustomRule.Contract;

interface

uses
  System.SysUtils;

type
  /// <summary>Wert APath der Projektdatei auf AJson setzen; False, wenn das nicht ging.</summary>
  TAtlasCustomRuleWrite = reference to function(const APath, AJson: string): Boolean;

  TAtlasCustomRuleServices = record
    /// <summary>Projektdatei (.atlas); '' ohne Projekt.</summary>
    SettingsFile: TFunc<string>;
    /// <summary>Wert von "rules" der Projektdatei als JSON-Text; '' ohne.</summary>
    ProjectRules: TFunc<string>;
    /// <summary>Name der Unit im Editor; '' ohne.</summary>
    ActiveUnit: TFunc<string>;
    Write: TAtlasCustomRuleWrite;
    /// <summary>Regel-Editor bei der Regel öffnen.</summary>
    ShowRule: TProc<string>;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

  /// <summary>Eigene Prüfregeln: neue Schicht für den Namensraum einer Unit.</summary>
  IAtlasCustomRuleCommand = interface
    ['{9718685D-18C4-471F-AD9C-52AAB3D397E4}']
    /// <summary>Neue Schicht in forbidden-uses der Projektdatei, dann den Regel-Editor bei der Regel öffnen.
    /// </summary>
    procedure Run(const AServices: TAtlasCustomRuleServices);
    /// <summary>Muster für den Namensraum von AUnitName (Kunden.Logik.Engine → Kunden.Logik.*); ohne Punkt der Name
    /// selbst, ohne Unit '*'.</summary>
    function NamespaceOf(const AUnitName: string): string;
  end;

implementation

end.
