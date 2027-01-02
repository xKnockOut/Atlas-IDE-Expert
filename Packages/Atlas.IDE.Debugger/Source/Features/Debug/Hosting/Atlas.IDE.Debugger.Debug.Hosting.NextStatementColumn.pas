/// <summary>Spalte mit dem ziehbaren Ausführungspfeil (#871) rechts der Zeilennummern, solange das Programm angehalten
/// ist.</summary>
/// <remarks>
/// Ausführungspfeil ziehen (#871): Solange das Programm angehalten ist und debug.dragNextStatement an ist, steht
/// rechts der Zeilennummern eine schmale Spalte (TAtlasIdeDebugStopColumn) mit einem Pfeil in der Warnfarbe an der
/// Zeile des Ausführungspunkts. Läuft das Programm wieder, verschwindet die Spalte.
/// - Maustaste auf dem Pfeil drücken greift ihn; beim Ziehen zeigt der Mauszeiger, ob die Zeile darunter ein
///   erlaubtes Ziel ist (sonst Verbot), ein Tooltip nennt die Folge bzw. den Grund, und an erlaubten Zielen steht
///   der Pfeil in der Akzentfarbe.
/// - Loslassen auf einem erlaubten Ziel setzt die nächste Anweisung (TAtlasIdeNextStatement.MoveTo, nach dem
///   Ereignis des Editors eingereiht, weil beim ersten Mal ein Hinweis kommt).
/// - Rechtsklick merkt die Zeile für „Nächste Anweisung hier“ im Kontextmenü (TAtlasDebugHost.RememberGutterLine).
/// Gesichert über TAtlasFeature.Debugger. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.NextStatementColumn;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.IDE.Debugger.Debug.Hosting.StopColumn,
  Atlas.IDE.Debugger.Debug.Hosting.StopColumnModel,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.NextStatement;

type
  TAtlasIdeNextStatementColumn = class;

  /// <summary>Laufender Teil zu TAtlasIdeNextStatementColumn; es legt ihn beim Start an und gibt ihn frei.</summary>
  TAtlasIdeNextStatementColumnView = class(TAtlasIdeDebugStopColumn)
  private
    FOwner: TAtlasIdeNextStatementColumn;
    /// <summary>Pfeil gegriffen; FOver ist die Zeile darunter, FAllowed ob sie ein erlaubtes Ziel ist.</summary>
    FDragging: Boolean;
    FOver: TAtlasDebugStopRow;
    FAllowed: Boolean;
    /// <summary>Pfeil wird über Zeile ARow gezogen: Mauszeiger, Hinweis und erlaubtes Ziel neu bestimmen.</summary>
    procedure DragTo(const AEditor: TWinControl; const ARow: TAtlasDebugStopRow);
    /// <summary>Ziehen beenden: Zustand und Mauszeiger zurücksetzen.</summary>
    procedure EndDrag;
  protected
    function Wanted: Boolean; override;
    procedure Tick; override;
    procedure Idle; override;
    procedure PaintRow(ACanvas: TCanvas; const ARow: TAtlasDebugStopRow); override;
    procedure EditorMouseDown(const AEditor: TWinControl; AButton: TMouseButton; AShift: TShiftState;
      AX, AY: Integer); override;
    procedure EditorMouseMove(const AEditor: TWinControl; AShift: TShiftState; AX, AY: Integer); override;
    procedure EditorMouseUp(const AEditor: TWinControl; AButton: TMouseButton; AShift: TShiftState;
      AX, AY: Integer); override;
  public
    /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
    constructor Create(AOwner: TAtlasIdeNextStatementColumn);
    destructor Destroy; override;
  end;

  TAtlasIdeNextStatementColumn = class
  private
    FDebug: TAtlasDebugContext;
    FNextStatement: TAtlasIdeNextStatement;
    FInstance: TAtlasIdeNextStatementColumnView;
    /// <summary>Zeile ARow ist die Zeile des Ausführungspunkts?</summary>
    function IsCurrent(const ARow: TAtlasDebugStopRow): Boolean;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; ANextStatement: TAtlasIdeNextStatement);
    /// <summary>Legt die Spalte an, falls noch nicht geschehen.</summary>
    procedure Install;
    /// <summary>Gibt die Spalte frei.</summary>
    procedure Uninstall;
    /// <summary>Spalte angelegt?</summary>
    function Installed: Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.UITypes,
  Vcl.Forms,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Debugger.Debug.Hosting.NextStatementTexts;

const
  /// <summary>Abstand des Tooltips zur Zelle (Pixel).</summary>
  cTipGap = 4;

{ TAtlasIdeNextStatementColumnView }

constructor TAtlasIdeNextStatementColumnView.Create(AOwner: TAtlasIdeNextStatementColumn);
begin
  inherited Create;
  FOwner := AOwner;
end;

destructor TAtlasIdeNextStatementColumnView.Destroy;
begin
  EndDrag;
  inherited Destroy;
end;

function TAtlasIdeNextStatementColumnView.Wanted: Boolean;
var
  mFileName: string;
  mLine: Integer;
begin
  Result := Registered and not TAtlasGuard.Disabled(TAtlasFeature.Debugger) and FOwner.FNextStatement.Enabled and
    FOwner.FNextStatement.Current(mFileName, mLine);
end;

procedure TAtlasIdeNextStatementColumnView.Idle;
begin
  EndDrag;
end;

procedure TAtlasIdeNextStatementColumnView.Tick;
begin
  // Maustaste außerhalb des Editors losgelassen: Ziehen abbrechen.
  if FDragging and (GetAsyncKeyState(VK_LBUTTON) >= 0) then
  begin
    EndDrag;
  end;
end;

{ TAtlasIdeNextStatementColumn }

