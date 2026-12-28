/// <summary>Marken des Moduls Tests hinter dem Zeilenende im Editor: Takt, Zeichnen und Klicks für ein
/// IAtlasTestsLensModel.</summary>
/// <remarks>
/// Marken des Moduls Tests hinter dem Zeilenende im Editor (Code Lens „Test ausführen“ #69, #585, „getestet von“
/// #1778, „n von m Methoden getestet“ #1783); Stand, Beschriftung und Klick bestimmt ein IAtlasTestsLensModel:
/// - Takt: Ein Zeitgeber meldet dem Modell den oberen Editor (Datei und Text, nur .pas).
/// - Zeichnen: am Ende jeder Zeile mit einer Marke ihre Knöpfe von links nach rechts (TAtlasLineEndSlot: hinter
///   Fehlertext und anderen Marken der Zeile), unter der Sicherung; die Rechtecke werden je Marke gemerkt und als
///   gezeichnetes Element gemeldet (Ausblenden am Element #628, Anker vom Modell).
/// - Klick: Linksklick ohne Umschalt und Alt in einen Knopf, solange die Marke noch dort steht (gleiche Datei, nicht
///   gescrollt), geht mit Strg als Liste an das Modell.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.Lens;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Tests.Testing.Contract.Lens,
  Atlas.IDE.Tests.Testing.Hosting.LensLayout;

type
  /// <summary>Zeichnen der Knöpfe hinter dem Zeilenende.</summary>
  TAtlasIdeLensPill = class
  private const
    /// <summary>Anteil der Farbe des Stands an Schrift, Rahmen und Fläche der Marke.</summary>
    cTextMix = 0.85;
    cPenMix = 0.35;
    cBrushMix = 0.12;
    /// <summary>Rundung der Ecken in Punkten.</summary>
    cCorner = 6;
  public
    /// <summary>Schrift der Marke: einen Punkt kleiner, unterstrichen; AItalic für einen veralteten Stand.</summary>
    class procedure Prepare(ACanvas: TCanvas; AItalic: Boolean); static;
    /// <summary>Eine Marke ab ALeft in der Farbe ATone auf dem Hintergrund ABack; liefert ihr Rechteck.</summary>
    class function Draw(ACanvas: TCanvas; const ARow: TRect; const ACaption: string; ATone, ABack: TAtlasColor;
      ALeft: Integer): TRect; static;
    /// <summary>Hintergrundfarbe des Editors an (AX, AY).</summary>
    class function BackgroundAt(ACanvas: TCanvas; AX, AY: Integer): TAtlasColor; static;
    /// <summary>APaint mit gesichertem Stift, Pinsel und Schrift der Leinwand; Ausnahmen meldet die Sicherung
    /// (Zeichnen darf die IDE nie stören).</summary>
    class procedure Guarded(ACanvas: TCanvas; const APaint: TProc); static;
    /// <summary>APaint hinter dem Ende der Zeile ARow (Text ALine) auf dem Platz von AOwner (TAtlasLineEndSlot:
    /// hinter Fehlertext und anderen Marken dieser Zeile, nicht darüber), gesichert wie Guarded. APaint bekommt die
    /// linke Kante und liefert die rechte.</summary>
    class procedure PaintAtLineEnd(AOwner: TObject; const AContext: INTACodeEditorPaintContext; const ARow: TRect;
      const ALine: string; const APaint: TFunc<Integer, Integer>); static;
  end;

  TAtlasIdeTestsLens = class
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;

    /// <summary>Gezeichnete Rechtecke der Knöpfe einer Marke und die oberste sichtbare Zeile dabei.</summary>
    TPainted = record
      Rects: TAtlasTestLensRects;
      TopRow: Integer;
    end;
  private const
    // Takt, in dem die Anzeige dem aktiven Editor folgt.
    cTickMs = 250;
  private
    FModel: IAtlasTestsLensModel;
    FElements: IAtlasEditorElements;
    FElement: TAtlasDrawnElement;
    FTimer: TTimer;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FPainted: TArray<TPainted>;
    /// <summary>Datei, zu der FPainted gehört.</summary>
    FPaintedFile: string;
    /// <summary>Takt: dem Modell den oberen Editor melden (Datei und Text, nur .pas).</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Nach dem Zeichnen einer Zeile ihre Knöpfe hinter das Zeilenende zeichnen.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Marke der Zeile von AContext, -1 ohne (aus, andere Datei, verschoben, ausgeblendet).</summary>
    function LineItem(const AContext: INTACodeEditorPaintContext; out ALine: string;
      out AItem: TAtlasTestLensItem): Integer;
    /// <summary>Knöpfe AItem der Marke AIndex ab ALeft; liefert die rechte Kante.</summary>
    function PaintItem(AIndex: Integer; const AItem: TAtlasTestLensItem; const ARow: TRect;
      const AContext: INTACodeEditorPaintContext; ALeft: Integer): Integer;
    /// <summary>Gemerkte Rechtecke passend zu den Marken des Modells (neue Datei oder Zahl: leer).</summary>
    procedure SyncPainted;
    /// <summary>Linksklick auf einen Knopf einer Marke an das Modell melden.</summary>
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Marke unter (X, Y) und ihr Knopf AButton. -1 ohne.</summary>
    function HitAt(AX, AY: Integer; out AButton: TAtlasTestLensButton): Integer;
    /// <summary>Ist die Marke AAnchor in AFileName am Element ausgeblendet?</summary>
    function Hidden(const AFileName, AAnchor: string): Boolean;
  public
    /// <summary>AModel bestimmt die Marken, AElements meldet gezeichnete Elemente (nil = keins), AElement ist ihre
    /// Art für das Ausblenden.</summary>
    constructor Create(const AModel: IAtlasTestsLensModel; const AElements: IAtlasEditorElements;
      AElement: TAtlasDrawnElement);
    destructor Destroy; override;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Editor.Hide,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Theme.Style;

