/// <summary>Import der Einstellungen (#723): Datei lesen, Migration, Vorschau und Prüfung.</summary>
unit Atlas.IDE.Base.Framework.SettingsTools.Import;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Settings.Catalog,
  Atlas.IDE.Base.Framework.SettingsTools.Shared;

type
  /// <summary>Was die Vorschau für jeden Schlüssel braucht.</summary>
  TPreviewContext = record
    Catalog: TAtlasSettingsCatalog;
    Values: TStateValues;
    Areas: TArray<string>;
    Folders: TUserFolders;
  end;

/// <summary>Schlüssel und Werte (als JSON-Text) aus ASettings an AFile anhängen.</summary>
procedure AddSettingPairs(ASettings: TJSONObject; var AFile: TAtlasSettingsFile);

/// <summary>Kopf der Datei (Version, Name, Beschreibung, Modus, Bereiche) aus ARoot in AFile lesen.</summary>
procedure ReadFileHeader(ARoot: TJSONObject; var AFile: TAtlasSettingsFile);

/// <summary>Fehler im Aufbau der Datei; '' ohne Fehler.</summary>
function FileError(ARoot: TJSONObject; ASettings: TJSONValue): string;

/// <summary>Bereiche der Vorschau: die gewählten AAreas, ohne Wahl die der Datei, ohne beides alle.</summary>
function PreviewAreas(ACatalog: TAtlasSettingsCatalog; const AFile: TAtlasSettingsFile;
  const AAreas: TArray<string>): TArray<string>;

/// <summary>Eintrag der Vorschau für den Schlüssel AKeyIndex der Datei; False, wenn er nicht dazugehört.</summary>
function FileItem(const AContext: TPreviewContext; const AFile: TAtlasSettingsFile; AKeyIndex: Integer;
  out AItem: TAtlasImportItem): Boolean;

/// <summary>Einträge zum Zurücksetzen: geänderte Einstellungen der Bereiche AAreas, die die Datei nicht
/// enthält.</summary>
function ResetItems(ACatalog: TAtlasSettingsCatalog; AValues: TStateValues; const ASeen: TArray<Boolean>;
  const AAreas: TArray<string>): TArray<TAtlasImportItem>;

/// <summary>Einträge markieren, die atlas.json des Projekts oder die Projektdatei .atlas überdeckt.</summary>
procedure MarkCovered(ACatalog: TAtlasSettingsCatalog; const AProjectText, ATeamText: string;
  var AItems: TArray<TAtlasImportItem>);

/// <summary>Meldungen zum Kopf der Datei: Format- und Schemaversion, Modus, unbekannte Bereiche.</summary>
function HeaderIssues(ACatalog: TAtlasSettingsCatalog; const ASource: TAtlasSettingsFile): TArray<string>;

/// <summary>Meldungen zu einem Schlüssel: unbekannt, veraltet oder ungültiger Wert.</summary>
function KeyIssues(ACatalog: TAtlasSettingsCatalog; const AKey, AValue: string): TArray<string>;

implementation

uses
  System.Generics.Defaults,
  Atlas.Plugin.Settings.JsonText,
  Atlas.Plugin.Settings.QueryMigration,
  Atlas.Plugin.Localization.Language,
  Atlas.Text.Json;

procedure AddSettingPairs(ASettings: TJSONObject; var AFile: TAtlasSettingsFile);
var
  mPair: TJSONPair;
begin
  for mPair in ASettings do
  begin
    AFile.Keys := AFile.Keys + [mPair.JsonString.Value];
    AFile.Values := AFile.Values + [ValueText(mPair.JsonValue)];
  end;
end;

procedure ReadFileHeader(ARoot: TJSONObject; var AFile: TAtlasSettingsFile);
begin
  AFile.FormatVersion := TJsonRead.Int(ARoot, 'formatVersion');
  AFile.SchemaVersion := TJsonRead.Int(ARoot, 'schemaVersion');
  AFile.AtlasVersion := TJsonRead.StrictText(ARoot, 'atlasVersion');
  AFile.Name := TJsonRead.StrictText(ARoot, 'name');
  AFile.NameEn := TJsonRead.StrictText(ARoot, 'nameEn');
  AFile.Description := TJsonRead.StrictText(ARoot, 'description');
  AFile.DescriptionEn := TJsonRead.StrictText(ARoot, 'descriptionEn');
  AFile.Mode := TJsonRead.StrictText(ARoot, 'mode');
  AFile.Backup := IsTrue(ARoot.GetValue('backup'));
  AFile.Areas := TJsonRead.Strings(ARoot.GetValue('areas'));
end;

