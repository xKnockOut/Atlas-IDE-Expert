/// <summary>Vorschau im Editor: der fehlende Teil eines Eintrags kursiv und gedämpft hinter dem Cursor.</summary>
/// <remarks>
/// Vorschau des gewählten Eintrags im Editor (#434): Der noch fehlende Teil
/// steht kursiv und gedämpft hinter dem Cursor. Ebenso der Vorschlag von
/// „Muster fortsetzen“ (#671, Element PatternPreview, nur in der Cursorzeile). Nur gezeichnet über die
/// Zeichenereignisse der Code-Editor-API (ToolsAPI.Editor, PaintLine nach dem
/// Zeichnen der Zeile); Datei und Undo-Liste bleiben unberührt. Beim Wechsel
/// des Texts wird nur die betroffene Zeile neu gezeichnet. Die gezeichnete
/// Vorschau meldet sich bei TAtlasIdeElements (#628, nur „überall
/// ausblenden“: Einstellung Preview). Features erreichen sie nur über den Vertrag
/// Atlas.IDE.Base.Foundation.EditorPreview (Atlas.IDE.Base.Shell.Adapters.EditorPreview).</remarks>
unit Atlas.IDE.Base.Platform.EditorPreview;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Editor.Elements;

type
  TAtlasEditorPreview = class
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
  private
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FFileName: string;
    /// <summary>1-basiert wie in der IDE.</summary>
    FLine: Integer;
    FColumn: Integer;
    FText: string;
    FElement: TAtlasDrawnElement;
    FFollowCursor: Boolean;
    /// <summary>Zeichnet die Vorschau in die Zeile, die Context zeichnet; nicht unter dem mitlaufenden Kopf.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Gehört die Vorschau in die Zeile, die AContext zeichnet?</summary>
    function ShowsIn(const AContext: INTACodeEditorPaintContext): Boolean;
    /// <summary>Lässt die Zeile ALine (1-basiert) im oberen Editor neu zeichnen.</summary>
    class procedure InvalidateLine(ALine: Integer); static;
  public
    /// <summary>Vorschau ohne Text, angemeldet als Element der Vervollständigung.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>AText hinter der Editorspalte AColumn (1-basiert) in Zeile ALine von AFileName zeigen.</summary>
    procedure Show(const AFileName: string; ALine, AColumn: Integer; const AText: string);
    /// <summary>Blendet die Vorschau aus und lässt ihre Zeile neu zeichnen.</summary>
    procedure Clear;
    /// <summary>Unter diesem Element meldet sich die gezeichnete Vorschau; Vorgabe CompletionPreview.</summary>
    property Element: TAtlasDrawnElement read FElement write FElement;
    /// <summary>Nur zeichnen, solange der Cursor der Ansicht in der Zeile steht.</summary>
    property FollowCursor: Boolean read FFollowCursor write FFollowCursor;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Winapi.Windows,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Base.Platform.Elements,
  Atlas.ToolsApi.Editor.Refresh;

{ TAtlasEditorPreview.TEvents }

function TAtlasEditorPreview.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents];
end;

function TAtlasEditorPreview.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasEditorPreview }

constructor TAtlasEditorPreview.Create;
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FIndex := -1;
  FElement := TAtlasDrawnElement.CompletionPreview;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
end;

destructor TAtlasEditorPreview.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  Clear;
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  FEvents.OnEditorPaintLine := nil;
  FEventsRef := nil;
  inherited Destroy;
end;

procedure TAtlasEditorPreview.PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
  var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mCell: TRect;
  mCanvas: TCanvas;
  mItalic: TFont;
  mDC: HDC;
  mSaved, mTop, mTopRow: Integer;
  mSize: TSize;
begin
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasIdeEditorCover.Covers(Rect, Context) then
  begin
    Exit;
  end;
  try
    if BeforeEvent or (Stage <> plsEndPaint) or not ShowsIn(Context) then
    begin
      Exit;
    end;
    mCell := Context.EditorState.GetCharacterPosPx(FColumn, Context.EditorLineNum);
    mCanvas := Context.Canvas;
    mTop := Rect.Top + (Rect.Height - mCanvas.TextHeight('Wg')) div 2;
    // Eigene kursive Schrift und gesicherter DC-Zustand: Schrift, Textfarbe und
    // Hintergrundmodus der IDE bleiben unverändert (sonst färbt die Vorschaufarbe
    // später gezeichnete Läufe ein).
    mItalic := TFont.Create;
    try
      mItalic.Assign(mCanvas.Font);
      mItalic.Style := [fsItalic];
      mDC := mCanvas.Handle;
      mSaved := SaveDC(mDC);
      try
        // Nach waagrechtem Bildlauf nicht über Zeilennummern und Rinnenspalten.
        TAtlasEditorCodeClip.Apply(mDC, Context, Rect);
        SelectObject(mDC, mItalic.Handle);
        SetBkMode(mDC, TRANSPARENT);
        SetTextColor(mDC, ColorToRGB(TColor(TAtlasIdeStyle.Colors.Muted)));
        Winapi.Windows.TextOut(mDC, mCell.Left, mTop, PChar(FText), Length(FText));
        GetTextExtentPoint32W(mDC, PChar(FText), Length(FText), mSize);
      finally
        RestoreDC(mDC, mSaved);
      end;
      mTopRow := 0;
      if Context.EditView <> nil then
      begin
        mTopRow := Context.EditView.TopRow;
      end;
      TAtlasIdeElements.Painted(TAtlasIdeElements.Target(FElement, Context.FileName, FLine - 1, ''),
        TRect.Create(mCell.Left, Rect.Top, mCell.Left + mSize.cx, Rect.Bottom), mTopRow, Rect.Height);
    finally
      mItalic.Free;
    end;
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
    begin
      FText := '';
      TAtlasGuard.Report(TAtlasFeature.Completion, E);
    end;
  end;
end;

function TAtlasEditorPreview.ShowsIn(const AContext: INTACodeEditorPaintContext): Boolean;
begin
  Result := (FText <> '') and (AContext <> nil) and (AContext.LogicalLineNum = FLine) and
    TPathKeys.Same(AContext.FileName, FFileName);
  // Nur in der Cursorzeile (FollowCursor): Der Cursor der Ansicht muss in der Zeile stehen.
  if Result and FFollowCursor then
  begin
    Result := (AContext.EditView <> nil) and (AContext.EditView.CursorPos.Line = FLine);
  end;
end;

class procedure TAtlasEditorPreview.InvalidateLine(ALine: Integer);
var
  mServices: INTACodeEditorServices;
begin
  if (ALine > 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    TAtlasIdeEditorRefresh.InvalidateTopLine(mServices, ALine);
  end;
end;

procedure TAtlasEditorPreview.Show(const AFileName: string; ALine, AColumn: Integer; const AText: string);
begin
  if (AText = FText) and (ALine = FLine) and (AColumn = FColumn) and TPathKeys.Same(AFileName, FFileName) then
  begin
    Exit;
  end;
  if FLine <> ALine then
  begin
    InvalidateLine(FLine);
  end;
  FFileName := AFileName;
  FLine := ALine;
  FColumn := AColumn;
  FText := AText;
  InvalidateLine(FLine);
end;

procedure TAtlasEditorPreview.Clear;
begin
  if FText = '' then
  begin
    Exit;
  end;
  FText := '';
  InvalidateLine(FLine);
  FLine := 0;
end;

end.
