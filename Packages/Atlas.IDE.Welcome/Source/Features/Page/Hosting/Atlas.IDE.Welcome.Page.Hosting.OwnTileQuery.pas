/// <summary>Auswahl der Abfrage im Dialog „Kachel bearbeiten“ ohne VCL: Verbindungen, Abfragen und Vorschau.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807). Zeigt den Tracker des Projekts und die eingerichteten Verbindungen,
/// dazu die benannten Abfragen und, sobald sie geladen sind, die gespeicherten Suchen.
/// - Was die Kachel nennt, bleibt als Eintrag stehen, auch wenn es die Verbindung oder Abfrage gerade nicht gibt:
///   Öffnen und „OK“ ändert nichts. Gespeicherte Suchen findet ihre Kennung, auch nach dem Umbenennen.
/// - Eine andere Verbindung behält nur benannte Abfragen, die auch für sie gelten.
/// - Offene Anfragen verwirft Forget der Auswahl, beim Wechsel der Verbindung und beim Freigeben; danach kommt kein
///   Rückruf mehr. Alles im Hauptthread der IDE.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTileQuery;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.Plugin.OwnTiles.Contract;

type
  /// <summary>Verbindung und Abfrage einer Kachel zur Auswahl.</summary>
  TAtlasOwnTileQueryChoice = class
  private
    FChoices: IAtlasOwnTileChoices;
    /// <summary>Einträge der Verbindungen; der erste ist der Tracker des Projekts.</summary>
    FConnections: TArray<TAtlasIssueQueryConnection>;
    FNamed: TArray<TAtlasIssueQueryRef>;
    FSaved: TArray<TAtlasIssueQueryRef>;
    FConnection: string;
    /// <summary>Gewählte Abfrage; ohne Name keine.</summary>
    FCurrent: TAtlasIssueQueryRef;
    FLoading: Boolean;
    FPreviewText: string;
    FOnChange: TProc;
    /// <summary>Verbindungen neu lesen; die gewählte ist immer dabei.</summary>
    procedure ReadConnections;
    /// <summary>Index der gewählten Abfrage in AQueries; -1, wenn sie fehlt.</summary>
    function IndexIn(const AQueries: TArray<TAtlasIssueQueryRef>): Integer;
    /// <summary>Benannte, dann gespeicherte Abfragen; die gewählte zuletzt, wenn sie sonst fehlt.</summary>
    function Entries: TArray<TAtlasIssueQueryRef>;
    /// <summary>Antwort des Trackers: gespeicherte Suchen der Verbindung.</summary>
    procedure TakeSaved(const AQueries: TArray<TAtlasIssueQueryRef>);
    /// <summary>Zur Verbindung AConnection wechseln, ihre Abfragen lesen und die gespeicherten Suchen holen.
    /// </summary>
    procedure Connect(const AConnection: string);
    /// <summary>Gewählte Abfrage einmal ausführen; ohne Abfrage oder Tracker bleibt die Vorschau leer.</summary>
    procedure LoadPreview;
    /// <summary>Vorschau AText zeigen und melden.</summary>
    procedure TakePreview(const AText: string);
    /// <summary>Ruft OnChange.</summary>
    procedure Notify;
  public
    /// <summary>Auswahl mit den Angaben von ATile; Anfragen laufen erst nach Start.</summary>
    constructor Create(const AChoices: IAtlasOwnTileChoices; const ATile: TAtlasOwnTile);
    destructor Destroy; override;
    /// <summary>Gespeicherte Suchen holen und die Vorschau laden.</summary>
    procedure Start;
    /// <summary>Einträge der Verbindungen.</summary>
    function ConnectionCaptions: TArray<string>;
    /// <summary>Gewählte Verbindung.</summary>
    function ConnectionIndex: Integer;
    /// <summary>Verbindung AIndex wählen.</summary>
    procedure SelectConnection(AIndex: Integer);
    /// <summary>Einträge der Abfragen.</summary>
    function QueryCaptions: TArray<string>;
    /// <summary>Gewählte Abfrage, -1 ohne.</summary>
    function QueryIndex: Integer;
    /// <summary>Abfrage AIndex wählen; gilt sie nur für eine Verbindung, ist danach auch diese gewählt.</summary>
    procedure SelectQuery(AIndex: Integer);
    /// <summary>Hinweis unter der Abfrage: woher die Einträge kommen, dass noch geladen wird oder dass es keinen
    /// Tracker gibt.</summary>
    function Hint: string;
    /// <summary>Gewählte Verbindung und Abfrage nach ATile schreiben.</summary>
    procedure ApplyTo(var ATile: TAtlasOwnTile);
    /// <summary>Zeile „Vorschau“; '' ohne Abfrage.</summary>
    property PreviewText: string read FPreviewText;
    /// <summary>Eine Antwort ist da: Listen, Hinweis und Vorschau neu zeigen.</summary>
    property OnChange: TProc read FOnChange write FOnChange;
  end;

