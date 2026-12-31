/// <summary>Einstellungen exportieren, importieren und zurücksetzen auf Grundlage des Einstellungskatalogs.</summary>
/// <remarks>
/// Einstellungen exportieren, importieren und zurücksetzen (#723), ohne VCL und
/// ohne Open Tools API. Grundlage ist TAtlasSettingsCatalog (beide Schemata):
/// - Stand: TAtlasPluginSettings (Registry samt umgeleiteter Werte) und der Text
///   von %APPDATA%\Atlas\settings.json. Projekt- und Teamwerte (atlas.json,
///   .atlas) gehören nie dazu und werden nie geschrieben.
/// - Export (atlas-settings.json): nur geänderte Werte der gewählten Bereiche,
///   mit Format-, Schema- und Atlas-Version. Ohne Zustände und Rechnerwerte,
///   Zugangsdaten ausgelassen oder als Platzhalter, Benutzerordner als
///   Pfadmakro ($(LOCALAPPDATA), $(APPDATA), $(USERPROFILE)); enthält ein Wert
///   danach noch den Benutzernamen, bleibt er weg. Eine Sicherung (Backup)
///   enthält alles unverändert und dient nur zum Zurückholen auf diesem Rechner.
/// - Import: Vorschau „aktuell → neu“ je Schlüssel. Zusammenführen übernimmt
///   die gewählten Werte, Ersetzen setzt zusätzlich alle übrigen Werte der
///   gewählten Bereiche auf den Standard. Unbekannte Schlüssel (neuere Version)
///   werden gemeldet und übersprungen; Registry-Namen älterer Dateien, frühere
///   Schlüssel (x-formerKeys) und 0/1 für Wahrheitswerte rechnet die Migration
///   um. Projektwerte in der Datei werden übersprungen; überdeckt ein Wert aus
///   atlas.json oder .atlas eine Einstellung, zeigt die Vorschau das.
/// - Zurücksetzen je Schlüssel, je Bereich oder alles; Zustände und
///   Rechnerwerte bleiben.
/// </remarks>
unit Atlas.IDE.Base.Framework.SettingsTools.Transfer;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.Catalog,
  Atlas.IDE.Base.Framework.SettingsTools.Shared;

type
  TAtlasSettingsTransfer = class
  public const
    cFormatName = cTransferFormatName;
    cFormatVersion = cTransferFormatVersion;
    cFileName = 'atlas-settings.json';
    cSecretPlaceholder = cTransferSecretPlaceholder;
    /// <summary>So viele Sicherungen bleiben in %APPDATA%\Atlas\Backups.</summary>
    cKeepBackups = 10;
    cBackupPrefix = 'atlas-settings-';
  public
    /// <summary>Standardwert als JSON; '' = Schlüssel entfällt (nur settings.json).</summary>
    class function DefaultJson(ACatalog: TAtlasSettingsCatalog; AIndex: Integer): string; static;
    /// <summary>Weicht der Wert vom Standard ab? Zustände und Rechnerwerte zählen nicht.</summary>
    class function IsModified(ACatalog: TAtlasSettingsCatalog; const AState: TAtlasSettingsState;
      AIndex: Integer): Boolean; static;
    /// <summary>Schlüssel aller geänderten Werte (ohne Zustände und Rechnerwerte).</summary>
    class function ModifiedKeys(ACatalog: TAtlasSettingsCatalog; const AState: TAtlasSettingsState): TArray<string>;
      static;
    /// <summary>Registry-Namen der geänderten Plugin-Einstellungen: für den Punkt am Feld.</summary>
    class function ModifiedNames(ACatalog: TAtlasSettingsCatalog;
      const ASettings: TAtlasPluginSettings): TArray<string>;
      static;
    /// <summary>Setzt die Plugin-Einstellungen ANames (Registry-Namen) auf den Standard; Zustände und
    /// Rechnerwerte bleiben.</summary>
    class function ResetNames(ACatalog: TAtlasSettingsCatalog; const ASettings: TAtlasPluginSettings;
      const ANames: TArray<string>): TAtlasPluginSettings; static;
    /// <summary>Stand AState mit den Schlüsseln AKeys auf ihre Vorgabe zurückgesetzt.</summary>
    class function ResetKeys(ACatalog: TAtlasSettingsCatalog; const AState: TAtlasSettingsState;
      const AKeys: TArray<string>): TAtlasSettingsState; static;
    /// <summary>Stand AState mit allen Einstellungen der Bereiche AAreas auf ihre Vorgabe zurückgesetzt.</summary>
    class function ResetAreas(ACatalog: TAtlasSettingsCatalog; const AState: TAtlasSettingsState;
      const AAreas: TArray<string>): TAtlasSettingsState; static;
    /// <summary>Stand AState mit allen übertragbaren Einstellungen auf ihre Vorgabe zurückgesetzt.</summary>
    class function ResetAll(ACatalog: TAtlasSettingsCatalog; const AState: TAtlasSettingsState): TAtlasSettingsState;
      static;
    /// <summary>Exportdatei; AEnvironment liefert APPDATA, LOCALAPPDATA, USERPROFILE und USERNAME.</summary>
    class function ExportSettings(ACatalog: TAtlasSettingsCatalog; const AState: TAtlasSettingsState;
      const AOptions: TAtlasExportOptions; const AEnvironment: TAtlasPathVariable): TAtlasExportResult; static;
    /// <summary>Liest eine Exportdatei; ältere Dateien ohne "settings" gelten als flache Liste.</summary>
    class function ParseFile(const AText: string): TAtlasSettingsFile; static;
    /// <summary>Vorschau des Imports mit AOptions.</summary>
    class function Preview(ACatalog: TAtlasSettingsCatalog; const AState: TAtlasSettingsState;
      const AFile: TAtlasSettingsFile; const AOptions: TAtlasImportOptions): TAtlasImportPreview; static;
    /// <summary>Übernimmt die gewählten Einträge der Vorschau.</summary>
    class function Apply(ACatalog: TAtlasSettingsCatalog; const AState: TAtlasSettingsState;
      const APreview: TAtlasImportPreview): TAtlasSettingsState; static;
    /// <summary>Prüft eine Datei (eingebaute Profile): Format, Bereiche, Modus, bekannte Schlüssel ohne
    /// Migration und Werte gegen das Schema.</summary>
    class function Validate(ACatalog: TAtlasSettingsCatalog; const AText: string; out AIssues: TArray<string>): Boolean;
      static;
    /// <summary>Import-Modus aus "mode" der Datei.</summary>
    class function ModeOf(const AFile: TAtlasSettingsFile): TAtlasImportMode; static;
    /// <summary>Name der Sicherung: atlas-settings-JJJJMMTT-HHMMSS.json.</summary>
    class function BackupFileName(ANow: TDateTime): string; static;
    /// <summary>Sicherungen aus AFiles (Dateinamen), die über AKeep hinaus wegfallen: die ältesten.</summary>
    class function BackupsToDelete(const AFiles: TArray<string>; AKeep: Integer): TArray<string>; static;
  end;

