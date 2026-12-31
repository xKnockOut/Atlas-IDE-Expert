/// <summary>Hinweis „N offene Issues erwähnen diese Unit“ hinter der Zeile „unit …;“.</summary>
/// <remarks>
/// Zeichner zu issues.counts.editor (#2440), wie die anderen Hinweise im Editor:
/// - Zeichnen: hinter dem Ende der Zeile (plsEndPaint) eine Marke mit dem Text;
///   ihr Rechteck wird gemerkt. Den Platz teilt sie über TAtlasLineEndSlot mit
///   „→ Testunit …“ und den Marken, die in derselben Zeile stehen können. Zahl und
///   Kennungen kommen fertig aus IAtlasUnitCounts; gefragt wird hier nichts.
/// - Klick: Linksklick in die Marke zeigt die Issues (nach dem Mausereignis, über
///   die Warteschlange). Der eingereihte Klick hält nur den Dienst, nicht den
///   Zeichner; nach dem Stopp bewirkt er nichts.
/// - Ausblenden am Element (#628): Die Marke meldet sich als
///   TAtlasDrawnElement.IssueCounts. Ob sie in der Datei ausgeblendet ist, weiß
///   der Dienst.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.UnitCountLens;

interface

uses
  System.Types,
  System.Classes,
  Vcl.Controls,
  ToolsAPI.Editor,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Tracker.Issues.Contract.UnitCounts;

type
  /// <summary>Zeichnet den Hinweis und nimmt seinen Klick an, von Create bis Destroy.</summary>
  TAtlasUnitCountLens = class
  private type
    /// <summary>Anmeldung beim Editor: Zeilen nach dem Zeichnen und Maus.</summary>
    TEvents = class(TNTACodeEditorNotifier)
    protected
      /// <inheritdoc/>
      function AllowedEvents: TCodeEditorEvents; override;
      /// <inheritdoc/>
      function AllowedLineStages: TPaintLineStages; override;
    end;

    /// <summary>Zuletzt gezeichnete Marke.</summary>
    TMark = record
      /// <summary>Datei im Editor; '' ohne.</summary>
      FileName: string;
      /// <summary>Text der Zeile „unit …;“.</summary>
      Line: string;
      /// <summary>Rechteck in Koordinaten des Editors.</summary>
      Rect: TRect;
      /// <summary>Oberste sichtbare Zeile beim Zeichnen.</summary>
      TopRow: Integer;
    end;
  private const
    /// <summary>Anteil der Akzentfarbe am Rahmen.</summary>
    cBorder = 0.35;
    /// <summary>Anteil der Akzentfarbe an der Fläche.</summary>
    cFill = 0.12;
  private
    /// <summary>Zahl und Kennungen je Datei; Klick.</summary>
    FCounts: IAtlasUnitCounts;
    /// <summary>Gezeichnete Elemente für das Ausblenden; nil ohne.</summary>
    FElements: IAtlasEditorElements;
    /// <summary>Anmeldung beim Editor.</summary>
    FEvents: TEvents;
    /// <summary>Hält FEvents.</summary>
    FEventsRef: INTACodeEditorEvents;
    /// <summary>Nummer der Anmeldung; -1 ohne.</summary>
    FIndex: Integer;
    /// <summary>Zuletzt gezeichnete Marke.</summary>
    FMark: TMark;
    /// <summary>Zeichnet den Hinweis hinter der Zeile „unit …;“.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Zeichnet AText in der Zeile ARect und merkt sich die Marke.</summary>
    procedure PaintMark(const ARect: TRect; const AContext: INTACodeEditorPaintContext; const AText: string);
    /// <summary>Klick auf den Hinweis: Issues zeigen.</summary>
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Steht die Marke noch dort: gleiche Datei vorn, nicht gescrollt, der Hinweis gilt noch?</summary>
    function MarkStands: Boolean;
  public
    /// <summary>ACounts liefert Zahl und Kennungen; AElements merkt sich gezeichnete Elemente (nil = keine).</summary>
    constructor Create(const ACounts: IAtlasUnitCounts; const AElements: IAtlasEditorElements);
    /// <summary>Meldet beim Editor ab.</summary>
    destructor Destroy; override;
    /// <summary>Lässt den vordersten Editor neu zeichnen.</summary>
    class procedure Invalidate; static;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Hide,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Hosting.UnitCountTexts;

