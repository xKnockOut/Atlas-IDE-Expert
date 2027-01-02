/// <summary>Tabellen der Seite Issue-Tracker: laden, speichern und Namen der Verbindungen verteilen.</summary>
/// <remarks>
/// Setzt IAtlasTrackerSettingsTables um und hält die vier Tabellen über ihre Interfaces.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.SettingsTables;

interface

uses
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTables;

type
  /// <summary>Umbenannte Verbindung.</summary>
  TAtlasTrackerConnectionRename = record
    /// <summary>Name beim Laden.</summary>
    Before: string;
    /// <summary>Name jetzt.</summary>
    Now: string;
  end;

  /// <inheritdoc/>
  TAtlasTrackerSettingsTables = class(TInterfacedObject, IAtlasTrackerSettingsTables)
  private
    FConnections: IAtlasTrackerConnectionTable;
    FProjects: IAtlasTrackerProjectTable;
    FQueries: IAtlasTrackerQueryTable;
    FSnippets: IAtlasTrackerSnippetTable;
    /// <summary>Seit Load umbenannte Verbindungen, für die eigenen Kacheln.</summary>
    FRenames: TArray<TAtlasTrackerConnectionRename>;
    /// <summary>AOld heißt jetzt ANew; Zwischennamen beim Tippen fallen weg.</summary>
    procedure NoteRename(const AOld, ANew: string);
    /// <summary>Jetziger Name der Verbindung, die beim Laden AName hieß.</summary>
    function CurrentName(const AName: string): string;
    /// <summary>Verbindung und benannte Abfrage der eigenen Kachel ATile auf ihre jetzigen Namen bringen; True, wenn
    /// sich etwas geändert hat.</summary>
    function FollowRenames(var ATile: TAtlasOwnTile): Boolean;
    /// <inheritdoc/>
    function GetConnections: IAtlasTrackerConnectionTable;
    /// <inheritdoc/>
    function GetProjects: IAtlasTrackerProjectTable;
    /// <inheritdoc/>
    function GetQueries: IAtlasTrackerQueryTable;
    /// <inheritdoc/>
    function GetSnippets: IAtlasTrackerSnippetTable;
  public
    /// <summary>Alle vier Tabellen anlegen.</summary>
    constructor Create;
    /// <inheritdoc/>
    procedure Load(const ARead: TAtlasTrackerReadValue);
    /// <inheritdoc/>
    procedure Save(const AWrite: TAtlasTrackerWriteValue);
    /// <inheritdoc/>
    procedure SaveTiles(const ARead: TAtlasTrackerReadValue; const AWrite: TAtlasTrackerWriteValue);
    /// <inheritdoc/>
    procedure ShareNames;
    /// <inheritdoc/>
    procedure ConnectionRenamed(const AOld, ANew: string);
    /// <inheritdoc/>
    property Connections: IAtlasTrackerConnectionTable read FConnections;
    /// <inheritdoc/>
    property Projects: IAtlasTrackerProjectTable read FProjects;
    /// <inheritdoc/>
    property Queries: IAtlasTrackerQueryTable read FQueries;
    /// <inheritdoc/>
    property Snippets: IAtlasTrackerSnippetTable read FSnippets;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.IDE.Tracker.Issues.Internals.SettingsTables;

{ TAtlasTrackerSettingsTables }

function TAtlasTrackerSettingsTables.GetConnections: IAtlasTrackerConnectionTable;
begin
  Result := FConnections;
end;

function TAtlasTrackerSettingsTables.GetProjects: IAtlasTrackerProjectTable;
begin
  Result := FProjects;
end;

function TAtlasTrackerSettingsTables.GetQueries: IAtlasTrackerQueryTable;
begin
  Result := FQueries;
end;

function TAtlasTrackerSettingsTables.GetSnippets: IAtlasTrackerSnippetTable;
begin
  Result := FSnippets;
end;

constructor TAtlasTrackerSettingsTables.Create;
begin
  inherited Create;
  FConnections := TAtlasTrackerConnectionTable.Create;
  FProjects := TAtlasTrackerProjectTable.Create;
  FQueries := TAtlasTrackerQueryTable.Create;
  FSnippets := TAtlasTrackerSnippetTable.Create;
end;

