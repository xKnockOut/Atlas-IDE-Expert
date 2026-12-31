/// <summary>Was Kacheln anderer Module von der Willkommensseite bekommen: Rahmen, Tafel und Projekte.</summary>
/// <remarks>
/// Verträge aus Atlas.IDE.Base.Foundation.WelcomeTiles (#1455). Die Umsetzungen halten nur Methodenreferenzen; die
/// Seite (Atlas.IDE.Welcome.Shell.Tiles) kappt sie mit Cut, bevor sie selbst geht. Ein Modul, das eine davon noch
/// hält, erreicht danach nichts mehr (Modulregel 3). Alles im Hauptthread.</remarks>
unit Atlas.IDE.Welcome.Adapters.Tiles;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.WelcomeTiles;

type
  /// <summary>Projekte des Bereichs „Projekte“; ohne Bereich (nil) leer.</summary>
  TAtlasWelcomeProjectsQuery = reference to function: TArray<TAtlasWelcomeProject>;

  /// <summary>Was IAtlasWelcomeProjects über den Bereich „Projekte“ erreicht; jedes Feld darf fehlen.</summary>
  TAtlasWelcomeProjectsAccess = record
    /// <summary>Gezeigte Projekte.</summary>
    Projects: TAtlasWelcomeProjectsQuery;
    /// <summary>Gewähltes Projekt.</summary>
    Selected: TFunc<string>;
    /// <summary>Öffnet ein Projekt.</summary>
    Open: TProc<string>;
    /// <summary>Fragt ein Projekt neu ab.</summary>
    Refresh: TProc<string>;
  end;

  /// <summary>Rahmen einer Kachel für ihre Ansicht; nach Cut wirkungslos.</summary>
  TAtlasWelcomeTileHost = class(TInterfacedObject, IAtlasWelcomeTileHost)
  private
    FHeightChanged: TProc;
  public
    /// <summary>AHeightChanged: Die Ansicht braucht eine andere Höhe.</summary>
    constructor Create(const AHeightChanged: TProc);
    /// <summary>Rahmen vergessen.</summary>
    procedure Cut;
    /// <inheritdoc/>
    procedure HeightChanged;
  end;

  /// <summary>Tafel für Meldungen der Kacheln; nach Cut wirkungslos.</summary>
  TAtlasWelcomeTileBoard = class(TInterfacedObject, IAtlasWelcomeBoard)
  private
    FContentChanged: TProc<string>;
    FInfoChanged: TProc<string>;
  public
    /// <summary>AContentChanged: Inhalt der Kachel geändert; AInfoChanged: Titel, Schalter oder Platz.</summary>
    constructor Create(const AContentChanged, AInfoChanged: TProc<string>);
    /// <summary>Tafel vergessen.</summary>
    procedure Cut;
    /// <inheritdoc/>
    procedure TileChanged(const AId: string);
    /// <inheritdoc/>
    procedure TileInfoChanged(const AId: string);
  end;

  /// <summary>Projekte des Bereichs „Projekte“ für die Kacheln; nach Cut leer und wirkungslos.</summary>
  TAtlasWelcomeProjectsLink = class(TInterfacedObject, IAtlasWelcomeProjects)
  private
    FAccess: TAtlasWelcomeProjectsAccess;
  public
    /// <summary>Projekte über AAccess.</summary>
    constructor Create(const AAccess: TAtlasWelcomeProjectsAccess);
    /// <summary>Bereich vergessen.</summary>
    procedure Cut;
    /// <inheritdoc/>
    function Projects: TArray<TAtlasWelcomeProject>;
    /// <inheritdoc/>
    function Selected: string;
    /// <inheritdoc/>
    procedure Open(const AProject: string);
    /// <inheritdoc/>
    procedure Refresh(const AProject: string);
  end;

implementation

{ TAtlasWelcomeTileHost }

constructor TAtlasWelcomeTileHost.Create(const AHeightChanged: TProc);
begin
  inherited Create;
  FHeightChanged := AHeightChanged;
end;

procedure TAtlasWelcomeTileHost.Cut;
begin
  FHeightChanged := nil;
end;

procedure TAtlasWelcomeTileHost.HeightChanged;
begin
  if Assigned(FHeightChanged) then
  begin
    FHeightChanged();
  end;
end;

{ TAtlasWelcomeTileBoard }

constructor TAtlasWelcomeTileBoard.Create(const AContentChanged, AInfoChanged: TProc<string>);
begin
  inherited Create;
  FContentChanged := AContentChanged;
  FInfoChanged := AInfoChanged;
end;

procedure TAtlasWelcomeTileBoard.Cut;
begin
  FContentChanged := nil;
  FInfoChanged := nil;
end;

procedure TAtlasWelcomeTileBoard.TileChanged(const AId: string);
begin
  if Assigned(FContentChanged) then
  begin
    FContentChanged(AId);
  end;
end;

procedure TAtlasWelcomeTileBoard.TileInfoChanged(const AId: string);
begin
  if Assigned(FInfoChanged) then
  begin
    FInfoChanged(AId);
  end;
end;

{ TAtlasWelcomeProjectsLink }

constructor TAtlasWelcomeProjectsLink.Create(const AAccess: TAtlasWelcomeProjectsAccess);
begin
  inherited Create;
  FAccess := AAccess;
end;

procedure TAtlasWelcomeProjectsLink.Cut;
begin
  FAccess := Default(TAtlasWelcomeProjectsAccess);
end;

function TAtlasWelcomeProjectsLink.Projects: TArray<TAtlasWelcomeProject>;
begin
  Result := nil;
  if Assigned(FAccess.Projects) then
  begin
    Result := FAccess.Projects();
  end;
end;

function TAtlasWelcomeProjectsLink.Selected: string;
begin
  Result := '';
  if Assigned(FAccess.Selected) then
  begin
    Result := FAccess.Selected();
  end;
end;

procedure TAtlasWelcomeProjectsLink.Open(const AProject: string);
begin
  if Assigned(FAccess.Open) then
  begin
    FAccess.Open(AProject);
  end;
end;

procedure TAtlasWelcomeProjectsLink.Refresh(const AProject: string);
begin
  if Assigned(FAccess.Refresh) then
  begin
    FAccess.Refresh(AProject);
  end;
end;

end.
