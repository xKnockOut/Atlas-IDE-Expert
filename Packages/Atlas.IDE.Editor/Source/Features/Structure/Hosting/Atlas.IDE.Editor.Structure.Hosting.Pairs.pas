/// <summary>Klammer- und Blockpaare farbig, Blocklinien und Abblenden inaktiver Teile im Editor (#514).</summary>
/// <remarks>
/// - Analyse: IAtlasPairAnalysis läuft je Datei einmal, wenn sich der Puffer geändert hat; geprüft wird zu Beginn jedes
///   Zeichnens. Strings und Kommentare zählen nicht (eigener Lexer).
/// - Paarfarben: Enthält ein Textlauf eine Klammer oder ein Blockwort, zeichnet Atlas den Lauf über
///   OnEditorPaintText selbst (Pinsel und Schrift hat die IDE vorbereitet), die Paare in der Farbe ihrer Tiefe,
///   unpaarige in der Fehlerfarbe. Markierter Text bleibt der IDE. Mit PairOwners tragen auch die Besitzer (if,
///   then, else, for, do, procedure …) die Farbe ihres Blocks (#653).
/// - Blocklinien (eigene Einstellung): nach dem Zeichnen jeder Zeile senkrechte Linien der Blöcke über mehrere
///   Zeilen in den Paarfarben, mit Haken an Öffner und Schließer, mit PairOwners ab der Anweisung; Linienbreite
///   PairGuideWidth (1–3 px bei 100 %, skaliert mit Monitor und Zoom). Die Strukturhervorhebung der IDE ist dann
///   aus (Atlas.ToolsApi.Editor.StructureSwitch).
/// - Hell oder dunkel nach dem Hintergrund, den die IDE für den Lauf vorbereitet hat (Editor-Farbschema), nicht nach
///   dem IDE-Thema.
/// - Inaktive Zweige und uses-Einträge: Was abgeblendet oder eingefärbt wird, sagt
///   Atlas.IDE.Editor.Structure.Hosting.PairsDimming; gezeichnet wird hier, damit nicht zwei Zeichner denselben Lauf
///   übermalen.
/// - Ausblenden am Element (#628): Klammerfarben, Blocklinien und mitgefärbte Anweisungen lassen sich je Datei über
///   .atlas abschalten („In dieser Datei ausblenden“); was gezeichnet ist, meldet sich je Zeile bei
///   IAtlasEditorElements.
/// - Lokale Routinen (#1788, NestedRoutines): Farbe aus Tiefe und Verschachtelung der Routine (TAtlasRoutineNesting),
///   gestrichelte Linien in eigener Farbe; mit NestedRoutineBand werden die Zeilen lokaler Routinen nach dem Zeichnen
///   schwach in ihrer Farbe überblendet.
/// - Einstellungen: je Zeichnen einmal gelesen (BeginPaint, FPaint), die Läufe und Zeilen lesen nur noch Felder.
///   TAtlasStructureSettings.Shared liefert den ganzen Record als Kopie; je Textlauf wären das mehrere Kopien.
/// - Nachholen (TAtlasPairsCatchUp): Passt ein Lauf oder eine Zeile nicht zur Analyse, bleibt sie ungefärbt;
///   danach wird der Editor einmal je Stand der Analyse neu gezeichnet. Sonst blieben z. B. per /helper eingefügte
///   Zeilen bis zum nächsten Bildlauf ohne Paarfarben und Blocklinien.
/// - Ränder beim Bildlauf: Wo eine Linie am unteren Rand oder unter dem Kopf spitz ausläuft (oder im Rest darunter
///   fehlt), hängt der Strich an der Position im Fenster. Verschiebt der Editor beim Bildlauf die gemalten Pixel
///   (ScrollDC), wanderten diese Zeilen als Bruchstücke mit. Solche Zeilen werden gemerkt und nach einem Bildlauf neu
///   gezeichnet.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Structure.Hosting.Pairs;

interface

uses
  Atlas.Plugin.Style.Color,
  Winapi.Windows,
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Editor.Framework.PairColors.RoutineNesting,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Editor.Structure.Contract.PairLines,
  Atlas.IDE.Editor.Structure.Hosting.PairsCatchUp,
  Atlas.IDE.Editor.Structure.Hosting.PairsDimming,
  Atlas.IDE.Editor.Structure.Hosting.Settings;