/// <summary>Grund, warum ARoot keine Exportdatei ist; '' wenn sie eine ist.</summary>
function FileError(ARoot: TJSONObject; ASettings: TJSONValue): string;
begin
  Result := '';
  if ASettings = nil then
  begin
    // Ältere Datei: flache Liste von Registry-Namen (Werte 0/1, Zahlen, Text); mit "format" fehlt "settings".
    if ARoot.GetValue('format') <> nil then
    begin
      Result := UiText(TTransferText.WithoutSettings);
    end;
  end
  else if not (ASettings is TJSONObject) then
  begin
    Result := UiText(TTransferText.SettingsIsNotAnObject);
  end
  else if (ARoot.GetValue('format') <> nil) and (TJsonRead.StrictText(ARoot, 'format') <> cTransferFormatName) then
  begin
    Result := UiText(TTransferText.OtherFormat) + TJsonRead.StrictText(ARoot, 'format');
  end;
end;

/// <summary>Wert an APath in ARoot als Anzeige; '' ohne.</summary>
function ProjectValue(ARoot: TJSONObject; const APath: string): string;
begin
  Result := '';
  if (ARoot = nil) or (APath = '') then
  begin
    Exit;
  end;
  Result := TAtlasJsonText.ValueAt(ARoot, APath);
  if Result <> '' then
  begin
    Result := TAtlasJsonValues.Display(Result);
  end;
end;

type
  /// <summary>Früherer Wahrheitswert, der heute eine Auswahl ist: Name der Einstellung, Wert für aus und an.
  /// </summary>
  TBoolChoiceMigration = record
    Name: string;
    OffValue: string;
    OnValue: string;
  end;

const
  // hints.xmlDocFull (#654) → hints.xmlDocExpand (#770); problems.live (#909) → problems.update (an = live, aus =
  // save); outline.alphabetical (#537) → outline.sort (#2580).
  cBoolChoiceMigrations: array[0..2] of TBoolChoiceMigration = (
    (Name: 'XmlDocExpand'; OffValue: 'collapsed'; OnValue: 'expanded'),
    (Name: 'ProblemsUpdate'; OffValue: 'save'; OnValue: 'live'),
    (Name: 'OutlineSort'; OffValue: 'source'; OnValue: 'alphabetical'));

/// <summary>Wahrheitswert (auch 0/1) einer Einstellung, die heute eine Auswahl ist, als deren Wert; False sonst.
/// </summary>
function MigratedChoice(const AEntry: TAtlasCatalogEntry; AValue: TJSONValue; out AJson: string): Boolean;
var
  mMigration: TBoolChoiceMigration;
begin
  Result := False;
  if not ((AValue is TJSONBool) or (AValue is TJSONNumber)) then
  begin
    Exit;
  end;
  for mMigration in cBoolChoiceMigrations do
  begin
    if AEntry.Name = mMigration.Name then
    begin
      AJson := '"' + mMigration.OffValue + '"';
      if IsTrue(AValue) or ((AValue is TJSONNumber) and (TJSONNumber(AValue).AsInt <> 0)) then
      begin
        AJson := '"' + mMigration.OnValue + '"';
      end;
      Exit(True);
    end;
  end;
end;

/// <summary>Umrechnung älterer Werte; False, wenn AValue keine braucht.</summary>
function MigratedValue(const AEntry: TAtlasCatalogEntry; AValue: TJSONValue; out AJson: string): Boolean;
begin
  Result := True;
  if (AEntry.Kind = akBoolean) and (AValue is TJSONNumber) then
  begin
    AJson := TJsonText.Bool(TJSONNumber(AValue).AsInt <> 0);
    Exit;
  end;
  if MigratedChoice(AEntry, AValue, AJson) then
  begin
    Exit;
  end;
  // issues.query (#765, #1280) war eine einzelne Abfrage; issues.queries (#1262) ist eine Liste, in die sie als
  // „Standard“ kommt.
  Result := (AEntry.Name = TAtlasSettingsQueryMigrations.cSettingName) and (AValue is TJSONString);
  if Result then
  begin
    AJson := TAtlasSettingsQueryMigrations.WithLegacy('[]', TJSONString(AValue).Value);
  end;
end;

/// <summary>Wert für AEntry umrechnen: 0/1 für Wahrheitswerte; mit AExpand Pfadmakros ausschreiben.</summary>
function Migrate(const AEntry: TAtlasCatalogEntry; const AJson: string; const AFolders: TUserFolders;
  AExpand: Boolean; var AMigrated: Boolean): string;
var
  mValue, mMapped: TJSONValue;
  mJson: string;
  mUnused: Boolean;
