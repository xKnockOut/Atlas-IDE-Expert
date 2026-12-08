unit Atlas.IDE.Editor.Gutter.Hosting.Column;

// Atlas-Spalte in der Zeilenleiste (#768): eine eigene Spalte der Rinne über
// INTACodeEditorServices280.RequestGutterColumn rechts neben den
// Zeilennummern (gclAfterLineNumbers). Haltepunkte, Lesezeichen, Faltung und
// die Marken von TAtlasIdeGutterMarks behalten ihre Plätze; aus = Spalte weg.
// - Symbol je Zeile nach Vorrang (TAtlasGutterColumn.Choose): Problem aus
//   TAtlasProblemsController (✕ Fehler, ▲ Warnung, ● Hinweis), Glühbirne ◆
//   für Code-Aktionen der Cursorzeile (nach einer Tipp-Pause beim Server
//   erfragt, kurze Wartezeit), ↑ überschreibt bzw. ↓ wird überschrieben aus
//   atlas.server.overrideMarks (nur, wenn der Server ohnehin läuft, je Datei
//   und Textstand gemerkt). Zeigt das vorderste Editorfenster den Designer
//   oder die Willkommensseite statt Code, fragt die Spalte den Server nicht
//   (TAtlasIdeGutterColumnState.FetchDue).
// - Farben aus dem Grund der Rinne (hell/dunkel), Breite aus der Zeilenhöhe:
//   Ändert sich die Schrift oder die Skalierung, fordert der Zeitgeber die
//   Spalte in der neuen Breite an.
// - Überfahren zeigt nach HoverMs die Tafel des Symbols (TAtlasTitledTip). Sie
//   bleibt wie der Hover im Text kurz stehen, wenn die Maus Symbol und Tafel
//   verlässt (TAtlasSymbolTipLeave), damit sie die Links erreicht. Ein
//   Klick auf ✕/▲/● zeigt Meldung, Code und die Korrekturen des Servers als
//   Links („Alle Code-Aktionen …“ dahinter), auf ◆ öffnet er die
//   Code-Aktionen der Zeile, auf ↑/↓ springt er zur Methode bzw. listet bei
//   mehreren die Methoden mit Datei und Zeile.
// Abschaltbar über editor.gutterColumn (auch als Schnellschalter) und je Art
// über editor.gutterColumn.problems, .codeActions, .overrides; ausblendbar am
// Element (#628). Sicherung über TAtlasFeature.GutterColumn (#493). Nur im
// Hauptthread.

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.ExtCtrls,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Editor.GutterColumn,
  Atlas.Plugin.Lsp.Session,
  Atlas.Vcl.Popup.TitledTip,
  Atlas.ToolsApi.Editor.CloseRules,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Editor.Gutter.Hosting.ColumnState;