implementation

uses
  System.Math,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileTexts,
  Atlas.Plugin.Calls.Optional;

{ TAtlasOwnTileQueryChoice }

constructor TAtlasOwnTileQueryChoice.Create(const AChoices: IAtlasOwnTileChoices; const ATile: TAtlasOwnTile);
begin
  inherited Create;
  FChoices := AChoices;
  FConnection := ATile.Connection;
  FCurrent := Default(TAtlasIssueQueryRef);
  FCurrent.Name := ATile.Query;
  FCurrent.Connection := ATile.Connection;
  if ATile.SavedId <> '' then
  begin
    FCurrent.Kind := TAtlasIssueQueryKind.Saved;
    FCurrent.Id := ATile.SavedId;
  end;
  ReadConnections;
  FNamed := FChoices.Queries(FConnection);
end;

destructor TAtlasOwnTileQueryChoice.Destroy;
begin
  FOnChange := nil;
  if FChoices <> nil then
  begin
    FChoices.Forget;
  end;
  inherited Destroy;
end;

procedure TAtlasOwnTileQueryChoice.ReadConnections;
var
  mConnection: TAtlasIssueQueryConnection;
begin
  FConnections := nil;
  SetLength(FConnections, 1);
  FConnections := FConnections + FChoices.Connections;
  if ConnectionIndex < 0 then
  begin
    mConnection := Default(TAtlasIssueQueryConnection);
    mConnection.Name := FConnection;
    FConnections := FConnections + [mConnection];
  end;
end;

procedure TAtlasOwnTileQueryChoice.Start;
begin
  Connect(FConnection);
  LoadPreview;
end;

procedure TAtlasOwnTileQueryChoice.Connect(const AConnection: string);
begin
  // Antworten der bisherigen Verbindung gelten nicht mehr.
  FChoices.Forget;
  FConnection := AConnection;
  ReadConnections;
  FNamed := FChoices.Queries(AConnection);
  FSaved := nil;
  FLoading := FChoices.LoadSaved(AConnection,
    procedure(const AQueries: TArray<TAtlasIssueQueryRef>)
    begin
      TakeSaved(AQueries);
    end);
end;

procedure TAtlasOwnTileQueryChoice.TakeSaved(const AQueries: TArray<TAtlasIssueQueryRef>);
var
  mIndex: Integer;
begin
  FLoading := False;
  FSaved := AQueries;
  mIndex := IndexIn(FSaved);
  if mIndex >= 0 then
  begin
    // Umbenannte Suche: Die Kennung bleibt, der Name kommt vom Tracker.
    FCurrent := FSaved[mIndex];
  end;
  Notify;
end;

procedure TAtlasOwnTileQueryChoice.LoadPreview;
var
  mTile: TAtlasOwnTile;
begin
  FPreviewText := '';
  if (FCurrent.Name <> '') and FChoices.TrackerAvailable then
  begin
    FPreviewText := TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.PreviewLoading);
    mTile := Default(TAtlasOwnTile);
    mTile.Rows := 1;
    ApplyTo(mTile);
    FChoices.Preview(mTile,
      procedure(const AResult: TAtlasIssueQueryResult)
      begin
        TakePreview(TAtlasOwnTileEditTexts.Preview(AResult));
      end);
  end;
