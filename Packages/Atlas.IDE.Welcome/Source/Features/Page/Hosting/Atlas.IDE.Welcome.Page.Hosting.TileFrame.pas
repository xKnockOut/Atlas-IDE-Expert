/// <summary>Bereichsrahmen für die Kachel eines anderen Moduls: Titelzeile von der Seite, Inhalt von der
/// Kachel.</summary>
/// <remarks>
/// Kacheln anderer Module (#1455, Vertrag Atlas.IDE.Base.Foundation.WelcomeTiles). In der Inhaltsfläche liegt eine
/// Fläche (TArea), deren Fenster die Ansicht der Kachel bekommt: Place mit Lage und Skalierung beim Anlegen, bei jeder
/// Größenänderung und vor dem Abbau des Fensters mit 0. Jeder Aufruf in die Ansicht ist Code eines anderen Moduls:
/// Wirft er, meldet der Rahmen den Fehler als Quelle der Kachel und ruft diese Ansicht nicht mehr. Die Kachel bleibt
/// leer, Tafel und übrige Bereiche stehen. Den Rahmen für die Kachel (IAtlasWelcomeTileHost) und das Abmelden bringt
/// die Shell mit. Alles im Hauptthread.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.TileFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Hosting.TitleNote;

type
  /// <summary>Bereichsrahmen einer Kachel: Titelzeile von der Seite, Inhalt von der Kachel.</summary>
  TAtlasWelcomeTileFrame = class(TAtlasWelcomeSectionFrame)
  private type
    /// <summary>Fläche in der Inhaltsfläche, deren Fenster die Ansicht der Kachel bekommt.</summary>
    TArea = class(TWinControl)
    private
      FFrame: TAtlasWelcomeTileFrame;
    protected
      procedure CreateWnd; override;
      procedure DestroyWnd; override;
      procedure Resize; override;
    end;
  private
    FArea: TArea;
    // Rahmen, wie ihn die Kachel sieht; FOnCut löst ihn, bevor der Bereich geht.
    FHost: IAtlasWelcomeTileHost;
    FOnCut: TProc;
    FOnGone: TProc<TAtlasWelcomeTileFrame>;
    FView: IAtlasWelcomeTileView;
    // Zusatz in der Titelzeile; nil, solange keine Ansicht einen gab.
    FNote: TAtlasWelcomeTitleNote;
    // Ein Aufruf in die Ansicht hat geworfen: keiner mehr bis zum Detach.
    FFailed: Boolean;
    /// <summary>AStep ruft die Ansicht der Kachel; ohne Ansicht oder nach einem Fehler nicht.</summary>
    procedure ViewCall(const AStep: TProc);
    /// <summary>Ein Aufruf in die Ansicht hat geworfen: der Sicherung als Quelle der Kachel melden, danach keiner
    /// mehr.</summary>
    procedure ViewFailed(AError: Exception);
    /// <summary>Ansicht in das Fenster der Fläche legen; ohne Fenster nichts.</summary>
    procedure PlaceView;
    /// <summary>Ansicht aus dem Fenster der Fläche nehmen, bevor es verschwindet.</summary>
    procedure UnplaceView;
    /// <summary>Zusatz der Ansicht (IAtlasWelcomeTileExtras) in die Titelzeile übernehmen; ohne Ansicht oder nach
    /// einem Fehler leer.</summary>
    procedure ShowNote;
  protected
    function BodyHeight: Integer; override;
  public const
    /// <summary>Quelle der Sicherung je Kachel: Fehler einer Kachel legen nur sie still.</summary>
    cSource = 'welcome.tile.%s';
  public
    destructor Destroy; override;
    procedure UpdateContent; override;
    /// <summary>AHost: Rahmen für die Kachel; AOnCut löst ihn beim Freigeben, bevor die Ansicht geht.</summary>
    procedure Connect(const AHost: IAtlasWelcomeTileHost; const AOnCut: TProc);
    /// <summary>Hängt die Ansicht AView der Kachel in den Frame.</summary>
    procedure Attach(const AView: IAtlasWelcomeTileView);
    /// <summary>Die Ansicht braucht eine andere Höhe.</summary>
    procedure ViewHeightChanged;
    /// <summary>Steuerelement der Kachel freigeben und die Ansicht vergessen; der Rahmen bleibt leer.</summary>
    procedure Detach;
    /// <summary>Hängt eine Ansicht im Frame?</summary>
    function HasView: Boolean;
    /// <summary>Fläche der Ansicht; nil ohne Ansicht.</summary>
    function Area: TWinControl;
    /// <summary>Zusatz rechts in der Titelzeile (#3807); '' ohne.</summary>
    function TitleNote: string;
    /// <summary>Rahmen für die Kachel, wie Connect ihn bekam.</summary>
    property Host: IAtlasWelcomeTileHost read FHost;
    /// <summary>Der Bereich wird freigegeben; nil = niemand hört mehr zu.</summary>
    property OnGone: TProc<TAtlasWelcomeTileFrame> read FOnGone write FOnGone;
  end;

implementation

uses
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates;

{ TAtlasWelcomeTileFrame.TArea }