type
  /// <summary>Code-Aktion anwenden; kommt von der Komposition, damit Editor nicht von Commands abhängt.</summary>
  TAtlasGutterColumnApplyProc = reference to procedure(const AAction: TLspCodeAction);

  TAtlasIdeGutterColumn = class
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedGutterStages: TPaintGutterStages; override;
    end;
    /// <summary>Gezeichnete Zeile der Spalte (Koordinaten des Editors).</summary>
    TRow = record
      FileName: string;
      /// <summary>0-basiert.</summary>
      Line: Integer;
      Rect: TRect;
      Symbol: TAtlasGutterSymbol;
      TopRow: Integer;
    end;
    /// <summary>Inhalt der Tafel: Titel, Text und Links mit ihren Aktionen.</summary>
    TPanel = record
      Title: string;
      Text: string;
      Captions: TArray<string>;
      Links: TArray<TProc>;
      /// <summary>Zeile an den Text hängen.</summary>
      procedure AddLine(const ALine: string);
      procedure AddLink(const ACaption: string; const AAction: TProc);
    end;
  private const
    cHoverMs = 400;
  private
    FOpenActions: TProc;
    FApply: TAtlasGutterColumnApplyProc;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FColumn: Integer;
    FWidth: Integer;
    FWantedWidth: Integer;
    FTimer: TTimer;
    /// <summary>Anmeldung bei TAtlasIdeGutterColumns: Spalte vor dem Abbau eines Editorfensters abgeben
    /// (#1233).</summary>
    FColumnsHandle: Integer;
    FTip: TAtlasTitledTip;
    FLinks: TArray<TProc>;
    FRows: TDictionary<Integer, TRow>;
    FState: TAtlasIdeGutterColumnState;
    FElements: IAtlasEditorElements;
    // Überfahren.
    FHover: TRow;
    FHovering: Boolean;
    FHoverSince: UInt64;
    FHoverScreen: TRect;
    /// <summary>Frist, in der die Maus vom Symbol in die Tafel fahren darf.</summary>
    FHoverLeave: TAtlasSymbolTipLeave;
    function Active: Boolean;
    procedure EnsureColumn;
    procedure DropColumn;
    procedure Tick(Sender: TObject);
    /// <summary>Zeile von AContext mit ihrem Symbol; ALineText: Text der Zeile im Editor.</summary>
    function RowOf(const AContext: INTACodeEditorPaintContext; out ALineText: string): TRow;
    function RowAt(AX, AY: Integer; out ARow: TRow): Boolean;
    procedure PaintGutter(const Rect: TRect; const Stage: TPaintGutterStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    procedure EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure CheckHover;
    procedure HideTip;
    procedure ShowPanel(const ARow: TRow; AFetchFixes: Boolean);
    /// <summary>Tafel zu ✕/▲/●: Meldungen, mit AFetchFixes die Korrekturen des Servers; False ohne Problem.</summary>
    function ProblemPanel(const ARow: TRow; AFetchFixes: Boolean; var APanel: TPanel): Boolean;
    /// <summary>Tafel zu ↑/↓: die Methoden als Links; False ohne Überschreibung.</summary>
    function OverridesPanel(const ARow: TRow; var APanel: TPanel): Boolean;
    procedure Click(const ARow: TRow);
    /// <summary>Click(ARow) für TAtlasIdeNavigation.AfterClick: erst nach dem Loslassen der Maustaste.</summary>
    function ClickAction(const ARow: TRow): TProc;
    procedure OpenActions(const ARow: TRow);
    function ActionsAction(const ARow: TRow): TProc;
  public
    /// <summary>AState: Stand der Spalte (Sitzung und Befunde; die Spalte gibt ihn frei); AOpenActions: Code-Aktionen
    /// am Cursor anbieten; AApply: eine Code-Aktion anwenden; AElements: gezeichnete Elemente und Ausblenden (#628).
    /// </summary>
    constructor Create(AState: TAtlasIdeGutterColumnState; const AOpenActions: TProc;
      const AApply: TAtlasGutterColumnApplyProc; const AElements: IAtlasEditorElements);
    destructor Destroy; override;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Vcl.Forms,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Editor.Gutter.Hosting.Panel,
  Atlas.IDE.Editor.Gutter.Hosting.Texts,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Gutter.Columns,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Refresh;

type
  /// <summary>Maße eines Symbols in seiner Zelle.</summary>
  TSymbolBox = record
    Left: Integer;
    Top: Integer;
    Size: Integer;
    Mid: Integer;
    Center: Integer;
    Pen: Integer;
    constructor Create(const ARect: TRect);
    /// <summary>Unterste Pixelzeile.</summary>
    function Bottom: Integer;
  end;

{ TSymbolBox }

constructor TSymbolBox.Create(const ARect: TRect);
const
  cMinSize = 6;
  cInset = 4;
  cPenDivisor = 7;
begin
  Size := Max(cMinSize, Min(ARect.Width, ARect.Height) - cInset);
  Left := ARect.Left + (ARect.Width - Size) div 2;
  Top := ARect.Top + (ARect.Height - Size) div 2;
  Mid := Top + Size div 2;
  Center := Left + Size div 2;
  Pen := Max(1, Size div cPenDivisor);
end;

function TSymbolBox.Bottom: Integer;
begin
  Result := Top + Size - 1;
end;

/// <summary>↑ (AUp) bzw. ↓: Schaft und gefüllte Spitze.</summary>
procedure PaintArrow(ACanvas: TCanvas; const ABox: TSymbolBox; AUp: Boolean);
const
  cThirds = 3;
var
  mHead: Integer;
begin
  mHead := Max(2, ABox.Size div cThirds);
  ACanvas.Pen.Width := 1;
  if AUp then
  begin
    ACanvas.Polygon([Point(ABox.Center, ABox.Top), Point(ABox.Center + mHead, ABox.Top + mHead),
      Point(ABox.Center - mHead, ABox.Top + mHead)]);
    ACanvas.Pen.Width := ABox.Pen;
    ACanvas.MoveTo(ABox.Center, ABox.Top + mHead);
    ACanvas.LineTo(ABox.Center, ABox.Bottom);
  end
  else
  begin
    ACanvas.Polygon([Point(ABox.Center, ABox.Bottom), Point(ABox.Center + mHead, ABox.Bottom - mHead),
      Point(ABox.Center - mHead, ABox.Bottom - mHead)]);
    ACanvas.Pen.Width := ABox.Pen;
    ACanvas.MoveTo(ABox.Center, ABox.Top);
    ACanvas.LineTo(ABox.Center, ABox.Bottom - mHead);
  end;
end;

procedure PaintSymbol(ACanvas: TCanvas; const ARect: TRect; ASymbol: TAtlasGutterSymbol; ABack: TAtlasColor);
const
  cQuarters = 4;
var
  mBox: TSymbolBox;
  mColor: TColor;
  mQuarter: Integer;
begin
  mBox := TSymbolBox.Create(ARect);
  mColor := TColor(TAtlasGutterPanel.SymbolColor(ASymbol, TAtlasColors.ForBackground(ABack), ABack));
  ACanvas.Pen.Color := mColor;
  ACanvas.Pen.Width := mBox.Pen;
  ACanvas.Brush.Color := mColor;
  ACanvas.Brush.Style := bsSolid;
  if ASymbol <> TAtlasGutterSymbol.Error then
  begin
    ACanvas.Pen.Width := 1;
  end;
  mQuarter := mBox.Size div cQuarters;
  case ASymbol of
    TAtlasGutterSymbol.Error:
      begin
        // ✕: zwei Diagonalen.
        ACanvas.MoveTo(mBox.Left + 1, mBox.Top + 1);
        ACanvas.LineTo(mBox.Left + mBox.Size - 1, mBox.Bottom);
        ACanvas.MoveTo(mBox.Left + mBox.Size - 2, mBox.Top + 1);
        ACanvas.LineTo(mBox.Left, mBox.Bottom);
      end;
    TAtlasGutterSymbol.Warning:
      // ▲: gefülltes Dreieck.
      ACanvas.Polygon([Point(mBox.Center, mBox.Top), Point(mBox.Left + mBox.Size - 1, mBox.Bottom),
        Point(mBox.Left, mBox.Bottom)]);
    TAtlasGutterSymbol.Hint:
      // ●: kleiner Punkt.
      ACanvas.Ellipse(mBox.Center - mQuarter, mBox.Mid - mQuarter, mBox.Center + mQuarter + 1,
        mBox.Mid + mQuarter + 1);
    TAtlasGutterSymbol.Action:
      // ◆: Raute.
      ACanvas.Polygon([Point(mBox.Center, mBox.Top), Point(mBox.Left + mBox.Size - 1, mBox.Mid),
        Point(mBox.Center, mBox.Bottom), Point(mBox.Left, mBox.Mid)]);
    TAtlasGutterSymbol.Overrides, TAtlasGutterSymbol.Overridden:
      PaintArrow(ACanvas, mBox, ASymbol = TAtlasGutterSymbol.Overrides);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

/// <summary>Symbol in ARect zeichnen, Farben aus dem Grund der Spalte (hell oder dunkel wie das Thema der IDE);
/// Pinsel und Stift der IDE bleiben erhalten.</summary>
procedure PaintCell(ACanvas: TCanvas; const ARect: TRect; ASymbol: TAtlasGutterSymbol);
var
  mSample: COLORREF;
  mBack: TAtlasColor;
  mOldBrush: TBrush;
  mOldPen: TPen;
begin
  mSample := GetPixel(ACanvas.Handle, ARect.Left + 1, ARect.Top + 1);
  mBack := TAtlasColor(mSample);
  if mSample = CLR_INVALID then
  begin
    mBack := TAtlasColor(ColorToRGB(ACanvas.Brush.Color));
  end;
  mOldBrush := TBrush.Create;
  try
    mOldBrush.Assign(ACanvas.Brush);
    mOldPen := TPen.Create;
    try
      mOldPen.Assign(ACanvas.Pen);
      PaintSymbol(ACanvas, ARect, ASymbol, mBack);
    finally
      ACanvas.Pen.Assign(mOldPen);
      mOldPen.Free;
    end;
  finally
    ACanvas.Brush.Assign(mOldBrush);
    mOldBrush.Free;
  end;
end;

function SeverityText(ASeverity: TAtlasProblemSeverity): string;
begin
  case ASeverity of
    TAtlasProblemSeverity.Error:
      Result := TAtlasGutterTexts.Text(TAtlasGutterTextId.GutterSeverityError);
    TAtlasProblemSeverity.Warning:
      Result := TAtlasGutterTexts.Text(TAtlasGutterTextId.GutterSeverityWarning);
  else
    Result := TAtlasGutterTexts.Text(TAtlasGutterTextId.GutterSeverityHint);
  end;
end;

function FixAction(const AApply: TAtlasGutterColumnApplyProc; const AFix: TLspCodeAction): TProc;
var
  mApply: TAtlasGutterColumnApplyProc;
  mFix: TLspCodeAction;
begin
  mApply := AApply;
  mFix := AFix;
  Result :=
    procedure
    begin
      if Assigned(mApply) then
      begin
        mApply(mFix);
      end;
    end;
end;

function TargetAction(const ATarget: TAtlasGutterTarget): TProc;
var
  mTarget: TAtlasGutterTarget;
begin
  mTarget := ATarget;
  Result :=
    procedure
    begin
      TAtlasIdeNavigation.GoToLocation(mTarget.FileName, mTarget.Line, mTarget.Character);
    end;
end;

/// <summary>Schnellkorrekturen als Links; AError: Meldung, wenn der Server nicht antwortete.</summary>
procedure AddFixes(var APanel: TAtlasIdeGutterColumn.TPanel; const AFixes: TArray<TLspCodeAction>;
  const AError: string; const AApply: TAtlasGutterColumnApplyProc);
var
  mFix: TLspCodeAction;
begin
  if AError <> '' then
  begin
    APanel.AddLine(TAtlasGutterTexts.Fmt(TAtlasGutterTextId.GutterFixesFailed, [AError]));
  end;
  for mFix in AFixes do
  begin
    if TAtlasGutterPanel.IsQuickFix(mFix.Kind, mFix.Disabled) then
    begin
      APanel.AddLink(mFix.Title, FixAction(AApply, mFix));
    end;
  end;
  if Length(APanel.Captions) = 0 then
  begin
    APanel.AddLine(TAtlasGutterTexts.Text(TAtlasGutterTextId.GutterNoFix));
  end;
end;

/// <summary>Ziele als Links, mit APrefix vor jedem.</summary>
procedure AddTargets(var APanel: TAtlasIdeGutterColumn.TPanel; const ATargets: TArray<TAtlasGutterTarget>;
  const APrefix: string);
var
  mTarget: TAtlasGutterTarget;
begin
  for mTarget in ATargets do
  begin
    APanel.AddLink(APrefix + TAtlasGutterColumn.TargetText(mTarget), TargetAction(mTarget));
  end;
end;

{ TAtlasIdeGutterColumn.TEvents }

function TAtlasIdeGutterColumn.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintGutterEvents, cevMouseEvents];
end;

