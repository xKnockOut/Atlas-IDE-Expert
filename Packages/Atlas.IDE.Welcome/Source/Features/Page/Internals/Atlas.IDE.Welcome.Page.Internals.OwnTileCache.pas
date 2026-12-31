/// <summary>Zwischenspeicher der Treffer eigener Kacheln: je Kachel eine kleine JSON-Datei.</summary>
/// <remarks>
/// Zwischenspeicher eigener Kacheln der Art Query (#3807), ohne VCL und Open Tools API. Nach einem Neustart der IDE
/// zeigt die Kachel sofort den letzten Stand, geladen wird erst, wenn er alt genug ist.
/// Ablage: %LOCALAPPDATA%\Atlas\welcome\&lt;Kennung&gt;.json (UTF-8, Zeit in UTC):
///   {"version":1,"at":"2026-12-22T09:30:15.000Z","request":"…","target":"…","total":7,
///    "more":true,"items":[{"key":"ATL-412","title":"…","state":"Offen"}]}
/// "request" ist die Anfrage, zu der die Treffer gehören (RequestKey): Passt sie nicht mehr (andere Abfrage, andere
/// Verbindung, anderes Projekt), gilt der Stand nicht. "target" ist das Kennzeichen des Trackers zu dem, was sie damals
/// fragte: Es prüft erst das Laden, denn beim Start der IDE ist der Tracker noch nicht da.
/// Cleanup räumt Dateien gelöschter Kacheln weg; Kacheln der .atlas gibt es nur bei offenem Projekt, ihre Dateien
/// bleiben cTeamDays Tage.</remarks>
unit Atlas.IDE.Welcome.Page.Internals.OwnTileCache;

interface

uses
  Atlas.IDE.Base.Foundation.IssueQueries;

type
  /// <summary>Gespeicherter Stand einer Abfrage.</summary>
  TAtlasOwnTileStand = record
    /// <summary>Zeitpunkt des Ladens (UTC); 0 ohne Stand.</summary>
    At: TDateTime;
    /// <summary>Anfrage, zu der die Treffer gehören (RequestKey).</summary>
    Request: string;
    /// <summary>Kennzeichen des Ziels beim Laden (IAtlasIssueQueries.Fingerprint).</summary>
    Target: string;
    /// <summary>Die geladenen Treffer.</summary>
    Items: TArray<TAtlasIssueQueryItem>;
    /// <summary>Zahl aller Treffer, soweit gezählt.</summary>
    Total: Integer;
    /// <summary>Es gibt mehr als Total Treffer.</summary>
    More: Boolean;
  end;

  /// <summary>Stände schreiben, lesen und aufräumen.</summary>
  TAtlasOwnTileCache = class
  public const
    /// <summary>So viele Tage bleibt der Stand einer Kachel der .atlas ohne neue Treffer liegen.</summary>
    cTeamDays = 30;
  public
    /// <summary>Kennzeichen von ARequest; gleich, wenn dieselben Treffer zu erwarten sind. Das Projekt zählt nur ohne
    /// feste Verbindung.</summary>
    class function RequestKey(const ARequest: TAtlasIssueQueryRequest): string; static;
    /// <summary>Schreibt AStand der Kachel AId nach AFolder; ein Dateifehler steht nur im Protokoll.</summary>
    class procedure Save(const AFolder, AId: string; const AStand: TAtlasOwnTileStand); static;
    /// <summary>Stand der Kachel AId zur Anfrage ARequest; False (AStand leer) ohne passenden.</summary>
    class function TryLoad(const AFolder, AId, ARequest: string; out AStand: TAtlasOwnTileStand): Boolean; static;
    /// <summary>Löscht in AFolder die Stände persönlicher Kacheln, die nicht in APersonal stehen, und die lange nicht
    /// geschriebenen der .atlas.</summary>
    class procedure Cleanup(const AFolder: string; const APersonal: TArray<string>; ANowUtc: TDateTime); static;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.SysUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.Text.Files,
  Atlas.Text.Json,
  Atlas.Text.PathKeys;

const
  cVersion = 1;
  cExtension = '.json';
  /// <summary>Ablage im Protokoll.</summary>
  cKind = 'eigene Kacheln';

/// <summary>Datei der Kachel AId in AFolder; '' für Kennungen, die keine eigene Kachel meinen oder aus dem Ordner
/// führen.</summary>
function FileOf(const AFolder, AId: string): string;
var
  mCh: Char;
  mValid: Boolean;
begin
  Result := '';
  mValid := TAtlasOwnTiles.IsTileId(AId);
  for mCh in AId do
  begin
    mValid := mValid and CharInSet(mCh, ['a'..'z', 'A'..'Z', '0'..'9', '-', '.']);
  end;
  if mValid then
  begin
    Result := IncludeTrailingPathDelimiter(AFolder) + LowerCase(AId) + cExtension;
  end;
end;

/// <summary>Treffer AItem als JSON-Objekt.</summary>
function ItemJson(const AItem: TAtlasIssueQueryItem): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'key', AItem.Key);
  TJsonBuild.AddText(Result, 'title', AItem.Title);
  TJsonBuild.AddText(Result, 'state', AItem.State);
