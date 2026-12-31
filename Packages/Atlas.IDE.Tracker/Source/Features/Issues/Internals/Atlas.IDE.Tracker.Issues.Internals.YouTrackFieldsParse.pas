/// <summary>Antworten von YouTrack zu den Feldern eines Issues lesen, ohne Netz.</summary>
/// <remarks>
/// Felder eines Issues mit Art und Wert, erlaubte Werte, Boards mit Sprints und Projekte (#2434), ohne Netz und daher
/// testbar; Adressen und Schreiben stehen in Atlas.IDE.Tracker.Issues.Internals.YouTrackFields.
/// - Art: „fieldType“ des Projektfelds ("enum[1]", "version[*]", "date and time"), Mehrfachwahl bei "[*]"; ohne
///   bekannten Feldtyp entscheidet „$type“ des Felds am Issue. Eine Zustandsmaschine verrät nur „$type“.
/// - Zeiträume tragen Minuten, wenn YouTrack sie nennt (die Länge von Tag und Woche ist dort eingestellt), sonst seine
///   Schreibweise.
/// - Personen bringen ihr Bild mit (#2455); welche Adresse gilt, prüft
/// Atlas.IDE.Tracker.Issues.Internals.YouTrackPeople.
/// - Ein Board ohne Sprints führt YouTrack in der API als Board mit einem einzigen Sprint: Als Wert steht dann der Name
///   des Boards ohne Gruppe.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackFieldsParse;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Fields;

type
  /// <summary>Liest die Antworten zu Feldern, Werten, Boards und Projekten.</summary>
  TAtlasYouTrackFieldsParse = class
  public
    /// <summary>Art zum Feldtyp AFieldType ("user[*]") bzw. zum $type ATypeName; AMulti: mehrere Werte.</summary>
    class function KindOf(const AFieldType, ATypeName: string; out AMulti: Boolean): TAtlasIssueFieldType; static;
    /// <summary>Blatt aus der Antwort zum Issue: Felder wie geliefert, dann Boards aus ASprintsJson, dann das Projekt.
    /// ASprintsJson ohne lesbare Liste: keine Zeile für Boards. AServer: TAtlasTrackerTarget.Server. False ohne Issue
    /// in AIssueJson.</summary>
    class function Sheet(const AIssueJson, ASprintsJson, AServer: string; out ASheet: TAtlasIssueFieldSheet): Boolean;
      static;
    /// <summary>Zeile für Boards, deren Sprints sich nicht lesen ließen, an ihrer Stelle in ASheet einfügen; AProblem
    /// ist der Grund.</summary>
    class procedure AddUnreadBoards(var ASheet: TAtlasIssueFieldSheet; const AProblem: string); static;
    /// <summary>Erlaubte Werte eines Projektfelds („bundle“) nach ihrer Reihenfolge, ohne archivierte Werte und
    /// gesperrte Personen; leer ohne Werteliste. AServer: TAtlasTrackerTarget.Server. False bei ungültigem JSON.
    /// </summary>
    class function Bundle(const AJson, AServer: string; out AValues: TArray<TAtlasIssueFieldValue>): Boolean; static;
    /// <summary>Sprints der Boards des Projekts AProjectId ('' = aller Boards), ohne archivierte. ACount: Boards in der
    /// Antwort, auch die anderer Projekte. False bei ungültigem JSON.</summary>
    class function Boards(const AJson, AProjectId: string; out AValues: TArray<TAtlasIssueFieldValue>;
      out ACount: Integer): Boolean; static;
    /// <summary>Projekte ohne archivierte. False bei ungültigem JSON.</summary>
    class function Projects(const AJson: string; out AValues: TArray<TAtlasIssueFieldValue>): Boolean; static;
    /// <summary>Gruppen. False bei ungültigem JSON.</summary>
    class function Groups(const AJson: string; out AValues: TArray<TAtlasIssueFieldValue>): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.JSON,
  System.SysUtils,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackPeople,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

type
  /// <summary>Eine Feldart in den beiden Schreibweisen von YouTrack.</summary>
  TKindName = record
    /// <summary>Feldtyp vor der Klammer ("enum[1]").</summary>
    Base: string;
    /// <summary>Kern von „$type“ ohne „Single“ bzw. „Multi“ und „IssueCustomField“; '' = dort nicht erkennbar.
    /// </summary>
    TypeName: string;
    /// <summary>Wie das Feld bearbeitet wird.</summary>
    Kind: TAtlasIssueFieldType;
  end;

