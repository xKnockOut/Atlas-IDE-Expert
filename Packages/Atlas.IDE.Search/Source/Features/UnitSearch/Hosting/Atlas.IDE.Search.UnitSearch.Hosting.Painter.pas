/// <summary>Zeichnen des Fensters „Units suchen“ und seiner Vorschau aus dem Zustand des Fensters.</summary>
/// <remarks>
/// Zeichnen des Fensters „Units suchen“ (#777) aus TAtlasUnitSearchData:
///   Kopf:    Suchfeld mit Filterchips aus der Tippsyntax, rechts Projekt /
///            Ordner / Flach.
///   Modus:   „Unit verwenden in &lt;Unit&gt;“ mit Umschalter interface /
///            implementation (#786), „Formulare suchen“.
///   Chips:   Herkunft und Art.
///   Liste:   virtuell (nur sichtbare Zeilen), zwei Zeilen je Unit,
///            Gruppenköpfe mit Trefferzahl und Pfeil.
///   Vorschau rechts (TAtlasUnitSearchPreviewPainter), Aktionsleiste,
///   Fußzeile mit Tasten und „n von m“.
/// Beim Zeichnen merkt sich der Painter, was wo liegt (HitAt).</remarks>
unit Atlas.IDE.Search.UnitSearch.Hosting.Painter;

interface

uses
  System.SysUtils,
  System.Types,
  System.Generics.Collections,
  Vcl.Graphics,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Search.UnitSearch.Contract,
  Atlas.IDE.Search.UnitSearch.Hosting.Data;

type
  /// <summary>Schriften des Fensters: Oberfläche, klein, nichtproportional.</summary>
  TAtlasUnitSearchFonts = record
    UI: TFont;
    Small: TFont;
    Mono: TFont;
  end;

  TAtlasUnitSearchPainter = class
  public const
    /// <summary>Abstand des Suchfelds zum oberen und unteren Rand des Kopfs, bei 96 dpi; dort verschiebt die Maus
    /// das Fenster.</summary>
    cInputInset = 7;
  private
    FData: TAtlasUnitSearchData;
    FColors: TAtlasColors;
    FFonts: TAtlasUnitSearchFonts;
    FAreas: TList<TAtlasUnitSearchHitArea>;
    FCanvas: TCanvas;
    FClient: TRect;
    /// <summary>AValue (bei 96 dpi) skaliert.</summary>
    function S(AValue: Integer): Integer;
    /// <summary>Merkt sich die Fläche ARect der Art AKind mit dem Wert AValue für HitAt.</summary>
    procedure AddArea(AKind: TAtlasUnitSearchHit; const ARect: TRect; AValue: Integer);
    /// <summary>Wie AddArea, aber nur der Teil von ARect in der Liste; nichts, wenn er ganz außerhalb liegt.
    /// </summary>
    procedure AddListArea(AKind: TAtlasUnitSearchHit; const ARect: TRect; AValue: Integer);
    /// <summary>Zeichnet AText in ARect mit durchsichtigem Hintergrund.</summary>
    procedure Text(const AText: string; ARect: TRect; AFormat: Cardinal);
    /// <summary>Setzt Füllung, Stift und Schrift des Canvas.</summary>
    procedure SetColors(AFill, APen, AFont: TAtlasColor);
    /// <summary>Zeichnet einen Chip ab AX und rückt AX dahinter; passt er nicht vor ARight, entfällt er.</summary>
    procedure DrawChip(var AX: Integer; AY: Integer; const ACaption: string; AOn: Boolean; AValue: Integer;
      ARight: Integer);
    /// <summary>Umschalter Projekt / Ordner / Flach rechts im Kopf; Ergebnis: linker Rand.</summary>
    function DrawGroupingSwitch: Integer;
    /// <summary>Zeichnet den Kopf: Suchfeld mit Akzentrahmen, getippte Filter als Chips und den Umschalter der
    /// Gruppierung.</summary>
    procedure DrawHeader;
    /// <summary>Umschalter interface / implementation in ABar; Ergebnis: linker Rand.</summary>
    function DrawSectionSwitch(const ABar: TRect): Integer;
    /// <summary>Zeichnet die Moduszeile mit ACaption und dem Umschalter interface / implementation; nicht im Modus
    /// Suchen.</summary>
    procedure DrawMode(const ACaption: string);
    /// <summary>Zeichnet die Chips für Herkunft und Art; ohne Filter nichts.</summary>
    procedure DrawChips;
    /// <summary>Zeichnet die sichtbaren Zeilen der Liste; ohne Zeilen „wird geladen“ bzw. einen Strich.</summary>
    procedure DrawList;
    /// <summary>Zeichnet die Zeile ARow in ARect: Auswahl, Gruppenkopf oder Eintrag.</summary>
    procedure DrawRow(ARow: Integer; const ARect: TRect);
    /// <summary>Zeichnet einen Gruppenkopf mit Pfeil, Name und Trefferzahl.</summary>
    procedure DrawGroupRow(const ARow: TAtlasUnitRow; const ARect: TRect);
    /// <summary>Häkchen der Mehrfachauswahl; Ergebnis: linker Rand des Texts.</summary>
    function DrawCheck(ARow: Integer; const ARect: TRect; ALeft: Integer): Integer;
    /// <summary>Abzeichen rechtsbündig vor ARight; ARight wandert nach links.</summary>
    procedure DrawBadge(var ARight: Integer; const ARect: TRect; const AText: string; AMaxWidth, ARadius,
      AGap: Integer);
    /// <summary>Alter des Eintrags von „Zuletzt“ rechts vor den Abzeichen (#2288).</summary>
    procedure DrawAge(const AEntry: TAtlasUnitEntry; const ARect: TRect; var ARight: Integer);
    /// <summary>Zeichnet rechts die Abzeichen eines Eintrags: Projekt, Art, uses bzw. Kreis und geöffnet.</summary>
    procedure DrawRowBadges(const ARow: TAtlasUnitRow; const ARect: TRect; var ARight: Integer);
    /// <summary>Zeichnet die erste Zeile eines Eintrags: Name mit Treffern; schon in uses ausgegraut.</summary>
    procedure DrawNames(const AEntry: TAtlasUnitEntry; AInUses: Boolean; const ARect: TRect; ALeft, ARight: Integer);
    /// <summary>Zeichnet die zweite Zeile eines Eintrags: Pfad, in der Mitte gekürzt.</summary>
    procedure DrawPath(const AEntry: TAtlasUnitEntry; const ARect: TRect; ALeft: Integer);
    /// <summary>Text mit hervorgehobenen Treffern, sonst in ABase; Ergebnis: rechter Rand des Gezeichneten.
    /// </summary>
    function DrawHighlighted(const AText: string; ARect: TRect; ABase: TAtlasColor): Integer;
    /// <summary>Zeichnet die Aktionsleiste über der Fußzeile; ohne Aktionen nichts.</summary>
    procedure DrawActions;
    /// <summary>Zeichnet die Fußzeile mit Tasten, „n von m“ und der Zahl der markierten Einträge.</summary>
    procedure DrawFooter;
  public
    /// <summary>Legt den Zeichner für AData mit den Farben AColors an.</summary>
    constructor Create(AData: TAtlasUnitSearchData; const AColors: TAtlasColors);
    destructor Destroy; override;
    /// <summary>Alles außer der Vorschau auf ACanvas in AClient zeichnen; ACaption steht in der Modus-Zeile.
    /// </summary>
    procedure Paint(ACanvas: TCanvas; const AClient: TRect; const ACaption: string);
    /// <summary>Oberste Fläche an (X, Y) aus dem letzten Zeichnen.</summary>
    function HitAt(AX, AY: Integer; out AArea: TAtlasUnitSearchHitArea): Boolean;
    /// <summary>Schriften des Zeichners.</summary>
    property Fonts: TAtlasUnitSearchFonts read FFonts;
    /// <summary>Farben; nach einem Themenwechsel neu gesetzt.</summary>
    property Colors: TAtlasColors read FColors write FColors;
  end;

  /// <summary>Vorschau rechts: Name, Kenndaten und Abschnitte (#876), die nicht passenden eingeklappt.</summary>
  TAtlasUnitSearchPreviewPainter = class
  private
    FPainter: TAtlasUnitSearchPainter;
    FData: TAtlasUnitSearchData;
    /// <summary>Canvas des Zeichners.</summary>
    function Canvas: TCanvas;
    /// <summary>Daten der gezeigten Vorschau.</summary>
    function Preview: TAtlasUnitPreview;
    /// <summary>Zeichnet die Kenndaten der Unit (Zeilen, Änderung, Git) ab ATop und rückt ATop dahinter.</summary>
    procedure DrawFacts(const AArea: TRect; var ATop: Integer);
    /// <summary>Misst die Abschnitte, klappt ein, was nicht passt, und zeichnet sie ab ATop.</summary>
    procedure DrawSections(const AArea: TRect; ATop: Integer);
    /// <summary>Zeichnet die Skizze des Formulars ab ATop und rückt ATop dahinter; ohne Formular nichts.</summary>
    procedure DrawSketch(var ATop: Integer; const AArea: TRect);
    /// <summary>Höhe der Skizze bei der Breite AWidth; 0 ohne Formular.</summary>
    function SketchHeight(AWidth: Integer): Integer;
    /// <summary>Hat die Vorschau Inhalt für den Abschnitt ASection?</summary>
    function SectionPresent(ASection: TAtlasPreviewSection): Boolean;
    /// <summary>Überschrift des Abschnitts ASection.</summary>
    function SectionCaption(ASection: TAtlasPreviewSection): string;
    /// <summary>Zeichnet die Überschrift des Abschnitts ASection mit Pfeil.</summary>
    procedure DrawSectionHead(ASection: TAtlasPreviewSection; const ARect: TRect);
    /// <summary>Zeichnet (ADraw) oder misst den Inhalt des Abschnitts; Ergebnis ist die Höhe.</summary>
    function SectionBody(ASection: TAtlasPreviewSection; const AArea: TRect; ADraw: Boolean): Integer;
    /// <summary>Zeichnet (ADraw) oder misst den Pfad der Unit; Ergebnis ist die Höhe.</summary>
    function PathBody(const AArea: TRect; ADraw: Boolean): Integer;
    /// <summary>Misst den umbrochenen Text AText (höchstens AMaxHeight) und zeichnet ihn mit ADraw; Ergebnis ist die
    /// Höhe.</summary>
    function WrappedBody(const AText: string; const AArea: TRect; ADraw: Boolean; AMaxHeight: Integer;
      AFormat: Cardinal): Integer;
    /// <summary>Zeichnet (ADraw) oder misst die exportierten Typen; Ergebnis ist die Höhe.</summary>
    function TypesBody(const AArea: TRect; ADraw: Boolean): Integer;
    /// <summary>Zeichnet einen Typ mit Symbol und Namen bei ATop.</summary>
    procedure DrawType(const AType: TAtlasUnitType; const AArea: TRect; ATop: Integer);
    /// <summary>Malt Hintergrund, Name, Kenndaten und Abschnitte in ARect.</summary>
    procedure DrawContent(const ARect: TRect);
  public
    /// <summary>Legt den Zeichner der Vorschau für APainter und AData an.</summary>
    constructor Create(APainter: TAtlasUnitSearchPainter; AData: TAtlasUnitSearchData);
    /// <summary>Zeichnet die Vorschau, falls sichtbar.</summary>
    procedure Paint;
  end;