/// <summary>Farbe zur Farbe ATone des Modells.</summary>
function ColorOf(const AColors: TAtlasColors; ATone: TAtlasTestLensTone): TAtlasColor;
begin
  case ATone of
    TAtlasTestLensTone.Muted:
      Result := AColors.Muted;
    TAtlasTestLensTone.Passed:
      Result := AColors.Add;
    TAtlasTestLensTone.Failed:
      Result := AColors.Error;
    TAtlasTestLensTone.Warn:
      Result := AColors.Warn;
  else
    Result := AColors.Accent;
  end;
end;

/// <summary>Zeigt der obere Editor noch AFileName ab der obersten Zeile ATopRow (Marke nicht verschoben)?</summary>
function ShownAt(const AFileName: string; ATopRow: Integer): Boolean;
var
  mView: IOTAEditView;
begin
  mView := TAtlasEditorBuffer.TopView;
  Result := (mView <> nil) and (mView.Buffer <> nil) and TPathKeys.Same(mView.Buffer.FileName, AFileName) and
    (mView.TopRow = ATopRow);
end;

{ TAtlasIdeLensPill }

class procedure TAtlasIdeLensPill.Prepare(ACanvas: TCanvas; AItalic: Boolean);
begin
  ACanvas.Font.Size := TAtlasTestLensLayout.PillFontSize(ACanvas.Font.Size);
  ACanvas.Font.Style := [fsUnderline];
  if AItalic then
  begin
    ACanvas.Font.Style := [fsUnderline, fsItalic];
  end;
end;

class function TAtlasIdeLensPill.Draw(ACanvas: TCanvas; const ARow: TRect; const ACaption: string; ATone,
  ABack: TAtlasColor; ALeft: Integer): TRect;
begin
  ACanvas.Font.Color := TColor(TAtlasColorMath.Mix(ATone, ABack, cTextMix));
  ACanvas.Pen.Color := TColor(TAtlasColorMath.Mix(ATone, ABack, cPenMix));
  ACanvas.Brush.Color := TColor(TAtlasColorMath.Mix(ATone, ABack, cBrushMix));
  Result := TAtlasTestLensLayout.PillRect(ARow, ALeft, ACanvas.TextWidth(ACaption), ACanvas.TextHeight('Xg'));
  ACanvas.Brush.Style := bsSolid;
  ACanvas.RoundRect(Result.Left, Result.Top, Result.Right, Result.Bottom, cCorner, cCorner);
  ACanvas.Brush.Style := bsClear;
  ACanvas.TextOut(Result.Left + TAtlasTestLensLayout.cPillPadding, Result.Top + 1, ACaption);
end;

class function TAtlasIdeLensPill.BackgroundAt(ACanvas: TCanvas; AX, AY: Integer): TAtlasColor;
begin
  Result := TAtlasIdeStyle.SampleBack(ACanvas, AX, AY);
end;

class procedure TAtlasIdeLensPill.Guarded(ACanvas: TCanvas; const APaint: TProc);
var
  mOldFont: TFont;
  mOldBrush: TBrush;
  mOldPen: TPen;
begin
  try
    mOldFont := TFont.Create;
    try
      mOldFont.Assign(ACanvas.Font);
      mOldBrush := TBrush.Create;
      try
        mOldBrush.Assign(ACanvas.Brush);
        mOldPen := TPen.Create;
        try
          mOldPen.Assign(ACanvas.Pen);
          APaint();
        finally
          ACanvas.Pen.Assign(mOldPen);
          mOldPen.Free;
        end;
      finally
        ACanvas.Brush.Assign(mOldBrush);
        mOldBrush.Free;
      end;
    finally
      ACanvas.Font.Assign(mOldFont);
      mOldFont.Free;
    end;
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.CodeLens, E);
  end;