constructor TAtlasIdeNextStatementColumn.Create(ADebug: TAtlasDebugContext; ANextStatement: TAtlasIdeNextStatement);
begin
  inherited Create;
  FDebug := ADebug;
  FNextStatement := ANextStatement;
end;

function TAtlasIdeNextStatementColumn.IsCurrent(const ARow: TAtlasDebugStopRow): Boolean;
var
  mFileName: string;
  mLine: Integer;
begin
  Result := FNextStatement.Current(mFileName, mLine) and (ARow.Line = mLine) and
    TPathKeys.Same(ARow.FileName, mFileName);
end;

{ TAtlasIdeNextStatementColumnView }

procedure TAtlasIdeNextStatementColumnView.PaintRow(ACanvas: TCanvas; const ARow: TAtlasDebugStopRow);
begin
  if FOwner.IsCurrent(ARow) then
  begin
    PaintArrow(ACanvas, ARow.Rect, True);
  end
  else if FDragging and FAllowed and (ARow.Line = FOver.Line) and TPathKeys.Same(ARow.FileName, FOver.FileName) then
  begin
    PaintArrow(ACanvas, ARow.Rect, False);
  end;
end;

procedure TAtlasIdeNextStatementColumnView.EditorMouseDown(const AEditor: TWinControl; AButton: TMouseButton;
  AShift: TShiftState; AX, AY: Integer);
var
  mRow: TAtlasDebugStopRow;
begin
  if not Wanted or not RowAt(AX, AY, False, mRow) then
  begin
    Exit;
  end;
  if AButton = mbRight then
  begin
    // Gilt für „Nächste Anweisung hier“ im Kontextmenü.
    FOwner.FDebug.Host.RememberGutterLine(mRow.FileName, mRow.Line);
  end
  else if (AButton = mbLeft) and FOwner.IsCurrent(mRow) then
  begin
    FDragging := True;
    FOver := mRow;
    FAllowed := False;
    Screen.Cursor := crDrag;
  end;
end;

procedure TAtlasIdeNextStatementColumnView.EditorMouseMove(const AEditor: TWinControl; AShift: TShiftState;
  AX, AY: Integer);
var
  mRow: TAtlasDebugStopRow;
begin
  if not FDragging then
  begin
    Exit;
  end;
  if not Wanted or not RowAt(AX, AY, True, mRow) then
  begin
    FAllowed := False;
    Screen.Cursor := crNo;
    HideTip;
    if FOver.Line >= 0 then
    begin
      // Zurück auf derselben Zeile prüft und zeigt DragTo sie wieder.
      FOver := Default(TAtlasDebugStopRow);
      FOver.Line := -1;
      Invalidate;
    end;
  end
  else if (mRow.Line <> FOver.Line) or not TPathKeys.Same(mRow.FileName, FOver.FileName) then
  begin
    DragTo(AEditor, mRow);
  end;
end;

procedure TAtlasIdeNextStatementColumnView.DragTo(const AEditor: TWinControl; const ARow: TAtlasDebugStopRow);
var
  mText: string;
  mScreen: TRect;
begin
  FOver := ARow;
  FAllowed := False;
  Screen.Cursor := crDrag;
  HideTip;
  // Zurück am Ausgangspunkt: nichts setzen, kein Verbot.
  if not FOwner.IsCurrent(ARow) then
  begin
    FAllowed := FOwner.FNextStatement.Preview(ARow.FileName, ARow.Line, mText);
    if not FAllowed then
    begin
      Screen.Cursor := crNo;
    end;
    mScreen := ScreenRect(AEditor, ARow);
    TAtlasIdeStyle.Apply(Tip, mScreen);
    Tip.ShowNote(TAtlasNextStatementStrings.Text(TAtlasNextStatementTextId.TipTitle), mText,
      Point(mScreen.Right + cTipGap, mScreen.Bottom + cTipGap div 2));
  end;
  Invalidate;
end;

/// <summary>Nach dem Ereignis des Editors setzen: Beim ersten Mal fragt ein Dialog nach.</summary>
procedure QueueMove(ADebug: TAtlasDebugContext; ANextStatement: TAtlasIdeNextStatement; const AFileName: string;
  ALine: Integer);
begin
  ADebug.Later(
    procedure
    begin
      if ANextStatement.Enabled then
      begin
        ANextStatement.MoveTo(AFileName, ALine);
      end;
    end);
end;

{ TAtlasIdeNextStatementColumnView }

procedure TAtlasIdeNextStatementColumnView.EditorMouseUp(const AEditor: TWinControl; AButton: TMouseButton;
  AShift: TShiftState; AX, AY: Integer);
var
  mDrop: Boolean;
  mTarget: TAtlasDebugStopRow;
begin
  if not FDragging or (AButton <> mbLeft) then
  begin
    Exit;
  end;
  mDrop := FAllowed;
  mTarget := FOver;
  EndDrag;
  if mDrop then
  begin
    QueueMove(FOwner.FDebug, FOwner.FNextStatement, mTarget.FileName, mTarget.Line);
  end;
end;

procedure TAtlasIdeNextStatementColumnView.EndDrag;
begin
  if not FDragging then
  begin
    Exit;
  end;
  FDragging := False;
  FAllowed := False;
  Screen.Cursor := crDefault;
  HideTip;
  Invalidate;
end;

{ TAtlasIdeNextStatementColumn }

procedure TAtlasIdeNextStatementColumn.Install;
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeNextStatementColumnView.Create(Self);
  end;
end;

procedure TAtlasIdeNextStatementColumn.Uninstall;
begin
  FreeAndNil(FInstance);
end;

function TAtlasIdeNextStatementColumn.Installed: Boolean;
begin
  Result := FInstance <> nil;
end;

end.
