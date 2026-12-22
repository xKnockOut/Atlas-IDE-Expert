/// <summary>Kachel „Versionen“ der Willkommensseite: die nächsten Versionen aus dem Tracker mit ihrem Stand.</summary>
/// <remarks>
/// Zeigt höchstens fünf Versionen, darunter „+ n weitere Versionen“, die Befehle und bei Bedarf den Stand. Gezeichnet
/// und bedient wird alles in TAtlasTrackerVersionRowsView; die Kachel holt den Stand, rechnet die Höhe und meldet sie
/// der Seite.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.VersionsTile;

interface

uses
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Hosting.TileView,
  Atlas.IDE.Tracker.Issues.Hosting.VersionRows;

type
  /// <summary>Kachel „Versionen“.</summary>
  TAtlasTrackerVersionsTileView = class(TAtlasTrackerTileView)
  public const
    /// <summary>So viele Versionen zeigt die Kachel; die übrigen zählt die Restzeile.</summary>
    cMaxRows = 5;
  private
    FRows: TAtlasTrackerVersionRowsView;
    /// <summary>Zuletzt genannte Höhe des Inhalts.</summary>
    FBodyHeight: Integer;
    /// <summary>Quelle der Zeilen.</summary>
    function GetSource: IAtlasTrackerVersionsSource;
    /// <summary>Neue Quelle AValue zeigen; nil leert die Kachel.</summary>
    procedure SetSource(const AValue: IAtlasTrackerVersionsSource);
    /// <summary>Höhe neu bestimmen und eine Änderung der Seite melden.</summary>
    procedure Remeasure;
  protected
    procedure CreateWnd; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    function BodyHeight: Integer; override;
    procedure UpdateContent; override;
    /// <summary>Titel der Kachel: „Versionen“ bzw. „Meilensteine“.</summary>
    class function TitleText(AKind: TAtlasTrackerVersionKind): string; static;
    /// <summary>Quelle der Kachel.</summary>
    property Source: IAtlasTrackerVersionsSource read GetSource write SetSource;
    /// <summary>Fläche mit den Zeilen.</summary>
    property Rows: TAtlasTrackerVersionRowsView read FRows;
  end;

implementation

uses
  Vcl.Controls,
  Atlas.Vcl.Controls.Helpers;

{ TAtlasTrackerVersionsTileView }

constructor TAtlasTrackerVersionsTileView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FRows := TAtlasTrackerVersionRowsView.Create(Self);
  FRows.Align := alClient;
  FRows.Parent := Self;
end;

procedure TAtlasTrackerVersionsTileView.CreateWnd;
begin
  inherited CreateWnd;
  // Ab jetzt lässt sich Text messen: Die Befehle passen vielleicht doch nebeneinander.
  FRows.HandleNeeded;
  Remeasure;
end;

procedure TAtlasTrackerVersionsTileView.Resize;
begin
  inherited Resize;
  Remeasure;
end;

procedure TAtlasTrackerVersionsTileView.Remeasure;
begin
  // Der geerbte Konstruktor setzt schon die Größe, bevor es die Zeilen gibt.
  if FRows <> nil then
  begin
    TAtlasControls.Remeasure(FBodyHeight, FRows.HeightFor(ContentWidth),
      procedure
      begin
        HeightChanged;
      end);
  end;
end;

function TAtlasTrackerVersionsTileView.BodyHeight: Integer;
begin
  FBodyHeight := FRows.HeightFor(ContentWidth);
  Result := FBodyHeight;
end;

procedure TAtlasTrackerVersionsTileView.UpdateContent;
var
  mShown: TAtlasTrackerVersionsView;
begin
  mShown := Default(TAtlasTrackerVersionsView);
  if Source <> nil then
  begin
    mShown := Source.View;
  end;
  FRows.SetView(mShown, cMaxRows);
  inherited UpdateContent;
  if HasWindow then
  begin
    Remeasure;
  end;
end;

function TAtlasTrackerVersionsTileView.GetSource: IAtlasTrackerVersionsSource;
begin
  Result := FRows.Source;
end;

procedure TAtlasTrackerVersionsTileView.SetSource(const AValue: IAtlasTrackerVersionsSource);
begin
  FRows.Source := AValue;
  SourceChanged(AValue);
end;

class function TAtlasTrackerVersionsTileView.TitleText(AKind: TAtlasTrackerVersionKind): string;
begin
  Result := TAtlasTrackerVersionRowsView.TitleText(AKind);
end;

end.
