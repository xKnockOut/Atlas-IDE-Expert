/// <summary>Gemeinsames von Export, Import und Zurücksetzen der Einstellungen: Texte, Pfadmakros und Werte des
/// Stands.</summary>
/// <remarks>
/// Gemeinsames von Export, Import und Zurücksetzen der Einstellungen (#723): Texte, Pfadmakros
/// der Benutzerordner, Zugangsdaten und die Werte des Stands (TStateValues).
/// </remarks>
unit Atlas.Plugin.Settings.Transfer.Shared;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Settings.History;

const
  cTransferFormatName = 'atlas-settings';
  cTransferFormatVersion = 1;
  cTransferSecretPlaceholder = '<secret>';

type
  /// <summary>Wert einer Umgebungsvariablen (APPDATA, LOCALAPPDATA, USERPROFILE, USERNAME); '' = unbekannt. Wie
  /// TAtlasPathVariable (#759), hier eigen: Atlas.Core.Settings darf nicht von Atlas.Core.Projects abhängen
  /// (Feature-Zyklus).</summary>
  TAtlasSettingsEnvironment = reference to function(const AName: string): string;

  /// <summary>Persönliche Einstellungen: Plugin und Text von settings.json.</summary>
  TAtlasSettingsState = record
    Plugin: TAtlasPluginSettings;
    GlobalText: string;
    /// <summary>Stand aus den Plugin-Einstellungen APlugin und dem Text AGlobalText von settings.json.</summary>
    class function Create(const APlugin: TAtlasPluginSettings; const AGlobalText: string): TAtlasSettingsState; static;
  end;

  TAtlasSecretMode = (smOmit, smPlaceholder);

  TAtlasExportOptions = record
    /// <summary>Bereiche; leer = alle.</summary>
    Areas: TArray<string>;
    Secrets: TAtlasSecretMode;
    /// <summary>Sicherung vor dem Import: alle Werte unverändert, auch Zustände und Rechnerwerte.</summary>
    Backup: Boolean;
    /// <summary>Exportoptionen für die Bereiche AAreas mit Umgang ASecrets mit Geheimnissen.</summary>
    class function Create(const AAreas: TArray<string>; ASecrets: TAtlasSecretMode): TAtlasExportOptions; static;
    /// <summary>Exportoptionen für eine Sicherung: alle Bereiche, alle Werte.</summary>
    class function ForBackup: TAtlasExportOptions; static;
  end;

  TAtlasOmitReason = (orSecret, orUserPath);

  TAtlasExportOmission = record
    Key: string;
    Reason: TAtlasOmitReason;
  end;

  TAtlasExportResult = record
    /// <summary>Inhalt von atlas-settings.json (UTF-8 ohne BOM, Zeilenende #10).</summary>
    Text: string;
    /// <summary>Zahl der geschriebenen Werte.</summary>
    Count: Integer;
    /// <summary>Werte mit Platzhalter für Zugangsdaten.</summary>
    Placeholders: TArray<string>;
    Omitted: TArray<TAtlasExportOmission>;
  end;

  /// <summary>Gelesene Exportdatei.</summary>
  TAtlasSettingsFile = record
    Valid: Boolean;
    /// <summary>Grund, wenn Valid False ist.</summary>
    Error: string;
    FormatVersion: Integer;
    /// <summary>0 = ältere Datei ohne Schemaversion (flache Registry-Namen).</summary>
    SchemaVersion: Integer;
    AtlasVersion: string;
    Name: string;
    NameEn: string;
    Description: string;
    DescriptionEn: string;
    /// <summary>"merge", "replace" oder ''.</summary>
    Mode: string;
    Backup: Boolean;
    Areas: TArray<string>;
    Keys: TArray<string>;
    /// <summary>JSON-Text je Schlüssel.</summary>
    Values: TArray<string>;
  end;

  TAtlasImportMode = (imMerge, imReplace);

  TAtlasImportStatus = (
    /// <summary>Neuer Wert.</summary>
    isChange,
    /// <summary>Schon so eingestellt.</summary>
    isSame,
    /// <summary>Ersetzen: fehlt in der Datei, zurück auf den Standard.</summary>
    isReset,
    /// <summary>Unbekannter Schlüssel (z. B. aus einer neueren Version): übersprungen.</summary>
    isUnknown,
    /// <summary>Wert passt nicht zum Schema: übersprungen.</summary>
    isInvalid,
    /// <summary>Platzhalter für Zugangsdaten: übersprungen.</summary>
    isSecret,
    /// <summary>Projektwert, Zustand oder Rechnerwert: übersprungen.</summary>
    isSkipped);

  TAtlasImportItem = record
    /// <summary>Schlüssel im Katalog; bei Unbekanntem der aus der Datei.</summary>
    Key: string;
    /// <summary>Schlüssel, wie er in der Datei steht.</summary>
    SourceKey: string;
    /// <summary>Index im Katalog; -1 ohne Eintrag.</summary>
    Entry: Integer;
    Area: string;
    /// <summary>Aktueller Wert als JSON; '' = nicht gesetzt (Standard).</summary>
    CurrentJson: string;
    /// <summary>Neuer Wert als JSON; '' = Standard (Schlüssel entfällt).</summary>
    NewJson: string;
    Status: TAtlasImportStatus;
    Selected: Boolean;
    /// <summary>Über die Migration umgerechnet (Registry-Name, früherer Schlüssel, 0/1).</summary>
    Migrated: Boolean;
    /// <summary>Projektwert, der die Einstellung überdeckt: "atlas.json: pfad = wert" bzw. ".atlas: …".</summary>
    Covered: string;
    /// <summary>Meldungen der Schemaprüfung bei isInvalid.</summary>
    Issues: TArray<string>;
    /// <summary>Lässt sich anwählen (neuer Wert oder Zurücksetzen).</summary>
    function Selectable: Boolean;
  end;

  /// <summary>Wie importiert wird: Modus, Bereiche (leer = die der Datei, sonst alle), Umgebung für die
  /// Pfadmakros und atlas.json bzw. .atlas des aktiven Projekts ('' ohne).</summary>
  TAtlasImportOptions = record
    Mode: TAtlasImportMode;
    Areas: TArray<string>;
    Environment: TAtlasSettingsEnvironment;
    ProjectText: string;
    TeamText: string;
    /// <summary>Ohne Projekt.</summary>
    class function Create(AMode: TAtlasImportMode; const AAreas: TArray<string>;
      const AEnvironment: TAtlasSettingsEnvironment): TAtlasImportOptions; overload; static;
    /// <summary>Importoptionen mit Modus AMode und Bereichen AAreas.</summary>
    class function Create(AMode: TAtlasImportMode; const AAreas: TArray<string>;
      const AEnvironment: TAtlasSettingsEnvironment; const AProjectText, ATeamText: string): TAtlasImportOptions;
      overload; static;
  end;

  TAtlasImportPreview = record
    Source: TAtlasSettingsFile;
    Mode: TAtlasImportMode;
    /// <summary>Bereiche, für die die Vorschau gilt.</summary>
    Areas: TArray<string>;
    Items: TArray<TAtlasImportItem>;
    /// <summary>Datei aus einer neueren Atlas-Version (Schemaversion größer als die des Katalogs).</summary>
    Newer: Boolean;
    /// <summary>Anzahl der gewählten Einträge.</summary>
    function SelectedCount: Integer;
    /// <summary>Anzahl der Einträge mit Zustand AStatus.</summary>
    function CountOf(AStatus: TAtlasImportStatus): Integer;
  end;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TTransferText = (WithoutSettings, SettingsIsNotAnObject, OtherFormat, NoJSONObject, FormatVersionExpected,
    SchemaVersionExpected, ModeMergeOrReplace, AreasUnknownArea, UnknownKey, OutdatedKeyCorrectIs, IsNotTransferred,
    FileText);
{$SCOPEDENUMS OFF}