const
  /// <summary>Bekannte Feldarten.</summary>
  cKindNames: array[0..13] of TKindName = (
    (Base: 'enum'; TypeName: 'Enum'; Kind: TAtlasIssueFieldType.Choice),
    (Base: 'state'; TypeName: 'State'; Kind: TAtlasIssueFieldType.Choice),
    (Base: 'version'; TypeName: 'Version'; Kind: TAtlasIssueFieldType.Choice),
    (Base: 'ownedField'; TypeName: 'Owned'; Kind: TAtlasIssueFieldType.Choice),
    (Base: 'build'; TypeName: 'Build'; Kind: TAtlasIssueFieldType.Choice),
    (Base: 'user'; TypeName: 'User'; Kind: TAtlasIssueFieldType.User),
    (Base: 'group'; TypeName: 'Group'; Kind: TAtlasIssueFieldType.Group),
    (Base: 'string'; TypeName: ''; Kind: TAtlasIssueFieldType.Text),
    (Base: 'text'; TypeName: 'Text'; Kind: TAtlasIssueFieldType.LongText),
    (Base: 'integer'; TypeName: ''; Kind: TAtlasIssueFieldType.Whole),
    (Base: 'float'; TypeName: ''; Kind: TAtlasIssueFieldType.Decimal),
    (Base: 'date'; TypeName: 'Date'; Kind: TAtlasIssueFieldType.Date),
    (Base: 'date and time'; TypeName: ''; Kind: TAtlasIssueFieldType.DateTime),
    (Base: 'period'; TypeName: 'Period'; Kind: TAtlasIssueFieldType.Period));
  /// <summary>Gemeinsames Ende von „$type“ aller Felder am Issue.</summary>
  cTypeSuffix = 'IssueCustomField';
  /// <summary>Anfang von „$type“ bei Feldern mit einem bzw. mehreren Werten.</summary>
  cSinglePrefix = 'Single';
  cMultiPrefix = 'Multi';
  /// <summary>Kennung der Farbe „ohne“ in der Palette von YouTrack.</summary>
  cNoColor = '0';
  /// <summary>Längen von #rgb und #rrggbb.</summary>
  cShortColor = 4;
  cLongColor = 7;

/// <summary>Farbe eines Werts als #rrggbb; '' ohne.</summary>
function ColorOf(AValue: TJSONObject): string;
var
  mColor: TJSONObject;
  mText: string;
  mDigit: Char;
begin
  Result := '';
  mColor := TJsonRead.Obj(AValue, 'color');
  mText := TJsonRead.TrimmedText(mColor, 'background');
  if (TJsonRead.Text(mColor, 'id') = cNoColor) or not mText.StartsWith('#') then
  begin
    Exit;
  end;
  if Length(mText) = cShortColor then
  begin
    Result := '#';
    for mDigit in mText.Substring(1) do
    begin
      Result := Result + mDigit + mDigit;
    end;
  end
  else if Length(mText) = cLongColor then
  begin
    Result := mText;
  end;
end;

/// <summary>Ein Wert aus AItem: Person mit Anmeldenamen und Bild beim Server AServer, sonst ID, Name und Farbe.
/// </summary>
function ValueOf(AItem: TJSONObject; const AServer: string): TAtlasIssueFieldValue;
var
  mLogin: string;
begin
  mLogin := TJsonRead.TrimmedText(AItem, 'login');
  if mLogin <> '' then
  begin
    Result := TAtlasIssueFieldValue.Person(TJsonRead.Text(AItem, 'id'), mLogin,
      Trim(TAtlasYouTrackJson.FirstText(AItem, 'fullName', 'name')));
    Result.Avatar := TAtlasYouTrackPeople.UserOf(AItem, AServer).Avatar;
  end
  else
  begin
    Result := TAtlasIssueFieldValue.Create(TJsonRead.Text(AItem, 'id'),
      Trim(TAtlasYouTrackJson.FirstText(AItem, 'name', 'presentation')));
    Result.Color := ColorOf(AItem);
  end;
