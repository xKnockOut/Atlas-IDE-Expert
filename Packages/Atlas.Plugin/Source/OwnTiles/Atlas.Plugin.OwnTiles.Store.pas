/// <summary>Eigene Kacheln der Willkommensseite lesen, schreiben und mit denen der .atlas zusammenführen.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807), ohne VCL und Open Tools API.
/// - Ablage: persönlich in den Einstellungen des Plugins unter welcomePage.widgets.items
///   (TAtlasPluginSettings.WelcomePageWidgetsItems), für alle im Team in der .atlas unter "welcomeTiles"
///   (TAtlasTeamSettings.WelcomeTiles); beide als JSON-Text eines Arrays:
///     [{"id": "bugs", "title": "Offene Fehler", "type": "query", "connection": "Firma", "query": "Bugs 2.6",
///       "saved": "9-1", "rows": 5, "refresh": 15},
///      {"id": "release", "title": "Release", "type": "note", "text": "- [ ] Tag setzen"},
///      {"id": "shop-links", "title": "Links", "type": "links", "links": [
///        {"caption": "Wiki", "url": "https://wiki.example.com"}, {"caption": "Bauen", "command": "Atlas.…"}]},
///      {"id": "zahlen", "title": "Zahlen", "type": "numbers", "enabled": false}]
/// - Einträge ohne gültige Kennung, mit unbekannter Art, ohne Abfrage (query) oder mit doppelter Kennung fallen
///   weg, ebenso Ziele, die weder Webadresse noch Befehl sind: Atlas startet darüber nie ein Programm.
/// - Eine Änderung schreibt Rewrite in den gespeicherten Text: Was Read weglässt (Kacheln einer neueren Version,
///   unbekannte Felder, nicht verstandene Knöpfe), bleibt erhalten, solange die Kachel dort nichts ändert. Doppelte
///   Kennungen gehen mit ihrer Kachel. Ein Text, der kein JSON-Array ist, bleibt, wie er ist (IsReadable).
/// - Kennung auf der Seite: atlas.widget.&lt;id&gt; bzw. atlas.widget.team.&lt;id&gt;, damit gleiche Kennungen aus
///   beiden Quellen nebeneinander stehen können. Nur atlas.* übersteht den Weg über die Plugins der IDE-Seite.
/// - Kacheln der .atlas lassen sich persönlich ausblenden (welcomePage.widgets.hidden, Kennungen mit Komma).
/// </remarks>
unit Atlas.Plugin.OwnTiles.Store;

interface

uses
  Atlas.Plugin.OwnTiles.Contract;