function TAtlasIdeGutterColumn.TEvents.AllowedGutterStages: TPaintGutterStages;
begin
  // Nur die letzte Stufe: Die Spalte ist dann schon vom Grund der Rinne gefüllt.
  Result := [High(TPaintGutterStage)];
end;

{ TAtlasIdeGutterColumn.TPanel }

procedure TAtlasIdeGutterColumn.TPanel.AddLine(const ALine: string);
begin
  if Text <> '' then
  begin
    Text := Text + #10;
  end;
  Text := Text + ALine;
end;

procedure TAtlasIdeGutterColumn.TPanel.AddLink(const ACaption: string; const AAction: TProc);
begin
  Captions := Captions + [ACaption];
  Links := Links + [AAction];
end;

{ TAtlasIdeGutterColumn }

constructor TAtlasIdeGutterColumn.Create(AState: TAtlasIdeGutterColumnState; const AOpenActions: TProc;
  const AApply: TAtlasGutterColumnApplyProc; const AElements: IAtlasEditorElements);
var
  mEditors: INTACodeEditorServices;
begin
  inherited Create;
  FOpenActions := AOpenActions;
  FApply := AApply;
  FElements := AElements;
  FIndex := -1;
  FColumn := -1;
  FState := AState;
  FRows := TDictionary<Integer, TRow>.Create;
  FTip := TAtlasTitledTip.Create(nil);
  FTip.GuardFeature := TAtlasFeature.GutterColumn;
  FTip.OnLink :=
    procedure(AIndex: Integer)
    var
      mAction: TProc;
    begin
      HideTip;
      FHovering := False;
      // Die Aktion selbst festhalten: Sie kann eine neue Tafel zeigen und damit FLinks ersetzen.
      mAction := nil;
      if (AIndex >= 0) and (AIndex <= High(FLinks)) then
      begin
        mAction := FLinks[AIndex];
      end;
      if Assigned(mAction) then
      begin
        mAction();
      end;
    end;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintGutter := PaintGutter;
  FEvents.OnEditorMouseMove := EditorMouseMove;
  FEvents.OnEditorMouseDown := EditorMouseDown;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mEditors) then
  begin
    FIndex := mEditors.AddEditorEventsNotifier(FEventsRef);
  end;
  FColumnsHandle := TAtlasIdeGutterColumns.Register(
    procedure
    begin
      DropColumn;
    end);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := 100;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TAtlasIdeGutterColumn.Destroy;