end;

procedure TAtlasOwnTileQueryChoice.TakePreview(const AText: string);
begin
  FPreviewText := AText;
  Notify;
end;

procedure TAtlasOwnTileQueryChoice.Notify;
begin
  TAtlasCalls.Call(FOnChange);
end;

function TAtlasOwnTileQueryChoice.ConnectionCaptions: TArray<string>;
var
  mConnection: TAtlasIssueQueryConnection;
begin
  Result := nil;
  for mConnection in FConnections do
  begin
    Result := Result + [TAtlasOwnTileEditTexts.ConnectionCaption(mConnection)];
  end;
end;

function TAtlasOwnTileQueryChoice.ConnectionIndex: Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FConnections) do
  begin
    if (Result < 0) and SameText(FConnections[mIndex].Name, FConnection) then
    begin
      Result := mIndex;
    end;
  end;
end;

procedure TAtlasOwnTileQueryChoice.SelectConnection(AIndex: Integer);
begin
  if InRange(AIndex, 0, Integer(High(FConnections))) and (AIndex <> ConnectionIndex) then
  begin
    Connect(FConnections[AIndex].Name);
    if (FCurrent.Kind = TAtlasIssueQueryKind.Saved) or (IndexIn(FNamed) < 0) then
    begin
      FCurrent := Default(TAtlasIssueQueryRef);
    end;
    LoadPreview;
  end;
end;

function TAtlasOwnTileQueryChoice.IndexIn(const AQueries: TArray<TAtlasIssueQueryRef>): Integer;
var
  mIndex: Integer;
  mSame: Boolean;
begin
  Result := -1;
  for mIndex := 0 to High(AQueries) do
  begin
    if AQueries[mIndex].Kind = TAtlasIssueQueryKind.Saved then
    begin
      mSame := AQueries[mIndex].Id = FCurrent.Id;
    end
    else
    begin
      mSame := SameText(AQueries[mIndex].Name, FCurrent.Name);
    end;
    if (Result < 0) and mSame and (AQueries[mIndex].Kind = FCurrent.Kind) then
    begin
      Result := mIndex;
    end;
  end;
end;

function TAtlasOwnTileQueryChoice.Entries: TArray<TAtlasIssueQueryRef>;
begin
  Result := FNamed + FSaved;
  if (FCurrent.Name <> '') and (IndexIn(Result) < 0) then
  begin
    Result := Result + [FCurrent];
  end;
end;

function TAtlasOwnTileQueryChoice.QueryCaptions: TArray<string>;
var
  mQuery: TAtlasIssueQueryRef;
begin
  Result := nil;
  for mQuery in Entries do
  begin
    Result := Result + [TAtlasOwnTileEditTexts.QueryCaption(mQuery)];
  end;
end;

function TAtlasOwnTileQueryChoice.QueryIndex: Integer;
begin
  Result := -1;
  if FCurrent.Name <> '' then
  begin
    Result := IndexIn(Entries);
  end;
end;

procedure TAtlasOwnTileQueryChoice.SelectQuery(AIndex: Integer);
var
  mEntries: TArray<TAtlasIssueQueryRef>;
begin
  mEntries := Entries;
  if InRange(AIndex, 0, Integer(High(mEntries))) and (AIndex <> QueryIndex) then
  begin
    FCurrent := mEntries[AIndex];
    if (FConnection = '') and (FCurrent.Connection <> '') then
    begin
      Connect(FCurrent.Connection);
    end;
    LoadPreview;
  end;
end;

function TAtlasOwnTileQueryChoice.Hint: string;
begin
  if not FChoices.TrackerAvailable then
  begin
    Result := TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.NoTracker);
  end
  else if FLoading then
  begin
    Result := TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.QueryLoading);
  end
  else
  begin
    Result := TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.QueryHint);
  end;
end;

procedure TAtlasOwnTileQueryChoice.ApplyTo(var ATile: TAtlasOwnTile);
begin
  ATile.Connection := FConnection;
  ATile.Query := FCurrent.Name;
  ATile.SavedId := FCurrent.Id;
end;

end.
