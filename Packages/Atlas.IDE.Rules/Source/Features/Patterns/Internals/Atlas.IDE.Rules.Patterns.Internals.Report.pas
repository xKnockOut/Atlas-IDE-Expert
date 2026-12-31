/// <summary>„Muster in Unterdrückungen“ ohne VCL und Open Tools API: Antwort lesen, Zeilen, Issue-Text und Werte für
/// atlas.json.</summary>
/// <remarks>
/// „Muster in Unterdrückungen“ (#2614), ohne VCL und Open Tools API: die Antwort des Servers lesen, die Zeilen und der
/// Text des Issues und die Werte, die „Übernehmen“ in atlas.json schreibt.
/// - Antwort: Ausgabe von AtlasServer --suppression-patterns --format json ({"patterns": [{"rule", "total", …,
///   "groups": [{"key", "title", "count", …, "examples", "suggestion"}]}], "files", "minSize"}).
/// - Issue-Text (Markdown): Regel, Zahl der Stellen, Merkmale und Vorschlag; ohne Pfade der Beispielstellen, denn sie
///   nennen das Projekt.
/// - Werte: die Zahlen der Gruppe zur Option "allowed" (zu dem, was atlas.json setzt, sonst zur Vorgabe des Katalogs)
///   und die Pfadmuster zu "exclude".
/// Nichts davon schreibt oder sendet etwas; Anzeige, Zwischenablage und Datei sind Sache des Dialogs und der
/// Shell.</remarks>
unit Atlas.IDE.Rules.Patterns.Internals.Report;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Rules.Patterns.Contract;

type
  TAtlasPatternReport = class
  private
    /// <summary>Art des Vorschlags zum Namen AName; None bei unbekanntem Namen.</summary>
    class function KindOf(const AName: string): TAtlasPatternSuggestion; static;
    /// <summary>Die Elemente eines JSON-Arrays von Zahlen als Text (so, wie sie in atlas.json stehen).</summary>
    class function NumberTexts(AValue: TJSONValue): TArray<string>; static;
    /// <summary>Gruppe AGroup der Regel ARule aus der Antwort lesen.</summary>
    class function ReadGroup(const ARule: string; AGroup: TJSONObject): TAtlasPatternGroup; static;
    /// <summary>Regel mit ihren Gruppen aus der Antwort lesen.</summary>
    class function ReadRule(ARule: TJSONObject): TAtlasRulePatterns; static;
    /// <summary>Objekt der Regel ARule in ARulesJson; nil, wenn es keines gibt. AValue ist der gelesene Wert, den der
    /// Aufrufer freigibt.</summary>
    class function RuleObject(const ARulesJson, ARule: string; out AValue: TJSONValue): TJSONObject; static;
  public
    /// <summary>Antwort des Servers lesen; False ohne gültiges JSON-Objekt mit "patterns".</summary>
    class function ParseAnswer(const AAnswer: string; out AResult: TAtlasPatternResult): Boolean; static;
    /// <summary>Zeile über der Liste: wie viele Regeln mit Mustern in wie vielen Dateien.</summary>
    class function Summary(const AResult: TAtlasPatternResult): string; static;
    /// <summary>Zeile der Gruppe in der Liste: Regel, Fälle und Titel.</summary>
    class function GroupLine(const AGroup: TAtlasPatternGroup): string; static;
    /// <summary>Einzelheiten der Gruppe: Titel, Regel, Fälle, Merkmale, Vorschlag und Beispiele.</summary>
    class function Detail(const AGroup: TAtlasPatternGroup): string; static;
    /// <summary>Text des Issues (Markdown), ohne Pfade.</summary>
    class function IssueText(const AGroup: TAtlasPatternGroup): string; static;
    /// <summary>Vorbelegung von „Warum ist das ein Fehlalarm?“ beim Melden eines Musters.</summary>
    class function ReasonText(const AGroup: TAtlasPatternGroup): string; static;
    /// <summary>Wert von rules.ARule.AOption in ARulesJson als JSON-Text; '' = nicht gesetzt.</summary>
    class function OptionJson(const ARulesJson, ARule, AOption: string): string; static;
    /// <summary>Muster aus rules.ARule.exclude in ARulesJson; nil ohne.</summary>
    class function ExcludeOf(const ARulesJson, ARule: string): TArray<string>; static;
    /// <summary>Zahlenliste als JSON-Text: die Zahlen aus ACurrentJson (leer: aus ADefaultJson) und AValues dazu, jede
    /// einmal, in der Reihenfolge des ersten Auftretens.</summary>
    class function NumbersJson(const ACurrentJson, ADefaultJson: string; const AValues: TArray<string>): string;
      static;
    /// <summary>AExisting und AAdded ohne Doppelte, AExisting zuerst.</summary>
    class function MergedList(const AExisting, AAdded: TArray<string>): TArray<string>; static;
  end;

  /// <summary>Die Texte zu den Gruppen für den Dialog (IAtlasPatternText über TAtlasPatternReport).</summary>
  TAtlasPatternReportText = class(TInterfacedObject, IAtlasPatternText)
  public
    /// <inheritdoc/>
    function Summary(const AResult: TAtlasPatternResult): string;
    /// <inheritdoc/>
    function GroupLine(const AGroup: TAtlasPatternGroup): string;
    /// <inheritdoc/>
    function Detail(const AGroup: TAtlasPatternGroup): string;
    /// <inheritdoc/>
    function IssueText(const AGroup: TAtlasPatternGroup): string;
    /// <inheritdoc/>
    function ReasonText(const AGroup: TAtlasPatternGroup): string;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.IDE.Rules.Patterns.Internals.Texts;