type
  /// <summary>Kopfzeilen, die der mitlaufende Kopf in der Ansicht von AContext zu ihrer obersten Zeile zeichnet; 0
  /// ohne Kopf.</summary>
  TAtlasPairsCoverRows = reference to function(const AContext: INTACodeEditorPaintContext): Integer;

  /// <summary>True, wenn die Blocklinie in Spalte AColumn in der ersten Zeile unter dem Kopf von AFileName spitz
  /// beginnen soll.</summary>
  TAtlasPairsTaperBelow = reference to function(const AFileName: string; AColumn: Integer): Boolean;

  /// <summary>Fragen an den mitlaufenden Kopf; er kann früher oder später als die Paarfarben gehen.</summary>
  TAtlasPairsHeader = record
    CoverRows: TAtlasPairsCoverRows;
    TaperBelow: TAtlasPairsTaperBelow;
  end;

  TAtlasEditorPairs = class
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
    /// <summary>Ein Textlauf mit der Farbe je Zeichen, wie Atlas ihn selbst zeichnet.</summary>
    TPairRun = record
      Rect: TRect;
      Column: Integer;
      Text: string;
      Context: INTACodeEditorPaintContext;
      Line: Integer;
      Original: TColor;
      Colors: TArray<TColor>;
      Unpaired: TArray<Boolean>;
      Dimmed: TArray<Boolean>;
      Found: Boolean;
      /// <summary>Verschiebbare uses-Einträge eingefärbt (#2465).</summary>
      Tinted: Boolean;
      Colored: Boolean;
      OwnerColored: Boolean;
      /// <summary>Lauf ARect ab Spalte AColumn mit dem Text AText in der Zeile von AContext.</summary>
      constructor Create(const ARect: TRect; AColumn: Integer; const AText: string;
        const AContext: INTACodeEditorPaintContext);
      /// <summary>Alle Zeichen in AColor.</summary>
      procedure Fill(AColor: TColor);
      /// <summary>Zeichen AMark in der Farbe seines Paars.</summary>
      procedure Mark(const AMark: TAtlasPairMark; const APalette: TAtlasColors; const ANesting: TAtlasRoutineNesting);
      /// <summary>Paarfarben mit zu wenig Kontrast zum Hintergrund weichen der Schriftfarbe (#1244).</summary>
      procedure KeepContrast;
      /// <summary>Ist ein Zeichen des Laufs abgeblendet?</summary>
      function AnyDimmed: Boolean;
      /// <summary>Zeichen in ASpans, die nicht abgeblendet sind, in ATint (verschiebbare uses, #2465).</summary>
      procedure Tint(const ASpans: TArray<TAtlasColumnSpan>; ATint: TColor);
      /// <summary>Lauf zeichnen: Hintergrund wie vorbereitet, Zeichen in fester Zellbreite.</summary>
      procedure Draw(AError: TAtlasColor);
    end;
    /// <summary>Hintergrund des Editors aus dem letzten Lauf; bestimmt hell/dunkel (#653).</summary>
    TBackdrop = record
      Color: TColor;
      Known: Boolean;
      /// <summary>Palette zum Hintergrund des Laufs AContext (merkt ihn sich).</summary>
      function PaletteFor(const AContext: INTACodeEditorPaintContext;
        const ASettings: TAtlasPluginSettings): TAtlasColors;
      /// <summary>Palette zum zuletzt gemerkten Hintergrund, mit den Paarfarben aus ASettings.</summary>
      function Palette(const ASettings: TAtlasPluginSettings): TAtlasColors;
    end;
    /// <summary>Was je Zeichnen einmal gelesen wird (BeginPaint) und was das Zeichnen von außen braucht.</summary>
    TPaintState = record
      Settings: TAtlasPluginSettings;
      // Werte des Moduls dazu.
      Structure: TAtlasStructureValues;
      // Dienst von Base aus dem Konstruktor: gezeichnete Elemente (#628).
      Elements: IAtlasEditorElements;
    end;
    /// <summary>Logische Zeilen (1-basiert), deren Linien beim Zeichnen von der Fensterposition abhingen, und die
    /// oberste Zeile dabei: Nach einem Bildlauf stehen sie verschoben da und werden neu gezeichnet.</summary>
    TEdges = record
      Lines: TArray<Integer>;
      Top: Integer;
      /// <summary>Nach einem Bildlauf die gemerkten Zeilen neu zeichnen lassen.</summary>
      procedure RepaintMoved(const AContext: INTACodeEditorPaintContext);
      /// <summary>Zeile von AContext merken: Ihre Linien hängen an der Fensterposition.</summary>
      procedure Remember(const AContext: INTACodeEditorPaintContext);
    end;
  private
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FFileName: string;
    FCheck: Boolean;
    FAnalysis: IAtlasPairAnalysis;
    // Paare, Blocklinien und Bänder je Zeile von FFileName; nil vor der ersten Analyse.
    FLines: IAtlasPairLines;
    // Nach einem Fehler beim Zeichnen der Zeile keine Blocklinien bis zur nächsten Analyse.
    FGuidesOff: Boolean;
    // Färbung lokaler Routinen bei der letzten Analyse (#1788).
    FNesting: TAtlasRoutineNesting;
    FDimming: TAtlasPairsDimming;
    FPaint: TPaintState;
    // Neuzeichnen nach Läufen oder Zeilen, die nicht zur Analyse passten; gilt über das Zeichnen hinaus bis zur
    // nächsten Analyse.
    FCatchUp: TAtlasPairsCatchUp;
    FHeader: TAtlasPairsHeader;
    FBackdrop: TBackdrop;
    // Texthöhe der Editorschrift bei 100 %, für die Linienbreite.
    FBaseTextHeight: Integer;
    FEdges: TEdges;
    /// <summary>Vor dem Zeichnen: Einstellungen einmal lesen und die Analyse prüfen lassen.</summary>
    procedure BeginPaint(const Editor: TWinControl; const ForceFullRepaint: Boolean);
    /// <summary>Vor jedem Textlauf: Klammern und Blockwörter färben bzw. inaktive Teile abblenden.</summary>
    procedure PaintText(const Rect: TRect; const ColNum: SmallInt; const Text: string;
      const SyntaxCode: TOTASyntaxCode; const Hilight, BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Am Ende einer Zeile: Blocklinien und Bänder lokaler Routinen zeichnen.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Analyse zu Beginn jedes Zeichnens und bei einer anderen Datei prüfen lassen (Refresh).</summary>
    procedure EnsureAnalysis(const AContext: INTACodeEditorPaintContext);
    /// <summary>Analyse neu rechnen, wenn sich Text, Datei oder Einstellungen geändert haben.</summary>
    procedure Refresh(const AContext: INTACodeEditorPaintContext);
    /// <summary>Lauf ARun färben und zeichnen; False = die IDE zeichnet ihn.</summary>
    function ColorRun(var ARun: TPairRun): Boolean;
    /// <summary>Inaktive Teile des Laufs abblenden; True = der ganze Lauf ist inaktiv und schon gezeichnet.</summary>
    function DimRun(var ARun: TPairRun; const ASpans: TArray<TAtlasColumnSpan>): Boolean;
    /// <summary>Verschiebbare uses-Einträge des Laufs in ASpans einfärben (#2465).</summary>
    procedure TintMovable(var ARun: TPairRun; const ASpans: TArray<TAtlasColumnSpan>; const APalette: TAtlasColors);
    /// <summary>Klammern und Blockwörter des Laufs in ihrer Paarfarbe.</summary>
    procedure ColorPairs(var ARun: TPairRun; const APalette: TAtlasColors);
    /// <summary>Gezeichnete Elemente des Laufs melden (#628).</summary>
    procedure ReportRun(const ARun: TPairRun; const ASpans: TArray<TAtlasColumnSpan>);
    /// <summary>True, wenn in der Zeile von AContext Blocklinien zu zeichnen sind; ALine und ACode der Zeile.</summary>
    function GuidesLine(const ARect: TRect; const AContext: INTACodeEditorPaintContext; out ALine: Integer;
      out ACode: TRect): Boolean;
    /// <summary>Blocklinien der Zeile ALine im Codebereich ACode zeichnen.</summary>
    procedure PaintGuides(const ARect: TRect; const AContext: INTACodeEditorPaintContext; ALine: Integer;
      const ACode: TRect);
    /// <summary>Zeile einer lokalen Routine schwach in ihrer Farbe überblenden (#1788).</summary>
    procedure PaintBand(const ARect: TRect; const AContext: INTACodeEditorPaintContext);
    /// <summary>True, wenn die Zeile von AContext zur Analyse passt; ACode ist ihr Codebereich.</summary>
    function LineMatches(const AContext: INTACodeEditorPaintContext; ALine: Integer; out ACode: TRect): Boolean;
  public
    /// <summary>AAnalysis: Rechnung der Paare je Zeile; AElements: gezeichnete Elemente und Ausblenden (#628);
    /// AProblems: Befunde und geprüfter Text der Dateien; AHeader fragt den mitlaufenden Kopf.</summary>
    constructor Create(const AAnalysis: IAtlasPairAnalysis; const AElements: IAtlasEditorElements;
      const AProblems: IAtlasProblemStore; const AHeader: TAtlasPairsHeader);
    destructor Destroy; override;
  end;

implementation

uses
  Atlas.Plugin.Editor.Guides,
  Atlas.IDE.Editor.Structure.Hosting.GuideStroke,
  Atlas.Plugin.Diagnostics.Guard,
  System.Math,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Editor.Hide,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Editor.Structure.Contract;

const
  /// <summary>Mindestkontrast einer Paarfarbe zum Hintergrund der Zeile (#1244); darunter die Farbe der IDE.</summary>
  cMinPairContrast = 3.0;
  /// <summary>Deckkraft des Bands lokaler Routinen (0–255, #1788): etwa 11 %, der Text bleibt lesbar.</summary>
  cBandAlpha = 28;
  /// <summary>Tabweite, wenn der Puffer keine nennt.</summary>
  cDefaultTabWidth = 8;

type
  /// <summary>Strich einer Blocklinie in einer Zeile.</summary>
  TGuideStroke = record
    X: Integer;
    Rect: TRect;
    Width: Integer;
    Color: TAtlasColor;
    Back: TAtlasColor;
    HasBack: Boolean;
    /// <summary>Gestrichelt: Linie einer lokalen Routine in eigener Farbe (#1788).</summary>
    Dashed: Boolean;
  end;

  /// <summary>Was alle Blocklinien einer Zeile gemeinsam haben.</summary>
  TGuidePaint = record
    DC: HDC;
    Rect: TRect;
    Code: TRect;
    Width: Integer;
    Palette: TAtlasColors;
    Opacity: Integer;
    Context: INTACodeEditorPaintContext;
    Covered: Integer;
    TaperBelow: TAtlasPairsTaperBelow;
    Back: TAtlasColor;
    HasBack: Boolean;
    Nesting: TAtlasRoutineNesting;
  end;

{ TAtlasEditorPairs.TEvents }

function TAtlasEditorPairs.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevBeginEndPaintEvents, cevPaintTextEvents, cevPaintLineEvents];
end;