end;

class procedure TAtlasIdeLensPill.PaintAtLineEnd(AOwner: TObject; const AContext: INTACodeEditorPaintContext;
  const ARow: TRect; const ALine: string; const APaint: TFunc<Integer, Integer>);
var
  mOwner: TObject;
  mContext: INTACodeEditorPaintContext;
  mRow: TRect;
  mLine: string;
  mPaint: TFunc<Integer, Integer>;
begin
  mOwner := AOwner;
  mContext := AContext;
  mRow := ARow;
  mLine := ALine;
  mPaint := APaint;
  // Auch die Lage der Marke unter der Sicherung: Zeichnen darf die IDE nie stören.
  Guarded(AContext.Canvas,
    procedure
    var
      mSlot: TAtlasLineEndSlot;
      mClip: TAtlasEditorCodeClip;
    begin
      mSlot := TAtlasLineEndSlot.Take(mOwner, mContext, mRow, mLine);
      // Nach waagrechtem Bildlauf nicht über Zeilennummern und Rinnenspalten.
      mClip := TAtlasEditorCodeClip.Enter(mContext, mRow);
      try
        mSlot.Done(mPaint(mSlot.Left));
      finally
        mClip.Leave;
      end;
    end);
end;

{ TAtlasIdeTestsLens.TEvents }

function TAtlasIdeTestsLens.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents, cevMouseEvents];
end;

function TAtlasIdeTestsLens.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasIdeTestsLens }

constructor TAtlasIdeTestsLens.Create(const AModel: IAtlasTestsLensModel; const AElements: IAtlasEditorElements;
  AElement: TAtlasDrawnElement);
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FModel := AModel;
  FElements := AElements;
  FElement := AElement;
  FIndex := -1;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  FEvents.OnEditorMouseDown := EditorMouseDown;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TAtlasIdeTestsLens.Destroy;
var
  mServices: INTACodeEditorServices;
  mShowing: Boolean;
begin
  FTimer.Free;
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  if FEvents <> nil then
  begin
    FEvents.OnEditorPaintLine := nil;
    FEvents.OnEditorMouseDown := nil;
  end;
  FEventsRef := nil;
  mShowing := (FModel <> nil) and FModel.Showing;
  FModel := nil;
  FElements := nil;
  FPainted := nil;
  if mShowing then
  begin
    TAtlasIdeEditorRefresh.RepaintTop;
  end;
  inherited Destroy;
end;

procedure TAtlasIdeTestsLens.Tick(Sender: TObject);
var
  mView: IOTAEditView;
  mFileName, mText: string;
begin
  try
    mFileName := '';
    mText := '';
    mView := TAtlasEditorBuffer.TopView;
    if (mView <> nil) and (mView.Buffer <> nil) and SameText(ExtractFileExt(mView.Buffer.FileName), '.pas') then
    begin
      mFileName := mView.Buffer.FileName;
      mText := TAtlasEditorSnapshots.Get(mView).Text;
    end;
    FModel.Tick(mFileName, mText);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.CodeLens, E);
  end;
end;

function TAtlasIdeTestsLens.Hidden(const AFileName, AAnchor: string): Boolean;
begin
  Result := (FElements <> nil) and FElements.Hidden(FElement, AFileName, AAnchor);
end;

procedure TAtlasIdeTestsLens.PaintLine(const Rect: TRect; const Stage: TPaintLineStage;
  const BeforeEvent: Boolean; var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mLine: string;
  mIndex: Integer;
  mItem: TAtlasTestLensItem;
  mRow: TRect;
  mContext: INTACodeEditorPaintContext;
begin
  if BeforeEvent or (Stage <> plsEndPaint) or (Context = nil) or not FModel.Showing then
  begin
    Exit;
  end;
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasIdeEditorCover.Covers(Rect, Context) then
  begin
    Exit;
  end;
  try
    mIndex := LineItem(Context, mLine, mItem);
    if mIndex < 0 then
    begin
      Exit;
    end;
    mRow := Rect;
    mContext := Context;
    TAtlasIdeLensPill.PaintAtLineEnd(Self, Context, Rect, mLine,
      function(ALeft: Integer): Integer
      begin
        Result := PaintItem(mIndex, mItem, mRow, mContext, ALeft);
      end);
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.CodeLens, E);
  end;
end;

