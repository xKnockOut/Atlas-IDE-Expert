/// <summary>Gespeicherte Code-Abfragen: Abschnitt queries von atlas.json (#1351).</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Query.SavedQueries.Settings;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract;

type
  /// <summary>Gespeicherte Code-Abfrage aus queries (#1351): Name, Abfrage, Beschreibung und, mit FailIfAny, die
  /// Regel query:&lt;Name&gt; mit Schweregrad und Meldung. In Message stehen Felder der Abfrage in geschweiften
  /// Klammern ({name}, {methods}).</summary>
  TSavedQuery = record
    Name: string;
    Query: string;
    Description: string;
    FailIfAny: Boolean;
    Severity: TRuleSeverity;
    /// <summary>Meldung je Treffer; '' = "{name}: Treffer der Abfrage {query}".</summary>
    Message: string;
    /// <summary>Stelle des Eintrags in atlas.json für Meldungen (#1351).</summary>
    Range: TTextRange;
    /// <summary>Stelle des Abfragetexts in atlas.json ab seinem ersten Zeichen ohne Leerraum: Spalte 1 der Abfrage
    /// liegt bei QueryRange.StartPos.</summary>
    QueryRange: TTextRange;
  end;

  /// <summary>Abschnitt queries (#1351).</summary>
  TSavedQuerySettings = record
    /// <summary>Gespeicherte Abfragen (queries, #1351), optional als Regel query:&lt;Name&gt;.</summary>
    Items: TArray<TSavedQuery>;
    /// <summary>Vorgaben des Abschnitts.</summary>
    class function Default: TSavedQuerySettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TSavedQuerySettings; static;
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
  cSection = 'queries';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TSavedQuerySettingsText =
    (TheNameOfAQuery, UnknownSeverityAllowedOffHint, UnknownEntryInASaved, ASavedQueryMustBe, ASavedQueryNeedsName,
    QueryNeedsQuery, QueriesMustBeAList, QueryAppearsTwiceTheFirst);

const
  cTexts: array[TSavedQuerySettingsText] of TAtlasText = (
    (De: 'Der Name einer Abfrage besteht aus Buchstaben, Ziffern, "-", "_" und "."';
     En: 'The name of a query consists of letters, digits, "-", "_" and "."'),
    (De: 'Unbekannter Schweregrad "%s"; erlaubt: off, hint, info, warning, error';
     En: 'Unknown severity "%s"; allowed: off, hint, info, warning, error'),
    (De: 'Unbekannte Angabe "%s" in einer gespeicherten Abfrage'; En: 'Unknown entry "%s" in a saved query'),
    (De: 'Eine gespeicherte Abfrage muss ein Objekt sein: { "name": …, "query": … }';
     En: 'A saved query must be an object: { "name": …, "query": … }'),
    (De: 'Eine gespeicherte Abfrage braucht "name"'; En: 'A saved query needs "name"'),
    (De: 'Abfrage "%s" braucht "query"'; En: 'Query "%s" needs "query"'),
    (De: '"queries" muss eine Liste von Abfragen sein'; En: '"queries" must be a list of queries'),
    (De: 'Abfrage "%s" ist doppelt; es gilt die erste'; En: 'Query "%s" appears twice; the first one applies'));

{$SCOPEDENUMS OFF}

{ TSavedQuerySettings }

class function TSavedQuerySettings.Default: TSavedQuerySettings;
begin
  Result.Items := nil;
end;

class function TSavedQuerySettings.From(const ASettings: TServerSettings): TSavedQuerySettings;
begin
  Result := TConfigurationPart<TSavedQuerySettings>.Get(ASettings, cSection, TSavedQuerySettings.Default);
end;

procedure TSavedQuerySettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TSavedQuerySettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Name einer Abfrage: Buchstaben, Ziffern, "-", "_" und ".".</summary>
function IsQueryName(const AName: string): Boolean;
var
  mChar: Char;
