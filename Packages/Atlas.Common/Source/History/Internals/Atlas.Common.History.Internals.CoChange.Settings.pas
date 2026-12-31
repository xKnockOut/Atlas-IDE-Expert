/// <summary>Einstellungen der Begleitänderungen: Abschnitt coChange von atlas.json (#3921).</summary>
/// <remarks>
/// Rolle Root. Eine Regel nennt mit "when" ein Muster (Glob relativ
/// zum Ordner von atlas.json) und mit "then" ein Muster oder eine Liste von Mustern der Dateien, die mitgeändert werden
/// müssen; "match" "any" (Vorgabe: eine genügt) oder "all" (zu jedem Muster eine), "why" Grund oder nächster Schritt.
/// Eine Regel ohne "when" oder ohne "then" ist ein Fehler und entfällt; unbekannte Angaben sind Warnungen. Geprüft wird
/// gegen die geänderten Dateien laut Versionsverwaltung (Atlas.Common.History.CoChange). Die Unit
/// meldet den Abschnitt bei TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.History.Internals.CoChange.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Regel aus coChange (#3921): Wird eine Datei geändert, auf die When passt, muss auch eine Datei
  /// geändert sein, auf die ein Muster aus Partners passt (MatchAll: zu jedem Muster eine).</summary>
  TCoChangeRule = record
    /// <summary>Glob relativ zum Ordner der Konfiguration (*, **, ?), "/" oder "".</summary>
    When: string;
    /// <summary>Muster der Dateien, die mitgeändert werden müssen ("then"), wie When.</summary>
    Partners: TArray<string>;
    /// <summary>True bei match "all": jedes Muster braucht eine geänderte Datei; sonst genügt eine.</summary>
    MatchAll: Boolean;
    /// <summary>Stelle in der Liste der atlas.json ab 0, samt der ungültigen Regeln davor; die Meldung nennt sie.
    /// </summary>
    Index: Integer;
    /// <summary>Grund oder nächster Schritt für die Meldung; '' ohne.</summary>
    Why: string;
  end;

  /// <summary>Abschnitt coChange (#3921).</summary>
  TCoChangeSettings = record
    /// <summary>Regeln in der Reihenfolge der Datei.</summary>
    Rules: TArray<TCoChangeRule>;
    /// <summary>Vorgabe: keine Regeln.</summary>
    class function Default: TCoChangeSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TCoChangeSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'coChange';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TCoChangeSettingsText =
    (MustBeAList, ARuleIsAnObject, UnknownEntry, RuleWithoutWhen, RuleWithoutThen, ThenIsTextOrList, MatchIsAnyOrAll);

const
  cTexts: array[TCoChangeSettingsText] of TAtlasText = (
    (De: '"coChange" muss eine Liste von Regeln sein'; En: '"coChange" must be a list of rules'),
    (De: 'Eine Regel von "coChange" ist ein Objekt mit "when", "then", "match" und "why"';
     En: 'A rule of "coChange" is an object with "when", "then", "match" and "why"'),
    (De: 'Unbekannte Angabe "%s" in einer Regel von "coChange"'; En: 'Unknown entry "%s" in a rule of "coChange"'),
    (De: 'Regel ohne "when" (Muster der geänderten Datei, z. B. "README.md")';
     En: 'Rule without "when" (pattern of the changed file, e.g. "README.md")'),
    (De: 'Regel ohne "then" (Muster der Dateien, die mitgeändert werden müssen)';
     En: 'Rule without "then" (pattern of the files that must change as well)'),
    (De: '"then" ist ein Muster oder eine Liste von Mustern'; En: '"then" is a pattern or a list of patterns'),
    (De: '"match" ist "any" oder "all"'; En: '"match" is "any" or "all"'));

{$SCOPEDENUMS OFF}

{ TCoChangeSettings }

class function TCoChangeSettings.Default: TCoChangeSettings;
begin
  Result.Rules := nil;
end;

class function TCoChangeSettings.From(const ASettings: TServerSettings): TCoChangeSettings;
begin
  Result := TConfigurationPart<TCoChangeSettings>.Get(ASettings, cSection, TCoChangeSettings.Default);
end;

procedure TCoChangeSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TCoChangeSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Nicht leere Muster aus AItems ohne Leerraum am Rand.</summary>
function TrimmedPatterns(const AItems: TArray<string>): TArray<string>;
var
  mItem: string;