end;

/// <summary>Werte aus AValue: ein Objekt oder eine Liste; leer bei null. AServer wie bei ValueOf.</summary>
function ValuesOf(AValue: TJSONValue; const AServer: string): TArray<TAtlasIssueFieldValue>;
var
  mItem: TJSONValue;
begin
  Result := nil;
  if AValue is TJSONObject then
  begin
    Result := [ValueOf(TJSONObject(AValue), AServer)];
  end
  else if AValue is TJSONArray then
  begin
    for mItem in TJSONArray(AValue) do
    begin
      if mItem is TJSONObject then
      begin
        Result := Result + [ValueOf(TJSONObject(mItem), AServer)];
      end;
    end;
  end;
end;

/// <summary>Sprint AItem des Boards ABoard; ein Board ohne Sprints heißt wie das Board und hat keine Gruppe.
/// </summary>
function SprintValue(AItem, ABoard: TJSONObject): TAtlasIssueFieldValue;
begin
  Result := TAtlasIssueFieldValue.Create(TJsonRead.Text(AItem, 'id'), TJsonRead.TrimmedText(ABoard, 'name'));
  if not TJsonRead.Flag(TJsonRead.Obj(ABoard, 'sprintsSettings'), 'disableSprints') then
  begin
    Result.Group := Result.Name;
    Result.Name := TJsonRead.TrimmedText(AItem, 'name');
  end;
end;

/// <summary>Projekt AProject; das Kürzel steht in Klammern dahinter, wenn es nicht schon der Name ist.</summary>
function ProjectValue(AProject: TJSONObject): TAtlasIssueFieldValue;
var
  mShort: string;
begin
  mShort := TJsonRead.TrimmedText(AProject, 'shortName');
  Result := TAtlasIssueFieldValue.Create(TJsonRead.Text(AProject, 'id'), TJsonRead.TrimmedText(AProject, 'name'));
  if Result.Name = '' then
  begin
    Result.Name := mShort;
  end
  else if (mShort <> '') and (Result.Name <> mShort) then
  begin
    Result.Name := Format('%s (%s)', [Result.Name, mShort]);
  end;
end;

/// <summary>Zeitraum des Felds AItem: Minuten bzw. Schreibweise in Raw, Anzeige in Shown.</summary>
procedure TakePeriod(AItem: TJSONObject; var AField: TAtlasIssueField);
var
  mValue: TJSONObject;
  mMinutes: Int64;
begin
  mValue := TJsonRead.Obj(AItem, 'value');
  AField.Shown := TJsonRead.TrimmedText(mValue, 'presentation');
  AField.Raw := AField.Shown;
  if TJsonRead.TryInt64(mValue, 'minutes', mMinutes) then
  begin
    AField.Raw := IntToStr(mMinutes);
  end;
end;

/// <summary>Wert eines einfachen Felds in neutraler Schreibweise nach AField.Raw.</summary>
procedure TakeRaw(AItem: TJSONObject; var AField: TAtlasIssueField);
var
  mNumber: Int64;
begin
  case AField.Kind of
    TAtlasIssueFieldType.Period:
      TakePeriod(AItem, AField);
    TAtlasIssueFieldType.LongText:
      AField.Raw := TJsonRead.Text(TJsonRead.Obj(AItem, 'value'), 'text');
    TAtlasIssueFieldType.Text:
      AField.Raw := TJsonRead.Text(AItem, 'value');
    TAtlasIssueFieldType.Decimal:
      if TJsonRead.Value(AItem, 'value') is TJSONNumber then
      begin
        AField.Raw := FloatToStr(TJsonRead.Float(AItem, 'value'), TFormatSettings.Invariant);
      end;
  else
    if TJsonRead.TryInt64(AItem, 'value', mNumber) then
    begin
      AField.Raw := IntToStr(mNumber);
    end;
  end;
end;

/// <summary>Übergänge aus „possibleEvents“.</summary>
function EventsOf(AItem: TJSONObject): TArray<TAtlasTrackerTransition>;
var
  mEvent: TJSONObject;