begin
  Result := AJson;
  mValue := TAtlasJsonValues.Parse(AJson);
  if mValue = nil then
  begin
    Exit;
  end;
  try
    // False lässt AJson unbestimmt, deshalb eine eigene Variable.
    if MigratedValue(AEntry, mValue, mJson) then
    begin
      AMigrated := True;
      Exit(mJson);
    end;
    if not AExpand then
    begin
      Exit;
    end;
    mUnused := False;
    mMapped := MapStrings(mValue, AFolders, True, mUnused);
    try
      Result := ValueText(mMapped);
    finally
      mMapped.Free;
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>Bereiche der Vorschau: gewählt, sonst die der Datei, sonst alle.</summary>
function PreviewAreas(ACatalog: TAtlasSettingsCatalog; const AFile: TAtlasSettingsFile;
  const AAreas: TArray<string>): TArray<string>;
var
  mArea: string;
begin
  Result := nil;
  for mArea in ACatalog.AreaIds do
  begin
    if Contains(AAreas, mArea) or ((Length(AAreas) = 0) and
      ((Length(AFile.Areas) = 0) or Contains(AFile.Areas, mArea))) then
    begin
      Result := Result + [mArea];
    end;
  end;
end;

/// <summary>Status eines bekannten, übertragbaren Werts nach der Migration.</summary>
function ValueStatus(ACatalog: TAtlasSettingsCatalog; const AEntry: TAtlasCatalogEntry;
  var AItem: TAtlasImportItem): TAtlasImportStatus;
begin
  if not ACatalog.ValidValue(AEntry, AItem.NewJson, AItem.Issues) then
  begin
    Result := isInvalid;
  end
  else if (AItem.CurrentJson <> '') and TAtlasJsonValues.Same(AItem.CurrentJson, AItem.NewJson) then
  begin
    Result := isSame;
  end
  else if (AItem.CurrentJson = '') and (AEntry.DefaultJson <> '') and
    TAtlasJsonValues.Same(AEntry.DefaultJson, AItem.NewJson) then
  begin
    Result := isSame;
  end
  else
  begin
    Result := isChange;
  end;
end;

/// <summary>Status eines Werts im Katalog: übersprungen, Platzhalter oder nach Migration und Prüfung.</summary>
procedure ResolveItem(ACatalog: TAtlasSettingsCatalog; const AEntry: TAtlasCatalogEntry; ABackup: Boolean;
  const AFolders: TUserFolders; var AItem: TAtlasImportItem);
begin
  if not AEntry.Transferable and not ABackup then
  begin
    AItem.Status := isSkipped;
  end
  else if TAtlasJsonValues.Same(AItem.NewJson, TJsonText.Quote(cTransferSecretPlaceholder)) then
  begin
    AItem.Status := isSecret;
  end
  else
  begin
    // Eine Sicherung kommt zurück, wie sie geschrieben wurde: Ihre Makros standen schon in der Einstellung.
    AItem.NewJson := Migrate(AEntry, AItem.NewJson, AFolders, not ABackup, AItem.Migrated);
    AItem.Status := ValueStatus(ACatalog, AEntry, AItem);
  end;
end;

/// <summary>Eintrag zu Schlüssel AKeyIndex der Datei; False, wenn er außerhalb der Bereiche liegt. AItem.Entry:
/// Index im Katalog bzw. -1.</summary>
function FileItem(const AContext: TPreviewContext; const AFile: TAtlasSettingsFile; AKeyIndex: Integer;
  out AItem: TAtlasImportItem): Boolean;
var
  mEntry: TAtlasCatalogEntry;
  mMigrated: Boolean;
begin
  AItem := Default(TAtlasImportItem);
  AItem.SourceKey := AFile.Keys[AKeyIndex];
  AItem.Key := AItem.SourceKey;
  AItem.NewJson := AFile.Values[AKeyIndex];
  mMigrated := False;
  AItem.Entry := AContext.Catalog.Resolve(AItem.SourceKey, mMigrated);
  if AItem.Entry < 0 then
  begin
    AItem.Status := isUnknown;
    if AContext.Catalog.IsProjectPath(AItem.SourceKey) then
    begin
      AItem.Status := isSkipped;
    end;
    Exit(True);
  end;
  mEntry := AContext.Catalog[AItem.Entry];
  Result := Contains(AContext.Areas, mEntry.Area);
  if not Result then
  begin
    Exit;
  end;
  AItem.Key := mEntry.Key;
  AItem.Area := mEntry.Area;
  AItem.Migrated := mMigrated;
  AItem.CurrentJson := AContext.Values.Get(AItem.Entry);
  ResolveItem(AContext.Catalog, mEntry, AFile.Backup, AContext.Folders, AItem);
end;

/// <summary>Ersetzen: was in den Bereichen fehlt und geändert ist, geht auf den Standard.</summary>
function ResetItems(ACatalog: TAtlasSettingsCatalog; AValues: TStateValues; const ASeen: TArray<Boolean>;
  const AAreas: TArray<string>): TArray<TAtlasImportItem>;
var
  mIndex: Integer;
  mItem: TAtlasImportItem;