type
  /// <summary>Benutzerordner und -name aus den Pfadmakros.</summary>
  TUserFolders = record
    Macros: TArray<string>;
    Folders: TArray<string>;
    User: string;
    /// <summary>Benutzerordner und -name aus den Pfadmakros von AEnvironment.</summary>
    class function From(const AEnvironment: TAtlasSettingsEnvironment): TUserFolders; static;
    /// <summary>Benutzerordner in AText durch Pfadmakros ersetzen; AHasUser wird True, wenn der Benutzername
    /// vorkommt.</summary>
    function Shorten(const AText: string; var AHasUser: Boolean): string;
    /// <summary>Pfadmakros in AText durch die Benutzerordner ersetzen.</summary>
    function Expand(const AText: string): string;
  end;

  /// <summary>Werte des Stands lesen und schreiben (Plugin über einen Speicher, global über den Text).</summary>
  TStateValues = class
  private
    FCatalog: TAtlasSettingsCatalog;
    FStore: IAtlasMemorySettingsStore;
    FText: string;
    FRoot: TJSONObject;
    /// <summary>JSON-Wurzel von settings.json, beim ersten Zugriff aus dem Text gelesen.</summary>
    function Root: TJSONObject;
    /// <summary>Globalen Wert AJson ('' = entfernen) in den Text von settings.json schreiben.</summary>
    procedure PutGlobal(const AEntry: TAtlasCatalogEntry; const AJson: string);
    /// <summary>Vorgabe des Plugin-Eintrags AEntry in den Speicher schreiben.</summary>
    procedure PutDefault(const AEntry: TAtlasCatalogEntry);
    /// <summary>Wert AValue des Plugin-Eintrags AEntry nach seiner Art in den Speicher schreiben.</summary>
    procedure PutPlugin(const AEntry: TAtlasCatalogEntry; AValue: TJSONValue);
  public
    /// <summary>Werte aus dem Stand AState, Einträge aus ACatalog.</summary>
    constructor Create(ACatalog: TAtlasSettingsCatalog; const AState: TAtlasSettingsState);
    destructor Destroy; override;
    /// <summary>Wert des Katalogeintrags AIndex als JSON-Text; '' ohne Wert.</summary>
    function Get(AIndex: Integer): string;
    /// <summary>Wert AJson des Katalogeintrags AIndex setzen; '' setzt die Vorgabe bzw. entfernt den globalen
    /// Wert.</summary>
    procedure Put(AIndex: Integer; const AJson: string);
    /// <summary>Stand mit allen gesetzten Werten.</summary>
    function State: TAtlasSettingsState;
  end;

