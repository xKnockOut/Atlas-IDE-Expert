/// <summary>Liest die Projektdatei .atlas in TAtlasTeamSettings und prüft dabei Typen, Zugangsdaten und
/// Pfade.</summary>
/// <remarks>
/// Projektdatei .atlas (#486): liest das Wurzelobjekt in TAtlasTeamSettings und
/// prüft dabei Typen, Zugangsdaten und Pfade (Meldungen in Issues). Finden,
/// Vorrang und Anzeige der Werte stehen in Atlas.Plugin.Settings.TeamFile.
/// </remarks>
unit Atlas.Plugin.Settings.TeamFile.Reader;

interface

uses
  System.JSON,
  Atlas.Plugin.Settings.HiddenPlaces,
  Atlas.Plugin.Settings.TeamFile;

type
  /// <summary>Liest das Wurzelobjekt der Projektdatei in TAtlasTeamSettings.</summary>
  TTeamReader = class
  private
    FTeam: TAtlasTeamSettings;
    /// <summary>Problem AKind am JSON-Pfad APath in die Liste der Meldungen aufnehmen.</summary>
    procedure Report(AKind: TAtlasTeamIssueKind; const APath: string);
    /// <summary>Meldet AKey als Zugangsdaten, wenn er danach aussieht.</summary>
    function IsCredential(const AKey, APath: string): Boolean;
    /// <summary>Meldet Zugangsdaten in einem unbekannten Wert (Schlüssel, Adressen).</summary>
    procedure ScanCredentials(AValue: TJSONValue; const APath: string);
    /// <summary>Text aus AValue; False und Meldung, wenn AValue kein String ist.</summary>
    function ReadString(AValue: TJSONValue; const APath: string; out AText: string): Boolean;
    /// <summary>URL aus AValue; False und Meldung, wenn sie kein String ist oder Zugangsdaten enthält.</summary>
    function ReadUrl(AValue: TJSONValue; const APath: string; out AText: string): Boolean;
    /// <summary>Relativer Pfad, der in der Wurzel bleibt.</summary>
    function ReadPath(AValue: TJSONValue; const APath: string; out AText: string): Boolean;
    /// <summary>Liste von Namen aus AValue; Einträge, die keine Strings sind, fallen mit Meldung weg.</summary>
    function ReadNames(AValue: TJSONValue; const APath: string): TArray<string>;
    /// <summary>Einen Schlüssel AKey des Abschnitts "naming" lesen.</summary>
    procedure ReadNamingKey(const AKey, APath: string; AValue: TJSONValue);
    /// <summary>Abschnitt "naming" lesen.</summary>
    procedure ReadNaming(AValue: TJSONValue);
    /// <summary>Ganze Zahl aus AValue; False und Meldung, wenn AValue keine Zahl ist, Nachkommastellen hat oder nicht
    /// in Integer passt (ANumber bleibt dann).</summary>
    function ReadInteger(AValue: TJSONValue; const APath: string; var ANumber: Integer): Boolean;
    /// <summary>Index einer Formatfunktion aus AValue lesen; False und Meldung bei ungültigem Wert.</summary>
    function ReadFormatIndex(AValue: TJSONValue; const APath: string; var AIndex: Integer): Boolean;
    /// <summary>Eine Formatfunktion aus AEntry lesen; False und Meldung bei ungültigem Eintrag.</summary>
    function ReadFormatFunction(AEntry: TJSONObject; const APath: string;
      out AFunction: TAtlasFormatFunction): Boolean;
    /// <summary>Parameter eines Startprofils aus AValue lesen (String oder Liste von Strings).</summary>
    function ReadParameters(AValue: TJSONValue; const APath: string; out AText: string): Boolean;
    /// <summary>Einen Schlüssel AKey eines Startprofils in AProfile lesen; False bei ungültigem Wert.</summary>
    function ReadProfileKey(const AKey, APath: string; AValue: TJSONValue; var AProfile: TAtlasStartProfile): Boolean;
    /// <summary>Eine ausgeblendete Stelle aus AItem lesen; False und Meldung bei ungültigem Eintrag.</summary>
    function ReadHiddenPlace(AItem: TJSONObject; const APath: string; out APlace: TAtlasHiddenPlace): Boolean;
    /// <summary>Namen der Kinder einer Anzeigeregel aus AField lesen.</summary>
    function ReadChildren(AField: TJSONValue; const APath: string): TArray<string>;
    /// <summary>Felder einer Anzeigeregel aus AValue in ARule lesen; False bei ungültigem Wert.</summary>
    function ReadDisplayFields(AValue: TJSONObject; const APath: string; var ARule: TAtlasTeamDisplayRule): Boolean;
    function ReadDisplayRule(AValue: TJSONValue; const APath: string; var ARule: TAtlasTeamDisplayRule;
      out AReported: Boolean): Boolean;
    function ReadProvider(AValue: TJSONValue; const APath: string; const AAllowed: array of string;
      out AProvider: string): Boolean;
    /// <summary>Wahrheitswert aus AValue in AFlag; False und Meldung, wenn AValue kein Boolean ist.</summary>
    function ReadBool(AValue: TJSONValue; const APath: string; var AFlag: Boolean): Boolean;
    /// <summary>Einen Schlüssel AKey des Abschnitts "ci" in ACi lesen; False bei unbekanntem Schlüssel.</summary>
    function ReadCiKey(const AKey, APath: string; AValue: TJSONValue; var ACi: TAtlasTeamCi): Boolean;
    /// <summary>Einen Schlüssel AKey des Abschnitts "tracker" in ATracker lesen; False bei unbekanntem
    /// Schlüssel.</summary>
    function ReadTrackerKey(const AKey, APath: string; AValue: TJSONValue; var ATracker: TAtlasTeamTracker): Boolean;
    /// <summary>Einen Schlüssel AKey des Abschnitts "vcs" in AVcs lesen; unbekannte Schlüssel werden
    /// gemeldet.</summary>
    procedure ReadVcsKey(const AKey, APath: string; AValue: TJSONValue; var AVcs: TAtlasTeamVcs);
    /// <summary>Einen Listenschlüssel AKey der Wurzel lesen; False, wenn AKey keiner ist.</summary>
    function ReadListKey(const AKey: string; AValue: TJSONValue): Boolean;
    /// <summary>Einen Schlüssel AKey der Wurzel lesen und an den passenden Leser geben; unbekannte Schlüssel werden
    /// gemeldet.</summary>
    procedure ReadKey(const AKey: string; AValue: TJSONValue);
    /// <summary>Abschnitt "formatFunctions" lesen.</summary>
    procedure ReadFormatFunctions(AValue: TJSONValue);
    /// <summary>Umgebungsvariablen eines Startprofils aus AValue lesen; False bei ungültigem Wert.</summary>
    function ReadEnvironment(AValue: TJSONValue; const APath: string;
      out AVariables: TArray<TAtlasTeamVariable>): Boolean;
    /// <summary>Ein Startprofil aus AValue lesen; False und Meldung bei ungültigem Eintrag.</summary>
    function ReadStartProfile(AValue: TJSONValue; const APath: string; out AProfile: TAtlasStartProfile): Boolean;
    /// <summary>Abschnitt "startProfiles" lesen.</summary>
    procedure ReadStartProfiles(AValue: TJSONValue);
    /// <summary>Abschnitt "ci" lesen.</summary>
    procedure ReadCi(AValue: TJSONValue);
    /// <summary>Abschnitt "tracker" lesen.</summary>
    procedure ReadTracker(AValue: TJSONValue);
    /// <summary>Abschnitt "vcs" lesen.</summary>
    procedure ReadVcs(AValue: TJSONValue);
    /// <summary>Abschnitt "hidden" lesen.</summary>
    procedure ReadHidden(AValue: TJSONValue);
    /// <summary>Abschnitt der Anzeigeregeln lesen.</summary>
    procedure ReadDisplayRules(AValue: TJSONValue);
    /// <summary>Array, das ein Modul selbst prüft, als JSON-Text; '' bei falschem Typ oder Zugangsdaten.</summary>
    function ArrayText(AValue: TJSONValue; const AKey: string): string;
    /// <summary>Formatversion der Datei lesen und prüfen.</summary>
    procedure ReadVersion(AValue: TJSONValue);
  public
    /// <summary>AFolder = Ordner von AFileName.</summary>
    constructor Create(const AFileName, AFolder, ARoot: string);
    /// <summary>Wurzelobjekt ARoot lesen.</summary>
    procedure Read(ARoot: TJSONObject);
    /// <summary>Datei ungültig; ALine/AColumn = erste fehlerhafte Stelle (0 = unbekannt).</summary>
    procedure Invalid(ALine, AColumn: Integer);
    /// <summary>Gelesene Teameinstellungen samt Meldungen.</summary>
    property Team: TAtlasTeamSettings read FTeam;
  end;

  /// <summary>Liest die Projektdatei .atlas (Finden und Vorrang in TAtlasTeamFile).</summary>
  TAtlasTeamFileParser = class
  public
    /// <summary>Liest den Text der Datei AFileName; ARoot begrenzt die Pfade ('' = Ordner der Datei).</summary>
    class function Parse(const AText, AFileName, ARoot: string): TAtlasTeamSettings; static;
  end;