begin
  Result := nil;
  for mIndex := 0 to ACatalog.Count - 1 do
  begin
    if ASeen[mIndex] or not ACatalog[mIndex].Transferable or not Contains(AAreas, ACatalog[mIndex].Area) or
      not Modified(ACatalog, AValues, mIndex) then
    begin
      Continue;
    end;
    mItem := Default(TAtlasImportItem);
    mItem.Entry := mIndex;
    mItem.Key := ACatalog[mIndex].Key;
    mItem.Area := ACatalog[mIndex].Area;
    mItem.CurrentJson := AValues.Get(mIndex);
    if ACatalog[mIndex].Source = asPlugin then
    begin
      mItem.NewJson := CatalogDefaultJson(ACatalog, mIndex);
    end;
    mItem.Status := isReset;
    Result := Result + [mItem];
  end;
end;

/// <summary>Projektwerte, die die Einstellung überdecken: "atlas.json: pfad = wert; .atlas: …".</summary>
function CoveredText(const AEntry: TAtlasCatalogEntry; AProject, ATeam: TJSONObject): string;
var
  mValue: string;
begin
  Result := '';
  mValue := ProjectValue(AProject, AEntry.ProjectPath);
  if mValue <> '' then
  begin
    Result := 'atlas.json: ' + AEntry.ProjectPath + ' = ' + mValue;
  end;
  mValue := ProjectValue(ATeam, AEntry.TeamPath);
  if mValue = '' then
  begin
    Exit;
  end;
  if Result <> '' then
  begin
    Result := Result + '; ';
  end;
  Result := Result + '.atlas: ' + AEntry.TeamPath + ' = ' + mValue;
end;

/// <summary>Überdeckung aus atlas.json und .atlas und die Vorauswahl.</summary>
procedure MarkCovered(ACatalog: TAtlasSettingsCatalog; const AProjectText, ATeamText: string;
  var AItems: TArray<TAtlasImportItem>);
var
  mProject, mTeam: TJSONObject;
  mIndex: Integer;
begin
  mProject := TAtlasJsonText.Parse(AProjectText);
  mTeam := TAtlasJsonText.Parse(ATeamText);
  try
    for mIndex := 0 to High(AItems) do
    begin
      if AItems[mIndex].Entry >= 0 then
      begin
        AItems[mIndex].Covered := CoveredText(ACatalog[AItems[mIndex].Entry], mProject, mTeam);
      end;
      AItems[mIndex].Selected := AItems[mIndex].Selectable;
    end;
  finally
    mTeam.Free;
    mProject.Free;
  end;
end;

/// <summary>Kopf der Datei: Versionen, Modus und Bereiche.</summary>
function HeaderIssues(ACatalog: TAtlasSettingsCatalog; const ASource: TAtlasSettingsFile): TArray<string>;
var
  mArea: string;
begin
  Result := nil;
  if ASource.FormatVersion <> cTransferFormatVersion then
  begin
    Result := Result + [UiText(TTransferText.FormatVersionExpected) + IntToStr(cTransferFormatVersion)];
  end;
  if ASource.SchemaVersion <> ACatalog.Version then
  begin
    Result := Result + [UiText(TTransferText.SchemaVersionExpected) + IntToStr(ACatalog.Version)];
  end;
  if (ASource.Mode <> '') and (ASource.Mode <> 'merge') and (ASource.Mode <> 'replace') then
  begin
    Result := Result + [UiText(TTransferText.ModeMergeOrReplace)];
  end;
  for mArea in ASource.Areas do
  begin
    if not ACatalog.HasArea(mArea) then
    begin
      Result := Result + [UiText(TTransferText.AreasUnknownArea) + mArea];
    end;
  end;
end;

/// <summary>Ein Schlüssel der Datei: bekannt, aktuell, übertragbar und mit gültigem Wert.</summary>
function KeyIssues(ACatalog: TAtlasSettingsCatalog; const AKey, AValue: string): TArray<string>;
var
  mEntry: Integer;
  mMigrated: Boolean;
begin
  Result := nil;
  mEntry := ACatalog.Resolve(AKey, mMigrated);
  if mEntry < 0 then
  begin
    Result := [AKey + UiText(TTransferText.UnknownKey)];
  end
  else if mMigrated then
  begin
    Result := [AKey + UiText(TTransferText.OutdatedKeyCorrectIs) + ACatalog[mEntry].Key];
  end
  else if not ACatalog[mEntry].Transferable then
  begin
    Result := [AKey + UiText(TTransferText.IsNotTransferred)];
  end
  // Ungültig: die Meldungen der Schemaprüfung.
  else if ACatalog.ValidValue(ACatalog[mEntry], AValue, Result) then
  begin
    Result := nil;
  end;
end;

end.
