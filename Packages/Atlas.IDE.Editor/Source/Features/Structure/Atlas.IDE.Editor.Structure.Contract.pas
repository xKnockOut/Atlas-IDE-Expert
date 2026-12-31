/// <summary>Vertrag des Features Struktur: Typen des mitlaufenden Kopfs und die Entscheidungen für das
/// Hosting.</summary>
/// <remarks>
/// Vertrag des Features Struktur (mitlaufender Kopf #506, Anweisungsblöcke #1230, Blocklinien und Paare #514,
/// #653): Typen des Kopfs und die Entscheidungen als Interface für das Hosting (IAtlasStickyPlan). Die Rechnung steht
/// in Atlas.IDE.Editor.Structure.Internals.StickyBlocks und .StickyPlan; die Composition des Features reicht sie dem
/// Hosting.
/// </remarks>
unit Atlas.IDE.Editor.Structure.Contract;

interface

{$SCOPEDENUMS ON}

uses
  Atlas.Plugin.Editor.Contract.Pairs,
  Atlas.Plugin.Outline.Contract;

type
  TAtlasStickyRow = record
    /// <summary>Kopfzeile ohne Einrückung oder die Zusammenfassung.</summary>
    Text: string;
    /// <summary>Sprungziel (0-basiert): der Name im Kopf; bei der Zusammenfassung der innerste Block in
    /// ihr.</summary>
    Line: Integer;
    Character: Integer;
    /// <summary>Einrückung des Kopfs in Spalten (Tabulatoren ausgerechnet); 0 bei der Zusammenfassung.</summary>
    Indent: Integer;
    Summary: Boolean;
  end;

  TAtlasStickyRows = TArray<TAtlasStickyRow>;

  /// <summary>Art eines Stücks der Kopfzeile für die Hervorhebung wie im Editor (Elemente des Farbschemas).
  /// </summary>
  TAtlasStickySyntax = (Plain, Reserved, Identifier, Number, StringLiteral, Character, Comment, Symbol,
    Preprocessor);
  /// <summary>Art eines Blocks mit eigener Kopfzeile: Klasse, Record, Interface, Objekt; Routine; if/else;
  /// for/while/repeat; try; case; with.</summary>
  TAtlasStickyKind = (Types, Routines, Branches, Loops, TryBlocks, CaseBlocks, WithBlocks);
  TAtlasStickyKinds = set of TAtlasStickyKind;

  /// <summary>Stück der Kopfzeile; Start 1-basiert.</summary>
  TAtlasStickyToken = record
    Start: Integer;
    Length: Integer;
    Kind: TAtlasStickySyntax;
  end;

  /// <summary>Zusätzlicher Block (#1230): Kopf in Zeile Line (Sprungziel Character), endet in EndLine; 0-basiert.
  /// </summary>
  TAtlasStickyBlock = record
    Line: Integer;
    Character: Integer;
    EndLine: Integer;
    /// <summary>Block mit Kopf in ALine (Sprungziel ACharacter), der in AEndLine endet.</summary>
    class function Create(ALine, ACharacter, AEndLine: Integer): TAtlasStickyBlock; static;
  end;

  /// <summary>Quelle des Kopfs: Gliederung Nodes, Zeilen Lines, weitere Blöcke Blocks (#1230) und die Arten Kinds,
  /// deren Blöcke der Gliederung zählen.</summary>
  TAtlasStickySource = record
    Nodes: TAtlasOutlineNodes;
    Lines: TArray<string>;
    Blocks: TArray<TAtlasStickyBlock>;
    Kinds: TAtlasStickyKinds;
    /// <summary>Quelle aus Gliederung ANodes, Zeilen ALines, weiteren Blöcken ABlocks und den Arten AKinds.</summary>
    class function Create(const ANodes: TAtlasOutlineNodes; const ALines: TArray<string>;
      const ABlocks: TArray<TAtlasStickyBlock>; AKinds: TAtlasStickyKinds): TAtlasStickySource; static;
  end;

  /// <summary>Wo eine Blocklinie im Kopf beginnt: in Kopfzeile Row (0-basiert) mit Haken; bei FadeIn hat ihr
  /// Element keine Kopfzeile, und sie blendet in Row (der letzten) ein. Row = -1 ohne Kopf.</summary>
  TAtlasStickyGuideStart = record
    Row: Integer;
    FadeIn: Boolean;
  end;

  /// <summary>Was ein Mausklick auf den Kopf auslöst: nichts; Sprung zum Namen im Kopf; Strg+Klick (Sprung zur
  /// Definition des Bezeichners, wo der Kopf Quelltext zeigt).</summary>
  TAtlasStickyClick = (Ignore, Jump, Definition);

  /// <summary>Was ein Takt nach dem Stand der Gliederung tun muss: nichts; Kopf leeren (ohne Datei oder Server);
  /// neuen Stand übernehmen; nur neu zeichnen (Bildlauf ohne Malen der oberen Zeilen).</summary>
  TAtlasStickyRefresh = (Keep, Clear, Reload, Repaint);

  /// <summary>Wie der Kopf zuletzt gezeichnet steht: gezeichnete Zeilen, gerechnete Köpfe, Zeilenhöhe und linker
  /// Rand des Codebereichs (Pixel).</summary>
  TAtlasStickyGrid = record
    PaintedRows: Integer;
    RowCount: Integer;
    RowHeight: Integer;
    CodeLeft: Integer;
    /// <summary>Stand des gezeichneten Kopfs aus gezeichneten Zeilen, Köpfen, Zeilenhöhe und linkem Rand des
    /// Codes.</summary>
    class function Create(APaintedRows, ARowCount, ARowHeight, ACodeLeft: Integer): TAtlasStickyGrid; static;
  end;

  /// <summary>Feste Größen des Kopfs.</summary>
  TAtlasStickyLimits = record
  public const
    /// <summary>Arten ohne Auswahl: Typen und Routinen der Gliederung.</summary>
    cOutlineKinds = [TAtlasStickyKind.Types, TAtlasStickyKind.Routines];
    /// <summary>Abstand der Blocklinie links vom Codebereich, wie die Blocklinien des Editors.</summary>
    cGuideMargin = 4;
  end;

  /// <summary>Was am Mauspunkt im Editor liegt: kein Kopf; Kopf mit Quelltext an dieser Stelle; Kopf ohne
  /// Quelltext (Zusammenfassung, Einrückung, gekürzte Parameterliste „(…)“).</summary>
  TAtlasStickyHit = (None, Source, Covered);

  /// <summary>Was der Kopf am letzten Mauspunkt in Spalte AColumn (1-basiert) der Ansicht von Code Insight zeigt;
  /// bei Source die Stelle ALine (1-basiert), AIndex (0-basiert).</summary>
  TAtlasStickyMouseSource = reference to function(AColumn: Integer; out ALine, AIndex: Integer): TAtlasStickyHit;
  /// <summary>True, wenn eben ein Strg+Klick auf den Kopf von AFileName lag; gilt einmal je Klick.</summary>
  TAtlasStickyCtrlClick = reference to function(const AFileName: string): Boolean;

  /// <summary>Was der CodeInsight-Manager (IAtlasStickyHeader) vom Kopf braucht; die Composition des Features füllt
  /// es aus dem Hosting.</summary>
  TAtlasStickyHeaderSource = record
    MouseSourceAt: TAtlasStickyMouseSource;
    TakeCtrlClick: TAtlasStickyCtrlClick;
  end;

  /// <summary>Entscheidungen des mitlaufenden Kopfs ohne VCL und Open Tools API (siehe TAtlasStickyScroll und
  /// TAtlasStickyPlan).</summary>
  IAtlasStickyPlan = interface
    ['{99307DA3-D1BD-4363-9BFE-006F328369B7}']
    /// <summary>Arten mit eigener Kopfzeile nach den aktuellen Einstellungen.</summary>
    function Kinds: TAtlasStickyKinds;
    /// <summary>Zeilen des Kopfs aus ASource, wenn ATopLine die oberste sichtbare Zeile ist; höchstens AMaxLines.
    /// </summary>
    function Rows(const ASource: TAtlasStickySource; ATopLine, AMaxLines, ATabWidth: Integer): TAtlasStickyRows;
    /// <summary>Zeilen auf AMaxLines begrenzt (mindestens 1, höchstens die Obergrenze).</summary>
    function ClampLines(AMaxLines: Integer): Integer;
    /// <summary>Zeichenindex (0-basiert) in der Quellzeile ALine, den die Kopfzeile ARow an ihrem Zeichen AOffset
    /// zeigt; False, wo der Kopf nicht Zeichen für Zeichen die Zeile zeigt.</summary>
    function SourceIndex(const ARow: TAtlasStickyRow; const ALine: string; AOffset: Integer;
      out AIndex: Integer): Boolean;
    /// <summary>Kopfzeile in Stücke wie die Hervorhebung des Editors; lückenlos, in Textreihenfolge.</summary>
    function Syntax(const AText: string): TArray<TAtlasStickyToken>;
    /// <summary>Beginn der Blocklinie, deren Element in AFirstLine (0-basiert) steht.</summary>
    function GuideStart(const ARows: TAtlasStickyRows; AFirstLine: Integer): TAtlasStickyGuideStart;
    /// <summary>Deckkraft (0 bis 1) einer eingeblendeten Linie in Pixelzeile AOffset einer Kopfzeile der Höhe
    /// AHeight.</summary>
    function FadeWeight(AOffset, AHeight: Integer): Double;
    /// <summary>Paar-Token je Zeile (ALineCount Zeilen); Token außerhalb fallen weg.</summary>
    function PairsPerLine(const ATokens: TArray<TAtlasPairToken>;
      ALineCount: Integer): TArray<TArray<TAtlasPairToken>>;
    /// <summary>Blöcke, deren erstes Besitzerwort zu einer der Arten AKinds gehört (#1230).</summary>
    function BranchesOf(const ABlocks: TArray<TAtlasPairBlock>; const ALines: TArray<string>;
      AKinds: TAtlasStickyKinds): TArray<TAtlasStickyBlock>;
    /// <summary>Anweisungsblöcke ab AMinLines Zeilen.</summary>
    function LongBranches(const ABranches: TArray<TAtlasStickyBlock>; AMinLines: Integer): TArray<TAtlasStickyBlock>;
    /// <summary>True, wenn AColumns die Spalte AColumn enthält.</summary>
    function HasColumn(const AColumns: TArray<Integer>; AColumn: Integer): Boolean;
    /// <summary>Kopfzeile unter dem Mauspunkt AX, AY im Kopf AGrid; False außerhalb des Kopfs.</summary>
    function RowAt(const AGrid: TAtlasStickyGrid; AX, AY: Integer; out ARow: Integer): Boolean;
    /// <summary>True, wenn der Editor beim Bildlauf nur einen Teil gemalt hat und alte Köpfe verschoben stehen.
    /// </summary>
    function Scrolled(APaintedTop, ATop, APaintedRows, ARowCount: Integer): Boolean;
    /// <summary>Schritt des Takts nach dem Stand der Gliederung.</summary>
    function Refresh(ANoSource, AWaiting, AChanged, ATopMoved, AHasContent: Boolean): TAtlasStickyRefresh;
    /// <summary>Klick mit linker Taste (ALeft) und den Umschalttasten auf eine Kopfzeile.</summary>
    function Click(ALeft, AShift, ACtrl, AAlt: Boolean): TAtlasStickyClick;
    /// <summary>True, wenn ein Strg+Klick auf den Kopf von ACtrlFile (zum Zeitpunkt ACtrlTick in ms) jetzt (ANow)
    /// noch für AFileName gilt.</summary>
    function CtrlClickFresh(const ACtrlFile, AFileName: string; ACtrlTick, ANow: UInt64): Boolean;
    /// <summary>Spalte der Blocklinie in Pixeln vor der Zelle bei Stiftbreite APenWidth, nicht links aus dem
    /// Codebereich ACodeLeft..ACodeRight.</summary>
    function GuideX(ACellLeft, ACellWidth, APenWidth, ACodeLeft, ACodeRight: Integer): Integer;
  end;

implementation

{ TAtlasStickyBlock }

class function TAtlasStickyBlock.Create(ALine, ACharacter, AEndLine: Integer): TAtlasStickyBlock;
begin
  Result.Line := ALine;
  Result.Character := ACharacter;
  Result.EndLine := AEndLine;
end;

{ TAtlasStickySource }

class function TAtlasStickySource.Create(const ANodes: TAtlasOutlineNodes; const ALines: TArray<string>;
  const ABlocks: TArray<TAtlasStickyBlock>; AKinds: TAtlasStickyKinds): TAtlasStickySource;
begin
  Result.Nodes := ANodes;
  Result.Lines := ALines;
  Result.Blocks := ABlocks;
  Result.Kinds := AKinds;
end;

{ TAtlasStickyGrid }

class function TAtlasStickyGrid.Create(APaintedRows, ARowCount, ARowHeight, ACodeLeft: Integer): TAtlasStickyGrid;
begin
  Result.PaintedRows := APaintedRows;
  Result.RowCount := ARowCount;
  Result.RowHeight := ARowHeight;
  Result.CodeLeft := ACodeLeft;
end;

end.