type
  /// <summary>Eigene Kacheln lesen, schreiben, zusammenführen und auswählen.</summary>
  TAtlasOwnTiles = class
  public const
    /// <summary>So viele eigene Kacheln zeigt die Seite höchstens.</summary>
    cMaxTiles = 12;
    cDefaultRows = 5;
    cMinRows = 1;
    cMaxRows = 20;
    cDefaultRefreshMinutes = 15;
    cMinRefreshMinutes = 5;
    cMaxRefreshMinutes = 1440;
    /// <summary>Anfang der Kennung einer eigenen Kachel auf der Seite.</summary>
    cTilePrefix = 'atlas.widget.';
    /// <summary>Anfang der Kennung einer Kachel aus der .atlas.</summary>
    cTeamPrefix = cTilePrefix + 'team.';
  public
    /// <summary>Kacheln aus dem JSON-Array AJson; Unbrauchbares fällt weg (siehe Kopf).</summary>
    class function Read(const AJson: string; ASource: TAtlasOwnTileSource): TArray<TAtlasOwnTile>; static;
    /// <summary>JSON-Array von ATiles; je Kachel nur die Angaben ihrer Art.</summary>
    class function ToJson(const ATiles: TArray<TAtlasOwnTile>): string; static;
    /// <summary>Lässt sich AJson lesen: leer oder ein JSON-Array? Sonst gibt Read nichts, und Rewrite lässt den Text,
    /// wie er ist.</summary>
    class function IsReadable(const AJson: string): Boolean; static;
    /// <summary>AStored mit dem Stand ATiles; was Read daraus nicht versteht, bleibt erhalten (siehe Kopf).</summary>
    class function Rewrite(const AStored: string; const ATiles: TArray<TAtlasOwnTile>): string; static;
    /// <summary>Persönliche Kacheln aus APersonal, dahinter die der .atlas aus ATeam.</summary>
    class function Merge(const APersonal, ATeam: string): TArray<TAtlasOwnTile>; static;
    /// <summary>Die Kacheln, die die Seite zeigt: angeschaltet, nicht in AHidden, höchstens cMaxTiles.</summary>
    class function Shown(const ATiles: TArray<TAtlasOwnTile>; const AHidden: string): TArray<TAtlasOwnTile>; static;
    /// <summary>Kennung von ATile auf der Seite.</summary>
    class function TileId(const ATile: TAtlasOwnTile): string; static;
    /// <summary>Gehört AId zu einer eigenen Kachel?</summary>
    class function IsTileId(const AId: string): Boolean; static;
    /// <summary>Steht AId in der Liste AHidden?</summary>
    class function IsHidden(const AHidden, AId: string): Boolean; static;
    /// <summary>AHidden mit (AHide) bzw. ohne AId; nur Kennungen eigener Kacheln, klein, jede einmal.</summary>
    class function WithHidden(const AHidden, AId: string; AHide: Boolean): string; static;
    /// <summary>Neue Kennung für eine persönliche Kachel. Zufällig: Platz und Zwischenspeicher einer gelöschten
    /// Kachel gehen nie auf eine neue über.</summary>
    class function NewId: string; static;
    /// <summary>Name der Art AKind in der Ablage.</summary>
    class function KindName(AKind: TAtlasOwnTileKind): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  System.Math,
  System.StrUtils,
  System.SysUtils,
  Atlas.Text.Json,
  Atlas.Text.Json.Merge,
  Atlas.Text.WebAddress;

const
  cKindNames: array[TAtlasOwnTileKind] of string = ('query', 'note', 'links', 'numbers');
  cIdLength = 8;
  cMaxIdLength = 40;

/// <summary>Kennung klein und ohne Leerzeichen am Rand; '' bei anderen Zeichen als a–z, 0–9 und „-“.</summary>
function CleanId(const AText: string): string;
var
  mCh: Char;
begin
  Result := LowerCase(Trim(AText));
  if Length(Result) > cMaxIdLength then
  begin
    Result := '';
  end;
  for mCh in Result do
  begin
    if not CharInSet(mCh, ['a'..'z', '0'..'9', '-']) then
    begin
      Exit('');
    end;
  end;
end;

/// <summary>Art mit dem Namen AName; False bei unbekanntem Namen.</summary>
function TryKind(const AName: string; out AKind: TAtlasOwnTileKind): Boolean;
var
  mKind: TAtlasOwnTileKind;
begin
  AKind := TAtlasOwnTileKind.Note;
  Result := False;
  for mKind := Low(TAtlasOwnTileKind) to High(TAtlasOwnTileKind) do
  begin
    if SameText(cKindNames[mKind], Trim(AName)) then
    begin
      AKind := mKind;
      Result := True;
    end;
  end;
end;

/// <summary>Knopf aus AItem; False ohne erlaubtes Ziel.</summary>
function TryLink(AItem: TJSONObject; out ALink: TAtlasOwnTileLink): Boolean;
var
  mCommand: string;
begin
  mCommand := TJsonRead.TrimmedText(AItem, 'command');
  ALink := TAtlasOwnTileLink.Create(TAtlasOwnTileLinkKind.Command, TJsonRead.TrimmedText(AItem, 'caption'), mCommand);
  Result := mCommand <> '';
  if not Result then
  begin
    ALink.Kind := TAtlasOwnTileLinkKind.Url;
    ALink.Target := TJsonRead.TrimmedText(AItem, 'url');
    Result := TWebAddress.IsValid(ALink.Target);
  end;