var
  mEditors: INTACodeEditorServices;
begin
  TAtlasIdeNavigation.CancelAfterClick(Self);
  FTimer.Free;
  TAtlasIdeGutterColumns.Unregister(FColumnsHandle);
  // Erst Spalte und Notifier abmelden, dann freigeben (#493).
  DropColumn;
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mEditors) then
  begin
    mEditors.RemoveEditorEventsNotifier(FIndex);
  end;
  if FEvents <> nil then
  begin
    FEvents.OnEditorPaintGutter := nil;
    FEvents.OnEditorMouseMove := nil;
    FEvents.OnEditorMouseDown := nil;
  end;
  FEventsRef := nil;
  FTip.OnLink := nil;
  FTip.Free;
  FLinks := nil;
  FRows.Free;
  FState.Free;
  inherited Destroy;
end;

function TAtlasIdeGutterColumn.Active: Boolean;
begin
  Result := (FIndex >= 0) and not TAtlasGuard.Disabled(TAtlasFeature.GutterColumn) and
    TAtlasEditorSettings.GutterColumnOn;
end;

procedure TAtlasIdeGutterColumn.EnsureColumn;
var
  mEditors: INTACodeEditorServices280;
begin
  if FWantedWidth <= 0 then
  begin
    FWantedWidth := TAtlasGutterColumn.Width(MulDiv(TAtlasGutterColumn.cBaseWidth, Screen.PixelsPerInch, 96));
  end;
  if (FColumn >= 0) and (FWidth = FWantedWidth) then
  begin
    Exit;
  end;
  mEditors := TAtlasIdeGutterColumns.Services;
  // Kurz nach dem Abbau eines Editorfensters nicht wieder anfordern (#1233, TAtlasIdeGutterColumns).
  if (mEditors = nil) or not TAtlasIdeGutterColumns.Allowed then
  begin
    Exit;
  end;
  DropColumn;
  FColumn := mEditors.RequestGutterColumn(FIndex, FWantedWidth, gclAfterLineNumbers);
  FWidth := FWantedWidth;
  FRows.Clear;
  TAtlasIdeEditorRefresh.InvalidateTop(mEditors);