begin
  for mChar in AName do
  begin
    if not CharInSet(mChar, ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.']) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Liest den Namen (`name`) einer Abfrage; er ist Pflicht.</summary>
procedure ReadQueryName(AReader: TConfigurationReader; AValue: TJsonNode; var AQuery: TSavedQuery);
var
  mText: string;
begin
  if not AReader.ExpectString(AValue, 'name', mText) then
  begin
    Exit;
  end;
  AQuery.Name := Trim(mText);
  if not IsQueryName(AQuery.Name) then
  begin
    AReader.ReportNode(AValue, cTexts[TSavedQuerySettingsText.TheNameOfAQuery].Text);
    AQuery.Name := '';
  end;
end;

/// <summary>Liest den Text (`query`) einer Abfrage.</summary>
procedure ReadQueryText(AReader: TConfigurationReader; AValue: TJsonNode; var AQuery: TSavedQuery);
var
  mText: string;
begin
  if AReader.ExpectString(AValue, 'query', mText) then
  begin
    AQuery.Query := Trim(mText);
    AQuery.QueryRange := TTextRange.Create(AReader.PositionAt(AValue.Start + 1 + Length(mText) -
      Length(TrimLeft(mText))), AReader.PositionAt(AValue.Stop));
  end;
end;

/// <summary>Liest den Schweregrad (`severity`), mit dem eine Abfrage als Regel meldet.</summary>
procedure ReadQuerySeverity(AReader: TConfigurationReader; AValue: TJsonNode; var AQuery: TSavedQuery);
var
  mText: string;
begin
  if AReader.ExpectString(AValue, 'severity', mText) and (not TryParseRuleSeverity(mText, AQuery.Severity) or
    (AQuery.Severity = TRuleSeverity.Default)) then
  begin
    AReader.ReportNode(AValue, cTexts[TSavedQuerySettingsText.UnknownSeverityAllowedOffHint].Fmt([mText]));
    AQuery.Severity := TRuleSeverity.Warning;
  end;
end;

/// <summary>Liest ein einzelnes Glied einer Abfrage nach seinem Schlüssel.</summary>
procedure ReadQueryMember(AReader: TConfigurationReader; ANode: TJsonNode; AIndex: Integer;
  var AQuery: TSavedQuery);
var
  mKey: string;
begin
  mKey := ANode.Keys[AIndex];
  if mKey = 'name' then
  begin
    ReadQueryName(AReader, ANode[AIndex], AQuery);
  end
  else if mKey = 'query' then
  begin
    ReadQueryText(AReader, ANode[AIndex], AQuery);
  end
  else if mKey = 'description' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AQuery.Description);
  end
  else if mKey = 'failIfAny' then
  begin
    AReader.ExpectBoolean(ANode[AIndex], mKey, AQuery.FailIfAny);
  end
  else if mKey = 'severity' then
  begin
    ReadQuerySeverity(AReader, ANode[AIndex], AQuery);
  end
  else if mKey = 'message' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AQuery.Message);
  end
  else
  begin
    AReader.Report(ANode.KeyStarts[AIndex], ANode.KeyStarts[AIndex] + Length(mKey) + 2,
      cTexts[TSavedQuerySettingsText.UnknownEntryInASaved].Fmt([mKey]), False);
  end;
end;

/// <summary>Liest eine gespeicherte Abfrage samt ihrer Glieder.</summary>
function ReadSavedQuery(AReader: TConfigurationReader; ANode: TJsonNode; out AQuery: TSavedQuery): Boolean;
var
  mIndex: Integer;
begin
  AQuery := Default(TSavedQuery);
  AQuery.Severity := TRuleSeverity.Warning;
  if ANode.Kind <> TJsonKind.Object_ then
  begin
    AReader.ReportNode(ANode, cTexts[TSavedQuerySettingsText.ASavedQueryMustBe].Text);
    Exit(False);
  end;
  AQuery.Range := TTextRange.Create(AReader.PositionAt(ANode.Start), AReader.PositionAt(ANode.Start + 1));
  for mIndex := 0 to ANode.Count - 1 do
  begin
    ReadQueryMember(AReader, ANode, mIndex, AQuery);
  end;
  if AQuery.Name = '' then
  begin
    AReader.ReportNode(ANode, cTexts[TSavedQuerySettingsText.ASavedQueryNeedsName].Text);
  end
  else if AQuery.Query = '' then
  begin
    AReader.ReportNode(ANode, cTexts[TSavedQuerySettingsText.QueryNeedsQuery].Fmt([AQuery.Name]));
  end;
  Result := (AQuery.Name <> '') and (AQuery.Query <> '');
end;

/// <summary>Gibt es schon eine Abfrage dieses Namens (ohne Groß- und Kleinschreibung)?</summary>
function HasQuery(const AQueries: TArray<TSavedQuery>; const AName: string): Boolean;
var
  mQuery: TSavedQuery;
begin
  for mQuery in AQueries do
  begin
    if SameText(mQuery.Name, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Liest den Abschnitt ANode in AValues; Ungültiges meldet es und lässt es weg.</summary>
procedure ReadQueriesValues(AReader: TConfigurationReader; ANode: TJsonNode; var AValues: TSavedQuerySettings);
var
  mIndex: Integer;
  mQuery: TSavedQuery;
begin
  if ANode.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(ANode, cTexts[TSavedQuerySettingsText.QueriesMustBeAList].Text);
    Exit;
  end;
  AValues.Items := nil;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    if not ReadSavedQuery(AReader, ANode[mIndex], mQuery) then
    begin
      Continue;
    end;
    // Der Name ist die Kennung der Regel query:<name> und von --query @<name>: zweimal derselbe wäre mehrdeutig.
    if HasQuery(AValues.Items, mQuery.Name) then
    begin
      AReader.ReportNode(ANode[mIndex], cTexts[TSavedQuerySettingsText.QueryAppearsTwiceTheFirst].Fmt([mQuery.Name]));
    end
    else
    begin
      AValues.Items := AValues.Items + [mQuery];
    end;
  end;
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadQueries(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TSavedQuerySettings;
begin
  mValues := TSavedQuerySettings.From(ASettings);
  ReadQueriesValues(AReader, ANode, mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeQueries(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TSavedQuerySettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'queries'; Read: ReadQueries; Take: TakeQueries);

initialization
  TAtlasTextTables.Add('Atlas.Common.Query.SavedQueries.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
