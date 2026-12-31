/// <summary>Board des Issue-Trackers (#1272) ohne VCL: Regeln für Filter, Rang und Verschieben sowie
/// Zwischenspeicher.</summary>
/// <remarks>
/// Stand einer Abfrage (TAtlasBoardSnapshot), Spalten und Swimlanes stehen in Atlas.IDE.Tracker.Issues.Contract.Board,
/// die Zeilen der Swimlanes bildet TAtlasBoardLanes.
/// - Filter „Nur meine“ und Suche (Kennung, Titel, Zuständig, Tags; lokal), mit
///   tag:"Name" nach genau einem Tag (TAtlasBoardSearch, #3803).
/// - Stufe der Priorität für den Farbbalken, wenn der Tracker keine Farbe
///   liefert.
/// - Zwischenspeicher als JSON („Stand vom …“ ohne Netz): eine Datei je Tracker
///   im Ordner der Issue-Vorschau; die Sprint-Kachel (#1277) legt mit eigenem
///   Namen daneben ab.
/// - Für den Burndown (#1277) trägt jede Karte den Zeitpunkt der Erledigung und die Schätzung aus dem Schätzfeld des
///   Boards.
/// Netz und Schreiben liegen beim Anbieter (IAtlasTrackerBoards); der Wechsel
/// des Zustands nutzt dessen Schreibweg (#1266).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.Board;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  TAtlasTrackerBoard = class
  public const
    /// <summary>Zeitgrenze einer Abfrage des Boards.</summary>
    cTimeoutMs = 10000;
    /// <summary>Zeitgrenze beim Verschieben.</summary>
    cMoveTimeoutMs = 15000;
  public
    /// <summary>ACard ist AMe zugewiesen; mit AMe = '' immer True (unbekannt, nicht filtern).</summary>
    class function Mine(const ACard: TAtlasBoardCard; const AMe: string): Boolean; static;
    /// <summary>ASearch (ohne Groß-/Kleinschreibung, Wörter mit Leerzeichen, alle müssen passen) kommt in Kennung,
    /// Titel, Zuständig oder im Namen eines Tags vor; tag:"Name" bzw. tag:Name verlangt genau dieses Tag. '' passt
    /// immer.</summary>
    class function Matches(const ACard: TAtlasBoardCard; const ASearch: string): Boolean; static;
    /// <summary>Nummern der Karten, die nach „Nur meine“ und Suche sichtbar sind, in der Reihenfolge des Boards.
    /// </summary>
    class function Visible(const ASnapshot: TAtlasBoardSnapshot; AOnlyMine: Boolean;
      const ASearch: string): TArray<Integer>; static;
    /// <summary>Karte ACard darf nach AColumn: andere Spalte mit einem Wert bzw. einer Option.</summary>
    class function CanMove(const ASnapshot: TAtlasBoardSnapshot; ACard, AColumn: Integer): Boolean; static;
    /// <summary>Stufe der Priorität aus dem Namen APriority (deutsche und englische Werte von YouTrack und GitHub);
    /// Unknown bei jedem anderen.</summary>
    class function PriorityOf(const APriority: string): TAtlasBoardPriority; static;
    /// <summary>Sprint, der ANow (UTC) enthält; sonst der nächste künftige; sonst der letzte; -1 ohne Sprints.
    /// </summary>
    class function CurrentSprint(const ASprints: TArray<TAtlasBoardSprint>; ANow: TDateTime): Integer; static;
    /// <summary>Schlüssel der Art AKind ('project', 'repository', sonst 'agile').</summary>
    class function KindKey(AKind: TAtlasBoardKind): string; static;
    /// <summary>Art zum Schlüssel AKey (Umkehrung von KindKey).</summary>
    class function KindOf(const AKey: string): TAtlasBoardKind; static;
    /// <summary>Stand ASnapshot als JSON für den Zwischenspeicher.</summary>
    class function ToJson(const ASnapshot: TAtlasBoardSnapshot): string; static;
    /// <summary>False bei ungültigem JSON oder anderer Version.</summary>
    class function FromJson(const AJson: string; out ASnapshot: TAtlasBoardSnapshot): Boolean; static;
    /// <summary>Datei des Zwischenspeichers für ATarget in AFolder: "&lt;TrackerId&gt;-board.json"; '' ohne Ordner.
    /// </summary>
    class function CacheFile(const AFolder: string; const ATarget: TAtlasTrackerTarget): string; overload; static;
    /// <summary>Wie oben mit eigenem Namen: "&lt;TrackerId&gt;-&lt;AName&gt;.json" (AName nur Buchstaben, Ziffern,
    /// '-' und '_'); '' ohne Ordner oder bei anderem Namen.</summary>
    class function CacheFile(const AFolder: string; const ATarget: TAtlasTrackerTarget;
      const AName: string): string; overload; static;
    /// <summary>ASnapshot als letzten Stand von ATarget merken; Fehler beim Schreiben werden übergangen.</summary>
    class procedure Save(const AFiles: IAtlasTrackerFiles; const AFolder: string; const ATarget: TAtlasTrackerTarget;
      const ASnapshot: TAtlasBoardSnapshot); overload; static;
    /// <summary>ASnapshot als letzten Stand von ATarget unter dem Namen AName merken.</summary>
    class procedure Save(const AFiles: IAtlasTrackerFiles; const AFolder: string; const ATarget: TAtlasTrackerTarget;
      const AName: string;
      const ASnapshot: TAtlasBoardSnapshot); overload; static;
    /// <summary>Letzter Stand von ATarget; False ohne (lesbare) Datei.</summary>
    class function Load(const AFiles: IAtlasTrackerFiles; const AFolder: string; const ATarget: TAtlasTrackerTarget;
      out ASnapshot: TAtlasBoardSnapshot): Boolean; overload; static;
    /// <summary>Letzter Stand von ATarget unter dem Namen AName; False ohne (lesbare) Datei.</summary>
    class function Load(const AFiles: IAtlasTrackerFiles; const AFolder: string; const ATarget: TAtlasTrackerTarget;
      const AName: string;
      out ASnapshot: TAtlasBoardSnapshot): Boolean; overload; static;
    /// <summary>Text in AFile schreiben bzw. lesen, Fehler übergangen ('' bzw. False); für die Sprint-Kachel.
    /// </summary>
    class procedure WriteText(const AFiles: IAtlasTrackerFiles; const AFile, AText: string); static;
    /// <summary>Text aus AFile lesen; False bei fehlender, gesperrter oder kaputter Datei.</summary>
    class function ReadText(const AFiles: IAtlasTrackerFiles; const AFile: string; out AText: string): Boolean; static;
    /// <summary>Zeit als ISO 8601 (UTC) bzw. zurück; '' bzw. 0 ohne.</summary>
    class function TimeText(AValue: TDateTime): string; static;
    /// <summary>Zeit aus ISO 8601 (UTC); 0 bei leerem oder ungültigem Text.</summary>
    class function TimeValue(const AText: string): TDateTime; static;
  end;

  /// <summary>Workflow-Regeln beim Verschieben: welcher Übergang einer Zustandsmaschine in eine Spalte führt und
  /// ob eine Spalte nach den Regeln des Trackers erreichbar ist.</summary>
  TAtlasBoardTransitions = class
  public
    /// <summary>Übergang von ACard, der in AColumn führt: Kennung oder Name gleich einem Wert der Spalte oder ihrer
    /// Beschriftung (ohne Groß- und Kleinschreibung, '-' und '_' wie Leerzeichen); -1 ohne.</summary>
    class function Into(const ACard: TAtlasBoardCard; const AColumn: TAtlasBoardColumn): Integer; static;
    /// <summary>Die Zustandsmaschine legt die erreichbaren Spalten sicher fest: Jeder Übergang der Karte ist nach
    /// einer Spalte des Boards benannt (oder es gibt keinen). Ohne Zustandsmaschine False. Benannte Ereignisse
    /// ("Beginnen") verraten ihr Ziel nicht; dann entscheidet der Tracker beim Verschieben.</summary>
    class function Known(const ASnapshot: TAtlasBoardSnapshot; ACard: Integer): Boolean; static;
    /// <summary>TAtlasTrackerBoard.CanMove und, wenn Known gilt, ein Übergang in die Spalte.</summary>
    class function Allowed(const ASnapshot: TAtlasBoardSnapshot; ACard, AColumn: Integer): Boolean; static;
    /// <summary>Namen der Übergänge von ACard mit ", " verbunden; '' ohne.</summary>
    class function Names(const ACard: TAtlasBoardCard): string; static;
  end;

  /// <summary>Regeln für das Fenster (IAtlasBoardRules) über TAtlasTrackerBoard und TAtlasBoardTransitions.</summary>
  TAtlasBoardRules = class(TInterfacedObject, IAtlasBoardRules)
  public
    /// <inheritdoc/>
    function Visible(const ASnapshot: TAtlasBoardSnapshot; AOnlyMine: Boolean;
      const ASearch: string): TArray<Integer>;
    /// <inheritdoc/>
    function CanMove(const ASnapshot: TAtlasBoardSnapshot; ACard, AColumn: Integer): Boolean;
    /// <inheritdoc/>
    function Allowed(const ASnapshot: TAtlasBoardSnapshot; ACard, AColumn: Integer): Boolean;
    /// <inheritdoc/>
    function PriorityOf(const APriority: string): TAtlasBoardPriority;
    /// <inheritdoc/>
    function TagTerm(const AName: string): string;
  end;

