unit Atlas.IDE.Rules.Patterns.Adapters.Apply;

// „Übernehmen“ im Dialog „Muster in Unterdrückungen“ (#2614) im Modul Prüfregeln: den Vorschlag einer Gruppe in
// rules der Datei atlas.json des Projekts schreiben, und nur dort, wo die Regel die Option schon hat (Applicable).
// - Option: die Zahlen der Gruppe kommen zu dem, was atlas.json für die Option setzt (sonst zur Vorgabe des Katalogs)
//   hinzu, jede einmal.
// - Pfadausnahme: die Muster kommen zu exclude der Regel hinzu.
// Geschrieben wird nur der Wert der Regel (Kommentare und andere Schlüssel bleiben). Datei und Regeln reicht die
// Shell des Moduls als TAtlasPatternApplyServices herein, die Regeltabelle als IAtlasRuleTable.

interface

uses
  System.SysUtils,
  Atlas.IDE.Rules.RuleEditor.Contract,
  Atlas.IDE.Rules.Patterns.Contract;

type
  /// <summary>Wert an einem Pfad der Projektdatei schreiben (APath wie "rules.no-with", AJson als JSON-Text); False,
  /// wenn die Datei fehlt oder nicht zu schreiben ist.</summary>
  TAtlasPatternSettingsWrite = reference to function(const APath, AJson: string): Boolean;

  /// <summary>Was „Übernehmen“ braucht; die Shell des Moduls setzt es.</summary>
  TAtlasPatternApplyServices = record
    /// <summary>atlas.json des aktiven Projekts ('' ohne Projekt) und der Wert von "rules" darin ('' ohne).</summary>
    ProjectFile: TFunc<string>;
    ProjectRules: TFunc<string>;
    WriteProject: TAtlasPatternSettingsWrite;
  end;

  TAtlasIdePatternApply = class
  public
    /// <summary>Den Vorschlag der Gruppe schreiben; die Meldung für die Statuszeile.</summary>
    class function Apply(const ATable: IAtlasRuleTable; const AServices: TAtlasPatternApplyServices;
      const AGroup: TAtlasPatternGroup): string; static;
    /// <summary>Die Aktion für den Dialog: Apply mit diesen Diensten.</summary>
    class function Action(const ATable: IAtlasRuleTable; const AServices: TAtlasPatternApplyServices)
      : TAtlasPatternApply; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.IDE.Rules.Patterns.Report,
  Atlas.IDE.Rules.Patterns.Texts;

/// <summary>Die neuen "rules" nach dem Vorschlag der Gruppe; '' wenn der Vorschlag keine Option und keine Ausnahme
/// ist.</summary>
function UpdatedRules(const ATable: IAtlasRuleTable; const ARulesJson: string;
  const AGroup: TAtlasPatternGroup): string;
begin
  case AGroup.Suggestion of
    TAtlasPatternSuggestion.Option:
      Result := ATable.WithOption(ARulesJson, AGroup.Rule, AGroup.Option,
        TAtlasPatternReport.NumbersJson(TAtlasPatternReport.OptionJson(ARulesJson, AGroup.Rule, AGroup.Option),
        AGroup.DefaultJson, AGroup.Values));
    TAtlasPatternSuggestion.Exclude:
      Result := ATable.WithExclude(ARulesJson, AGroup.Rule,
        TAtlasPatternReport.MergedList(TAtlasPatternReport.ExcludeOf(ARulesJson, AGroup.Rule), AGroup.Values));
  else
    Result := '';
  end;
end;

{ TAtlasIdePatternApply }

class function TAtlasIdePatternApply.Apply(const ATable: IAtlasRuleTable; const AServices: TAtlasPatternApplyServices;
  const AGroup: TAtlasPatternGroup): string;
var
  mFile, mRules, mUpdated, mTarget: string;
  mChange: TPair<string, string>;
begin
  if not AGroup.Applicable or not (AGroup.Suggestion in [TAtlasPatternSuggestion.Option,
    TAtlasPatternSuggestion.Exclude]) then
  begin
    Exit(TAtlasRulesPatternsStrings.Text(TAtlasRulesPatternsTextId.ApplyNotApplicable));
  end;
  mFile := '';
  if Assigned(AServices.ProjectFile) then
  begin
    mFile := AServices.ProjectFile();
  end;
  if (mFile = '') or not Assigned(AServices.ProjectRules) or not Assigned(AServices.WriteProject) then
  begin
    Exit(TAtlasRulesPatternsStrings.Text(TAtlasRulesPatternsTextId.ApplyNoProject));
  end;
  mRules := AServices.ProjectRules();
  mUpdated := UpdatedRules(ATable, mRules, AGroup);
  for mChange in ATable.Changes(mRules, mUpdated) do
  begin
    if not AServices.WriteProject(mChange.Key, mChange.Value) then
    begin
      Exit(TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.ApplyFailed, [ExtractFileName(mFile)]));
    end;
  end;
  mTarget := AGroup.Option;
  if AGroup.Suggestion = TAtlasPatternSuggestion.Exclude then
  begin
    mTarget := 'exclude';
  end;
  Result := TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.ApplyDone,
    [mTarget, AGroup.Rule, ExtractFileName(mFile)]);
end;

class function TAtlasIdePatternApply.Action(const ATable: IAtlasRuleTable;
  const AServices: TAtlasPatternApplyServices): TAtlasPatternApply;
var
  mTable: IAtlasRuleTable;
  mServices: TAtlasPatternApplyServices;
begin
  mTable := ATable;
  mServices := AServices;
  Result :=
    function(const AGroup: TAtlasPatternGroup): string
    begin
      Result := TAtlasIdePatternApply.Apply(mTable, mServices, AGroup);
    end;
end;

end.