/// <summary>Beschriftung der Aktion AAction.</summary>
function UnitSearchActionCaption(AAction: TAtlasUnitSearchAction): string;
/// <summary>Aktion AAction wird angeboten (In uses aufnehmen nur mit AOptions.AddUses).</summary>
function UnitSearchActionVisible(const AOptions: TAtlasUnitSearchOptions; AAction: TAtlasUnitSearchAction): Boolean;

implementation

uses
  Winapi.Windows,
  System.Math,
  Atlas.Plugin.Completion.Presentation,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Search.UnitSearch.Hosting.Texts;

const
  cLine = DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX;
  cLineEllipsis = cLine or DT_END_ELLIPSIS;
  cCentered = cLine or DT_CENTER;
  /// <summary>Streuwert der Projektfarbe: 24 Bit, Faktor je Zeichen.</summary>
  cHashMask = $FFFFFF;
  cHashFactor = 31;
  /// <summary>Schriftgrad der nichtproportionalen Schrift und der Beschriftungen in der Formularskizze.</summary>
  cMonoFontSize = 9;
  cSketchFontSize = 7;

  // Alle Maße in logischen Pixeln bei 96 dpi; S rechnet sie auf die Auflösung des Fensters um.
  // Chips (Filter im Suchfeld und in der Chipzeile): Höhe (zugleich Rundung), Innenabstand beider Seiten, Abstand.
  cChipHeight = 22;
  cChipPadding = 16;
  cChipGap = 6;
  /// <summary>Platz, der rechts neben den getippten Filtern zum Weitertippen bleibt.</summary>
  cChipTypeRoom = 80;
  /// <summary>Trenner zwischen Herkunft und Art: Abstand zur Ober- und Unterkante der Chips.</summary>
  cChipSeparatorInset = 3;
  // Umschalter (Gruppierung, interface / implementation): Innenabstand beider Seiten, Abstand oben und unten.
  cSwitchPadding = 20;
  cGroupingInset = 9;
  cSectionSwitchInset = 4;
  // Suchfeld: Rundung, Abstand der Chips zum Rand, Abstand des Texts zu den Chips.
  cInputRadius = 8;
  cInputPadding = 8;
  cInputTextInset = 4;
  /// <summary>Einzug der Beschriftung in der Modus-Zeile.</summary>
  cModeIndent = 12;
  // Liste: Einzug der Zeilen, Bildlaufleiste (Abstand der linken Kante zum Rand, kleinste Höhe).
  cRowInset = 4;
  cScrollThumbLeft = 6;
  cScrollThumbMinHeight = 20;
  // Farbmarke des Projekts im Gruppenkopf: rechte Kante, Abstand oben und unten.
  cGroupMarkRight = 5;
  cGroupMarkInset = 6;
  // Häkchen der Mehrfachauswahl: Kästchen, Rundung, Abstand zum Text, Punkte des Hakens im Kästchen.
  cCheckSize = 14;
  cCheckRadius = 4;
  cCheckGap = 8;
  cTickStartX = 3;
  cTickStartY = 7;
  cTickBottomX = 6;
  cTickBottomY = 10;
  cTickEndX = 11;
  cTickEndY = 4;
  // Abzeichen: Innenabstand beider Seiten, Ober- und Unterkante in der Zeile, Einzug des Texts.
  cBadgePadding = 12;
  cBadgeTop = 4;
  cBadgeBottom = 20;
  cBadgeTextInset = 5;
  // Abzeichen Projekt (Anteil der Projektfarbe, Breite, Rundung, Abstand), Art und uses (Rundung, Abstand, Breite).
  cProjectBadgeTint = 0.25;
  cProjectBadgeWidth = 150;
  cProjectBadgeRadius = 8;
  cProjectBadgeGap = 11;
  cKindBadgeRadius = 6;
  cBadgeGap = 13;
  cUseBadgeWidth = 220;
  cUseBadgeRadius = 8;
  // Punkt „geöffnet“: Durchmesser, Abstand oben, Platz bis zum nächsten Abzeichen.
  cOpenDotSize = 8;
  cOpenDotTop = 8;
  cOpenDotStep = 14;
  // Zeile einer Unit: Name oben bis cNameBottom, Platz für die Caption dahinter, Pfad ab cPathTop.
  cNameTop = 2;
  cNameBottom = 22;
  cCaptionRoom = 30;
  cPathTop = 21;
  /// <summary>Pfad nicht kürzer als so viele Zeichen; je Schritt um ein cPathShrinkSteps-tel kürzen.</summary>
  cPathMinChars = 8;
  cPathShrinkSteps = 20;
  // Aktionsleiste: Abstand oben und unten, Innenabstand beider Seiten, Rundung, Abstand der Knöpfe.
  cActionInset = 6;
  cActionPadding = 18;
  cActionRadius = 6;
  cActionGap = 6;
  /// <summary>Abstand zwischen Text und Zähler in der Fußzeile.</summary>
  cFooterGap = 16;
  // Vorschau: Innenabstand links und rechts, Griff des Teilers je Seite, Höhe des Namens, Höhe und Schritt einer
  // Textzeile.
  cPreviewPadding = 12;
  cSplitterGrip = 3;
  cPreviewNameHeight = 20;
  cTextLineHeight = 16;
  cTextLineStep = 22;
  /// <summary>Lücke unter dem Kopf eines Abschnitts und vor der Marke „eingeklappt“.</summary>
  cSectionHeadGap = 4;
  cAutoTagGap = 8;
  /// <summary>Höchste Höhe der Kopfzeilen der Unit in der Vorschau.</summary>
  cHeaderMaxHeight = 140;
  // Formularskizze: höchste Höhe, Titelleiste, Einzug der Caption, Akzent je Verschachtelungstiefe und höchstens.
  cSketchMaxHeight = 180;
  cSketchTitleHeight = 14;
  cSketchTextInset = 4;
  cSketchDepthTint = 0.08;
  cSketchMaxTint = 0.45;
  // Typen der Vorschau: Schritt je Typ, Symbol (Breite, Unterkante, Rundung), Einzug des Namens.
  cTypeStep = 17;
  cTypeSymbolSize = 16;
  cTypeSymbolBottom = 15;
  cTypeSymbolRadius = 4;
  cTypeIndent = 22;

function C(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

function UnitSearchActionCaption(AAction: TAtlasUnitSearchAction): string;
begin
  case AAction of
    TAtlasUnitSearchAction.Open: Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOpen);
    TAtlasUnitSearchAction.OpenForm: Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOpenForm);
    TAtlasUnitSearchAction.AddUses: Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchAddUses);
    TAtlasUnitSearchAction.OpenTests:
      Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOpenTests);
    TAtlasUnitSearchAction.CopyPaths:
      Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchCopyPaths);
    TAtlasUnitSearchAction.ShowProject:
      Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchShowProject);
  else
    Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchShowExplorer);
  end;
end;

function UnitSearchActionVisible(const AOptions: TAtlasUnitSearchOptions; AAction: TAtlasUnitSearchAction): Boolean;
begin
  Result := (AAction <> TAtlasUnitSearchAction.AddUses) or AOptions.AddUses;
end;

function OriginCaption(AOrigin: TAtlasUnitOrigin): string;
begin
  case AOrigin of
    TAtlasUnitOrigin.Active: Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOriginActive);
    TAtlasUnitOrigin.Group: Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOriginGroup);
    TAtlasUnitOrigin.SearchPath:
      Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOriginSearchPath);
  else
    Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchOriginLibrary);
  end;
end;

function KindCaption(AKind: TAtlasUnitKind): string;
begin
  case AKind of
    TAtlasUnitKind.Form: Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchKindForm);
    TAtlasUnitKind.Frame: Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchKindFrame);
    TAtlasUnitKind.DataModule: Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchKindDataModule);
    TAtlasUnitKind.Test: Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchKindTest);
    TAtlasUnitKind.Include: Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchKindInclude);
  else
    Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchKindUnit);
  end;
