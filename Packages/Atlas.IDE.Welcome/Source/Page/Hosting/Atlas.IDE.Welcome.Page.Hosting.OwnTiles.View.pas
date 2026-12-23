/// <summary>Ansicht einer eigenen Kachel für die Willkommensseite: Inhalt je Art und Verbindung zur Seite.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807). TAtlasOwnTileView zeigt die Ansicht der Art und tauscht sie, wenn die
/// Kachel nach dem Bearbeiten eine andere hat; Rahmen und Kachel bleiben. TAtlasOwnTileViewLink erfüllt den Vertrag
/// der Seite (IAtlasWelcomeTileView) und dazu den Zusatz der Titelzeile (IAtlasWelcomeTileExtras).
/// Wie jede Kachel hängt die Ansicht nur über ParentWindow in der Seite (#3091), einen Parent hat sie nie: Das Thema
/// wird deshalb ausdrücklich angewendet, und ClientWidth ist ohne Fenster tabu. Solange sie hängt, weiß es die Quelle
/// (ViewPlaced, ViewGone); sie lädt nur für Ansichten, die zu sehen sind.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTiles.View;

interface

uses
  System.Classes,
  System.SysUtils,
  System.Types,
  Vcl.ExtCtrls,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Panel;

type
  /// <summary>Fläche einer eigenen Kachel mit der Ansicht ihrer Art.</summary>
  TAtlasOwnTileView = class(TCustomPanel)
  private
    FSource: IAtlasOwnTileSource;
    FPanel: TAtlasOwnTilePanel;
    FTitleShown: Boolean;
    FOnHeightChanged: TProc;
    /// <summary>Neue Ansicht der Art AClass an die Stelle der bisherigen; sie liest die Kachel gleich.</summary>
    procedure ReplacePanel(AClass: TAtlasOwnTilePanelClass);
    /// <summary>Setzt TitleShown, auch in der gezeigten Ansicht.</summary>
    procedure SetTitleShown(AValue: Boolean);
    /// <summary>Sagt der gezeigten Ansicht, ob sie nennen muss, was sonst nur im Titel steht.</summary>
    procedure ApplyTitle;
    /// <summary>Neue Höhe an die Seite.</summary>
    procedure PanelHeightChanged;
  public
    /// <summary>Leere Fläche in der Dialogschrift.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Kachel ASource zeigen; AOnHeightChanged meldet der Seite eine neue Höhe.</summary>
    procedure Connect(const ASource: IAtlasOwnTileSource; const AOnHeightChanged: TProc);
    /// <summary>Kachel neu lesen.</summary>
    procedure UpdateContent;
    /// <summary>Höhe des Inhalts in Pixeln.</summary>
    function BodyHeight: Integer;
    /// <summary>Zusatz der Titelzeile.</summary>
    function TitleNote: string;
    /// <summary>Ansicht der gezeigten Art; nil vor Connect.</summary>
    property Panel: TAtlasOwnTilePanel read FPanel;
    /// <summary>Zeigt der Rahmen den Titel der Kachel? Gilt ab dem nächsten UpdateContent.</summary>
    property TitleShown: Boolean read FTitleShown write SetTitleShown;
  end;

  /// <summary>Ansicht einer eigenen Kachel für die Seite; gibt die Fläche mit der letzten Referenz frei.</summary>
  TAtlasOwnTileViewLink = class(TInterfacedObject, IAtlasWelcomeTileView, IAtlasWelcomeTileExtras)
  private
    FSource: IAtlasOwnTileSource;
    FView: TAtlasOwnTileView;
    FPlaced: Integer;
    /// <summary>Neues IDE-Thema auf die Kachel, solange sie an der Seite hängt.</summary>
    procedure ThemeChanged;
    /// <summary>Der Quelle sagen, dass die Ansicht nicht mehr hängt.</summary>
    procedure Leave;
  public
    /// <summary>Ansicht der Kachel ASource auf der Seite AHost.</summary>
    constructor Create(const ASource: IAtlasOwnTileSource; const AHost: IAtlasWelcomeTileHost);
    /// <summary>Meldet die Ansicht ab und gibt sie frei.</summary>
    destructor Destroy; override;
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

uses
  Winapi.Windows,
  Vcl.Controls,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Links,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Note,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Numbers,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Query,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Vcl.Theme.Service;

const
  cPanels: array[TAtlasOwnTileKind] of TAtlasOwnTilePanelClass = (TAtlasOwnTileQueryPanel, TAtlasOwnTileNotePanel,
    TAtlasOwnTileLinksPanel, TAtlasOwnTileNumbersPanel);

/// <summary>Höhe an die Seite melden; eigene Routine, damit die Methodenreferenz nur AHost hält.</summary>
function HeightToHost(const AHost: IAtlasWelcomeTileHost): TProc;
var
  mHost: IAtlasWelcomeTileHost;
begin
  mHost := AHost;
  Result :=
    procedure
    begin
      if mHost <> nil then
      begin
        mHost.HeightChanged;
      end;
    end;
end;

/// <summary>Ist AView zu sehen (nicht hinter einem anderen Reiter, IDE nicht verkleinert)? Nur aufrufen, solange es
/// AView gibt.</summary>
function VisibleOf(AView: TWinControl): TAtlasOwnTileVisible;
begin
  Result :=
    function: Boolean
    begin
      Result := AView.HandleAllocated and IsWindowVisible(AView.Handle) and
        (not IsIconic(GetAncestor(AView.Handle, GA_ROOT)));
    end;
