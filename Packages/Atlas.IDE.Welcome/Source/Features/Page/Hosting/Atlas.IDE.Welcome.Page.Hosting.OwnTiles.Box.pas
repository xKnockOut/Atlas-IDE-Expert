/// <summary>Zeichenfläche einer eigenen Kachel mit anklickbaren Zielen, per Maus und Tastatur.</summary>
/// <remarks>
/// Treffer einer Abfrage, Kästchen und Links einer Notiz sind gezeichnet, keine Steuerelemente. Die Ansicht nennt ihre
/// Flächen (Targets); die Fläche hier ordnet Klicks zu und macht sie mit Tabulator, Pfeiltasten, Enter und Leertaste
/// erreichbar (#4347). Der gewählte Eintrag trägt einen gepunkteten Rahmen, solange die Fläche den Fokus hat, wie in
/// der Kachel „Versionen“.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Box;

interface

uses
  Winapi.Messages,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Atlas.IDE.Welcome.Page.Hosting.Frame;

type
  /// <summary>Ziel AIndex angeklickt oder mit Enter bzw. Leertaste ausgelöst.</summary>
  TAtlasOwnTileFollowEvent = procedure(AIndex: Integer) of object;

  /// <summary>Zeichenfläche mit anklickbaren Zielen.</summary>
  TAtlasOwnTileBox = class(TAtlasWelcomeCanvas)
  private
    FTargets: TArray<TArray<TRect>>;
    FActive: Integer;
    FOnFollow: TAtlasOwnTileFollowEvent;
    /// <summary>Neue Ziele; die Auswahl bleibt an ihrer Stelle, soweit es sie noch gibt.</summary>
    procedure SetTargets(const AValue: TArray<TArray<TRect>>);
    /// <summary>Wählt das Ziel AValue, begrenzt auf die vorhandenen.</summary>
    procedure SetActive(AValue: Integer);
    /// <summary>Löst das Ziel AIndex aus; nichts bei einem Platz ohne Ziel.</summary>
    procedure Follow(AIndex: Integer);
    /// <summary>Tastaturfokus nehmen, auch in der Kachel, die kein Formular über sich hat.</summary>
    procedure TakeFocus;
    /// <summary>Pfeiltasten für die Auswahl statt für den Fokus.</summary>
    procedure WMGetDlgCode(var AMessage: TWMGetDlgCode); message WM_GETDLGCODE;
    /// <summary>Fokus erhalten: Rahmen zeigen.</summary>
    procedure WMSetFocus(var AMessage: TWMSetFocus); message WM_SETFOCUS;
    /// <summary>Fokus verloren: Rahmen weg.</summary>
    procedure WMKillFocus(var AMessage: TWMKillFocus); message WM_KILLFOCUS;
  protected
    procedure Paint; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    /// <summary>Ziel an der Stelle AX, AY; -1 ohne.</summary>
    function TargetAt(AX, AY: Integer): Integer;
    /// <summary>Klick an der Stelle AX, AY: wählt das Ziel dort und löst es aus.</summary>
    procedure ClickAt(AX, AY: Integer);
    /// <summary>Je Ziel seine Flächen in Lesereihenfolge; mehrere, wenn ein Link umbricht. Ohne Ziele ist die Fläche
    /// kein Tabstopp.</summary>
    property Targets: TArray<TArray<TRect>> read FTargets write SetTargets;
    /// <summary>Mit der Tastatur gewähltes Ziel; 0 ohne Ziele.</summary>
    property Active: Integer read FActive write SetActive;
    /// <summary>Ein Ziel wurde ausgelöst.</summary>
    property OnFollow: TAtlasOwnTileFollowEvent read FOnFollow write FOnFollow;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.Forms,
  Vcl.Graphics,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Layout,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Abstand des Rahmens vom Text links und rechts (96 dpi).</summary>
  cFrameGap = 3;

{ TAtlasOwnTileBox }

procedure TAtlasOwnTileBox.SetTargets(const AValue: TArray<TArray<TRect>>);
begin
  FTargets := AValue;
  TabStop := FTargets <> nil;
  SetActive(FActive);
  Invalidate;
end;

procedure TAtlasOwnTileBox.SetActive(AValue: Integer);
begin
  FActive := Max(0, Min(AValue, High(FTargets)));
  Invalidate;
end;

function TAtlasOwnTileBox.TargetAt(AX, AY: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FTargets) do
  begin
    if TAtlasOwnTileLayout.IndexAt(FTargets[mIndex], AX, AY) >= 0 then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TAtlasOwnTileBox.Follow(AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex <= High(FTargets)) and Assigned(FOnFollow) then
  begin
    SetActive(AIndex);
    FOnFollow(AIndex);
  end;
end;

procedure TAtlasOwnTileBox.ClickAt(AX, AY: Integer);
begin
  Follow(TargetAt(AX, AY));
end;

procedure TAtlasOwnTileBox.TakeFocus;
begin
  // Die Willkommensseite hängt ihre Kacheln ohne Formular ein; dort kennt die VCL den Fokus nicht.
  if GetParentForm(Self) = nil then
  begin
    Winapi.Windows.SetFocus(Handle);
  end
  else if TAtlasControls.CanFocusNow(Self) then
  begin
    SetFocus;
  end;
end;

procedure TAtlasOwnTileBox.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if TabStop then
  begin
    TakeFocus;
  end;
end;

procedure TAtlasOwnTileBox.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  if Button = mbLeft then
  begin
    ClickAt(X, Y);
  end;
end;

procedure TAtlasOwnTileBox.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if (Shift <> []) or (FTargets = nil) then
  begin
    Exit;
  end;
  case Key of
    VK_UP, VK_LEFT:
      Active := Active - 1;
    VK_DOWN, VK_RIGHT:
      Active := Active + 1;
    VK_RETURN, VK_SPACE:
      Follow(Active);
  else
    Exit;
  end;
  Key := 0;
end;

procedure TAtlasOwnTileBox.Paint;
var
  mArea, mFrame: TRect;
begin
  inherited Paint;
  if not Focused or (FTargets = nil) then
  begin
    Exit;
  end;
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Color := TAtlasUiTheme.SystemColor(Self, clWindowText);
  Canvas.Pen.Width := 1;
  Canvas.Pen.Style := psDot;
  for mArea in FTargets[FActive] do
  begin
    mFrame := mArea;
    mFrame.Inflate(ScaleValue(cFrameGap), 0);
    Canvas.Rectangle(mFrame);
  end;
  Canvas.Pen.Style := psSolid;
end;

procedure TAtlasOwnTileBox.WMGetDlgCode(var AMessage: TWMGetDlgCode);
begin
  inherited;
  AMessage.Result := AMessage.Result or DLGC_WANTARROWS;
end;

procedure TAtlasOwnTileBox.WMSetFocus(var AMessage: TWMSetFocus);
begin
  inherited;
  Invalidate;
end;

procedure TAtlasOwnTileBox.WMKillFocus(var AMessage: TWMKillFocus);
begin
  inherited;
  Invalidate;
end;

end.
