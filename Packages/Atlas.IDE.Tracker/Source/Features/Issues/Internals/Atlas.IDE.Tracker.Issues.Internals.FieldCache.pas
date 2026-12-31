/// <summary>Zuletzt gelesene Felder je Issue als Datei, damit die Feldleiste sofort etwas zeigt.</summary>
/// <remarks>
/// Zwischenspeicher der Feldleiste (#2434), ohne VCL und Open Tools API. Je Issue eine Datei
/// &lt;Ordner&gt;\&lt;Tracker&gt;\&lt;Kennung&gt;.fields neben der Vorschau (TAtlasTrackerIssueCache bildet beide
/// Namen). Die Endung ist eine eigene, weil die Vorschau beim Aufräumen jede *.json löscht, die sie nicht lesen kann.
/// - Höchstens cMaxAgeDays alt; Älteres gilt als fehlend und wird beim Aufräumen gelöscht.
/// - Eine andere Version gilt als fehlend. cVersion erhöhen, wenn ein Feld eine andere Bedeutung bekommt.
/// - Der Stand ist zum Zeigen da, nicht zum Schreiben: Werte und Übergänge können überholt sein.
/// Ein Token steht nie darin. Das Bild einer Person (#2455) steht wie in der Vorschau da (TAtlasTrackerUserJson).
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FieldCache;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Contract.Fields;

