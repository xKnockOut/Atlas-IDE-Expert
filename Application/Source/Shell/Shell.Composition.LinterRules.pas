/// <summary>Verdrahtung der Prüfregeln für den Linter-Modus.</summary>
/// <remarks>Host-Rolle Shell: TCoreLinterRules (Core.Linter.Host) über IRuleLinterChecks (Rules.Contract.Linter);
/// Regeln, Katalog und gespeicherte Abfragen legt Rules selbst an. Für den Befund-Cache (#3957) dazu die Prüfungen nur
/// mit den projektweiten Regeln und nur mit denen, die fremde Rümpfe lesen (Rules.Internals.Scopes).</remarks>
unit Shell.Composition.LinterRules;

interface

uses
  Core.Linter.Host;

type
  TShellLinterRules = record
    /// <summary>Die eingebauten Prüfregeln für --check und --fix.</summary>
    class function Create: TCoreLinterRules; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Index.Contract,
  Rules.Contract.Linter,
  Shell.Composition.Rules;

/// <summary>ACheck als Prüfung von Core.Linter; eigene Routine, damit die anonyme Methode nur ihren Parameter
/// einfängt.</summary>
function LinterCheck(const ACheck: TRuleLinterCheck): TCoreLinterCheckText;
begin
  Result :=
    function(const ASettings: TServerSettings; const ARelativePath, AText: string; const AProject: TCheckProject;
      const ASource: TPascalSource; out AScopes: TFindingScopes): TArray<TRuleFinding>
    begin
      Result := ACheck(ASettings, ARelativePath, AText, AProject, ASource, AScopes);
    end;
end;

function FixCheckOf(const AChecks: IRuleLinterChecks): TCoreLinterFixCheck;
begin
  Result :=
    function(const AFixRules: TArray<string>): TCoreLinterCheckText
    begin
      Result := LinterCheck(AChecks.FixCheck(AFixRules));
    end;
end;

function SafeFixRulesOf(const AChecks: IRuleLinterChecks): TFunc<TArray<string>>;
begin
  Result :=
    function: TArray<string>
    begin
      Result := AChecks.SafeFixRules;
    end;
end;

function InfosOf(const AChecks: IRuleLinterChecks): TCoreLinterRuleInfos;
begin
  Result :=
    function(const ASettings: TServerSettings; AWithIndex: Boolean): TArray<TFindingRuleInfo>
    begin
      Result := AChecks.RuleInfos(ASettings, AWithIndex);
    end;
end;

function IndexRulesOf: TArray<TIndexDependentRule>;
begin
  Result := TShellRules.Selection.IndexDependent;
end;

function ReachOf(const ARuleId: string): TRuleReach;
begin
  Result := TShellRules.Selection.ReachOf(ARuleId);
end;

{ TShellLinterRules }

class function TShellLinterRules.Create: TCoreLinterRules;
var
  mChecks: IRuleLinterChecks;
begin
  mChecks := TShellRules.LinterChecks;
  Result := Default(TCoreLinterRules);
  Result.CheckAll := LinterCheck(mChecks.CheckAll());
  Result.CheckProject := LinterCheck(mChecks.CheckFrom(TRuleReach.Declarations));
  Result.CheckBodies := LinterCheck(mChecks.CheckFrom(TRuleReach.Bodies));
  Result.ReachOf := ReachOf;
  Result.FixCheck := FixCheckOf(mChecks);
  Result.SafeFixRules := SafeFixRulesOf(mChecks);
  Result.Infos := InfosOf(mChecks);
  Result.IndexRules := IndexRulesOf;
end;

end.