begin
  Result := nil;
  for mEvent in TJsonRead.Objects(AItem, 'possibleEvents') do
  begin
    if TJsonRead.Text(mEvent, 'id') <> '' then
    begin
      Result := Result + [TAtlasTrackerTransition.Create(TJsonRead.Text(mEvent, 'id'),
        TJsonRead.TrimmedText(mEvent, 'presentation'))];
    end;
  end;
end;

/// <summary>Angaben von AProjectField nach AField: ID, Pflichtfeld, Text für leer, eingeschränkt sichtbar.</summary>
procedure TakeProjectField(AProjectField: TJSONObject; var AField: TAtlasIssueField);
begin
  AField.ProjectFieldId := TJsonRead.Text(AProjectField, 'id');
  // Ohne die Angabe entscheidet YouTrack beim Schreiben.
  AField.CanBeEmpty := TJsonRead.FlagOr(AProjectField, 'canBeEmpty', True);
  AField.EmptyText := TJsonRead.TrimmedText(AProjectField, 'emptyFieldText');
  AField.Restricted := not TJsonRead.FlagOr(AProjectField, 'isPublic', True);
end;

/// <summary>Ein Feld aus „customFields“ beim Server AServer; False ohne ID oder Namen.</summary>
function FieldOf(AItem: TJSONObject; const AServer: string; out AField: TAtlasIssueField): Boolean;
var
  mProjectField: TJSONObject;
  mText: string;
begin
  AField := Default(TAtlasIssueField);
  AField.Id := TJsonRead.Text(AItem, 'id');
  AField.Name := TJsonRead.TrimmedText(AItem, 'name');
  AField.TypeName := TJsonRead.Text(AItem, '$type');
  mProjectField := TJsonRead.Obj(AItem, 'projectCustomField');
  TakeProjectField(mProjectField, AField);
  AField.Kind := TAtlasYouTrackFieldsParse.KindOf(TJsonRead.Text(TJsonRead.Obj(TJsonRead.Obj(mProjectField, 'field'),
    'fieldType'), 'id'), AField.TypeName, AField.Multi);
  if AField.IsSimple then
  begin
    TakeRaw(AItem, AField);
  end
  else
  begin
    AField.Values := ValuesOf(TJsonRead.Value(AItem, 'value'), AServer);
    mText := TJsonRead.Text(AItem, 'value');
    if mText <> '' then
    begin
      AField.Values := [TAtlasIssueFieldValue.Create('', mText)];
    end;
  end;
  if AField.Kind = TAtlasIssueFieldType.StateMachine then
  begin
    AField.Events := EventsOf(AItem);
  end;
  Result := (AField.Id <> '') and (AField.Name <> '');
end;

/// <summary>ATake für jedes Objekt der Liste AJson; False, wenn AJson keine Liste ist.</summary>
function ForEachObject(const AJson: string; const ATake: TProc<TJSONObject>): Boolean;
var
  mList: TJSONArray;
  mItem: TJSONValue;
begin
  mList := TJsonRead.ParseArray(AJson);
  try
    Result := mList <> nil;
    if Result then
    begin
      for mItem in mList do
      begin
        if mItem is TJSONObject then
        begin
          ATake(TJSONObject(mItem));
        end;
      end;
    end;
  finally
    mList.Free;
  end;
end;

/// <summary>Zeile „Boards“ mit AValues.</summary>
function BoardsRow(const AValues: TArray<TAtlasIssueFieldValue>): TAtlasIssueField;
begin
  Result := Default(TAtlasIssueField);
  Result.Id := TAtlasIssueFieldIds.cBoards;
  Result.Kind := TAtlasIssueFieldType.Board;
  Result.Multi := True;
  Result.CanBeEmpty := True;
  Result.Values := AValues;
end;

/// <summary>Zeile „Boards“ zu ASprintsJson; False ohne lesbare Liste.</summary>
function BoardField(const ASprintsJson: string; out AField: TAtlasIssueField): Boolean;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  mValues := nil;
  Result := ForEachObject(ASprintsJson,
    procedure(AItem: TJSONObject)
    begin
      mValues := mValues + [SprintValue(AItem, TJsonRead.Obj(AItem, 'agile'))];
    end);
  AField := BoardsRow(mValues);
end;