implementation

uses
  System.Character,
  System.DateUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.IDE.Tracker.Issues.Internals.Files,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Internals.TagJson,
  Atlas.IDE.Tracker.Issues.Internals.BoardSearch,
  Atlas.IDE.Tracker.Issues.Internals.UserJson,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.Text.Json,
  System.StrUtils,
  Atlas.Text.Timestamps,
  Atlas.Plugin.Markdown.Contract;

{ TAtlasTrackerBoard }

class function TAtlasTrackerBoard.Mine(const ACard: TAtlasBoardCard; const AMe: string): Boolean;
var
  mLogin: string;
begin
  Result := Trim(AMe) = '';
  if Result then
  begin
    Exit;
  end;
  for mLogin in ACard.Logins do
  begin
    if SameText(Trim(mLogin), Trim(AMe)) then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasTrackerBoard.Matches(const ACard: TAtlasBoardCard; const ASearch: string): Boolean;
begin
  Result := TAtlasBoardSearch.Parse(ASearch).Fits(ACard.Key + ' ' + ACard.Title + ' ' + ACard.Assignee + ' ' +
    string.Join(' ', ACard.Logins), ACard.Tags);
end;

class function TAtlasTrackerBoard.Visible(const ASnapshot: TAtlasBoardSnapshot; AOnlyMine: Boolean;
  const ASearch: string): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(ASnapshot.Cards) do
  begin
    if AOnlyMine and not Mine(ASnapshot.Cards[mIndex], ASnapshot.Me) then
    begin
      Continue;
    end;
    if not Matches(ASnapshot.Cards[mIndex], ASearch) then
    begin
      Continue;
    end;
    Result := Result + [mIndex];
  end;