end;

/// <summary>Erlaubte Knöpfe aus dem Array "links" von AItem.</summary>
function LinksOf(AItem: TJSONObject): TArray<TAtlasOwnTileLink>;
var
  mItem: TJSONObject;
  mLink: TAtlasOwnTileLink;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(AItem, 'links') do
  begin
    if TryLink(mItem, mLink) then
    begin
      Result := Result + [mLink];
    end;
  end;
end;

/// <summary>Angaben der Art Query aus AItem.</summary>
procedure ReadQuery(AItem: TJSONObject; var ATile: TAtlasOwnTile);
begin
  ATile.Connection := TJsonRead.TrimmedText(AItem, 'connection');
  ATile.Query := TJsonRead.TrimmedText(AItem, 'query');
  ATile.SavedId := TJsonRead.TrimmedText(AItem, 'saved');
  ATile.Rows := EnsureRange(TJsonRead.IntOr(AItem, 'rows', TAtlasOwnTiles.cDefaultRows), TAtlasOwnTiles.cMinRows,
    TAtlasOwnTiles.cMaxRows);
  ATile.RefreshMinutes := EnsureRange(TJsonRead.IntOr(AItem, 'refresh', TAtlasOwnTiles.cDefaultRefreshMinutes),
    TAtlasOwnTiles.cMinRefreshMinutes, TAtlasOwnTiles.cMaxRefreshMinutes);
  if ATile.Title = '' then
  begin
    ATile.Title := ATile.Query;
  end;
end;

/// <summary>Kachel aus AItem; False ohne Kennung, mit unbekannter Art oder ohne Abfrage.</summary>
function TryTile(AItem: TJSONObject; ASource: TAtlasOwnTileSource; out ATile: TAtlasOwnTile): Boolean;
begin
  ATile := Default(TAtlasOwnTile);
  ATile.Source := ASource;
  ATile.Id := CleanId(TJsonRead.Text(AItem, 'id'));
  ATile.Title := TJsonRead.TrimmedText(AItem, 'title');
  ATile.Enabled := TJsonRead.FlagOr(AItem, 'enabled', True);
  Result := (ATile.Id <> '') and TryKind(TJsonRead.Text(AItem, 'type'), ATile.Kind);
  if not Result then
  begin
    Exit;
  end;
  case ATile.Kind of
    TAtlasOwnTileKind.Query:
    begin
      ReadQuery(AItem, ATile);
      Result := ATile.Query <> '';
    end;
    TAtlasOwnTileKind.Note:
      ATile.Text := AdjustLineBreaks(TJsonRead.Text(AItem, 'text'), tlbsLF);
    TAtlasOwnTileKind.Links:
      ATile.Links := LinksOf(AItem);
    TAtlasOwnTileKind.Numbers: ;
  end;
end;

/// <summary>Stelle der Kachel mit der Kennung AId in ATiles; -1 ohne.</summary>
function IndexOfId(const ATiles: TArray<TAtlasOwnTile>; const AId: string): Integer;
begin
  Result := High(ATiles);
  while (Result >= 0) and (ATiles[Result].Id <> AId) do
  begin
    Dec(Result);
  end;
end;

/// <summary>Kachel aus dem Eintrag AItem einer Liste; False, wenn er kein Objekt oder keine Kachel ist.</summary>
function TryItem(AItem: TJSONValue; ASource: TAtlasOwnTileSource; out ATile: TAtlasOwnTile): Boolean;
begin
  ATile := Default(TAtlasOwnTile);
  Result := (AItem is TJSONObject) and TryTile(TJSONObject(AItem), ASource, ATile);
end;

/// <summary>Knopf ALink als JSON-Objekt.</summary>
function LinkJson(const ALink: TAtlasOwnTileLink): TJSONObject;
const
  cTargets: array[TAtlasOwnTileLinkKind] of string = ('url', 'command');
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'caption', ALink.Caption);
  TJsonBuild.AddText(Result, cTargets[ALink.Kind], ALink.Target);
