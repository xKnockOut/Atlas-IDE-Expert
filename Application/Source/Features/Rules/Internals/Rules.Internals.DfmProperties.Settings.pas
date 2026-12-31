/// <summary>Einstellungen der Eigenschaftsregeln für Formulardateien: Abschnitt dfmPropertyRules von
/// atlas.json (#309).</summary>
/// <remarks>
/// Rolle Internals: Werte, Leser und Schichtung des Abschnitts; die Regel selbst steht im Vertrag. Die Unit meldet ihn bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Rules.Internals.DfmProperties.Settings;

interface

uses
  Atlas.Common.Configuration.Contract,
  Rules.Contract.DfmProperties;

type
  /// <summary>Abschnitt dfmPropertyRules (#309).</summary>
  TDfmPropertySettings = record
    /// <summary>Regeln in der Reihenfolge der Datei.</summary>
    Rules: TArray<TDfmPropertyRule>;
    /// <summary>Vorgabe: keine Regeln.</summary>
    class function Default: TDfmPropertySettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TDfmPropertySettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'dfmPropertyRules';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TDfmPropertySettingsText =
    (AllowedAreContainsNotContainsEmpty, UnknownSeverityAllowedOffHint, AllowedAreAutoPromptAnd, ExcludeMustBeAList,
    UnknownEntryInAProperty, APropertyRuleNeedsClass, ThisConditionNeedsAValue, APropertyRuleMustBe,
    DfmPropertyRulesMustBeAList);

const
  cTexts: array[TDfmPropertySettingsText] of TAtlasText = (
    (De: 'Erlaubt sind "=", "<>", "contains", "notContains", "empty" und "notEmpty"';
     En: 'Allowed are "=", "<>", "contains", "notContains", "empty" and "notEmpty"'),
    (De: 'Unbekannter Schweregrad "%s"; erlaubt: off, hint, info, warning, error';
     En: 'Unknown severity "%s"; allowed: off, hint, info, warning, error'),
    (De: 'Erlaubt sind "auto", "prompt" und "none"'; En: 'Allowed are "auto", "prompt" and "none"'),
    (De: '"exclude" muss eine Liste von Glob-Mustern sein'; En: '"exclude" must be a list of glob patterns'),
    (De: 'Unbekannte Angabe "%s" in einer Eigenschaftsregel'; En: 'Unknown entry "%s" in a property rule'),
    (De: 'Eine Eigenschaftsregel braucht "class" und "property"'; En: 'A property rule needs "class" and "property"'),
    (De: 'Diese Bedingung braucht einen "value"'; En: 'This condition needs a "value"'),
    (De: 'Eine Eigenschaftsregel muss ein Objekt sein: { "class": …, "property": …, "condition": … }';
     En: 'A property rule must be an object: { "class": …, "property": …, "condition": … }'),
    (De: '"dfmPropertyRules" muss eine Liste von Regeln sein'; En: '"dfmPropertyRules" must be a list of rules'));

{$SCOPEDENUMS OFF}

{ TDfmPropertySettings }

class function TDfmPropertySettings.Default: TDfmPropertySettings;
begin
  Result.Rules := nil;
end;

class function TDfmPropertySettings.From(const ASettings: TServerSettings): TDfmPropertySettings;
begin
  Result := TConfigurationPart<TDfmPropertySettings>.Get(ASettings, cSection, TDfmPropertySettings.Default);
end;

procedure TDfmPropertySettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TDfmPropertySettings>.Put(ASettings, cSection, Self);
end;

type
  TDfmRuleRead = procedure(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
    var ARule: TDfmPropertyRule);

  TDfmRuleMember = record
    Key: string;
    Read: TDfmRuleRead;
  end;

procedure ReadRuleClass(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ARule: TDfmPropertyRule);
begin
  AReader.ExpectString(AValue, AKey, ARule.ClassName);
  ARule.ClassRange := TTextRange.Create(AReader.PositionAt(AValue.Start), AReader.PositionAt(AValue.Stop));
end;

procedure ReadRuleProperty(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ARule: TDfmPropertyRule);
begin
  AReader.ExpectString(AValue, AKey, ARule.PropertyPath);
  ARule.PropertyRange := TTextRange.Create(AReader.PositionAt(AValue.Start), AReader.PositionAt(AValue.Stop));
end;

procedure ReadRuleValue(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ARule: TDfmPropertyRule);
begin
  AReader.ExpectString(AValue, AKey, ARule.Value);
end;

procedure ReadRuleMessage(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ARule: TDfmPropertyRule);
begin
  AReader.ExpectString(AValue, AKey, ARule.Message);
end;

procedure ReadRuleCondition(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ARule: TDfmPropertyRule);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, AKey, ['=', '<>', 'contains', 'notContains', 'empty', 'notEmpty'],
    cTexts[TDfmPropertySettingsText.AllowedAreContainsNotContainsEmpty].Text, mIndex) then
  begin
    ARule.Condition := TDfmCondition(mIndex);
  end;
end;

procedure ReadRuleSeverity(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ARule: TDfmPropertyRule);
var
  mText: string;
begin
  if AReader.ExpectString(AValue, AKey, mText) and not TryParseRuleSeverity(mText, ARule.Severity) then
  begin
    AReader.ReportNode(AValue, cTexts[TDfmPropertySettingsText.UnknownSeverityAllowedOffHint].Fmt([mText]));
  end;
end;