end;

class function TAtlasTrackerBoard.CanMove(const ASnapshot: TAtlasBoardSnapshot; ACard, AColumn: Integer): Boolean;
begin
  Result := (ACard >= 0) and (ACard <= High(ASnapshot.Cards)) and (AColumn >= 0) and
    (AColumn <= High(ASnapshot.Columns)) and (ASnapshot.CardColumn(ACard) <> AColumn);
  if not Result then
  begin
    Exit;
  end;
  case ASnapshot.Kind of
    TAtlasBoardKind.Project:
      Result := (ASnapshot.Columns[AColumn].OptionId <> '') and (ASnapshot.Cards[ACard].ItemId <> '');
  else
    Result := Length(ASnapshot.Columns[AColumn].Values) > 0;
  end;
end;

class function TAtlasTrackerBoard.PriorityOf(const APriority: string): TAtlasBoardPriority;
var
  mName: string;
begin
  mName := Trim(APriority);
  // GitHub-Projekte: "P0" … "P3"; Labels "priority:high".
  if Pos(':', mName) > 0 then
  begin
    mName := Trim(Copy(mName, Pos(':', mName) + 1, MaxInt));
  end;
  if MatchText(mName, ['Show-stopper', 'Critical', 'Kritisch', 'Blocker', 'Urgent', 'Dringend', 'P0']) then
  begin
    Result := TAtlasBoardPriority.Critical;
  end
  else if MatchText(mName, ['Major', 'High', 'Hoch', 'Wichtig', 'P1']) then
  begin
    Result := TAtlasBoardPriority.High;
  end
  else if MatchText(mName, ['Normal', 'Medium', 'Mittel', 'P2']) then
  begin
    Result := TAtlasBoardPriority.Normal;
  end
  else if MatchText(mName, ['Minor', 'Low', 'Niedrig', 'Gering', 'Trivial', 'P3', 'P4']) then
  begin
    Result := TAtlasBoardPriority.Low;
  end
  else
  begin
    Result := TAtlasBoardPriority.Unknown;
  end;