end;

function KindShort(AKind: TAtlasUnitKind): string;
begin
  case AKind of
    TAtlasUnitKind.Form: Result := 'FORM';
    TAtlasUnitKind.Frame: Result := 'FRAME';
    TAtlasUnitKind.DataModule: Result := 'DM';
    TAtlasUnitKind.Test: Result := 'TEST';
    TAtlasUnitKind.Include: Result := 'INC';
  else
    Result := 'UNIT';
  end;
end;

/// <summary>Feste Farbe je Projektname aus den Paarfarben der Palette.</summary>
function ProjectColor(const AColors: TAtlasColors; const AProject: string): TAtlasColor;
var
  mHash: Cardinal;
  mIndex: Integer;
begin
  mHash := 0;
  for mIndex := 1 to Length(AProject) do
  begin
    mHash := ((mHash and cHashMask) * cHashFactor + Ord(UpCase(AProject[mIndex]))) and cHashMask;
  end;
  Result := AColors.Pairs[mHash mod Cardinal(Length(AColors.Pairs))];
end;

function GroupCaption(const AGroup: string; AGrouping: TAtlasUnitGrouping): string;
begin
  Result := AGroup;
  if (Result = '') and (AGrouping = TAtlasUnitGrouping.Folder) then
  begin
    Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchRootFolder);
  end
  else if Result = '' then
  begin
    Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchNoProject);
  end;
end;

/// <summary>Erste Zeile, die in den Bildlauf AScroll hineinreicht (Binärsuche: flüssig bei 5000 Units).</summary>
function FirstVisibleRow(const AList: TAtlasUnitSearchList): Integer;
var
  mLow, mHigh, mMiddle: Integer;
begin
  mLow := 0;
  mHigh := High(AList.Rows);
  Result := 0;
  while mLow <= mHigh do
  begin
    mMiddle := (mLow + mHigh) div 2;
    if AList.RowTops[mMiddle + 1] <= AList.Scroll then
    begin
      mLow := mMiddle + 1;
    end
    else
    begin
      Result := mMiddle;
      mHigh := mMiddle - 1;
    end;
  end;
end;

{ TAtlasUnitSearchPainter }

constructor TAtlasUnitSearchPainter.Create(AData: TAtlasUnitSearchData; const AColors: TAtlasColors);
begin
  inherited Create;
  FData := AData;
  FColors := AColors;
  FAreas := TList<TAtlasUnitSearchHitArea>.Create;
  FFonts.UI := TFont.Create;
  // Wie die Dialogschrift, Beschriftungen eine Stufe größer, Nebentexte eine kleiner.
  TAtlasUiTheme.AssignDialogFont(FFonts.UI);
  FFonts.UI.Size := FFonts.UI.Size + 1;
  FFonts.Small := TFont.Create;
  TAtlasUiTheme.AssignDialogFont(FFonts.Small);
  FFonts.Small.Size := FFonts.Small.Size - 1;
  FFonts.Mono := TFont.Create;
  FFonts.Mono.Name := 'Consolas';
  FFonts.Mono.Size := cMonoFontSize;
end;

destructor TAtlasUnitSearchPainter.Destroy;
begin
  FAreas.Free;
  FFonts.UI.Free;
  FFonts.Small.Free;
  FFonts.Mono.Free;
  inherited Destroy;
end;

function TAtlasUnitSearchPainter.S(AValue: Integer): Integer;
begin
  Result := FData.Metrics.S(AValue);
end;

procedure TAtlasUnitSearchPainter.AddArea(AKind: TAtlasUnitSearchHit; const ARect: TRect; AValue: Integer);
var
  mArea: TAtlasUnitSearchHitArea;
begin
  mArea.Kind := AKind;
  mArea.Rect := ARect;
  mArea.Value := AValue;
  FAreas.Add(mArea);
end;

procedure TAtlasUnitSearchPainter.AddListArea(AKind: TAtlasUnitSearchHit; const ARect: TRect; AValue: Integer);
var
  mShown: TRect;
begin
  // Angeschnittene Zeilen reichen sonst unter die Filter und die Aktionsleiste.
  mShown := TRect.Intersect(ARect, FData.List.Rect);
  if not mShown.IsEmpty then
  begin
    AddArea(AKind, mShown, AValue);
  end;
end;

procedure TAtlasUnitSearchPainter.Text(const AText: string; ARect: TRect; AFormat: Cardinal);
begin
  // DrawText malt mit dem Hintergrundmodus des DC: bsClear am Pinsel setzt ihn erst, wenn TCanvas den Pinsel neu
  // wählt; nach Font.Assign blieb er OPAQUE, und die Texte standen auf einem schwarzen Kasten.
  SetBkMode(FCanvas.Handle, TRANSPARENT);
  DrawText(FCanvas.Handle, PChar(AText), -1, ARect, AFormat);
end;

procedure TAtlasUnitSearchPainter.SetColors(AFill, APen, AFont: TAtlasColor);
begin
  FCanvas.Brush.Color := C(AFill);
  FCanvas.Pen.Color := C(APen);
  FCanvas.Font.Color := C(AFont);
end;

procedure TAtlasUnitSearchPainter.DrawChip(var AX: Integer; AY: Integer; const ACaption: string; AOn: Boolean;
  AValue: Integer; ARight: Integer);
var
  mChip: TRect;
  mWidth: Integer;
begin
  mWidth := FCanvas.TextWidth(ACaption) + S(cChipPadding);
  if AX + mWidth > ARight then
  begin
    Exit;
  end;
  mChip := Rect(AX, AY, AX + mWidth, AY + S(cChipHeight));
  if AOn then
  begin
    SetColors(FColors.AccentSoft, FColors.Accent, FColors.Text);
  end
  else
  begin
    SetColors(FColors.Surface, FColors.Line, FColors.Muted);
  end;
  FCanvas.RoundRect(mChip.Left, mChip.Top, mChip.Right, mChip.Bottom, S(cChipHeight), S(cChipHeight));
  FCanvas.Brush.Style := bsClear;
  Text(ACaption, mChip, cCentered);
  FCanvas.Brush.Style := bsSolid;
  AddArea(TAtlasUnitSearchHit.Chip, mChip, AValue);
  AX := mChip.Right + S(cChipGap);
end;

function TAtlasUnitSearchPainter.DrawGroupingSwitch: Integer;
var
  mSegment: TRect;
  mX, mWidth: Integer;
  mGrouping: TAtlasUnitGrouping;
  mCaptions: array[TAtlasUnitGrouping] of string;
begin
  mCaptions[TAtlasUnitGrouping.Project] := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchGroupProject);
  mCaptions[TAtlasUnitGrouping.Folder] := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchGroupFolder);
  mCaptions[TAtlasUnitGrouping.None] := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchGroupNone);
  mWidth := 0;
  for mGrouping := Low(TAtlasUnitGrouping) to High(TAtlasUnitGrouping) do
  begin
    mWidth := Max(mWidth, FCanvas.TextWidth(mCaptions[mGrouping]) + S(cSwitchPadding));
  end;
  Result := FClient.Width - S(10) - Length(mCaptions) * mWidth;
  mX := Result;
  for mGrouping in [TAtlasUnitGrouping.Project, TAtlasUnitGrouping.Folder, TAtlasUnitGrouping.None] do
  begin
    mSegment := Rect(mX, S(cGroupingInset), mX + mWidth, FData.Metrics.HeaderHeight - S(cGroupingInset));
    if mGrouping = FData.List.Grouping then
    begin
      SetColors(FColors.Selection, FColors.Line, FColors.Text);
    end
    else
    begin
      SetColors(FColors.Gutter, FColors.Line, FColors.Muted);
    end;
    FCanvas.Rectangle(mSegment);
    FCanvas.Brush.Style := bsClear;
    Text(mCaptions[mGrouping], mSegment, cCentered);
    FCanvas.Brush.Style := bsSolid;
    AddArea(TAtlasUnitSearchHit.Grouping, mSegment, Ord(mGrouping));
    Inc(mX, mWidth);
  end;
end;

procedure TAtlasUnitSearchPainter.DrawHeader;
var
  mInput: TRect;
  mX, mIndex: Integer;
  mText: string;
begin
  FCanvas.Font.Assign(FFonts.UI);
  // Suchfeld mit Akzentrahmen und getippten Filtern als Chips, rechts davon der Umschalter.
  mInput := Rect(S(10), S(cInputInset), DrawGroupingSwitch - S(10), FData.Metrics.HeaderHeight - S(cInputInset));
  FCanvas.Pen.Color := C(FColors.Accent);
  FCanvas.Brush.Color := C(FColors.Gutter);
  FCanvas.RoundRect(mInput.Left, mInput.Top, mInput.Right, mInput.Bottom, S(cInputRadius), S(cInputRadius));
  mX := mInput.Left + S(cInputPadding);
  FCanvas.Font.Assign(FFonts.Small);
  for mIndex := 0 to High(FData.Filter.Typed) do
  begin
    DrawChip(mX, mInput.Top + (mInput.Height - S(cChipHeight)) div 2, FData.Filter.Typed[mIndex] + '  ×', True,
      cChipTyped + mIndex, mInput.Right - S(cChipTypeRoom));
  end;
  FCanvas.Font.Assign(FFonts.UI);
  mInput.Left := mX;
  InflateRect(mInput, -S(cInputTextInset), 0);
  FCanvas.Brush.Style := bsClear;
  FCanvas.Font.Color := C(FColors.Text);
  mText := FData.Filter.Pattern + '|';
  if (FData.Filter.Pattern = '') and (Length(FData.Filter.Typed) = 0) then
  begin
    FCanvas.Font.Color := C(FColors.Muted);
    mText := TAtlasStrings.Text(TAtlasTextId.UnitSearchTitle) + ' …';
    if FData.Options.FilterSyntax then
    begin
      mText := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchPrompt);
    end;
  end;
  Text(mText, mInput, cLineEllipsis);
  FCanvas.Brush.Style := bsSolid;