procedure TAtlasWelcomeTileFrame.TArea.CreateWnd;
begin
  inherited CreateWnd;
  if FFrame <> nil then
  begin
    FFrame.PlaceView;
  end;
end;

procedure TAtlasWelcomeTileFrame.TArea.DestroyWnd;
begin
  if FFrame <> nil then
  begin
    FFrame.UnplaceView;
  end;
  inherited DestroyWnd;
end;

procedure TAtlasWelcomeTileFrame.TArea.Resize;
begin
  inherited Resize;
  if FFrame <> nil then
  begin
    FFrame.PlaceView;
  end;
end;

{ TAtlasWelcomeTileFrame }

destructor TAtlasWelcomeTileFrame.Destroy;
begin
  if Assigned(FOnCut) then
  begin
    FOnCut();
  end;
  FHost := nil;
  UnplaceView;
  if FArea <> nil then
  begin
    FArea.FFrame := nil;
  end;
  FView := nil;
  if Assigned(FOnGone) then
  begin
    FOnGone(Self);
  end;
  inherited Destroy;
end;

procedure TAtlasWelcomeTileFrame.Connect(const AHost: IAtlasWelcomeTileHost; const AOnCut: TProc);
begin
  FHost := AHost;
  FOnCut := AOnCut;
end;

procedure TAtlasWelcomeTileFrame.ViewHeightChanged;
begin
  HeightChanged;
end;

procedure TAtlasWelcomeTileFrame.ViewFailed(AError: Exception);
begin
  FFailed := True;
  TAtlasGuard.ReportProvider(Format(cSource, [SectionId]), AError);
end;

procedure TAtlasWelcomeTileFrame.ViewCall(const AStep: TProc);
begin
  if (FView = nil) or FFailed then
  begin
    Exit;
  end;
  try
    AStep();
  except
    on E: Exception do
    begin
      ViewFailed(E);
    end;
  end;
end;

function TAtlasWelcomeTileFrame.BodyHeight: Integer;
var
  mHeight: Integer;
begin
  mHeight := 0;
  ViewCall(
    procedure
    begin
      mHeight := FView.BodyHeight;
    end);
  Result := mHeight;
end;

procedure TAtlasWelcomeTileFrame.UpdateContent;
begin
  ViewCall(
    procedure
    var
      mExtras: IAtlasWelcomeTileExtras;
    begin
      if Supports(FView, IAtlasWelcomeTileExtras, mExtras) then
      begin
        mExtras.SetTitleShown(ShowTitle);
      end;
      FView.UpdateContent;
    end);
  ShowNote;
  inherited UpdateContent;
end;

procedure TAtlasWelcomeTileFrame.Attach(const AView: IAtlasWelcomeTileView);
begin
  FView := AView;
  if FView = nil then
  begin
    Exit;
  end;
  FArea := TArea.Create(Self);
  FArea.FFrame := Self;
  FArea.Align := alClient;
  FArea.Parent := Body;
  PlaceView;
  ShowNote;
end;

procedure TAtlasWelcomeTileFrame.ShowNote;
var
  mText: string;
begin
  mText := '';
  ViewCall(
    procedure
    var
      mExtras: IAtlasWelcomeTileExtras;
    begin
      if Supports(FView, IAtlasWelcomeTileExtras, mExtras) then
      begin
        mText := mExtras.TitleNote;
      end;
    end);
  if (FNote = nil) and (mText <> '') then
  begin
    FNote := TAtlasWelcomeTitleNote.CreateFor(TitleLabel);
  end;
  if FNote <> nil then
  begin
    FNote.Note := mText;
  end;
end;

procedure TAtlasWelcomeTileFrame.PlaceView;
begin
  if (FArea <> nil) and FArea.HandleAllocated then
  begin
    ViewCall(
      procedure
      begin
        FView.Place(FArea.Handle, FArea.ClientRect, FArea.CurrentPPI);
      end);
  end;
end;

procedure TAtlasWelcomeTileFrame.UnplaceView;
begin
  // Auch nach einem Fehler: Die Ansicht darf nicht im Fenster bleiben, das gleich verschwindet.
  if (FView <> nil) and (FArea <> nil) and FArea.HandleAllocated then
  begin
    try
      FView.Place(0, TRect.Empty, 0);
    except
      on E: Exception do
      begin
        ViewFailed(E);
      end;
    end;
  end;
end;

procedure TAtlasWelcomeTileFrame.Detach;
begin
  if FView = nil then
  begin
    Exit;
  end;
  UnplaceView;
  // Mit der letzten Referenz gibt das Modul sein Steuerelement frei, solange es noch geladen ist (Regel 3).
  FView := nil;
  FFailed := False;
  FreeAndNil(FArea);
  ShowNote;
  Invalidate;
end;

function TAtlasWelcomeTileFrame.Area: TWinControl;
begin
  Result := FArea;
end;

function TAtlasWelcomeTileFrame.TitleNote: string;
begin
  Result := '';
  if FNote <> nil then
  begin
    Result := FNote.Note;
  end;
end;

function TAtlasWelcomeTileFrame.HasView: Boolean;
begin
  Result := FView <> nil;
end;

end.
