/// <summary>Überlagert den Eintrag einer Regel in den Einstellungen (#2602) für Probeläufe, ohne eine Datei zu
/// ändern.</summary>
/// <remarks>
/// Überlagerung der Einstellung einer Regel (#2602): Der Probelauf einer Regeländerung (Vorschau der Folgen, Regel
/// aus Beispielcode, #2609) prüft das Projekt mit den Einstellungen der Datei, aber mit dem neuen Eintrag der Regel
/// in "rules", ohne eine Datei zu ändern. Der Eintrag steht als JSON-Wert wie in atlas.json: ein Schweregrad als Text
/// ("warning") oder ein Objekt mit "severity" und Optionen. Der Konfigurationsparser liest ihn, damit Aliase,
/// Schweregrade und Optionen genauso geprüft werden wie in der Datei.</remarks>
unit Atlas.Common.Configuration.RuleOverlay;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  TRuleOverlay = record
  public
    /// <summary>ASettings mit AEntryJson als Eintrag der Regel ARuleId in "rules"; der bisherige Eintrag der Regel
    /// (ohne Beachtung der Groß-/Kleinschreibung) entfällt, alles andere bleibt. AEntryJson = '' entfernt den
    /// Eintrag der Regel (Vorgabe). False mit Grund in AError, wenn ARuleId fehlt oder AEntryJson kein gültiger
    /// Eintrag ist; AResult ist dann ASettings.</summary>
    class function Apply(const ASettings: TServerSettings; const ARuleId, AEntryJson: string;
      out AResult: TServerSettings; out AError: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.RuleAliases,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TRuleOverlayText = (RuleIdMissing, EntryMustBeSeverityOrObject, EntryNotUsable);

const
  cTexts: array[TRuleOverlayText] of TAtlasText = (
    (De: 'Regelkennung fehlt'; En: 'Rule id is missing'),
    (De: 'Eintrag einer Regel: Schweregrad als Text oder Objekt'; En: 'Rule entry: severity as text or an object'),
    (De: 'Eintrag der Regel nicht verwendbar: %s'; En: 'Rule entry not usable: %s'));

{$SCOPEDENUMS OFF}

/// <summary>Dokument im Format von atlas.json, das nur AEntry für ARuleId setzt; '' bei ungültigem JSON oder einem
/// Wert, der weder Text noch Objekt ist.</summary>
function DocumentOf(const ARuleId, AEntryJson: string): string;
var
  mEntry: TJSONValue;
  mRules, mRoot: TJSONObject;
begin
  Result := '';
  mEntry := TJSONObject.ParseJSONValue(AEntryJson);
  if not ((mEntry is TJSONString) or (mEntry is TJSONObject)) then
  begin
    mEntry.Free;
    Exit;
  end;
  mRules := TJSONObject.Create;
  mRules.AddPair(ARuleId, mEntry);
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('rules', mRules);
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

/// <summary>Erster Fehler der Meldungen des Parsers; '' ohne.</summary>
function FirstError(const AIssues: TArray<TConfigurationIssue>): string;
var
  mIssue: TConfigurationIssue;
begin
  Result := '';
  for mIssue in AIssues do
  begin
    if mIssue.IsError then
    begin
      Exit(mIssue.Message);
    end;
  end;
end;

/// <summary>Regeln aus ARules ohne die mit der Kennung AId.</summary>
function WithoutRule(const ARules: TArray<TRuleSetting>; const AId: string): TArray<TRuleSetting>;
var
  mRule: TRuleSetting;
begin
  Result := nil;
  for mRule in ARules do
  begin
    if not SameText(mRule.Id, AId) then
    begin
      Result := Result + [mRule];
    end;
  end;
end;

/// <summary>Der Eintrag der Regel aus AEntryJson, wie der Parser ihn liest; False mit Grund in AError.</summary>
function ParsedEntry(const ARuleId, AEntryJson: string; out ARule: TRuleSetting; out AError: string): Boolean;
var
  mDocument: string;
  mIssues: TArray<TConfigurationIssue>;
  mParsed: TServerSettings;
begin
  ARule := Default(TRuleSetting);
  mDocument := DocumentOf(ARuleId, AEntryJson);
  if mDocument = '' then
  begin
    AError := cTexts[TRuleOverlayText.EntryMustBeSeverityOrObject].Text;
    Exit(False);
  end;
  mParsed := TConfigurationParser.Parse(mDocument, mIssues);
  AError := FirstError(mIssues);
  if (AError = '') and (Length(mParsed.Rules) <> 1) then
  begin
    AError := cTexts[TRuleOverlayText.EntryMustBeSeverityOrObject].Text;
  end;
  Result := AError = '';
  if Result then
  begin
    ARule := mParsed.Rules[0];
  end
  else if Length(mIssues) > 0 then
  begin
    AError := cTexts[TRuleOverlayText.EntryNotUsable].Fmt([AError]);
  end;
end;

{ TRuleOverlay }

class function TRuleOverlay.Apply(const ASettings: TServerSettings; const ARuleId, AEntryJson: string;
  out AResult: TServerSettings; out AError: string): Boolean;
var
  mRule: TRuleSetting;
begin
  AResult := ASettings;
  AError := '';
  if Trim(ARuleId) = '' then
  begin
    AError := cTexts[TRuleOverlayText.RuleIdMissing].Text;
    Exit(False);
  end;
  if Trim(AEntryJson) = '' then
  begin
    AResult.Rules := WithoutRule(ASettings.Rules, TRuleIdAliases.Current(Trim(ARuleId)));
    Exit(True);
  end;
  Result := ParsedEntry(Trim(ARuleId), AEntryJson, mRule, AError);
  if Result then
  begin
    AResult.Rules := WithoutRule(ASettings.Rules, mRule.Id) + [mRule];
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Configuration.RuleOverlay', cTexts);

end.
