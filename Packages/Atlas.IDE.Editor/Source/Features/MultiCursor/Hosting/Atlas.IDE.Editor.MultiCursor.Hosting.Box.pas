/// <summary>Maus und Rahmen der Mehrfachmarken im Editor: Klick mit Zusatztaste setzt Marken, Ziehen einen Rahmen
/// (#589, #2290).</summary>
/// <remarks>
/// Der Klick mit der Taste aus editor.multiCursorModifier (Alt bzw. Strg) gehört Atlas, bevor der Editor ihn sieht:
/// - Ohne Ziehen setzt bzw. entfernt er beim Loslassen eine Marke (#589).
/// - Ab SM_CXDRAG/SM_CYDRAG Bewegung zieht er einen Rahmen (editor.multiCursor.box). Solange gezogen wird, zeichnet
///   PaintLine den Rahmen und die künftigen Marken; außerhalb des Editors oben bzw. unten läuft der Editor im Takt
///   mit. Beim Loslassen werden die Marken gesetzt (Atlas.IDE.Editor.MultiCursor.Internals.Box rechnet sie aus).
/// - Tasten keys.multiCursor.box*: Rahmen ab dem Cursor erweitern bzw. verkleinern; die Marken folgen bei jedem
///   Druck. Ein neuer Rahmen beginnt, sobald der Cursor nicht mehr an der Hauptmarke des letzten steht.
/// Ein einfacher Klick ohne Taste beendet die Zusatzmarken; der Klick selbst gehört der IDE. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Editor.MultiCursor.Hosting.Box;

interface

uses
  System.SysUtils,
  System.Types,
  Winapi.Windows,
  Vcl.ExtCtrls,
  ToolsAPI.Editor,
  Atlas.ToolsApi.Editor.Surfaces,
  Atlas.IDE.Editor.MultiCursor.Contract,
  Atlas.Plugin.Editor.Contract;

type
  TAtlasIdeCaretBox = class
  private const
    /// <summary>Takt, in dem der Editor beim Ziehen über den Rand mitläuft (ms).</summary>
    cScrollMs = 60;
    /// <summary>Breite der gezeichneten künftigen Marken in Pixeln.</summary>
    cCaretWidth = 2;
  private type
    {$SCOPEDENUMS ON}
    TPhase = (Idle, Pending, Dragging);
    {$SCOPEDENUMS OFF}
  private class var
    /// <summary>Rahmen des laufenden Editorteils (für die Tasten); nil ohne.</summary>
    FCurrent: TAtlasIdeCaretBox;
  private
    FRules: IAtlasMultiCursorRules;
    FSession: IAtlasMultiCursorSession;
    FBusy: TFunc<Boolean>;
    FSurfaceOf: TAtlasEditSurfaceFactory;
    FPhase: TPhase;
    FWindow: HWND;
    FDown: TPoint;
    FFileName: string;
    FSurface: IAtlasEditSurface;
    FTabWidth: Integer;
    FBox: TAtlasCaretBox;
    FPreview: TAtlasCarets;
    FScroll: TTimer;
    FKeyBox: TAtlasCaretBox;
    FKeyCarets: TAtlasCarets;
    /// <summary>Maustaste gedrückt: mit der Zusatztaste beginnt Atlas Klick bzw. Rahmen, ein einfacher Klick beendet
    /// die Marken.</summary>
    procedure Down(const AMsg: TMsg; var AHandled: Boolean);
    /// <summary>Maus bewegt: ab der Ziehschwelle wird aus dem Klick ein Rahmen, der der Maus folgt.</summary>
    procedure Moved(const AMsg: TMsg; var AHandled: Boolean);
    /// <summary>Maustaste losgelassen: ohne Ziehen Marke setzen bzw. entfernen, nach dem Ziehen die Marken des Rahmens
    /// setzen.</summary>
    procedure Up(var AHandled: Boolean);
    /// <summary>Ende des Rahmens zum Punkt APoint (Client von FWindow); oben bzw. unten außerhalb läuft der Editor
    /// eine Zeile mit.</summary>
    procedure Track(const APoint: TPoint);
    /// <summary>Takt beim Ziehen über den Rand: Rahmen zur Maus nachführen, damit der Editor mitläuft.</summary>
    procedure ScrollTick(Sender: TObject);
    /// <summary>Ziehen beenden: Maus freigeben, Takt aus, Rahmen nicht mehr zeigen.</summary>
    procedure Stop;
    /// <summary>Künftige Marken des Rahmens ABox im aktuellen Puffer.</summary>
    function Preview(const ABox: TAtlasCaretBox): TAtlasCarets;
    /// <summary>Rahmen für die Tasten: der letzte, solange der Cursor an seiner Hauptmarke steht, sonst neu am
    /// Cursor.</summary>
    function KeyStart(const ASurface: IAtlasEditSurface): TAtlasCaretBox;
  public
    /// <summary>ARules rechnet den Rahmen, ASession setzt die Marken, ABusy: Vervollständigung offen oder
    /// Platzhalter-Modus aktiv? ASurfaceOf liefert den Puffer einer Ansicht.</summary>
    constructor Create(const ARules: IAtlasMultiCursorRules; const ASession: IAtlasMultiCursorSession;
      const ABusy: TFunc<Boolean>; const ASurfaceOf: TAtlasEditSurfaceFactory);
    destructor Destroy; override;
    /// <summary>editor.multiCursor und editor.multiCursor.box an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>WM_LBUTTONDOWN, WM_MOUSEMOVE und WM_LBUTTONUP aus Application.OnMessage; AHandled, wenn Atlas die
    /// Nachricht behält.</summary>
    procedure HandleMouse(const AMsg: TMsg; var AHandled: Boolean);
    /// <summary>Wird gerade ein Rahmen gezogen?</summary>
    function Dragging: Boolean;
    /// <summary>Rahmen und künftige Marken in der Zeile von AContext (plsEndPaint).</summary>
    procedure Paint(const AContext: INTACodeEditorPaintContext; const ARect: TRect);
    /// <summary>Taste keys.multiCursor.box*: Rahmen ab dem Cursor um AMove ändern und Marken setzen; False gibt die
    /// Taste an die IDE (abgeschaltet, gesperrt, kein Editor).</summary>
    function Step(AMove: TAtlasCaretMove): Boolean;
    /// <summary>Step am Rahmen des laufenden Editorteils; False ohne.</summary>
    class function TryStep(AMove: TAtlasCaretMove): Boolean; static;
  end;