/// <summary>Zeile „Projekt“ zu AProject.</summary>
function ProjectField(AProject: TJSONObject): TAtlasIssueField;
begin
  Result := Default(TAtlasIssueField);
  Result.Id := TAtlasIssueFieldIds.cProject;
  Result.Kind := TAtlasIssueFieldType.Project;
  Result.Values := [ProjectValue(AProject)];
end;

/// <summary>Art zum $type ATypeName ohne bekannten Feldtyp; AMulti nach dem Anfang des Namens. „Simple“ sagt nicht, ob
/// Zahl, Text oder Zeitpunkt, und bleibt unbekannt.</summary>
function KindOfTypeName(const ATypeName: string; out AMulti: Boolean): TAtlasIssueFieldType;
var
  mName: string;
  mKind: TKindName;
begin
  Result := TAtlasIssueFieldType.Unknown;
  mName := ATypeName.Replace(cTypeSuffix, '');
  AMulti := mName.StartsWith(cMultiPrefix);
  if AMulti then
  begin
    mName := mName.Substring(Length(cMultiPrefix));
  end
  else if mName.StartsWith(cSinglePrefix) then
  begin
    mName := mName.Substring(Length(cSinglePrefix));
  end;
  for mKind in cKindNames do
  begin
    if (mName <> '') and (mKind.TypeName = mName) then
    begin
      Result := mKind.Kind;
    end;
  end;
end;

{ TAtlasYouTrackFieldsParse }

class function TAtlasYouTrackFieldsParse.KindOf(const AFieldType, ATypeName: string;
  out AMulti: Boolean): TAtlasIssueFieldType;
var
  mBase: string;
  mBracket: Integer;
  mKind: TKindName;
begin
  Result := KindOfTypeName(ATypeName, AMulti);
  mBase := AFieldType;
  mBracket := Pos('[', mBase);
  if mBracket > 0 then
  begin
    mBase := Copy(mBase, 1, mBracket - 1);
  end;
  for mKind in cKindNames do
  begin
    if SameText(mKind.Base, mBase) then
    begin
      Result := mKind.Kind;
      AMulti := AFieldType.EndsWith('[*]');
    end;
  end;
  if SameText(ATypeName, TAtlasYouTrackApi.cStateMachineType) then
  begin
    Result := TAtlasIssueFieldType.StateMachine;
    AMulti := False;
  end;
end;

class function TAtlasYouTrackFieldsParse.Sheet(const AIssueJson, ASprintsJson, AServer: string;
  out ASheet: TAtlasIssueFieldSheet): Boolean;
var
  mIssue, mProject, mItem: TJSONObject;
  mField: TAtlasIssueField;
begin
  ASheet := Default(TAtlasIssueFieldSheet);
  mIssue := TJsonRead.ParseObject(AIssueJson);
  try
    ASheet.Key := TJsonRead.TrimmedText(mIssue, 'idReadable');
    mProject := TJsonRead.Obj(mIssue, 'project');
    ASheet.ProjectId := TJsonRead.Text(mProject, 'id');
    ASheet.Project := TJsonRead.TrimmedText(mProject, 'shortName');
    for mItem in TJsonRead.Objects(mIssue, 'customFields') do
    begin
      if FieldOf(mItem, AServer, mField) then
      begin
        ASheet.Fields := ASheet.Fields + [mField];
      end;
    end;
    if BoardField(ASprintsJson, mField) then
    begin
      ASheet.Fields := ASheet.Fields + [mField];
    end;
    if ASheet.ProjectId <> '' then
    begin
      ASheet.Fields := ASheet.Fields + [ProjectField(mProject)];
    end;
    Result := TAtlasYouTrackJson.ValidKey(ASheet.Key);
  finally
    mIssue.Free;
  end;
end;

class procedure TAtlasYouTrackFieldsParse.AddUnreadBoards(var ASheet: TAtlasIssueFieldSheet; const AProblem: string);
var
  mField: TAtlasIssueField;
  mPlace: Integer;
begin
  mField := BoardsRow(nil);
  mField.Problem := AProblem;
  // Vor das Projekt, wie in Sheet.
  mPlace := Length(ASheet.Fields);
  if (mPlace > 0) and (ASheet.Fields[mPlace - 1].Id = TAtlasIssueFieldIds.cProject) then
  begin
    Dec(mPlace);
  end;
  Insert(mField, ASheet.Fields, mPlace);
end;

