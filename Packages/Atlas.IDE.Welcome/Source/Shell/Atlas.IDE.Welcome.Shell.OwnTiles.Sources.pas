/// <summary>Quellen der eigenen Kacheln, die nicht jedes Mal neu gelesen werden: .atlas, Zahlen und persönliche
/// Kacheln.</summary>
/// <remarks>
/// Für die eigenen Kacheln (#3807, Atlas.IDE.Welcome.Shell.OwnTiles und deren Anbindung an die IDE, .Host), ohne VCL
/// und Open Tools API:
/// - TAtlasOwnTileTeamText: Kacheln der .atlas des aktiven Projekts. Base meldet eine geänderte .atlas nicht, zählt
///   aber seine gelesenen Stände; danach und nach dem Projekt richtet sich, ob neu gelesen wird.
/// - TAtlasOwnTileNumberCount: Zahlen des aktiven Projekts, neu gezählt nur bei neuen Befunden.
/// - TAtlasOwnTilePersonals: persönliche Kacheln der Einstellungen; nennt die gelöschten.</remarks>
unit Atlas.IDE.Welcome.Shell.OwnTiles.Sources;

interface

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates;

type
  /// <summary>Kacheln der .atlas als JSON-Text, gelesen je Projekt und Stand einmal.</summary>
  TAtlasOwnTileTeamText = class
  private
    FVersion: TFunc<Integer>;
    FRead: TFunc<string, string>;
    FProject: string;
    FText: string;
    FReadVersion: Integer;
    FKnown: Boolean;
  public
    /// <summary>AVersion zählt die Stände der .atlas, ARead liest den Text zu einem Projekt.</summary>
    constructor Create(const AVersion: TFunc<Integer>; const ARead: TFunc<string, string>);
    /// <summary>Text zum Projekt AProject; '' ohne Projekt.</summary>
    function TextOf(const AProject: string): string;
    /// <summary>Gibt es seit dem letzten TextOf einen neuen Stand?</summary>
    function Changed: Boolean;
  end;

  /// <summary>Zahlen eines Projekts, gezählt je Projekt und Stand der Befunde einmal.</summary>
  TAtlasOwnTileNumberCount = class
  private
    FVersion: TFunc<Integer>;
    FCount: TFunc<string, TAtlasOwnTileNumbers>;
    FProject: string;
    FNumbers: TAtlasOwnTileNumbers;
    FCountVersion: Integer;
    FKnown: Boolean;
  public
    /// <summary>AVersion ändert sich mit den Befunden, ACount zählt ein Projekt.</summary>
    constructor Create(const AVersion: TFunc<Integer>; const ACount: TFunc<string, TAtlasOwnTileNumbers>);
    /// <summary>Zahlen des Projekts AProject; leer ohne Projekt.</summary>
    function OfProject(const AProject: string): TAtlasOwnTileNumbers;
    /// <summary>Beim nächsten Mal neu zählen (Tests oder TODOs sind neu).</summary>
    procedure Forget;
  end;

  /// <summary>Persönliche Kacheln, wie sie zuletzt in den Einstellungen standen.</summary>
  TAtlasOwnTilePersonals = class
  private
    FText: string;
    FIds: TArray<string>;
    FKnown: Boolean;
  public
    /// <summary>Einstellungstext AItems übernehmen; AGone: Kennungen der seit dem letzten Mal gelöschten Kacheln.
    /// True, wenn etwas aufzuräumen ist: beim ersten Mal immer (Reste von Kacheln, die von Hand entfernt wurden),
    /// danach nur mit gelöschten. Ein unlesbarer Text ändert nichts.</summary>
    function Take(const AItems: string; out AGone: TArray<string>): Boolean;
    /// <summary>Kennungen der persönlichen Kacheln auf der Seite.</summary>
    property Ids: TArray<string> read FIds;
  end;

implementation

uses
  System.JSON,
  System.StrUtils,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.OwnTiles.Store;

/// <summary>Lässt sich der Einstellungstext AItems lesen? Leer gilt als „keine Kacheln“.</summary>
function IsReadable(const AItems: string): Boolean;
var
  mValue: TJSONValue;
begin
  if AItems.Trim = '' then
  begin
    Exit(True);
  end;
  mValue := TJSONObject.ParseJSONValue(AItems);
  try
    Result := mValue is TJSONArray;
  finally
    mValue.Free;
  end;
end;

{ TAtlasOwnTileTeamText }

constructor TAtlasOwnTileTeamText.Create(const AVersion: TFunc<Integer>; const ARead: TFunc<string, string>);
begin
  inherited Create;
  FVersion := AVersion;
  FRead := ARead;
end;

function TAtlasOwnTileTeamText.TextOf(const AProject: string): string;
var
  mVersion: Integer;
begin
  mVersion := FVersion();
  if (not FKnown) or (mVersion <> FReadVersion) or (AProject <> FProject) then
  begin
    FText := '';
    if AProject <> '' then
    begin
      FText := FRead(AProject);
    end;
    FProject := AProject;
    FReadVersion := mVersion;
    FKnown := True;
  end;
  Result := FText;
end;

function TAtlasOwnTileTeamText.Changed: Boolean;
begin
  Result := FKnown and (FVersion() <> FReadVersion);
end;

{ TAtlasOwnTileNumberCount }

constructor TAtlasOwnTileNumberCount.Create(const AVersion: TFunc<Integer>;
  const ACount: TFunc<string, TAtlasOwnTileNumbers>);
begin
  inherited Create;
  FVersion := AVersion;
  FCount := ACount;
end;

function TAtlasOwnTileNumberCount.OfProject(const AProject: string): TAtlasOwnTileNumbers;
var
  mVersion: Integer;
begin
  if AProject = '' then
  begin
    Result := Default(TAtlasOwnTileNumbers);
    Exit;
  end;
  mVersion := FVersion();
  if (not FKnown) or (mVersion <> FCountVersion) or (AProject <> FProject) then
  begin
    FNumbers := FCount(AProject);
    FProject := AProject;
    FCountVersion := mVersion;
    FKnown := True;
  end;
  Result := FNumbers;
end;

procedure TAtlasOwnTileNumberCount.Forget;
begin
  FKnown := False;
end;

{ TAtlasOwnTilePersonals }

function TAtlasOwnTilePersonals.Take(const AItems: string; out AGone: TArray<string>): Boolean;
var
  mTile: TAtlasOwnTile;
  mTiles: TArray<TAtlasOwnTile>;
  mNow: TArray<string>;
  mId: string;
  mCount: Integer;
begin
  AGone := nil;
  if (FKnown and (AItems = FText)) or (not IsReadable(AItems)) then
  begin
    Exit(False);
  end;
  mTiles := TAtlasOwnTiles.Read(AItems, TAtlasOwnTileSource.Personal);
  mNow := nil;
  SetLength(mNow, Length(mTiles));
  mCount := 0;
  for mTile in mTiles do
  begin
    mNow[mCount] := TAtlasOwnTiles.TileId(mTile);
    Inc(mCount);
  end;
  SetLength(AGone, Length(FIds));
  mCount := 0;
  for mId in FIds do
  begin
    if not MatchText(mId, mNow) then
    begin
      AGone[mCount] := mId;
      Inc(mCount);
    end;
  end;
  SetLength(AGone, mCount);
  Result := (AGone <> nil) or (not FKnown);
  FIds := mNow;
  FText := AItems;
  FKnown := True;
end;

end.