type
  /// <summary>Felder je Issue auf der Platte.</summary>
  TAtlasIssueFieldCache = class
  public const
    /// <summary>So viele Tage gilt ein Stand.</summary>
    cMaxAgeDays = 7;
    /// <summary>Aufbau der Datei.</summary>
    cVersion = 1;
    /// <summary>Endung der Dateien.</summary>
    cExtension = '.fields';
  private
    /// <summary>Ordner der Vorschau; '' = nichts speichern.</summary>
    FFolder: string;
    /// <summary>Zugriff auf die Platte.</summary>
    FFiles: IAtlasTrackerFiles;
    /// <summary>Datei zum Issue AKey; '' ohne Ordner, Server oder brauchbare Kennung.</summary>
    function FileOf(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
    /// <summary>Stand aus der Datei AFile; False, wenn sie fehlt, unlesbar oder zu alt ist.</summary>
    function ReadFresh(const AFile: string; out ASheet: TAtlasIssueFieldSheet): Boolean;
  public
    /// <summary>AFolder: Ordner der Vorschau, '' = nichts speichern; AFiles: Zugriff auf die Platte.</summary>
    constructor Create(const AFolder: string; const AFiles: IAtlasTrackerFiles);
    /// <summary>Letzter Stand der Felder von AKey; False ohne oder nach Ablauf.</summary>
    function TryLoad(const ATarget: TAtlasTrackerTarget; const AKey: string;
      out ASheet: TAtlasIssueFieldSheet): Boolean;
    /// <summary>ASheet merken; scheitert das Schreiben, fehlt nur der schnelle Anfang beim nächsten Mal.</summary>
    procedure Save(const ATarget: TAtlasTrackerTarget; const ASheet: TAtlasIssueFieldSheet);
    /// <summary>Abgelaufene und unlesbare Dateien löschen.</summary>
    procedure Prune;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.IDE.Tracker.Issues.Internals.Files,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Internals.UserJson,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.Text.Json;

const
  cPropId = 'id';
  cPropName = 'name';
  cPropKey = 'key';
  cPropProject = 'project';
  cPropProjectId = 'projectId';
  cPropVersion = 'version';
  cPropFetched = 'fetched';
  cPropFields = 'fields';
  cPropValues = 'values';
  cPropEvents = 'events';
  cPropProjectFieldId = 'projectFieldId';
  cPropTypeName = 'typeName';
  cPropKind = 'kind';
  cPropMulti = 'multi';
  cPropCanBeEmpty = 'canBeEmpty';
  cPropEmptyText = 'emptyText';
  cPropRestricted = 'restricted';
  cPropRaw = 'raw';
  cPropShown = 'shown';
  cPropLogin = 'login';
  cPropColor = 'color';
  cPropGroup = 'group';
  /// <summary>Art eines Felds in der Datei: Namen statt Ordnungszahlen, damit eine neue Art die alten nicht
  /// verschiebt.</summary>
  cKindNames: array[TAtlasIssueFieldType] of string = ('unknown', 'choice', 'user', 'group', 'stateMachine', 'text',
    'longText', 'whole', 'decimal', 'date', 'dateTime', 'period', 'board', 'project');

/// <summary>Jetzt in UTC.</summary>
function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

/// <summary>Werte als JSON-Liste.</summary>
function ValuesJson(const AValues: TArray<TAtlasIssueFieldValue>): TJSONArray;
var
  mItem: TJSONObject;
  mValue: TAtlasIssueFieldValue;
begin
  Result := TJSONArray.Create;
  for mValue in AValues do
  begin
    mItem := TJSONObject.Create;
    TJsonBuild.AddText(mItem, cPropId, mValue.Id);
    TJsonBuild.AddText(mItem, cPropName, mValue.Name);
    TJsonBuild.AddText(mItem, cPropLogin, mValue.Login);
    TAtlasTrackerUserJson.WriteAvatar(mItem, mValue.Avatar);
    TJsonBuild.AddText(mItem, cPropColor, mValue.Color);
    TJsonBuild.AddText(mItem, cPropGroup, mValue.Group);
    Result.AddElement(mItem);
  end;
end;

/// <summary>Übergänge als JSON-Liste.</summary>
function EventsJson(const AEvents: TArray<TAtlasTrackerTransition>): TJSONArray;
var
  mItem: TJSONObject;
  mEvent: TAtlasTrackerTransition;
begin
  Result := TJSONArray.Create;
  for mEvent in AEvents do
  begin
    mItem := TJSONObject.Create;
    TJsonBuild.AddText(mItem, cPropId, mEvent.Id);
    TJsonBuild.AddText(mItem, cPropName, mEvent.Name);
    Result.AddElement(mItem);
  end;
end;

/// <summary>Ein Feld als JSON-Objekt; leere Angaben fehlen darin.</summary>
function FieldJson(const AField: TAtlasIssueField): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, cPropId, AField.Id);
  TJsonBuild.AddText(Result, cPropProjectFieldId, AField.ProjectFieldId);
  TJsonBuild.AddText(Result, cPropName, AField.Name);
  TJsonBuild.AddText(Result, cPropTypeName, AField.TypeName);
  TJsonBuild.AddText(Result, cPropKind, cKindNames[AField.Kind]);
  TJsonBuild.AddFlag(Result, cPropMulti, AField.Multi);
  TJsonBuild.AddFlag(Result, cPropCanBeEmpty, AField.CanBeEmpty);
  TJsonBuild.AddText(Result, cPropEmptyText, AField.EmptyText);
  TJsonBuild.AddFlag(Result, cPropRestricted, AField.Restricted);
  TJsonBuild.AddText(Result, cPropRaw, AField.Raw);
  TJsonBuild.AddText(Result, cPropShown, AField.Shown);
  Result.AddPair(cPropValues, ValuesJson(AField.Values));
  Result.AddPair(cPropEvents, EventsJson(AField.Events));
end;

/// <summary>Das ganze Blatt als JSON-Text, ohne Felder, deren Wert sich nicht lesen ließ.</summary>
function SheetJson(const ASheet: TAtlasIssueFieldSheet): string;
var
  mRoot: TJSONObject;
  mFields: TJSONArray;
  mField: TAtlasIssueField;
