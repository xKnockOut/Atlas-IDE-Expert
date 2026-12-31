/// <summary>Prüft Begleitänderungen (#3921): Regeln aus coChange in atlas.json gegen die geänderten Dateien der
/// Versionsverwaltung.</summary>
/// <remarks>
/// Begleitänderungen (#3921): Regeln aus coChange in atlas.json ("wenn A geändert, dann auch B") gegen die geänderten
/// Dateien laut Versionsverwaltung. Jede geänderte Datei, auf die "when" einer Regel passt, verlangt eine geänderte
/// Datei, auf die ein Muster aus "then" passt (match any), bzw. zu jedem Muster eine (match all). Fehlt sie, entsteht
/// der Befund co-change-missing an der geänderten Datei A, mit den fehlenden Mustern, dem Index der Regel und dem
/// Grund aus "why". Muster und Pfade gelten relativ zum Ordner der Konfiguration (Glob wie exclude: *, **, ?);
/// geänderte Dateien außerhalb dieses Ordners zählen nicht.</remarks>
unit Atlas.Common.History.CoChange;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.History.Internals.CoChange.Settings;

type
  /// <summary>Eine geänderte Datei, der Begleitänderungen fehlen.</summary>
  TCoChangeMiss = record
    /// <summary>Index der Regel in coChange (TCoChangeRule.Index).</summary>
    RuleIndex: Integer;
    /// <summary>Geänderte Datei A, relativ zum Ordner der Konfiguration, mit "/".</summary>
    Path: string;
    /// <summary>Muster aus "then" ohne geänderte Datei.</summary>
    Missing: TArray<string>;
    MatchAll: Boolean;
    Why: string;
  end;

  TCoChange = class
  private
    /// <summary>Muster aus ARule.Partners ohne Treffer in AChanged. Ohne MatchAll genügt ein Treffer: dann nil, sonst
    /// alle Muster.</summary>
    class function MissingOf(const ARule: TCoChangeRule; const AChanged: TArray<string>): TArray<string>; static;
    /// <summary>Passt das Glob-Muster APattern auf mindestens einen Pfad aus AChanged?</summary>
    class function AnyMatches(const APattern: string; const AChanged: TArray<string>): Boolean; static;
    /// <summary>Pfade relativ zu ARoot mit "/"; Pfade außerhalb von ARoot fallen weg.</summary>
    class function RelativePaths(const ARoot: string; const AFullPaths: TArray<string>): TArray<string>; static;
  public const
    cRuleId = 'co-change-missing';
  public
    /// <summary>Gibt es Regeln im Abschnitt coChange, und ist co-change-missing nicht abgeschaltet? Sonst braucht
    /// der Aufrufer die Versionsverwaltung nicht zu fragen.</summary>
    class function HasRules(const ASettings: TServerSettings): Boolean; static;
    /// <summary>Fehlende Begleitänderungen in der Reihenfolge der Regeln, je Regel in der Reihenfolge von AChanged.
    /// AChanged: geänderte Dateien relativ zum Ordner der Konfiguration.</summary>
    class function Misses(const ARules: TArray<TCoChangeRule>; const AChanged: TArray<string>):
      TArray<TCoChangeMiss>; static;
    /// <summary>Meldung des Befunds: A geändert, die fehlenden Muster nicht, Grund und Index der Regel.</summary>
    class function MessageOf(const AMiss: TCoChangeMiss): string; static;
    /// <summary>Befunde co-change-missing je geänderter Datei A nach dem Abschnitt coChange, mit dem Schweregrad
    /// aus ASettings.Rules (Vorgabe Warnung, off: keine); AChanged sind volle Pfade, ARoot der Ordner der
    /// Konfiguration.</summary>
    class function CheckedFiles(const ASettings: TServerSettings; const ARoot: string;
      const AChanged: TArray<string>): TArray<TCheckedFile>; static;
    /// <summary>Hinweis, wenn coChange Regeln hat, die Prüfung aber keine Basis zum Vergleich.</summary>
    class function NoBaseNotice: string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Glob,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TCoChangeText = (Missing, MissingWhy, OrSeparator, NoBase);

const
  cTexts: array[TCoChangeText] of TAtlasText = (
    (De: '%0:s geändert, %1:s nicht (coChange[%2:d])'; En: '%0:s changed, %1:s not (coChange[%2:d])'),
    (De: '%0:s geändert, %1:s nicht – %3:s (coChange[%2:d])'; En: '%0:s changed, %1:s not – %3:s (coChange[%2:d])'),
    (De: ' oder '; En: ' or '),
    (De: 'coChange: ohne Basis zum Vergleich (--changed oder --diff) keine Prüfung der Begleitänderungen';
     En: 'coChange: no check of accompanying changes without a base to compare with (--changed or --diff)'));

{$SCOPEDENUMS OFF}

{ TCoChange }