end;

/// <summary>AStand als JSON-Text.</summary>
function ToJson(const AStand: TAtlasOwnTileStand): string;
var
  mRoot: TJSONObject;
  mItems: TJSONArray;
  mItem: TAtlasIssueQueryItem;
begin
  mRoot := TJSONObject.Create;
  TJsonBuild.AddNumber(mRoot, 'version', cVersion);
  TJsonBuild.AddText(mRoot, 'at', TJsonBuild.IsoTime(AStand.At));
  TJsonBuild.AddText(mRoot, 'request', AStand.Request);
  TJsonBuild.AddText(mRoot, 'target', AStand.Target);
  TJsonBuild.AddNumber(mRoot, 'total', AStand.Total);
  TJsonBuild.AddFlag(mRoot, 'more', AStand.More);
  mItems := TJSONArray.Create;
  mRoot.AddPair('items', mItems);
  for mItem in AStand.Items do
  begin
    mItems.AddElement(ItemJson(mItem));
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

/// <summary>Stand aus ARoot; ohne gültigen Zeitpunkt oder in anderer Version leer.</summary>
function FromJson(ARoot: TJSONObject): TAtlasOwnTileStand;
var
  mItem: TJSONObject;
  mHit: TAtlasIssueQueryItem;
begin
  Result := Default(TAtlasOwnTileStand);
  if TJsonRead.Int(ARoot, 'version') <> cVersion then
  begin
    Exit;
  end;
  Result.At := TJsonRead.IsoTime(ARoot, 'at', True);
  Result.Request := TJsonRead.Text(ARoot, 'request');
  Result.Target := TJsonRead.Text(ARoot, 'target');
  Result.Total := TJsonRead.Int(ARoot, 'total');
  Result.More := TJsonRead.Flag(ARoot, 'more');
  for mItem in TJsonRead.Objects(ARoot, 'items') do
  begin
    mHit.Key := TJsonRead.Text(mItem, 'key');
    mHit.Title := TJsonRead.Text(mItem, 'title');
    mHit.State := TJsonRead.Text(mItem, 'state');
    Result.Items := Result.Items + [mHit];
  end;
end;

/// <summary>Ist die Datei AFileName älter als cTeamDays Tage vor ANowUtc?</summary>
function IsOld(const AFileName: string; ANowUtc: TDateTime): Boolean;
var
  mWritten: TDateTime;
begin
  Result := TTextFiles.LastWriteUtc(AFileName, mWritten) and (ANowUtc - mWritten > TAtlasOwnTileCache.cTeamDays);
end;

{ TAtlasOwnTileCache }

class function TAtlasOwnTileCache.RequestKey(const ARequest: TAtlasIssueQueryRequest): string;
var
  mProject: string;
begin
  mProject := '';
  if ARequest.Query.Connection = '' then
  begin
    mProject := TPathKeys.KeyOf(ARequest.Project);
  end;
  Result := Format('%d|%d|%s|%s|%s|%s', [Ord(ARequest.Query.Kind), ARequest.MaxItems, ARequest.Query.Id,
    ARequest.Query.Connection, ARequest.Query.Name, mProject]);
end;

class procedure TAtlasOwnTileCache.Save(const AFolder, AId: string; const AStand: TAtlasOwnTileStand);
var
  mFile: string;
begin
  mFile := FileOf(AFolder, AId);
  if mFile = '' then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(mFile, ToJson(AStand));
  except
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten(cKind, E);
    end;
  end;
end;

class function TAtlasOwnTileCache.TryLoad(const AFolder, AId, ARequest: string;
  out AStand: TAtlasOwnTileStand): Boolean;
var
  mFile, mText: string;
  mRoot: TJSONObject;
begin
  AStand := Default(TAtlasOwnTileStand);
  mFile := FileOf(AFolder, AId);
  if (mFile = '') or (not TAtlasDataFile.TryRead(mFile, mText)) then
  begin
    Exit(False);
  end;
  mRoot := TJsonRead.ParseObjectOrEmpty(mText);
  try
    AStand := FromJson(mRoot);
  finally
    mRoot.Free;
  end;
  Result := (AStand.At > 0) and (AStand.Request = ARequest);
  if not Result then
  begin
    AStand := Default(TAtlasOwnTileStand);
  end;
end;

class procedure TAtlasOwnTileCache.Cleanup(const AFolder: string; const APersonal: TArray<string>;
  ANowUtc: TDateTime);
var
  mFile, mId: string;
  mGone: Boolean;
begin
  if not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  for mFile in TDirectory.GetFiles(AFolder, TAtlasOwnTiles.cTilePrefix + '*' + cExtension) do
  begin
    mId := TPath.GetFileNameWithoutExtension(mFile);
    if StartsText(TAtlasOwnTiles.cTeamPrefix, mId) then
    begin
      mGone := IsOld(mFile, ANowUtc);
    end
    else
    begin
      mGone := not MatchText(mId, APersonal);
    end;
    if mGone then
    begin
      TAtlasDataFile.RemoveQuietly(mFile);
    end;
  end;
end;

end.