begin
  Result := nil;
  for mItem in AItems do
  begin
    if Trim(mItem) <> '' then
    begin
      Result := Result + [Trim(mItem)];
    end;
  end;
end;

/// <summary>"then": ein Muster als Text oder eine Liste von Mustern.</summary>
procedure ReadPartners(AReader: TConfigurationReader; AValue: TJsonNode; var AEntry: TCoChangeRule);
var
  mItems: TArray<string>;
begin
  mItems := nil;
  if AValue.Kind = TJsonKind.String_ then
  begin
    mItems := [AValue.Value];
  end
  else if AValue.Kind = TJsonKind.Array_ then
  begin
    AReader.ExpectStrings(AValue, 'then', cTexts[TCoChangeSettingsText.ThenIsTextOrList].Text, mItems);
  end
  else
  begin
    AReader.ReportNode(AValue, cTexts[TCoChangeSettingsText.ThenIsTextOrList].Text);
  end;
  AEntry.Partners := TrimmedPatterns(mItems);
end;

procedure ReadMatch(AReader: TConfigurationReader; AValue: TJsonNode; var AEntry: TCoChangeRule);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, 'match', ['any', 'all'], cTexts[TCoChangeSettingsText.MatchIsAnyOrAll].Text,
    mIndex) then
  begin
    AEntry.MatchAll := mIndex = 1;
  end;
end;

/// <summary>Glied AIndex einer Regel.</summary>
procedure ReadRuleMember(AReader: TConfigurationReader; ANode: TJsonNode; AIndex: Integer; var AEntry: TCoChangeRule);
var
  mKey: string;
begin
  mKey := ANode.Keys[AIndex];
  if mKey = 'when' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.When);
  end
  else if mKey = 'then' then
  begin
    ReadPartners(AReader, ANode[AIndex], AEntry);
  end
  else if mKey = 'match' then
  begin
    ReadMatch(AReader, ANode[AIndex], AEntry);
  end
  else if mKey = 'why' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.Why);
  end
  else
  begin
    AReader.Report(ANode.KeyStarts[AIndex], ANode.KeyStarts[AIndex] + Length(mKey) + 2,
      cTexts[TCoChangeSettingsText.UnknownEntry].Fmt([mKey]), False);
  end;
end;

/// <summary>Eine Regel; False, wenn sie unbrauchbar ist (kein Objekt, ohne "when" oder "then").</summary>
function ReadRule(AReader: TConfigurationReader; ANode: TJsonNode; out AEntry: TCoChangeRule): Boolean;
var
  mIndex: Integer;
begin
  AEntry := Default(TCoChangeRule);
  if ANode.Kind <> TJsonKind.Object_ then
  begin
    AReader.ReportNode(ANode, cTexts[TCoChangeSettingsText.ARuleIsAnObject].Text);
    Exit(False);
  end;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    ReadRuleMember(AReader, ANode, mIndex, AEntry);
  end;
  AEntry.When := Trim(AEntry.When);
  AEntry.Why := Trim(AEntry.Why);
  if AEntry.When = '' then
  begin
    AReader.ReportNode(ANode, cTexts[TCoChangeSettingsText.RuleWithoutWhen].Text);
    Exit(False);
  end;
  Result := Length(AEntry.Partners) > 0;
  if not Result then
  begin
    AReader.ReportNode(ANode, cTexts[TCoChangeSettingsText.RuleWithoutThen].Text);
  end;
end;

/// <summary>Regeln aus der Liste ANode; ungültige meldet es und lässt sie weg.</summary>
procedure ReadCoChangeList(AReader: TConfigurationReader; ANode: TJsonNode; var AValues: TCoChangeSettings);
var
  mIndex: Integer;
  mEntry: TCoChangeRule;
begin
  if ANode.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(ANode, cTexts[TCoChangeSettingsText.MustBeAList].Text);
    Exit;
  end;
  AValues.Rules := nil;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    if ReadRule(AReader, ANode[mIndex], mEntry) then
    begin
      mEntry.Index := mIndex;
      AValues.Rules := AValues.Rules + [mEntry];
    end;
  end;
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadCoChange(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TCoChangeSettings;
begin
  mValues := TCoChangeSettings.From(ASettings);
  ReadCoChangeList(AReader, ANode, mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeCoChange(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TCoChangeSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'coChange'; Read: ReadCoChange; Take: TakeCoChange);

initialization
  TAtlasTextTables.Add('Atlas.Common.History.Internals.CoChange.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