end;

/// <summary>Angaben der Art Query in AObject schreiben; leere Texte fallen weg.</summary>
procedure WriteQuery(const ATile: TAtlasOwnTile; AObject: TJSONObject);
begin
  TJsonBuild.AddText(AObject, 'connection', ATile.Connection);
  TJsonBuild.AddText(AObject, 'query', ATile.Query);
  TJsonBuild.AddText(AObject, 'saved', ATile.SavedId);
  TJsonBuild.AddNumber(AObject, 'rows', ATile.Rows);
  TJsonBuild.AddNumber(AObject, 'refresh', ATile.RefreshMinutes);
end;

/// <summary>Kachel ATile als JSON-Objekt.</summary>
function TileJson(const ATile: TAtlasOwnTile): TJSONObject;
var
  mLink: TAtlasOwnTileLink;
  mLinks: TJSONArray;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'id', ATile.Id);
  TJsonBuild.AddText(Result, 'title', ATile.Title);
  TJsonBuild.AddText(Result, 'type', cKindNames[ATile.Kind]);
  if not ATile.Enabled then
  begin
    Result.AddPair('enabled', TJSONBool.Create(False));
  end;
  case ATile.Kind of
    TAtlasOwnTileKind.Query:
      WriteQuery(ATile, Result);
    TAtlasOwnTileKind.Note:
      TJsonBuild.AddText(Result, 'text', ATile.Text);
    TAtlasOwnTileKind.Links:
    begin
      mLinks := TJSONArray.Create;
      Result.AddPair('links', mLinks);
      for mLink in ATile.Links do
      begin
        mLinks.AddElement(LinkJson(mLink));
      end;
    end;
    TAtlasOwnTileKind.Numbers: ;
  end;
end;

/// <summary>AObject, wie es gespeichert ist, auf den Stand ATile bringen. Geändert wird nur, worin sich ATile vom
/// Gelesenen unterscheidet; der Rest bleibt, auch unbekannte Felder.</summary>
procedure Adapt(AObject: TJSONObject; const ATile: TAtlasOwnTile);
const
  // Ohne Titel gilt beim Lesen der Name der Abfrage. Ändert er sich, zeigt erst das zweite Lesen, dass der Titel der
  // Kachel fehlt.
  cPasses = 2;
var
  mPass: Integer;
  mRead: TAtlasOwnTile;
  mBefore, mAfter: TJSONObject;
begin
  mAfter := TileJson(ATile);
  try
    for mPass := 1 to cPasses do
    begin
      if TryTile(AObject, ATile.Source, mRead) then
      begin
        mBefore := TileJson(mRead);
        try
          TJsonMerge.ApplyChanges(AObject, mBefore, mAfter);
        finally
          mBefore.Free;
        end;
      end;
    end;
  finally
    mAfter.Free;
  end;
end;

type
  /// <summary>Schreibt einen Stand der Kacheln in die gespeicherte Liste, ohne Unverstandenes zu verlieren.</summary>
  TTileRewriter = class
  private
    /// <summary>Gespeicherte Einträge.</summary>
    FStored: TJSONArray;
    /// <summary>Kacheln, wie Read sie aus FStored liest, und an gleicher Stelle ihre Einträge.</summary>
    FRead: TArray<TAtlasOwnTile>;
    FItems: TArray<TJSONObject>;
    /// <summary>Neuer Stand; die ersten FWritten stehen schon in FResult.</summary>
    FTiles: TArray<TAtlasOwnTile>;
    FWritten: Integer;
    FResult: TJSONArray;
    /// <summary>Doppelte Kennungen, deren Kachel noch nicht in FResult steht; sie kommen ans Ende.</summary>
    FLate: TArray<TJSONValue>;
    /// <summary>Nächste Kachel des neuen Stands an FResult hängen.</summary>
    procedure WriteNext;
    /// <summary>Eintrag AItem unverändert an FResult hängen.</summary>
    procedure Keep(AItem: TJSONValue);
    /// <summary>Doppelte Kennung ATile im Eintrag AItem: nur mit ihrer Kachel und nie vor ihr, sonst nähme Read beim
    /// nächsten Mal diesen Eintrag.</summary>
    procedure KeepDuplicate(AItem: TJSONValue; const ATile: TAtlasOwnTile);
    /// <summary>Eintrag AItem der gespeicherten Liste übernehmen. Der Platz einer verbliebenen Kachel nimmt die nächste
    /// des neuen Stands auf; so folgt die Reihenfolge ihm, und Unverstandenes behält seine Lage.</summary>
    procedure Take(AItem: TJSONValue);
  public
    /// <summary>Gespeicherte Liste AStored und neuer Stand ATiles.</summary>
    constructor Create(AStored: TJSONArray; const ATiles: TArray<TAtlasOwnTile>);
    /// <summary>Die neue Liste als JSON-Text.</summary>
    function Text: string;
  end;