end;

function TAtlasUnitSearchPainter.DrawSectionSwitch(const ABar: TRect): Integer;
var
  mSegment: TRect;
  mX, mWidth: Integer;
  mSection: TAtlasUseUnitSection;
begin
  FCanvas.Font.Assign(FFonts.Small);
  mWidth := Max(FCanvas.TextWidth('interface'), FCanvas.TextWidth('implementation')) + S(cSwitchPadding);
  Result := ABar.Right - S(10) - 2 * mWidth;
  mX := Result;
  for mSection := Low(TAtlasUseUnitSection) to High(TAtlasUseUnitSection) do
  begin
    mSegment := Rect(mX, ABar.Top + S(cSectionSwitchInset), mX + mWidth, ABar.Bottom - S(cSectionSwitchInset));
    FCanvas.Brush.Style := bsSolid;
    if mSection = FData.Use.Section then
    begin
      SetColors(FColors.AccentSoft, FColors.Accent, FColors.Text);
    end
    else
    begin
      SetColors(FColors.Gutter, FColors.Line, FColors.Muted);
    end;
    FCanvas.Rectangle(mSegment);
    FCanvas.Brush.Style := bsClear;
    Text(FData.Logic.UseUnit.SectionText(mSection), mSegment, cCentered);
    AddArea(TAtlasUnitSearchHit.SectionSwitch, mSegment, Ord(mSection));
    Inc(mX, mWidth);
  end;
end;

procedure TAtlasUnitSearchPainter.DrawMode(const ACaption: string);
var
  mBar, mPart: TRect;
begin
  if FData.Options.Mode = TAtlasUnitSearchMode.Search then
  begin
    Exit;
  end;
  mBar := Rect(0, FData.Metrics.HeaderHeight, FClient.Width, FData.Metrics.HeaderHeight + FData.Metrics.ModeHeight);
  mPart := Rect(mBar.Left + S(cModeIndent), mBar.Top, mBar.Right - S(10), mBar.Bottom);
  // Umschalter interface / implementation rechts (Strg+I).
  if FData.Options.Mode = TAtlasUnitSearchMode.UseUnit then
  begin
    mPart.Right := DrawSectionSwitch(mBar) - S(10);
  end;
  FCanvas.Font.Assign(FFonts.UI);
  FCanvas.Font.Style := [fsBold];
  FCanvas.Font.Color := C(FColors.Text);
  FCanvas.Brush.Style := bsClear;
  Text(ACaption, mPart, cLineEllipsis);
  FCanvas.Font.Style := [];
  FCanvas.Brush.Style := bsSolid;
  FCanvas.Pen.Color := C(FColors.Line);
  FCanvas.MoveTo(mBar.Left, mBar.Bottom - 1);
  FCanvas.LineTo(mBar.Right, mBar.Bottom - 1);
end;

procedure TAtlasUnitSearchPainter.DrawChips;
var
  mX, mY: Integer;
  mOrigin: TAtlasUnitOrigin;
  mKind: TAtlasUnitKind;
begin
  if not FData.Options.Filters then
  begin
    Exit;
  end;
  FCanvas.Font.Assign(FFonts.Small);
  mX := S(10);
  mY := FData.Metrics.HeaderHeight + FData.Metrics.ModeHeight + (FData.Metrics.ChipHeight - S(cChipHeight)) div 2 -
    S(2);
  for mOrigin := Low(TAtlasUnitOrigin) to High(TAtlasUnitOrigin) do
  begin
    DrawChip(mX, mY, OriginCaption(mOrigin), mOrigin in FData.Filter.Origins, cChipOrigins + Ord(mOrigin),
      FClient.Width - S(10));
  end;
  // Trenner zwischen Herkunft und Art.
  FCanvas.Pen.Color := C(FColors.Line);
  FCanvas.MoveTo(mX + S(2), mY + S(cChipSeparatorInset));
  FCanvas.LineTo(mX + S(2), mY + S(cChipHeight - cChipSeparatorInset));
  Inc(mX, S(10));
  for mKind in [TAtlasUnitKind.Form, TAtlasUnitKind.Frame, TAtlasUnitKind.DataModule, TAtlasUnitKind.Unit_,
    TAtlasUnitKind.Test, TAtlasUnitKind.Include] do
  begin
    DrawChip(mX, mY, KindCaption(mKind), mKind in FData.Filter.Kinds, cChipKinds + Ord(mKind), FClient.Width - S(10));
  end;
end;

procedure TAtlasUnitSearchPainter.DrawList;
var
  mRow: Integer;
  mRowRect, mThumb, mList: TRect;
  mTotal: Integer;
  mClip: HRGN;
begin
  mList := FData.List.Rect;
  FCanvas.Font.Assign(FFonts.UI);
  if FData.List.Loading or (Length(FData.List.Rows) = 0) then
  begin
    FCanvas.Font.Color := C(FColors.Muted);
    FCanvas.Brush.Style := bsClear;
    if FData.List.Loading then
    begin
      Text(TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchLoading), mList, cCentered);
    end
    else
    begin
      Text('—', mList, cCentered);
    end;
    FCanvas.Brush.Style := bsSolid;
    Exit;
  end;
  mClip := CreateRectRgn(mList.Left, mList.Top, mList.Right, mList.Bottom);
  try
    SelectClipRgn(FCanvas.Handle, mClip);
    mRow := FirstVisibleRow(FData.List);
    while (mRow <= High(FData.List.Rows)) and
      (mList.Top + FData.List.RowTops[mRow] - FData.List.Scroll < mList.Bottom) do
    begin
      mRowRect := Rect(mList.Left + S(cRowInset), mList.Top + FData.List.RowTops[mRow] - FData.List.Scroll,
        mList.Right - S(10), mList.Top + FData.List.RowTops[mRow + 1] - FData.List.Scroll);
      DrawRow(mRow, mRowRect);
      AddListArea(TAtlasUnitSearchHit.Row, mRowRect, mRow);
      Inc(mRow);
    end;
  finally
    SelectClipRgn(FCanvas.Handle, 0);
    DeleteObject(mClip);
  end;
  // Schmale Bildlaufleiste.
  mTotal := FData.List.RowTops[Length(FData.List.Rows)];
  if mTotal > mList.Height then
  begin
    mThumb := Rect(mList.Right - S(cScrollThumbLeft), 0, mList.Right - S(2), 0);
    mThumb.Top := mList.Top + MulDiv(FData.List.Scroll, mList.Height, mTotal);
    mThumb.Bottom := mThumb.Top + Max(S(cScrollThumbMinHeight), MulDiv(mList.Height, mList.Height, mTotal));
    FCanvas.Brush.Color := C(FColors.Line);
    FCanvas.FillRect(mThumb);
  end;
end;

procedure TAtlasUnitSearchPainter.DrawRow(ARow: Integer; const ARect: TRect);
var
  mRow: TAtlasUnitRow;
  mLeft, mRight: Integer;
begin
  mRow := FData.List.Rows[ARow];
  if ARow = FData.List.Selected then
  begin
    FCanvas.Brush.Color := C(FColors.Selection);
    FCanvas.FillRect(ARect);
  end;
  FCanvas.Brush.Style := bsClear;
  if mRow.IsGroup then
  begin
    DrawGroupRow(mRow, ARect);
    Exit;
  end;
  mLeft := ARect.Left + S(10);
  if FData.Options.MultiSelect then
  begin
    mLeft := DrawCheck(ARow, ARect, mLeft);
  end;
  mRight := ARect.Right - S(10);
  if mRow.Recent then
  begin
    DrawAge(FData.Entries[mRow.Entry], ARect, mRight);
  end;
  DrawRowBadges(mRow, ARect, mRight);
  DrawNames(FData.Entries[mRow.Entry], FData.Use.InUses(mRow.Entry), ARect, mLeft, mRight);
  DrawPath(FData.Entries[mRow.Entry], ARect, mLeft);
  FCanvas.Brush.Style := bsSolid;
end;

procedure TAtlasUnitSearchPainter.DrawGroupRow(const ARow: TAtlasUnitRow; const ARect: TRect);
var
  mText: string;
begin
  FCanvas.Font.Assign(FFonts.Small);
  FCanvas.Font.Style := [fsBold];
  FCanvas.Font.Color := C(FColors.Muted);
  mText := '▾  ';
  if ARow.Collapsed then
  begin
    mText := '▸  ';
  end;
  if ARow.Recent then
  begin
    mText := mText + TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchRecentGroup);
  end
  else
  begin
    mText := mText + GroupCaption(ARow.Group, FData.List.Grouping);
  end;
  mText := mText + '   ' + IntToStr(ARow.Count);
  Text(mText, Rect(ARect.Left + S(10), ARect.Top, ARect.Right - S(10), ARect.Bottom), cLineEllipsis);
  if (FData.List.Grouping = TAtlasUnitGrouping.Project) and not ARow.Recent then
  begin
    FCanvas.Brush.Style := bsSolid;
    FCanvas.Brush.Color := C(ProjectColor(FColors, ARow.Group));
    FCanvas.FillRect(Rect(ARect.Left + S(2), ARect.Top + S(cGroupMarkInset), ARect.Left + S(cGroupMarkRight),
      ARect.Bottom - S(cGroupMarkInset)));
  end;
  FCanvas.Font.Style := [];
  FCanvas.Brush.Style := bsSolid;