procedure TAtlasIdeTestsLens.SyncPainted;
begin
  if (Length(FPainted) <> FModel.Count) or not TPathKeys.Same(FPaintedFile, FModel.FileName) then
  begin
    FPainted := nil;
    SetLength(FPainted, FModel.Count);
    FPaintedFile := FModel.FileName;
  end;
end;

function TAtlasIdeTestsLens.LineItem(const AContext: INTACodeEditorPaintContext; out ALine: string;
  out AItem: TAtlasTestLensItem): Integer;
var
  mLineState: INTACodeEditorLineState;
begin
  ALine := '';
  AItem := Default(TAtlasTestLensItem);
  Result := -1;
  mLineState := AContext.LineState;
  if not FModel.Wanted or not TPathKeys.Same(AContext.FileName, FModel.FileName) or (mLineState = nil) or
    (AContext.EditView = nil) or (AContext.EditView.Buffer = nil) then
  begin
    Exit;
  end;
  SyncPainted;
  ALine := mLineState.Text;
  Result := FModel.ItemAt(AContext.LogicalLineNum - 1, ALine);
  if (Result < 0) or (Result > High(FPainted)) then
  begin
    Exit(-1);
  end;
  AItem := FModel.Item(Result);
  // Ausgeblendet am Element (#628): Anker vom Modell.
  if Hidden(AContext.FileName, AItem.Anchor) then
  begin
    FPainted[Result].Rects := Default(TAtlasTestLensRects);
    Result := -1;
  end;
end;

function TAtlasIdeTestsLens.PaintItem(AIndex: Integer; const AItem: TAtlasTestLensItem; const ARow: TRect;
  const AContext: INTACodeEditorPaintContext; ALeft: Integer): Integer;
var
  mCanvas: TCanvas;
  mBack: TAtlasColor;
  mColors: TAtlasColors;
  mButton: TAtlasTestLensButton;
  mLeft: Integer;
  mRect: TRect;
begin
  mCanvas := AContext.Canvas;
  mBack := TAtlasIdeLensPill.BackgroundAt(mCanvas, ALeft, ARow.Top + 1);
  mColors := TAtlasColors.ForBackground(mBack);
  FPainted[AIndex].Rects := Default(TAtlasTestLensRects);
  FPainted[AIndex].TopRow := AContext.EditView.TopRow;
  // Veraltet (#1770): alter Stand kursiv.
  TAtlasIdeLensPill.Prepare(mCanvas, AItem.Italic);
  mLeft := ALeft;
  for mButton := Low(TAtlasTestLensButton) to High(TAtlasTestLensButton) do
  begin
    if AItem.Pills[mButton].Caption = '' then
    begin
      Continue;
    end;
    mRect := TAtlasIdeLensPill.Draw(mCanvas, ARow, AItem.Pills[mButton].Caption,
      ColorOf(mColors, AItem.Pills[mButton].Tone), mBack, mLeft);
    FPainted[AIndex].Rects[mButton] := mRect;
    mLeft := mRect.Right + TAtlasTestLensLayout.cPillGap;
    if FElements <> nil then
    begin
      FElements.Painted(TAtlasHideTarget.Create(FElement, AContext.FileName, AItem.Line, AItem.Anchor), mRect,
        FPainted[AIndex].TopRow, ARow.Height);
    end;
  end;
  Result := TAtlasTestLensLayout.RightOf(FPainted[AIndex].Rects, ALeft);
end;

function TAtlasIdeTestsLens.HitAt(AX, AY: Integer; out AButton: TAtlasTestLensButton): Integer;
var
  mIndex: Integer;
  mButton: TAtlasTestLensButton;
begin
  Result := -1;
  AButton := TAtlasTestLensButton.Run;
  for mIndex := 0 to High(FPainted) do
  begin
    if TAtlasTestLensLayout.Hit(FPainted[mIndex].Rects, Point(AX, AY), mButton) then
    begin
      Result := mIndex;
      AButton := mButton;
    end;
  end;
end;

procedure TAtlasIdeTestsLens.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  mHit: Integer;
  mButton: TAtlasTestLensButton;
begin
  if (Button <> mbLeft) or (Shift * [ssShift, ssAlt] <> []) or not FModel.Showing or not FModel.Wanted then
  begin
    Exit;
  end;
  SyncPainted;
  if Length(FPainted) = 0 then
  begin
    Exit;
  end;
  mHit := HitAt(X, Y, mButton);
  // Nur, wenn die Marke noch dort steht: gleiche Datei, nicht gescrollt.
  if (mHit >= 0) and ShownAt(FModel.FileName, FPainted[mHit].TopRow) then
  begin
    FModel.Click(mHit, mButton, ssCtrl in Shift, Editor.ClientToScreen(Point(X, Y)));
  end;
end;

end.