implementation

uses
  System.Math,
  System.Classes,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Graphics,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Editor.MultiCursor.Hosting.Settings;

/// <summary>Setzt ein Klick mit AShift eine Marke (editor.multiCursorModifier, Funktion an)?</summary>
function ClickWanted(const ARules: IAtlasMultiCursorRules; AShift: TShiftState): Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasEditorSettings.Current;
  Result := ARules.ClickWanted(AShift,
    TAtlasMultiCursorSettings.From(mSettings).MultiCursorModifier = TAtlasMultiCursorSettings.cMultiCursorModifierCtrl,
    mSettings.Enabled and mSettings.MultiCursor);
end;

function ShortLines: TAtlasBoxShortLines;
begin
  Result := TAtlasBoxShortLines.LineEnd;
  if TAtlasMultiCursorSettings.Current.MultiCursorBoxShortLines =
    TAtlasMultiCursorSettings.cMultiCursorBoxShortLinesSkip then
  begin
    Result := TAtlasBoxShortLines.Skip;
  end;
end;

function PointOf(const AMsg: TMsg): TPoint;
begin
  Result := Point(SmallInt(LoWord(Cardinal(AMsg.lParam))), SmallInt(HiWord(Cardinal(AMsg.lParam))));
end;

/// <summary>Datei, Zeile und Anzeigespalte (0-basiert) des Editors AWindow am Punkt APoint; False außerhalb des
/// Textes.</summary>
function PointAt(AWindow: HWND; const APoint: TPoint; out AFileName: string; out ALine, AColumn: Integer): Boolean;
var
  mServices: INTACodeEditorServices;
  mState: INTACodeEditorState;
  mVisibleLine, mColumn: Integer;
