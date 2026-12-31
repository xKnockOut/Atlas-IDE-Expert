/// <summary>„Übernehmen“ im Dialog „Muster in Unterdrückungen“: Vorschlag einer Gruppe in atlas.json
/// schreiben.</summary>
/// <remarks>
/// „Übernehmen“ im Dialog „Muster in Unterdrückungen“ (#2614) im Modul Prüfregeln: den Vorschlag einer Gruppe in
/// rules der Datei atlas.json des Projekts schreiben, und nur dort, wo die Regel die Option schon hat (Applicable).
/// - Option: die Zahlen der Gruppe kommen zu dem, was atlas.json für die Option setzt (sonst zur Vorgabe des Katalogs)
///   hinzu, jede einmal.
/// - Pfadausnahme: die Muster kommen zu exclude der Regel hinzu.
/// Geschrieben wird nur der Wert der Regel (Kommentare und andere Schlüssel bleiben). Datei, Regeln und die Handgriffe
/// an der Regeltabelle des Regel-Editors reicht die Shell des Moduls als TAtlasPatternApplyServices herein; Features
/// sehen einander nicht.</remarks>
unit Atlas.IDE.Rules.Patterns.Providers.Apply;

interface

uses
  Atlas.IDE.Rules.Patterns.Contract;

type
  TAtlasPatternApplier = class(TInterfacedObject, IAtlasPatternApplier)
  public
    /// <inheritdoc/>
    function Apply(const AServices: TAtlasPatternApplyServices; const AGroup: TAtlasPatternGroup): string;
    /// <inheritdoc/>
    function Action(const AServices: TAtlasPatternApplyServices): TAtlasPatternApply;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Rules.Patterns.Internals.Report,
  Atlas.IDE.Rules.Patterns.Internals.Texts;

/// <summary>Die neuen "rules" nach dem Vorschlag der Gruppe; '' wenn der Vorschlag keine Option und keine Ausnahme
/// ist.</summary>
function UpdatedRules(const AServices: TAtlasPatternApplyServices; const ARulesJson: string;
  const AGroup: TAtlasPatternGroup): string;
begin
  Result := '';
  if AGroup.Suggestion = TAtlasPatternSuggestion.Option then
  begin
    if Assigned(AServices.SetOption) then
    begin
      Result := AServices.SetOption(ARulesJson, AGroup.Rule, AGroup.Option,
        TAtlasPatternReport.NumbersJson(TAtlasPatternReport.OptionJson(ARulesJson, AGroup.Rule, AGroup.Option),
        AGroup.DefaultJson, AGroup.Values));
    end;
  end
  else if (AGroup.Suggestion = TAtlasPatternSuggestion.Exclude) and Assigned(AServices.SetExclude) then
  begin
    Result := AServices.SetExclude(ARulesJson, AGroup.Rule,
      TAtlasPatternReport.MergedList(TAtlasPatternReport.ExcludeOf(ARulesJson, AGroup.Rule), AGroup.Values));
  end;
end;

/// <summary>Den Vorschlag der Gruppe AGroup schreiben; die Meldung für die Statuszeile.</summary>
function ApplySuggestion(const AServices: TAtlasPatternApplyServices;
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
  mUpdated := UpdatedRules(AServices, mRules, AGroup);
  if (mUpdated = '') or not Assigned(AServices.Changes) then
  begin
    Exit(TAtlasRulesPatternsStrings.Text(TAtlasRulesPatternsTextId.ApplyNotApplicable));
  end;
  for mChange in AServices.Changes(mRules, mUpdated) do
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

{ TAtlasPatternApplier }

function TAtlasPatternApplier.Apply(const AServices: TAtlasPatternApplyServices;
  const AGroup: TAtlasPatternGroup): string;
begin
  Result := ApplySuggestion(AServices, AGroup);
end;

function TAtlasPatternApplier.Action(const AServices: TAtlasPatternApplyServices): TAtlasPatternApply;
var
  mServices: TAtlasPatternApplyServices;
begin
  mServices := AServices;
  Result :=
    function(const AGroup: TAtlasPatternGroup): string
    begin
      Result := ApplySuggestion(mServices, AGroup);
    end;
end;

end.