/// <summary>Text AId in der Sprache der IDE.</summary>
function UiText(AId: TTransferText): string;

/// <summary>Ist AValue der JSON-Wert true?</summary>
function IsTrue(AValue: TJSONValue): Boolean;

/// <summary>Steht AValue in AList (ohne Groß-/Kleinschreibung)?</summary>
function Contains(const AList: TArray<string>; const AValue: string): Boolean;

/// <summary>Teil des Schlüssels AKey nach dem letzten Punkt.</summary>
function LastSegment(const AKey: string): string;

/// <summary>Kopie von AValue, in der alle Strings Benutzerordner gegen Pfadmakros tauschen (AExpand:
/// umgekehrt).</summary>
function MapStrings(AValue: TJSONValue; const AFolders: TUserFolders; AExpand: Boolean;
  var AHasUser: Boolean): TJSONValue;

/// <summary>Enthält AValue ein Geheimnis: ein nicht leerer String unter einem Schlüssel für Zugangsdaten oder mit
/// AMarked?</summary>
function HasSecret(AValue: TJSONValue; const AKey: string; AMarked: Boolean): Boolean;

/// <summary>Speicher mit den Vorgaben aller Plugin-Einstellungen, einmal angelegt.</summary>
function DefaultValues: IAtlasMemorySettingsStore;