implementation

uses
  System.Generics.Defaults,
  Atlas.Plugin.Settings.JsonText,
  Atlas.Plugin.Settings.QueryMigration,
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Base.Framework.SettingsTools.Export,
  Atlas.IDE.Base.Framework.SettingsTools.Import;

{ TAtlasSettingsTransfer }

class function TAtlasSettingsTransfer.DefaultJson(ACatalog: TAtlasSettingsCatalog; AIndex: Integer): string;
begin
  Result := CatalogDefaultJson(ACatalog, AIndex);
end;

class function TAtlasSettingsTransfer.IsModified(ACatalog: TAtlasSettingsCatalog;
  const AState: TAtlasSettingsState; AIndex: Integer): Boolean;
var
  mValues: TStateValues;
begin
  mValues := TStateValues.Create(ACatalog, AState);
  try
    Result := Modified(ACatalog, mValues, AIndex);
  finally
    mValues.Free;
  end;
end;

class function TAtlasSettingsTransfer.ModifiedKeys(ACatalog: TAtlasSettingsCatalog;
  const AState: TAtlasSettingsState): TArray<string>;
var
  mValues: TStateValues;
  mIndex: Integer;
begin
  Result := nil;
  mValues := TStateValues.Create(ACatalog, AState);
  try
    for mIndex := 0 to ACatalog.Count - 1 do
    begin
      if Modified(ACatalog, mValues, mIndex) then
      begin
        Result := Result + [ACatalog[mIndex].Key];
      end;
    end;
  finally
    mValues.Free;
  end;
end;

class function TAtlasSettingsTransfer.ModifiedNames(ACatalog: TAtlasSettingsCatalog;
  const ASettings: TAtlasPluginSettings): TArray<string>;
var
  mValues: TStateValues;
  mIndex: Integer;
begin
  Result := nil;
  mValues := TStateValues.Create(ACatalog, TAtlasSettingsState.Create(ASettings, ''));
  try
    for mIndex := 0 to ACatalog.Count - 1 do
    begin
      if (ACatalog[mIndex].Source = asPlugin) and Modified(ACatalog, mValues, mIndex) then
      begin
        Result := Result + [ACatalog[mIndex].Name];
      end;
    end;
  finally
    mValues.Free;
  end;
end;

class function TAtlasSettingsTransfer.ResetNames(ACatalog: TAtlasSettingsCatalog;
  const ASettings: TAtlasPluginSettings; const ANames: TArray<string>): TAtlasPluginSettings;