end;

procedure TAtlasIdeGutterColumn.DropColumn;
begin
  TAtlasIdeGutterColumns.Remove(FColumn);
  FRows.Clear;
end;

procedure TAtlasIdeGutterColumn.Tick(Sender: TObject);
var
  mFileName: string;
begin
  try
    if not Active then
    begin
      HideTip;
      FHovering := False;
      if FColumn >= 0 then
      begin
        DropColumn;
        FState.Clear;
      end;
      Exit;
    end;
    FState.ReadOptions;
    EnsureColumn;
    // Andere Datei oben: Die gemerkten Zeilen gehören zur alten.
    mFileName := FState.FileName;
    FState.Track(TAtlasEditorBuffer.TopView);
    if not SameText(mFileName, FState.FileName) then
    begin
      FRows.Clear;
    end;
    CheckHover;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.GutterColumn, E);
  end;
end;

function TAtlasIdeGutterColumn.RowOf(const AContext: INTACodeEditorPaintContext; out ALineText: string): TRow;
var
  mLineState: INTACodeEditorLineState;
  mOverrides: TAtlasGutterOverrides;
begin
  Result := Default(TRow);
  Result.FileName := AContext.FileName;
  Result.Line := AContext.LogicalLineNum - 1;
  Result.TopRow := AContext.EditView.TopRow;
  Result.Rect := AContext.EditorState.GetGutterColumnRect(AContext.EditControl, AContext.EditorLineNum, FColumn);
  mLineState := AContext.LineState;
  ALineText := '';
  if mLineState <> nil then
  begin
    ALineText := mLineState.Text;
  end;
  Result.Symbol := TAtlasGutterSymbol.None;
  if TAtlasGutterColumn.Handles(AContext.FileName) and (Result.Line >= 0) and not Result.Rect.IsEmpty then
  begin
    Result.Symbol := TAtlasGutterColumn.Choose(FState.LineOf(AContext.FileName, Result.Line, ALineText,
      mLineState <> nil, mOverrides), FState.Options);
  end;
  // In .atlas ausgeblendet (#628): ganze Datei oder diese Codezeile.
  if (Result.Symbol <> TAtlasGutterSymbol.None) and
    FElements.Hidden(TAtlasDrawnElement.GutterColumn, AContext.FileName, ALineText) then
  begin
    Result.Symbol := TAtlasGutterSymbol.None;
  end;