end;

/// <summary>Werte und Beschriftung von AColumn: ein Übergang mit einem dieser Namen führt in die Spalte.</summary>
function ColumnValues(const AColumn: TAtlasBoardColumn): TArray<string>;
begin
  Result := AColumn.Values + [AColumn.Name];
end;

{ TAtlasBoardTransitions }

class function TAtlasBoardTransitions.Into(const ACard: TAtlasBoardCard; const AColumn: TAtlasBoardColumn): Integer;
begin
  Result := ACard.Workflow.Into(ColumnValues(AColumn));
end;

/// <summary>ATransition führt in irgendeine Spalte von ASnapshot.</summary>
function LeadsAnywhere(const ATransition: TAtlasTrackerTransition; const ASnapshot: TAtlasBoardSnapshot): Boolean;
var
  mColumn: TAtlasBoardColumn;
begin
  Result := False;
  for mColumn in ASnapshot.Columns do
  begin
    Result := Result or ATransition.LeadsTo(ColumnValues(mColumn));
  end;
end;

class function TAtlasBoardTransitions.Known(const ASnapshot: TAtlasBoardSnapshot; ACard: Integer): Boolean;
var
  mTransition: TAtlasTrackerTransition;
begin
  Result := (ACard >= 0) and (ACard <= High(ASnapshot.Cards)) and ASnapshot.Cards[ACard].Workflow.StateMachine;
  if not Result then
  begin
    Exit;
  end;
  for mTransition in ASnapshot.Cards[ACard].Workflow.Transitions do
  begin
    Result := Result and LeadsAnywhere(mTransition, ASnapshot);
  end;
end;

class function TAtlasBoardTransitions.Allowed(const ASnapshot: TAtlasBoardSnapshot; ACard, AColumn: Integer): Boolean;
begin
  Result := TAtlasTrackerBoard.CanMove(ASnapshot, ACard, AColumn);
  if Result and Known(ASnapshot, ACard) then
  begin
    Result := Into(ASnapshot.Cards[ACard], ASnapshot.Columns[AColumn]) >= 0;
  end;
end;

class function TAtlasBoardTransitions.Names(const ACard: TAtlasBoardCard): string;
begin
  Result := ACard.Workflow.Names;
end;

class function TAtlasTrackerBoard.CurrentSprint(const ASprints: TArray<TAtlasBoardSprint>; ANow: TDateTime): Integer;
var
  mIndex, mNext: Integer;
begin
  mNext := -1;
  for mIndex := 0 to High(ASprints) do
  begin
    if (ASprints[mIndex].Start > 0) and (ASprints[mIndex].Start <= ANow) and
      ((ASprints[mIndex].Finish = 0) or (ANow < ASprints[mIndex].Finish)) then
    begin
      Exit(mIndex);
    end;
    if (ASprints[mIndex].Start > ANow) and ((mNext < 0) or (ASprints[mIndex].Start < ASprints[mNext].Start)) then
    begin
      mNext := mIndex;
    end;
  end;
  if mNext >= 0 then
  begin
    Exit(mNext);
  end;
  Result := High(ASprints);
end;

{ JSON }

class function TAtlasTrackerBoard.KindKey(AKind: TAtlasBoardKind): string;
begin
  case AKind of
    TAtlasBoardKind.Project:
      Result := 'project';
    TAtlasBoardKind.Repository:
      Result := 'repository';
  else
    Result := 'agile';
  end;
end;

class function TAtlasTrackerBoard.KindOf(const AKey: string): TAtlasBoardKind;
begin
  if SameText(AKey, 'project') then
  begin
    Result := TAtlasBoardKind.Project;
  end
  else if SameText(AKey, 'repository') then
  begin
    Result := TAtlasBoardKind.Repository;
  end
  else
  begin
    Result := TAtlasBoardKind.Agile;
  end;
