/// <summary>Eine eigene Kachel im Kachel-Vertrag der Willkommensseite und als Quelle ihrer Ansichten.</summary>
/// <remarks>
/// Eigene Kacheln (#3807) sind für die Seite Kacheln wie die anderer Module (IAtlasWelcomeTile); ihre Ansichten lesen
/// sie über IAtlasOwnTileSource. Was die Kachel nicht selbst weiß, fragt sie die Verwaltung (TAtlasOwnTileOwner,
/// Umsetzung in Atlas.IDE.Welcome.Shell.OwnTiles). Nach Cut ist sie leer und wirkungslos. Alles im
/// Hauptthread.</remarks>
unit Atlas.IDE.Welcome.Adapters.OwnTiles;

interface

uses
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.Plugin.OwnTiles.Contract;

type
  /// <summary>Verwaltung aus Sicht einer Kachel; die Shell leitet ab.</summary>
  TAtlasOwnTileOwner = class
  public
    /// <summary>Kurze Beschreibung der Kachel ATile für „Bereich hinzufügen“.</summary>
    function DescriptionOf(const ATile: TAtlasOwnTile): string; virtual; abstract;
    /// <summary>Neue Ansicht der Kachel ASource auf der Seite AHost; nil, wenn keine möglich ist.</summary>
    function NewView(const ASource: IAtlasOwnTileSource; const AHost: IAtlasWelcomeTileHost):
      IAtlasWelcomeTileView; virtual; abstract;
    /// <summary>Stand der Abfrage der Kachel AId.</summary>
    function HitsOf(const AId: string): TAtlasOwnTileHits; virtual; abstract;
    /// <summary>Zahlen des aktiven Projekts, gezählt nur bei neuen Befunden.</summary>
    function CurrentNumbers: TAtlasOwnTileNumbers; virtual; abstract;
    /// <summary>Knöpfe der Kachel ATile, wie sie gezeigt werden.</summary>
    function ButtonsOf(const ATile: TAtlasOwnTile): TArray<TAtlasOwnTileButtonInfo>; virtual; abstract;
    /// <summary>Jetzt (UTC).</summary>
    function NowUtc: TDateTime; virtual; abstract;
    /// <summary>Adresse des Issues AKey im Tracker; '' ohne Tracker.</summary>
    function IssueUrl(const AKey: string): string; virtual; abstract;
    /// <summary>Gibt es „Bearbeiten …“?</summary>
    function CanEdit: Boolean; virtual; abstract;
    /// <summary>„Bearbeiten …“ der Kachel AId, nach dem laufenden Ereignis.</summary>
    procedure EditTile(const AId: string); virtual; abstract;
    /// <summary>„Aktualisieren“ der Kachel AId, nach dem laufenden Ereignis.</summary>
    procedure RefreshTile(const AId: string); virtual; abstract;
    /// <summary>Vorschau des Treffers AKey der Kachel AId, nach dem laufenden Ereignis.</summary>
    procedure OpenIssueLater(const AId, AKey: string); virtual; abstract;
    /// <summary>Knopf ALink nach dem laufenden Ereignis ausführen, wenn es sein Ziel dann gibt.</summary>
    procedure PressLater(const ALink: TAtlasOwnTileLink); virtual; abstract;
    /// <summary>Kästchen ATask der Notiz AId nach dem laufenden Ereignis umschalten, wenn ihr Text noch AText
    /// ist.</summary>
    procedure ToggleLater(const AId: string; ATask: Integer; const AText: string); virtual; abstract;
    /// <summary>Eine Ansicht ist dazugekommen.</summary>
    procedure ViewAdded; virtual; abstract;
    /// <summary>Eine Ansicht ist fort.</summary>
    procedure ViewRemoved; virtual; abstract;
  end;

  /// <summary>Eine eigene Kachel für die Seite und für ihre Ansichten. Nach Cut leer und wirkungslos.</summary>
  TAtlasIdeOwnTile = class(TInterfacedObject, IAtlasWelcomeTile, IAtlasOwnTileSource)
  private type
    /// <summary>Eine hängende Ansicht.</summary>
    TView = record
      /// <summary>Nummer für ViewGone.</summary>
      Id: Integer;
      /// <summary>Ist sie zu sehen?</summary>
      Visible: TAtlasOwnTileVisible;
    end;
  private
    FOwner: TAtlasOwnTileOwner;
    FId: string;
    FTile: TAtlasOwnTile;
    FTitle: string;
    FShown: Boolean;
    FOrder: Integer;
    FStamp: string;
    FViews: TArray<TView>;
    FLastView: Integer;
    /// <summary>Hängt die Ansicht AView? Stelle in FViews, sonst -1.</summary>
    function IndexOfView(AView: Integer): Integer;
  public
    /// <summary>Kachel AId der Verwaltung AOwner.</summary>
    constructor Create(AOwner: TAtlasOwnTileOwner; const AId: string);
    /// <summary>Verwaltung vergessen; danach erreicht die Kachel nichts mehr.</summary>
    procedure Cut;
    /// <summary>Hängt eine Ansicht an der Seite?</summary>
    function HasViews: Boolean;
    /// <summary>Ist eine Ansicht zu sehen?</summary>
    function IsVisible: Boolean;
    /// <summary>Kennung auf der Seite.</summary>
    property Id: string read FId;
    /// <summary>Die Kachel, wie sie in den Einstellungen steht.</summary>
    property Content: TAtlasOwnTile read FTile write FTile;
    /// <summary>Titel auf der Seite.</summary>
    property Title: string read FTitle write FTitle;
    /// <summary>Ist die Kachel eingeblendet?</summary>
    property Shown: Boolean read FShown write FShown;
    /// <summary>Platz in der Reihenfolge der Bereiche.</summary>
    property Order: Integer read FOrder write FOrder;
    /// <summary>Was die Kachel zuletzt zeigte, als Vergleichstext der Verwaltung.</summary>
    property Stamp: string read FStamp write FStamp;
    { IAtlasWelcomeTile }
    /// <inheritdoc/>
    function Info: TAtlasWelcomeTileInfo;
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    function CreateView(const AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView;
    { IAtlasOwnTileSource }
    /// <inheritdoc/>
    function Tile: TAtlasOwnTile;
    /// <inheritdoc/>
    function Hits: TAtlasOwnTileHits;
    /// <inheritdoc/>
    function Numbers: TAtlasOwnTileNumbers;
    /// <inheritdoc/>
    function Buttons: TArray<TAtlasOwnTileButtonInfo>;
    /// <inheritdoc/>
    function NowUtc: TDateTime;
    /// <inheritdoc/>
    function CanEdit: Boolean;
    /// <inheritdoc/>
    procedure Edit;
    /// <inheritdoc/>
    procedure Refresh;
    /// <inheritdoc/>
    procedure OpenIssue(const AKey: string);
    /// <inheritdoc/>
    procedure PressButton(AIndex: Integer);
    /// <inheritdoc/>
    function IssueUrl(const AKey: string): string;
    /// <inheritdoc/>
    procedure OpenWeb(const AUrl: string);
    /// <inheritdoc/>
    procedure ToggleTask(ATask: Integer; const AText: string);
    /// <inheritdoc/>
    function ViewPlaced(const AVisible: TAtlasOwnTileVisible): Integer;
    /// <inheritdoc/>
    procedure ViewGone(AView: Integer);
  end;

implementation

{ TAtlasIdeOwnTile }

constructor TAtlasIdeOwnTile.Create(AOwner: TAtlasOwnTileOwner; const AId: string);
begin
  inherited Create;
  FOwner := AOwner;
  FId := AId;
end;

procedure TAtlasIdeOwnTile.Cut;
begin
  FOwner := nil;
  FShown := False;
  FViews := nil;
end;

function TAtlasIdeOwnTile.IndexOfView(AView: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FViews) do
  begin
    if FViews[mIndex].Id = AView then
    begin
      Result := mIndex;
    end;
  end;
end;

function TAtlasIdeOwnTile.HasViews: Boolean;
begin
  Result := FViews <> nil;
end;

function TAtlasIdeOwnTile.IsVisible: Boolean;
var
  mView: TView;
begin
  Result := False;
  for mView in FViews do
  begin
    Result := Result or (Assigned(mView.Visible) and mView.Visible());
  end;
end;

function TAtlasIdeOwnTile.Info: TAtlasWelcomeTileInfo;
begin
  Result := Default(TAtlasWelcomeTileInfo);
  Result.Id := FId;
  Result.Title := FTitle;
  Result.Order := FOrder;
  if FOwner <> nil then
  begin
    Result.Description := FOwner.DescriptionOf(FTile);
  end;
end;

function TAtlasIdeOwnTile.Enabled: Boolean;
begin
  Result := FShown;
end;

function TAtlasIdeOwnTile.CreateView(const AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView;
begin
  Result := nil;
  if FOwner <> nil then
  begin
    Result := FOwner.NewView(Self, AHost);
  end;
end;

function TAtlasIdeOwnTile.Tile: TAtlasOwnTile;
begin
  Result := FTile;
end;

function TAtlasIdeOwnTile.Hits: TAtlasOwnTileHits;
begin
  Result := Default(TAtlasOwnTileHits);
  if FOwner <> nil then
  begin
    Result := FOwner.HitsOf(FId);
  end;
end;

function TAtlasIdeOwnTile.Numbers: TAtlasOwnTileNumbers;
begin
  Result := Default(TAtlasOwnTileNumbers);
  if FOwner <> nil then
  begin
    Result := FOwner.CurrentNumbers;
  end;
end;

function TAtlasIdeOwnTile.Buttons: TArray<TAtlasOwnTileButtonInfo>;
begin
  Result := nil;
  if FOwner <> nil then
  begin
    Result := FOwner.ButtonsOf(FTile);
  end;
end;

function TAtlasIdeOwnTile.NowUtc: TDateTime;
begin
  Result := 0;
  if FOwner <> nil then
  begin
    Result := FOwner.NowUtc;
  end;
end;

function TAtlasIdeOwnTile.CanEdit: Boolean;
begin
  Result := (FOwner <> nil) and FOwner.CanEdit;
end;

procedure TAtlasIdeOwnTile.Edit;
begin
  if FOwner <> nil then
  begin
    FOwner.EditTile(FId);
  end;
end;

procedure TAtlasIdeOwnTile.Refresh;
begin
  if FOwner <> nil then
  begin
    FOwner.RefreshTile(FId);
  end;
end;

procedure TAtlasIdeOwnTile.OpenIssue(const AKey: string);
begin
  if FOwner <> nil then
  begin
    FOwner.OpenIssueLater(FId, AKey);
  end;
end;

procedure TAtlasIdeOwnTile.PressButton(AIndex: Integer);
begin
  if (FOwner = nil) or (AIndex < 0) or (AIndex > High(FTile.Links)) then
  begin
    Exit;
  end;
  // Den Knopf merken, nicht seine Stelle: Bis er wirkt, kann sich die Reihe geändert haben.
  FOwner.PressLater(FTile.Links[AIndex]);
end;

function TAtlasIdeOwnTile.IssueUrl(const AKey: string): string;
begin
  Result := '';
  if FOwner <> nil then
  begin
    Result := FOwner.IssueUrl(AKey);
  end;
end;

procedure TAtlasIdeOwnTile.OpenWeb(const AUrl: string);
begin
  if FOwner <> nil then
  begin
    FOwner.PressLater(TAtlasOwnTileLink.Create(TAtlasOwnTileLinkKind.Url, '', AUrl));
  end;
end;

procedure TAtlasIdeOwnTile.ToggleTask(ATask: Integer; const AText: string);
begin
  if FOwner <> nil then
  begin
    FOwner.ToggleLater(FId, ATask, AText);
  end;
end;

function TAtlasIdeOwnTile.ViewPlaced(const AVisible: TAtlasOwnTileVisible): Integer;
var
  mView: TView;
begin
  Result := 0;
  if FOwner = nil then
  begin
    Exit;
  end;
  Inc(FLastView);
  mView.Id := FLastView;
  mView.Visible := AVisible;
  SetLength(FViews, Length(FViews) + 1);
  FViews[High(FViews)] := mView;
  FOwner.ViewAdded;
  Result := FLastView;
end;

procedure TAtlasIdeOwnTile.ViewGone(AView: Integer);
var
  mIndex: Integer;
begin
  mIndex := IndexOfView(AView);
  if mIndex < 0 then
  begin
    Exit;
  end;
  Delete(FViews, mIndex, 1);
  if FOwner <> nil then
  begin
    FOwner.ViewRemoved;
  end;
end;

end.