{ TAtlasPatternReport }

const
  // Die Namen von "kind" in der Antwort des Servers und was sie meinen (gleiche Reihenfolge).
  cKindNames: array[0..3] of string = ('option', 'exclude', 'newOption', 'reportFalseAlarm');
  cKinds: array[0..3] of TAtlasPatternSuggestion = (TAtlasPatternSuggestion.Option, TAtlasPatternSuggestion.Exclude,
    TAtlasPatternSuggestion.NewOption, TAtlasPatternSuggestion.ReportFalseAlarm);

class function TAtlasPatternReport.KindOf(const AName: string): TAtlasPatternSuggestion;
var
  mIndex: Integer;
begin
  Result := TAtlasPatternSuggestion.None;
  mIndex := IndexStr(AName, cKindNames);
  if mIndex >= 0 then
  begin
    Result := cKinds[mIndex];
  end;
end;

class function TAtlasPatternReport.NumberTexts(AValue: TJSONValue): TArray<string>;
var
  mArray: TJSONArray;
  I: Integer;
begin
  Result := nil;
  if AValue is TJSONArray then
  begin
    mArray := TJSONArray(AValue);
    SetLength(Result, mArray.Count);
    for I := 0 to mArray.Count - 1 do
    begin
      Result[I] := mArray.Items[I].ToJSON;
    end;
  end;
end;

class function TAtlasPatternReport.ReadGroup(const ARule: string; AGroup: TJSONObject): TAtlasPatternGroup;
var
  mExamples: TJSONValue;
  mSuggestion: TJSONObject;
  mExample: TJSONObject;
  I: Integer;
begin
  Result := Default(TAtlasPatternGroup);
  Result.Rule := ARule;
  Result.Key := AGroup.GetValue<string>('key', '');
  Result.Title := AGroup.GetValue<string>('title', '');
  Result.Count := AGroup.GetValue<Integer>('count', 0);
  Result.Suppressions := AGroup.GetValue<Integer>('suppressions', 0);
  Result.Baselined := AGroup.GetValue<Integer>('baselined', 0);
  mExamples := AGroup.GetValue('examples');
  if mExamples is TJSONArray then
  begin
    SetLength(Result.Examples, TJSONArray(mExamples).Count);
    for I := 0 to High(Result.Examples) do
    begin
      mExample := TJSONArray(mExamples).Items[I] as TJSONObject;
      Result.Examples[I].Path := mExample.GetValue<string>('path', '');
      Result.Examples[I].Line := mExample.GetValue<Integer>('line', 0);
    end;
  end;
  mSuggestion := AGroup.GetValue('suggestion') as TJSONObject;
  if mSuggestion <> nil then
  begin
    Result.Suggestion := KindOf(mSuggestion.GetValue<string>('kind', ''));
    Result.Option := mSuggestion.GetValue<string>('option', '');
    Result.Values := TJsonRead.Strings(mSuggestion.GetValue('values'));
    Result.Applicable := mSuggestion.GetValue<Boolean>('applicable', False);
    Result.DefaultJson := mSuggestion.GetValue<string>('default', '');
    Result.SuggestionText := mSuggestion.GetValue<string>('text', '');
  end;
end;

class function TAtlasPatternReport.ReadRule(ARule: TJSONObject): TAtlasRulePatterns;
var
  mGroups: TJSONValue;
  I: Integer;