end;

class function TAtlasTrackerBoard.CacheFile(const AFolder: string; const ATarget: TAtlasTrackerTarget): string;
begin
  Result := CacheFile(AFolder, ATarget, 'board');
end;

class function TAtlasTrackerBoard.CacheFile(const AFolder: string; const ATarget: TAtlasTrackerTarget;
  const AName: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  if (AFolder = '') or (ATarget.Server = '') or (AName = '') then
  begin
    Exit;
  end;
  // Der Name kommt auch aus IDs des Trackers (Sprints): nur harmlose Zeichen in den Dateinamen.
  for mIndex := 1 to Length(AName) do
  begin
    if not CharInSet(AName[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '-', '_']) then
    begin
      Exit;
    end;
  end;
  Result := TAtlasTrackerFiles.Join(AFolder, TAtlasTrackerIssueCache.TrackerId(ATarget) + '-' + AName + '.json');
end;

function SprintJson(const ASprint: TAtlasBoardSprint): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ASprint.Id);
  Result.AddPair('name', ASprint.Name);
  Result.AddPair('start', TAtlasTrackerBoard.TimeText(ASprint.Start));
  Result.AddPair('finish', TAtlasTrackerBoard.TimeText(ASprint.Finish));
  Result.AddPair('archived', TJSONBool.Create(ASprint.Archived));
end;

function BoardsJson(const ABoards: TArray<TAtlasBoardRef>): TJSONArray;
var
  mItem: TJSONObject;
  mBoard: TAtlasBoardRef;
begin
  Result := TJSONArray.Create;
  for mBoard in ABoards do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('id', mBoard.Id);
    mItem.AddPair('name', mBoard.Name);
    Result.AddElement(mItem);
  end;
end;

function ColumnsJson(const AColumns: TArray<TAtlasBoardColumn>): TJSONArray;
var
  mItem: TJSONObject;
  mColumn: TAtlasBoardColumn;
begin
  Result := TJSONArray.Create;
  for mColumn in AColumns do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('name', mColumn.Name);
    mItem.AddPair('values', TJsonBuild.Strings(mColumn.Values));
    mItem.AddPair('optionId', mColumn.OptionId);
    mItem.AddPair('resolved', TJSONBool.Create(mColumn.Resolved));
    Result.AddElement(mItem);
  end;
end;

function SprintsJson(const ASprints: TArray<TAtlasBoardSprint>): TJSONArray;
var
  mSprint: TAtlasBoardSprint;
begin
  Result := TJSONArray.Create;
  for mSprint in ASprints do
  begin
    Result.AddElement(SprintJson(mSprint));
  end;
end;

function CardJson(const ACard: TAtlasBoardCard): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('key', ACard.Key);
  Result.AddPair('number', TJSONNumber.Create(ACard.Number));
  Result.AddPair('title', ACard.Title);
  Result.AddPair('state', ACard.State);
  Result.AddPair('assignee', ACard.Assignee);
  TAtlasTrackerUserJson.WriteAvatar(Result, ACard.Avatar);
  Result.AddPair('logins', TJsonBuild.Strings(ACard.Logins));
  Result.AddPair('author', ACard.Author);
  Result.AddPair('priority', ACard.Priority);
  Result.AddPair('priorityColor', ACard.PriorityColor);
  Result.AddPair('done', TJSONNumber.Create(ACard.Checklist.Done));
  Result.AddPair('total', TJSONNumber.Create(ACard.Checklist.Total));
  Result.AddPair('locked', TJSONBool.Create(ACard.Locked));
  Result.AddPair('itemId', ACard.ItemId);
  Result.AddPair('page', ACard.Page);
  Result.AddPair('resolvedAt', TAtlasTrackerBoard.TimeText(ACard.ResolvedAt));
  Result.AddPair('lane', ACard.Lane);
  Result.AddPair('laneId', ACard.LaneId);
  TAtlasTagJson.Save(Result, ACard.Tags);
  if ACard.HasPoints then
  begin
    Result.AddPair('points', TJSONNumber.Create(ACard.Points));
  end;
end;