{ TAtlasUnitCountLens.TEvents }

function TAtlasUnitCountLens.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents, cevMouseEvents];
end;

function TAtlasUnitCountLens.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasUnitCountLens }

constructor TAtlasUnitCountLens.Create(const ACounts: IAtlasUnitCounts; const AElements: IAtlasEditorElements);
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FCounts := ACounts;
  FElements := AElements;
  FIndex := -1;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  FEvents.OnEditorMouseDown := EditorMouseDown;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
end;

destructor TAtlasUnitCountLens.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  FEvents.OnEditorPaintLine := nil;
  FEvents.OnEditorMouseDown := nil;
  FEventsRef := nil;
  inherited Destroy;
end;

procedure TAtlasUnitCountLens.PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
  var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mCount: TAtlasMentionCount;
begin
  try
    // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
    if (Context <> nil) and TAtlasLensPill.Ready(Stage, BeforeEvent, Context, Context.FileName) and
      FCounts.HintAt(Context.FileName, Context.LineState.Text, mCount) and
      not TAtlasIdeEditorCover.Covers(Rect, Context) then
    begin
      PaintMark(Rect, Context, TAtlasUnitCountStrings.HintText(mCount));
    end;
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.IssueCounts, E);
  end;
end;

procedure TAtlasUnitCountLens.PaintMark(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const AText: string);
var
  mSlot: TAtlasLineEndSlot;
  mBack: TAtlasColor;
begin
  FMark.FileName := AContext.FileName;
  FMark.Line := AContext.LineState.Text;
  FMark.TopRow := AContext.EditView.TopRow;
  mSlot := TAtlasLineEndSlot.Take(Self, AContext, ARect, FMark.Line);
  mBack := TAtlasIdeStyle.SampleBack(AContext.Canvas, mSlot.Left, ARect.Top + 1);
  FMark.Rect := mSlot.Paint(ARect, AText, TAtlasLensPillStyle.Create(TAtlasColors.ForBackground(mBack).Accent, mBack,
    cBorder, cFill, [TFontStyle.fsUnderline]));
  mSlot.Done(FMark.Rect.Right);
  if FElements <> nil then
  begin
    FElements.Painted(TAtlasHideTarget.Create(TAtlasDrawnElement.IssueCounts, FMark.FileName,
      AContext.LogicalLineNum - 1, ''), FMark.Rect, FMark.TopRow, ARect.Height);
  end;
end;

function TAtlasUnitCountLens.MarkStands: Boolean;
var
  mView: IOTAEditView;
  mCount: TAtlasMentionCount;
begin
  mView := TAtlasEditorBuffer.TopView;
  Result := (mView <> nil) and (mView.Buffer <> nil) and TPathKeys.Same(mView.Buffer.FileName, FMark.FileName) and
    (mView.TopRow = FMark.TopRow) and FCounts.HintAt(FMark.FileName, FMark.Line, mCount);
end;

procedure TAtlasUnitCountLens.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  mCounts: IAtlasUnitCounts;
  mFile: string;
begin
  if (Button <> mbLeft) or (Shift * [ssShift, ssCtrl, ssAlt] <> []) or not FMark.Rect.Contains(Point(X, Y)) or
    not MarkStands then
  begin
    Exit;
  end;
  mCounts := FCounts;
  mFile := FMark.FileName;
  // Erst nach dem Mausereignis: Der Editor setzt sonst den Cursor, nachdem das Fenster gewechselt hat.
  TAtlasMainThread.ForceQueue(TAtlasFeature.IssueCounts,
    procedure
    begin
      mCounts.Open(mFile);
    end);
end;

class procedure TAtlasUnitCountLens.Invalidate;
begin
  TAtlasIdeEditorRefresh.InvalidateCurrent;
end;

end.