end;

{ TAtlasOwnTileView }

constructor TAtlasOwnTileView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTitleShown := True;
  BevelOuter := bvNone;
  ShowCaption := False;
  TAtlasUiTheme.AssignDialogFont(Font);
end;

procedure TAtlasOwnTileView.Connect(const ASource: IAtlasOwnTileSource; const AOnHeightChanged: TProc);
begin
  FSource := ASource;
  UpdateContent;
  // Erst jetzt: Die erste Höhe fragt die Seite ohnehin ab.
  FOnHeightChanged := AOnHeightChanged;
end;

procedure TAtlasOwnTileView.ReplacePanel(AClass: TAtlasOwnTilePanelClass);
begin
  FreeAndNil(FPanel);
  FPanel := AClass.Create(Self);
  FPanel.Align := alClient;
  FPanel.Parent := Self;
  if FPanel.CurrentPPI <> CurrentPPI then
  begin
    FPanel.ScaleForPPI(CurrentPPI);
  end;
  ApplyTitle;
  FPanel.OnHeightChanged := PanelHeightChanged;
  FPanel.Source := FSource;
end;

procedure TAtlasOwnTileView.SetTitleShown(AValue: Boolean);
begin
  FTitleShown := AValue;
  ApplyTitle;
end;

procedure TAtlasOwnTileView.ApplyTitle;
begin
  // Nur bei den Zahlen steht im Titel etwas, das im Inhalt fehlt: das Projekt.
  if FPanel is TAtlasOwnTileNumbersPanel then
  begin
    TAtlasOwnTileNumbersPanel(FPanel).NamesProject := not FTitleShown;
  end;
end;

procedure TAtlasOwnTileView.PanelHeightChanged;
begin
  TAtlasCalls.Call(FOnHeightChanged);
end;

procedure TAtlasOwnTileView.UpdateContent;
var
  mClass: TAtlasOwnTilePanelClass;
begin
  if FSource = nil then
  begin
    Exit;
  end;
  mClass := cPanels[FSource.Tile.Kind];
  if (FPanel = nil) or (FPanel.ClassType <> mClass) then
  begin
    ReplacePanel(mClass);
  end
  else
  begin
    FPanel.UpdateContent;
  end;
end;

function TAtlasOwnTileView.BodyHeight: Integer;
begin
  Result := 0;
  if FPanel <> nil then
  begin
    Result := FPanel.BodyHeight;
  end;
end;

function TAtlasOwnTileView.TitleNote: string;
begin
  Result := '';
  if FPanel <> nil then
  begin
    Result := FPanel.TitleNote;
  end;
end;

{ TAtlasOwnTileViewLink }

constructor TAtlasOwnTileViewLink.Create(const ASource: IAtlasOwnTileSource; const AHost: IAtlasWelcomeTileHost);
begin
  inherited Create;
  FSource := ASource;
  FView := TAtlasOwnTileView.Create(nil);
  FView.Connect(ASource, HeightToHost(AHost));
  TAtlasUiTheme.Subscribe(Self, ThemeChanged);
end;

destructor TAtlasOwnTileViewLink.Destroy;
begin
  TAtlasUiTheme.Unsubscribe(Self);
  Leave;
  FView.Free;
  inherited Destroy;
end;

procedure TAtlasOwnTileViewLink.Leave;
begin
  if FPlaced <> 0 then
  begin
    FSource.ViewGone(FPlaced);
    FPlaced := 0;
  end;
end;

procedure TAtlasOwnTileViewLink.Place(AParent: THandle; const ABounds: TRect; APixelsPerInch: Integer);
begin
  if AParent = 0 then
  begin
    Leave;
    FView.Visible := False;
    FView.ParentWindow := 0;
    Exit;
  end;
  if (APixelsPerInch > 0) and (APixelsPerInch <> FView.CurrentPPI) then
  begin
    FView.ScaleForPPI(APixelsPerInch);
    FView.UpdateContent;
  end;
  if FView.ParentWindow <> AParent then
  begin
    FView.ParentWindow := AParent;
    // Ohne Parent erbt die Kachel keinen StyleName und zeichnete im Systemstil, im dunklen Thema also weiß.
    TAtlasUiTheme.Apply(FView);
  end;
  FView.BoundsRect := ABounds;
  FView.Visible := True;
  if FPlaced = 0 then
  begin
    FPlaced := FSource.ViewPlaced(VisibleOf(FView));
  end;
end;

procedure TAtlasOwnTileViewLink.ThemeChanged;
begin
  if FView.ParentWindow <> 0 then
  begin
    TAtlasUiTheme.Apply(FView);
    FView.Invalidate;
  end;
end;

function TAtlasOwnTileViewLink.BodyHeight: Integer;
begin
  Result := FView.BodyHeight;
end;

procedure TAtlasOwnTileViewLink.UpdateContent;
begin
  FView.UpdateContent;
end;

function TAtlasOwnTileViewLink.TitleNote: string;
begin
  Result := FView.TitleNote;
end;

procedure TAtlasOwnTileViewLink.SetTitleShown(AShown: Boolean);
begin
  FView.TitleShown := AShown;
end;

end.