end;

function TAtlasUnitSearchPainter.DrawCheck(ARow: Integer; const ARect: TRect; ALeft: Integer): Integer;
var
  mBox: TRect;
  mMarked: Boolean;
begin
  mMarked := FData.Marked.ContainsKey(FData.EntryKey(FData.List.Rows[ARow].Entry));
  mBox := Rect(ALeft, ARect.Top + (ARect.Height - S(cCheckSize)) div 2, ALeft + S(cCheckSize),
    ARect.Top + (ARect.Height - S(cCheckSize)) div 2 + S(cCheckSize));
  FCanvas.Brush.Style := bsSolid;
  FCanvas.Pen.Color := C(FColors.Line);
  FCanvas.Brush.Color := C(FColors.Surface);
  if mMarked then
  begin
    FCanvas.Brush.Color := C(FColors.Accent);
    FCanvas.Pen.Color := C(FColors.Accent);
  end;
  FCanvas.RoundRect(mBox.Left, mBox.Top, mBox.Right, mBox.Bottom, S(cCheckRadius), S(cCheckRadius));
  if mMarked then
  begin
    FCanvas.Pen.Color := C(FColors.Surface);
    FCanvas.Pen.Width := Max(1, S(2));
    FCanvas.MoveTo(mBox.Left + S(cTickStartX), mBox.Top + S(cTickStartY));
    FCanvas.LineTo(mBox.Left + S(cTickBottomX), mBox.Top + S(cTickBottomY));
    FCanvas.LineTo(mBox.Left + S(cTickEndX), mBox.Top + S(cTickEndY));
    FCanvas.Pen.Width := 1;
  end;
  AddListArea(TAtlasUnitSearchHit.Check, mBox, ARow);
  FCanvas.Brush.Style := bsClear;
  Result := mBox.Right + S(cCheckGap);
end;

procedure TAtlasUnitSearchPainter.DrawBadge(var ARight: Integer; const ARect: TRect; const AText: string;
  AMaxWidth, ARadius, AGap: Integer);
var
  mBadge: TRect;
  mWidth: Integer;
begin
  // Farben setzt der Aufrufer (Füllung, Rahmen, Schrift).
  mWidth := Min(FCanvas.TextWidth(AText) + S(cBadgePadding), AMaxWidth);
  mBadge := Rect(ARight - mWidth, ARect.Top + S(cBadgeTop), ARight, ARect.Top + S(cBadgeBottom));
  FCanvas.Brush.Style := bsSolid;
  FCanvas.RoundRect(mBadge.Left, mBadge.Top, mBadge.Right, mBadge.Bottom, ARadius, ARadius);
  FCanvas.Brush.Style := bsClear;
  InflateRect(mBadge, -S(cBadgeTextInset), 0);
  Text(AText, mBadge, cCentered or DT_END_ELLIPSIS);
  ARight := mBadge.Left - AGap;
end;

/// <summary>Hinweis „schon in uses“ bzw. der Kreis, den die Aufnahme schlösse (#786); '' ohne.</summary>
function UseText(AData: TAtlasUnitSearchData; AEntry: Integer; out AWarning: Boolean): string;
var
  mCycle: TAtlasUseUnitCycle;
begin
  Result := '';
  AWarning := False;
  if AData.Use.InUses(AEntry) then
  begin
    Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UseUnitInUses);
  end
  else if AData.Use.CycleOf(AEntry, mCycle) then
  begin
    AWarning := AData.Logic.UseUnit.CycleState(mCycle, AData.Use.Section) = TAtlasUseUnitCycleState.Warning;
    Result := TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UseUnitCycle, [AData.Logic.UseUnit.CycleVia(mCycle,
      AData.Use.Section)]);
    if AWarning then
    begin
      Result := '⚠ ' + Result;
    end;
  end;
end;

/// <summary>Füllfarbe des Abzeichens der Art.</summary>
function KindColor(const AColors: TAtlasColors; AKind: TAtlasUnitKind): TAtlasColor;
begin
  Result := AColors.Gutter;
  if AKind = TAtlasUnitKind.Test then
  begin
    Result := AColors.AddSoft;
  end
  else if AKind in [TAtlasUnitKind.Form, TAtlasUnitKind.Frame, TAtlasUnitKind.DataModule] then
  begin
    Result := AColors.WarnSoft;
  end;
end;

/// <summary>Alter eines Eintrags von „Zuletzt“ (#2288): „vor 3 Min.“, „gestern“ …; '' wenn unbekannt.</summary>
function AgeText(AData: TAtlasUnitSearchData; const AEntry: TAtlasUnitEntry): string;
var
  mValue: Integer;
begin
  case AData.Logic.RecentAge(AEntry.Opened, Now, mValue) of
    TAtlasUnitAge.JustNow:
      Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchAgeJustNow);
    TAtlasUnitAge.Minutes:
      Result := TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchAgeMinutes, [mValue]);
    TAtlasUnitAge.Hours:
      Result := TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchAgeHours, [mValue]);
    TAtlasUnitAge.Yesterday:
      Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchAgeYesterday);
    TAtlasUnitAge.Days:
      Result := TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchAgeDays, [mValue]);
  else
    Result := '';
  end;
end;

procedure TAtlasUnitSearchPainter.DrawAge(const AEntry: TAtlasUnitEntry; const ARect: TRect; var ARight: Integer);
var
  mText: string;
  mWidth: Integer;
begin
  mText := AgeText(FData, AEntry);
  if mText = '' then
  begin
    Exit;
  end;
  FCanvas.Font.Assign(FFonts.Small);
  FCanvas.Font.Color := C(FColors.Muted);
  mWidth := FCanvas.TextWidth(mText);
  Text(mText, Rect(ARight - mWidth, ARect.Top, ARight, ARect.Top + ARect.Height div 2), cLine);
  ARight := ARight - mWidth - S(cBadgeGap);
end;

procedure TAtlasUnitSearchPainter.DrawRowBadges(const ARow: TAtlasUnitRow; const ARect: TRect; var ARight: Integer);
var
  mEntry: TAtlasUnitEntry;
  mText: string;
  mWarning: Boolean;
begin
  mEntry := FData.Entries[ARow.Entry];
  FCanvas.Font.Assign(FFonts.Small);
  // Rechts: Projekt, Art, uses bzw. Kreis, geöffnet.
  if mEntry.Project <> '' then
  begin
    SetColors(TAtlasColorMath.Mix(ProjectColor(FColors, mEntry.Project), FColors.Surface, cProjectBadgeTint),
      ProjectColor(FColors, mEntry.Project), FColors.Text);
    DrawBadge(ARight, ARect, mEntry.Project, S(cProjectBadgeWidth), S(cProjectBadgeRadius), S(cProjectBadgeGap));
  end;
  SetColors(KindColor(FColors, mEntry.Kind), FColors.Line, FColors.Text);
  DrawBadge(ARight, ARect, KindShort(mEntry.Kind), MaxInt, S(cKindBadgeRadius), S(cBadgeGap));
  mText := UseText(FData, ARow.Entry, mWarning);
  if (mText <> '') and mWarning then
  begin
    SetColors(FColors.WarnSoft, FColors.Warn, FColors.Text);
  end
  else
  begin
    SetColors(FColors.Gutter, FColors.Line, FColors.Muted);
  end;
  if mText <> '' then
  begin
    DrawBadge(ARight, ARect, mText, S(cUseBadgeWidth), S(cUseBadgeRadius), S(cBadgeGap));
  end;
  if mEntry.IsOpen then
  begin
    SetColors(FColors.Accent, FColors.Accent, FColors.Text);
    FCanvas.Brush.Style := bsSolid;
    FCanvas.Ellipse(ARight - S(cOpenDotSize), ARect.Top + S(cOpenDotTop), ARight,
      ARect.Top + S(cOpenDotTop + cOpenDotSize));
    FCanvas.Brush.Style := bsClear;
    ARight := ARight - S(cOpenDotStep);
  end;
end;

procedure TAtlasUnitSearchPainter.DrawNames(const AEntry: TAtlasUnitEntry; AInUses: Boolean; const ARect: TRect;
  ALeft, ARight: Integer);
var
  mNameEnd: Integer;
begin
  // Zeile 1: Name mit Treffern.
  FCanvas.Font.Assign(FFonts.UI);
  if AInUses then
  begin
    // Ausgegraut: steht schon in uses.
    FCanvas.Font.Color := C(FColors.Muted);
    Text(AEntry.Name, Rect(ALeft, ARect.Top + S(cNameTop), ARight, ARect.Top + S(cNameBottom)), cLineEllipsis);
    Exit;
  end;
  mNameEnd := DrawHighlighted(AEntry.Name, Rect(ALeft, ARect.Top + S(cNameTop), ARight, ARect.Top + S(cNameBottom)),
    FColors.Text);
  // Caption des Formulars (#1310) grau hinter dem Namen: Damit ist ein Treffer über sie erkennbar.
  if (AEntry.Caption <> '') and (mNameEnd + S(cCaptionRoom) < ARight) then
  begin
    DrawHighlighted(AEntry.Caption, Rect(mNameEnd + S(10), ARect.Top + S(cNameTop), ARight, ARect.Top + S(cNameBottom)),
      FColors.Muted);
  end;
end;

procedure TAtlasUnitSearchPainter.DrawPath(const AEntry: TAtlasUnitEntry; const ARect: TRect; ALeft: Integer);
var
  mPath: string;
  mMaxChars: Integer;
  mPart: TRect;