/// <summary>Wert des Plugin-Eintrags AEntry aus AStore als JSON-Text.</summary>
function PluginJson(const AStore: IAtlasSettingsStore; const AEntry: TAtlasCatalogEntry): string;

/// <summary>Weicht der Wert des Eintrags AIndex von der Vorgabe ab? False für nicht übertragbare Einträge.</summary>
function Modified(ACatalog: TAtlasSettingsCatalog; AValues: TStateValues; AIndex: Integer): Boolean;

/// <summary>AValue als JSON-Text; Strings in Anführungszeichen.</summary>
function ValueText(AValue: TJSONValue): string;

/// <summary>Standardwert des Katalogeintrags AIndex als JSON-Text.</summary>
function CatalogDefaultJson(ACatalog: TAtlasSettingsCatalog; AIndex: Integer): string;

implementation

uses
  System.Generics.Defaults,
  Atlas.Text.Checkin,
  Atlas.Plugin.Settings.JsonText,
  Atlas.Plugin.Settings.QueryMigration,
  Atlas.Plugin.Localization.Language,
  Atlas.Text.Json,
  Atlas.Plugin.Settings.Contract.Store;

{ TAtlasSettingsState }

class function TAtlasSettingsState.Create(const APlugin: TAtlasPluginSettings;
  const AGlobalText: string): TAtlasSettingsState;
begin
  Result.Plugin := APlugin;
  Result.GlobalText := AGlobalText;
end;

{ TAtlasExportOptions }

class function TAtlasExportOptions.Create(const AAreas: TArray<string>;
  ASecrets: TAtlasSecretMode): TAtlasExportOptions;
begin
  Result.Areas := AAreas;
  Result.Secrets := ASecrets;
  Result.Backup := False;
end;

class function TAtlasExportOptions.ForBackup: TAtlasExportOptions;
begin
  Result.Areas := nil;
  Result.Secrets := smOmit;
  Result.Backup := True;
end;

{ TAtlasImportItem }

function TAtlasImportItem.Selectable: Boolean;
begin
  Result := Status in [isChange, isReset];
end;

{ TAtlasImportPreview }

{ TAtlasImportOptions }

class function TAtlasImportOptions.Create(AMode: TAtlasImportMode; const AAreas: TArray<string>;
  const AEnvironment: TAtlasSettingsEnvironment): TAtlasImportOptions;
begin
  Result := Create(AMode, AAreas, AEnvironment, '', '');
end;

class function TAtlasImportOptions.Create(AMode: TAtlasImportMode; const AAreas: TArray<string>;
  const AEnvironment: TAtlasSettingsEnvironment; const AProjectText, ATeamText: string): TAtlasImportOptions;
begin
  Result.Mode := AMode;
  Result.Areas := AAreas;
  Result.Environment := AEnvironment;
  Result.ProjectText := AProjectText;
  Result.TeamText := ATeamText;
end;

{ TAtlasImportPreview }

function TAtlasImportPreview.SelectedCount: Integer;
var
  mItem: TAtlasImportItem;
begin
  Result := 0;
  for mItem in Items do
  begin
    if mItem.Selected and mItem.Selectable then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasImportPreview.CountOf(AStatus: TAtlasImportStatus): Integer;
var
  mItem: TAtlasImportItem;
begin
  Result := 0;
  for mItem in Items do
  begin
    if mItem.Status = AStatus then
    begin
      Inc(Result);
    end;
  end;
end;