{ TTileRewriter }

constructor TTileRewriter.Create(AStored: TJSONArray; const ATiles: TArray<TAtlasOwnTile>);
var
  mItem: TJSONValue;
  mTile: TAtlasOwnTile;
begin
  inherited Create;
  FStored := AStored;
  FTiles := ATiles;
  for mItem in FStored do
  begin
    if TryItem(mItem, TAtlasOwnTileSource.Personal, mTile) and (IndexOfId(FRead, mTile.Id) < 0) then
    begin
      FRead := FRead + [mTile];
      FItems := FItems + [TJSONObject(mItem)];
    end;
  end;
end;

procedure TTileRewriter.Keep(AItem: TJSONValue);
begin
  FResult.AddElement(AItem.Clone as TJSONValue);
end;

procedure TTileRewriter.WriteNext;
var
  mTile: TAtlasOwnTile;
  mIndex: Integer;
  mObject: TJSONObject;
begin
  mTile := FTiles[FWritten];
  Inc(FWritten);
  mIndex := IndexOfId(FRead, mTile.Id);
  if mIndex < 0 then
  begin
    mObject := TileJson(mTile);
  end
  else
  begin
    mObject := FItems[mIndex].Clone as TJSONObject;
    Adapt(mObject, mTile);
  end;
  FResult.AddElement(mObject);
end;

procedure TTileRewriter.KeepDuplicate(AItem: TJSONValue; const ATile: TAtlasOwnTile);
var
  mIndex: Integer;
begin
  mIndex := IndexOfId(FTiles, ATile.Id);
  if mIndex >= FWritten then
  begin
    FLate := FLate + [AItem];
  end
  else if mIndex >= 0 then
  begin
    Keep(AItem);
  end;
end;

procedure TTileRewriter.Take(AItem: TJSONValue);
var
  mTile: TAtlasOwnTile;
begin
  if not TryItem(AItem, TAtlasOwnTileSource.Personal, mTile) then
  begin
    Keep(AItem);
  end
  else if FItems[IndexOfId(FRead, mTile.Id)] <> AItem then
  begin
    KeepDuplicate(AItem, mTile);
  end
  else if IndexOfId(FTiles, mTile.Id) >= 0 then
  begin
    WriteNext;
  end;
end;

function TTileRewriter.Text: string;
var
  mItem: TJSONValue;
begin
  FWritten := 0;
  FLate := nil;
  FResult := TJSONArray.Create;
  for mItem in FStored do
  begin
    Take(mItem);
  end;
  while FWritten < Length(FTiles) do
  begin
    WriteNext;
  end;
  for mItem in FLate do
  begin
    Keep(mItem);
  end;
  Result := TJsonBuild.TextAndFree(FResult);
end;

{ TAtlasOwnTiles }

class function TAtlasOwnTiles.Read(const AJson: string; ASource: TAtlasOwnTileSource): TArray<TAtlasOwnTile>;
var
  mRoot: TJSONArray;
  mItem: TJSONValue;
  mTile: TAtlasOwnTile;
