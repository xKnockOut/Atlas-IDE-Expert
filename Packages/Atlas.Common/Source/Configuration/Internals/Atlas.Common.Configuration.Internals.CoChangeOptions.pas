/// <summary>Leser des Abschnitts coChange von atlas.json (#3921): Regeln für Dateien, die mitgeändert werden
/// müssen.</summary>
/// <remarks>
/// Abschnitt "coChange" von atlas.json (#3921): Begleitänderungen. Eine Regel nennt mit "when" ein Muster (Glob relativ
/// zum Ordner von atlas.json) und mit "then" ein Muster oder eine Liste von Mustern der Dateien, die mitgeändert werden
/// müssen; "match" "any" (Vorgabe: eine genügt) oder "all" (zu jedem Muster eine), "why" Grund oder nächster Schritt.
/// Eine Regel ohne "when" oder ohne "then" ist ein Fehler und entfällt; unbekannte Angaben sind Warnungen. Geprüft wird
/// gegen die geänderten Dateien laut Versionsverwaltung (Atlas.Common.History.CoChange).</remarks>
unit Atlas.Common.Configuration.Internals.CoChangeOptions;

interface

uses
  Atlas.Common.Configuration.Internals.Reader;

/// <summary>Abschnitte dieser Unit.</summary>
function CoChangeSections: TArray<TConfigurationSection>;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Internals.JsonTree,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TCoChangeOptionsText = (MustBeAList, ARuleIsAnObject, UnknownEntry, RuleWithoutWhen, RuleWithoutThen, ThenIsTextOrList,
    MatchIsAnyOrAll);

const
  cTexts: array[TCoChangeOptionsText] of TAtlasText = (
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
    AReader.ExpectStrings(AValue, 'then', cTexts[TCoChangeOptionsText.ThenIsTextOrList].Text, mItems);
  end
  else
  begin
    AReader.ReportNode(AValue, cTexts[TCoChangeOptionsText.ThenIsTextOrList].Text);
  end;
  AEntry.Partners := TrimmedPatterns(mItems);
end;

procedure ReadMatch(AReader: TConfigurationReader; AValue: TJsonNode; var AEntry: TCoChangeRule);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, 'match', ['any', 'all'], cTexts[TCoChangeOptionsText.MatchIsAnyOrAll].Text,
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
      cTexts[TCoChangeOptionsText.UnknownEntry].Fmt([mKey]), False);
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
    AReader.ReportNode(ANode, cTexts[TCoChangeOptionsText.ARuleIsAnObject].Text);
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
    AReader.ReportNode(ANode, cTexts[TCoChangeOptionsText.RuleWithoutWhen].Text);
    Exit(False);
  end;
  Result := Length(AEntry.Partners) > 0;
  if not Result then
  begin
    AReader.ReportNode(ANode, cTexts[TCoChangeOptionsText.RuleWithoutThen].Text);
  end;
end;

procedure ReadCoChange(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mIndex: Integer;
  mEntry: TCoChangeRule;
begin
  if ANode.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(ANode, cTexts[TCoChangeOptionsText.MustBeAList].Text);
    Exit;
  end;
  ASettings.CoChange := nil;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    if ReadRule(AReader, ANode[mIndex], mEntry) then
    begin
      mEntry.Index := mIndex;
      ASettings.CoChange := ASettings.CoChange + [mEntry];
    end;
  end;
end;

procedure TakeCoChange(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  ATarget.CoChange := ASource.CoChange;
end;

const
  cSections: array[0..0] of TConfigurationSection = (
    (Section: 'coChange'; Read: ReadCoChange; Take: TakeCoChange)
  );

function CoChangeSections: TArray<TConfigurationSection>;
begin
  Result := SectionList(cSections);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Configuration.Internals.CoChangeOptions', cTexts);

end.