end;

function TAtlasIdeGutterColumn.RowAt(AX, AY: Integer; out ARow: TRow): Boolean;
var
  mRow: TRow;
  mView: IOTAEditView;
begin
  ARow := Default(TRow);
  Result := False;
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    Exit;
  end;
  for mRow in FRows.Values do
  begin
    if (mRow.Symbol <> TAtlasGutterSymbol.None) and PtInRect(mRow.Rect, Point(AX, AY)) then
    begin
      // Nur, wenn die Zeile noch dort steht: gleiche Datei, nicht gescrollt.
      Result := SameText(mRow.FileName, mView.Buffer.FileName) and (mRow.TopRow = mView.TopRow);
      if Result then
      begin
        ARow := mRow;
      end;
      Exit;
    end;
  end;
end;

procedure TAtlasIdeGutterColumn.PaintGutter(const Rect: TRect; const Stage: TPaintGutterStage;
  const BeforeEvent: Boolean; var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mRow: TRow;
  mLineText: string;
begin
  if BeforeEvent or (Stage <> High(TPaintGutterStage)) or (FColumn < 0) or (Context = nil) then
  begin
    Exit;
  end;
  try
    if (Context.EditView = nil) or (Context.EditorState = nil) or not Active then
    begin
      Exit;
    end;
    // Schrift oder Skalierung geändert: Der Zeitgeber fordert die Spalte neu an.
    if Context.CellSize.cy > 0 then
    begin
      FWantedWidth := TAtlasGutterColumn.Width(Context.CellSize.cy);
    end;
    mRow := RowOf(Context, mLineText);
    FRows.AddOrSetValue(Context.EditorLineNum, mRow);
    if mRow.Symbol <> TAtlasGutterSymbol.None then
    begin
      PaintCell(Context.Canvas, mRow.Rect, mRow.Symbol);
      FElements.Painted(TAtlasGutterPanel.HideTarget(Context.FileName, mRow.Line, mLineText), mRow.Rect, mRow.TopRow,
        mRow.Rect.Height);
    end;
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.GutterColumn, E);
  end;
end;

procedure TAtlasIdeGutterColumn.EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
var
  mRow: TRow;