function TAtlasEditorPairs.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

/// <summary>Oberste Zeile der Ansicht beim Zeichnen; 0 ohne Ansicht.</summary>
function TopRowOf(const AContext: INTACodeEditorPaintContext): Integer;
begin
  Result := 0;
  if AContext.EditView <> nil then
  begin
    Result := AContext.EditView.TopRow;
  end;
end;

/// <summary>Bildschirmzeile (0-basiert) von ARect; -1 ohne Höhe.</summary>
function RowIndex(const ARect: TRect): Integer;
begin
  Result := TAtlasGuideStroke.RowIndex(ARect.Top, ARect.Height);
end;

/// <summary>Stift der Blocklinie: durchgezogen oder gestrichelt (lokale Routine in eigener Farbe, #1788).</summary>
function GuidePen(const AStroke: TGuideStroke): HPEN;
var
  mBrush: TLogBrush;
begin
  if not AStroke.Dashed then
  begin
    Exit(CreatePen(PS_SOLID, AStroke.Width, ColorToRGB(TColor(AStroke.Color))));
  end;
  mBrush.lbStyle := BS_SOLID;
  mBrush.lbColor := ColorToRGB(TColor(AStroke.Color));
  mBrush.lbHatch := 0;
  Result := ExtCreatePen(PS_GEOMETRIC or PS_DASH or PS_ENDCAP_FLAT, AStroke.Width, mBrush, 0, nil);
end;

/// <summary>Unpaariges Zeichen in ABack: blassroter Grund mit roter Unterkante, unabhängig von Paarfarben.</summary>
procedure MarkUnpaired(ADC: HDC; const ABack: TRect; AError, ABackground: TAtlasColor);
const
  cErrorTone = 0.25;
  cPenDivisor = 8;
  cUnderlineDivisor = 16;
var
  mBrush: HBRUSH;
  mPen, mOld: HGDIOBJ;
  mY: Integer;
begin
  // Fehlerfarbe zu 25 % über dem Editorhintergrund: deutlich, aber die Klammer bleibt lesbar.
  mBrush := CreateSolidBrush(ColorToRGB(TColor(TAtlasColorMath.Mix(AError, ABackground, cErrorTone))));
  try
    Winapi.Windows.FillRect(ADC, ABack, mBrush);
  finally
    DeleteObject(mBrush);
  end;
  mPen := CreatePen(PS_SOLID, Max(1, ABack.Height div cPenDivisor), ColorToRGB(TColor(AError)));
  mOld := SelectObject(ADC, mPen);
  try
    mY := ABack.Bottom - Max(1, ABack.Height div cUnderlineDivisor) - 1;
    MoveToEx(ADC, ABack.Left, mY, nil);
    LineTo(ADC, ABack.Right, mY);
  finally
    SelectObject(ADC, mOld);
    DeleteObject(mPen);
  end;
end;