begin
  Result := False;
  AFileName := '';
  ALine := -1;
  AColumn := 0;
  mColumn := 0;
  if not Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    Exit;
  end;
  mState := mServices.EditorState[FindControl(AWindow)];
  if (mState = nil) or not mState.PointToCharacterPos(APoint, mColumn, mVisibleLine) then
  begin
    Exit;
  end;
  ALine := mState.LineState[mVisibleLine].LogicalLineNum - 1;
  Result := (ALine >= 0) and (mState.View <> nil) and (mState.View.Buffer <> nil);
  if Result then
  begin
    AFileName := mState.View.Buffer.FileName;
    AColumn := Max(0, mColumn - 1);
  end;
end;

/// <summary>Zeilen ABox.TopLine bis ABox.BottomLine von ASurface.</summary>
function LinesOf(const ASurface: IAtlasEditSurface; const ABox: TAtlasCaretBox): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ABox.BottomLine - ABox.TopLine + 1);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := ASurface.LineText(ABox.TopLine + mIndex);
  end;
end;

/// <summary>Linke Kante der Anzeigespalte AColumn (0-basiert) in der Zeile von AContext.</summary>
function ColumnLeft(const AContext: INTACodeEditorPaintContext; AColumn: Integer): Integer;
begin
  Result := AContext.EditorState.GetCharacterPosPx(AColumn + 1, AContext.EditorLineNum).Left;
end;

function SameCaret(const A, B: TAtlasCaret): Boolean;
begin
  Result := (A.Line = B.Line) and (A.Character = B.Character) and (A.AnchorLine = B.AnchorLine) and
    (A.AnchorCharacter = B.AnchorCharacter);
end;

{ TAtlasIdeCaretBox }

constructor TAtlasIdeCaretBox.Create(const ARules: IAtlasMultiCursorRules; const ASession: IAtlasMultiCursorSession;
  const ABusy: TFunc<Boolean>;
  const ASurfaceOf: TAtlasEditSurfaceFactory);
begin
  inherited Create;
  FRules := ARules;
  FSession := ASession;
  FBusy := ABusy;
  FSurfaceOf := ASurfaceOf;
  FScroll := TTimer.Create(nil);
  FScroll.Enabled := False;
  FScroll.Interval := cScrollMs;
  FScroll.OnTimer := ScrollTick;
  FCurrent := Self;
end;

destructor TAtlasIdeCaretBox.Destroy;
begin
  if FCurrent = Self then
  begin
    FCurrent := nil;
  end;
  if FPhase <> TPhase.Idle then
  begin
    ReleaseCapture;
  end;
  FreeAndNil(FScroll);
  FSurface := nil;
  FSession := nil;
  FRules := nil;
  inherited;
end;

class function TAtlasIdeCaretBox.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasEditorSettings.Current;
  Result := mSettings.Enabled and mSettings.MultiCursor and mSettings.MultiCursorBox;
end;

procedure TAtlasIdeCaretBox.HandleMouse(const AMsg: TMsg; var AHandled: Boolean);
begin
  case AMsg.message of
    WM_LBUTTONDOWN:
      Down(AMsg, AHandled);
    WM_MOUSEMOVE:
      Moved(AMsg, AHandled);
    WM_LBUTTONUP:
      Up(AHandled);
  end;
end;

procedure TAtlasIdeCaretBox.Down(const AMsg: TMsg; var AHandled: Boolean);
var
  mShift: TShiftState;
  mLine, mColumn: Integer;
begin
  if not TAtlasEditorBuffer.IsEditorWindow(AMsg.hwnd) then
  begin
    Exit;
  end;
  mShift := TAtlasKeyHook.CurrentShift;
  if not ClickWanted(FRules, mShift) or (Assigned(FBusy) and FBusy()) then
  begin
    // Ein einfacher Klick beendet die Zusatzmarken; der Klick selbst gehört der IDE.
    if FSession.Active and (mShift = []) then
    begin
      FSession.Finish;
    end;
    Exit;
  end;
  FSurface := FSurfaceOf(TAtlasEditorBuffer.ActiveView);
  if (FSurface = nil) or not PointAt(AMsg.hwnd, PointOf(AMsg), FFileName, mLine, mColumn) then
  begin
    Exit;
  end;
  FTabWidth := FSurface.TabWidth;
  FWindow := AMsg.hwnd;
  FDown := PointOf(AMsg);
  FBox := TAtlasCaretBox.At(mLine, mColumn);
  FPreview := nil;
  FPhase := TPhase.Pending;
  SetCapture(FWindow);
  AHandled := True;
