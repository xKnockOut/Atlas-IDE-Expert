/// <summary>Was andere von den eigenen Kacheln halten: Kontextmenü der Tafel und Meldungen der
/// Zusammenfassungen.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807). Die Tafel und die Registry von Base halten diese Verbindung, nie die
/// Verwaltung selbst (Atlas.IDE.Welcome.Shell.OwnTiles): Nach Cut ist sie leer und wirkungslos (Modulregel 3).
/// </remarks>
unit Atlas.IDE.Welcome.Adapters.OwnTiles.Link;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Projects,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates;

type
  /// <summary>Was die Verbindung an der Verwaltung ruft; alle Felder sind gesetzt.</summary>
  TAtlasOwnTileMenuHooks = record
    /// <summary>Befehle der Kachel für das Kontextmenü.</summary>
    ActionsOf: TFunc<string, TAtlasOwnTileActions>;
    /// <summary>„Bearbeiten …“ der Kachel.</summary>
    EditTile: TProc<string>;
    /// <summary>„Aktualisieren“ der Kachel.</summary>
    RefreshTile: TProc<string>;
    /// <summary>Tests oder TODOs eines Projekts sind neu.</summary>
    NumbersChanged: TProc;
  end;

  /// <summary>Verbindung zur Verwaltung; nach Cut wirkungslos.</summary>
  TAtlasOwnTileMenuLink = class(TInterfacedObject, IAtlasOwnTileMenu, IAtlasProjectSummaryListener)
  private
    FHooks: TAtlasOwnTileMenuHooks;
    FCut: Boolean;
  public
    /// <summary>Verbindung über AHooks.</summary>
    constructor Create(const AHooks: TAtlasOwnTileMenuHooks);
    /// <summary>Verwaltung vergessen.</summary>
    procedure Cut;
    { IAtlasOwnTileMenu }
    /// <inheritdoc/>
    function ActionsOf(const AId: string): TAtlasOwnTileActions;
    /// <inheritdoc/>
    procedure EditTile(const AId: string);
    /// <inheritdoc/>
    procedure RefreshTile(const AId: string);
    { IAtlasProjectSummaryListener }
    /// <inheritdoc/>
    procedure SummaryChanged(const AProject: string);
  end;

implementation

{ TAtlasOwnTileMenuLink }

constructor TAtlasOwnTileMenuLink.Create(const AHooks: TAtlasOwnTileMenuHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

procedure TAtlasOwnTileMenuLink.Cut;
begin
  FCut := True;
  FHooks := Default(TAtlasOwnTileMenuHooks);
end;

function TAtlasOwnTileMenuLink.ActionsOf(const AId: string): TAtlasOwnTileActions;
begin
  Result := [];
  if not FCut then
  begin
    Result := FHooks.ActionsOf(AId);
  end;
end;

procedure TAtlasOwnTileMenuLink.EditTile(const AId: string);
begin
  if not FCut then
  begin
    FHooks.EditTile(AId);
  end;
end;

procedure TAtlasOwnTileMenuLink.RefreshTile(const AId: string);
begin
  if not FCut then
  begin
    FHooks.RefreshTile(AId);
  end;
end;

procedure TAtlasOwnTileMenuLink.SummaryChanged(const AProject: string);
begin
  // Ohne Vergleich mit AProject: Auch die Gruppe und das Testprojekt zählen mit, gezählt wird erst bei Bedarf.
  if not FCut then
  begin
    FHooks.NumbersChanged();
  end;
end;

end.
