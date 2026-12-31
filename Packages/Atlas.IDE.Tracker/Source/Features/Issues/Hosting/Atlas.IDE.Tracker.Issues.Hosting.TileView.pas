/// <summary>Grundlage der Kacheln des Trackers auf der Willkommensseite (#1455).</summary>
/// <remarks>
/// Ein Panel, das die Seite in die Inhaltsfläche ihres Bereichsrahmens legt. Titelzeile, Griff und Spalte gehören der
/// Seite; die Kachel zeichnet nur ihren Inhalt, nennt ihre Höhe (BodyHeight) und meldet Änderungen der Höhe über
/// OnHeightChanged. Den Vertrag der Kachel (Atlas.IDE.Base.Foundation.WelcomeTiles) erfüllt
/// Atlas.IDE.Tracker.Adapters.Tiles, den ihrer Ansicht setzt Atlas.IDE.Tracker.Shell.Tiles auf diese Klasse um. Ohne
/// Fenster misst sie keinen Text und holt UpdateContent in CreateWnd nach.
/// Die Seite hängt die Kachel nur über ParentWindow ein (#3091), einen Parent hat sie nie. Breiten deshalb über
/// ContentWidth: ClientWidth fragt in Delphi das Fenster ab und legt ohne Fenster eins an, was ohne Parent mit „Element
/// … hat kein übergeordnetes Fenster“ scheitert.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.TileView;

interface

uses
  System.Classes,
  Vcl.Controls,
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.Plugin.Calls.Contract;

type
  /// <summary>Kachel ohne Rahmen; Nachfahren zeichnen den Inhalt und nennen seine Höhe.</summary>
  TAtlasTrackerTileView = class(TCustomPanel)
  public const
    /// <summary>Höhe ohne eigene Angabe (logische Pixel).</summary>
    cDefaultBodyHeight = 120;
  private
    FOnHeightChanged: TProc;
    FPendingUpdate: Boolean;
  protected
    procedure CreateWnd; override;
    /// <summary>Der Inhalt braucht eine andere Höhe: meldet OnHeightChanged.</summary>
    procedure HeightChanged;
    /// <summary>Neue Quelle ASource: Inhalt neu (UpdateContent), dann ASource.Shown, wenn gesetzt.</summary>
    procedure SourceChanged(const ASource: IAtlasShownSource);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Hängt die Ansicht an einem Fenster? Vorher kein Messen von Text („kein übergeordnetes Fenster“);
    /// ohne Fenster holt CreateWnd das UpdateContent nach.</summary>
    function HasWindow: Boolean;
    /// <summary>Breite des Inhalts: mit Fenster ClientWidth, sonst Width (die Kachel hat keinen Rand). Nie
    /// ClientWidth ohne Fenster: Das legt in Delphi eins an und scheitert ohne Parent.</summary>
    function ContentWidth: Integer;
    /// <summary>Höhe des Inhalts in Pixeln bei der aktuellen Skalierung.</summary>
    function BodyHeight: Integer; virtual;
    /// <summary>Inhalt neu lesen und zeichnen.</summary>
    procedure UpdateContent; virtual;
    /// <summary>Die Seite ordnet daraufhin die Spalten neu; nil in Tests.</summary>
    property OnHeightChanged: TProc read FOnHeightChanged write FOnHeightChanged;
  end;

implementation

uses
  Atlas.Plugin.Calls.Optional,
  Atlas.Vcl.Controls.Helpers;

{ TAtlasTrackerTileView }

constructor TAtlasTrackerTileView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ShowCaption := False;
  ParentBackground := True;
end;

procedure TAtlasTrackerTileView.CreateWnd;
begin
  inherited CreateWnd;
  if FPendingUpdate then
  begin
    FPendingUpdate := False;
    UpdateContent;
  end;
end;

procedure TAtlasTrackerTileView.HeightChanged;
begin
  TAtlasCalls.Call(FOnHeightChanged);
end;

function TAtlasTrackerTileView.HasWindow: Boolean;
begin
  Result := TAtlasControls.WindowOrPending(Self, FPendingUpdate);
end;

function TAtlasTrackerTileView.ContentWidth: Integer;
begin
  if HandleAllocated then
  begin
    Result := ClientWidth;
  end
  else
  begin
    Result := Width;
  end;
end;

function TAtlasTrackerTileView.BodyHeight: Integer;
begin
  Result := cDefaultBodyHeight;
end;

procedure TAtlasTrackerTileView.UpdateContent;
begin
  Invalidate;
end;

procedure TAtlasTrackerTileView.SourceChanged(const ASource: IAtlasShownSource);
begin
  TAtlasCalls.ShowSource(ASource, UpdateContent);
end;

end.