begin
  // Zeile 2: Pfad, in der Mitte gekürzt.
  FCanvas.Font.Assign(FFonts.Small);
  FCanvas.Font.Color := C(FColors.Muted);
  mPath := FData.Logic.DisplayPath(AEntry.FileName, FData.Options.Root, FData.Options.PathStyle, 0);
  mMaxChars := Length(mPath);
  mPart := Rect(ALeft, ARect.Top + S(cPathTop), ARect.Right - S(10), ARect.Bottom - S(2));
  while (FData.Options.PathStyle <> TAtlasUnitPathStyle.Absolute) and (mMaxChars > cPathMinChars) and
    (FCanvas.TextWidth(FData.Logic.MiddleEllipsis(mPath, mMaxChars)) > mPart.Width) do
  begin
    Dec(mMaxChars, Max(1, (mMaxChars div cPathShrinkSteps)));
  end;
  Text(FData.Logic.MiddleEllipsis(mPath, mMaxChars), mPart, cLine or DT_PATH_ELLIPSIS);
end;

function TAtlasUnitSearchPainter.DrawHighlighted(const AText: string; ARect: TRect; ABase: TAtlasColor): Integer;
var
  mMarks: TArray<Boolean>;
  mPosition, mIndex, mRun, mX: Integer;
  mChunk, mWord: string;
begin
  SetLength(mMarks, Length(AText) + 1);
  for mWord in FData.Filter.Query.Words do
  begin
    for mPosition in TAtlasItemPresentation.Highlights(mWord, AText) do
    begin
      if (mPosition >= 1) and (mPosition <= Length(AText)) then
      begin
        mMarks[mPosition] := True;
      end;
    end;
  end;
  mX := ARect.Left;
  mIndex := 1;
  while (mIndex <= Length(AText)) and (mX < ARect.Right) do
  begin
    mRun := mIndex;
    while (mRun < Length(AText)) and (mMarks[mRun + 1] = mMarks[mIndex]) do
    begin
      Inc(mRun);
    end;
    mChunk := Copy(AText, mIndex, mRun - mIndex + 1);
    FCanvas.Font.Style := [];
    FCanvas.Font.Color := C(ABase);
    if mMarks[mIndex] then
    begin
      FCanvas.Font.Style := [fsBold];
      FCanvas.Font.Color := C(FColors.Accent);
    end;
    Text(mChunk, Rect(mX, ARect.Top, ARect.Right, ARect.Bottom), cLineEllipsis);
    Inc(mX, FCanvas.TextWidth(mChunk));
    mIndex := mRun + 1;
  end;
  FCanvas.Font.Style := [];
  Result := Min(mX, ARect.Right);
end;

procedure TAtlasUnitSearchPainter.DrawActions;
var
  mBar, mButton: TRect;
  mX: Integer;
  mAction: TAtlasUnitSearchAction;
  mText: string;
begin
  if not FData.Options.Actions then
  begin
    Exit;
  end;
  mBar := Rect(0, FClient.Height - FData.Metrics.FooterHeight - FData.Metrics.ActionHeight, FClient.Width,
    FClient.Height - FData.Metrics.FooterHeight);
  FCanvas.Pen.Color := C(FColors.Line);
  FCanvas.MoveTo(mBar.Left, mBar.Top);
  FCanvas.LineTo(mBar.Right, mBar.Top);
  FCanvas.Font.Assign(FFonts.Small);
  mX := S(10);
  for mAction := Low(TAtlasUnitSearchAction) to High(TAtlasUnitSearchAction) do
  begin
    mText := UnitSearchActionCaption(mAction);
    mButton := Rect(mX, mBar.Top + S(cActionInset), mX + FCanvas.TextWidth(mText) + S(cActionPadding),
      mBar.Bottom - S(cActionInset));
    if not UnitSearchActionVisible(FData.Options, mAction) then
    begin
      Continue;
    end;
    if mButton.Right > mBar.Right - S(10) then
    begin
      Break;
    end;
    if mAction = TAtlasUnitSearchAction.Open then
    begin
      SetColors(FColors.Accent, FColors.Accent, FColors.Surface);
    end
    else
    begin
      SetColors(FColors.Gutter, FColors.Line, FColors.Text);
    end;
    FCanvas.RoundRect(mButton.Left, mButton.Top, mButton.Right, mButton.Bottom, S(cActionRadius), S(cActionRadius));
    FCanvas.Brush.Style := bsClear;
    Text(mText, mButton, cCentered);
    FCanvas.Brush.Style := bsSolid;
    AddArea(TAtlasUnitSearchHit.Action, mButton, Ord(mAction));
    mX := mButton.Right + S(cActionGap);
  end;
end;

procedure TAtlasUnitSearchPainter.Paint(ACanvas: TCanvas; const AClient: TRect; const ACaption: string);
begin
  FCanvas := ACanvas;
  FClient := AClient;
  FAreas.Clear;
  FCanvas.Brush.Color := C(FColors.Surface);
  FCanvas.FillRect(FClient);
  DrawHeader;
  DrawMode(ACaption);
  DrawChips;
  DrawList;
  TAtlasUnitSearchPreviewPainter.Create(Self, FData).Paint;
  DrawActions;
  DrawFooter;
  // Rahmen in Akzentfarbe (ältere Windows-Versionen ohne Rahmenfarbe des Fenstermanagers).
  FCanvas.Brush.Style := bsClear;
  FCanvas.Pen.Color := C(FColors.Accent);
  FCanvas.Rectangle(FClient);
  FCanvas.Brush.Style := bsSolid;
end;

function TAtlasUnitSearchPainter.HitAt(AX, AY: Integer; out AArea: TAtlasUnitSearchHitArea): Boolean;
var
  mIndex: Integer;
begin
  // Rückwärts: Häkchen und Chips liegen über Zeilen und Feld.
  for mIndex := FAreas.Count - 1 downto 0 do
  begin
    if PtInRect(FAreas[mIndex].Rect, Point(AX, AY)) then
    begin
      AArea := FAreas[mIndex];
      Exit(True);
    end;
  end;
  AArea := Default(TAtlasUnitSearchHitArea);
  Result := False;
end;

/// <summary>Linker Teil der Fußzeile: Kreis der aktuellen Unit (#786), sonst ihr voller Pfad, sonst die Tasten.
/// </summary>
function FooterText(AData: TAtlasUnitSearchData): string;
var
  mIndex: Integer;
  mCycle: TAtlasUseUnitCycle;
begin
  if AData.CurrentEntry(mIndex) and AData.Use.CycleOf(mIndex, mCycle) then
  begin
    if AData.Logic.UseUnit.CycleState(mCycle, AData.Use.Section) = TAtlasUseUnitCycleState.Warning then
    begin
      Exit(TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UseUnitCycleWarning,
        [AData.Logic.UseUnit.CyclePath(mCycle, AData.Use.Section)]));
    end;
    Exit(TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UseUnitCycleHint, [AData.Logic.UseUnit.CyclePath(mCycle,
      AData.Use.Section)]));
  end;
  if mIndex >= 0 then
  begin
    Result := AData.Entries[mIndex].FileName;
    // Eintrag der Gruppe „Zuletzt“ (#2288): Entf nennen.
    if AData.List.Rows[AData.List.Selected].Recent then
    begin
      Result := Result + ' · ' + TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchRecentHint);
    end;
    Exit;
  end;
  case AData.Options.Mode of
    TAtlasUnitSearchMode.UseUnit:
      Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UseUnitHints);
    TAtlasUnitSearchMode.Forms:
      Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.FormsHints);
  else
    Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchHints);
  end;
end;

procedure TAtlasUnitSearchPainter.DrawFooter;
var
  mBar, mPart: TRect;
  mText: string;
begin
  mBar := Rect(0, FClient.Height - FData.Metrics.FooterHeight, FClient.Width, FClient.Height);
  FCanvas.Brush.Color := C(FColors.Gutter);
  FCanvas.FillRect(mBar);
  FCanvas.Font.Assign(FFonts.Small);
  FCanvas.Font.Color := C(FColors.Muted);
  FCanvas.Brush.Style := bsClear;
  mText := TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchCount, [Length(FData.Filter.Order),
    Length(FData.Entries)]);
  if FData.Marked.Count > 0 then
  begin
    mText := TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchMarked, [FData.Marked.Count]) + ' · ' + mText;
  end;
  mPart := Rect(mBar.Right - S(10) - FCanvas.TextWidth(mText), mBar.Top, mBar.Right - S(10), mBar.Bottom);
  Text(mText, mPart, cLine);
  mPart := Rect(mBar.Left + S(10), mBar.Top, mPart.Left - S(cFooterGap), mBar.Bottom);
  Text(FooterText(FData), mPart, cLine or DT_PATH_ELLIPSIS);
  FCanvas.Brush.Style := bsSolid;
end;

{ TAtlasUnitSearchPreviewPainter }

constructor TAtlasUnitSearchPreviewPainter.Create(APainter: TAtlasUnitSearchPainter; AData: TAtlasUnitSearchData);
begin
  inherited Create;
  FPainter := APainter;
  FData := AData;
end;

function TAtlasUnitSearchPreviewPainter.Canvas: TCanvas;
begin
  Result := FPainter.FCanvas;
end;

function TAtlasUnitSearchPreviewPainter.Preview: TAtlasUnitPreview;
begin
  Result := FData.Preview.Data;
end;

procedure TAtlasUnitSearchPreviewPainter.DrawSections(const AArea: TRect; ATop: Integer);
var
  mSection: TAtlasPreviewSection;
  mInputs: TAtlasSectionInputs;
  mHead: Integer;