function SwimlanesJson(const ASwimlanes: TAtlasBoardSwimlanes): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('fields', TJsonBuild.Strings(ASwimlanes.Fields));
  Result.AddPair('caption', ASwimlanes.Caption);
  Result.AddPair('values', TJsonBuild.Strings(ASwimlanes.Values));
  Result.AddPair('orphansAtTop', TJSONBool.Create(ASwimlanes.OrphansAtTop));
  Result.AddPair('hideOrphans', TJSONBool.Create(ASwimlanes.HideOrphans));
end;

function CardsJson(const ACards: TArray<TAtlasBoardCard>): TJSONArray;
var
  mCard: TAtlasBoardCard;
begin
  Result := TJSONArray.Create;
  for mCard in ACards do
  begin
    Result.AddElement(CardJson(mCard));
  end;
end;

class function TAtlasTrackerBoard.ToJson(const ASnapshot: TAtlasBoardSnapshot): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('version', TJSONNumber.Create(TAtlasBoardSnapshot.cVersion));
    mRoot.AddPair('kind', KindKey(ASnapshot.Kind));
    mRoot.AddPair('fetched', TimeText(ASnapshot.Fetched));
    mRoot.AddPair('me', ASnapshot.Me);
    mRoot.AddPair('pointsField', ASnapshot.PointsField);
    mRoot.AddPair('page', ASnapshot.Page);
    mRoot.AddPair('boardId', ASnapshot.Board.Id);
    mRoot.AddPair('boardName', ASnapshot.Board.Name);
    mRoot.AddPair('field', ASnapshot.Field);
    mRoot.AddPair('projectId', ASnapshot.ProjectId);
    mRoot.AddPair('fieldId', ASnapshot.FieldId);
    mRoot.AddPair('boards', BoardsJson(ASnapshot.Boards));
    mRoot.AddPair('columns', ColumnsJson(ASnapshot.Columns));
    mRoot.AddPair('swimlanes', SwimlanesJson(ASnapshot.Swimlanes));
    mRoot.AddPair('sprints', SprintsJson(ASnapshot.Sprints));
    mRoot.AddPair('sprint', SprintJson(ASnapshot.Sprint));
    mRoot.AddPair('cards', CardsJson(ASnapshot.Cards));
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

function SprintOf(AValue: TJSONValue): TAtlasBoardSprint;
var
  mObject: TJSONObject;
begin
  Result := Default(TAtlasBoardSprint);
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mObject := TJSONObject(AValue);
  Result.Id := TJsonRead.Text(mObject, 'id');
  Result.Name := TJsonRead.Text(mObject, 'name');
  Result.Start := TAtlasTrackerBoard.TimeValue(TJsonRead.Text(mObject, 'start'));
  Result.Finish := TAtlasTrackerBoard.TimeValue(TJsonRead.Text(mObject, 'finish'));
  Result.Archived := TJsonRead.Flag(mObject, 'archived');
end;

function BoardsOf(AValue: TJSONValue): TArray<TAtlasBoardRef>;
var
  mItem: TJSONValue;
begin
  Result := nil;
  if AValue is TJSONArray then
  begin
    for mItem in TJSONArray(AValue) do
    begin
      if mItem is TJSONObject then
      begin
        Result := Result + [TAtlasBoardRef.Create(TJsonRead.Text(TJSONObject(mItem), 'id'),
          TJsonRead.Text(TJSONObject(mItem), 'name'))];
      end;
    end;
  end;
end;

function ColumnsOf(AValue: TJSONValue): TArray<TAtlasBoardColumn>;
var
  mItem: TJSONValue;
  mObject: TJSONObject;
begin
  Result := nil;
  if AValue is TJSONArray then
  begin
    for mItem in TJSONArray(AValue) do
    begin
      if mItem is TJSONObject then
      begin
        mObject := TJSONObject(mItem);
        Result := Result + [TAtlasBoardColumn.Create(TJsonRead.Text(mObject, 'name'),
          TJsonRead.Strings(mObject, 'values'),
          TJsonRead.Text(mObject, 'optionId'), TJsonRead.Flag(mObject, 'resolved'))];
      end;
    end;
  end;
end;

function SwimlanesOf(AValue: TJSONValue): TAtlasBoardSwimlanes;
var
  mObject: TJSONObject;
