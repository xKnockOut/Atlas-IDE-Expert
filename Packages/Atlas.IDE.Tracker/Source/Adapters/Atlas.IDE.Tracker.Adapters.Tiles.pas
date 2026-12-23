/// <summary>Kacheln des Trackers auf der Willkommensseite („Meine Issues“, „Sprint“, „Versionen“,
/// „Testergebnisse“) über ihre Teile.</summary>
/// <remarks>
/// Kacheln des Trackers auf der Willkommensseite (#1455), Rolle Adapters für
/// den Vertrag Atlas.IDE.Base.Foundation.WelcomeTiles: „Meine Issues“ (#765),
/// „Sprint“ (#1277), „Versionen“ und „Testergebnisse“ (#763). Die Shell stellt
/// sie über den Scope des Moduls bereit und reicht je Kachel Angaben, Schalter
/// und das Anlegen der Ansicht (Atlas.IDE.Tracker.Issues.Hosting.TileView)
/// herein; die Willkommensseite zeigt sie mit Titelzeile, Griff und Spalte. An
/// den Kennungen (atlas.issues, atlas.sprint, atlas.versions, atlas.tests)
/// hängen Platz und Sichtbarkeit in gespeicherten Layouts. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Adapters.Tiles;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.WelcomeTiles;

type
  /// <summary>Teile einer Kachel, von der Shell gesetzt.</summary>
  TAtlasTrackerTileParts = record
    /// <summary>Kennung, Titel, Reihenfolge, Spalte, Schalter.</summary>
    Info: TFunc<TAtlasWelcomeTileInfo>;
    /// <summary>Kachel an (Schalter der Willkommensseite, Steuerung läuft).</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Ansicht für die Seite; nil, solange die Kachel nichts zu zeigen hat.</summary>
    CreateView: TFunc<IAtlasWelcomeTileHost, IAtlasWelcomeTileView>;
  end;

  /// <summary>Kachel des Trackers über ihre Teile.</summary>
  TAtlasTrackerTile = class(TInterfacedObject, IAtlasWelcomeTile)
  private
    FParts: TAtlasTrackerTileParts;
  public
    /// <summary>Kachel aus den Teilen AParts.</summary>
    constructor Create(const AParts: TAtlasTrackerTileParts);
    /// <inheritdoc/>
    function Info: TAtlasWelcomeTileInfo;
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    function CreateView(const AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView;
  end;

implementation

{ TAtlasTrackerTile }

constructor TAtlasTrackerTile.Create(const AParts: TAtlasTrackerTileParts);
begin
  inherited Create;
  FParts := AParts;
end;

function TAtlasTrackerTile.Info: TAtlasWelcomeTileInfo;
begin
  Result := Default(TAtlasWelcomeTileInfo);
  if Assigned(FParts.Info) then
  begin
    Result := FParts.Info();
  end;
end;

function TAtlasTrackerTile.Enabled: Boolean;
begin
  Result := Assigned(FParts.Enabled) and FParts.Enabled();
end;

function TAtlasTrackerTile.CreateView(const AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView;
begin
  Result := nil;
  if Assigned(FParts.CreateView) then
  begin
    Result := FParts.CreateView(AHost);
  end;
end;

end.