class function TCoChange.HasRules(const ASettings: TServerSettings): Boolean;
begin
  Result := (Length(TCoChangeSettings.From(ASettings).Rules) > 0) and
    (ASettings.RuleSeverity(cRuleId, TRuleSeverity.Warning) <> TRuleSeverity.Off);
end;

class function TCoChange.AnyMatches(const APattern: string; const AChanged: TArray<string>): Boolean;
var
  mPath: string;
begin
  for mPath in AChanged do
  begin
    if TTextGlob.Matches(APattern, mPath) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TCoChange.MissingOf(const ARule: TCoChangeRule; const AChanged: TArray<string>): TArray<string>;
var
  mPattern: string;
begin
  Result := nil;
  for mPattern in ARule.Partners do
  begin
    if not AnyMatches(mPattern, AChanged) then
    begin
      Result := Result + [mPattern];
    end
    else if not ARule.MatchAll then
    begin
      Exit(nil);
    end;
  end;
end;

class function TCoChange.Misses(const ARules: TArray<TCoChangeRule>; const AChanged: TArray<string>):
  TArray<TCoChangeMiss>;
var
  mRule: TCoChangeRule;
  mPath: string;
  mMiss: TCoChangeMiss;
begin
  Result := nil;
  for mRule in ARules do
  begin
    mMiss := Default(TCoChangeMiss);
    mMiss.RuleIndex := mRule.Index;
    mMiss.MatchAll := mRule.MatchAll;
    mMiss.Why := mRule.Why;
    mMiss.Missing := MissingOf(mRule, AChanged);
    if Length(mMiss.Missing) = 0 then
    begin
      Continue;
    end;
    for mPath in AChanged do
    begin
      if TTextGlob.Matches(mRule.When, mPath) then
      begin
        mMiss.Path := mPath;
        Result := Result + [mMiss];
      end;
    end;
  end;
end;

class function TCoChange.MessageOf(const AMiss: TCoChangeMiss): string;
var
  mSeparator: string;
begin
  mSeparator := ', ';
  if not AMiss.MatchAll then
  begin
    mSeparator := cTexts[TCoChangeText.OrSeparator].Text;
  end;
  if AMiss.Why = '' then
  begin
    Result := cTexts[TCoChangeText.Missing].Fmt([AMiss.Path, string.Join(mSeparator, AMiss.Missing),
      AMiss.RuleIndex]);
  end
  else
  begin
    Result := cTexts[TCoChangeText.MissingWhy].Fmt([AMiss.Path, string.Join(mSeparator, AMiss.Missing),
      AMiss.RuleIndex, AMiss.Why]);
  end;
end;

class function TCoChange.RelativePaths(const ARoot: string; const AFullPaths: TArray<string>): TArray<string>;
var
  mFull, mRelative: string;
begin
  Result := nil;
  for mFull in AFullPaths do
  begin
    mRelative := ExtractRelativePath(IncludeTrailingPathDelimiter(ARoot), mFull);
    if (mRelative = '') or mRelative.StartsWith('..') or (mRelative = mFull) then
    begin
      Continue;
    end;
    Result := Result + [StringReplace(mRelative, '\', '/', [rfReplaceAll])];
  end;
end;

class function TCoChange.CheckedFiles(const ASettings: TServerSettings; const ARoot: string;
  const AChanged: TArray<string>): TArray<TCheckedFile>;
var
  mMiss: TCoChangeMiss;
  mFinding: TRuleFinding;
  mSlots: TDictionary<string, Integer>;
  mSlot: Integer;
  mSeverity: TRuleSeverity;
begin
  Result := nil;
  mSeverity := ASettings.RuleSeverity(cRuleId, TRuleSeverity.Warning);
  if mSeverity = TRuleSeverity.Off then
  begin
    Exit;
  end;
  mSlots := TDictionary<string, Integer>.Create;
  try
    for mMiss in Misses(TCoChangeSettings.From(ASettings).Rules, RelativePaths(ARoot, AChanged)) do
    begin
      if not mSlots.TryGetValue(mMiss.Path, mSlot) then
      begin
        mSlot := Length(Result);
        mSlots.Add(mMiss.Path, mSlot);
        SetLength(Result, mSlot + 1);
        Result[mSlot].Path := mMiss.Path;
        Result[mSlot].FullPath := IncludeTrailingPathDelimiter(ARoot) +
          StringReplace(mMiss.Path, '/', PathDelim, [rfReplaceAll]);
      end;
      mFinding := Default(TRuleFinding);
      mFinding.RuleId := cRuleId;
      mFinding.Message := MessageOf(mMiss);
      mFinding.Severity := mSeverity;
      mFinding.Confidence := TRuleConfidence.High;
      Result[mSlot].Findings := Result[mSlot].Findings + [mFinding];
    end;
  finally
    mSlots.Free;
  end;
end;

class function TCoChange.NoBaseNotice: string;
begin
  Result := cTexts[TCoChangeText.NoBase].Text;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.History.CoChange', cTexts);

end.
