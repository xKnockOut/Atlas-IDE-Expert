/// <summary>Felder eines Issues bei YouTrack: Blatt lesen, erlaubte Werte lesen, einen Wert schreiben.</summary>
/// <remarks>
/// Felder eines Issues (#2434) über die REST-API von YouTrack, ohne VCL und ohne Open Tools API; die Antworten liest
/// Atlas.IDE.Tracker.Issues.Internals.YouTrackFieldsParse.
/// - Lesen: GET &lt;url&gt;/api/issues/&lt;Kennung&gt;?fields=… mit allen Feldern, dann …/sprints für die Boards. Ohne
///   lesbare Sprints trägt diese Zeile statt des Werts den Grund.
/// - Werte: „bundle“ des Projektfelds (/api/admin/projects/&lt;ID&gt;/customFields/&lt;ID&gt;), Boards seitenweise aus
///   /api/agiles, Projekte aus /api/admin/projects, Gruppen aus /api/groups.
/// - Schreiben: POST &lt;url&gt;/api/issues/&lt;Kennung&gt; mit {"customFields": [{"id", "name", "$type", "value"}]};
///   „$type“ geht zurück wie gelesen. Eine Zustandsmaschine nimmt nur Ereignisse (TAtlasYouTrackApi.ApplyChange).
///   Boards ändert ein Befehl („remove Board {B} {S} Board {B} {S}“), ein Projektwechsel gibt dem Issue eine neue
///   Kennung.
/// - Kommentar: vor dem Wert. Scheitert er, bleibt das Feld; scheitert erst der Wert, sagt CommentWritten im Ergebnis,
///   dass er schon dasteht. Boards nehmen ihn im selben Befehl mit; für eine Gruppe (#2436) geht er auch da einzeln
///   voraus, denn ein Befehl kann die Sichtbarkeit nicht setzen.
/// Rechte: Werte brauchen Leserecht auf das Projekt. Lehnt eine Regel des Ablaufs ab (400), steht ihr Text im
/// Ergebnis.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackFields;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentGroups,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi;

