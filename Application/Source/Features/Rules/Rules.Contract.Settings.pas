/// <summary>Was der Host aus den Einstellungen einzelner Prüfregeln braucht.</summary>
/// <remarks>
/// Optionen einer Regel gelten auch außerhalb der Prüfung: Präfixe für neue Namen, die Kopfvorlage, zu behaltende
/// uses, Formatroutinen. Den Schlüssel der Regel und das Lesen ihrer Optionen kennt nur Rules.</remarks>
unit Rules.Contract.Settings;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Rules.Contract,
  Rules.Contract.DfmProperties;

type
  /// <summary>Einstellungen der Prüfregeln für andere Funktionen des Servers.</summary>
  IRuleSettings = interface
    ['{B90D4E72-5A1C-4F86-8C2B-E7360F9D15A8}']
    /// <summary>Prüft die Sitzung der IDE Regeln (ruleChecks.enabled, #1454)?</summary>
    function LiveChecksEnabled(const ASettings: TServerSettings): Boolean;
    /// <summary>Präfixe für Namen, die Korrekturen und Refactorings neu bilden: die der Namensregel, wenn sie für die
    /// Datei aus AContext (Pfad, Unit, Vorgaben der Projektdatei) läuft, sonst keine.</summary>
    function NewNames(const ASettings: TServerSettings; const AContext: TRuleContext): TPascalNamePrefixes;
    /// <summary>Präfixe der Namensregel (naming-prefix) für die Datei aus AContext, auch wenn die Regel aus ist.
    /// </summary>
    function NamingPrefixes(const ASettings: TServerSettings; const AContext: TRuleContext): TPascalNamePrefixes;
    /// <summary>Vorlage des Dateikopfs aus der Regel file-header (#56); '' ohne.</summary>
    function HeaderTemplate(const ASettings: TServerSettings): string;
    /// <summary>Units, die unused-uses nie meldet: usesKeep und die Option keep der Regel (#1135).</summary>
    function UsesKeep(const ASettings: TServerSettings): TArray<string>;
    /// <summary>Eigene Formatroutinen aus der Option formatMethods der Regel format-args; auch leere Einträge.
    /// </summary>
    function FormatMethods(const ASettings: TServerSettings): TArray<string>;
    /// <summary>Eigenschaftsregeln für Formulardateien (dfmPropertyRules, #309).</summary>
    function DfmPropertyRules(const ASettings: TServerSettings): TArray<TDfmPropertyRule>;
    /// <summary>Fehler in den Eigenschaftsregeln ARules, die nur mit den Klassen aus AIndex zu erkennen sind;
    /// AReadFile liest die Quelltexte.</summary>
    function DfmPropertyIssues(const ARules: TArray<TDfmPropertyRule>; const AIndex: ISymbolIndex;
      const AReadFile: TRuleFileReader): TArray<TConfigurationIssue>;
  end;

implementation

end.
