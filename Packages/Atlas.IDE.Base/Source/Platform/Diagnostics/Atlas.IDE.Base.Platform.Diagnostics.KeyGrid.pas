/// <summary>Gezeichnete Tabelle des Diagnose-Fensters, die sich auch mit der Tastatur bedienen lässt.</summary>
/// <remarks>
/// TAtlasDiagnosticGrid mit Tastatur (Reiter „Stabilität“, #4016), reine VCL: Die Tabelle liegt in der Tabulatorfolge
/// und nimmt mit einem Klick den Fokus. Pfeiltasten, Bild auf und ab, Pos1 und Ende wählen eine Zeile und rollen sie
/// ins Bild (Rechnung in TAtlasGridLayout), Enter meldet OnEnterKey, Strg+C OnCopyKey. Mit Fokus steht um die gewählte
/// Zeile ein Rahmen; ohne Wahl wählt der Fokus die erste Zeile. Ist die Tabelle schmaler als die Mindestbreiten
/// ihrer Spalten, rollt sie waagerecht, auch mit den Pfeiltasten nach links und rechts. Die übrigen Reiter behalten
/// die Tabelle ohne Tastatur.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.KeyGrid;

interface

uses
  Winapi.Messages,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.GridLayout,
  Atlas.IDE.Base.Platform.Diagnostics.Grid;

type
  /// <summary>Diagnose-Tabelle, die den Fokus nimmt und auf Tasten hört.</summary>
  TAtlasKeyGrid = class(TAtlasDiagnosticGrid)
  private
    FOnEnterKey: TNotifyEvent;
    FOnCopyKey: TNotifyEvent;
    /// <summary>Bewegt die Wahl um AMove und rollt die Zeile ins Bild.</summary>
    procedure MoveSelection(AMove: TAtlasGridMove);
    /// <summary>Rollt waagerecht um ASteps Schritte; ohne Fenster nichts.</summary>
    procedure ScrollSideways(ASteps: Integer);
    /// <summary>Meldet AEvent, wenn zugewiesen.</summary>
    procedure Notify(const AEvent: TNotifyEvent);
    /// <summary>Pfeiltasten gehören der Tabelle, nicht dem Wechsel zum nächsten Steuerelement.</summary>
    procedure WMGetDlgCode(var Message: TWMGetDlgCode); message WM_GETDLGCODE;
  protected
    /// <summary>Wie geerbt, dazu die Breite: füllt die Tabelle, mindestens die Mindestbreite aller Spalten.</summary>
    procedure ArrangeBox; override;
    /// <summary>Passt die Breite der Fläche an.</summary>
    procedure Resize; override;
    /// <summary>Pfeiltasten, Bild auf und ab, Pos1 und Ende bewegen die Wahl, Pfeil links und rechts rollen; Enter
    /// und Strg+C melden sich.</summary>
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    /// <summary>Wählt ohne Wahl die erste Zeile und zeigt den Fokusrahmen.</summary>
    procedure DoEnter; override;
    /// <summary>Nimmt den Fokusrahmen weg.</summary>
    procedure DoExit; override;
    /// <summary>Wie geerbt, dazu mit Fokus ein Rahmen um die gewählte Zeile.</summary>
    procedure PaintRow(ACanvas: TCanvas; const ARow: TAtlasGridRow; ATop: Integer; ASelected: Boolean); override;
    /// <summary>Wie geerbt; nimmt vorher den Fokus.</summary>
    procedure BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    /// <summary>Leere Tabelle in der Tabulatorfolge.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Dicke der Rollbalken.</summary>
    function ScrollBarSize: Integer;
    /// <summary>Enter auf der gewählten Zeile.</summary>
    property OnEnterKey: TNotifyEvent read FOnEnterKey write FOnEnterKey;
    /// <summary>Strg+C auf der gewählten Zeile.</summary>
    property OnCopyKey: TNotifyEvent read FOnCopyKey write FOnCopyKey;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  System.Math,
  Vcl.Forms,
  Atlas.Vcl.Controls.Helpers;

const
  // Schritt der Pfeiltasten nach links und rechts bei 96 dpi.
  cScrollStep = 40;

/// <summary>Bewegung zur Taste AKey; False bei anderen Tasten.</summary>
function MoveOf(AKey: Word; out AMove: TAtlasGridMove): Boolean;
const
  cKeys: array[TAtlasGridMove] of Word = (VK_UP, VK_DOWN, VK_PRIOR, VK_NEXT, VK_HOME, VK_END);