begin
  mFields := TJSONArray.Create;
  for mField in ASheet.Fields do
  begin
    // Ein nicht gelesener Wert sähe beim nächsten Mal leer aus.
    if mField.Problem = '' then
    begin
      mFields.AddElement(FieldJson(mField));
    end;
  end;
  mRoot := TJSONObject.Create;
  mRoot.AddPair(cPropVersion, TJSONNumber.Create(TAtlasIssueFieldCache.cVersion));
  mRoot.AddPair(cPropKey, ASheet.Key);
  mRoot.AddPair(cPropProjectId, ASheet.ProjectId);
  mRoot.AddPair(cPropProject, ASheet.Project);
  mRoot.AddPair(cPropFetched, TJsonBuild.IsoTime(NowUtc));
  mRoot.AddPair(cPropFields, mFields);
  Result := TJsonBuild.TextAndFree(mRoot);
end;

/// <summary>Art zum Namen AName; ein unbekannter Name gibt Unknown, das Feld bleibt dann nur lesbar.</summary>
function KindOf(const AName: string): TAtlasIssueFieldType;
var
  mKind: TAtlasIssueFieldType;
begin
  Result := TAtlasIssueFieldType.Unknown;
  for mKind := Low(TAtlasIssueFieldType) to High(TAtlasIssueFieldType) do
  begin
    if cKindNames[mKind] = AName then
    begin
      Result := mKind;
    end;
  end;
end;

/// <summary>Werte des Felds AItem.</summary>
function ValuesOf(AItem: TJSONObject): TArray<TAtlasIssueFieldValue>;
var
  mItems: TArray<TJSONObject>;
  mIndex: Integer;
begin
  mItems := TJsonRead.Objects(AItem, cPropValues);
  Result := nil;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex].Id := TJsonRead.Text(mItems[mIndex], cPropId);
    Result[mIndex].Name := TJsonRead.Text(mItems[mIndex], cPropName);
    Result[mIndex].Login := TJsonRead.Text(mItems[mIndex], cPropLogin);
    Result[mIndex].Avatar := TAtlasTrackerUserJson.ReadAvatar(mItems[mIndex]);
    Result[mIndex].Color := TJsonRead.Text(mItems[mIndex], cPropColor);
    Result[mIndex].Group := TJsonRead.Text(mItems[mIndex], cPropGroup);
  end;
end;

/// <summary>Übergänge des Felds AItem.</summary>
function EventsOf(AItem: TJSONObject): TArray<TAtlasTrackerTransition>;
var
  mItems: TArray<TJSONObject>;
  mIndex: Integer;
begin
  mItems := TJsonRead.Objects(AItem, cPropEvents);
  Result := nil;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex].Id := TJsonRead.Text(mItems[mIndex], cPropId);
    Result[mIndex].Name := TJsonRead.Text(mItems[mIndex], cPropName);
  end;
end;

/// <summary>Feld aus seinem JSON-Objekt.</summary>
function FieldOf(AItem: TJSONObject): TAtlasIssueField;
begin
  Result := Default(TAtlasIssueField);
  Result.Id := TJsonRead.Text(AItem, cPropId);
  Result.ProjectFieldId := TJsonRead.Text(AItem, cPropProjectFieldId);
  Result.Name := TJsonRead.Text(AItem, cPropName);
  Result.TypeName := TJsonRead.Text(AItem, cPropTypeName);
  Result.Kind := KindOf(TJsonRead.Text(AItem, cPropKind));
  Result.Multi := TJsonRead.Flag(AItem, cPropMulti);
  Result.CanBeEmpty := TJsonRead.Flag(AItem, cPropCanBeEmpty);
  Result.EmptyText := TJsonRead.Text(AItem, cPropEmptyText);
  Result.Restricted := TJsonRead.Flag(AItem, cPropRestricted);
  Result.Raw := TJsonRead.Text(AItem, cPropRaw);
  Result.Shown := TJsonRead.Text(AItem, cPropShown);
  Result.Values := ValuesOf(AItem);
  Result.Events := EventsOf(AItem);
end;