/// <summary>Blocklinie über die Zeile, spitz zulaufend (oben, mit ADown unten): je Pixelzeile ein Streifen, der
/// zur Spitze hin auf 1 Pixel schrumpft und (mit bekanntem Hintergrund) in dessen Farbe ausläuft.</summary>
procedure PaintTaper(ADC: HDC; const AStroke: TGuideStroke; ADown: Boolean);
var
  mOffset, mHeight, mThick, mDistance, mLeft: Integer;
  mColor: TAtlasColor;
  mBrush: HBRUSH;
begin
  mHeight := Max(1, AStroke.Rect.Height);
  for mOffset := 0 to mHeight - 1 do
  begin
    // Abstand von der Spitze: oben bzw. unten 0.
    mDistance := mOffset;
    if ADown then
    begin
      mDistance := mHeight - 1 - mOffset;
    end;
    mThick := Max(1, MulDiv(AStroke.Width, mDistance + 1, mHeight));
    mColor := AStroke.Color;
    if AStroke.HasBack then
    begin
      mColor := TAtlasColorMath.Mix(AStroke.Color, AStroke.Back, Sqr((mDistance + 1) / mHeight));
    end;
    mLeft := AStroke.X - (mThick - 1) div 2;
    mBrush := CreateSolidBrush(ColorToRGB(TColor(mColor)));
    try
      FillRect(ADC, TRect.Create(mLeft, AStroke.Rect.Top + mOffset, mLeft + mThick, AStroke.Rect.Top + mOffset + 1),
        mBrush);
    finally
      DeleteObject(mBrush);
    end;
  end;
end;

/// <summary>Blocklinie als Strich, mit Haken an Öffner (oben) und Schließer (unten).</summary>
procedure PaintStroke(ADC: HDC; const AStroke: TGuideStroke; const AGuide: TAtlasPairLineGuide;
  ATick: Integer);
const
  cBottomInset = 3;
var
  mTop, mBottom: Integer;
  mPen, mOld: HGDIOBJ;
begin
  mTop := AStroke.Rect.Top;
  mBottom := AStroke.Rect.Bottom;
  if AGuide.First then
  begin
    mTop := AStroke.Rect.Top + 2;
  end;
  if AGuide.Last then
  begin
    mBottom := AStroke.Rect.Bottom - cBottomInset;
  end;
  mPen := GuidePen(AStroke);
  mOld := SelectObject(ADC, mPen);
  try
    MoveToEx(ADC, AStroke.X, mTop, nil);
    LineTo(ADC, AStroke.X, mBottom + 1);
    if AGuide.First then
    begin
      MoveToEx(ADC, AStroke.X, mTop, nil);
      LineTo(ADC, AStroke.X + ATick, mTop);
    end;
    if AGuide.Last then
    begin
      MoveToEx(ADC, AStroke.X, mBottom, nil);
      LineTo(ADC, AStroke.X + ATick, mBottom);
    end;
  finally
    SelectObject(ADC, mOld);
    DeleteObject(mPen);
  end;
end;

/// <summary>Wie die Blocklinie AGuide in der Zeile von APaint endet.</summary>
function GuideEnd(const APaint: TGuidePaint; const AGuide: TAtlasPairLineGuide): TAtlasGuideEnd;
var
  mRow: TAtlasGuideRow;
begin
  mRow.First := AGuide.First;
  mRow.Last := AGuide.Last;
  mRow.Top := APaint.Rect.Top;
  mRow.Bottom := APaint.Rect.Bottom;
  mRow.ClientHeight := MaxInt;
  if APaint.Context.EditControl <> nil then
  begin
    mRow.ClientHeight := APaint.Context.EditControl.ClientHeight;
  end;
  // Erste Zeile unter dem mitlaufenden Kopf: Ist das Element der Linie dahinter verschwunden und läge ihre
  // Spitze im Text der letzten Kopfzeile, beginnt sie hier spitz und eingeblendet.
  mRow.TaperBelowHeader := not AGuide.First and (RowIndex(APaint.Rect) >= 0) and
    (RowIndex(APaint.Rect) = APaint.Covered) and APaint.TaperBelow(APaint.Context.FileName,
    AGuide.Column);
  Result := TAtlasGuideStroke.EndOf(mRow);
end;

/// <summary>Eine Blocklinie in der Zeile von APaint; liefert, wie sie endet.</summary>
function PaintGuide(const APaint: TGuidePaint; const AGuide: TAtlasPairLineGuide): TAtlasGuideEnd;
const
  cMinStroke = 3;
var
  mCell: TRect;
  mStroke: TGuideStroke;
begin
  mCell := APaint.Context.EditorState.GetCharacterPosPx(AGuide.Column, APaint.Context.EditorLineNum);
  mStroke.Rect := APaint.Rect;
  mStroke.Width := APaint.Width;
  mStroke.Back := APaint.Back;
  mStroke.HasBack := APaint.HasBack;
  mStroke.X := TAtlasGuideStroke.StrokeX(mCell.Left, mCell.Width, APaint.Width, APaint.Code.Left, APaint.Code.Right,
    TAtlasStickyLimits.cGuideMargin);
  // Deckkraft: Linie mit dem Hintergrund gemischt, damit sie zurücktritt.
  mStroke.Color := APaint.Nesting.Color(APaint.Palette, AGuide.Depth, AGuide.Routine);
  mStroke.Dashed := APaint.Nesting.OwnColor(AGuide.Routine);
  if APaint.HasBack and (APaint.Opacity < 100) then
  begin
    mStroke.Color := TAtlasColorMath.Mix(mStroke.Color, APaint.Back, APaint.Opacity / 100);
  end;
  Result := GuideEnd(APaint, AGuide);
  case Result of
    TAtlasGuideEnd.TaperTop:
      PaintTaper(APaint.DC, mStroke, False);
    TAtlasGuideEnd.TaperBottom:
      begin
        mStroke.Rect.Bottom := APaint.Rect.Top + Min(APaint.Context.EditControl.ClientHeight - APaint.Rect.Top,
          APaint.Rect.Height);
        PaintTaper(APaint.DC, mStroke, True);
      end;
    TAtlasGuideEnd.Line:
      PaintStroke(APaint.DC, mStroke, AGuide, Max(cMinStroke, mCell.Width div 2));
    TAtlasGuideEnd.Skip:
      begin
        // Rest unter der letzten Zeile: keine Linie.
      end;
  end;