begin
  // Abschnitte (#876): erst messen, dann einklappen, was nicht passt.
  mHead := FData.Metrics.SectionHeadHeight;
  for mSection := Low(TAtlasPreviewSection) to High(TAtlasPreviewSection) do
  begin
    mInputs[mSection].Present := SectionPresent(mSection);
    mInputs[mSection].ClosedHeight := mHead;
    mInputs[mSection].OpenHeight := 0;
    if mInputs[mSection].Present then
    begin
      mInputs[mSection].OpenHeight := mHead + SectionBody(mSection, Rect(AArea.Left, 0, AArea.Right, MaxInt div 2),
        False) + FData.Metrics.SectionGap;
    end;
  end;
  FData.Preview.Sections := FData.Logic.ArrangeSections(mInputs, FData.State.Sections, AArea.Bottom - ATop,
    FData.Options.PreviewAutoCollapse);
  for mSection := Low(TAtlasPreviewSection) to High(TAtlasPreviewSection) do
  begin
    if FData.Preview.Sections[mSection] = TAtlasSectionState.Hidden then
    begin
      Continue;
    end;
    if ATop + mHead > AArea.Bottom then
    begin
      Break;
    end;
    DrawSectionHead(mSection, Rect(AArea.Left, ATop, AArea.Right, ATop + mHead));
    Inc(ATop, mHead);
    if FData.Logic.SectionIsOpen(FData.Preview.Sections[mSection]) then
    begin
      Inc(ATop, SectionBody(mSection, Rect(AArea.Left, ATop, AArea.Right, AArea.Bottom), True) +
        FData.Metrics.SectionGap);
    end;
  end;
end;

/// <summary>Stand in git als Text; '' ohne bekannten Stand.</summary>
function GitText(const AGit: string): string;
const
  cStates: array[0..6] of string = ('clean', 'modified', 'added', 'untracked', 'deleted', 'renamed', 'conflict');
  cTexts: array[0..6] of TAtlasUnitSearchTextId = (TAtlasUnitSearchTextId.UnitSearchGitClean,
    TAtlasUnitSearchTextId.UnitSearchGitModified, TAtlasUnitSearchTextId.UnitSearchGitAdded,
    TAtlasUnitSearchTextId.UnitSearchGitUntracked, TAtlasUnitSearchTextId.UnitSearchGitDeleted,
    TAtlasUnitSearchTextId.UnitSearchGitRenamed, TAtlasUnitSearchTextId.UnitSearchGitConflict);
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := Low(cStates) to High(cStates) do
  begin
    if AGit = cStates[mIndex] then
    begin
      Result := TAtlasUnitSearchStrings.Text(cTexts[mIndex]);
    end;
  end;
end;

procedure TAtlasUnitSearchPreviewPainter.DrawFacts(const AArea: TRect; var ATop: Integer);
var
  mFacts: TArray<string>;
  mGit: string;
begin
  Canvas.Font.Assign(FPainter.FFonts.Small);
  Canvas.Font.Color := C(FPainter.FColors.Muted);
  mFacts := TArray<string>.Create(TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchPreviewLines,
    [Preview.Lines]));
  if Preview.Modified > 0 then
  begin
    mFacts := mFacts + [TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchPreviewModified,
      [FormatDateTime('dd.mm.yyyy hh":"nn', Preview.Modified)])];
  end;
  mGit := GitText(Preview.Git);
  if mGit <> '' then
  begin
    mFacts := mFacts + [mGit];
  end;
  FPainter.Text(string.Join(' · ', mFacts), Rect(AArea.Left, ATop, AArea.Right,
    ATop + FPainter.S(cTextLineHeight)), DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
  Inc(ATop, FPainter.S(cTextLineStep));
end;

procedure TAtlasUnitSearchPreviewPainter.DrawSketch(var ATop: Integer; const AArea: TRect);
var
  mScale: Double;
  mFrame, mBox: TRect;
  mItem: TAtlasUnitSketchItem;
  mBody: Integer;
begin
  if (Preview.FormWidth <= 0) or (Preview.FormHeight <= 0) then
  begin
    Exit;
  end;
  mScale := Min(AArea.Width / Preview.FormWidth, FPainter.S(cSketchMaxHeight) / Preview.FormHeight);
  mFrame := Rect(AArea.Left, ATop, AArea.Left + Round(Preview.FormWidth * mScale), ATop + SketchHeight(AArea.Width));
  // Titelleiste der Skizze.
  mBody := mFrame.Top + FPainter.S(cSketchTitleHeight);
  FPainter.SetColors(FPainter.FColors.AccentSoft, FPainter.FColors.Line, FPainter.FColors.Text);
  Canvas.Rectangle(mFrame.Left, mFrame.Top, mFrame.Right, mBody);
  Canvas.Font.Assign(FPainter.FFonts.Small);
  Canvas.Font.Size := cSketchFontSize;
  Canvas.Font.Color := C(FPainter.FColors.Text);
  Canvas.Brush.Style := bsClear;
  FPainter.Text(Preview.FormCaption, Rect(mFrame.Left + FPainter.S(cSketchTextInset), mFrame.Top,
    mFrame.Right - FPainter.S(cSketchTextInset), mBody), cLineEllipsis);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := C(FPainter.FColors.Gutter);
  Canvas.Rectangle(mFrame.Left, mBody - FPainter.S(1), mFrame.Right, mFrame.Bottom);
  for mItem in Preview.FormItems do
  begin
    mBox := Rect(mFrame.Left + Round(mItem.Left * mScale), mBody + Round(mItem.Top * mScale),
      mFrame.Left + Round((mItem.Left + mItem.Width) * mScale), mBody + Round((mItem.Top + mItem.Height) * mScale));
    if (mBox.Width < 2) or (mBox.Height < 2) then
    begin
      Continue;
    end;
    Canvas.Brush.Color := C(TAtlasColorMath.Mix(FPainter.FColors.Accent, FPainter.FColors.Gutter,
      Min(cSketchMaxTint, cSketchDepthTint * mItem.Depth)));
    Canvas.Pen.Color := C(FPainter.FColors.Line);
    Canvas.Rectangle(mBox);
    if (mItem.Caption <> '') and (mBox.Height >= FPainter.S(10)) then
    begin
      Canvas.Brush.Style := bsClear;
      FPainter.Text(mItem.Caption, mBox, cCentered or DT_END_ELLIPSIS);
      Canvas.Brush.Style := bsSolid;
    end;
  end;
  ATop := mFrame.Bottom + FPainter.S(10);
end;

function TAtlasUnitSearchPreviewPainter.SketchHeight(AWidth: Integer): Integer;
begin
  Result := 0;
  if (Preview.FormWidth > 0) and (Preview.FormHeight > 0) then
  begin
    Result := Round(Preview.FormHeight * Min(AWidth / Preview.FormWidth,
      FPainter.S(cSketchMaxHeight) / Preview.FormHeight)) + FPainter.S(cSketchTitleHeight);
  end;
end;

function TAtlasUnitSearchPreviewPainter.SectionPresent(ASection: TAtlasPreviewSection): Boolean;
begin
  case ASection of
    TAtlasPreviewSection.Path:
      Result := Preview.FileName <> '';
    TAtlasPreviewSection.Header:
      Result := Preview.Header <> '';
    TAtlasPreviewSection.Form:
      Result := Preview.HasForm and (Preview.FormWidth > 0) and (Preview.FormHeight > 0);
    TAtlasPreviewSection.Types:
      Result := Preview.TypeCount > 0;
    TAtlasPreviewSection.Uses_:
      Result := Length(Preview.Uses_) > 0;
    TAtlasPreviewSection.UsedBy:
      Result := Preview.UsedBy >= 0;
  else
    Result := False;
  end;
end;

function TAtlasUnitSearchPreviewPainter.SectionCaption(ASection: TAtlasPreviewSection): string;
begin
  case ASection of
    TAtlasPreviewSection.Path:
      Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchPreviewPath);
    TAtlasPreviewSection.Header:
      Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchPreviewHeader);
    TAtlasPreviewSection.Form:
      Result := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchPreviewForm);
    TAtlasPreviewSection.Types:
      Result := TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchPreviewTypes, [Preview.TypeCount]);
    TAtlasPreviewSection.Uses_:
      Result := TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchPreviewUses, [Length(Preview.Uses_)]);
    TAtlasPreviewSection.UsedBy:
      Result := TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchPreviewUsedBy, [Preview.UsedBy]);
  else
    Result := '';
  end;
  Result := AnsiUpperCase(Result);
end;

procedure TAtlasUnitSearchPreviewPainter.DrawSectionHead(ASection: TAtlasPreviewSection; const ARect: TRect);
var
  mLine, mTag: TRect;
  mText, mAuto: string;
begin
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign(FPainter.FFonts.Small);
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := C(FPainter.FColors.Muted);
  mText := #$25B8' ' + SectionCaption(ASection);
  if FData.Logic.SectionIsOpen(FData.Preview.Sections[ASection]) then
  begin
    mText := #$25BE' ' + SectionCaption(ASection);
  end;
  mLine := ARect;
  mLine.Bottom := mLine.Bottom - FPainter.S(cSectionHeadGap);
  // Marke rechts, wenn Atlas den Abschnitt eingeklappt hat.
  if FData.Preview.Sections[ASection] = TAtlasSectionState.AutoCollapsed then
  begin
    Canvas.Font.Style := [];
    mAuto := TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchPreviewAutoCollapsed);
    mTag := mLine;
    mTag.Left := Max(mLine.Left, mLine.Right - Canvas.TextWidth(mAuto));
    FPainter.Text(mAuto, mTag, DT_SINGLELINE or DT_VCENTER or DT_RIGHT or DT_NOPREFIX or DT_END_ELLIPSIS);
    mLine.Right := mTag.Left - FPainter.S(cAutoTagGap);
    Canvas.Font.Style := [fsBold];
  end;
  FPainter.Text(mText, mLine, cLineEllipsis);
  FPainter.AddArea(TAtlasUnitSearchHit.Section, ARect, Ord(ASection));