begin
  Result := Default(TAtlasRulePatterns);
  Result.Rule := ARule.GetValue<string>('rule', '');
  Result.Total := ARule.GetValue<Integer>('total', 0);
  Result.Suppressions := ARule.GetValue<Integer>('suppressions', 0);
  Result.Baselined := ARule.GetValue<Integer>('baselined', 0);
  Result.Rest := ARule.GetValue<Integer>('rest', 0);
  mGroups := ARule.GetValue('groups');
  if mGroups is TJSONArray then
  begin
    SetLength(Result.Groups, TJSONArray(mGroups).Count);
    for I := 0 to High(Result.Groups) do
    begin
      Result.Groups[I] := ReadGroup(Result.Rule, TJSONArray(mGroups).Items[I] as TJSONObject);
    end;
  end;
end;

class function TAtlasPatternReport.ParseAnswer(const AAnswer: string; out AResult: TAtlasPatternResult): Boolean;
var
  mValue, mRules: TJSONValue;
  I: Integer;
begin
  AResult := Default(TAtlasPatternResult);
  Result := False;
  mValue := TJSONObject.ParseJSONValue(AAnswer);
  try
    if not (mValue is TJSONObject) then
    begin
      Exit;
    end;
    mRules := TJSONObject(mValue).GetValue('patterns');
    if not (mRules is TJSONArray) then
    begin
      Exit;
    end;
    SetLength(AResult.Rules, TJSONArray(mRules).Count);
    for I := 0 to High(AResult.Rules) do
    begin
      AResult.Rules[I] := ReadRule(TJSONArray(mRules).Items[I] as TJSONObject);
    end;
    AResult.Files := TJSONObject(mValue).GetValue<Integer>('files', 0);
    AResult.MinSize := TJSONObject(mValue).GetValue<Integer>('minSize', 0);
    Result := True;
  finally
    mValue.Free;
  end;
end;

class function TAtlasPatternReport.Summary(const AResult: TAtlasPatternResult): string;
begin
  if Length(AResult.Rules) = 0 then
  begin
    Result := TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.SummaryNone,
      [AResult.MinSize, AResult.Files]);
  end
  else
  begin
    Result := TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.Summary,
      [Length(AResult.Rules), AResult.Files, AResult.MinSize]);
  end;
end;

class function TAtlasPatternReport.GroupLine(const AGroup: TAtlasPatternGroup): string;
begin
  Result := TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.GroupLine,
    [AGroup.Rule, AGroup.Count, AGroup.Title]);
end;

class function TAtlasPatternReport.Detail(const AGroup: TAtlasPatternGroup): string;
var
  mExample: TAtlasPatternExample;
begin
  Result := AGroup.Title + sLineBreak + sLineBreak +
    TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.DetailRule, [AGroup.Rule]) + sLineBreak +
    TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.DetailCases,
      [AGroup.Count, AGroup.Suppressions, AGroup.Baselined]) + sLineBreak +
    TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.DetailFeatures, [AGroup.Key]) + sLineBreak +
    TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.DetailSuggestion, [AGroup.SuggestionText]) + sLineBreak;
  if Length(AGroup.Examples) > 0 then
  begin
    Result := Result + sLineBreak + TAtlasRulesPatternsStrings.Text(TAtlasRulesPatternsTextId.DetailExamples) +
      sLineBreak;
  end;
  for mExample in AGroup.Examples do
  begin
    if mExample.Line > 0 then
    begin
      Result := Result + '  ' + mExample.Path + ':' + IntToStr(mExample.Line) + sLineBreak;
    end
    else
    begin
      Result := Result + '  ' + mExample.Path + ' ' +
        TAtlasRulesPatternsStrings.Text(TAtlasRulesPatternsTextId.DetailWholeFile) + sLineBreak;
    end;
  end;
end;

class function TAtlasPatternReport.IssueText(const AGroup: TAtlasPatternGroup): string;
begin
  Result := '### ' + TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.IssueTitle, ['`' + AGroup.Rule + '`']) +
    sLineBreak + sLineBreak +
    TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.IssueCases,
      [AGroup.Count, AGroup.Suppressions, AGroup.Baselined, AGroup.Title]) + sLineBreak + sLineBreak +
    '- ' + TAtlasRulesPatternsStrings.Text(TAtlasRulesPatternsTextId.IssueFeatures) + ': `' + AGroup.Key + '`' +
    sLineBreak +
    '- ' + TAtlasRulesPatternsStrings.Text(TAtlasRulesPatternsTextId.IssueSuggestion) + ': ' +
    AGroup.SuggestionText + sLineBreak + sLineBreak +
    TAtlasRulesPatternsStrings.Text(TAtlasRulesPatternsTextId.IssueQuestion) + sLineBreak;
