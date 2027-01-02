/// <summary>Zwischenspeicher der Issue-Vorschau ohne VCL: im Speicher je Tracker und Kennung, dazu Dateien im
/// Ordner.</summary>
/// <remarks>
/// Zwischenspeicher der Issue-Vorschau (#1264), ohne VCL und Open Tools API.
/// - Im Speicher je Tracker und Kennung, höchstens MaxMemory Einträge (der am
///   längsten nicht benutzte fällt heraus).
/// - Auf der Platte unter %LOCALAPPDATA%\Atlas\issues\&lt;Tracker&gt;\&lt;Kennung&gt;.json
///   (Ordner von außen), höchstens MaxAgeDays alt; Älteres gilt als fehlend und
///   wird beim Aufräumen gelöscht. &lt;Tracker&gt; ist ein Prüfwert aus Server und
///   Projekt, damit weder Adresse noch Projekt im Dateinamen stehen.
/// - Ohne Netz zeigt das Fenster den letzten Stand („Stand vom …“, Fetched).
/// - Nie ein Token: TAtlasTrackerDetails hat keins. Signierte Adressen von
///   Anhängen (YouTrack "?sign=…") kommen ohne Abfrageteil auf die Platte.
/// - Eine ältere Fassung gilt als fehlend: Bis Version 1 fehlt die Art der
///   Verknüpfungen (#1279), bis Version 3 die Sichtbarkeit (#2436) oder die
///   Reaktionen der Kommentare (#2457). Ein beschränkter Kommentar sähe sonst
///   wie einer für alle aus.
/// - Bildadressen der Personen (#2455) stehen ungekürzt da (UserJson).
/// Nur im Hauptthread benutzen.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueCache;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  TAtlasTrackerIssueCache = class
  public const
    cMaxMemory = 50;
    cMaxAgeDays = 7;
    /// <summary>Fassung der Dateien; ältere werden verworfen. 4: Sichtbarkeit (#2436) und Reaktionen (#2457) der
    /// Kommentare.</summary>
    cVersion = 4;
  private type
    TEntry = record
      Details: TAtlasTrackerDetails;
      Used: Int64;
    end;
  private
    FFolder: string;
    /// <summary>Dateizugriff.</summary>
    FFiles: IAtlasTrackerFiles;
    FEntries: TDictionary<string, TEntry>;
    FClock: Int64;
    /// <summary>Datei für das Issue AKey von ATarget; '' ohne Ordner oder mit ungültigem Namen.</summary>
    function FileOf(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
    /// <summary>Älteste Einträge entfernen, bis höchstens cMaxMemory im Speicher sind.</summary>
    procedure Shrink;
  public
    /// <summary>AFolder: Ordner auf der Platte; '' = nur im Speicher. AFiles: Dateizugriff.</summary>
    constructor Create(const AFolder: string; const AFiles: IAtlasTrackerFiles);
    destructor Destroy; override;
    /// <summary>Merkt ADetails (im Speicher und auf der Platte).</summary>
    procedure Put(const ATarget: TAtlasTrackerTarget; const ADetails: TAtlasTrackerDetails);
    /// <summary>Letzter Stand zu AKey; von der Platte nur, wenn höchstens MaxAgeDays alt (ANow in UTC).</summary>
    function Get(const ATarget: TAtlasTrackerTarget; const AKey: string; ANow: TDateTime;
      out ADetails: TAtlasTrackerDetails): Boolean;
    /// <summary>Löscht Dateien, die älter als MaxAgeDays sind.</summary>
    procedure Prune(ANow: TDateTime);
    /// <summary>Anzahl der Einträge im Speicher.</summary>
    function Count: Integer;
    /// <summary>Schlüssel des Trackers: Prüfwert aus Server und Projekt (8 Hexziffern).</summary>
    class function TrackerId(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Kennung als Dateiname ("ATL-12", "#753" → "753").</summary>
    class function SafeName(const AKey: string): string; static;
    /// <summary>Details ADetails als JSON für die Datei.</summary>
    class function ToJson(const ADetails: TAtlasTrackerDetails): string; static;
    /// <summary>False bei ungültigem JSON, anderer Version oder ohne Kennung.</summary>
    class function FromJson(const AJson: string; out ADetails: TAtlasTrackerDetails): Boolean; static;
    /// <summary>Ordner der Dateien ('' = nur im Speicher).</summary>
    property Folder: string read FFolder;
  end;

implementation

uses
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Internals.Files,
  Atlas.IDE.Tracker.Issues.Internals.StarJson,
  Atlas.IDE.Tracker.Issues.Internals.UserJson,
  Atlas.IDE.Tracker.Issues.Internals.TagJson,
  Atlas.Text.Json;

const
  /// <summary>FNV-1a, 32 Bit.</summary>
  cFnvOffset = 2166136261;
  cFnvPrime = 16777619;
  cHashDigits = 8;
  /// <summary>Höchstlänge des Dateinamens eines Issues im Zwischenspeicher.</summary>
  cMaxSafeNameLength = 64;

function MemoryKey(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
begin
  Result := LowerCase(ATarget.Server + '|' + ATarget.Project + '|' + Trim(AKey));
end;

function WithoutQuery(const AUrl: string): string;
begin
  Result := AUrl;
  if Pos('?', Result) > 0 then
  begin
    Result := Copy(Result, 1, Pos('?', Result) - 1);
  end;
end;

/// <summary>AReactions (#2457) als Liste; nur belegte Felder.</summary>
function ReactionsJson(const AReactions: TArray<TAtlasTrackerReaction>): TJSONArray;
var
  mItem: TJSONObject;
  mReaction: TAtlasTrackerReaction;
begin
  Result := TJSONArray.Create;
  for mReaction in AReactions do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('name', mReaction.Name);
    mItem.AddPair('count', TJSONNumber.Create(mReaction.Count));
    TJsonBuild.AddFlag(mItem, 'own', mReaction.Own);
    TJsonBuild.AddText(mItem, 'ownId', mReaction.OwnId);
    TJsonBuild.AddText(mItem, 'ownName', mReaction.OwnName);
    mItem.AddPair('people', TJsonBuild.Strings(mReaction.People));
    Result.AddElement(mItem);
  end;
end;

/// <summary>Stimmen AVotes (#2457) an ARoot hängen; unbekannte fehlen.</summary>
procedure AddVotes(ARoot: TJSONObject; const AVotes: TAtlasTrackerVotes);
var
  mItem: TJSONObject;
begin
  if AVotes.Known then
  begin
    mItem := TJSONObject.Create;
    ARoot.AddPair('votes', mItem);
    mItem.AddPair('count', TJSONNumber.Create(AVotes.Count));
    TJsonBuild.AddFlag(mItem, 'own', AVotes.Own);
    TJsonBuild.AddFlag(mItem, 'mine', AVotes.Mine);
    TJsonBuild.AddFlag(mItem, 'onDuplicate', AVotes.OnDuplicate);
  end;
end;

/// <summary>Sichtbarkeit eines beschränkten Kommentars.</summary>
function VisibilityJson(const AVisibility: TAtlasCommentVisibility): TJSONObject;
var
  mGroups: TJSONArray;
  mGroup: TAtlasCommentGroup;
  mItem: TJSONObject;
begin
  mGroups := TJSONArray.Create;
  for mGroup in AVisibility.Groups do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('id', mGroup.Id);
    mItem.AddPair('name', mGroup.Name);
    mGroups.AddElement(mItem);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('groups', mGroups);
  Result.AddPair('users', TJsonBuild.Strings(AVisibility.Users));
end;

function CommentsJson(const AComments: TArray<TAtlasTrackerComment>): TJSONArray;
var
  mItem: TJSONObject;
  mComment: TAtlasTrackerComment;
begin
  Result := TJSONArray.Create;
  for mComment in AComments do
  begin
    mItem := TJSONObject.Create;
    TJsonBuild.AddText(mItem, 'id', mComment.Id);
    mItem.AddPair('author', mComment.Author);
    TAtlasTrackerUserJson.Write(mItem, 'user', mComment.User);
    mItem.AddPair('created', TJsonBuild.IsoTime(mComment.Created));
    mItem.AddPair('text', mComment.Text);
    if mComment.Visibility.Limited then
    begin
      mItem.AddPair('visibility', VisibilityJson(mComment.Visibility));
    end;
    if Length(mComment.Reactions) > 0 then
    begin
      mItem.AddPair('reactions', ReactionsJson(mComment.Reactions));
    end;
    Result.AddElement(mItem);
  end;
end;

function AttachmentsJson(const AAttachments: TArray<TAtlasTrackerAttachment>): TJSONArray;
var
  mItem: TJSONObject;
  mAttachment: TAtlasTrackerAttachment;
begin
  Result := TJSONArray.Create;
  for mAttachment in AAttachments do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('name', mAttachment.Name);
    mItem.AddPair('size', TJSONNumber.Create(mAttachment.Size));
    // Signierte Adressen (YouTrack "?sign=…") nicht auf die Platte.
    mItem.AddPair('url', WithoutQuery(mAttachment.Url));
    mItem.AddPair('mimeType', mAttachment.MimeType);
    mItem.AddPair('external', TJSONBool.Create(mAttachment.External));
    Result.AddElement(mItem);
  end;
end;

/// <summary>Textfelder (#3640) mit Namen und Text.</summary>
function TextFieldsJson(const AFields: TArray<TAtlasTrackerTextField>): TJSONArray;
var
  mField: TAtlasTrackerTextField;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mField in AFields do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('name', mField.Name);
    mItem.AddPair('text', mField.Text);
  end;
end;

/// <summary>Textfelder aus TextFieldsJson; leer in Dateien älterer Fassungen.</summary>
function TextFieldsOf(ARoot: TJSONObject): TArray<TAtlasTrackerTextField>;
var
  mItem: TJSONObject;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(ARoot, 'textFields') do
  begin
    Result := Result + [TAtlasTrackerTextField.Create(TJsonRead.Text(mItem, 'name'),
      TJsonRead.Text(mItem, 'text'))];
  end;
end;

function LinksJson(const ALinks: TArray<TAtlasTrackerLink>): TJSONArray;
var
  mItem: TJSONObject;
  mLink: TAtlasTrackerLink;
begin
  Result := TJSONArray.Create;
  for mLink in ALinks do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('key', mLink.Key);
    mItem.AddPair('title', mLink.Title);
    mItem.AddPair('relation', mLink.Relation);
    mItem.AddPair('page', mLink.Page);
    mItem.AddPair('local', TJSONBool.Create(mLink.Local));
    mItem.AddPair('kind', TAtlasTrackerLink.KindKey(mLink.Kind));
    mItem.AddPair('stateKnown', TJSONBool.Create(mLink.StateKnown));
    mItem.AddPair('linkState', mLink.State);
    mItem.AddPair('resolved', TJSONBool.Create(mLink.Resolved));
    Result.AddElement(mItem);
  end;
end;

/// <summary>Reaktionen aus der Liste "reactions" von AItem.</summary>
function ReactionsOf(AItem: TJSONObject): TArray<TAtlasTrackerReaction>;
var
  mObjects: TArray<TJSONObject>;
  mIndex: Integer;
begin
  mObjects := TJsonRead.Objects(AItem, 'reactions');
  Result := nil;
  SetLength(Result, Length(mObjects));
  for mIndex := 0 to High(mObjects) do
  begin
    Result[mIndex].Name := TJsonRead.Text(mObjects[mIndex], 'name');
    Result[mIndex].Count := TJsonRead.Int(mObjects[mIndex], 'count');
    Result[mIndex].Own := TJsonRead.Flag(mObjects[mIndex], 'own');
    Result[mIndex].OwnId := TJsonRead.Text(mObjects[mIndex], 'ownId');
    Result[mIndex].OwnName := TJsonRead.Text(mObjects[mIndex], 'ownName');
    Result[mIndex].People := TJsonRead.Strings(mObjects[mIndex], 'people');
  end;
end;

/// <summary>Stimmen aus dem Objekt "votes" von ARoot; fehlt es, unbekannt.</summary>
function VotesOf(ARoot: TJSONObject): TAtlasTrackerVotes;
var
  mItem: TJSONObject;
begin
  Result := Default(TAtlasTrackerVotes);
  mItem := TJsonRead.Obj(ARoot, 'votes');
  Result.Known := mItem <> nil;
  Result.Count := TJsonRead.Int(mItem, 'count');
  Result.Own := TJsonRead.Flag(mItem, 'own');
  Result.Mine := TJsonRead.Flag(mItem, 'mine');
  Result.OnDuplicate := TJsonRead.Flag(mItem, 'onDuplicate');
end;

/// <summary>Sichtbarkeit aus VisibilityJson; für alle ohne AItem.</summary>
function VisibilityOf(AItem: TJSONObject): TAtlasCommentVisibility;
var
  mGroup: TJSONObject;
begin
  Result := Default(TAtlasCommentVisibility);
  Result.Limited := AItem <> nil;
  if Result.Limited then
  begin
    for mGroup in TJsonRead.Objects(AItem, 'groups') do
    begin
      Result.Groups := Result.Groups + [TAtlasCommentGroup.Create(TJsonRead.Text(mGroup, 'id'),
        TJsonRead.Text(mGroup, 'name'))];
    end;
    Result.Users := TJsonRead.Strings(AItem, 'users');
  end;
end;

function CommentOf(AItem: TJSONObject): TAtlasTrackerComment;
begin
  Result := Default(TAtlasTrackerComment);
  Result.Id := TJsonRead.Text(AItem, 'id');
  Result.Author := AItem.GetValue<string>('author', '');
  Result.User := TAtlasTrackerUserJson.Read(AItem, 'user');
  Result.Created := TJsonRead.IsoTime(AItem, 'created', True);
  Result.Text := AItem.GetValue<string>('text', '');
  Result.Reactions := ReactionsOf(AItem);
  Result.Visibility := VisibilityOf(TJsonRead.Obj(AItem, 'visibility'));
end;

function CommentsOf(AValue: TJSONValue): TArray<TAtlasTrackerComment>;
var
  mEntry: TJSONValue;
begin
  Result := nil;
  if AValue is TJSONArray then
  begin
    for mEntry in TJSONArray(AValue) do
    begin
      if mEntry is TJSONObject then
      begin
        Result := Result + [CommentOf(TJSONObject(mEntry))];
      end;
    end;
  end;
end;

function AttachmentOf(AItem: TJSONObject): TAtlasTrackerAttachment;
begin
  Result := Default(TAtlasTrackerAttachment);
  Result.Name := AItem.GetValue<string>('name', '');
  Result.Size := AItem.GetValue<Int64>('size', -1);
  Result.Url := AItem.GetValue<string>('url', '');
  Result.MimeType := AItem.GetValue<string>('mimeType', '');
  Result.External := AItem.GetValue<Boolean>('external', False);
end;

function AttachmentsOf(AValue: TJSONValue): TArray<TAtlasTrackerAttachment>;
var
  mEntry: TJSONValue;
begin
  Result := nil;
  if AValue is TJSONArray then
  begin
    for mEntry in TJSONArray(AValue) do
    begin
      if mEntry is TJSONObject then
      begin
        Result := Result + [AttachmentOf(TJSONObject(mEntry))];
      end;
    end;
  end;
end;

function LinkOf(AItem: TJSONObject): TAtlasTrackerLink;
begin
  Result := Default(TAtlasTrackerLink);
  Result.Key := AItem.GetValue<string>('key', '');
  Result.Title := AItem.GetValue<string>('title', '');
  Result.Relation := AItem.GetValue<string>('relation', '');
  Result.Page := AItem.GetValue<string>('page', '');
  Result.Local := AItem.GetValue<Boolean>('local', False);
  Result.Kind := TAtlasTrackerLink.KindOf(AItem.GetValue<string>('kind', ''));
  Result.StateKnown := AItem.GetValue<Boolean>('stateKnown', False);
  Result.State := AItem.GetValue<string>('linkState', '');
  Result.Resolved := AItem.GetValue<Boolean>('resolved', False);
end;

function LinksOf(AValue: TJSONValue): TArray<TAtlasTrackerLink>;
var
  mEntry: TJSONValue;
begin
  Result := nil;
  if AValue is TJSONArray then
  begin
    for mEntry in TJSONArray(AValue) do
    begin
      if mEntry is TJSONObject then
      begin
        Result := Result + [LinkOf(TJSONObject(mEntry))];
      end;
    end;
  end;
end;

/// <summary>Einfache Felder (ohne Kennung und Listen) aus ARoot.</summary>
procedure ReadFields(ARoot: TJSONObject; var ADetails: TAtlasTrackerDetails);
begin
  ADetails.Number := ARoot.GetValue<Integer>('number', 0);
  ADetails.Title := ARoot.GetValue<string>('title', '');
  ADetails.Page := ARoot.GetValue<string>('page', '');
  ADetails.State := ARoot.GetValue<string>('state', '');
  ADetails.Priority := ARoot.GetValue<string>('priority', '');
  ADetails.Kind := ARoot.GetValue<string>('kind', '');
  ADetails.Assignee := ARoot.GetValue<string>('assignee', '');
  ADetails.AssigneeUser := TAtlasTrackerUserJson.Read(ARoot, 'assigneeUser');
  ADetails.Votes := VotesOf(ARoot);
  ADetails.Author := ARoot.GetValue<string>('author', '');
  ADetails.Star := TAtlasStarJson.Read(ARoot, 'star');
  ADetails.Sprint := ARoot.GetValue<string>('sprint', '');
  ADetails.Created := TJsonRead.IsoTime(ARoot, 'created', True);
  ADetails.Updated := TJsonRead.IsoTime(ARoot, 'updated', True);
  ADetails.Description := ARoot.GetValue<string>('description', '');
  ADetails.CommentsLoaded := ARoot.GetValue<Boolean>('commentsLoaded', False);
  ADetails.Fetched := TJsonRead.IsoTime(ARoot, 'fetched', True);
  ADetails.StarAt := TJsonRead.IsoTime(ARoot, 'starAt', True);
end;

{ TAtlasTrackerIssueCache }

constructor TAtlasTrackerIssueCache.Create(const AFolder: string; const AFiles: IAtlasTrackerFiles);
begin
  inherited Create;
  FFiles := AFiles;
  FFolder := ExcludeTrailingPathDelimiter(AFolder);
  FEntries := TDictionary<string, TEntry>.Create;
end;

destructor TAtlasTrackerIssueCache.Destroy;
begin
  FEntries.Free;
  inherited;
end;

function TAtlasTrackerIssueCache.FileOf(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
var
  mName: string;
begin
  Result := '';
  mName := SafeName(AKey);
  if (FFolder = '') or (mName = '') or (ATarget.Server = '') then
  begin
    Exit;
  end;
  Result := TAtlasTrackerFiles.Join(TAtlasTrackerFiles.Join(FFolder, TrackerId(ATarget)), mName + '.json');
end;

procedure TAtlasTrackerIssueCache.Shrink;
var
  mPair: TPair<string, TEntry>;
  mOldest: string;
  mUsed: Int64;
begin
  while FEntries.Count > cMaxMemory do
  begin
    mOldest := '';
    mUsed := High(Int64);
    for mPair in FEntries do
    begin
      if mPair.Value.Used < mUsed then
      begin
        mUsed := mPair.Value.Used;
        mOldest := mPair.Key;
      end;
    end;
    FEntries.Remove(mOldest);
  end;
end;

procedure TAtlasTrackerIssueCache.Put(const ATarget: TAtlasTrackerTarget; const ADetails: TAtlasTrackerDetails);
var
  mEntry: TEntry;
  mFile: string;
begin
  if ADetails.Key = '' then
  begin
    Exit;
  end;
  Inc(FClock);
  mEntry.Details := ADetails;
  mEntry.Used := FClock;
  FEntries.AddOrSetValue(MemoryKey(ATarget, ADetails.Key), mEntry);
  Shrink;
  mFile := FileOf(ATarget, ADetails.Key);
  if mFile = '' then
  begin
    Exit;
  end;
  // Kein Platz, keine Rechte: dann eben nur im Speicher.
  FFiles.WriteText(mFile, ToJson(ADetails));
end;

function TAtlasTrackerIssueCache.Get(const ATarget: TAtlasTrackerTarget; const AKey: string; ANow: TDateTime;
  out ADetails: TAtlasTrackerDetails): Boolean;
var
  mEntry: TEntry;
  mFile, mKey, mText: string;
begin
  ADetails := TAtlasTrackerDetails.Empty;
  mKey := MemoryKey(ATarget, AKey);
  if FEntries.TryGetValue(mKey, mEntry) then
  begin
    Inc(FClock);
    mEntry.Used := FClock;
    FEntries.AddOrSetValue(mKey, mEntry);
    ADetails := mEntry.Details;
    Exit(True);
  end;
  mFile := FileOf(ATarget, AKey);
  Result := (mFile <> '') and FFiles.ReadText(mFile, mText) and FromJson(mText, ADetails);
  if Result and ((ADetails.Fetched <= 0) or (ANow - ADetails.Fetched > cMaxAgeDays)) then
  begin
    Result := False;
  end;
  if not Result then
  begin
    ADetails := TAtlasTrackerDetails.Empty;
    Exit;
  end;
  Inc(FClock);
  mEntry.Details := ADetails;
  mEntry.Used := FClock;
  FEntries.AddOrSetValue(mKey, mEntry);
  Shrink;
end;

function TAtlasTrackerIssueCache.Count: Integer;
begin
  Result := FEntries.Count;
end;

class function TAtlasTrackerIssueCache.TrackerId(const ATarget: TAtlasTrackerTarget): string;
var
  mText: string;
  mHash: Cardinal;
  mIndex: Integer;
begin
  // FNV-1a über die UTF-16-Zeichen; nur Unterscheidung, kein Schutz.
  mText := LowerCase(ATarget.Server + '|' + ATarget.Project);
  mHash := cFnvOffset;
  for mIndex := 1 to Length(mText) do
  begin
    mHash := mHash xor Ord(mText[mIndex]);
    mHash := Cardinal(UInt64(mHash) * cFnvPrime);
  end;
  Result := LowerCase(IntToHex(mHash, cHashDigits));
end;

class function TAtlasTrackerIssueCache.SafeName(const AKey: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 1 to Length(AKey) do
  begin
    if CharInSet(AKey[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '-', '_']) then
    begin
      Result := Result + AKey[mIndex];
    end;
  end;
  Result := Copy(Result, 1, cMaxSafeNameLength);
end;

class function TAtlasTrackerIssueCache.ToJson(const ADetails: TAtlasTrackerDetails): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('version', TJSONNumber.Create(cVersion));
    mRoot.AddPair('key', ADetails.Key);
    mRoot.AddPair('number', TJSONNumber.Create(ADetails.Number));
    mRoot.AddPair('title', ADetails.Title);
    mRoot.AddPair('page', ADetails.Page);
    mRoot.AddPair('state', ADetails.State);
    mRoot.AddPair('priority', ADetails.Priority);
    mRoot.AddPair('kind', ADetails.Kind);
    mRoot.AddPair('assignee', ADetails.Assignee);
    TAtlasTrackerUserJson.Write(mRoot, 'assigneeUser', ADetails.AssigneeUser);
    AddVotes(mRoot, ADetails.Votes);
    mRoot.AddPair('author', ADetails.Author);
    TAtlasStarJson.Add(mRoot, 'star', ADetails.Star);
    mRoot.AddPair('sprint', ADetails.Sprint);
    mRoot.AddPair('labels', TJsonBuild.Strings(ADetails.Labels));
    TAtlasTagJson.Save(mRoot, ADetails.Tags);
    mRoot.AddPair('created', TJsonBuild.IsoTime(ADetails.Created));
    mRoot.AddPair('updated', TJsonBuild.IsoTime(ADetails.Updated));
    mRoot.AddPair('description', ADetails.Description);
    if ADetails.TextFields <> nil then
    begin
      mRoot.AddPair('textFields', TextFieldsJson(ADetails.TextFields));
    end;
    mRoot.AddPair('commentsLoaded', TJSONBool.Create(ADetails.CommentsLoaded));
    mRoot.AddPair('comments', CommentsJson(ADetails.Comments));
    mRoot.AddPair('attachments', AttachmentsJson(ADetails.Attachments));
    mRoot.AddPair('links', LinksJson(ADetails.Links));
    mRoot.AddPair('fetched', TJsonBuild.IsoTime(ADetails.Fetched));
    TJsonBuild.AddText(mRoot, 'starAt', TJsonBuild.IsoTime(ADetails.StarAt));
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

/// <summary>Datei des Caches gilt noch: lesbar, mit Abrufzeit und nicht älter als AMaxAge Tage.</summary>
function IsFresh(const AFiles: IAtlasTrackerFiles; const AFile: string; ANow: TDateTime; AMaxAge: Integer): Boolean;
var
  mText: string;
  mDetails: TAtlasTrackerDetails;
begin
  Result := AFiles.ReadText(AFile, mText) and TAtlasTrackerIssueCache.FromJson(mText, mDetails) and
    (mDetails.Fetched > 0) and (ANow - mDetails.Fetched <= AMaxAge);
end;

procedure TAtlasTrackerIssueCache.Prune(ANow: TDateTime);
var
  mFiles: IAtlasTrackerFiles;
  mFolder, mFile: string;
begin
  mFiles := FFiles;
  if (FFolder = '') or not mFiles.FolderExists(FFolder) then
  begin
    Exit;
  end;
  // Aufräumen ist nur Pflege; gesperrte Dateien bleiben bis zum nächsten Mal, kaputte gelten als alt.
  for mFolder in mFiles.Folders(FFolder) do
  begin
    for mFile in mFiles.Files(mFolder, '*.json') do
    begin
      if not IsFresh(mFiles, mFile, ANow, cMaxAgeDays) then
      begin
        mFiles.DeleteFile(mFile);
      end;
    end;
    mFiles.RemoveEmptyFolder(mFolder);
  end;
end;

class function TAtlasTrackerIssueCache.FromJson(const AJson: string; out ADetails: TAtlasTrackerDetails): Boolean;
var
  mValue: TJSONValue;
  mRoot: TJSONObject;
  mVersion: Integer;
begin
  ADetails := TAtlasTrackerDetails.Empty;
  Result := False;
  mValue := TJsonRead.Parse(AJson);
  try
    if not (mValue is TJSONObject) then
    begin
      Exit;
    end;
    mRoot := TJSONObject(mValue);
    mVersion := mRoot.GetValue<Integer>('version', 0);
    if mVersion <> cVersion then
    begin
      Exit;
    end;
    ADetails.Key := mRoot.GetValue<string>('key', '');
    if ADetails.Key = '' then
    begin
      Exit;
    end;
    ReadFields(mRoot, ADetails);
    ADetails.Labels := TJsonRead.Strings(mRoot.Values['labels']);
    ADetails.Tags := TAtlasTagJson.Load(mRoot);
    ADetails.TextFields := TextFieldsOf(mRoot);
    ADetails.Comments := CommentsOf(mRoot.Values['comments']);
    ADetails.Attachments := AttachmentsOf(mRoot.Values['attachments']);
    ADetails.Links := LinksOf(mRoot.Values['links']);
    Result := True;
  finally
    mValue.Free;
  end;
end;

end.
