/// <summary>Prüfregeln für den Host: Auswahl der Regeln, Läufe über ein Umfeld und Dateien neben einer Unit.</summary>
/// <remarks>
/// Schnittstellen, über die die Komposition des Servers die Regeln erreicht, ohne sie selbst zu kennen
/// (Shell.Composition.Rules). Syntaxbäume gehen als Handle hinein (TSyntaxTree.HandleOf).</remarks>
unit Rules.Contract.Checks;

interface

uses
  Atlas.Common.Checks.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Rules.Contract,
  Rules.Contract.CheckContext;

type
  /// <summary>Die eingebauten Prüfregeln und ihre Eigenschaften.</summary>
  IRuleSelection = interface
    ['{D2B7F0A4-61C9-4E35-A8D3-5F14C97E6B02}']
    /// <summary>Neue Instanzen aller eingebauten Regeln: Eine Regel darf Zustand halten, ohne dass Threads ihn
    /// teilen.</summary>
    function Builtin: TArray<IRule>;
    /// <summary>Regeln der Gruppe „Compiler vorab“ (#1024) aus ARules.</summary>
    function CompilerRules(const ARules: TArray<IRule>): TArray<IRule>;
    /// <summary>Reichweite der Regel ARuleId (#3957).</summary>
    function ReachOf(const ARuleId: string): TRuleReach;
    /// <summary>Eingebaute Regeln, die bei fehlenden uses-Units schweigen oder nur teilweise prüfen (#2993).</summary>
    function IndexDependent: TArray<TIndexDependentRule>;
  end;

  /// <summary>Läufe der Prüfregeln über das Umfeld einer Datei.</summary>
  IRuleChecks = interface
    ['{8E5A3C17-D94F-4B60-92E8-0A6BD1F7C543}']
    /// <summary>Treffer der Regeln aus AContext für AText (Baum ATree), ohne die Baseline abzuziehen; leer ohne
    /// Regeln.</summary>
    function Findings(const AContext: TRuleCheckContext; const AText: string;
      const ATree: IPascalSyntaxTree): TArray<TRuleFinding>;
    /// <summary>Wie Findings über den gemeinsamen Speicher der Treffer (AContext.Memo) und den Befund-Cache
    /// (AContext.Store).</summary>
    function SharedFindings(const AContext: TRuleCheckContext; const AText: string;
      const ATree: IPascalSyntaxTree): TArray<TRuleFinding>;
    /// <summary>Syntaxfehler aus ATree als Treffer der Regel syntax, mit Schweregrad aus ASettings.</summary>
    function SyntaxFindings(const ATree: IPascalSyntaxTree; const ASettings: TServerSettings): TArray<TRuleFinding>;
    /// <summary>Kennungen der Regeln aus AContext und der Syntaxprüfung, die für seine Datei nicht laufen.</summary>
    function OffRules(const AContext: TRuleCheckContext): TArray<string>;
    /// <summary>Als sicher markierte Korrektur zu AFinding in AAction (#182); False ohne.</summary>
    function SafeFix(const AFinding: TRuleFinding; out AAction: TCodeAction): Boolean;
  end;

  /// <summary>Dateien neben einer Unit, wie die Prüfregeln sie auf der Platte sehen.</summary>
  IRuleFolderFiles = interface
    ['{47C1E96B-2F08-4D7A-B5E3-9D60A8F2C71E}']
    /// <summary>AFileName, wenn es die Datei gibt; sonst die Datei im selben Ordner, deren Name sich nur in der
    /// Groß-/Kleinschreibung unterscheidet; sonst AFileName unverändert.</summary>
    function OnDisk(const AFileName: string): string;
    /// <summary>Setzt in AContext die Zugriffe auf Dateien und Ordner neben AContext.FileName (ReadFile, FileExists,
    /// FolderExists, ListUnits).</summary>
    procedure Attach(var AContext: TRuleCheckContext);
  end;

implementation

end.
