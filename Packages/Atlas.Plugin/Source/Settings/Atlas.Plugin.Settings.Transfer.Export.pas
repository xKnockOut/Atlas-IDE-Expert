/// <summary>Export der Einstellungen: Bereiche, Zeilen und Text von atlas-settings.json.</summary>
/// <remarks>
/// Export der Einstellungen (#723): Bereiche, Zeilen und Text von atlas-settings.json.
/// </remarks>
unit Atlas.Plugin.Settings.Transfer.Export;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Settings.Transfer.Shared;

/// <summary>Bereiche für den Export: die gewählten aus AOptions, ohne Wahl alle, in Katalogreihenfolge.</summary>
function ExportAreas(ACatalog: TAtlasSettingsCatalog; const AOptions: TAtlasExportOptions): TArray<string>;

/// <summary>Aktueller Wert des Eintrags AIndex für den Export; False, wenn er ohne ABackup nicht geändert ist oder
/// fehlt.</summary>
function ExportCurrent(ACatalog: TAtlasSettingsCatalog; AValues: TStateValues; AIndex: Integer; ABackup: Boolean;
  out ACurrent: string): Boolean;

/// <summary>Zeile des Eintrags AEntry mit Wert AValue; Benutzerordner werden zu Pfadmakros, Geheimnisse nach
/// AOptions.</summary>
function ExportLine(const AEntry: TAtlasCatalogEntry; AValue: TJSONValue; const AOptions: TAtlasExportOptions;
  const AFolders: TUserFolders; var AResult: TAtlasExportResult; out ALine: string): Boolean;

/// <summary>Ganzer Text von atlas-settings.json mit Kopf, Bereichen AAreas und Zeilen ALines.</summary>
function ExportText(ACatalog: TAtlasSettingsCatalog; const AAreas, ALines: TArray<string>; ABackup: Boolean): string;

implementation

uses
  System.Generics.Defaults,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Settings.JsonText,
  Atlas.Plugin.Settings.QueryMigration,
  Atlas.Plugin.Localization.Language,
  Atlas.Text.Json;

function ExportAreas(ACatalog: TAtlasSettingsCatalog; const AOptions: TAtlasExportOptions): TArray<string>;
var
  mArea: string;
begin
  Result := nil;
  for mArea in ACatalog.AreaIds do
  begin
    if (Length(AOptions.Areas) = 0) or Contains(AOptions.Areas, mArea) then
    begin
      Result := Result + [mArea];
    end;
  end;
end;

/// <summary>Wert für den Export: in der Sicherung jeder gesetzte, sonst nur geänderte.</summary>
function ExportCurrent(ACatalog: TAtlasSettingsCatalog; AValues: TStateValues; AIndex: Integer; ABackup: Boolean;
  out ACurrent: string): Boolean;
begin
  ACurrent := '';
  if not ABackup and not Modified(ACatalog, AValues, AIndex) then
  begin
    Exit(False);
  end;
  ACurrent := AValues.Get(AIndex);
  Result := ACurrent <> '';
end;

procedure AddOmission(var AResult: TAtlasExportResult; const AKey: string; AReason: TAtlasOmitReason);
var
  mOmission: TAtlasExportOmission;
begin
  mOmission.Key := AKey;
  mOmission.Reason := AReason;
  AResult.Omitted := AResult.Omitted + [mOmission];
end;

/// <summary>Zeile "key": wert der Exportdatei; False, wenn der Wert ausgelassen wird (in AResult vermerkt).
/// </summary>
function ExportLine(const AEntry: TAtlasCatalogEntry; AValue: TJSONValue; const AOptions: TAtlasExportOptions;
  const AFolders: TUserFolders; var AResult: TAtlasExportResult; out ALine: string): Boolean;
var
  mMapped: TJSONValue;
  mHasUser: Boolean;
begin
  ALine := '    ' + TJsonText.Quote(AEntry.Key) + ': ';
  if AOptions.Backup then
  begin
    ALine := ALine + ValueText(AValue);
    Exit(True);
  end;
  if HasSecret(AValue, LastSegment(AEntry.Key), AEntry.Secret) then
  begin
    Result := AOptions.Secrets <> smOmit;
    if Result then
    begin
      ALine := ALine + TJsonText.Quote(cTransferSecretPlaceholder);
      AResult.Placeholders := AResult.Placeholders + [AEntry.Key];
    end
    else
    begin
      AddOmission(AResult, AEntry.Key, orSecret);
    end;
    Exit;
  end;
  mHasUser := False;
  mMapped := MapStrings(AValue, AFolders, False, mHasUser);
  try
    Result := not mHasUser;
    if Result then
    begin
      ALine := ALine + ValueText(mMapped);
    end
    else
    begin
      AddOmission(AResult, AEntry.Key, orUserPath);
    end;
  finally
    mMapped.Free;
  end;
end;

/// <summary>Inhalt der Exportdatei aus Kopf und Zeilen.</summary>
function ExportText(ACatalog: TAtlasSettingsCatalog; const AAreas, ALines: TArray<string>; ABackup: Boolean): string;
var
  mIndex: Integer;
begin
  Result := '{' + #10 +
    '  "format": ' + TJsonText.Quote(cTransferFormatName) + ',' + #10 +
    '  "formatVersion": ' + IntToStr(cTransferFormatVersion) + ',' + #10 +
    '  "schemaVersion": ' + IntToStr(ACatalog.Version) + ',' + #10 +
    '  "atlasVersion": ' + TJsonText.Quote(TAtlasPluginVersion.cVersion) + ',' + #10;
  if ABackup then
  begin
    Result := Result + '  "backup": true,' + #10;
  end;
  Result := Result + '  "areas": ' + TJsonText.List(AAreas) + ',' + #10 + '  "settings": {';
  for mIndex := 0 to High(ALines) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ',';
    end;
    Result := Result + #10 + ALines[mIndex];
  end;
  if Length(ALines) > 0 then
  begin
    Result := Result + #10 + '  ';
  end;
  Result := Result + '}' + #10 + '}' + #10;
end;

end.