end;

function TAtlasUnitSearchPreviewPainter.PathBody(const AArea: TRect; ADraw: Boolean): Integer;
begin
  Canvas.Font.Assign(FPainter.FFonts.Mono);
  Canvas.Font.Color := C(FPainter.FColors.Text);
  Result := FPainter.S(cTextLineHeight);
  if ADraw then
  begin
    FPainter.Text(ExtractFilePath(Preview.FileName), Rect(AArea.Left, AArea.Top, AArea.Right, Min(AArea.Bottom,
      AArea.Top + Result)), DT_SINGLELINE or DT_NOPREFIX or DT_PATH_ELLIPSIS);
  end;
end;

/// <summary>Units, die die Unit verwendet bzw. die sie verwenden (mit „…“, wenn es mehr gibt).</summary>
function UnitsText(const APreview: TAtlasUnitPreview; ASection: TAtlasPreviewSection): string;
begin
  if ASection = TAtlasPreviewSection.Uses_ then
  begin
    Exit(string.Join(', ', APreview.Uses_));
  end;
  Result := string.Join(', ', APreview.UsedByUnits);
  if APreview.UsedBy > Length(APreview.UsedByUnits) then
  begin
    Result := Result + ' …';
  end;
end;

function TAtlasUnitSearchPreviewPainter.SectionBody(ASection: TAtlasPreviewSection; const AArea: TRect;
  ADraw: Boolean): Integer;
var
  mTop: Integer;
begin
  case ASection of
    TAtlasPreviewSection.Path:
      Result := PathBody(AArea, ADraw);
    TAtlasPreviewSection.Header:
      begin
        Canvas.Font.Assign(FPainter.FFonts.Mono);
        Canvas.Font.Color := C(FPainter.FColors.Comment);
        Result := WrappedBody(Preview.Header.Replace(#10, sLineBreak), AArea, ADraw, FPainter.S(cHeaderMaxHeight),
          DT_EDITCONTROL);
      end;
    TAtlasPreviewSection.Form:
      begin
        Result := SketchHeight(AArea.Width);
        mTop := AArea.Top;
        if ADraw then
        begin
          DrawSketch(mTop, AArea);
        end;
      end;
    TAtlasPreviewSection.Types:
      Result := TypesBody(AArea, ADraw);
    TAtlasPreviewSection.Uses_, TAtlasPreviewSection.UsedBy:
      begin
        Canvas.Font.Assign(FPainter.FFonts.Small);
        Canvas.Font.Color := C(FPainter.FColors.Text);
        Result := WrappedBody(UnitsText(Preview, ASection), AArea, ADraw, MaxInt, 0);
      end;
  else
    Result := 0;
  end;
end;

function TAtlasUnitSearchPreviewPainter.WrappedBody(const AText: string; const AArea: TRect; ADraw: Boolean;
  AMaxHeight: Integer; AFormat: Cardinal): Integer;
var
  mLine: TRect;
begin
  // Höhe des umbrochenen Texts messen (höchstens AMaxHeight), dann zeichnen.
  mLine := Rect(AArea.Left, AArea.Top, AArea.Right, AArea.Top);
  DrawText(Canvas.Handle, PChar(AText), -1, mLine, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX or AFormat);
  Result := Min(mLine.Height, AMaxHeight);
  if ADraw then
  begin
    FPainter.Text(AText, Rect(AArea.Left, AArea.Top, AArea.Right, Min(AArea.Bottom, AArea.Top + Result)),
      DT_WORDBREAK or DT_NOPREFIX or DT_END_ELLIPSIS or AFormat);
  end;
end;

function TAtlasUnitSearchPreviewPainter.TypesBody(const AArea: TRect; ADraw: Boolean): Integer;
var
  mTop, mCount, mRest, mStep: Integer;
begin
  Canvas.Font.Assign(FPainter.FFonts.Small);
  mStep := FPainter.S(cTypeStep);
  mRest := Preview.TypeCount - Length(Preview.Types);
  Result := Length(Preview.Types) * mStep;
  if mRest > 0 then
  begin
    Inc(Result, mStep);
  end;
  if not ADraw then
  begin
    Exit;
  end;
  mTop := AArea.Top;
  mCount := 0;
  // Platz für die Zeile „+ n weitere“ lassen, wenn danach noch Typen kommen.
  while (mCount <= High(Preview.Types)) and (mTop + mStep <= AArea.Bottom) and
    ((mCount = High(Preview.Types)) or (mTop + 2 * mStep <= AArea.Bottom)) do
  begin
    DrawType(Preview.Types[mCount], AArea, mTop);
    Inc(mTop, mStep);
    Inc(mCount);
  end;
  mRest := Preview.TypeCount - mCount;
  if (mRest > 0) and (mTop + FPainter.S(cTextLineHeight) <= AArea.Bottom) then
  begin
    Canvas.Font.Color := C(FPainter.FColors.Muted);
    FPainter.Text(TAtlasUnitSearchStrings.Fmt(TAtlasUnitSearchTextId.UnitSearchPreviewMore, [mRest]), Rect(AArea.Left +
      FPainter.S(cTypeIndent), mTop, AArea.Right, mTop + FPainter.S(cTextLineHeight)), cLine);
    Inc(mTop, mStep);
  end;
  Result := mTop - AArea.Top;
end;

procedure TAtlasUnitSearchPreviewPainter.DrawType(const AType: TAtlasUnitType; const AArea: TRect; ATop: Integer);
var
  mLine: TRect;
  mBadge: TAtlasBadgeColors;
begin
  // Symbol: Anfangsbuchstabe der Art im Kästchen.
  mBadge := FPainter.FColors.Badges[TAtlasBadgeKind.Type_];
  mLine := Rect(AArea.Left, ATop + FPainter.S(1), AArea.Left + FPainter.S(cTypeSymbolSize),
    ATop + FPainter.S(cTypeSymbolBottom));
  Canvas.Brush.Style := bsSolid;
  FPainter.SetColors(mBadge.Background, mBadge.Background, mBadge.Text);
  Canvas.RoundRect(mLine.Left, mLine.Top, mLine.Right, mLine.Bottom, FPainter.S(cTypeSymbolRadius),
    FPainter.S(cTypeSymbolRadius));
  Canvas.Brush.Style := bsClear;
  FPainter.Text(UpperCase(Copy(AType.Kind, 1, 1)), mLine, cCentered);
  Canvas.Font.Color := C(FPainter.FColors.Text);
  FPainter.Text(AType.Name + '   ' + AType.Kind, Rect(AArea.Left + FPainter.S(cTypeIndent), ATop, AArea.Right,
    ATop + FPainter.S(cTextLineHeight)), cLineEllipsis);
end;

procedure TAtlasUnitSearchPreviewPainter.DrawContent(const ARect: TRect);
var
  mArea: TRect;
  mTop, mIndex: Integer;
begin
  Canvas.Brush.Color := C(FPainter.FColors.Gutter);
  Canvas.FillRect(ARect);
  Canvas.Pen.Color := C(FPainter.FColors.Line);
  Canvas.MoveTo(ARect.Left, ARect.Top);
  Canvas.LineTo(ARect.Left, ARect.Bottom);
  mArea := ARect;
  InflateRect(mArea, -FPainter.S(cPreviewPadding), -FPainter.S(10));
  mTop := mArea.Top;
  Canvas.Brush.Style := bsClear;
  if not FData.CurrentEntry(mIndex) or (Preview.FileName = '') then
  begin
    Canvas.Font.Assign(FPainter.FFonts.UI);
    Canvas.Font.Color := C(FPainter.FColors.Muted);
    FPainter.Text(TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchPreviewNone), mArea, cCentered);
  end
  else
  begin
    // Name und Kenndaten.
    Canvas.Font.Assign(FPainter.FFonts.UI);
    Canvas.Font.Style := [fsBold];
    Canvas.Font.Color := C(FPainter.FColors.Text);
    FPainter.Text(FData.Entries[mIndex].Name, Rect(mArea.Left, mTop, mArea.Right,
      mTop + FPainter.S(cPreviewNameHeight)), DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
    Inc(mTop, FPainter.S(cTextLineStep));
    DrawFacts(mArea, mTop);
    DrawSections(mArea, mTop);
  end;
  Canvas.Brush.Style := bsSolid;
end;

procedure TAtlasUnitSearchPreviewPainter.Paint;
var
  mRect: TRect;
  mClip: HRGN;
begin
  try
    if not FData.Preview.Visible then
    begin
      Exit;
    end;
    mRect := FData.Preview.Rect;
    FPainter.AddArea(TAtlasUnitSearchHit.Splitter, Rect(mRect.Left - FPainter.S(cSplitterGrip), mRect.Top,
      mRect.Left + FPainter.S(cSplitterGrip), mRect.Bottom), 0);
    // Ein hoher Abschnitt (Formularskizze) reicht in einem niedrigen Fenster sonst in die Aktionsleiste.
    mClip := CreateRectRgn(mRect.Left, mRect.Top, mRect.Right, mRect.Bottom);
    try
      SelectClipRgn(Canvas.Handle, mClip);
      DrawContent(mRect);
    finally
      SelectClipRgn(Canvas.Handle, 0);
      DeleteObject(mClip);
    end;
  finally
    Free;
  end;
end;

end.
