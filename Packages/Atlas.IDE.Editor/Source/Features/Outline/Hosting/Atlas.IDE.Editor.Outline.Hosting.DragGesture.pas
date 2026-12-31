/// <summary>Ziehen eines Mitglieds in der Liste der Gliederung: Einfügelinie, Hinweis und Umordnen beim
/// Loslassen.</summary>
/// <remarks>
/// Ziehen eines Mitglieds in der Liste der Gliederung (#2373): Start merkt sich
/// den Eintrag unter der Maus, Move zeigt nach der Schwelle der Maus eine Linie
/// an der Einfügestelle (obere Hälfte einer Zeile: davor, untere: dahinter)
/// und als Hinweis, was geschieht (TAtlasOutlineReorderPlan.HintOf); ist das
/// Umordnen gesperrt, nennt der Hinweis den Grund. Finish liefert beim
/// Loslassen die Ablage (Strg: nur die Deklaration), Stop bricht ab. Die Liste
/// wählt beim Ziehen keine Zeilen dazu: Ihre Mausverfolgung endet an der
/// Schwelle. Den Stand (Knoten, Zeilen, ob umgeordnet werden darf) reicht die
/// Gliederung bei jedem Aufruf herein.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.DragGesture;

interface

uses
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Contract.Members,
  Atlas.IDE.Editor.Outline.Hosting.ReorderPlan;

type
  /// <summary>Stand der Gliederung für das Ziehen.</summary>
  TAtlasOutlineDragState = record
    Nodes: TAtlasOutlineNodes;
    /// <summary>Gezeigte Zeilen, Index wie in der Liste.</summary>
    Rows: TArray<TAtlasOutlineRow>;
    /// <summary>Sagt, was ein Mitglied einer Klasse ist.</summary>
    Members: IAtlasOutlineMemberPlan;
    /// <summary>Einstellung, Empfänger, Ordnung und Suchtext erlauben das Umordnen.</summary>
    CanReorder: Boolean;
  end;

  TAtlasOutlineDragGesture = class(TComponent)
  private
    FList: TListBox;
    FLinePx: Integer;
    /// <summary>Linie an der Einfügestelle; erst beim ersten Ziehen angelegt.</summary>
    FLine: TPanel;
    /// <summary>Linke Maustaste auf einem Mitglied gedrückt; FNode ist sein Knoten.</summary>
    FArmed: Boolean;
    FNode: Integer;
    FOrigin: TPoint;
    /// <summary>Die Maus ist über die Schwelle: Linie und Hinweis sind zu sehen.</summary>
    FActive: Boolean;
    /// <summary>Umordnen beim Loslassen an AX/AY und die Höhe der Einfügelinie; False, wenn dort nichts umzuordnen
    /// ist.</summary>
    function DropAt(const AState: TAtlasOutlineDragState; AX, AY: Integer; ADeclarationOnly: Boolean;
      out AReorder: TAtlasOutlineReorder; out ALineY: Integer): Boolean;
    /// <summary>Einfügelinie auf Höhe ALineY zeigen; negativ blendet sie aus.</summary>
    procedure ShowLine(ALineY: Integer);
    /// <summary>AText als Hinweis der Liste zeigen; '' blendet ihn aus.</summary>
    procedure ShowHintText(const AText: string);
  public
    /// <summary>Ziehen in AList; ALinePx: Dicke der Linie in Pixeln.</summary>
    constructor CreateFor(AOwner: TComponent; AList: TListBox; ALinePx: Integer);
    /// <summary>Linke Maustaste auf der gezeigten Zeile ARow an AX, AY.</summary>
    procedure Start(const AState: TAtlasOutlineDragState; ARow, AX, AY: Integer);
    /// <summary>Maus bewegt; zeigt nach der Schwelle Linie und Hinweis.</summary>
    procedure Move(const AState: TAtlasOutlineDragState; AX, AY: Integer; AShift: TShiftState);
    /// <summary>Maustaste losgelassen; True mit der Ablage, wenn umgeordnet werden soll.</summary>
    function Finish(const AState: TAtlasOutlineDragState; AButton: TMouseButton; AShift: TShiftState;
      const APoint: TPoint; out AReorder: TAtlasOutlineReorder): Boolean;
    /// <summary>Ziehen beenden: Linie und Hinweis ausblenden.</summary>
    procedure Stop;
    /// <summary>Die linke Maustaste liegt auf einem Mitglied (Esc bricht ab).</summary>
    property Armed: Boolean read FArmed;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Graphics,
  Vcl.Forms,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Editor.Outline.Hosting.Texts;

{ TAtlasOutlineDragGesture }

constructor TAtlasOutlineDragGesture.CreateFor(AOwner: TComponent; AList: TListBox; ALinePx: Integer);
begin
  inherited Create(AOwner);
  FList := AList;
  FLinePx := ALinePx;
end;