begin
  Result := nil;
  mRoot := TJsonRead.ParseArray(AJson);
  try
    if mRoot = nil then
    begin
      Exit;
    end;
    for mItem in mRoot do
    begin
      if TryItem(mItem, ASource, mTile) and (IndexOfId(Result, mTile.Id) < 0) then
      begin
        Result := Result + [mTile];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasOwnTiles.ToJson(const ATiles: TArray<TAtlasOwnTile>): string;
var
  mRoot: TJSONArray;
  mTile: TAtlasOwnTile;
begin
  mRoot := TJSONArray.Create;
  for mTile in ATiles do
  begin
    mRoot.AddElement(TileJson(mTile));
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

class function TAtlasOwnTiles.IsReadable(const AJson: string): Boolean;
var
  mRoot: TJSONArray;
begin
  mRoot := TJsonRead.ParseArray(AJson);
  Result := (mRoot <> nil) or (Trim(AJson) = '');
  mRoot.Free;
end;

class function TAtlasOwnTiles.Rewrite(const AStored: string; const ATiles: TArray<TAtlasOwnTile>): string;
var
  mRoot: TJSONArray;
  mRewriter: TTileRewriter;
begin
  if Trim(AStored) = '' then
  begin
    Exit(ToJson(ATiles));
  end;
  Result := AStored;
  mRoot := TJsonRead.ParseArray(AStored);
  if mRoot = nil then
  begin
    Exit;
  end;
  mRewriter := TTileRewriter.Create(mRoot, ATiles);
  try
    Result := mRewriter.Text;
  finally
    mRewriter.Free;
    mRoot.Free;
  end;
end;

class function TAtlasOwnTiles.Merge(const APersonal, ATeam: string): TArray<TAtlasOwnTile>;
begin
  Result := Read(APersonal, TAtlasOwnTileSource.Personal) + Read(ATeam, TAtlasOwnTileSource.Team);
end;

class function TAtlasOwnTiles.Shown(const ATiles: TArray<TAtlasOwnTile>;
  const AHidden: string): TArray<TAtlasOwnTile>;
var
  mTile: TAtlasOwnTile;
begin
  Result := nil;
  for mTile in ATiles do
  begin
    if mTile.Enabled and (Length(Result) < cMaxTiles) and (not IsHidden(AHidden, TileId(mTile))) then
    begin
      Result := Result + [mTile];
    end;
  end;
end;

class function TAtlasOwnTiles.TileId(const ATile: TAtlasOwnTile): string;
begin
  if ATile.Source = TAtlasOwnTileSource.Team then
  begin
    Result := cTeamPrefix + ATile.Id;
  end
  else
  begin
    Result := cTilePrefix + ATile.Id;
  end;
end;

class function TAtlasOwnTiles.IsTileId(const AId: string): Boolean;
begin
  Result := StartsText(cTilePrefix, AId);
end;

class function TAtlasOwnTiles.IsHidden(const AHidden, AId: string): Boolean;
begin
  Result := ContainsText(',' + AHidden.Replace(' ', '') + ',', ',' + AId + ',');
end;

class function TAtlasOwnTiles.WithHidden(const AHidden, AId: string; AHide: Boolean): string;
var
  mItem, mId: string;
  mItems: TArray<string>;
begin
  mItems := AHidden.Split([',']);
  if AHide then
  begin
    mItems := mItems + [AId];
  end;
  Result := '';
  for mItem in mItems do
  begin
    mId := LowerCase(Trim(mItem));
    if IsTileId(mId) and (not IsHidden(Result, mId)) and (AHide or (not SameText(mId, AId))) then
    begin
      Result := Result + IfThen(Result <> '', ',', '') + mId;
    end;
  end;
end;

class function TAtlasOwnTiles.NewId: string;
begin
  Result := LowerCase(TGUID.NewGuid.ToString.Replace('{', '').Substring(0, cIdLength));
end;

class function TAtlasOwnTiles.KindName(AKind: TAtlasOwnTileKind): string;
begin
  Result := cKindNames[AKind];
end;

end.
