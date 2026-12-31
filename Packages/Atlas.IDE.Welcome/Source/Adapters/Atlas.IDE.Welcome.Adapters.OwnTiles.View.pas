/// <summary>Ansicht einer eigenen Kachel im Kachel-Vertrag der Willkommensseite.</summary>
/// <remarks>
/// Eigene Kacheln (#3807) erscheinen auf der Seite wie die anderer Module (IAtlasWelcomeTileView). Das Steuerelement
/// kommt vom Feature und kennt nur den eigenen Vertrag (IAtlasOwnTileContent); hier trifft beides zusammen, dazu der
/// Zusatz der Titelzeile (IAtlasWelcomeTileExtras).</remarks>
unit Atlas.IDE.Welcome.Adapters.OwnTiles.View;

interface

uses
  System.Types,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates;

type
  /// <summary>Ansicht für die Seite; gibt das Steuerelement mit der letzten Referenz frei.</summary>
  TAtlasOwnTileViewLink = class(TInterfacedObject, IAtlasWelcomeTileView, IAtlasWelcomeTileExtras)
  private
    FContent: IAtlasOwnTileContent;
  public
    /// <summary>Ansicht mit dem Steuerelement AContent.</summary>
    constructor Create(const AContent: IAtlasOwnTileContent);
    { IAtlasWelcomeTileView }
    /// <inheritdoc/>
    procedure Place(AParent: THandle; const ABounds: TRect; APixelsPerInch: Integer);
    /// <inheritdoc/>
    function BodyHeight: Integer;
    /// <inheritdoc/>
    procedure UpdateContent;
    { IAtlasWelcomeTileExtras }
    /// <inheritdoc/>
    function TitleNote: string;
    /// <inheritdoc/>
    procedure SetTitleShown(AShown: Boolean);
  end;

implementation

{ TAtlasOwnTileViewLink }

constructor TAtlasOwnTileViewLink.Create(const AContent: IAtlasOwnTileContent);
begin
  inherited Create;
  FContent := AContent;
end;

procedure TAtlasOwnTileViewLink.Place(AParent: THandle; const ABounds: TRect; APixelsPerInch: Integer);
begin
  FContent.Place(AParent, ABounds, APixelsPerInch);
end;

function TAtlasOwnTileViewLink.BodyHeight: Integer;
begin
  Result := FContent.BodyHeight;
end;

procedure TAtlasOwnTileViewLink.UpdateContent;
begin
  FContent.UpdateContent;
end;

function TAtlasOwnTileViewLink.TitleNote: string;
begin
  Result := FContent.TitleNote;
end;

procedure TAtlasOwnTileViewLink.SetTitleShown(AShown: Boolean);
begin
  FContent.SetTitleShown(AShown);
end;

end.