begin
  try
    if not Active then
    begin
      FHovering := False;
      HideTip;
      Exit;
    end;
    if not RowAt(X, Y, mRow) then
    begin
      // Auf dem Weg in die Tafel: Sie bleibt kurz stehen (CheckHover).
      CheckHover;
      Exit;
    end;
    if FHovering and SameText(FHover.FileName, mRow.FileName) and (FHover.Line = mRow.Line) then
    begin
      Exit;
    end;
    HideTip;
    FHover := mRow;
    FHovering := True;
    FHoverSince := TThread.GetTickCount64;
    FHoverScreen := TRect.Create(Editor.ClientToScreen(mRow.Rect.TopLeft),
      Editor.ClientToScreen(mRow.Rect.BottomRight));
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.GutterColumn, E);
  end;
end;

procedure TAtlasIdeGutterColumn.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  mRow: TRow;
begin
  try
    if (Button <> mbLeft) or not Active or not RowAt(X, Y, mRow) then
    begin
      Exit;
    end;
    HideTip;
    FHovering := False;
    FHoverScreen := TRect.Create(Editor.ClientToScreen(mRow.Rect.TopLeft),
      Editor.ClientToScreen(mRow.Rect.BottomRight));
    // Der Editor wertet den Klick in der Leiste selbst aus und markiert die Zeile; erst nach dem
    // Loslassen handeln und die Markierung zurücksetzen.
    TAtlasIdeNavigation.AfterClick(TAtlasFeature.GutterColumn, Self, ClickAction(mRow));
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.GutterColumn, E);
  end;
end;

procedure TAtlasIdeGutterColumn.CheckHover;
var
  mInside: Boolean;
  mStep: TAtlasSymbolTipStep;
begin
  if not FHovering then
  begin
    Exit;
  end;
  // Auch, wenn der Editor das Verlassen nicht meldet (Maus über der Tafel oder einem anderen Fenster).
  mInside := PtInRect(FHoverScreen, Mouse.CursorPos) or
    (FTip.IsShown and PtInRect(FTip.BoundsRect, Mouse.CursorPos));
  // Wait: Die Maus ist auf dem Weg in den Tooltip, er bleibt stehen.
  mStep := FHoverLeave.Step(mInside, FTip.IsShown, TThread.GetTickCount64);
  if mStep = TAtlasSymbolTipStep.Close then
  begin
    FHovering := False;
    HideTip;
  end
  else if (mStep = TAtlasSymbolTipStep.Stay) and not FTip.IsShown and
    (TThread.GetTickCount64 - FHoverSince >= cHoverMs) then
  begin
    ShowPanel(FHover, False);
  end;
end;

procedure TAtlasIdeGutterColumn.HideTip;
begin
  FHoverLeave.Reset;
  TAtlasTitledTip.HideShown(FTip);
end;

procedure TAtlasIdeGutterColumn.ShowPanel(const ARow: TRow; AFetchFixes: Boolean);
const
  cTipGap = 4;
var
  mPanel: TPanel;
  mShown: Boolean;
begin
  mPanel := Default(TPanel);
  case TAtlasGutterPanel.PanelOf(ARow.Symbol) of
    TAtlasGutterPanelKind.Problem:
      mShown := ProblemPanel(ARow, AFetchFixes, mPanel);
    TAtlasGutterPanelKind.Action:
      begin
        mPanel.Title := TAtlasGutterTexts.Text(TAtlasGutterTextId.GutterActionTitle);
        mPanel.Text := TAtlasGutterTexts.Text(TAtlasGutterTextId.GutterActionText);
        mShown := True;
      end;
    TAtlasGutterPanelKind.Overrides:
      mShown := OverridesPanel(ARow, mPanel);
  else
    mShown := False;
  end;
  if not mShown then
  begin
    Exit;
  end;
  FLinks := mPanel.Links;
  FHovering := True;
  FHover := ARow;
  TAtlasIdeStyle.Apply(FTip, FHoverScreen);
  FTip.ShowNote(mPanel.Title, mPanel.Text, mPanel.Captions,
    Point(FHoverScreen.Right + cTipGap, FHoverScreen.Bottom + 2));
end;

function TAtlasIdeGutterColumn.ProblemPanel(const ARow: TRow; AFetchFixes: Boolean; var APanel: TPanel): Boolean;
var
  mProblems: TArray<TAtlasProblem>;
  mLine: string;
  mFixes: TArray<TLspCodeAction>;
  mError: string;