/// <summary>Ordner von AFileName (Trenner „\“ oder „/“); '' ohne.</summary>
function FolderOf(const AFileName: string): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections, // Inline TJSONObject.GetPair, TJSONArray.GetValue (H2443)
  Atlas.Text.Checkin,
  Atlas.Text.Json,
  Atlas.Text.Jsonc,
  Atlas.Text.DebugDisplay,
  Atlas.Plugin.CiBuild.Contract;

function IsPrefixText(const AText: string): Boolean;
var
  mCh: Char;
begin
  for mCh in AText do
  begin
    if not CharInSet(mCh, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function IsHttpUrl(const AText: string): Boolean;
begin
  Result := StartsText('http://', AText) or StartsText('https://', AText);
end;

function FolderOf(const AFileName: string): string;
var
  mIndex: Integer;
begin
  for mIndex := Length(AFileName) downto 1 do
  begin
    if (AFileName[mIndex] = '\') or (AFileName[mIndex] = '/') then
    begin
      Exit(Copy(AFileName, 1, mIndex - 1));
    end;
  end;
  Result := '';
end;

{ TTeamReader }

constructor TTeamReader.Create(const AFileName, AFolder, ARoot: string);
begin
  inherited Create;
  FTeam := TAtlasTeamFile.Empty;
  FTeam.FileName := AFileName;
  FTeam.Folder := AFolder;
  FTeam.Root := ARoot;
  if FTeam.Root = '' then
  begin
    FTeam.Root := FTeam.Folder;
  end;
end;

procedure TTeamReader.Report(AKind: TAtlasTeamIssueKind; const APath: string);
begin
  FTeam.Issues := FTeam.Issues + [TAtlasTeamIssue.Create(AKind, APath)];
end;

function TTeamReader.IsCredential(const AKey, APath: string): Boolean;
begin
  Result := TTextCheckin.IsCredentialKey(AKey);
  if Result then
  begin
    Report(TAtlasTeamIssueKind.Credential, APath);
  end;
end;

procedure TTeamReader.ScanCredentials(AValue: TJSONValue; const APath: string);
var
  mIndex: Integer;
  mKey: string;
begin
  if AValue is TJSONObject then
  begin
    for mIndex := 0 to TJSONObject(AValue).Count - 1 do
    begin
      mKey := TJSONObject(AValue).Pairs[mIndex].JsonString.Value;
      if not IsCredential(mKey, APath + '.' + mKey) then
      begin
        ScanCredentials(TJSONObject(AValue).Pairs[mIndex].JsonValue, APath + '.' + mKey);
      end;
    end;
  end
  else if AValue is TJSONArray then
  begin
    for mIndex := 0 to TJSONArray(AValue).Count - 1 do
    begin
      ScanCredentials(TJSONArray(AValue).Items[mIndex], APath);
    end;
  end
  else if (AValue is TJSONString) and TTextCheckin.HasCredentialsInText(TJSONString(AValue).Value) then
  begin
    Report(TAtlasTeamIssueKind.Credential, APath);
  end;
end;

function TTeamReader.ReadString(AValue: TJSONValue; const APath: string; out AText: string): Boolean;
begin
  AText := '';
  // TJSONNumber erbt von TJSONString: Zahlen sind hier falsche Typen.
  Result := (AValue is TJSONString) and not (AValue is TJSONNumber);
  if not Result then
  begin
    Report(TAtlasTeamIssueKind.WrongType, APath);
    Exit;
  end;
  AText := Trim(TJSONString(AValue).Value);
  if TTextCheckin.HasUrlCredentials(AText) then
  begin
    Report(TAtlasTeamIssueKind.Credential, APath);
    AText := '';
    Result := False;
  end;
end;

function TTeamReader.ReadUrl(AValue: TJSONValue; const APath: string; out AText: string): Boolean;
begin
  Result := ReadString(AValue, APath, AText);
  if Result and (AText <> '') and not IsHttpUrl(AText) then
  begin
    Report(TAtlasTeamIssueKind.InvalidValue, APath);
    AText := '';
    Result := False;
  end;
end;

function TTeamReader.ReadPath(AValue: TJSONValue; const APath: string; out AText: string): Boolean;
begin
  Result := ReadString(AValue, APath, AText);
  if not Result or (AText = '') then
  begin
    Exit;
  end;
  if TTextCheckin.IsAbsolutePath(AText) then
  begin
    Report(TAtlasTeamIssueKind.AbsolutePath, APath);
  end
  else if not TTextCheckin.StaysInside(FTeam.Root, FTeam.Folder, AText) then
  begin
    Report(TAtlasTeamIssueKind.OutsidePath, APath);
  end
  else
  begin
    Exit(True);
  end;
  AText := '';
  Result := False;
end;

type
  /// <summary>Liest einen Pfad wie TTeamReader.ReadPath.</summary>
  TPathRead = function(AValue: TJSONValue; const APath: string; out AText: string): Boolean of object;
  /// <summary>Meldet ein Problem wie TTeamReader.Report.</summary>
  TIssueReport = procedure(AKind: TAtlasTeamIssueKind; const APath: string) of object;

/// <summary>Liste von Pfaden, jeder mit ARead gelesen; False bei falschem Typ, leerem oder abgelehntem Eintrag.
/// </summary>
function ReadPaths(AValue: TJSONValue; const APath: string; const ARead: TPathRead; const AReport: TIssueReport;
  out APaths: TArray<string>): Boolean;
var
  mIndex: Integer;
  mItem, mText: string;
begin
  APaths := nil;
  Result := AValue is TJSONArray;
  if not Result then
  begin
    AReport(TAtlasTeamIssueKind.WrongType, APath);
    Exit;
  end;
  for mIndex := 0 to TJSONArray(AValue).Count - 1 do
  begin
    mItem := Format('%s[%d]', [APath, mIndex]);
    if not ARead(TJSONArray(AValue).Items[mIndex], mItem, mText) then
    begin
      Result := False;
    end
    else if mText = '' then
    begin
      AReport(TAtlasTeamIssueKind.InvalidValue, mItem);
      Result := False;
    end
    else
    begin
      APaths := APaths + [mText];
    end;
  end;
end;

function TTeamReader.ReadNames(AValue: TJSONValue; const APath: string): TArray<string>;
var
  mIndex: Integer;
  mItem, mText: string;
begin
  Result := nil;
  if not (AValue is TJSONArray) then
  begin
    Report(TAtlasTeamIssueKind.WrongType, APath);
    Exit;
  end;
  for mIndex := 0 to TJSONArray(AValue).Count - 1 do
  begin
    mItem := Format('%s[%d]', [APath, mIndex]);
    if not ReadString(TJSONArray(AValue).Items[mIndex], mItem, mText) then
    begin
      Continue;
    end;
    if mText = '' then
    begin
      Report(TAtlasTeamIssueKind.InvalidValue, mItem);
    end
    else
    begin
      Result := Result + [mText];
    end;
  end;
end;

procedure TTeamReader.ReadNamingKey(const AKey, APath: string; AValue: TJSONValue);
var
  mKind: TAtlasNamingKind;
  mText: string;
begin
  for mKind := Low(TAtlasNamingKind) to High(TAtlasNamingKind) do
  begin
    if AKey <> cNamingKeys[mKind] then
    begin
      Continue;
    end;
    if not ReadString(AValue, APath, mText) then
    begin
      Exit;
    end;
    if not IsPrefixText(mText) then
    begin
      Report(TAtlasTeamIssueKind.InvalidValue, APath);
      Exit;
    end;
    FTeam.Naming[mKind] := mText;
    FTeam.HasNaming[mKind] := True;
    Exit;
  end;
  Report(TAtlasTeamIssueKind.UnknownKey, APath);
end;

procedure TTeamReader.ReadNaming(AValue: TJSONValue);
var
  mIndex: Integer;
  mKey, mPath: string;
begin
  if not (AValue is TJSONObject) then
  begin
    Report(TAtlasTeamIssueKind.WrongType, 'naming');
    Exit;
  end;
  for mIndex := 0 to TJSONObject(AValue).Count - 1 do
  begin
    mKey := TJSONObject(AValue).Pairs[mIndex].JsonString.Value;
    mPath := 'naming.' + mKey;
    if not IsCredential(mKey, mPath) then
    begin
      ReadNamingKey(mKey, mPath, TJSONObject(AValue).Pairs[mIndex].JsonValue);
    end;
  end;
end;

function TTeamReader.ReadInteger(AValue: TJSONValue; const APath: string; var ANumber: Integer): Boolean;
var
  mNumber: Int64;
begin
  if not (AValue is TJSONNumber) then
  begin
    Report(TAtlasTeamIssueKind.WrongType, APath);
    Exit(False);
  end;
  Result := TJsonRead.TryInt64Of(AValue, mNumber) and (mNumber >= Low(Integer)) and (mNumber <= High(Integer)) and
    (Frac(TJSONNumber(AValue).AsDouble) = 0);
  if Result then
  begin
    ANumber := Integer(mNumber);
  end
  else
  begin
    Report(TAtlasTeamIssueKind.InvalidValue, APath);
  end;
end;

function TTeamReader.ReadFormatIndex(AValue: TJSONValue; const APath: string; var AIndex: Integer): Boolean;
begin
  Result := ReadInteger(AValue, APath, AIndex);
end;

function TTeamReader.ReadFormatFunction(AEntry: TJSONObject; const APath: string;
  out AFunction: TAtlasFormatFunction): Boolean;
var
  mPair, mFormatIndex: Integer;
  mKey, mName: string;
  mValue: TJSONValue;
begin
  mName := '';
  mFormatIndex := -1;
  Result := True;
  for mPair := 0 to AEntry.Count - 1 do
  begin
    mKey := AEntry.Pairs[mPair].JsonString.Value;
    mValue := AEntry.Pairs[mPair].JsonValue;
    if IsCredential(mKey, APath + '.' + mKey) then
    begin
      Continue;
    end;
    if mKey = 'name' then
    begin
      Result := ReadString(mValue, APath + '.name', mName) and Result;
    end
    else if mKey = 'formatIndex' then
    begin
      Result := ReadFormatIndex(mValue, APath + '.formatIndex', mFormatIndex) and Result;
    end
    else
    begin
      Report(TAtlasTeamIssueKind.UnknownKey, APath + '.' + mKey);
    end;
  end;
  if Result and ((mName = '') or (mFormatIndex < 0)) then
  begin
    Report(TAtlasTeamIssueKind.InvalidValue, APath);
    Result := False;
  end;
  AFunction := TAtlasFormatFunction.Create(mName, mFormatIndex);
end;

function TTeamReader.ReadParameters(AValue: TJSONValue; const APath: string; out AText: string): Boolean;
begin
  Result := ReadString(AValue, APath, AText);
  if Result and TTextCheckin.ContainsMachinePath(AText) then
  begin
    Report(TAtlasTeamIssueKind.AbsolutePath, APath);
    Result := False;
  end;
end;

function TTeamReader.ReadProfileKey(const AKey, APath: string; AValue: TJSONValue;
  var AProfile: TAtlasStartProfile): Boolean;
const
  cName = 0;
  cParameters = 1;
  cWorkingDir = 2;
  cHost = 3;
  cEnvironment = 4;
  cBefore = 5;
  cAfter = 6;
  cLogFiles = 7;
begin
  if IsCredential(AKey, APath) then
  begin
    Exit(False);
  end;
  Result := True;
  case IndexStr(AKey, ['name', 'parameters', 'workingDir', 'host', 'environment', 'before', 'after',
    'logFiles']) of
    cName:
      Result := ReadString(AValue, APath, AProfile.Name);
    cParameters:
      Result := ReadParameters(AValue, APath, AProfile.Parameters);
    cWorkingDir:
      Result := ReadPath(AValue, APath, AProfile.WorkingDir);
    cHost:
      Result := ReadPath(AValue, APath, AProfile.Host);
    cEnvironment:
      Result := ReadEnvironment(AValue, APath, AProfile.Environment);
    cBefore:
      Result := ReadString(AValue, APath, AProfile.Before);
    cAfter:
      Result := ReadString(AValue, APath, AProfile.After);
    cLogFiles:
      Result := ReadPaths(AValue, APath, ReadPath, Report, AProfile.LogFiles);
  else
    Report(TAtlasTeamIssueKind.UnknownKey, APath);
    ScanCredentials(AValue, APath);
  end;
end;

function TTeamReader.ReadHiddenPlace(AItem: TJSONObject; const APath: string; out APlace: TAtlasHiddenPlace): Boolean;
var
  mMember: Integer;
  mKey, mSetting, mFileName, mAnchor: string;
  mValue: TJSONValue;
begin
  mSetting := '';
  mFileName := '';
  mAnchor := '';
  Result := True;
  for mMember := 0 to AItem.Count - 1 do
  begin
    mKey := AItem.Pairs[mMember].JsonString.Value;
    mValue := AItem.Pairs[mMember].JsonValue;
    if mKey = 'setting' then
    begin
      Result := ReadString(mValue, APath + '.setting', mSetting) and Result;
    end
    else if mKey = 'file' then
    begin
      Result := ReadPath(mValue, APath + '.file', mFileName) and Result;
    end
    else if mKey = 'anchor' then
    begin
      Result := ReadString(mValue, APath + '.anchor', mAnchor) and Result;
    end
    else
    begin
      Report(TAtlasTeamIssueKind.UnknownKey, APath + '.' + mKey);
    end;
  end;
  if Result and ((mSetting = '') or (mFileName = '')) then
  begin
    Report(TAtlasTeamIssueKind.InvalidValue, APath);
    Result := False;
  end;
  APlace := TAtlasHiddenPlace.Create(mSetting, mFileName, mAnchor);
end;

function TTeamReader.ReadChildren(AField: TJSONValue; const APath: string): TArray<string>;
begin
  // Liste oder kommagetrennt wie in // atlas-debug-children:
  if (AField is TJSONString) and not (AField is TJSONNumber) then
  begin
    Result := TDebugDisplayText.SplitNames(AField.Value);
  end
  else
  begin
    Result := TDebugDisplayText.SplitNames(string.Join(',', ReadNames(AField, APath)));
  end;
end;

function TTeamReader.ReadDisplayFields(AValue: TJSONObject; const APath: string;
  var ARule: TAtlasTeamDisplayRule): Boolean;
var
  mMember: Integer;
  mKey: string;
  mField: TJSONValue;
begin
  Result := True;
  for mMember := 0 to AValue.Count - 1 do
  begin
    mKey := AValue.Pairs[mMember].JsonString.Value;
    mField := AValue.Pairs[mMember].JsonValue;
    if mKey = 'template' then
    begin
      Result := ReadString(mField, APath + '.template', ARule.Template) and Result;
    end
    else if mKey = 'children' then
    begin
      ARule.Children := ReadChildren(mField, APath + '.children');
    end
    else
    begin
      Report(TAtlasTeamIssueKind.UnknownKey, APath + '.' + mKey);
    end;
  end;
end;

/// <summary>Ort eines Startprofils in Meldungen: mit Namen, sonst mit Index.</summary>
function ProfilePath(AEntry: TJSONObject; const APath: string): string;
var
  mValue: TJSONValue;
begin
  Result := APath;
  mValue := AEntry.GetValue('name');
  if (mValue is TJSONString) and (Trim(TJSONString(mValue).Value) <> '') then
  begin
    Result := Format('startProfiles[%s]', [Trim(TJSONString(mValue).Value)]);
  end;
end;

/// <summary>Anbieter in Kleinbuchstaben; False (gemeldet), wenn er nicht in AAllowed steht.</summary>
function TTeamReader.ReadProvider(AValue: TJSONValue; const APath: string; const AAllowed: array of string;
  out AProvider: string): Boolean;
begin
  Result := ReadString(AValue, APath, AProvider);
  if not Result then
  begin
    Exit;
  end;
  AProvider := LowerCase(AProvider);
  Result := MatchStr(AProvider, AAllowed);
  if not Result then
  begin
    Report(TAtlasTeamIssueKind.InvalidValue, APath);
  end;
end;

function TTeamReader.ReadBool(AValue: TJSONValue; const APath: string; var AFlag: Boolean): Boolean;
begin
  Result := AValue is TJSONBool;
  if Result then
  begin
    AFlag := TJSONBool(AValue).AsBoolean;
  end
  else
  begin
    Report(TAtlasTeamIssueKind.WrongType, APath);
  end;
end;

function TTeamReader.ReadCiKey(const AKey, APath: string; AValue: TJSONValue; var ACi: TAtlasTeamCi): Boolean;
const
  cProvider = 0;
  cUrl = 1;
  cJob = 2;
  cMultibranch = 3;
begin
  Result := True;
  case IndexStr(AKey, ['provider', 'url', 'job', 'multibranch']) of
    cProvider:
      Result := ReadProvider(AValue, APath, TAtlasCiJob.cProviders, ACi.Provider);
    cUrl:
      ReadUrl(AValue, APath, ACi.Url);
    cJob:
      ReadString(AValue, APath, ACi.Job);
    cMultibranch:
      ReadBool(AValue, APath, ACi.Multibranch);
  else
    Report(TAtlasTeamIssueKind.UnknownKey, APath);
    ScanCredentials(AValue, APath);
  end;
end;

function TTeamReader.ReadTrackerKey(const AKey, APath: string; AValue: TJSONValue;
  var ATracker: TAtlasTeamTracker): Boolean;
const
  cProvider = 0;
  cUrl = 1;
  cProject = 2;
  cTemplateFields = 3;
begin
  Result := True;
  case IndexStr(AKey, ['provider', 'url', 'project', 'templateFields']) of
    cProvider:
      Result := ReadProvider(AValue, APath, ['github', 'youtrack'], ATracker.Provider);
    cUrl:
      ReadUrl(AValue, APath, ATracker.Url);
    cProject:
      ReadString(AValue, APath, ATracker.Project);
    // Feld-Id → Text wie Umgebungsvariablen: Objekt aus Texten, ohne Zugangsdaten und Pfade (#2137).
    cTemplateFields:
      ReadEnvironment(AValue, APath, ATracker.TemplateFields);
  else
    Report(TAtlasTeamIssueKind.UnknownKey, APath);
    ScanCredentials(AValue, APath);
  end;
end;

function TTeamReader.ReadListKey(const AKey: string; AValue: TJSONValue): Boolean;
const
  cSnippets = 0;
  cSqlTargets = 1;
  cFileMethods = 2;
  cMainThreadExceptions = 3;
begin
  Result := True;
  case IndexStr(AKey, ['snippets', 'sqlTargets', 'fileMethods', 'mainThreadExceptions']) of
    cSnippets:
      ReadPath(AValue, AKey, FTeam.Snippets);
    cSqlTargets:
      FTeam.SqlTargets := TAtlasTeamFile.MergeNames(ReadNames(AValue, AKey), nil);
    cFileMethods:
      FTeam.FileMethods := TAtlasTeamFile.MergeNames(ReadNames(AValue, AKey), nil);
    cMainThreadExceptions:
      FTeam.MainThreadExceptions := TAtlasTeamFile.MergeNames(ReadNames(AValue, AKey), nil);
  else
    Result := False;
  end;
end;

procedure TTeamReader.ReadKey(const AKey: string; AValue: TJSONValue);
const
  cVersion = 0;
  cNaming = 1;
  cFormatFunctions = 2;
  cStartProfiles = 3;
  cCi = 4;
  cTracker = 5;
  cVcs = 6;
  cHidden = 7;
  cDisplayRules = 8;
  cLaunchGroups = 9;
  cExceptionRules = 10;
  cWelcomeTiles = 11;
begin
  if ReadListKey(AKey, AValue) then
  begin
    Exit;
  end;
  case IndexStr(AKey, ['version', 'naming', 'formatFunctions', 'startProfiles', 'ci', 'tracker', 'vcs',
    TAtlasHiddenPlaces.cKey, TAtlasTeamFile.cDisplayRulesKey, TAtlasTeamFile.cLaunchGroupsKey,
    TAtlasTeamFile.cExceptionRulesKey, TAtlasTeamFile.cWelcomeTilesKey]) of
    cVersion:
      ReadVersion(AValue);
    cNaming:
      ReadNaming(AValue);
    cFormatFunctions:
      ReadFormatFunctions(AValue);
    cStartProfiles:
      ReadStartProfiles(AValue);
    cCi:
      ReadCi(AValue);
    cTracker:
      ReadTracker(AValue);
    cVcs:
      ReadVcs(AValue);
    cHidden:
      ReadHidden(AValue);
    cDisplayRules:
      ReadDisplayRules(AValue);
    cLaunchGroups:
      FTeam.LaunchGroups := ArrayText(AValue, AKey);
    cExceptionRules:
      FTeam.ExceptionRules := ArrayText(AValue, AKey);
    cWelcomeTiles:
      FTeam.WelcomeTiles := ArrayText(AValue, AKey);
  else
    Report(TAtlasTeamIssueKind.UnknownKey, AKey);
    ScanCredentials(AValue, AKey);
  end;
end;

/// <summary>Vorlage oder Kinder, und eine Vorlage muss sich lesen lassen.</summary>
function DisplayRuleValid(const ARule: TAtlasTeamDisplayRule): Boolean;
begin
  if ARule.Template = '' then
  begin
    Result := ARule.Children <> nil;
  end
  else
  begin
    Result := TDebugDisplayTemplate.Parse(ARule.Template).Valid;
  end;
end;

/// <summary>Eine Regel aus AValue (Objekt oder nur die Vorlage); False ohne Meldung, wenn der Wert schon falsch
/// gemeldet ist (AReported).</summary>
function TTeamReader.ReadDisplayRule(AValue: TJSONValue; const APath: string; var ARule: TAtlasTeamDisplayRule;
  out AReported: Boolean): Boolean;
begin
  AReported := False;
  if AValue is TJSONObject then
  begin
    Result := ReadDisplayFields(TJSONObject(AValue), APath, ARule) and (ARule.TypeName <> '');
  end
  else
  begin
    AReported := not ReadString(AValue, APath, ARule.Template);
    Result := not AReported and (ARule.TypeName <> '');
  end;
  Result := Result and DisplayRuleValid(ARule);
end;

procedure TTeamReader.ReadFormatFunctions(AValue: TJSONValue);
var
  mIndex: Integer;
  mItem: string;
  mFunction: TAtlasFormatFunction;
begin
  if not (AValue is TJSONArray) then
  begin
    Report(TAtlasTeamIssueKind.WrongType, 'formatFunctions');
    Exit;
  end;
  for mIndex := 0 to TJSONArray(AValue).Count - 1 do
  begin
    mItem := Format('formatFunctions[%d]', [mIndex]);
    if not (TJSONArray(AValue).Items[mIndex] is TJSONObject) then
    begin
      Report(TAtlasTeamIssueKind.WrongType, mItem);
    end
    else if ReadFormatFunction(TJSONObject(TJSONArray(AValue).Items[mIndex]), mItem, mFunction) then
    begin
      FTeam.FormatFunctions := TAtlasTeamFile.MergeFormatFunctions(FTeam.FormatFunctions, [mFunction]);
    end;
  end;
end;

function TTeamReader.ReadEnvironment(AValue: TJSONValue; const APath: string;
  out AVariables: TArray<TAtlasTeamVariable>): Boolean;
var
  mIndex: Integer;
  mVariable: TAtlasTeamVariable;
  mPath: string;
begin
  AVariables := nil;
  if not (AValue is TJSONObject) then
  begin
    Report(TAtlasTeamIssueKind.WrongType, APath);
    Exit(False);
  end;
  Result := True;
  for mIndex := 0 to TJSONObject(AValue).Count - 1 do
  begin
    mVariable.Name := TJSONObject(AValue).Pairs[mIndex].JsonString.Value;
    mPath := APath + '.' + mVariable.Name;
    if TTextCheckin.IsCredentialName(mVariable.Name) then
    begin
      Report(TAtlasTeamIssueKind.Credential, mPath);
      Result := False;
      Continue;
    end;
    if not ReadString(TJSONObject(AValue).Pairs[mIndex].JsonValue, mPath, mVariable.Value) then
    begin
      Result := False;
      Continue;
    end;
    if TTextCheckin.ContainsMachinePath(mVariable.Value) then
    begin
      Report(TAtlasTeamIssueKind.AbsolutePath, mPath);
      Result := False;
      Continue;
    end;
    AVariables := AVariables + [mVariable];
  end;
end;

function TTeamReader.ReadStartProfile(AValue: TJSONValue; const APath: string;
  out AProfile: TAtlasStartProfile): Boolean;
var
  mIndex: Integer;
  mEntry: TJSONObject;
  mKey, mPath: string;
begin
  AProfile := Default(TAtlasStartProfile);
  if not (AValue is TJSONObject) then
  begin
    Report(TAtlasTeamIssueKind.WrongType, APath);
    Exit(False);
  end;
  mEntry := TJSONObject(AValue);
  mPath := ProfilePath(mEntry, APath);
  Result := True;
  for mIndex := 0 to mEntry.Count - 1 do
  begin
    mKey := mEntry.Pairs[mIndex].JsonString.Value;
    Result := ReadProfileKey(mKey, mPath + '.' + mKey, mEntry.Pairs[mIndex].JsonValue, AProfile) and Result;
  end;
  if Result and (AProfile.Name = '') then
  begin
    Report(TAtlasTeamIssueKind.InvalidValue, mPath + '.name');
    Result := False;
  end;
end;

procedure TTeamReader.ReadStartProfiles(AValue: TJSONValue);
var
  mIndex: Integer;
  mProfile: TAtlasStartProfile;
begin
  if not (AValue is TJSONArray) then
  begin
    Report(TAtlasTeamIssueKind.WrongType, 'startProfiles');
    Exit;
  end;
  for mIndex := 0 to TJSONArray(AValue).Count - 1 do
  begin
    if not ReadStartProfile(TJSONArray(AValue).Items[mIndex], Format('startProfiles[%d]', [mIndex]), mProfile) then
    begin
      Continue;
    end;
    if FTeam.IndexOfProfile(mProfile.Name) >= 0 then
    begin
      Report(TAtlasTeamIssueKind.InvalidValue, Format('startProfiles[%s]', [mProfile.Name]));
    end
    else
    begin
      FTeam.StartProfiles := FTeam.StartProfiles + [mProfile];
    end;
  end;
end;

procedure TTeamReader.ReadCi(AValue: TJSONValue);
var
  mIndex: Integer;
  mKey, mPath: string;
  mCi: TAtlasTeamCi;
begin
  if not (AValue is TJSONObject) then
  begin
    Report(TAtlasTeamIssueKind.WrongType, 'ci');
    Exit;
  end;
  // Ohne "provider" gilt welcomePage.tests.ci.provider (Vorgabe jenkins).
  mCi := Default(TAtlasTeamCi);
  for mIndex := 0 to TJSONObject(AValue).Count - 1 do
  begin
    mKey := TJSONObject(AValue).Pairs[mIndex].JsonString.Value;
    mPath := 'ci.' + mKey;
    // Ein unbekannter Anbieter verwirft den ganzen Abschnitt.
    if not IsCredential(mKey, mPath) and not ReadCiKey(mKey, mPath, TJSONObject(AValue).Pairs[mIndex].JsonValue,
      mCi) then
    begin
      Exit;
    end;
  end;
  FTeam.Ci := mCi;
end;

procedure TTeamReader.ReadTracker(AValue: TJSONValue);
var
  mIndex: Integer;
  mKey, mPath: string;
  mTracker: TAtlasTeamTracker;
begin
  if not (AValue is TJSONObject) then
  begin
    Report(TAtlasTeamIssueKind.WrongType, 'tracker');
    Exit;
  end;
  mTracker := Default(TAtlasTeamTracker);
  for mIndex := 0 to TJSONObject(AValue).Count - 1 do
  begin
    mKey := TJSONObject(AValue).Pairs[mIndex].JsonString.Value;
    mPath := 'tracker.' + mKey;
    // Ein unbekannter Anbieter verwirft den ganzen Abschnitt.
    if not IsCredential(mKey, mPath) and not ReadTrackerKey(mKey, mPath,
      TJSONObject(AValue).Pairs[mIndex].JsonValue, mTracker) then
    begin
      Exit;
    end;
  end;
  if (mTracker.Provider = '') and (mTracker.Url <> '') then
  begin
    Report(TAtlasTeamIssueKind.InvalidValue, 'tracker.provider');
    Exit;
  end;
  FTeam.Tracker := mTracker;
end;

procedure TTeamReader.ReadVcs(AValue: TJSONValue);
var
  mIndex: Integer;
  mKey, mPath: string;
  mVcs: TAtlasTeamVcs;
begin
  if not (AValue is TJSONObject) then
  begin
    Report(TAtlasTeamIssueKind.WrongType, 'vcs');
    Exit;
  end;
  mVcs := Default(TAtlasTeamVcs);
  for mIndex := 0 to TJSONObject(AValue).Count - 1 do
  begin
    mKey := TJSONObject(AValue).Pairs[mIndex].JsonString.Value;
    mPath := 'vcs.' + mKey;
    if not IsCredential(mKey, mPath) then
    begin
      ReadVcsKey(mKey, mPath, TJSONObject(AValue).Pairs[mIndex].JsonValue, mVcs);
    end;
  end;
  FTeam.Vcs := mVcs;
end;

/// <summary>Leerzeichen und Steuerzeichen gibt es in keinem Branch-Namen; ein solcher Wert gilt nicht.</summary>
function IsBranchText(const AText: string): Boolean;
begin
  Result := (Trim(AText) <> '') and (Trim(AText).IndexOfAny([' ', #9, #10, #13]) < 0);
end;

procedure TTeamReader.ReadVcsKey(const AKey, APath: string; AValue: TJSONValue; var AVcs: TAtlasTeamVcs);
var
  mText: string;
begin
  if (AKey <> 'provider') and (AKey <> 'mainBranch') then
  begin
    Report(TAtlasTeamIssueKind.UnknownKey, APath);
    ScanCredentials(AValue, APath);
    Exit;
  end;
  if not ReadString(AValue, APath, mText) then
  begin
    Exit;
  end;
  if AKey = 'mainBranch' then
  begin
    if IsBranchText(mText) then
    begin
      AVcs.MainBranch := Trim(mText);
    end
    else
    begin
      Report(TAtlasTeamIssueKind.InvalidValue, APath);
    end;
  end
  else if MatchStr(LowerCase(Trim(mText)), ['auto', 'git', 'svn', 'off']) then
  begin
    AVcs.Provider := LowerCase(Trim(mText));
  end
  else
  begin
    Report(TAtlasTeamIssueKind.InvalidValue, APath);
  end;
end;

procedure TTeamReader.ReadHidden(AValue: TJSONValue);
var
  mIndex: Integer;
  mItem: TJSONValue;
  mPath: string;
  mPlace: TAtlasHiddenPlace;
begin
  if not (AValue is TJSONArray) then
  begin
    Report(TAtlasTeamIssueKind.WrongType, TAtlasHiddenPlaces.cKey);
    Exit;
  end;
  for mIndex := 0 to TJSONArray(AValue).Count - 1 do
  begin
    mItem := TJSONArray(AValue).Items[mIndex];
    mPath := Format('%s[%d]', [TAtlasHiddenPlaces.cKey, mIndex]);
    if not (mItem is TJSONObject) then
    begin
      Report(TAtlasTeamIssueKind.WrongType, mPath);
    end
    else if ReadHiddenPlace(TJSONObject(mItem), mPath, mPlace) then
    begin
      FTeam.Hidden := FTeam.Hidden + [mPlace];
    end;
  end;
end;

procedure TTeamReader.ReadDisplayRules(AValue: TJSONValue);
var
  mIndex: Integer;
  mPath: string;
  mRule: TAtlasTeamDisplayRule;
  mReported: Boolean;
begin
  if not (AValue is TJSONObject) then
  begin
    Report(TAtlasTeamIssueKind.WrongType, TAtlasTeamFile.cDisplayRulesKey);
    Exit;
  end;
  for mIndex := 0 to TJSONObject(AValue).Count - 1 do
  begin
    mRule := Default(TAtlasTeamDisplayRule);
    mRule.TypeName := Trim(TJSONObject(AValue).Pairs[mIndex].JsonString.Value);
    mPath := TAtlasTeamFile.cDisplayRulesKey + '.' + mRule.TypeName;
    if ReadDisplayRule(TJSONObject(AValue).Pairs[mIndex].JsonValue, mPath, mRule, mReported) then
    begin
      FTeam.DisplayRules := FTeam.DisplayRules + [mRule];
    end
    else if not mReported then
    begin
      Report(TAtlasTeamIssueKind.InvalidValue, mPath);
    end;
  end;
end;

function TTeamReader.ArrayText(AValue: TJSONValue; const AKey: string): string;
var
  mIssues: Integer;
begin
  Result := '';
  if not (AValue is TJSONArray) then
  begin
    Report(TAtlasTeamIssueKind.WrongType, AKey);
    Exit;
  end;
  // Inhalt prüft das Modul (Startverbünde, Exception-Regeln); hier nur: keine Zugangsdaten (dann gilt der ganze
  // Wert nicht).
  mIssues := Length(FTeam.Issues);
  ScanCredentials(AValue, AKey);
  if Length(FTeam.Issues) = mIssues then
  begin
    Result := AValue.ToJSON([]);
  end;
end;

procedure TTeamReader.ReadVersion(AValue: TJSONValue);
var
  mVersion: Integer;
begin
  mVersion := 0;
  if not ReadInteger(AValue, 'version', mVersion) then
  begin
    Exit;
  end;
  if mVersion < 1 then
  begin
    Report(TAtlasTeamIssueKind.InvalidValue, 'version');
    Exit;
  end;
  FTeam.Version := mVersion;
  if mVersion > TAtlasTeamFile.cCurrentVersion then
  begin
    Report(TAtlasTeamIssueKind.Version, 'version');
  end;
end;

procedure TTeamReader.Read(ARoot: TJSONObject);
var
  mIndex: Integer;
  mKey: string;
  mHasVersion: Boolean;
begin
  FTeam.Valid := True;
  mHasVersion := False;
  for mIndex := 0 to ARoot.Count - 1 do
  begin
    mKey := ARoot.Pairs[mIndex].JsonString.Value;
    if not IsCredential(mKey, mKey) and (mKey <> '$schema') then
    begin
      mHasVersion := mHasVersion or (mKey = 'version');
      ReadKey(mKey, ARoot.Pairs[mIndex].JsonValue);
    end;
  end;
  if not mHasVersion then
  begin
    Report(TAtlasTeamIssueKind.Version, 'version');
  end;
end;

procedure TTeamReader.Invalid(ALine, AColumn: Integer);
var
  mIssue: TAtlasTeamIssue;
begin
  FTeam.Valid := False;
  mIssue := TAtlasTeamIssue.Create(TAtlasTeamIssueKind.Syntax, '');
  mIssue.Line := ALine;
  mIssue.Column := AColumn;
  FTeam.Issues := FTeam.Issues + [mIssue];
end;

{ TAtlasTeamFileParser }

class function TAtlasTeamFileParser.Parse(const AText, AFileName, ARoot: string): TAtlasTeamSettings;
var
  mReader: TTeamReader;
  mValue: TJSONValue;
  mOffset, mLine, mColumn: Integer;
begin
  mReader := TTeamReader.Create(AFileName, FolderOf(AFileName), ARoot);
  try
    mValue := nil;
    if Trim(AText) <> '' then
    begin
      mValue := TJSONObject.ParseJSONValue(TJsoncScanner.StripComments(AText));
    end;
    try
      if mValue is TJSONObject then
      begin
        mReader.Read(TJSONObject(mValue));
      end
      else
      begin
        // Wo es hakt, sagt die Meldung mit Zeile und Spalte (sonst sucht man in der Datei nach dem Fehler).
        mLine := 0;
        mColumn := 0;
        mOffset := TJsoncScanner.SyntaxError(AText);
        if mOffset > 0 then
        begin
          TJsoncScanner.LineColumn(AText, mOffset, mLine, mColumn);
        end;
        mReader.Invalid(mLine, mColumn);
      end;
    finally
      mValue.Free;
    end;
    Result := mReader.Team;
  finally
    mReader.Free;
  end;
end;

end.
