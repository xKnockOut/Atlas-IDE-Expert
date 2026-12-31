/// <summary>Anbieter der Prüfregeln, die der Server selbst braucht (Auswahl, Läufe, Einstellungen, Katalog).</summary>
/// <remarks>
/// Host-Rolle Shell: legt die Anbieter von Rules an. Sie haben keinen eigenen Zustand (TRuleLinterChecks hält nur die
/// Regeln seines Laufs), jeder Aufruf liefert deshalb eine neue Instanz.</remarks>
unit Shell.Composition.Rules;

interface

uses
  Rules.Contract.Api,
  Rules.Contract.Checks,
  Rules.Contract.Instructions,
  Rules.Contract.Linter,
  Rules.Contract.Settings,
  Atlas.Common.Compiler.Explain;

type
  /// <summary>Anbieter der Prüfregeln für die Komposition.</summary>
  TShellRules = record
  public
    /// <summary>Die eingebauten Regeln und ihre Eigenschaften.</summary>
    class function Selection: IRuleSelection; static;
    /// <summary>Läufe der Regeln über das Umfeld einer Datei.</summary>
    class function Checks: IRuleChecks; static;
    /// <summary>Dateien neben einer Unit.</summary>
    class function FolderFiles: IRuleFolderFiles; static;
    /// <summary>Einstellungen einzelner Regeln.</summary>
    class function Settings: IRuleSettings; static;
    /// <summary>Regelkatalog für Anzeigen.</summary>
    class function Catalog: IRuleCatalogInfo; static;
    /// <summary>Prüfregeln zu einer Compilermeldung für TCompilerExplainer.</summary>
    class function CompilerRules: TCompilerExplainRules; static;
    /// <summary>Prüfungen für --check und --fix mit eigenen Instanzen der Regeln.</summary>
    class function LinterChecks: IRuleLinterChecks; static;
    /// <summary>Anweisungsdateien, gelesen über ARead und geschrieben über AWrite.</summary>
    class function InstructionFiles(const ARead: TRuleInstructionsRead;
      const AWrite: TRuleInstructionsWrite): IRuleInstructionFiles; static;
  end;

implementation

uses
  Rules.Providers.CatalogInfo,
  Rules.Providers.Checks,
  Rules.Providers.FolderFiles,
  Rules.Providers.InstructionFiles,
  Rules.Providers.LinterChecks,
  Rules.Providers.RuleSelection,
  Rules.Providers.Settings,
  Atlas.Common.Findings.Contract,
  Rules.Providers.RuleDocs,
  Atlas.Common.Findings.CompilerRules;

{ TShellRules }

class function TShellRules.Selection: IRuleSelection;
begin
  Result := TRuleSelection.Create;
end;

class function TShellRules.Checks: IRuleChecks;
begin
  Result := TRuleChecks.Create;
end;

class function TShellRules.FolderFiles: IRuleFolderFiles;
begin
  Result := TRuleFolderFilesProvider.Create;
end;

class function TShellRules.Settings: IRuleSettings;
begin
  Result := TRuleSettings.Create;
end;

class function TShellRules.Catalog: IRuleCatalogInfo;
begin
  Result := TRuleCatalogInfo.Create;
end;

class function TShellRules.CompilerRules: TCompilerExplainRules;
var
  mDocs: IRuleDocs;
begin
  mDocs := TRuleDocsProvider.Create;
  Result := TFindingCompilerRules.RulesOf(
    function(const ALanguage: string): TArray<TFindingRuleInfo>
    begin
      Result := mDocs.Rules(ALanguage);
    end);
end;

class function TShellRules.LinterChecks: IRuleLinterChecks;
begin
  Result := TRuleLinterChecks.Create;
end;

class function TShellRules.InstructionFiles(const ARead: TRuleInstructionsRead;
  const AWrite: TRuleInstructionsWrite): IRuleInstructionFiles;
begin
  Result := TRuleInstructionFilesProvider.Create(ARead, AWrite);
end;

end.