begin
  mProblems := TAtlasGutterColumn.ProblemsAt(FState.ProblemsOf(ARow.FileName), ARow.Line);
  Result := Length(mProblems) > 0;
  if not Result then
  begin
    Exit;
  end;
  APanel.Title := TAtlasGutterColumn.ProblemTitle(mProblems[0], SeverityText(mProblems[0].Severity));
  for mLine in TAtlasGutterPanel.ProblemLines(mProblems) do
  begin
    APanel.AddLine(mLine);
  end;
  if AFetchFixes then
  begin
    mFixes := FState.Fixes(ARow.FileName, mProblems[0], mError);
    AddFixes(APanel, mFixes, mError, FApply);
  end;
  APanel.AddLink(TAtlasGutterTexts.Text(TAtlasGutterTextId.GutterAllActions), ActionsAction(ARow));
end;

function TAtlasIdeGutterColumn.OverridesPanel(const ARow: TRow; var APanel: TPanel): Boolean;
var
  mEntry: TAtlasGutterOverrides;
  mUp, mDown: string;
begin
  Result := FState.OverridesAt(ARow.FileName, ARow.Line, mEntry);
  if not Result then
  begin
    Exit;
  end;
  if ARow.Symbol = TAtlasGutterSymbol.Overrides then
  begin
    APanel.Title := TAtlasGutterTexts.Text(TAtlasGutterTextId.GutterOverridesTitle);
  end
  else
  begin
    APanel.Title := TAtlasGutterTexts.Text(TAtlasGutterTextId.GutterOverriddenTitle);
  end;
  // Beide Richtungen: Pfeile vor den Zielen und im Text.
  if TAtlasGutterPanel.Arrows(mEntry, mUp, mDown) then
  begin
    APanel.Text := TAtlasGutterTexts.Text(TAtlasGutterTextId.GutterOverridesTitle) + ' ↑ · ' +
      TAtlasGutterTexts.Text(TAtlasGutterTextId.GutterOverriddenTitle) + ' ↓';
  end;
  AddTargets(APanel, mEntry.Overrides, mUp);
  AddTargets(APanel, mEntry.Overridden, mDown);
end;

procedure TAtlasIdeGutterColumn.Click(const ARow: TRow);
var
  mTargets: TArray<TAtlasGutterTarget>;
begin
  mTargets := nil;
  if TAtlasGutterPanel.PanelOf(ARow.Symbol) = TAtlasGutterPanelKind.Overrides then
  begin
    mTargets := FState.TargetsOf(ARow.FileName, ARow.Line);
  end;
  // Ein Ziel: gleich hin; mehrere: Liste mit Datei und Zeile.
  case TAtlasGutterPanel.ClickOf(ARow.Symbol, Length(mTargets)) of
    TAtlasGutterClick.OpenActions:
      OpenActions(ARow);
    TAtlasGutterClick.GoToTarget:
      TAtlasIdeNavigation.GoToLocation(mTargets[0].FileName, mTargets[0].Line, mTargets[0].Character);
    TAtlasGutterClick.ShowPanel:
      ShowPanel(ARow, False);
    TAtlasGutterClick.ShowPanelWithFixes:
      ShowPanel(ARow, True);
  end;
end;

procedure TAtlasIdeGutterColumn.OpenActions(const ARow: TRow);
var
  mView: IOTAEditView;
  mPosition: TOTAEditPos;
begin
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) or not SameText(mView.Buffer.FileName, ARow.FileName) then
  begin
    Exit;
  end;
  // Cursor an den Anfang des Codes der Zeile, dann die Code-Aktionen wie über das Kontextmenü.
  mPosition.Line := ARow.Line + 1;
  mPosition.Col := TAtlasGutterPanel.CodeStart(TAtlasEditorBuffer.LineText(mView, ARow.Line + 1));
  mView.CursorPos := mPosition;
  mView.MoveViewToCursor;
  mView.Paint;
  if Assigned(FOpenActions) then
  begin
    FOpenActions();
  end;
end;

function TAtlasIdeGutterColumn.ClickAction(const ARow: TRow): TProc;
var
  mRow: TRow;
begin
  mRow := ARow;
  Result :=
    procedure
    begin
      Click(mRow);
    end;
end;

function TAtlasIdeGutterColumn.ActionsAction(const ARow: TRow): TProc;
var
  mRow: TRow;
begin
  mRow := ARow;
  Result :=
    procedure
    begin
      OpenActions(mRow);
    end;
end;

end.