end;

{ TAtlasEditorPairs.TPairRun }

constructor TAtlasEditorPairs.TPairRun.Create(const ARect: TRect; AColumn: Integer; const AText: string;
  const AContext: INTACodeEditorPaintContext);
begin
  Rect := ARect;
  Column := AColumn;
  Text := AText;
  Context := AContext;
  Line := AContext.LogicalLineNum - 1;
  Original := AContext.Canvas.Font.Color;
  Colors := nil;
  SetLength(Colors, Length(AText));
  Unpaired := nil;
  SetLength(Unpaired, Length(AText));
  Dimmed := nil;
  SetLength(Dimmed, Length(AText));
  Found := False;
  Tinted := False;
  Colored := False;
  OwnerColored := False;
  Fill(Original);
end;

procedure TAtlasEditorPairs.TPairRun.Fill(AColor: TColor);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Colors) do
  begin
    Colors[mIndex] := AColor;
  end;
end;

procedure TAtlasEditorPairs.TPairRun.Mark(const AMark: TAtlasPairMark; const APalette: TAtlasColors;
  const ANesting: TAtlasRoutineNesting);
begin
  Found := True;
  if AMark.Token.Owner then
  begin
    OwnerColored := True;
  end
  else
  begin
    Colored := True;
  end;
  if AMark.Token.Unpaired then
  begin
    Colors[AMark.Index] := TColor(APalette.Error);
    Unpaired[AMark.Index] := True;
  end
  else
  begin
    Colors[AMark.Index] := TColor(ANesting.Color(APalette, AMark.Token.Depth, AMark.Token.Routine));
  end;
end;

procedure TAtlasEditorPairs.TPairRun.KeepContrast;
var
  mIndex: Integer;
  mBack: TAtlasColor;
begin
  // Zeilen mit eigenem Hintergrund (Haltepunkt, Ausführungspunkt, Fehlerzeile): Eine Paarfarbe, die dort zu
  // wenig absticht, weicht der Schriftfarbe, die die IDE für die Zeile vorbereitet hat.
  mBack := TAtlasColor(ColorToRGB(Context.Canvas.Brush.Color));
  for mIndex := 0 to High(Colors) do
  begin
    if (Colors[mIndex] <> Original) and not Dimmed[mIndex] and
      (TAtlasColorMath.Contrast(TAtlasColor(ColorToRGB(Colors[mIndex])), mBack) < cMinPairContrast) then
    begin
      Colors[mIndex] := Original;
    end;
  end;
end;

procedure TAtlasEditorPairs.TPairRun.Tint(const ASpans: TArray<TAtlasColumnSpan>; ATint: TColor);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Colors) do
  begin
    if not Dimmed[mIndex] and TAtlasColumnSpan.Contains(ASpans, Column + mIndex) then
    begin
      Colors[mIndex] := ATint;
      Found := True;
      Tinted := True;
    end;
  end;
end;

function TAtlasEditorPairs.TPairRun.AnyDimmed: Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to High(Dimmed) do
  begin
    Result := Result or Dimmed[mIndex];
  end;
end;

procedure TAtlasEditorPairs.TPairRun.Draw(AError: TAtlasColor);
var
  mCanvas: TCanvas;
  mCell, mTop, mIndex, mSaved: Integer;
  mDC: HDC;
  mClip: TRect;
begin
  // Direkt im DC und mit gesichertem Zustand: Die IDE setzt die Textfarbe nur beim Wechsel des Attributs; eine
  // stehengebliebene Paarfarbe färbte sonst Teile späterer Läufe ein (z. B. nach dem Neuzeichnen unter einem
  // Tooltip).
  mCanvas := Context.Canvas;
  mCell := Context.CellSize.cx;
  if mCell <= 0 then
  begin
    mCell := mCanvas.TextWidth('W');
  end;
  mTop := Rect.Top + (Rect.Height - mCanvas.TextHeight('Wg')) div 2;
  // Waagrechter Bildlauf: Ein Lauf, der über den linken Rand der Codefläche ragt, beginnt im Rand; ohne Beschnitt
  // übermalten Hintergrund und Text die Zeilennummern und die Atlas-Spalte.
  mClip := TAtlasEditorCodeClip.Area(Context, Rect);
  if mClip.IsEmpty then
  begin
    Exit;
  end;
  mDC := mCanvas.Handle;
  mSaved := SaveDC(mDC);
  try
    IntersectClipRect(mDC, mClip.Left, mClip.Top, mClip.Right, mClip.Bottom);
    mCanvas.FillRect(mClip);
    SetBkMode(mDC, TRANSPARENT);
    for mIndex := 0 to High(Colors) do
    begin
      if Unpaired[mIndex] then
      begin
        MarkUnpaired(mDC, TRect.Create(Rect.Left + mIndex * mCell, Rect.Top, Rect.Left + (mIndex + 1) * mCell,
          Rect.Bottom), AError, TAtlasColor(ColorToRGB(mCanvas.Brush.Color)));
      end;
      SetTextColor(mDC, ColorToRGB(Colors[mIndex]));
      Winapi.Windows.TextOut(mDC, Rect.Left + mIndex * mCell, mTop, PChar(Text) + mIndex, 1);
    end;
  finally
    RestoreDC(mDC, mSaved);
  end;
end;

{ TAtlasEditorPairs }

constructor TAtlasEditorPairs.Create(const AAnalysis: IAtlasPairAnalysis; const AElements: IAtlasEditorElements;
  const AProblems: IAtlasProblemStore; const AHeader: TAtlasPairsHeader);
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FAnalysis := AAnalysis;
  FPaint.Elements := AElements;
  FHeader := AHeader;
  FIndex := -1;
  // Die Einstellungen liest erst BeginPaint; bis dahin ist FPaint.Settings.Enabled False und nichts wird gefärbt.
  FCatchUp := TAtlasPairsCatchUp.Create;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FDimming := TAtlasPairsDimming.Create(AElements, AProblems);
  FEvents.OnEditorBeginPaint := BeginPaint;
  FEvents.OnEditorPaintText := PaintText;
  FEvents.OnEditorPaintLine := PaintLine;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