procedure ReadRuleDescendants(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ARule: TDfmPropertyRule);
begin
  AReader.ExpectBoolean(AValue, AKey, ARule.IncludeDescendants);
end;

procedure ReadRuleFix(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ARule: TDfmPropertyRule);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, AKey, ['prompt', 'auto', 'none'],
    cTexts[TDfmPropertySettingsText.AllowedAreAutoPromptAnd].Text,
    mIndex) then
  begin
    ARule.Fix := TDfmFixMode(mIndex);
  end;
end;

procedure ReadRuleExclude(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ARule: TDfmPropertyRule);
var
  mItem: Integer;
  mText: string;
begin
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[TDfmPropertySettingsText.ExcludeMustBeAList].Text);
    Exit;
  end;
  for mItem := 0 to AValue.Count - 1 do
  begin
    if AReader.ExpectString(AValue[mItem], 'exclude', mText) then
    begin
      ARule.Exclude := ARule.Exclude + [mText];
    end;
  end;
end;

const
  cDfmRuleMembers: array[0..8] of TDfmRuleMember = ((Key: 'class'; Read: ReadRuleClass),
    (Key: 'property'; Read: ReadRuleProperty), (Key: 'value'; Read: ReadRuleValue),
    (Key: 'message'; Read: ReadRuleMessage), (Key: 'condition'; Read: ReadRuleCondition),
    (Key: 'severity'; Read: ReadRuleSeverity), (Key: 'includeDescendants'; Read: ReadRuleDescendants),
    (Key: 'fix'; Read: ReadRuleFix), (Key: 'exclude'; Read: ReadRuleExclude));

/// <summary>Eine Angabe einer Eigenschaftsregel; unbekannte Schlüssel werden gemeldet.</summary>
procedure ReadRuleMember(AReader: TConfigurationReader; ANode: TJsonNode; AIndex: Integer;
  var ARule: TDfmPropertyRule);
var
  mMember: TDfmRuleMember;
  mKey: string;
begin
  mKey := ANode.Keys[AIndex];
  for mMember in cDfmRuleMembers do
  begin
    if mMember.Key = mKey then
    begin
      mMember.Read(AReader, ANode[AIndex], mKey, ARule);
      Exit;
    end;
  end;
  AReader.Report(ANode.KeyStarts[AIndex], ANode.KeyStarts[AIndex] + Length(mKey) + 2,
    cTexts[TDfmPropertySettingsText.UnknownEntryInAProperty].Fmt([mKey]), False);
end;

/// <summary>Vollständig? Ohne class und property, oder ohne value bei einer Bedingung, die einen braucht,
/// wird die Regel gemeldet und verworfen.</summary>
function CheckRule(AReader: TConfigurationReader; ANode: TJsonNode; const ARule: TDfmPropertyRule): Boolean;
begin
  Result := (ARule.ClassName <> '') and (ARule.PropertyPath <> '');
  if not Result then
  begin
    AReader.ReportNode(ANode, cTexts[TDfmPropertySettingsText.APropertyRuleNeedsClass].Text);
  end
  else if (ARule.Condition in [TDfmCondition.Equal, TDfmCondition.NotEqual, TDfmCondition.Contains,
    TDfmCondition.NotContains]) and (ARule.Value = '') then
  begin
    AReader.ReportNode(ANode, cTexts[TDfmPropertySettingsText.ThisConditionNeedsAValue].Text);
    Result := False;
  end;
end;

function ReadDfmPropertyRule(AReader: TConfigurationReader; ANode: TJsonNode; out ARule: TDfmPropertyRule): Boolean;
var
  mIndex: Integer;
begin
  ARule := Default(TDfmPropertyRule);
  ARule.Severity := TRuleSeverity.Warning;
  ARule.IncludeDescendants := True;
  ARule.Fix := TDfmFixMode.Prompt;
  if ANode.Kind <> TJsonKind.Object_ then
  begin
    AReader.ReportNode(ANode, cTexts[TDfmPropertySettingsText.APropertyRuleMustBe].Text);
    Exit(False);
  end;
  ARule.ClassRange := TTextRange.Create(AReader.PositionAt(ANode.Start), AReader.PositionAt(ANode.Start + 1));
  ARule.PropertyRange := ARule.ClassRange;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    ReadRuleMember(AReader, ANode, mIndex, ARule);
  end;
  Result := CheckRule(AReader, ANode, ARule);
end;

/// <summary>Regeln aus der Liste ANode; ungültige meldet es und lässt sie weg.</summary>
procedure ReadDfmPropertyRulesList(AReader: TConfigurationReader; ANode: TJsonNode; var AValues: TDfmPropertySettings);
var
  mIndex: Integer;
  mRule: TDfmPropertyRule;
begin
  if ANode.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(ANode, cTexts[TDfmPropertySettingsText.DfmPropertyRulesMustBeAList].Text);
    Exit;
  end;
  AValues.Rules := nil;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    if ReadDfmPropertyRule(AReader, ANode[mIndex], mRule) then
    begin
      AValues.Rules := AValues.Rules + [mRule];
    end;
  end;
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadDfmPropertyRules(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TDfmPropertySettings;
begin
  mValues := TDfmPropertySettings.From(ASettings);
  ReadDfmPropertyRulesList(AReader, ANode, mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeDfmPropertyRules(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TDfmPropertySettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection =
    (Section: 'dfmPropertyRules'; Read: ReadDfmPropertyRules; Take: TakeDfmPropertyRules);

initialization
  TAtlasTextTables.Add('Rules.Internals.DfmProperties.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