procedure TAtlasOutlineDragGesture.Start(const AState: TAtlasOutlineDragState; ARow, AX, AY: Integer);
begin
  Stop;
  if (ARow < 0) or (ARow > High(AState.Rows)) or (AState.Rows[ARow].Kind <> TAtlasOutlineRowKind.Node) or
    not TAtlasOutlineReorderPlan.CanStart(AState.Members, AState.Nodes, AState.Rows[ARow].Node) then
  begin
    Exit;
  end;
  FArmed := True;
  FNode := AState.Rows[ARow].Node;
  FOrigin := Point(AX, AY);
end;

procedure TAtlasOutlineDragGesture.Move(const AState: TAtlasOutlineDragState; AX, AY: Integer; AShift: TShiftState);
var
  mReorder: TAtlasOutlineReorder;
  mLineY: Integer;
begin
  if not FArmed or not (ssLeft in AShift) then
  begin
    // Außerhalb der Liste losgelassen.
    Stop;
    Exit;
  end;
  if not FActive then
  begin
    if (Abs(AX - FOrigin.X) < Mouse.DragThreshold) and (Abs(AY - FOrigin.Y) < Mouse.DragThreshold) then
    begin
      Exit;
    end;
    FActive := True;
    // Die Liste soll beim Ziehen keine Zeilen dazuwählen: ihre Mausverfolgung beenden.
    ReleaseCapture;
  end;
  if not AState.CanReorder then
  begin
    ShowLine(-1);
    ShowHintText(TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineDragLocked));
  end
  else if DropAt(AState, AX, AY, ssCtrl in AShift, mReorder, mLineY) then
  begin
    ShowLine(mLineY);
    ShowHintText(TAtlasOutlineReorderPlan.HintOf(AState.Nodes, mReorder));
  end
  else
  begin
    ShowLine(-1);
    ShowHintText('');
  end;
end;

function TAtlasOutlineDragGesture.Finish(const AState: TAtlasOutlineDragState; AButton: TMouseButton;
  AShift: TShiftState; const APoint: TPoint; out AReorder: TAtlasOutlineReorder): Boolean;
var
  mLineY: Integer;
begin
  AReorder := Default(TAtlasOutlineReorder);
  Result := FActive and (AButton = mbLeft) and AState.CanReorder and DropAt(AState, APoint.X, APoint.Y,
    ssCtrl in AShift, AReorder, mLineY);
  Stop;
end;

procedure TAtlasOutlineDragGesture.Stop;
begin
  if FActive then
  begin
    ShowLine(-1);
    ShowHintText('');
  end;
  FArmed := False;
  FActive := False;
end;

function TAtlasOutlineDragGesture.DropAt(const AState: TAtlasOutlineDragState; AX, AY: Integer;
  ADeclarationOnly: Boolean; out AReorder: TAtlasOutlineReorder; out ALineY: Integer): Boolean;
var
  mRow: Integer;
  mRect: TRect;
  mAfter: Boolean;
begin
  ALineY := 0;
  AReorder := Default(TAtlasOutlineReorder);
  mRow := FList.ItemAtPos(Point(AX, AY), True);
  if (mRow < 0) or (mRow > High(AState.Rows)) then
  begin
    Exit(False);
  end;
  mRect := FList.ItemRect(mRow);
  mAfter := AY >= (mRect.Top + mRect.Bottom) div 2;
  ALineY := mRect.Top;
  if mAfter then
  begin
    ALineY := mRect.Bottom;
  end;
  Result := TAtlasOutlineReorderPlan.Drop(AState.Members, AState.Nodes, AState.Rows, FNode, mRow, mAfter,
    AReorder);
  AReorder.DeclarationOnly := ADeclarationOnly;
end;

procedure TAtlasOutlineDragGesture.ShowLine(ALineY: Integer);
begin
  if ALineY < 0 then
  begin
    if FLine <> nil then
    begin
      FLine.Visible := False;
    end;
    Exit;
  end;
  if FLine = nil then
  begin
    FLine := TPanel.Create(Self);
    FLine.BevelOuter := bvNone;
    FLine.ParentBackground := False;
    FLine.Color := TAtlasUiTheme.SystemColor(FList, clHighlight);
    FLine.Visible := False;
    FLine.Parent := FList.Parent;
  end;
  FLine.SetBounds(FList.Left, FList.Top + ALineY - FLinePx div 2, FList.ClientWidth, FLinePx);
  FLine.Visible := True;
  FLine.BringToFront;
end;

procedure TAtlasOutlineDragGesture.ShowHintText(const AText: string);
begin
  if FList.Hint = AText then
  begin
    Exit;
  end;
  FList.Hint := AText;
  FList.ShowHint := AText <> '';
  if AText = '' then
  begin
    Application.CancelHint;
  end
  else
  begin
    Application.ActivateHint(Mouse.CursorPos);
  end;
end;

end.