var
  mMove: TAtlasGridMove;
begin
  Result := False;
  AMove := TAtlasGridMove.Up;
  for mMove := Low(TAtlasGridMove) to High(TAtlasGridMove) do
  begin
    if cKeys[mMove] = AKey then
    begin
      AMove := mMove;
      Result := True;
    end;
  end;
end;

{ TAtlasKeyGrid }

constructor TAtlasKeyGrid.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TabStop := True;
  Box.Align := alNone;
  HorzScrollBar.Visible := True;
  HorzScrollBar.Tracking := True;
  ArrangeBox;
end;

procedure TAtlasKeyGrid.ArrangeBox;
begin
  inherited ArrangeBox;
  // Aus den Maßen gerechnet, nicht aus ClientWidth: Das legte das Fenster an und hinge davon ab, ob der senkrechte
  // Rollbalken schon da ist. Die Lage bleibt, sie gehört dem Bildlauf.
  Box.Width := TAtlasGridLayout.BoxWidth(Width, Height, Box.Height, LeastWidth, ScrollBarSize);
end;

procedure TAtlasKeyGrid.Resize;
begin
  inherited Resize;
  // Beim Aufbau gibt es die Fläche noch nicht.
  if Box <> nil then
  begin
    ArrangeBox;
  end;
end;

function TAtlasKeyGrid.ScrollBarSize: Integer;
begin
  Result := MulDiv(GetSystemMetrics(SM_CXVSCROLL), CurrentPPI, Screen.PixelsPerInch);
end;

procedure TAtlasKeyGrid.WMGetDlgCode(var Message: TWMGetDlgCode);
begin
  inherited;
  Message.Result := Message.Result or DLGC_WANTARROWS;
end;

procedure TAtlasKeyGrid.Notify(const AEvent: TNotifyEvent);
begin
  if Assigned(AEvent) then
  begin
    AEvent(Self);
  end;
end;

procedure TAtlasKeyGrid.MoveSelection(AMove: TAtlasGridMove);
var
  mPage: Integer;
begin
  mPage := Max(1, ClientHeight div RowHeight - 1);
  RevealRow(TAtlasGridLayout.RowAfter(AMove, Selected, Length(Rows), mPage));
end;

procedure TAtlasKeyGrid.ScrollSideways(ASteps: Integer);
begin
  if HandleAllocated then
  begin
    HorzScrollBar.Position := Max(0, HorzScrollBar.Position + ASteps * ScaleValue(cScrollStep));
  end;
end;

procedure TAtlasKeyGrid.KeyDown(var Key: Word; Shift: TShiftState);
var
  mMove: TAtlasGridMove;
  mPlain: Boolean;
begin
  inherited KeyDown(Key, Shift);
  mPlain := Shift * [ssCtrl, ssAlt, ssShift] = [];
  if mPlain and MoveOf(Key, mMove) then
  begin
    Key := 0;
    MoveSelection(mMove);
  end
  else if mPlain and ((Key = VK_LEFT) or (Key = VK_RIGHT)) then
  begin
    ScrollSideways(IfThen(Key = VK_LEFT, -1, 1));
    Key := 0;
  end
  else if Selected >= 0 then
  begin
    TAtlasControls.OpenOrCopyKey(Key, Shift,
      procedure
      begin
        Notify(FOnEnterKey);
      end,
      procedure
      begin
        Notify(FOnCopyKey);
      end);
  end;
end;

procedure TAtlasKeyGrid.DoEnter;
begin
  inherited DoEnter;
  if (Selected < 0) and (Length(Rows) > 0) then
  begin
    SelectRow(0);
  end;
  Box.Invalidate;
end;

procedure TAtlasKeyGrid.DoExit;
begin
  inherited DoExit;
  Box.Invalidate;
end;

procedure TAtlasKeyGrid.PaintRow(ACanvas: TCanvas; const ARow: TAtlasGridRow; ATop: Integer; ASelected: Boolean);
begin
  inherited PaintRow(ACanvas, ARow, ATop, ASelected);
  if ASelected and Focused then
  begin
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Brush.Color := TColor(Colors.Selection);
    ACanvas.DrawFocusRect(Rect(0, ATop, Box.Width, ATop + RowHeight));
  end;
end;

procedure TAtlasKeyGrid.BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if TAtlasControls.CanFocusNow(Self) then
  begin
    SetFocus;
  end;
  inherited BoxMouseDown(Sender, Button, Shift, X, Y);
end;

end.