type
  /// <summary>Liest und schreibt die Felder eines Issues.</summary>
  TAtlasYouTrackFields = class
  public const
    /// <summary>Felder des Blatts.</summary>
    cSheetFields = 'idReadable,project(id,shortName,name),customFields(id,name,$type,' +
      'value(id,name,' + TAtlasYouTrackApi.cUserFields + ',presentation,minutes,text,color(id,background)),' +
      'projectCustomField(id,canBeEmpty,emptyFieldText,isPublic,field(name,fieldType(id))),' +
      'possibleEvents(id,presentation))';
    /// <summary>Felder der Sprints eines Issues.</summary>
    cIssueSprintFields = 'id,name,agile(id,name,sprintsSettings(disableSprints))';
    /// <summary>Felder einer Werteliste.</summary>
    cBundleFields = 'bundle(values(id,name,archived,ordinal,color(id,background)),' +
      'aggregatedUsers(id,' + TAtlasYouTrackApi.cUserFields + ',banned))';
    /// <summary>Felder der Boards mit ihren Sprints.</summary>
    cAgileFields = 'id,name,projects(id),sprintsSettings(disableSprints),sprints(id,name,archived)';
    /// <summary>Felder der Projekte.</summary>
    cProjectFields = 'id,shortName,name,archived';
    /// <summary>Felder der Gruppen.</summary>
    cGroupFields = 'id,name';
    /// <summary>Höchstens so viele Sprints eines Issues.</summary>
    cMaxSprints = 100;
    /// <summary>Höchstens so viele Projekte bzw. Gruppen.</summary>
    cMaxItems = 500;
    /// <summary>Höchstens so viele Seiten Boards zu je TAtlasBoardSnapshot.cMaxBoards.</summary>
    cMaxBoardPages = 10;
  public
    /// <summary>Adresse der Sprints von AKey; '' bei ungültiger Kennung oder ohne Server.</summary>
    class function SprintsUrl(const ATarget: TAtlasTrackerTarget; const AKey: string): string; static;
    /// <summary>Adresse der Werte von AField im Projekt von ASheet; '' ohne Server, Projekt oder Feld-ID.</summary>
    class function ChoicesUrl(const ATarget: TAtlasTrackerTarget; const ASheet: TAtlasIssueFieldSheet;
      const AField: TAtlasIssueField): string; static;
    /// <summary>Inhalt des POST zu AChange; False, wenn der Wert nicht zur Art des Felds passt.</summary>
    class function ChangeJson(const AChange: TAtlasIssueFieldChange; out AJson: string): Boolean; static;
    /// <summary>Befehl für geänderte Boards: entfernte Sprints, dann neue; '' ohne Unterschied.</summary>
    class function BoardQuery(const AChange: TAtlasIssueFieldChange): string; static;
    /// <summary>Siehe IAtlasTrackerIssueFields.ReadFields.</summary>
    class function Read(const ACall: TAtlasTrackerCall; const AKey: string;
      out ASheet: TAtlasIssueFieldSheet): TAtlasTrackerWriteResult; static;
    /// <summary>Siehe IAtlasTrackerIssueFields.ReadChoices. Einfache Felder und Zustandsmaschinen haben keine Liste:
    /// leer, ohne Abfrage.</summary>
    class function Choices(const ACall: TAtlasTrackerCall; const ASheet: TAtlasIssueFieldSheet;
      const AField: TAtlasIssueField; out AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult; static;
    /// <summary>Siehe IAtlasTrackerIssueFields.WriteField.</summary>
    class function Write(const ACall: TAtlasTrackerCall; const AKey: string; const AChange: TAtlasIssueFieldChange;
      out ANewKey: string): TAtlasTrackerWriteResult; static;
  end;

  /// <summary>Felder als Teil des Anbieters, der auch die Referenzen zählt.</summary>
  TAtlasYouTrackFieldsPart = class(TAggregatedObject, IAtlasTrackerIssueFields)
  strict private
    /// <summary>Wer Kommentare ohne Wahl sieht, je Projekt; nil = immer alle.</summary>
    FDefaults: IAtlasCommentDefaults;
  public
    /// <summary>Teil von AOwner mit den Vorgaben ADefaults (nil = keine).</summary>
    constructor Create(const AOwner: IInterface; const ADefaults: IAtlasCommentDefaults);
    /// <inheritdoc/>
    function ReadFields(const ACall: TAtlasTrackerCall; const AKey: string;
      out ASheet: TAtlasIssueFieldSheet): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function ReadChoices(const ACall: TAtlasTrackerCall; const ASheet: TAtlasIssueFieldSheet;
      const AField: TAtlasIssueField; out AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function WriteField(const ACall: TAtlasTrackerCall; const AKey: string; const AChange: TAtlasIssueFieldChange;
      out ANewKey: string): TAtlasTrackerWriteResult;
  end;

implementation

uses
  System.Diagnostics,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.JSON,
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackComments,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackFieldsParse,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackParse;

{ Adressen }

/// <summary>Liste APath mit den Feldern AFields, höchstens AMax Einträge.</summary>
function ListUrl(const ATarget: TAtlasTrackerTarget; const APath, AFields: string; AMax: Integer): string;
begin
  Result := ATarget.Url + APath + '?fields=' + TTextUris.PercentEncode(AFields) + '&$top=' + IntToStr(AMax);
end;

class function TAtlasYouTrackFields.SprintsUrl(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
begin
  Result := '';
  if (ATarget.Server <> '') and TAtlasYouTrackJson.ValidKey(Trim(AKey)) then
  begin
    Result := ListUrl(ATarget, '/api/issues/' + Trim(AKey) + '/sprints', cIssueSprintFields, cMaxSprints);
  end;
end;

class function TAtlasYouTrackFields.ChoicesUrl(const ATarget: TAtlasTrackerTarget;
  const ASheet: TAtlasIssueFieldSheet; const AField: TAtlasIssueField): string;
begin
  Result := '';
  if ATarget.Server = '' then
  begin
    Exit;
  end;
  case AField.Kind of
    TAtlasIssueFieldType.Board:
      Result := ListUrl(ATarget, '/api/agiles', cAgileFields, TAtlasBoardSnapshot.cMaxBoards);
    TAtlasIssueFieldType.Project:
      Result := ListUrl(ATarget, '/api/admin/projects', cProjectFields, cMaxItems);
    TAtlasIssueFieldType.Group:
      Result := ListUrl(ATarget, '/api/groups', cGroupFields, cMaxItems);
  else
    if TAtlasYouTrackJson.ValidId(ASheet.ProjectId) and TAtlasYouTrackJson.ValidId(AField.ProjectFieldId) then
    begin
      Result := ATarget.Url + '/api/admin/projects/' + ASheet.ProjectId + '/customFields/' + AField.ProjectFieldId +
        '?fields=' + TTextUris.PercentEncode(cBundleFields);
    end;
  end;
end;

{ Inhalte }

/// <summary>Objekt mit dem Text AValue unter AName.</summary>
function TextObject(const AName, AValue: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair(AName, AValue);
end;

/// <summary>JSON-Wert zu ARaw eines einfachen Felds der Art AKind; nil, wenn ARaw nicht dazu passt.</summary>
function RawJson(AKind: TAtlasIssueFieldType; const ARaw: string): TJSONValue;
var
  mWhole: Int64;
  mDecimal: Double;
begin
  Result := nil;
  case AKind of
    TAtlasIssueFieldType.Text:
      Result := TJSONString.Create(ARaw);
    TAtlasIssueFieldType.LongText:
      Result := TextObject('text', ARaw);
    TAtlasIssueFieldType.Whole, TAtlasIssueFieldType.Date, TAtlasIssueFieldType.DateTime:
      if TryStrToInt64(ARaw, mWhole) then
      begin
        Result := TJSONNumber.Create(mWhole);
      end;
    TAtlasIssueFieldType.Decimal:
      if TryStrToFloat(ARaw, mDecimal, TFormatSettings.Invariant) then
      begin
        Result := TJSONNumber.Create(mDecimal);
      end;
    TAtlasIssueFieldType.Period:
      if TryStrToInt64(ARaw, mWhole) then
      begin
        Result := TJSONObject.Create;
        TJSONObject(Result).AddPair('minutes', TJSONNumber.Create(mWhole));
      end
      else
      begin
        Result := TextObject('presentation', ARaw);
      end;
  else
    // Die übrigen Arten schreiben Werte aus der Auswahl, keinen Text.
    Result := nil;
  end;
end;

/// <summary>Verweis auf AValue: Person über den Anmeldenamen, sonst über die ID, ohne beides über den Namen.</summary>
function ReferenceJson(const AValue: TAtlasIssueFieldValue): TJSONObject;
begin
  if AValue.Login <> '' then
  begin
    Result := TextObject('login', AValue.Login);
  end
  else if AValue.Id <> '' then
  begin
    Result := TextObject('id', AValue.Id);
  end
  else
  begin
    Result := TextObject('name', AValue.Name);
  end;
end;

/// <summary>Neuer Wert zu AChange: null bzw. leere Liste, wenn das Feld leer wird; nil, wenn er nicht passt.</summary>
function ValueJson(const AChange: TAtlasIssueFieldChange): TJSONValue;
var
  mValue: TAtlasIssueFieldValue;
begin
  if AChange.Field.IsSimple and (AChange.Raw <> '') then
  begin
    Result := RawJson(AChange.Field.Kind, AChange.Raw);
  end
  else if AChange.Field.Multi then
  begin
    Result := TJSONArray.Create;
    for mValue in AChange.Values do
    begin
      TJSONArray(Result).AddElement(ReferenceJson(mValue));
    end;
  end
  else if Length(AChange.Values) > 0 then
  begin
    Result := ReferenceJson(AChange.Values[0]);
  end
  else
  begin
    Result := TJSONNull.Create;
  end;
end;

/// <summary>Inhalt für den Wechsel ins Projekt AProjectId.</summary>
function ProjectJson(const AProjectId: string): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  mRoot.AddPair('project', TextObject('id', AProjectId));
  Result := TJsonBuild.TextAndFree(mRoot);
end;

/// <summary>Inhalt mit dem Wert AValue für AField; AValue gehört danach dem Inhalt.</summary>
function FieldJson(const AField: TAtlasIssueField; AValue: TJSONValue): string;
var
  mRoot, mField: TJSONObject;
  mFields: TJSONArray;
begin
  mField := TextObject('id', AField.Id);
  mField.AddPair('name', AField.Name);
  mField.AddPair('$type', AField.TypeName);
  mField.AddPair('value', AValue);
  mFields := TJSONArray.Create;
  mFields.AddElement(mField);
  mRoot := TJSONObject.Create;
  mRoot.AddPair('customFields', mFields);
  Result := TJsonBuild.TextAndFree(mRoot);
end;

class function TAtlasYouTrackFields.ChangeJson(const AChange: TAtlasIssueFieldChange; out AJson: string): Boolean;
var
  mValue: TJSONValue;
begin
  AJson := '';
  case AChange.Field.Kind of
    TAtlasIssueFieldType.Unknown, TAtlasIssueFieldType.StateMachine, TAtlasIssueFieldType.Board:
      Result := False;
    TAtlasIssueFieldType.Project:
      begin
        Result := (Length(AChange.Values) > 0) and TAtlasYouTrackJson.ValidId(AChange.Values[0].Id);
        if Result then
        begin
          AJson := ProjectJson(AChange.Values[0].Id);
        end;
      end;
  else
    mValue := ValueJson(AChange);
    Result := mValue <> nil;
    if Result then
    begin
      AJson := FieldJson(AChange.Field, mValue);
    end;
  end;
end;

const
  /// <summary>Befehl für „in den Sprint aufnehmen“; dahinter Board und Sprint.</summary>
  cAddToBoard = 'Board';
  /// <summary>Befehl für „aus dem Sprint nehmen“.</summary>
  cRemoveFromBoard = 'remove ' + cAddToBoard;

/// <summary>Befehl ACommand für jeden Wert von AValues, der in AWithout fehlt.</summary>
function BoardCommands(const ACommand: string; const AValues, AWithout: TArray<TAtlasIssueFieldValue>): string;
var
  mValue: TAtlasIssueFieldValue;
begin
  Result := '';
  for mValue in AValues do
  begin
    if not mValue.IsAmong(AWithout) then
    begin
      Result := Result + ' ' + ACommand + ' ';
      // Ein Board ohne Sprints steht allein im Befehl.
      if mValue.Group <> '' then
      begin
        Result := Result + TAtlasYouTrackBodies.CommandWord(mValue.Group) + ' ';
      end;
      Result := Result + TAtlasYouTrackBodies.CommandWord(mValue.Name);
    end;
  end;
end;

class function TAtlasYouTrackFields.BoardQuery(const AChange: TAtlasIssueFieldChange): string;
begin
  Result := Trim(BoardCommands(cRemoveFromBoard, AChange.Field.Values, AChange.Values) +
    BoardCommands(cAddToBoard, AChange.Values, AChange.Field.Values));
end;

{ Abrufen }

/// <summary>Gescheitert ohne Antwort mit AError.</summary>
function FailedWith(AError: TAtlasCiFetchError): TAtlasTrackerWriteResult;
begin
  Result := TAtlasTrackerWriteResult.Failed(AError, 0, '');
end;

/// <summary>Grund, warum die Sprints des Issues fehlen: die Meldung von YouTrack, sonst ein Text zum Fehler; eine
/// Antwort ohne Liste zählt als unerwartet.</summary>
function SprintsProblem(const AOutcome: TAtlasTrackerWriteResult): string;
var
  mError: TAtlasCiFetchError;
begin
  Result := AOutcome.Message;
  if Result = '' then
  begin
    mError := AOutcome.Error;
    if mError in [TAtlasCiFetchError.None, TAtlasCiFetchError.NotFound] then
    begin
      // Der Text zu NotFound hieße „Issue nicht gefunden“; hier fehlt nur die Liste.
      mError := TAtlasCiFetchError.Invalid;
    end;
    Result := TAtlasIssueMessages.FetchError(mError, '');
  end;
end;

class function TAtlasYouTrackFields.Read(const ACall: TAtlasTrackerCall; const AKey: string;
  out ASheet: TAtlasIssueFieldSheet): TAtlasTrackerWriteResult;
var
  mWatch: TStopwatch;
  mIssue, mSprints: string;
  mAnswer: TAtlasTrackerWriteResult;
  mBoards: TAtlasIssueField;
begin
  ASheet := Default(TAtlasIssueFieldSheet);
  mWatch := TStopwatch.StartNew;
  Result := TAtlasYouTrackApi.Load(ACall, TAtlasYouTrackApi.IssueUrl(ACall.Target, AKey, cSheetFields), mIssue);
  if not Result.Succeeded then
  begin
    Exit;
  end;
  mAnswer := TAtlasYouTrackApi.Load(TAtlasYouTrackApi.Later(ACall, mWatch), SprintsUrl(ACall.Target, AKey), mSprints);
  if not mAnswer.Succeeded then
  begin
    mSprints := '';
  end;
  if not TAtlasYouTrackFieldsParse.Sheet(mIssue, mSprints, ACall.Target.Server, ASheet) then
  begin
    Result := FailedWith(TAtlasCiFetchError.Invalid);
  end
  else if not ASheet.Find(TAtlasIssueFieldIds.cBoards, mBoards) then
  begin
    TAtlasYouTrackFieldsParse.AddUnreadBoards(ASheet, SprintsProblem(mAnswer));
  end;
end;

/// <summary>Werte aus der Antwort AJson des Servers AServer zu einem Feld der Art AKind; False bei ungültigem JSON.
/// </summary>
function ParseChoices(const AJson, AServer: string; AKind: TAtlasIssueFieldType;
  out AValues: TArray<TAtlasIssueFieldValue>): Boolean;
begin
  case AKind of
    TAtlasIssueFieldType.Project:
      Result := TAtlasYouTrackFieldsParse.Projects(AJson, AValues);
    TAtlasIssueFieldType.Group:
      Result := TAtlasYouTrackFieldsParse.Groups(AJson, AValues);
  else
    Result := TAtlasYouTrackFieldsParse.Bundle(AJson, AServer, AValues);
  end;
end;

/// <summary>Sprints der Boards des Projekts AProjectId ab der Adresse AUrl lesen, Seite für Seite. Bricht das ab oder
/// gibt es mehr als cMaxBoardPages Seiten, gilt, was da ist; Message nennt dann die Lücke.</summary>
function BoardChoices(const ACall: TAtlasTrackerCall; const AUrl, AProjectId: string;
  out AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
var
  mWatch: TStopwatch;
  mPage: TArray<TAtlasIssueFieldValue>;
  mUrl, mText: string;
  mPages, mCount: Integer;
  mMore: Boolean;
begin
  AValues := nil;
  Result := TAtlasTrackerWriteResult.Ok;
  mWatch := TStopwatch.StartNew;
  mPages := 0;
  mMore := True;
  mUrl := AUrl;
  while mMore and Result.Succeeded and (mPages < TAtlasYouTrackFields.cMaxBoardPages) do
  begin
    Result := TAtlasYouTrackApi.Load(TAtlasYouTrackApi.Later(ACall, mWatch), mUrl, mText);
    if Result.Succeeded and not TAtlasYouTrackFieldsParse.Boards(mText, AProjectId, mPage, mCount) then
    begin
      Result := FailedWith(TAtlasCiFetchError.Invalid);
    end;
    if Result.Succeeded then
    begin
      AValues := AValues + mPage;
      Inc(mPages);
      mMore := mCount >= TAtlasBoardSnapshot.cMaxBoards;
      mUrl := AUrl + '&$skip=' + IntToStr(mPages * TAtlasBoardSnapshot.cMaxBoards);
    end;
  end;
  if mMore and (mPages > 0) then
  begin
    Result := TAtlasTrackerWriteResult.Ok;
    Result.Message := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.BoardsCut);
  end;
end;

class function TAtlasYouTrackFields.Choices(const ACall: TAtlasTrackerCall; const ASheet: TAtlasIssueFieldSheet;
  const AField: TAtlasIssueField; out AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
var
  mUrl, mText: string;
begin
  AValues := nil;
  Result := TAtlasTrackerWriteResult.Ok;
  if AField.IsSimple or (AField.Kind in [TAtlasIssueFieldType.Unknown, TAtlasIssueFieldType.StateMachine]) then
  begin
    Exit;
  end;
  mUrl := ChoicesUrl(ACall.Target, ASheet, AField);
  if AField.Kind = TAtlasIssueFieldType.Board then
  begin
    Result := BoardChoices(ACall, mUrl, ASheet.ProjectId, AValues);
    Exit;
  end;
  Result := TAtlasYouTrackApi.Load(ACall, mUrl, mText);
  if Result.Succeeded and not ParseChoices(mText, ACall.Target.Server, AField.Kind, AValues) then
  begin
    Result := FailedWith(TAtlasCiFetchError.Invalid);
  end;
end;

{ Schreiben }

/// <summary>Kommentar aus AChange samt dem, wer ihn sieht.</summary>
function CommentOf(const AChange: TAtlasIssueFieldChange): TAtlasTrackerWrite;
begin
  Result := TAtlasTrackerWrite.CommentOnly(AChange.Comment);
  Result.Audience := AChange.Audience;
end;

/// <summary>Kommentar aus AChange an AKey schreiben; ohne Text nichts.</summary>
function PostComment(const ACall: TAtlasTrackerCall; const AKey: string;
  const AChange: TAtlasIssueFieldChange): TAtlasTrackerWriteResult;
begin
  Result := TAtlasYouTrackComments.Apply(ACall, AKey, CommentOf(AChange));
end;

/// <summary>Übergang der Zustandsmaschine auslösen, den Kommentar vorher.</summary>
function FireEvent(const ACall: TAtlasTrackerCall; const AKey: string;
  const AChange: TAtlasIssueFieldChange): TAtlasTrackerWriteResult;
var
  mWrite: TAtlasTrackerWrite;
begin
  if AChange.Event.Id = '' then
  begin
    Exit(FailedWith(TAtlasCiFetchError.Invalid));
  end;
  mWrite := CommentOf(AChange);
  mWrite.Transition := AChange.Event;
  mWrite.FieldId := AChange.Field.Id;
  Result := TAtlasYouTrackComments.Apply(ACall, AKey, mWrite);
end;

/// <summary>Befehl AQuery an AKey schicken, AComment für alle im selben Befehl.</summary>
function SendCommand(const ACall: TAtlasTrackerCall; const AKey, AQuery, AComment: string): TAtlasTrackerWriteResult;
var
  mIgnored: string;
begin
  Result := TAtlasYouTrackApi.PostText(ACall, ACall.Target.Url + '/api/commands',
    TAtlasYouTrackBodies.CommandJson(AKey, AQuery, AComment), mIgnored);
end;

/// <summary>Boards mit einem Befehl ändern, der den Kommentar mitnimmt; einer für eine Gruppe geht vorher hinaus.
/// </summary>
function MoveSprints(const ACall: TAtlasTrackerCall; const AKey: string;
  const AChange: TAtlasIssueFieldChange): TAtlasTrackerWriteResult;
var
  mWatch: TStopwatch;
  mQuery: string;
begin
  mQuery := TAtlasYouTrackFields.BoardQuery(AChange);
  if (mQuery <> '') and ((Trim(AChange.Comment) = '') or not AChange.Audience.Limited) then
  begin
    Exit(SendCommand(ACall, AKey, mQuery, AChange.Comment));
  end;
  mWatch := TStopwatch.StartNew;
  Result := PostComment(ACall, AKey, AChange);
  if Result.Succeeded and (mQuery <> '') then
  begin
    Result := SendCommand(TAtlasYouTrackApi.Later(ACall, mWatch), AKey, mQuery, '');
    Result.CommentWritten := not Result.Succeeded;
  end;
end;

/// <summary>Wert bzw. Projekt am Issue AUrl setzen, den Kommentar vorher; AKey wird zur Kennung danach.</summary>
function PostValue(const ACall: TAtlasTrackerCall; const AUrl: string; const AChange: TAtlasIssueFieldChange;
  var AKey: string): TAtlasTrackerWriteResult;
var
  mWatch: TStopwatch;
  mBody, mText, mKey: string;
begin
  if not TAtlasYouTrackFields.ChangeJson(AChange, mBody) then
  begin
    Exit(FailedWith(TAtlasCiFetchError.Invalid));
  end;
  mWatch := TStopwatch.StartNew;
  Result := PostComment(ACall, AKey, AChange);
  if Result.Succeeded then
  begin
    Result := TAtlasYouTrackApi.PostText(TAtlasYouTrackApi.Later(ACall, mWatch), AUrl, mBody, mText);
    Result.CommentWritten := not Result.Succeeded and (Trim(AChange.Comment) <> '');
  end;
  mKey := TAtlasYouTrackParse.ParseCreatedKey(mText);
  if Result.Succeeded and (mKey <> '') then
  begin
    AKey := mKey;
  end;
end;

class function TAtlasYouTrackFields.Write(const ACall: TAtlasTrackerCall; const AKey: string;
  const AChange: TAtlasIssueFieldChange; out ANewKey: string): TAtlasTrackerWriteResult;
var
  mUrl: string;
begin
  ANewKey := Trim(AKey);
  mUrl := TAtlasYouTrackApi.IssueUrl(ACall.Target, AKey, 'idReadable');
  if (mUrl = '') or not Supports(ACall.Transport, IAtlasCiSend) then
  begin
    Exit(FailedWith(TAtlasCiFetchError.NotConfigured));
  end;
  case AChange.Field.Kind of
    TAtlasIssueFieldType.StateMachine:
      Result := FireEvent(ACall, AKey, AChange);
    TAtlasIssueFieldType.Board:
      Result := MoveSprints(ACall, AKey, AChange);
  else
    Result := PostValue(ACall, mUrl, AChange, ANewKey);
  end;
end;

{ TAtlasYouTrackFieldsPart }

constructor TAtlasYouTrackFieldsPart.Create(const AOwner: IInterface; const ADefaults: IAtlasCommentDefaults);
begin
  inherited Create(AOwner);
  FDefaults := ADefaults;
end;

function TAtlasYouTrackFieldsPart.ReadFields(const ACall: TAtlasTrackerCall; const AKey: string;
  out ASheet: TAtlasIssueFieldSheet): TAtlasTrackerWriteResult;
begin
  Result := TAtlasYouTrackFields.Read(ACall, AKey, ASheet);
end;

function TAtlasYouTrackFieldsPart.ReadChoices(const ACall: TAtlasTrackerCall; const ASheet: TAtlasIssueFieldSheet;
  const AField: TAtlasIssueField; out AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
begin
  Result := TAtlasYouTrackFields.Choices(ACall, ASheet, AField, AValues);
end;

function TAtlasYouTrackFieldsPart.WriteField(const ACall: TAtlasTrackerCall; const AKey: string;
  const AChange: TAtlasIssueFieldChange; out ANewKey: string): TAtlasTrackerWriteResult;
var
  mChange: TAtlasIssueFieldChange;
begin
  mChange := AChange;
  if FDefaults <> nil then
  begin
    mChange.Audience := AChange.Audience.OrDefault(FDefaults.GroupFor(ACall.Target, AKey));
  end;
  Result := TAtlasYouTrackFields.Write(ACall, AKey, mChange, ANewKey);
end;

end.
