/// <summary>Verbindet die Ansicht einer Kachel des Trackers mit der Willkommensseite.</summary>
/// <remarks>
/// Rolle Adapters für IAtlasWelcomeTileView aus Atlas.IDE.Base.Foundation.WelcomeTiles: Größe, Schriftgrad und
/// IDE-Thema einer Kachel („Meine Issues“ #765, „Sprint“ #1277, „Versionen“, „Testergebnisse“ #763). Die Ansicht selbst
/// legt die Shell an und reicht sie mit ihrem Inhalt herein. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Adapters.TileView;

interface

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Atlas.IDE.Base.Foundation.WelcomeTiles;

type
  /// <summary>Inhalt einer Ansicht, von der Shell gesetzt; beide Felder sind Pflicht.</summary>
  TAtlasTrackerTileBody = record
    /// <summary>Höhe des Inhalts in Pixeln bei der aktuellen Skalierung.</summary>
    Height: TFunc<Integer>;
    /// <summary>Inhalt neu lesen und zeichnen.</summary>
    Update: TProc;
  end;

  /// <summary>Ansicht einer Kachel für die Seite; reicht an das Steuerelement weiter und gibt es mit der letzten
  /// Referenz frei.</summary>
  TAtlasTrackerTileViewLink = class(TInterfacedObject, IAtlasWelcomeTileView)
  private
    FView: TWinControl;
    FBody: TAtlasTrackerTileBody;
    /// <summary>Neues IDE-Thema auf die Kachel, solange sie an der Seite hängt.</summary>
    procedure ThemeChanged;
  public
    /// <summary>Übernimmt AView (gibt es frei) mit dem Inhalt ABody.</summary>
    constructor Create(AView: TWinControl; const ABody: TAtlasTrackerTileBody);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Place(AParent: THandle; const ABounds: TRect; APixelsPerInch: Integer);
    /// <inheritdoc/>
    function BodyHeight: Integer;
    /// <inheritdoc/>
    procedure UpdateContent;
  end;

implementation

uses
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.Vcl.Theme.Service;

{ TAtlasTrackerTileViewLink }

constructor TAtlasTrackerTileViewLink.Create(AView: TWinControl; const ABody: TAtlasTrackerTileBody);
begin
  inherited Create;
  FView := AView;
  FBody := ABody;
  TAtlasUiTheme.Subscribe(Self, ThemeChanged);
end;

destructor TAtlasTrackerTileViewLink.Destroy;
begin
  TAtlasUiTheme.Unsubscribe(Self);
  FBody := Default(TAtlasTrackerTileBody);
  FView.Free;
  inherited Destroy;
end;

procedure TAtlasTrackerTileViewLink.Place(AParent: THandle; const ABounds: TRect; APixelsPerInch: Integer);
begin
  if AParent = 0 then
  begin
    FView.Visible := False;
    FView.ParentWindow := 0;
    Exit;
  end;
  if (APixelsPerInch > 0) and (APixelsPerInch <> FView.CurrentPPI) then
  begin
    FView.ScaleForPPI(APixelsPerInch);
  end;
  if FView.ParentWindow <> AParent then
  begin
    FView.ParentWindow := AParent;
    // Ohne Parent (#3091) erbt die Kachel keinen StyleName und zeichnete im Systemstil: im dunklen Thema weiß
    // (Sprint, Meine Issues). Den Stil der IDE ausdrücklich an die Wurzel der Kachel setzen.
    TAtlasIdeDockWindow.ApplyIdeTheme(FView);
  end;
  FView.BoundsRect := ABounds;
  FView.Visible := True;
end;

procedure TAtlasTrackerTileViewLink.ThemeChanged;
begin
  if FView.ParentWindow <> 0 then
  begin
    TAtlasIdeDockWindow.ApplyIdeTheme(FView);
    FView.Invalidate;
  end;
end;

function TAtlasTrackerTileViewLink.BodyHeight: Integer;
begin
  Result := FBody.Height();
end;

procedure TAtlasTrackerTileViewLink.UpdateContent;
begin
  FBody.Update();
end;

end.