begin
  Result := Default(TAtlasBoardSwimlanes);
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mObject := TJSONObject(AValue);
  Result.Fields := TJsonRead.Strings(mObject, 'fields');
  Result.Caption := TJsonRead.Text(mObject, 'caption');
  Result.Values := TJsonRead.Strings(mObject, 'values');
  Result.OrphansAtTop := TJsonRead.Flag(mObject, 'orphansAtTop');
  Result.HideOrphans := TJsonRead.Flag(mObject, 'hideOrphans');
end;

function SprintsOf(AValue: TJSONValue): TArray<TAtlasBoardSprint>;
var
  mItem: TJSONValue;
begin
  Result := nil;
  if AValue is TJSONArray then
  begin
    for mItem in TJSONArray(AValue) do
    begin
      Result := Result + [SprintOf(mItem)];
    end;
  end;
end;

function CardOf(AObject: TJSONObject): TAtlasBoardCard;
begin
  Result := Default(TAtlasBoardCard);
  Result.Key := TJsonRead.Text(AObject, 'key');
  Result.Number := TJsonRead.Int(AObject, 'number');
  Result.Title := TJsonRead.Text(AObject, 'title');
  Result.State := TJsonRead.Text(AObject, 'state');
  Result.Assignee := TJsonRead.Text(AObject, 'assignee');
  Result.Avatar := TAtlasTrackerUserJson.ReadAvatar(AObject);
  Result.Logins := TJsonRead.Strings(AObject, 'logins');
  Result.Author := TJsonRead.Text(AObject, 'author');
  Result.Priority := TJsonRead.Text(AObject, 'priority');
  Result.PriorityColor := TJsonRead.Text(AObject, 'priorityColor');
  Result.Checklist := TAtlasChecklistProgress.Create(TJsonRead.Int(AObject, 'done'), TJsonRead.Int(AObject, 'total'));
  Result.Locked := TJsonRead.Flag(AObject, 'locked');
  Result.ItemId := TJsonRead.Text(AObject, 'itemId');
  Result.Page := TJsonRead.Text(AObject, 'page');
  Result.ResolvedAt := TAtlasTrackerBoard.TimeValue(TJsonRead.Text(AObject, 'resolvedAt'));
  Result.Lane := TJsonRead.Text(AObject, 'lane');
  Result.LaneId := TJsonRead.Text(AObject, 'laneId');
  Result.Tags := TAtlasTagJson.Load(AObject);
  Result.HasPoints := AObject.Values['points'] is TJSONNumber;
  if Result.HasPoints then
  begin
    Result.Points := TJSONNumber(AObject.Values['points']).AsDouble;
  end;
end;

/// <summary>Karten mit Kennung, höchstens MaxCards.</summary>
function CardsOf(AValue: TJSONValue): TArray<TAtlasBoardCard>;
var
  mItem: TJSONValue;
  mCard: TAtlasBoardCard;
begin
  Result := nil;
  if not (AValue is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AValue) do
  begin
    if mItem is TJSONObject then
    begin
      mCard := CardOf(TJSONObject(mItem));
      if (mCard.Key <> '') and (Length(Result) < TAtlasBoardSnapshot.cMaxCards) then
      begin
        Result := Result + [mCard];
      end;
    end;
  end;
end;

class function TAtlasTrackerBoard.FromJson(const AJson: string; out ASnapshot: TAtlasBoardSnapshot): Boolean;
var
  mValue: TJSONValue;
  mRoot: TJSONObject;
begin
  ASnapshot := TAtlasBoardSnapshot.Empty;
  Result := False;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mValue is TJSONObject) then
    begin
      Exit;
    end;
    mRoot := TJSONObject(mValue);
    if TJsonRead.Int(mRoot, 'version') <> TAtlasBoardSnapshot.cVersion then
    begin
      Exit;
    end;
    ASnapshot.Kind := KindOf(TJsonRead.Text(mRoot, 'kind'));
    ASnapshot.Fetched := TimeValue(TJsonRead.Text(mRoot, 'fetched'));
    ASnapshot.Me := TJsonRead.Text(mRoot, 'me');
    ASnapshot.PointsField := TJsonRead.Text(mRoot, 'pointsField');
    ASnapshot.Page := TJsonRead.Text(mRoot, 'page');
    ASnapshot.Board := TAtlasBoardRef.Create(TJsonRead.Text(mRoot, 'boardId'), TJsonRead.Text(mRoot, 'boardName'));
    ASnapshot.Field := TJsonRead.Text(mRoot, 'field');
    ASnapshot.ProjectId := TJsonRead.Text(mRoot, 'projectId');
    ASnapshot.FieldId := TJsonRead.Text(mRoot, 'fieldId');
    ASnapshot.Boards := BoardsOf(mRoot.Values['boards']);
    ASnapshot.Columns := ColumnsOf(mRoot.Values['columns']);
    ASnapshot.Swimlanes := SwimlanesOf(mRoot.Values['swimlanes']);
    ASnapshot.Sprints := SprintsOf(mRoot.Values['sprints']);
    ASnapshot.Sprint := SprintOf(mRoot.Values['sprint']);
    ASnapshot.Cards := CardsOf(mRoot.Values['cards']);
    Result := True;
  finally
    mValue.Free;
  end;