end;

class function TAtlasPatternReport.ReasonText(const AGroup: TAtlasPatternGroup): string;
begin
  Result := TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.ReportReason,
    [AGroup.Count, AGroup.Rule, AGroup.Title]) + sLineBreak +
    TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.DetailFeatures, [AGroup.Key]) + sLineBreak +
    sLineBreak;
end;

/// <summary>Das Objekt der Regel ARule in rules; AValue besitzt der Aufrufer (gibt es frei), das Objekt gehört ihm.
/// </summary>
class function TAtlasPatternReport.RuleObject(const ARulesJson, ARule: string; out AValue: TJSONValue): TJSONObject;
var
  mRule: TJSONValue;
begin
  Result := nil;
  AValue := nil;
  if ARulesJson = '' then
  begin
    Exit;
  end;
  AValue := TJSONObject.ParseJSONValue(ARulesJson);
  if AValue is TJSONObject then
  begin
    // Eine Regel nur mit Schweregrad ("warning") ist kein Objekt und hat keine Optionen.
    mRule := TJSONObject(AValue).GetValue(ARule);
    if mRule is TJSONObject then
    begin
      Result := TJSONObject(mRule);
    end;
  end;
end;

class function TAtlasPatternReport.OptionJson(const ARulesJson, ARule, AOption: string): string;
var
  mRoot: TJSONValue;
  mRule: TJSONObject;
  mOption: TJSONValue;
begin
  Result := '';
  mRule := RuleObject(ARulesJson, ARule, mRoot);
  try
    if mRule <> nil then
    begin
      mOption := mRule.GetValue(AOption);
      if mOption <> nil then
      begin
        Result := mOption.ToJSON;
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasPatternReport.ExcludeOf(const ARulesJson, ARule: string): TArray<string>;
var
  mRoot: TJSONValue;
  mRule: TJSONObject;
begin
  Result := nil;
  mRule := RuleObject(ARulesJson, ARule, mRoot);
  try
    if mRule <> nil then
    begin
      Result := TJsonRead.Strings(mRule.GetValue('exclude'));
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasPatternReport.MergedList(const AExisting, AAdded: TArray<string>): TArray<string>;
var
  mItems: TList<string>;
  mTaken: TDictionary<string, Boolean>;
  mItem: string;
begin
  mItems := TList<string>.Create;
  mTaken := TDictionary<string, Boolean>.Create;
  try
    for mItem in AExisting + AAdded do
    begin
      if not mTaken.ContainsKey(mItem) then
      begin
        mTaken.Add(mItem, True);
        mItems.Add(mItem);
      end;
    end;
    Result := mItems.ToArray;
  finally
    mTaken.Free;
    mItems.Free;
  end;
end;

class function TAtlasPatternReport.NumbersJson(const ACurrentJson, ADefaultJson: string;
  const AValues: TArray<string>): string;
var
  mBase: string;
  mValue: TJSONValue;
  mKnown: TArray<string>;
begin
  mBase := ACurrentJson;
  if mBase = '' then
  begin
    mBase := ADefaultJson;
  end;
  mKnown := nil;
  if mBase <> '' then
  begin
    mValue := TJSONObject.ParseJSONValue(mBase);
    try
      mKnown := NumberTexts(mValue);
    finally
      mValue.Free;
    end;
  end;
  Result := '[' + string.Join(',', MergedList(mKnown, AValues)) + ']';
end;

{ TAtlasPatternReportText }

function TAtlasPatternReportText.Summary(const AResult: TAtlasPatternResult): string;
begin
  Result := TAtlasPatternReport.Summary(AResult);
end;

function TAtlasPatternReportText.GroupLine(const AGroup: TAtlasPatternGroup): string;
begin
  Result := TAtlasPatternReport.GroupLine(AGroup);
end;

function TAtlasPatternReportText.Detail(const AGroup: TAtlasPatternGroup): string;
begin
  Result := TAtlasPatternReport.Detail(AGroup);
end;

function TAtlasPatternReportText.IssueText(const AGroup: TAtlasPatternGroup): string;
begin
  Result := TAtlasPatternReport.IssueText(AGroup);
end;

function TAtlasPatternReportText.ReasonText(const AGroup: TAtlasPatternGroup): string;
begin
  Result := TAtlasPatternReport.ReasonText(AGroup);
end;

end.