end;

destructor TAtlasEditorPairs.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  if FEvents <> nil then
  begin
    FEvents.OnEditorBeginPaint := nil;
    FEvents.OnEditorPaintText := nil;
    FEvents.OnEditorPaintLine := nil;
  end;
  FEventsRef := nil;
  FDimming.Free;
  FCatchUp.Free;
  inherited Destroy;
end;

procedure TAtlasEditorPairs.BeginPaint(const Editor: TWinControl; const ForceFullRepaint: Boolean);
begin
  // Durch die Sicherung abgeschaltet (#493).
  if TAtlasGuard.Disabled(TAtlasFeature.Pairs) then
  begin
    Exit;
  end;
  try
    FCheck := True;
    // Die einzige Kopie des Einstellungsrecords je Zeichnen; Läufe und Zeilen lesen FPaint.
    FPaint.Settings := TAtlasStructureSettings.Shared;
    FPaint.Structure := TAtlasStructureSettings.Current;
    FDimming.BeginPaint(FPaint.Settings);
    FBaseTextHeight := 0;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Pairs, E);
  end;
end;

// Die Signatur gibt das Ereignis OnEditorPaintText der Open Tools API vor; die Arbeit macht ColorRun.
// lsp-ignore: metric-parameter-count
procedure TAtlasEditorPairs.PaintText(const Rect: TRect; const ColNum: SmallInt; const Text: string;
  const SyntaxCode: TOTASyntaxCode; const Hilight, BeforeEvent: Boolean; var AllowDefaultPainting: Boolean;
  const Context: INTACodeEditorPaintContext);
var
  mRun: TPairRun;
begin
  // Durch die Sicherung abgeschaltet (#493); markierten Text zeichnet die IDE.
  if TAtlasGuard.Disabled(TAtlasFeature.Pairs) or not BeforeEvent or Hilight or (Text = '') or (Context = nil) then
  begin
    Exit;
  end;
  try
    mRun := TPairRun.Create(Rect, ColNum, Text, Context);
    if ColorRun(mRun) then
    begin
      AllowDefaultPainting := False;
    end;
  except
    // Zeichnen darf die IDE nie stören; die IDE zeichnet dann selbst.
    on E: Exception do
    begin
      AllowDefaultPainting := True;
      TAtlasGuard.Report(TAtlasFeature.Pairs, E);
    end;
  end;
end;

procedure TAtlasEditorPairs.PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
  var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mLine: Integer;
  mCode: TRect;
begin
  // Durch die Sicherung abgeschaltet (#493).
  if TAtlasGuard.Disabled(TAtlasFeature.Pairs) or BeforeEvent or (Stage <> plsEndPaint) or (Context = nil) then
  begin
    Exit;
  end;
  try
    FEdges.RepaintMoved(Context);
    PaintBand(Rect, Context);
    if GuidesLine(Rect, Context, mLine, mCode) then
    begin
      PaintGuides(Rect, Context, mLine, mCode);
    end;
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
    begin
      FGuidesOff := True;
      TAtlasGuard.Report(TAtlasFeature.Pairs, E);
    end;
  end;
end;

procedure TAtlasEditorPairs.EnsureAnalysis(const AContext: INTACodeEditorPaintContext);
begin
  if FCheck or not TAtlasEditorBuffer.Shows(AContext.EditView, FFileName) then
  begin
    Refresh(AContext);
  end;
end;

procedure TAtlasEditorPairs.Refresh(const AContext: INTACodeEditorPaintContext);
var
  mView: IOTAEditView;
  mSource: TAtlasPairSource;
  mActivity: IInterface;
begin
  FCheck := False;
  mView := AContext.EditView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    Exit;
  end;
  mSource := Default(TAtlasPairSource);
  mSource.Text := TAtlasEditorBuffer.Text(mView.Buffer);
  mSource.Owners := FPaint.Settings.PairOwners and
    not FPaint.Elements.FileHidden(TAtlasDrawnElement.PairOwners, AContext.FileName);
  mSource.RoutineStyle := FPaint.Settings.NestedRoutines;
  mSource.RoutineBand := FPaint.Settings.NestedRoutineBand;
  if (FLines <> nil) and TAtlasEditorBuffer.Shows(mView, FFileName) and FLines.Current(mSource) then
  begin
    Exit;
  end;
  mActivity := TAtlasActivity.Scope('Klammerpaare');
  FNesting := TAtlasRoutineNesting.FromSettings(FPaint.Settings);
  FFileName := AContext.FileName;
  FCatchUp.Analyzed;
  FLines := nil;
  mSource.TabWidth := TAtlasEditorBuffer.TabWidth(mView.Buffer);
  FLines := FAnalysis.Analyze(mSource);
  FGuidesOff := False;
end;

{ TAtlasEditorPairs.TBackdrop }

function TAtlasEditorPairs.TBackdrop.PaletteFor(const AContext: INTACodeEditorPaintContext;
  const ASettings: TAtlasPluginSettings): TAtlasColors;
begin
  // Der vorbereitete Pinsel ist der Hintergrund des Editor-Farbschemas.
  if (AContext <> nil) and (AContext.Canvas <> nil) then
  begin
    Color := AContext.Canvas.Brush.Color;
    Known := True;
  end;
  Result := Palette(ASettings);
end;

function TAtlasEditorPairs.TBackdrop.Palette(const ASettings: TAtlasPluginSettings): TAtlasColors;
begin
  if Known then
  begin
    Result := TAtlasColors.ForBackground(TAtlasColor(ColorToRGB(Color)));
  end
  else
  begin
    Result := TAtlasIdeStyle.Colors;
  end;
  Result := TAtlasRoutineNesting.PairPalette(Result, ASettings);
end;

/// <summary>Tabweite des Puffers von AContext.</summary>
function TabWidthOf(const AContext: INTACodeEditorPaintContext): Integer;
var
  mView: IOTAEditView;
begin
  Result := cDefaultTabWidth;
  mView := AContext.EditView;
  if (mView <> nil) and (mView.Buffer <> nil) then
  begin
    Result := TAtlasEditorBuffer.TabWidth(mView.Buffer);
  end;