/// <summary>Blatt und Zeitpunkt aus AJson; False bei ungültigem JSON, anderer Version oder ohne Kennung.</summary>
function ParseSheet(const AJson: string; out ASheet: TAtlasIssueFieldSheet; out AFetched: TDateTime): Boolean;
var
  mRoot: TJSONObject;
  mItem: TJSONObject;
begin
  ASheet := Default(TAtlasIssueFieldSheet);
  AFetched := 0;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := TJsonRead.Int(mRoot, cPropVersion) = TAtlasIssueFieldCache.cVersion;
    if Result then
    begin
      ASheet.Key := TJsonRead.Text(mRoot, cPropKey);
      ASheet.ProjectId := TJsonRead.Text(mRoot, cPropProjectId);
      ASheet.Project := TJsonRead.Text(mRoot, cPropProject);
      AFetched := TJsonRead.IsoTime(mRoot, cPropFetched, True);
      for mItem in TJsonRead.Objects(mRoot, cPropFields) do
      begin
        ASheet.Fields := ASheet.Fields + [FieldOf(mItem)];
      end;
      Result := ASheet.Key <> '';
    end;
  finally
    mRoot.Free;
  end;
end;

{ TAtlasIssueFieldCache }

constructor TAtlasIssueFieldCache.Create(const AFolder: string; const AFiles: IAtlasTrackerFiles);
begin
  inherited Create;
  FFolder := ExcludeTrailingPathDelimiter(AFolder);
  FFiles := AFiles;
end;

function TAtlasIssueFieldCache.FileOf(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
var
  mName: string;
begin
  Result := '';
  mName := TAtlasTrackerIssueCache.SafeName(AKey);
  if (FFolder <> '') and (mName <> '') and (ATarget.Server <> '') then
  begin
    Result := TAtlasTrackerFiles.Join(TAtlasTrackerFiles.Join(FFolder, TAtlasTrackerIssueCache.TrackerId(ATarget)),
      mName + cExtension);
  end;
end;

function TAtlasIssueFieldCache.ReadFresh(const AFile: string; out ASheet: TAtlasIssueFieldSheet): Boolean;
var
  mText: string;
  mFetched: TDateTime;
begin
  Result := FFiles.ReadText(AFile, mText) and ParseSheet(mText, ASheet, mFetched) and (mFetched > 0) and
    (NowUtc - mFetched <= cMaxAgeDays);
  if not Result then
  begin
    ASheet := Default(TAtlasIssueFieldSheet);
  end;
end;

function TAtlasIssueFieldCache.TryLoad(const ATarget: TAtlasTrackerTarget; const AKey: string;
  out ASheet: TAtlasIssueFieldSheet): Boolean;
var
  mFile: string;
begin
  ASheet := Default(TAtlasIssueFieldSheet);
  mFile := FileOf(ATarget, AKey);
  Result := (mFile <> '') and ReadFresh(mFile, ASheet);
end;

procedure TAtlasIssueFieldCache.Save(const ATarget: TAtlasTrackerTarget; const ASheet: TAtlasIssueFieldSheet);
var
  mFile: string;
begin
  mFile := FileOf(ATarget, ASheet.Key);
  if mFile <> '' then
  begin
    FFiles.ReplaceText(mFile, SheetJson(ASheet));
  end;
end;

procedure TAtlasIssueFieldCache.Prune;
var
  mFolder, mFile: string;
  mSheet: TAtlasIssueFieldSheet;
begin
  if (FFolder <> '') and FFiles.FolderExists(FFolder) then
  begin
    for mFolder in FFiles.Folders(FFolder) do
    begin
      for mFile in FFiles.Files(mFolder, '*' + cExtension) do
      begin
        if not ReadFresh(mFile, mSheet) then
        begin
          FFiles.DeleteFile(mFile);
        end;
      end;
      FFiles.RemoveEmptyFolder(mFolder);
    end;
  end;
end;

end.