/// <summary>Werte aus „values“ von ABundle nach „ordinal“, bei Gleichstand wie geliefert; ohne archivierte.</summary>
function OrderedValues(ABundle: TJSONObject): TArray<TAtlasIssueFieldValue>;
var
  mItem: TJSONObject;
  mKeys: TArray<Integer>;
  mKey, mIndex: Integer;
begin
  Result := nil;
  mKeys := nil;
  for mItem in TJsonRead.Objects(ABundle, 'values') do
  begin
    if not TJsonRead.Flag(mItem, 'archived') then
    begin
      mKey := TJsonRead.IntOr(mItem, 'ordinal', Length(Result));
      mIndex := Length(Result);
      while (mIndex > 0) and (mKeys[mIndex - 1] > mKey) do
      begin
        Dec(mIndex);
      end;
      // Hier stehen nie Personen: ohne Server.
      Insert(ValueOf(mItem, ''), Result, mIndex);
      Insert(mKey, mKeys, mIndex);
    end;
  end;
end;

class function TAtlasYouTrackFieldsParse.Bundle(const AJson, AServer: string;
  out AValues: TArray<TAtlasIssueFieldValue>): Boolean;
var
  mRoot, mBundle, mUser: TJSONObject;
begin
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := mRoot <> nil;
    mBundle := TJsonRead.Obj(mRoot, 'bundle');
    AValues := OrderedValues(mBundle);
    for mUser in TJsonRead.Objects(mBundle, 'aggregatedUsers') do
    begin
      if not TJsonRead.Flag(mUser, 'banned') then
      begin
        AValues := AValues + [ValueOf(mUser, AServer)];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

/// <summary>Gehört ABoard zum Projekt AProjectId ('' = jedes)?</summary>
function InProject(ABoard: TJSONObject; const AProjectId: string): Boolean;
var
  mProject: TJSONObject;
begin
  Result := AProjectId = '';
  for mProject in TJsonRead.Objects(ABoard, 'projects') do
  begin
    Result := Result or (TJsonRead.Text(mProject, 'id') = AProjectId);
  end;
end;

/// <summary>Nicht archivierte Sprints von ABoard.</summary>
function SprintsOf(ABoard: TJSONObject): TArray<TAtlasIssueFieldValue>;
var
  mSprint: TJSONObject;
begin
  Result := nil;
  for mSprint in TJsonRead.Objects(ABoard, 'sprints') do
  begin
    if not TJsonRead.Flag(mSprint, 'archived') then
    begin
      Result := Result + [SprintValue(mSprint, ABoard)];
    end;
  end;
end;

class function TAtlasYouTrackFieldsParse.Boards(const AJson, AProjectId: string;
  out AValues: TArray<TAtlasIssueFieldValue>; out ACount: Integer): Boolean;
var
  mValues: TArray<TAtlasIssueFieldValue>;
  mCount: Integer;
begin
  mValues := nil;
  mCount := 0;
  Result := ForEachObject(AJson,
    procedure(ABoard: TJSONObject)
    begin
      Inc(mCount);
      if InProject(ABoard, AProjectId) then
      begin
        mValues := mValues + SprintsOf(ABoard);
      end;
    end);
  AValues := mValues;
  ACount := mCount;
end;

class function TAtlasYouTrackFieldsParse.Projects(const AJson: string;
  out AValues: TArray<TAtlasIssueFieldValue>): Boolean;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  mValues := nil;
  Result := ForEachObject(AJson,
    procedure(AProject: TJSONObject)
    begin
      if not TJsonRead.Flag(AProject, 'archived') then
      begin
        mValues := mValues + [ProjectValue(AProject)];
      end;
    end);
  AValues := mValues;
end;

class function TAtlasYouTrackFieldsParse.Groups(const AJson: string;
  out AValues: TArray<TAtlasIssueFieldValue>): Boolean;
var
  mValues: TArray<TAtlasIssueFieldValue>;
begin
  mValues := nil;
  Result := ForEachObject(AJson,
    procedure(AGroup: TJSONObject)
    begin
      if TJsonRead.Text(AGroup, 'id') <> '' then
      begin
        mValues := mValues + [ValueOf(AGroup, '')];
      end;
    end);
  AValues := mValues;
end;

end.