end;

procedure TAtlasIdeCaretBox.Moved(const AMsg: TMsg; var AHandled: Boolean);
var
  mPoint: TPoint;
begin
  if FPhase = TPhase.Idle then
  begin
    Exit;
  end;
  AHandled := True;
  mPoint := PointOf(AMsg);
  if (FPhase = TPhase.Pending) and ((Abs(mPoint.X - FDown.X) < GetSystemMetrics(SM_CXDRAG)) and
    (Abs(mPoint.Y - FDown.Y) < GetSystemMetrics(SM_CYDRAG)) or not Enabled) then
  begin
    Exit;
  end;
  FPhase := TPhase.Dragging;
  Track(mPoint);
end;

procedure TAtlasIdeCaretBox.Up(var AHandled: Boolean);
var
  mPhase: TPhase;
  mText: string;
begin
  mPhase := FPhase;
  if mPhase = TPhase.Idle then
  begin
    Exit;
  end;
  AHandled := True;
  Stop;
  if mPhase = TPhase.Pending then
  begin
    mText := FSurface.LineText(FBox.StartLine);
    FSession.Toggle(FSurface, FFileName, FBox.StartLine,
      Min(TLspSession.ColumnToIndex(mText, FBox.StartColumn + 1, FTabWidth), Length(mText)));
  end
  else if Length(FPreview) > 0 then
  begin
    FSession.Place(FSurface, FPreview);
  end;
  FPreview := nil;
  FSurface := nil;
end;

procedure TAtlasIdeCaretBox.Track(const APoint: TPoint);
var
  mClient: TRect;
  mView: IOTAEditView;
  mFileName: string;
  mLine, mColumn: Integer;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or (mView.Buffer = nil) or not GetClientRect(FWindow, mClient) then
  begin
    Exit;
  end;
  if PointAt(FWindow, Point(EnsureRange(APoint.X, 0, mClient.Right - 1), EnsureRange(APoint.Y, 0,
    mClient.Bottom - 1)), mFileName, mLine, mColumn) and TPathKeys.Same(mFileName, FFileName) then
  begin
    FBox.StopLine := mLine;
    FBox.StopColumn := mColumn;
  end;
  // Über den Rand: eine Zeile mitlaufen, solange die Maus draußen ist (ScrollTick).
  FScroll.Enabled := (APoint.Y < 0) or (APoint.Y >= mClient.Bottom);
  if APoint.Y < 0 then
  begin
    FBox.StopLine := Max(0, mView.TopRow - 2);
    mView.SetTopLeft(Max(1, mView.TopRow - 1), mView.LeftColumn);
  end
  else if APoint.Y >= mClient.Bottom then
  begin
    FBox.StopLine := Min(mView.Buffer.GetLinesInBuffer - 1, mView.TopRow + mView.ViewSize.cy - 1);
    mView.SetTopLeft(mView.TopRow + 1, mView.LeftColumn);
  end;
  FPreview := Preview(FBox);
  TAtlasIdeEditorRefresh.InvalidateCurrent;
end;

procedure TAtlasIdeCaretBox.ScrollTick(Sender: TObject);
var
  mPoint: TPoint;
begin
  if (FPhase <> TPhase.Dragging) or not GetCursorPos(mPoint) or not ScreenToClient(FWindow, mPoint) then
  begin
    FScroll.Enabled := False;
    Exit;
  end;
  Track(mPoint);
end;

procedure TAtlasIdeCaretBox.Stop;
begin
  FPhase := TPhase.Idle;
  FScroll.Enabled := False;
  if GetCapture = FWindow then
  begin
    ReleaseCapture;
  end;
  TAtlasIdeEditorRefresh.InvalidateCurrent;
end;

function TAtlasIdeCaretBox.Preview(const ABox: TAtlasCaretBox): TAtlasCarets;
begin
  Result := FRules.Box(LinesOf(FSurface, ABox), ABox, FTabWidth, ShortLines);
end;

function TAtlasIdeCaretBox.Dragging: Boolean;
begin
  Result := FPhase = TPhase.Dragging;
end;