end;

function TAtlasEditorPairs.ColorRun(var ARun: TPairRun): Boolean;
var
  mSpans, mMovable: TArray<TAtlasColumnSpan>;
  mColorsOn: Boolean;
  mPalette: TAtlasColors;
begin
  Result := False;
  // Inaktive {$IFDEF}-Zweige (#615): ganze Läufe gleich, Teile zeichenweise.
  if FDimming.NeedsTabWidth then
  begin
    FDimming.TabWidth := TabWidthOf(ARun.Context);
  end;
  mSpans := FDimming.Inactive(ARun.Context.FileName, ARun.Line);
  mMovable := FDimming.Movable(ARun.Context.FileName, ARun.Line);
  mColorsOn := FPaint.Settings.PairColors and
    not FPaint.Elements.FileHidden(TAtlasDrawnElement.PairColors, ARun.Context.FileName);
  if (Length(mSpans) = 0) and (Length(mMovable) = 0) and not mColorsOn then
  begin
    Exit;
  end;
  mPalette := FBackdrop.PaletteFor(ARun.Context, FPaint.Settings);
  if (Length(mSpans) > 0) and DimRun(ARun, mSpans) then
  begin
    Exit(True);
  end;
  TintMovable(ARun, mMovable, mPalette);
  if mColorsOn then
  begin
    ColorPairs(ARun, mPalette);
  end;
  if ARun.Found then
  begin
    ARun.KeepContrast;
    ReportRun(ARun, mSpans);
    ARun.Draw(mPalette.Error);
    Result := True;
  end;
end;

function TAtlasEditorPairs.DimRun(var ARun: TPairRun; const ASpans: TArray<TAtlasColumnSpan>): Boolean;
var
  mDim: TColor;
  mIndex: Integer;
begin
  Result := TAtlasColumnSpan.Covers(ASpans, ARun.Column, Length(ARun.Text));
  mDim := TColor(TAtlasPairsDimming.DimColor(TAtlasColor(ColorToRGB(ARun.Context.Canvas.Font.Color)),
    TAtlasColor(ColorToRGB(ARun.Context.Canvas.Brush.Color))));
  if Result then
  begin
    ARun.Fill(mDim);
    ARun.Draw(0);
    FDimming.Report(ARun.Context.FileName, ARun.Line, ARun.Rect, TopRowOf(ARun.Context));
    Exit;
  end;
  // Teile einer Zeile nur, wenn der Lauf dort im Text der Diagnosen steht (wie bei den Paaren).
  if not FDimming.InDiagnosedLine(ARun.Context.FileName, ARun.Line, ARun.Text, ARun.Column) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ARun.Colors) do
  begin
    if TAtlasColumnSpan.Contains(ASpans, ARun.Column + mIndex) then
    begin
      ARun.Colors[mIndex] := mDim;
      ARun.Dimmed[mIndex] := True;
      ARun.Found := True;
    end;
  end;
end;

procedure TAtlasEditorPairs.TintMovable(var ARun: TPairRun; const ASpans: TArray<TAtlasColumnSpan>;
  const APalette: TAtlasColors);
begin
  // Wie beim Abblenden nur, wenn der Lauf im Text der Diagnosen an dieser Stelle steht.
  if (Length(ASpans) > 0) and (TAtlasColumnSpan.Covers(ASpans, ARun.Column, Length(ARun.Text)) or
    FDimming.InDiagnosedLine(ARun.Context.FileName, ARun.Line, ARun.Text, ARun.Column)) then
  begin
    ARun.Tint(ASpans, TColor(TAtlasPairsDimming.MovableColor(APalette.Accent,
      TAtlasColor(ColorToRGB(ARun.Original)))));
  end;
end;

procedure TAtlasEditorPairs.ColorPairs(var ARun: TPairRun; const APalette: TAtlasColors);
var
  mMarks: TArray<TAtlasPairMark>;
  mMark: TAtlasPairMark;
begin
  EnsureAnalysis(ARun.Context);
  // Nur einfärben, wenn der Lauf in der analysierten Zeile an dieser Stelle steht. Die IDE meldet beim Neuzeichnen
  // von Teilbereichen nicht immer die Zeile des Laufs; sonst landeten Paarfarben mitten in Bezeichnern anderer
  // Zeilen.
  if (FLines = nil) or not FLines.RunMarks(ARun.Line, ARun.Text, ARun.Column, mMarks) then
  begin
    FCatchUp.Mismatched(TAtlasIdeEditorRefresh.InvalidateCurrent);
    Exit;
  end;
  for mMark in mMarks do
  begin
    if not ARun.Dimmed[mMark.Index] then
    begin
      ARun.Mark(mMark, APalette, FNesting);
    end;
  end;
end;

procedure TAtlasEditorPairs.ReportRun(const ARun: TPairRun; const ASpans: TArray<TAtlasColumnSpan>);
begin
  if ARun.Colored then
  begin
    FPaint.Elements.Painted(TAtlasHideTarget.Create(TAtlasDrawnElement.PairColors, ARun.Context.FileName,
      ARun.Line, ''), ARun.Rect, TopRowOf(ARun.Context), ARun.Rect.Height);
  end;
  if ARun.OwnerColored then
  begin
    FPaint.Elements.Painted(TAtlasHideTarget.Create(TAtlasDrawnElement.PairOwners, ARun.Context.FileName,
      ARun.Line, ''), ARun.Rect, TopRowOf(ARun.Context), ARun.Rect.Height);
  end;
  if (Length(ASpans) > 0) and ARun.AnyDimmed then
  begin
    FDimming.Report(ARun.Context.FileName, ARun.Line, ARun.Rect, TopRowOf(ARun.Context));
  end;
  if ARun.Tinted then
  begin
    FPaint.Elements.Painted(TAtlasHideTarget.Create(TAtlasDrawnElement.MovableUses, ARun.Context.FileName,
      ARun.Line, ''), ARun.Rect, TopRowOf(ARun.Context), ARun.Rect.Height);
  end;
end;