procedure TAtlasTrackerSettingsTables.Load(const ARead: TAtlasTrackerReadValue);
begin
  FConnections.Load(ARead(TAtlasTrackerSettingsKeys.cConnectionsKey));
  FProjects.Load(ARead(TAtlasTrackerSettingsKeys.cProjectsKey));
  FQueries.Load(ARead(TAtlasTrackerSettingsKeys.cQueriesKey));
  FSnippets.Load(ARead(TAtlasTrackerSettingsKeys.cSnippetsKey));
  FRenames := nil;
  ShareNames;
end;

procedure TAtlasTrackerSettingsTables.Save(const AWrite: TAtlasTrackerWriteValue);
begin
  AWrite(TAtlasTrackerSettingsKeys.cConnectionsKey, FConnections.ToJson);
  AWrite(TAtlasTrackerSettingsKeys.cProjectsKey, FProjects.ToJson);
  AWrite(TAtlasTrackerSettingsKeys.cQueriesKey, FQueries.ToJson);
  AWrite(TAtlasTrackerSettingsKeys.cSnippetsKey, FSnippets.ToJson);
end;

function TAtlasTrackerSettingsTables.FollowRenames(var ATile: TAtlasOwnTile): Boolean;
var
  mConnection, mQuery: string;
begin
  mConnection := CurrentName(ATile.Connection);
  mQuery := ATile.Query;
  // Gespeicherte Suchen gehören dem Server; sie heißen nur zufällig wie eine benannte Abfrage.
  if ATile.SavedId = '' then
  begin
    mQuery := FQueries.NameNow(mQuery);
  end;
  Result := (mConnection <> ATile.Connection) or (mQuery <> ATile.Query);
  // Ohne eigenen Titel heißt die Kachel wie ihre Abfrage; das soll so bleiben, auch beim nächsten Umbenennen.
  if (mQuery <> ATile.Query) and (ATile.Title = ATile.Query) then
  begin
    ATile.Title := '';
  end;
  ATile.Connection := mConnection;
  ATile.Query := mQuery;
end;

procedure TAtlasTrackerSettingsTables.SaveTiles(const ARead: TAtlasTrackerReadValue;
  const AWrite: TAtlasTrackerWriteValue);
var
  mStored: string;
  mTiles: TArray<TAtlasOwnTile>;
  mIndex: Integer;
  mChanged: Boolean;
begin
  mStored := ARead(TAtlasTrackerSettingsKeys.cTilesKey);
  mTiles := TAtlasOwnTiles.Read(mStored, TAtlasOwnTileSource.Personal);
  mChanged := False;
  for mIndex := 0 to High(mTiles) do
  begin
    mChanged := FollowRenames(mTiles[mIndex]) or mChanged;
  end;
  // Die Kacheln gehören einer anderen Seite: nur schreiben, wenn eine betroffen ist, und dann nur die Namen.
  if mChanged then
  begin
    AWrite(TAtlasTrackerSettingsKeys.cTilesKey, TAtlasOwnTiles.Rewrite(mStored, mTiles));
  end;
end;

procedure TAtlasTrackerSettingsTables.NoteRename(const AOld, ANew: string);
var
  mRename: TAtlasTrackerConnectionRename;
  mIndex: Integer;
begin
  for mIndex := 0 to High(FRenames) do
  begin
    if SameText(FRenames[mIndex].Now, AOld) then
    begin
      FRenames[mIndex].Now := ANew;
      Exit;
    end;
  end;
  mRename.Before := AOld;
  mRename.Now := ANew;
  FRenames := FRenames + [mRename];
end;

function TAtlasTrackerSettingsTables.CurrentName(const AName: string): string;
var
  mRename: TAtlasTrackerConnectionRename;
begin
  Result := AName;
  for mRename in FRenames do
  begin
    if (AName <> '') and SameText(mRename.Before, AName) then
    begin
      Exit(mRename.Now);
    end;
  end;
end;

procedure TAtlasTrackerSettingsTables.ShareNames;
var
  mNames: TArray<string>;
begin
  mNames := FConnections.Names;
  FProjects.SetChoices(mNames);
  FQueries.SetChoices(mNames);
end;

procedure TAtlasTrackerSettingsTables.ConnectionRenamed(const AOld, ANew: string);
begin
  FProjects.RenameConnection(AOld, ANew);
  FQueries.RenameConnection(AOld, ANew);
  NoteRename(AOld, ANew);
  ShareNames;
end;

end.