procedure TAtlasIdeCaretBox.Paint(const AContext: INTACodeEditorPaintContext; const ARect: TRect);
var
  mLine, mLeft, mRight, mSaved: Integer;
  mDC: HDC;
  mBrush: HBRUSH;
  mCaret: TAtlasCaret;
  mText: string;
begin
  mLine := AContext.LogicalLineNum - 1;
  if not Dragging or not TPathKeys.Same(AContext.FileName, FFileName) or (mLine < FBox.TopLine) or
    (mLine > FBox.BottomLine) then
  begin
    Exit;
  end;
  mLeft := ColumnLeft(AContext, Min(FBox.StartColumn, FBox.StopColumn));
  mRight := ColumnLeft(AContext, Max(FBox.StartColumn, FBox.StopColumn));
  mText := FSurface.LineText(mLine);
  mDC := AContext.Canvas.Handle;
  mSaved := SaveDC(mDC);
  mBrush := CreateSolidBrush(COLORREF(ColorToRGB(TColor(TAtlasIdeStyle.Colors.Accent))));
  try
    FillRect(mDC, TRect.Create(mLeft, ARect.Top, mLeft + 1, ARect.Bottom), mBrush);
    FillRect(mDC, TRect.Create(mRight, ARect.Top, mRight + 1, ARect.Bottom), mBrush);
    if mLine = FBox.TopLine then
    begin
      FillRect(mDC, TRect.Create(mLeft, ARect.Top, mRight + 1, ARect.Top + 1), mBrush);
    end;
    if mLine = FBox.BottomLine then
    begin
      FillRect(mDC, TRect.Create(mLeft, ARect.Bottom - 1, mRight + 1, ARect.Bottom), mBrush);
    end;
    for mCaret in FPreview do
    begin
      if mCaret.Line = mLine then
      begin
        mLeft := ColumnLeft(AContext, TLspSession.IndexToColumn(mText, mCaret.Character, FTabWidth) - 1);
        FillRect(mDC, TRect.Create(mLeft, ARect.Top, mLeft + cCaretWidth, ARect.Bottom), mBrush);
      end;
    end;
  finally
    DeleteObject(mBrush);
    RestoreDC(mDC, mSaved);
  end;
end;

function TAtlasIdeCaretBox.KeyStart(const ASurface: IAtlasEditSurface): TAtlasCaretBox;
var
  mLine, mCharacter, mAnchorLine, mAnchorCharacter: Integer;
begin
  ASurface.ReadSelection(mAnchorLine, mAnchorCharacter, mLine, mCharacter);
  if (Length(FKeyCarets) > 0) and TPathKeys.Same(ASurface.FileName, FFileName) and
    SameCaret(FKeyCarets[0], TAtlasCaret.Range(mAnchorLine, mAnchorCharacter, mLine, mCharacter)) then
  begin
    Result := FKeyBox;
    Exit;
  end;
  FFileName := ASurface.FileName;
  Result := TAtlasCaretBox.At(mLine, TLspSession.IndexToColumn(ASurface.LineText(mLine), mCharacter,
    ASurface.TabWidth) - 1);
end;

function TAtlasIdeCaretBox.Step(AMove: TAtlasCaretMove): Boolean;
var
  mView: IOTAEditView;
  mCarets: TAtlasCarets;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  FSurface := FSurfaceOf(mView);
  Result := (FSurface <> nil) and Enabled and not (Assigned(FBusy) and FBusy()) and (FPhase = TPhase.Idle) and
    not FSurface.IsReadOnly;
  if not Result then
  begin
    FSurface := nil;
    Exit;
  end;
  FTabWidth := FSurface.TabWidth;
  FKeyBox := FRules.BoxMoved(KeyStart(FSurface), AMove, mView.Buffer.GetLinesInBuffer);
  mCarets := Preview(FKeyBox);
  if (Length(mCarets) > 0) and FSession.Place(FSurface, mCarets) then
  begin
    FKeyCarets := FSession.Carets;
  end;
  FSurface := nil;
end;

class function TAtlasIdeCaretBox.TryStep(AMove: TAtlasCaretMove): Boolean;
begin
  Result := (FCurrent <> nil) and FCurrent.Step(AMove);
end;

end.