function TAtlasEditorPairs.GuidesLine(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  out ALine: Integer; out ACode: TRect): Boolean;
begin
  Result := False;
  ALine := AContext.LogicalLineNum - 1;
  ACode := TRect.Empty;
  if not (FPaint.Settings.PairColors and FPaint.Settings.PairGuides) or
    FPaint.Elements.FileHidden(TAtlasDrawnElement.PairGuides, AContext.FileName) then
  begin
    Exit;
  end;
  EnsureAnalysis(AContext);
  // Unter dem mitlaufenden Kopf zeichnet der Kopf die Linien selbst, jede erst unter ihrem Element.
  if FGuidesOff or (FLines = nil) or (Length(FLines.Guides(ALine)) = 0) or
    TAtlasIdeEditorCover.Covers(ARect, AContext) then
  begin
    Exit;
  end;
  Result := LineMatches(AContext, ALine, ACode);
  if not Result then
  begin
    FCatchUp.Mismatched(TAtlasIdeEditorRefresh.InvalidateCurrent);
  end;
end;

procedure TAtlasEditorPairs.PaintGuides(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  ALine: Integer; const ACode: TRect);
var
  mPaint: TGuidePaint;
  mGuide: TAtlasPairLineGuide;
  mSaved: Integer;
  mEdge: Boolean;
begin
  if FBaseTextHeight <= 0 then
  begin
    FBaseTextHeight := TAtlasIdeStyle.BaseTextHeight;
  end;
  // Hintergrund aus den Textläufen: Beim Zeichnen der Zeile ist der Pinsel nicht sicher der des Editors.
  mPaint.Palette := FBackdrop.Palette(FPaint.Settings);
  mPaint.Rect := ARect;
  mPaint.Code := ACode;
  mPaint.Context := AContext;
  mPaint.Opacity := FPaint.Structure.PairGuideOpacity;
  mPaint.Width := TAtlasGuides.PenWidth(FPaint.Structure.PairGuideWidth, AContext.CellSize.cy,
    FBaseTextHeight);
  mPaint.Covered := FHeader.CoverRows(AContext);
  mPaint.TaperBelow := FHeader.TaperBelow;
  mPaint.Back := TAtlasColor(ColorToRGB(FBackdrop.Color));
  mPaint.HasBack := FBackdrop.Known;
  mPaint.Nesting := FNesting;
  mPaint.DC := AContext.Canvas.Handle;
  mSaved := SaveDC(mPaint.DC);
  try
    // Nicht in den Rand zeichnen; nur die Linie vor Spalte 1 darf ein paar Pixel hineinragen.
    if ACode.Right > ACode.Left then
    begin
      IntersectClipRect(mPaint.DC, ACode.Left - TAtlasStickyLimits.cGuideMargin, ARect.Top, ARect.Right, ARect.Bottom);
    end;
    mEdge := False;
    for mGuide in FLines.Guides(ALine) do
    begin
      mEdge := (PaintGuide(mPaint, mGuide) <> TAtlasGuideEnd.Line) or mEdge;
    end;
    if mEdge then
    begin
      FEdges.Remember(AContext);
    end;
  finally
    RestoreDC(mPaint.DC, mSaved);
  end;
  FPaint.Elements.Painted(TAtlasHideTarget.Create(TAtlasDrawnElement.PairGuides, AContext.FileName, ALine, ''),
    ACode, TopRowOf(AContext), ARect.Height);
end;

procedure TAtlasEditorPairs.PaintBand(const ARect: TRect; const AContext: INTACodeEditorPaintContext);
var
  mLine, mDepth, mRoutine: Integer;
  mCode: TRect;
begin
  if not (FPaint.Settings.PairColors and FPaint.Settings.NestedRoutineBand) or
    FPaint.Elements.FileHidden(TAtlasDrawnElement.PairColors, AContext.FileName) then
  begin
    Exit;
  end;
  EnsureAnalysis(AContext);
  mLine := AContext.LogicalLineNum - 1;
  // Unter dem mitlaufenden Kopf nicht: der Kopf deckt die Zeile ab.
  if (FLines = nil) or not FLines.BandAt(mLine, mDepth, mRoutine) or TAtlasIdeEditorCover.Covers(ARect, AContext) or
    not LineMatches(AContext, mLine, mCode) then
  begin
    Exit;
  end;
  TAtlasIdeStyle.Blend(AContext.Canvas.Handle, TRect.Create(Max(ARect.Left, mCode.Left), ARect.Top, ARect.Right,
    ARect.Bottom), ColorToRGB(TColor(FNesting.Color(FBackdrop.Palette(FPaint.Settings), mDepth, mRoutine))),
    cBandAlpha);
end;

function TAtlasEditorPairs.LineMatches(const AContext: INTACodeEditorPaintContext; ALine: Integer;
  out ACode: TRect): Boolean;
var
  mState: INTACodeEditorLineState;
begin
  // Wie bei den Läufen: nur, wenn die Zeile zur Analyse passt.
  ACode := TRect.Empty;
  mState := AContext.LineState;
  Result := (mState <> nil) and (FLines <> nil) and FLines.LineMatches(ALine, mState.Text);
  if Result then
  begin
    ACode := mState.CodeRect;
  end;
end;

{ TAtlasEditorPairs.TEdges }

procedure TAtlasEditorPairs.TEdges.RepaintMoved(const AContext: INTACodeEditorPaintContext);
var
  mServices: INTACodeEditorServices;
  mLine: Integer;
begin
  if (Length(Lines) = 0) or (TopRowOf(AContext) = Top) then
  begin
    Exit;
  end;
  // Danach leeren: Die neu gezeichneten Zeilen merken sich mit der neuen obersten Zeile selbst wieder.
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    for mLine in Lines do
    begin
      TAtlasIdeEditorRefresh.InvalidateTopLine(mServices, mLine);
    end;
  end;
  Lines := nil;
end;

procedure TAtlasEditorPairs.TEdges.Remember(const AContext: INTACodeEditorPaintContext);
var
  mLine: Integer;
begin
  if TopRowOf(AContext) <> Top then
  begin
    Lines := nil;
    Top := TopRowOf(AContext);
  end;
  for mLine in Lines do
  begin
    if mLine = AContext.LogicalLineNum then
    begin
      Exit;
    end;
  end;
  Lines := Lines + [AContext.LogicalLineNum];
end;

end.