const
  cTexts: array[TAtlasLanguage, TTransferText] of string = (
    ('ohne "settings"',
     '"settings" ist kein Objekt',
     'anderes Format: ',
     'kein JSON-Objekt',
     'formatVersion: erwartet ',
     'schemaVersion: erwartet ',
     'mode: merge oder replace',
     'areas: unbekannter Bereich ',
     ': unbekannter Schlüssel',
     ': veralteter Schlüssel, richtig ist ',
     ': wird nicht übertragen',
     'Datei: '),
    ('without "settings"',
     '"settings" is not an object',
     'other format: ',
     'no JSON object',
     'formatVersion: expected ',
     'schemaVersion: expected ',
     'mode: merge or replace',
     'areas: unknown area ',
     ': unknown key',
     ': outdated key, correct is ',
     ': is not transferred',
     'File: '));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TTransferText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

const
  /// <summary>Benutzerordner für Pfadmakros, der längste zuerst.</summary>
  cUserMacros: array[0..2] of string = ('LOCALAPPDATA', 'APPDATA', 'USERPROFILE');

function IsTrue(AValue: TJSONValue): Boolean;
begin
  Result := (AValue is TJSONBool) and TJSONBool(AValue).AsBoolean;
end;

function Contains(const AList: TArray<string>; const AValue: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    if SameText(mItem, AValue) then
    begin
      Exit(True);
    end;
  end;
end;

function LastSegment(const AKey: string): string;
var
  mIndex: Integer;
begin
  Result := AKey;
  for mIndex := Length(AKey) downto 1 do
  begin
    if AKey[mIndex] = '.' then
    begin
      Exit(Copy(AKey, mIndex + 1, MaxInt));
    end;
  end;
end;

function TrimSlash(const APath: string): string;
begin
  Result := APath;
  while (Result <> '') and ((Result[Length(Result)] = '\') or (Result[Length(Result)] = '/')) do
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

/// <summary>Endet ein Pfadstück an APos (Trenner, Ende, Anführungszeichen, Leerraum, ;)?</summary>
function AtBoundary(const AText: string; APos: Integer): Boolean;
begin
  Result := (APos > Length(AText)) or CharInSet(AText[APos], ['\', '/', '"', '''', ' ', #9, ';', ',', '|']);
end;

/// <summary>Ersetzt AFolder (ohne Groß-/Kleinschreibung, nur an Pfadgrenzen) durch AMacro.</summary>
function ReplaceFolder(const AText, AFolder, AMacro: string): string;
var
  mLower, mNeedle: string;
  mStart, mFound: Integer;
begin
  Result := '';
  mLower := LowerCase(AText);
  mNeedle := LowerCase(AFolder);
  mStart := 1;
  repeat
    mFound := Pos(mNeedle, Copy(mLower, mStart, MaxInt));
    if mFound = 0 then
    begin
      Break;
    end;
    mFound := mFound + mStart - 1;
    if AtBoundary(AText, mFound + Length(mNeedle)) then
    begin
      Result := Result + Copy(AText, mStart, mFound - mStart) + AMacro;
      mStart := mFound + Length(mNeedle);
    end
    else
    begin
      Result := Result + Copy(AText, mStart, mFound - mStart + Length(mNeedle));
      mStart := mFound + Length(mNeedle);
    end;
  until False;
  Result := Result + Copy(AText, mStart, MaxInt);
end;

/// <summary>Enthält AText den Benutzernamen als Pfadstück (…\name\… oder …\name am Ende)?</summary>
function HasUserName(const AText, AUser: string): Boolean;
var
  mLower, mNeedle: string;
  mStart, mFound: Integer;
begin
  Result := False;
  if AUser = '' then
  begin
    Exit;
  end;
  mLower := LowerCase(AText);
  mNeedle := LowerCase(AUser);
  mStart := 1;
  repeat
    mFound := Pos(mNeedle, Copy(mLower, mStart, MaxInt));
    if mFound = 0 then
    begin
      Exit;
    end;
    mFound := mFound + mStart - 1;
    if (mFound > 1) and CharInSet(AText[mFound - 1], ['\', '/']) and AtBoundary(AText, mFound + Length(mNeedle)) then
    begin
      Exit(True);
    end;
    mStart := mFound + 1;
  until False;
end;

function EnvironmentValue(const AEnvironment: TAtlasSettingsEnvironment; const AName: string): string;
begin
  Result := '';
  if Assigned(AEnvironment) then
  begin
    Result := AEnvironment(AName);
  end;
end;

{ TUserFolders }

class function TUserFolders.From(const AEnvironment: TAtlasSettingsEnvironment): TUserFolders;
var
  mName, mFolder: string;
begin
  Result.Macros := nil;
  Result.Folders := nil;
  for mName in cUserMacros do
  begin
    mFolder := TrimSlash(EnvironmentValue(AEnvironment, mName));
    if mFolder <> '' then
    begin
      Result.Macros := Result.Macros + [mName];
      Result.Folders := Result.Folders + [mFolder];
    end;
  end;
  Result.User := EnvironmentValue(AEnvironment, 'USERNAME');
  if Result.User = '' then
  begin
    mFolder := TrimSlash(EnvironmentValue(AEnvironment, 'USERPROFILE'));
    Result.User := LastSegment(StringReplace(StringReplace(mFolder, '\', '.', [rfReplaceAll]), '/', '.',
      [rfReplaceAll]));
  end;
end;

function TUserFolders.Shorten(const AText: string; var AHasUser: Boolean): string;
var
  mIndex: Integer;
begin
  Result := AText;
  for mIndex := 0 to High(Folders) do
  begin
    Result := ReplaceFolder(Result, Folders[mIndex], '$(' + Macros[mIndex] + ')');
  end;
  if HasUserName(Result, User) then
  begin
    AHasUser := True;
  end;
end;

function TUserFolders.Expand(const AText: string): string;
var
  mIndex: Integer;
begin
  Result := AText;
  for mIndex := 0 to High(Folders) do
  begin
    Result := StringReplace(Result, '$(' + Macros[mIndex] + ')', Folders[mIndex], [rfReplaceAll, rfIgnoreCase]);
  end;
end;

/// <summary>Kopie von AValue mit allen Strings über AFolders gekürzt (AExpand False) bzw. ausgeschrieben.</summary>
function MapStrings(AValue: TJSONValue; const AFolders: TUserFolders; AExpand: Boolean;
  var AHasUser: Boolean): TJSONValue;
var
  mPair: TJSONPair;
  mItem: TJSONValue;
  mObj: TJSONObject;
  mList: TJSONArray;
begin
  if TJsonRead.IsString(AValue) then
  begin
    if AExpand then
    begin
      Result := TJSONString.Create(AFolders.Expand(TJSONString(AValue).Value));
    end
    else
    begin
      Result := TJSONString.Create(AFolders.Shorten(TJSONString(AValue).Value, AHasUser));
    end;
  end
  else if AValue is TJSONObject then
  begin
    mObj := TJSONObject.Create;
    for mPair in TJSONObject(AValue) do
    begin
      mObj.AddPair(mPair.JsonString.Value, MapStrings(mPair.JsonValue, AFolders, AExpand, AHasUser));
    end;
    Result := mObj;
  end
  else if AValue is TJSONArray then
  begin
    mList := TJSONArray.Create;
    for mItem in TJSONArray(AValue) do
    begin
      mList.AddElement(MapStrings(mItem, AFolders, AExpand, AHasUser));
    end;
    Result := mList;
  end
  else
  begin
    Result := AValue.Clone as TJSONValue;
  end;
end;

/// <summary>Trägt AText Zugangsdaten? Eine JSON-Liste oder ein JSON-Objekt darin zählt gelesen, weil ihr Text Umbruch
/// und Umlaut maskiert.</summary>
function HasSecretInText(const AText: string): Boolean; forward;

/// <summary>Trägt AValue Zugangsdaten? Strings unter einem Schlüssel wie token/password, Adressen mit
/// Benutzer oder Token, auch in einem String aus JSON; Wahrheitswerte und Zahlen nie.</summary>
function HasSecret(AValue: TJSONValue; const AKey: string; AMarked: Boolean): Boolean;
var
  mPair: TJSONPair;
  mItem: TJSONValue;
begin
  Result := False;
  if TJsonRead.IsString(AValue) then
  begin
    Result := (TJSONString(AValue).Value <> '') and
      (AMarked or TTextCheckin.IsCredentialKey(AKey) or HasSecretInText(TJSONString(AValue).Value));
  end
  else if AValue is TJSONObject then
  begin
    for mPair in TJSONObject(AValue) do
    begin
      if HasSecret(mPair.JsonValue, mPair.JsonString.Value, AMarked) then
      begin
        Exit(True);
      end;
    end;
  end
  else if AValue is TJSONArray then
  begin
    for mItem in TJSONArray(AValue) do
    begin
      if HasSecret(mItem, AKey, AMarked) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

function HasSecretInText(const AText: string): Boolean;
var
  mValue: TJSONValue;
begin
  mValue := TJsonRead.Parse(AText);
  try
    if (mValue is TJSONArray) or (mValue is TJSONObject) then
    begin
      Result := HasSecret(mValue, '', False);
    end
    else
    begin
      Result := TTextCheckin.HasCredentialsInText(AText);
    end;
  finally
    mValue.Free;
  end;
end;

var
  DefaultStore: IAtlasMemorySettingsStore;

function DefaultValues: IAtlasMemorySettingsStore;
begin
  if DefaultStore = nil then
  begin
    DefaultStore := TAtlasMemorySettingsStore.FromSettings(TAtlasPluginSettings.Defaults);
  end;
  Result := DefaultStore;
end;

function PluginJson(const AStore: IAtlasSettingsStore; const AEntry: TAtlasCatalogEntry): string;
var
  mValue: TJSONValue;
begin
  case AEntry.Kind of
    akBoolean:
      Result := TJsonText.Bool(AStore.ReadInteger(AEntry.Name, 0) <> 0);
    akInteger:
      Result := IntToStr(AStore.ReadInteger(AEntry.Name, 0));
    akJson:
      begin
        // Liste oder Objekt als JSON-Text (issues.connections, #1260); Ungültiges wie der Standard.
        Result := AEntry.DefaultJson;
        mValue := TAtlasJsonValues.Parse(AStore.ReadString(AEntry.Name, ''));
        try
          if (mValue is TJSONArray) or (mValue is TJSONObject) then
          begin
            Result := mValue.ToJSON;
          end;
        finally
          mValue.Free;
        end;
      end;
  else
    Result := TJsonText.Quote(AStore.ReadString(AEntry.Name, ''));
  end;
end;

{ TStateValues }

constructor TStateValues.Create(ACatalog: TAtlasSettingsCatalog; const AState: TAtlasSettingsState);
begin
  inherited Create;
  FCatalog := ACatalog;
  FStore := TAtlasMemorySettingsStore.FromSettings(AState.Plugin);
  FText := AState.GlobalText;
end;

destructor TStateValues.Destroy;
begin
  FRoot.Free;
  inherited;
end;

function TStateValues.Root: TJSONObject;
begin
  if FRoot = nil then
  begin
    FRoot := TAtlasJsonText.Parse(FText);
  end;
  Result := FRoot;
end;

procedure TStateValues.PutGlobal(const AEntry: TAtlasCatalogEntry; const AJson: string);
begin
  if AJson = '' then
  begin
    FText := TAtlasJsonText.Remove(FText, AEntry.Key);
  end
  else
  begin
    FText := TAtlasJsonText.SetValue(FText, AEntry.Key, AJson);
  end;
  FreeAndNil(FRoot);
end;

procedure TStateValues.PutDefault(const AEntry: TAtlasCatalogEntry);
begin
  if AEntry.Kind in [akString, akJson] then
  begin
    FStore.WriteString(AEntry.Name, DefaultValues.ReadString(AEntry.Name, ''));
  end
  else
  begin
    FStore.WriteInteger(AEntry.Name, DefaultValues.ReadInteger(AEntry.Name, 0));
  end;
end;

procedure TStateValues.PutPlugin(const AEntry: TAtlasCatalogEntry; AValue: TJSONValue);
begin
  case AEntry.Kind of
    akBoolean:
      FStore.WriteInteger(AEntry.Name, Ord(IsTrue(AValue)));
    akInteger:
      if AValue is TJSONNumber then
      begin
        FStore.WriteInteger(AEntry.Name, TJSONNumber(AValue).AsInt);
      end;
    akJson:
      if (AValue is TJSONArray) or (AValue is TJSONObject) then
      begin
        FStore.WriteString(AEntry.Name, AValue.ToJSON);
      end;
  else
    if TJsonRead.IsString(AValue) then
    begin
      FStore.WriteString(AEntry.Name, TJSONString(AValue).Value);
    end;
  end;
end;

function TStateValues.Get(AIndex: Integer): string;
var
  mEntry: TAtlasCatalogEntry;
begin
  mEntry := FCatalog[AIndex];
  if mEntry.Source = asPlugin then
  begin
    Exit(PluginJson(FStore, mEntry));
  end;
  Result := '';
  if Root <> nil then
  begin
    Result := TAtlasJsonText.ValueAt(Root, mEntry.Key);
  end;
end;

procedure TStateValues.Put(AIndex: Integer; const AJson: string);
var
  mEntry: TAtlasCatalogEntry;
  mValue: TJSONValue;
begin
  mEntry := FCatalog[AIndex];
  if mEntry.Source = asGlobal then
  begin
    PutGlobal(mEntry, AJson);
  end
  // Plugin: '' = Standard.
  else if AJson = '' then
  begin
    PutDefault(mEntry);
  end
  else
  begin
    mValue := TAtlasJsonValues.Parse(AJson);
    try
      if mValue <> nil then
      begin
        PutPlugin(mEntry, mValue);
      end;
    finally
      mValue.Free;
    end;
  end;
end;

function TStateValues.State: TAtlasSettingsState;
begin
  Result.Plugin := TAtlasPluginSettings.Defaults;
  Result.Plugin.Load(FStore);
  Result.GlobalText := FText;
end;

function Modified(ACatalog: TAtlasSettingsCatalog; AValues: TStateValues; AIndex: Integer): Boolean;
var
  mCurrent, mDefault: string;
begin
  Result := False;
  if not ACatalog[AIndex].Transferable then
  begin
    Exit;
  end;
  mCurrent := AValues.Get(AIndex);
  // settings.json: ein fehlender Schlüssel ist der Standard.
  if mCurrent = '' then
  begin
    Exit;
  end;
  mDefault := CatalogDefaultJson(ACatalog, AIndex);
  Result := (mDefault = '') or ((mCurrent <> mDefault) and not TAtlasJsonValues.Same(mCurrent, mDefault));
end;

/// <summary>JSON-Text eines Werts; Strings über Quote (Umlaute bleiben lesbar).</summary>
function ValueText(AValue: TJSONValue): string;
begin
  if TJsonRead.IsString(AValue) then
  begin
    Result := TJsonText.Quote(TJSONString(AValue).Value);
  end
  else
  begin
    Result := AValue.ToJSON;
  end;
end;

function CatalogDefaultJson(ACatalog: TAtlasSettingsCatalog; AIndex: Integer): string;
begin
  if ACatalog[AIndex].Source = asPlugin then
  begin
    Result := PluginJson(DefaultValues, ACatalog[AIndex]);
  end
  else
  begin
    Result := ACatalog[AIndex].DefaultJson;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Settings.Transfer', cTexts[TAtlasLanguage.German], cTexts[TAtlasLanguage.English]);

end.