end;

{ Zwischenspeicher }

class procedure TAtlasTrackerBoard.Save(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget;
  const ASnapshot: TAtlasBoardSnapshot);
begin
  Save(AFiles, AFolder, ATarget, 'board', ASnapshot);
end;

class procedure TAtlasTrackerBoard.Save(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget;
  const AName: string; const ASnapshot: TAtlasBoardSnapshot);
begin
  WriteText(AFiles, CacheFile(AFolder, ATarget, AName), ToJson(ASnapshot));
end;

class function TAtlasTrackerBoard.Load(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget;
  out ASnapshot: TAtlasBoardSnapshot): Boolean;
begin
  Result := Load(AFiles, AFolder, ATarget, 'board', ASnapshot);
end;

class function TAtlasTrackerBoard.Load(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget;
  const AName: string; out ASnapshot: TAtlasBoardSnapshot): Boolean;
var
  mText: string;
begin
  ASnapshot := TAtlasBoardSnapshot.Empty;
  Result := ReadText(AFiles, CacheFile(AFolder, ATarget, AName), mText) and FromJson(mText, ASnapshot);
end;

class procedure TAtlasTrackerBoard.WriteText(const AFiles: IAtlasTrackerFiles; const AFile, AText: string);
begin
  if AFile = '' then
  begin
    Exit;
  end;
  // Kein Platz, keine Rechte: Ohne Netz fehlt dann eben der letzte Stand.
  AFiles.WriteText(AFile, AText);
end;

class function TAtlasTrackerBoard.ReadText(const AFiles: IAtlasTrackerFiles; const AFile: string;
  out AText: string): Boolean;
begin
  // Fehlende, gesperrte oder kaputte Datei: als fehlend werten.
  Result := (AFile <> '') and AFiles.ReadText(AFile, AText);
  if not Result then
  begin
    AText := '';
  end;
end;

class function TAtlasTrackerBoard.TimeText(AValue: TDateTime): string;
begin
  Result := TJsonBuild.IsoTime(AValue);
end;

class function TAtlasTrackerBoard.TimeValue(const AText: string): TDateTime;
begin
  Result := TTextTimestamp.IsoOrZero(AText, True);
end;


{ TAtlasBoardRules }

function TAtlasBoardRules.Visible(const ASnapshot: TAtlasBoardSnapshot; AOnlyMine: Boolean;
  const ASearch: string): TArray<Integer>;
begin
  Result := TAtlasTrackerBoard.Visible(ASnapshot, AOnlyMine, ASearch);
end;

function TAtlasBoardRules.CanMove(const ASnapshot: TAtlasBoardSnapshot; ACard, AColumn: Integer): Boolean;
begin
  Result := TAtlasTrackerBoard.CanMove(ASnapshot, ACard, AColumn);
end;

function TAtlasBoardRules.Allowed(const ASnapshot: TAtlasBoardSnapshot; ACard, AColumn: Integer): Boolean;
begin
  Result := TAtlasBoardTransitions.Allowed(ASnapshot, ACard, AColumn);
end;

function TAtlasBoardRules.PriorityOf(const APriority: string): TAtlasBoardPriority;
begin
  Result := TAtlasTrackerBoard.PriorityOf(APriority);
end;

function TAtlasBoardRules.TagTerm(const AName: string): string;
begin
  Result := TAtlasBoardSearch.TagTerm(AName);
end;

end.