var
  mValues: TStateValues;
  mName: string;
  mIndex: Integer;
begin
  mValues := TStateValues.Create(ACatalog, TAtlasSettingsState.Create(ASettings, ''));
  try
    for mName in ANames do
    begin
      mIndex := ACatalog.IndexOfName(mName);
      if (mIndex >= 0) and ACatalog[mIndex].Transferable then
      begin
        mValues.Put(mIndex, '');
      end;
    end;
    Result := mValues.State.Plugin;
  finally
    mValues.Free;
  end;
end;

class function TAtlasSettingsTransfer.ResetKeys(ACatalog: TAtlasSettingsCatalog;
  const AState: TAtlasSettingsState; const AKeys: TArray<string>): TAtlasSettingsState;
var
  mValues: TStateValues;
  mKey: string;
  mIndex: Integer;
begin
  mValues := TStateValues.Create(ACatalog, AState);
  try
    for mKey in AKeys do
    begin
      mIndex := ACatalog.IndexOfKey(mKey);
      if (mIndex >= 0) and ACatalog[mIndex].Transferable then
      begin
        mValues.Put(mIndex, '');
      end;
    end;
    Result := mValues.State;
  finally
    mValues.Free;
  end;
end;

class function TAtlasSettingsTransfer.ResetAreas(ACatalog: TAtlasSettingsCatalog;
  const AState: TAtlasSettingsState; const AAreas: TArray<string>): TAtlasSettingsState;
var
  mValues: TStateValues;
  mIndex: Integer;
begin
  mValues := TStateValues.Create(ACatalog, AState);
  try
    for mIndex := 0 to ACatalog.Count - 1 do
    begin
      if ACatalog[mIndex].Transferable and Contains(AAreas, ACatalog[mIndex].Area) and
        Modified(ACatalog, mValues, mIndex) then
      begin
        mValues.Put(mIndex, '');
      end;
    end;
    Result := mValues.State;
  finally
    mValues.Free;
  end;
end;

class function TAtlasSettingsTransfer.ResetAll(ACatalog: TAtlasSettingsCatalog;
  const AState: TAtlasSettingsState): TAtlasSettingsState;
begin
  Result := ResetAreas(ACatalog, AState, ACatalog.AreaIds);
end;

class function TAtlasSettingsTransfer.ExportSettings(ACatalog: TAtlasSettingsCatalog;
  const AState: TAtlasSettingsState; const AOptions: TAtlasExportOptions;
  const AEnvironment: TAtlasPathVariable): TAtlasExportResult;
var
  mValues: TStateValues;
  mFolders: TUserFolders;
  mAreas, mLines: TArray<string>;
  mIndex: Integer;
  mCurrent, mLine: string;
  mValue: TJSONValue;
begin
  Result := Default(TAtlasExportResult);
  mFolders := TUserFolders.From(AEnvironment);
  mAreas := ExportAreas(ACatalog, AOptions);
  mLines := nil;
  mValues := TStateValues.Create(ACatalog, AState);
  try
    for mIndex := 0 to ACatalog.Count - 1 do
    begin
      if not Contains(mAreas, ACatalog[mIndex].Area) or
        not ExportCurrent(ACatalog, mValues, mIndex, AOptions.Backup, mCurrent) then
      begin
        Continue;
      end;
      mValue := TAtlasJsonValues.Parse(mCurrent);
      try
        if (mValue <> nil) and ExportLine(ACatalog[mIndex], mValue, AOptions, mFolders, Result, mLine) then
        begin
          mLines := mLines + [mLine];
        end;
      finally
        mValue.Free;
      end;
    end;
  finally
    mValues.Free;
  end;
  Result.Count := Length(mLines);
  Result.Text := ExportText(ACatalog, mAreas, mLines, AOptions.Backup);
end;

class function TAtlasSettingsTransfer.ParseFile(const AText: string): TAtlasSettingsFile;
var
  mRoot: TJSONObject;
  mSettings: TJSONValue;
begin
  Result := Default(TAtlasSettingsFile);
  mRoot := TAtlasJsonText.Parse(AText);
  if mRoot = nil then
  begin
    Result.Error := UiText(TTransferText.NoJSONObject);
    Exit;
  end;
  try
    mSettings := mRoot.GetValue('settings');
    Result.Error := FileError(mRoot, mSettings);
    if Result.Error <> '' then
    begin
      Exit;
    end;
    if mSettings = nil then
    begin
      AddSettingPairs(mRoot, Result);
    end
    else
    begin
      ReadFileHeader(mRoot, Result);
      AddSettingPairs(TJSONObject(mSettings), Result);
    end;
    Result.Valid := True;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasSettingsTransfer.Apply(ACatalog: TAtlasSettingsCatalog; const AState: TAtlasSettingsState;
  const APreview: TAtlasImportPreview): TAtlasSettingsState;
var
  mValues: TStateValues;
  mItem: TAtlasImportItem;
begin
  mValues := TStateValues.Create(ACatalog, AState);
  try
    for mItem in APreview.Items do
    begin
      if mItem.Selected and mItem.Selectable and (mItem.Entry >= 0) then
      begin
        if mItem.Status = isReset then
        begin
          mValues.Put(mItem.Entry, '');
        end
        else
        begin
          mValues.Put(mItem.Entry, mItem.NewJson);
        end;
      end;
    end;
    Result := mValues.State;
  finally
    mValues.Free;
  end;
end;

class function TAtlasSettingsTransfer.Preview(ACatalog: TAtlasSettingsCatalog; const AState: TAtlasSettingsState;
  const AFile: TAtlasSettingsFile; const AOptions: TAtlasImportOptions): TAtlasImportPreview;
var
  mContext: TPreviewContext;
  mSeen: TArray<Boolean>;
  mKeyIndex: Integer;
  mItem: TAtlasImportItem;
begin
  Result := Default(TAtlasImportPreview);
  Result.Source := AFile;
  Result.Mode := AOptions.Mode;
  Result.Newer := AFile.SchemaVersion > ACatalog.Version;
  Result.Areas := PreviewAreas(ACatalog, AFile, AOptions.Areas);
  mContext.Catalog := ACatalog;
  mContext.Areas := Result.Areas;
  mContext.Folders := TUserFolders.From(AOptions.Environment);
  SetLength(mSeen, ACatalog.Count);
  mContext.Values := TStateValues.Create(ACatalog, AState);
  try
    for mKeyIndex := 0 to High(AFile.Keys) do
    begin
      if FileItem(mContext, AFile, mKeyIndex, mItem) then
      begin
        if mItem.Entry >= 0 then
        begin
          mSeen[mItem.Entry] := True;
        end;
        Result.Items := Result.Items + [mItem];
      end;
    end;
    if AOptions.Mode = imReplace then
    begin
      Result.Items := Result.Items + ResetItems(ACatalog, mContext.Values, mSeen, Result.Areas);
    end;
  finally
    mContext.Values.Free;
  end;
  MarkCovered(ACatalog, AOptions.ProjectText, AOptions.TeamText, Result.Items);
end;

class function TAtlasSettingsTransfer.ModeOf(const AFile: TAtlasSettingsFile): TAtlasImportMode;
begin
  if SameText(AFile.Mode, 'replace') then
  begin
    Result := imReplace;
  end
  else
  begin
    Result := imMerge;
  end;
end;

class function TAtlasSettingsTransfer.Validate(ACatalog: TAtlasSettingsCatalog; const AText: string;
  out AIssues: TArray<string>): Boolean;
var
  mSource: TAtlasSettingsFile;
  mIndex: Integer;
begin
  mSource := ParseFile(AText);
  if not mSource.Valid then
  begin
    AIssues := [UiText(TTransferText.FileText) + mSource.Error];
  end
  else
  begin
    AIssues := HeaderIssues(ACatalog, mSource);
    for mIndex := 0 to High(mSource.Keys) do
    begin
      AIssues := AIssues + KeyIssues(ACatalog, mSource.Keys[mIndex], mSource.Values[mIndex]);
    end;
  end;
  Result := Length(AIssues) = 0;
end;

class function TAtlasSettingsTransfer.BackupFileName(ANow: TDateTime): string;
begin
  Result := cBackupPrefix + FormatDateTime('yyyymmdd"-"hhnnss', ANow) + '.json';
end;

class function TAtlasSettingsTransfer.BackupsToDelete(const AFiles: TArray<string>; AKeep: Integer): TArray<string>;
var
  mBackups: TList<string>;
  mName: string;
  mIndex: Integer;
begin
  Result := nil;
  mBackups := TList<string>.Create;
  try
    for mName in AFiles do
    begin
      if SameText(Copy(mName, 1, Length(cBackupPrefix)), cBackupPrefix) and SameText(ExtractFileExt(mName), '.json') then
      begin
        mBackups.Add(mName);
      end;
    end;
    // Der Name enthält Datum und Uhrzeit: alphabetisch = zeitlich.
    mBackups.Sort(TComparer<string>.Construct(
      function(const ALeft, ARight: string): Integer
      begin
        Result := CompareText(ALeft, ARight);
      end));
    for mIndex := 0 to mBackups.Count - 1 - AKeep do
    begin
      Result := Result + [mBackups[mIndex]];
    end;
  finally
    mBackups.Free;
  end;
end;

end.
