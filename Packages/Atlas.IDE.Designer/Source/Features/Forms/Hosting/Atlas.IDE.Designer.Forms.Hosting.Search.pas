/// <summary>Fenster „Komponenten suchen“ für das Formular im Designer.</summary>
/// <remarks>
/// Fenster „Komponenten suchen“ (#1442) für das Formular im Designer, im Stil
/// von „Units suchen“ (#777): Akzentrahmen, runde Ecken, Farben aus
/// TAtlasColors. Zwei Arten (editor.designerBar.searchStyle):
/// - Groß (Vorgabe): nicht modal, verschieb- und vergrößerbar.
///     Kopf:     Suchfeld, rechts Hierarchie / Klasse / Flach.
///     Chips:    Art (Alle, Steuerelemente, Nichtvisuelle, Container) und
///               Suche in (Name, Caption, Klasse).
///     Liste:    selbst gezeichnet, zwei Zeilen je Komponente (Name mit
///               Treffer und Caption; Klasse und Elternelement), Gruppenköpfe
///               mit Trefferzahl.
///     Vorschau: Lage im Formular als kleine Karte mit hervorgehobener
///               Komponente, Position und Größe, Eigenschaften, Ereignisse (F4).
///     Aktionen: Im Designer auswählen (Enter), Zur Auswahl hinzufügen
///               (Strg+Enter, #539; das Fenster bleibt offen), Zum Ereignis
///               (Umschalt+Enter), Name kopieren; Fußzeile mit Tasten und
///               „n von m“.
/// - Klein wie Strg+P: nur Suchfeld und einzeilige, flache Liste; schließt,
///   sobald es den Fokus verliert.
/// Was die Aktionen in der IDE tun, entscheidet Atlas.IDE.Designer.Forms.Hosting.Bar
/// (OnAction); Name kopieren erledigt das Fenster selbst.
/// Basis ist TAtlasPopupForm: ohne Rahmen, mit Schatten, runden Ecken und
/// Akzentrand (Rounded); bei einem Wechsel des IDE-Themas holt das offene
/// Fenster die Farben neu (ColorsChanged). Gezeichnet wird alles selbst, der
/// VCL-Stil bleibt außen vor (StyleElements leer). Größer ziehen geht an den
/// Rändern über WM_NCHITTEST.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Search;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Atlas.IDE.Designer.Forms.Hosting.Logic,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Designer.Forms.Contract.Components,
  Atlas.Vcl.Forms.Dialog;

type
{$SCOPEDENUMS ON}
  TAtlasComponentSearchAction = (Select, Add, Event, CopyName);
{$SCOPEDENUMS OFF}

  TAtlasComponentSearchOptions = record
    /// <summary>Klein wie Strg+P statt groß mit Filtern und Vorschau.</summary>
    Compact: Boolean;
    /// <summary>Name des Formulars: Titel und Gruppe der Komponenten direkt darauf.</summary>
    FormName: string;
    /// <summary>Client des Formulars für die Karte der Vorschau.</summary>
    FormBounds: TRect;
    Kind: TAtlasDesignerKind;
    Fields: TAtlasDesignerFields;
    Grouping: TAtlasDesignerGrouping;
    Preview: Boolean;
    /// <summary>Gemerkte Lage des großen Fensters (Bildschirm); leer = mittig.</summary>
    Bounds: TRect;
    /// <summary>Komponente, die zuerst gewählt ist (Auswahl im Designer); '' = die erste.</summary>
    Current: string;
    /// <summary>Auch unscharfe Treffer (#539, designer.fuzzySearch).</summary>
    Fuzzy: Boolean;
  end;

  TAtlasComponentSearchActionEvent = reference to procedure(AAction: TAtlasComponentSearchAction;
    const AItem: TAtlasDesignerItem);

  TAtlasComponentSearchWindow = class(TAtlasPopupForm)
  private
    FLogic: TAtlasDesignerLogic;
  private type
    THit = (None, Chip, Grouping, Row, Action);
    THitArea = record
      Kind: THit;
      Rect: TRect;
      Value: Integer;
    end;
    /// <summary>Höhen der Bereiche in Pixeln (skaliert).</summary>
    TMetrics = record
      Header: Integer;
      Chips: Integer;
      Group: Integer;
      Entry: Integer;
      Actions: Integer;
      Footer: Integer;
    end;
    /// <summary>Suche und Liste: Suchwort, Filter, Treffer, Zeilen, Auswahl und Bildlauf.</summary>
    TState = record
      Pattern: string;
      Kind: TAtlasDesignerKind;
      Fields: TAtlasDesignerFields;
      Grouping: TAtlasDesignerGrouping;
      PreviewVisible: Boolean;
      Hits: TArray<Integer>;
      Rows: TArray<TAtlasDesignerRow>;
      /// <summary>Oberkante je Zeile in der Liste; ein Eintrag mehr als Rows (Gesamthöhe).</summary>
      RowTops: TArray<Integer>;
      Selected: Integer;
      Scroll: Integer;
      /// <summary>Baut die Zeilen aus AItems und den Treffern neu auf; AGroups gliedert sie.</summary>
      procedure Rebuild(const AItems: TArray<TAtlasDesignerItem>; const AFormName: string;
        const AMetrics: TMetrics; const AGroups: IAtlasDesignerRowGroups);
      /// <summary>Wählt den ersten Treffer.</summary>
      procedure SelectFirstItem;
      /// <summary>Wählt die Komponente AName.</summary>
      procedure SelectName(const AItems: TArray<TAtlasDesignerItem>; const AName: string);
      /// <summary>Index des gewählten Treffers in den Komponenten; -1 ohne.</summary>
      function SelectedItem: Integer;
      /// <summary>Name der gewählten Komponente; '' ohne.</summary>
      function SelectedName(const AItems: TArray<TAtlasDesignerItem>): string;
      /// <summary>Ist die Aktion AAction für den gewählten Treffer möglich?</summary>
      function ActionEnabled(const AItems: TArray<TAtlasDesignerItem>; AAction: TAtlasComponentSearchAction): Boolean;
      /// <summary>Bewegt die Auswahl um ADelta Treffer, Köpfe übersprungen.</summary>
      procedure Move(ADelta: Integer);
      /// <summary>Rollt so, dass die Auswahl im sichtbaren Bereich AVisible liegt.</summary>
      procedure Reveal(AVisible: Integer);
      /// <summary>Rollt um ADelta, begrenzt auf die Liste.</summary>
      procedure ScrollBy(ADelta, AVisible: Integer);
    end;
    /// <summary>Rückrufe und Schließzustand.</summary>
    THooks = record
      OnAction: TAtlasComponentSearchActionEvent;
      OnClosed: TProc;
      Closing: Boolean;
    end;
    /// <summary>Zeichnet das Fenster und merkt sich, wo Chips, Zeilen und Aktionen liegen.</summary>
    TPainter = class
    private
      FWindow: TAtlasComponentSearchWindow;
      FColors: TAtlasColors;
      FUIFont: TFont;
      FSmallFont: TFont;
      FAreas: TList<THitArea>;
      FListRect: TRect;
      FPreviewRect: TRect;
      /// <summary>Zeichenfläche des Fensters.</summary>
      function Canvas: TCanvas;
      /// <summary>AValue in der Skalierung des Fensters.</summary>
      function S(AValue: Integer): Integer;
      /// <summary>Merkt eine Klickfläche ARect der Art AKind.</summary>
      procedure AddArea(AKind: THit; const ARect: TRect; AValue: Integer);
      /// <summary>Zeichnet einen Umschalter ACaption an AX und rückt AX weiter.</summary>
      procedure DrawChip(var AX: Integer; AY: Integer; const ACaption: string; AOn: Boolean; AValue: Integer);
      function DrawGroupings: Integer;
      /// <summary>Zeichnet den Kopf mit Suchfeld und Umschaltern.</summary>
      procedure DrawHeader;
      /// <summary>Zeichnet die Umschalter der Suchfelder.</summary>
      procedure DrawChips;
      /// <summary>Zeichnet die Liste der Treffer.</summary>
      procedure DrawList;
      /// <summary>Zeichnet die Zeile ARow in ARect.</summary>
      procedure DrawRow(ARow: Integer; const ARect: TRect);
      procedure DrawCompactRow(const AItem: TAtlasDesignerItem; const APart: TRect);
      procedure DrawFullRow(const AItem: TAtlasDesignerItem; const ARect, APart: TRect);
      /// <summary>Zeichnet AText mit hervorgehobenem Suchwort; Ergebnis: Breite.</summary>
      function DrawHighlighted(const AText: string; const ARect: TRect; ABase: TAtlasColor; AMatch: Boolean): Integer;
      /// <summary>Zeichnet die Vorschau der gewählten Komponente.</summary>
      procedure DrawPreview;
      /// <summary>Überschrift ACaption der Vorschau; rückt ATop weiter.</summary>
      procedure PreviewHead(const ACaption: string; const AArea: TRect; var ATop: Integer);
      /// <summary>Zeile AText der Vorschau; rückt ATop weiter.</summary>
      procedure PreviewLine(const AText: string; AColor: TAtlasColor; const AArea: TRect; var ATop: Integer);
      procedure PreviewPlace(const AItem: TAtlasDesignerItem; const AArea: TRect; var ATop: Integer);
      procedure PreviewDetails(const AItem: TAtlasDesignerItem; const AArea: TRect; var ATop: Integer);
      /// <summary>Karte des Formulars mit der Lage von AItem.</summary>
      procedure DrawMap(const AArea: TRect; const AItem: TAtlasDesignerItem);
      /// <summary>Zeichnet die Aktionsknöpfe.</summary>
      procedure DrawActions;
      /// <summary>Zeichnet die Fußzeile.</summary>
      procedure DrawFooter;
    public
      /// <summary>Maler für das Fenster AWindow mit den Farben AColors.</summary>
      constructor Create(AWindow: TAtlasComponentSearchWindow; const AColors: TAtlasColors);
      destructor Destroy; override;
      /// <summary>Setzt die Farben AColors.</summary>
      procedure SetColors(const AColors: TAtlasColors);
      /// <summary>Maße der Bereiche in der Skalierung des Fensters.</summary>
      function Metrics: TMetrics;
      /// <summary>Berechnet die Bereiche.</summary>
      procedure Layout;
      /// <summary>Zeichnet das ganze Fenster.</summary>
      procedure Paint;
      /// <summary>Klickfläche unter AX, AY in AArea; False ohne.</summary>
      function HitAt(AX, AY: Integer; out AArea: THitArea): Boolean;
      /// <summary>Zeile unter AY; -1 außerhalb der Liste.</summary>
      function RowAt(AY: Integer): Integer;
      /// <summary>Farben des Fensters.</summary>
      property Colors: TAtlasColors read FColors;
      /// <summary>Bereich der Liste.</summary>
      property ListRect: TRect read FListRect;
      /// <summary>Schrift der Oberfläche.</summary>
      property UIFont: TFont read FUIFont;
    end;
  private const
    cChipKinds = 0;
    cChipFields = 100;
  private
    FOptions: TAtlasComponentSearchOptions;
    FItems: TArray<TAtlasDesignerItem>;
    FState: TState;
    FHooks: THooks;
    FPainter: TPainter;
    /// <summary>Sucht neu und behält die Auswahl AKeep, wenn sie noch passt.</summary>
    procedure Refilter(const AKeep: string);
    /// <summary>Rollt die Auswahl in den sichtbaren Bereich.</summary>
    procedure EnsureVisible;
    function EditKey(AKey: Word; AShift: TShiftState): Boolean;
    /// <summary>Fenster geschlossen: freigeben und melden.</summary>
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    /// <summary>Fokus verloren: im kompakten Modus schließen.</summary>
    procedure FormDeactivate(Sender: TObject);
    /// <summary>Ziehen am Kopf verschiebt das Fenster (nicht im kompakten Modus).</summary>
    procedure WMNCHitTest(var Message: TWMNCHitTest); message WM_NCHITTEST;
    /// <summary>Das Fenster will alle Tasten.</summary>
    procedure WMGetDlgCode(var Message: TWMGetDlgCode); message WM_GETDLGCODE;
  protected
    /// <summary>Farben des neuen Themas an den Zeichner.</summary>
    procedure ColorsChanged; override;
    procedure Paint; override;
    procedure Resize; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure KeyPress(var Key: Char); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    /// <summary>Suchfenster mit den Optionen AOptions über den Komponenten.</summary>
    constructor CreateSearch(AOwner: TComponent; const AOptions: TAtlasComponentSearchOptions;
      const AItems: TArray<TAtlasDesignerItem>; const AColors: TAtlasColors; ALogic: TAtlasDesignerLogic);
    destructor Destroy; override;
    /// <summary>Zeigen: gemerkte Lage oder über AArea (Arbeitsfläche des Monitors).</summary>
    procedure ShowOver(const AArea: TRect);
    /// <summary>Suchwort setzen wie getippt (auch für Tests).</summary>
    procedure SetPattern(const APattern: string);
    /// <summary>Setzt die Art AKind und sucht neu.</summary>
    procedure SetKind(AKind: TAtlasDesignerKind);
    /// <summary>Setzt die Suchfelder AFields und sucht neu; leer wirkt nicht.</summary>
    procedure SetFields(AFields: TAtlasDesignerFields);
    /// <summary>Setzt die Gruppierung AGrouping und baut die Zeilen neu.</summary>
    procedure SetGrouping(AGrouping: TAtlasDesignerGrouping);
    /// <summary>Gewählte Zeile um ADelta verschieben; Gruppenköpfe werden übersprungen.</summary>
    procedure MoveSelection(ADelta: Integer);
    /// <summary>Aktion für die gewählte Komponente; Auswählen und Zum Ereignis schließen das Fenster.</summary>
    procedure Run(AAction: TAtlasComponentSearchAction);
    /// <summary>Index der gewählten Komponente in den Einträgen; -1 ohne.</summary>
    function SelectedItem: Integer;
    /// <summary>Zeilen der Liste.</summary>
    property Rows: TArray<TAtlasDesignerRow> read FState.Rows;
    /// <summary>Treffer, beste zuerst.</summary>
    property Hits: TArray<Integer> read FState.Hits;
    /// <summary>Gewählte Art.</summary>
    property Kind: TAtlasDesignerKind read FState.Kind;
    /// <summary>Gewählte Suchfelder.</summary>
    property Fields: TAtlasDesignerFields read FState.Fields;
    /// <summary>Gewählte Gruppierung.</summary>
    property Grouping: TAtlasDesignerGrouping read FState.Grouping;
    /// <summary>Ist die Vorschau zu sehen?</summary>
    property PreviewVisible: Boolean read FState.PreviewVisible;
    /// <summary>Aktion auf dem gewählten Treffer.</summary>
    property OnAction: TAtlasComponentSearchActionEvent read FHooks.OnAction write FHooks.OnAction;
    /// <summary>Nach dem Schließen; das Fenster gibt sich selbst frei.</summary>
    property OnClosed: TProc read FHooks.OnClosed write FHooks.OnClosed;
  end;

implementation

uses
  Atlas.Text.Chars,
  System.Math,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Designer.Forms.Hosting.Texts;

const
  cCompactRows = 12;
  /// <summary>Schriftgrößen der Liste und der Nebenzeilen in Punkt.</summary>
  cUIFontSize = 10;
  cSmallFontSize = 8;
  /// <summary>Zahl der Gruppierungen im Umschalter (Hierarchie, Klasse, Flach).</summary>
  cGroupingCount = Ord(High(TAtlasDesignerGrouping)) + 1;
  /// <summary>Zeilen, um die ein Schritt des Mausrads die Liste schiebt.</summary>
  cWheelRows = 3;
  // Maße in logischen Pixeln (96 dpi), skaliert über S bzw. ScaleValue.
  /// <summary>Höhen von Kopf, Gruppenzeile, Fußzeile, Filterleiste, Einträgen und Aktionsleiste.</summary>
  cHeaderHeight = 44;
  cGroupHeight = 24;
  cFooterHeight = 24;
  cChipsHeight = 32;
  cEntryHeight = 40;
  cCompactEntryHeight = 26;
  cActionsHeight = 34;
  /// <summary>Filterknöpfe: Höhe (auch Rundung), Innenabstand, Abstand untereinander.</summary>
  cChipHeight = 22;
  cChipPadding = 16;
  cChipGap = 6;
  /// <summary>Trennstrich zwischen den Filtergruppen: Abstand oben/unten und danach.</summary>
  cDividerInset = 3;
  cDividerGap = 12;
  /// <summary>Segmente des Gruppierungs-Umschalters: Innenabstand und Abstand zum Kopfrand.</summary>
  cSegmentPadding = 20;
  cSegmentInset = 9;
  /// <summary>Suchfeld im Kopf: Abstand zum Kopfrand und Rundung.</summary>
  cInputInset = 7;
  cInputRadius = 8;
  /// <summary>Zeilen der Liste: Einzug links/rechts, Unterkante des Namens, Oberkante der Klasse, Abstände.</summary>
  cRowInsetLeft = 4;
  cRowInsetRight = 6;
  cRowNameBottom = 22;
  cRowTypeTop = 21;
  cRowTextGap = 10;
  cRowParentGap = 8;
  /// <summary>Vorschau rechts: Breite, Ränder, Zeilenhöhen, Karte und Abstand zwischen Abschnitten.</summary>
  cPreviewWidth = 320;
  cPreviewPaddingX = 12;
  cPreviewPaddingY = 8;
  cPreviewTitleHeight = 22;
  cPreviewHeadHeight = 20;
  cPreviewLineHeight = 18;
  cPreviewLineIndent = 4;
  cPreviewMapHeight = 120;
  cPreviewSectionGap = 6;
  /// <summary>Aktionsknöpfe: Abstand zum Leistenrand, Innenabstand, Rundung, Abstand untereinander.</summary>
  cButtonInset = 6;
  cButtonPadding = 18;
  cButtonRadius = 6;
  cButtonGap = 6;
  /// <summary>Abstand zwischen Tastenhinweis und Trefferzahl in der Fußzeile.</summary>
  cFooterGap = 16;
  /// <summary>Breite des Rands, an dem das Fenster die Größe ändert.</summary>
  cResizeEdge = 6;
  /// <summary>Kompaktes Fenster: Breite, Zugabe zur Höhe, Abstand von oben.</summary>
  cCompactWidth = 560;
  cCompactExtra = 4;
  cCompactTop = 80;
  /// <summary>Großes Fenster: Größe, Mindestabstand oben; es steht im oberen Drittel (cTopShare).</summary>
  cDefaultWidth = 900;
  cDefaultHeight = 580;
  cDefaultTop = 20;
  cTopShare = 3;
  /// <summary>Mindestabstand des Fensters zum Rand des Bereichs.</summary>
  cScreenMargin = 40;

function C(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

function KindCaption(AKind: TAtlasDesignerKind): string;
begin
  case AKind of
    TAtlasDesignerKind.Controls: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchKindControls);
    TAtlasDesignerKind.NonVisual: Result := TAtlasDesignerStrings.Text(
      TAtlasDesignerTextId.DesignerSearchKindNonVisual);
    TAtlasDesignerKind.Containers: Result := TAtlasDesignerStrings.Text(
      TAtlasDesignerTextId.DesignerSearchKindContainers);
  else
    Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchKindAll);
  end;
end;

function FieldCaption(AField: TAtlasDesignerField): string;
begin
  case AField of
    TAtlasDesignerField.Caption: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchFieldCaption);
    TAtlasDesignerField.ClassName: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchFieldClass);
  else
    Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchFieldName);
  end;
end;

function GroupingCaption(AGrouping: TAtlasDesignerGrouping): string;
begin
  case AGrouping of
    TAtlasDesignerGrouping.ClassName: Result := TAtlasDesignerStrings.Text(
      TAtlasDesignerTextId.DesignerSearchGroupClass);
    TAtlasDesignerGrouping.Flat: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchGroupFlat);
  else
    Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchGroupHierarchy);
  end;
end;

function ActionCaption(AAction: TAtlasComponentSearchAction): string;
begin
  case AAction of
    TAtlasComponentSearchAction.Add: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchAdd);
    TAtlasComponentSearchAction.Event: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchEvent);
    TAtlasComponentSearchAction.CopyName: Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchCopy);
  else
    Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchSelect);
  end;
end;

/// <summary>Randzone von AClient unter APoint (HTLEFT … HTBOTTOMRIGHT); HTNOWHERE innen.</summary>
function EdgeHit(const APoint: TPoint; const AClient: TRect; AEdge: Integer): Integer;
var
  mTop, mBottom, mLeft, mRight: Boolean;
begin
  mTop := APoint.Y < AEdge;
  mBottom := APoint.Y >= AClient.Bottom - AEdge;
  mLeft := APoint.X < AEdge;
  mRight := APoint.X >= AClient.Right - AEdge;
  Result := HTNOWHERE;
  if mTop then
  begin
    Result := HTTOP;
    if mLeft then
    begin
      Result := HTTOPLEFT;
    end
    else if mRight then
    begin
      Result := HTTOPRIGHT;
    end;
  end
  else if mBottom then
  begin
    Result := HTBOTTOM;
    if mLeft then
    begin
      Result := HTBOTTOMLEFT;
    end
    else if mRight then
    begin
      Result := HTBOTTOMRIGHT;
    end;
  end
  else if mLeft then
  begin
    Result := HTLEFT;
  end
  else if mRight then
  begin
    Result := HTRIGHT;
  end;
end;

{ TAtlasComponentSearchWindow.TState }

procedure TAtlasComponentSearchWindow.TState.Rebuild(const AItems: TArray<TAtlasDesignerItem>;
  const AFormName: string; const AMetrics: TMetrics; const AGroups: IAtlasDesignerRowGroups);
var
  mRow, mTop: Integer;
begin
  Rows := AGroups.Rows(AItems, Hits, Grouping, AFormName);
  SetLength(RowTops, Length(Rows) + 1);
  mTop := 0;
  for mRow := 0 to High(Rows) do
  begin
    RowTops[mRow] := mTop;
    if Rows[mRow].Header then
    begin
      Inc(mTop, AMetrics.Group);
    end
    else
    begin
      Inc(mTop, AMetrics.Entry);
    end;
  end;
  RowTops[Length(Rows)] := mTop;
end;

procedure TAtlasComponentSearchWindow.TState.SelectFirstItem;
var
  mRow: Integer;
begin
  Selected := -1;
  for mRow := 0 to High(Rows) do
  begin
    if not Rows[mRow].Header then
    begin
      Selected := mRow;
      Break;
    end;
  end;
end;

procedure TAtlasComponentSearchWindow.TState.SelectName(const AItems: TArray<TAtlasDesignerItem>;
  const AName: string);
var
  mRow: Integer;
begin
  Selected := -1;
  if AName = '' then
  begin
    Exit;
  end;
  for mRow := 0 to High(Rows) do
  begin
    if not Rows[mRow].Header and SameText(AItems[Rows[mRow].Item].Name, AName) then
    begin
      Selected := mRow;
      Break;
    end;
  end;
end;

function TAtlasComponentSearchWindow.TState.SelectedItem: Integer;
begin
  Result := -1;
  if (Selected >= 0) and (Selected <= High(Rows)) and not Rows[Selected].Header then
  begin
    Result := Rows[Selected].Item;
  end;
end;

function TAtlasComponentSearchWindow.TState.SelectedName(const AItems: TArray<TAtlasDesignerItem>): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := SelectedItem;
  if mIndex >= 0 then
  begin
    Result := AItems[mIndex].Name;
  end;
end;

function TAtlasComponentSearchWindow.TState.ActionEnabled(const AItems: TArray<TAtlasDesignerItem>;
  AAction: TAtlasComponentSearchAction): Boolean;
var
  mIndex: Integer;
begin
  mIndex := SelectedItem;
  Result := mIndex >= 0;
  if Result and (AAction = TAtlasComponentSearchAction.Event) then
  begin
    Result := Length(AItems[mIndex].Events) > 0;
  end;
end;

procedure TAtlasComponentSearchWindow.TState.Move(ADelta: Integer);
var
  mRow, mStep, mCount: Integer;
begin
  mStep := Sign(ADelta);
  if (Length(Rows) = 0) or (mStep = 0) then
  begin
    Exit;
  end;
  mRow := Selected;
  // Um |ADelta| Komponenten weiter, Köpfe zählen nicht; am Rand stehen bleiben.
  for mCount := 1 to Abs(ADelta) do
  begin
    repeat
      mRow := mRow + mStep;
    until (mRow < 0) or (mRow > High(Rows)) or not Rows[mRow].Header;
    if (mRow < 0) or (mRow > High(Rows)) then
    begin
      Break;
    end;
    Selected := mRow;
  end;
end;

procedure TAtlasComponentSearchWindow.TState.Reveal(AVisible: Integer);
begin
  if (Selected < 0) or (Selected > High(Rows)) then
  begin
    Exit;
  end;
  // Kopf der eigenen Gruppe mit zeigen.
  if (Selected > 0) and Rows[Selected - 1].Header and (RowTops[Selected - 1] < Scroll) then
  begin
    Scroll := RowTops[Selected - 1];
  end
  else if RowTops[Selected] < Scroll then
  begin
    Scroll := RowTops[Selected];
  end
  else if RowTops[Selected + 1] > Scroll + AVisible then
  begin
    Scroll := RowTops[Selected + 1] - AVisible;
  end;
  Scroll := EnsureRange(Scroll, 0, Max(0, RowTops[Length(Rows)] - AVisible));
end;

procedure TAtlasComponentSearchWindow.TState.ScrollBy(ADelta, AVisible: Integer);
begin
  Scroll := EnsureRange(Scroll + ADelta, 0, Max(0, RowTops[Length(Rows)] - AVisible));
end;

{ TAtlasComponentSearchWindow.TPainter }

constructor TAtlasComponentSearchWindow.TPainter.Create(AWindow: TAtlasComponentSearchWindow;
  const AColors: TAtlasColors);
begin
  inherited Create;
  FWindow := AWindow;
  FColors := AColors;
  FAreas := TList<THitArea>.Create;
  // Schriftart der Dialoge; die Liste etwas größer, Nebenzeilen kleiner.
  FUIFont := TFont.Create;
  TAtlasUiTheme.AssignDialogFont(FUIFont);
  FUIFont.Size := cUIFontSize;
  FSmallFont := TFont.Create;
  TAtlasUiTheme.AssignDialogFont(FSmallFont);
  FSmallFont.Size := cSmallFontSize;
end;

destructor TAtlasComponentSearchWindow.TPainter.Destroy;
begin
  FAreas.Free;
  FUIFont.Free;
  FSmallFont.Free;
  inherited Destroy;
end;

procedure TAtlasComponentSearchWindow.TPainter.SetColors(const AColors: TAtlasColors);
begin
  FColors := AColors;
end;

function TAtlasComponentSearchWindow.TPainter.Canvas: TCanvas;
begin
  Result := FWindow.Canvas;
end;

function TAtlasComponentSearchWindow.TPainter.S(AValue: Integer): Integer;
begin
  Result := FWindow.ScaleValue(AValue);
end;

procedure TAtlasComponentSearchWindow.TPainter.AddArea(AKind: THit; const ARect: TRect; AValue: Integer);
var
  mArea: THitArea;
begin
  mArea.Kind := AKind;
  mArea.Rect := ARect;
  mArea.Value := AValue;
  FAreas.Add(mArea);
end;

procedure TAtlasComponentSearchWindow.TPainter.DrawChip(var AX: Integer; AY: Integer; const ACaption: string;
  AOn: Boolean; AValue: Integer);
var
  mChip: TRect;
begin
  mChip := Rect(AX, AY, AX + Canvas.TextWidth(ACaption) + S(cChipPadding), AY + S(cChipHeight));
  if mChip.Right > FWindow.ClientWidth - S(10) then
  begin
    Exit;
  end;
  if AOn then
  begin
    Canvas.Brush.Color := C(FColors.AccentSoft);
    Canvas.Pen.Color := C(FColors.Accent);
    Canvas.Font.Color := C(FColors.Text);
  end
  else
  begin
    Canvas.Brush.Color := C(FColors.Surface);
    Canvas.Pen.Color := C(FColors.Line);
    Canvas.Font.Color := C(FColors.Muted);
  end;
  Canvas.RoundRect(mChip.Left, mChip.Top, mChip.Right, mChip.Bottom, S(cChipHeight), S(cChipHeight));
  Canvas.Brush.Style := bsClear;
  DrawText(Canvas.Handle, PChar(ACaption), -1, mChip, DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
  Canvas.Brush.Style := bsSolid;
  AddArea(THit.Chip, mChip, AValue);
  AX := mChip.Right + S(cChipGap);
end;

/// <summary>Umschalter Hierarchie / Klasse / Flach rechts im Kopf; liefert die Breite eines Segments.</summary>
function TAtlasComponentSearchWindow.TPainter.DrawGroupings: Integer;
var
  mSegment: TRect;
  mX, mHeader: Integer;
  mGrouping: TAtlasDesignerGrouping;
begin
  Result := 0;
  for mGrouping := Low(TAtlasDesignerGrouping) to High(TAtlasDesignerGrouping) do
  begin
    Result := Max(Result, Canvas.TextWidth(GroupingCaption(mGrouping)) + S(cSegmentPadding));
  end;
  mHeader := Metrics.Header;
  mX := FWindow.ClientWidth - S(10) - cGroupingCount * Result;
  for mGrouping := Low(TAtlasDesignerGrouping) to High(TAtlasDesignerGrouping) do
  begin
    mSegment := Rect(mX, S(cSegmentInset), mX + Result, mHeader - S(cSegmentInset));
    if mGrouping = FWindow.FState.Grouping then
    begin
      Canvas.Brush.Color := C(FColors.Selection);
      Canvas.Font.Color := C(FColors.Text);
    end
    else
    begin
      Canvas.Brush.Color := C(FColors.Gutter);
      Canvas.Font.Color := C(FColors.Muted);
    end;
    Canvas.Pen.Color := C(FColors.Line);
    Canvas.Rectangle(mSegment);
    Canvas.Brush.Style := bsClear;
    DrawText(Canvas.Handle, PChar(GroupingCaption(mGrouping)), -1, mSegment, DT_SINGLELINE or DT_VCENTER or
      DT_CENTER or DT_NOPREFIX);
    Canvas.Brush.Style := bsSolid;
    AddArea(THit.Grouping, mSegment, Ord(mGrouping));
    Inc(mX, Result);
  end;
end;

procedure TAtlasComponentSearchWindow.TPainter.DrawHeader;
var
  mInput: TRect;
  mX: Integer;
  mText: string;
begin
  Canvas.Font.Assign(FUIFont);
  mX := FWindow.ClientWidth - S(10);
  if not FWindow.FOptions.Compact then
  begin
    mX := FWindow.ClientWidth - S(cSegmentPadding) - cGroupingCount * DrawGroupings;
  end;
  mInput := Rect(S(10), S(cInputInset), mX, Metrics.Header - S(cInputInset));
  Canvas.Pen.Color := C(FColors.Accent);
  Canvas.Brush.Color := C(FColors.Gutter);
  Canvas.RoundRect(mInput.Left, mInput.Top, mInput.Right, mInput.Bottom, S(cInputRadius), S(cInputRadius));
  InflateRect(mInput, -S(10), 0);
  Canvas.Brush.Style := bsClear;
  if FWindow.FState.Pattern = '' then
  begin
    Canvas.Font.Color := C(FColors.Muted);
    mText := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchPrompt);
    if FWindow.FOptions.FormName <> '' then
    begin
      mText := FWindow.FOptions.FormName + ': ' + mText;
    end;
  end
  else
  begin
    Canvas.Font.Color := C(FColors.Text);
    mText := FWindow.FState.Pattern + '|';
  end;
  DrawText(Canvas.Handle, PChar(mText), -1, mInput, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS);
  Canvas.Brush.Style := bsSolid;
end;

procedure TAtlasComponentSearchWindow.TPainter.DrawChips;
var
  mX, mY: Integer;
  mKind: TAtlasDesignerKind;
  mField: TAtlasDesignerField;
  mRect: TRect;
  mText: string;
  mMetrics: TMetrics;
begin
  if FWindow.FOptions.Compact then
  begin
    Exit;
  end;
  mMetrics := Metrics;
  Canvas.Font.Assign(FSmallFont);
  mX := S(10);
  mY := mMetrics.Header + (mMetrics.Chips - S(cChipHeight)) div 2 - S(2);
  for mKind := Low(TAtlasDesignerKind) to High(TAtlasDesignerKind) do
  begin
    DrawChip(mX, mY, KindCaption(mKind), mKind = FWindow.FState.Kind, cChipKinds + Ord(mKind));
  end;
  Canvas.Pen.Color := C(FColors.Line);
  Canvas.MoveTo(mX + S(2), mY + S(cDividerInset));
  Canvas.LineTo(mX + S(2), mY + S(cChipHeight - cDividerInset));
  Inc(mX, S(cDividerGap));
  mText := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchIn);
  mRect := Rect(mX, mY, mX + Canvas.TextWidth(mText), mY + S(cChipHeight));
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := C(FColors.Muted);
  DrawText(Canvas.Handle, PChar(mText), -1, mRect, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
  Canvas.Brush.Style := bsSolid;
  mX := mRect.Right + S(cChipGap);
  for mField := Low(TAtlasDesignerField) to High(TAtlasDesignerField) do
  begin
    DrawChip(mX, mY, FieldCaption(mField), mField in FWindow.FState.Fields, cChipFields + Ord(mField));
  end;
end;

procedure TAtlasComponentSearchWindow.TPainter.DrawList;
var
  mRow: Integer;
  mRect: TRect;
  mClip: HRGN;
  mTops: TArray<Integer>;
  mScroll: Integer;
begin
  Canvas.Font.Assign(FUIFont);
  if Length(FWindow.FState.Rows) = 0 then
  begin
    Canvas.Font.Color := C(FColors.Muted);
    Canvas.Brush.Style := bsClear;
    DrawText(Canvas.Handle, '—', -1, FListRect, DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
    Canvas.Brush.Style := bsSolid;
    Exit;
  end;
  mTops := FWindow.FState.RowTops;
  mScroll := FWindow.FState.Scroll;
  mClip := CreateRectRgn(FListRect.Left, FListRect.Top, FListRect.Right, FListRect.Bottom);
  try
    SelectClipRgn(Canvas.Handle, mClip);
    for mRow := 0 to High(FWindow.FState.Rows) do
    begin
      if FListRect.Top + mTops[mRow + 1] - mScroll <= FListRect.Top then
      begin
        Continue;
      end;
      if FListRect.Top + mTops[mRow] - mScroll >= FListRect.Bottom then
      begin
        Break;
      end;
      mRect := Rect(FListRect.Left + S(cRowInsetLeft), FListRect.Top + mTops[mRow] - mScroll,
        FListRect.Right - S(cRowInsetRight), FListRect.Top + mTops[mRow + 1] - mScroll);
      DrawRow(mRow, mRect);
      AddArea(THit.Row, mRect, mRow);
    end;
  finally
    SelectClipRgn(Canvas.Handle, 0);
    DeleteObject(mClip);
  end;
end;

procedure TAtlasComponentSearchWindow.TPainter.DrawRow(ARow: Integer; const ARect: TRect);
var
  mRow: TAtlasDesignerRow;
  mPart: TRect;
  mText: string;
begin
  mRow := FWindow.FState.Rows[ARow];
  mPart := Rect(ARect.Left + S(10), ARect.Top, ARect.Right - S(10), ARect.Bottom);
  Canvas.Brush.Style := bsClear;
  if mRow.Header then
  begin
    Canvas.Font.Assign(FSmallFont);
    Canvas.Font.Style := [fsBold];
    Canvas.Font.Color := C(FColors.Muted);
    mText := mRow.Caption + '   ' + IntToStr(mRow.Count);
    DrawText(Canvas.Handle, PChar(mText), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS);
    Canvas.Font.Style := [];
    Canvas.Brush.Style := bsSolid;
    Exit;
  end;
  if ARow = FWindow.FState.Selected then
  begin
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := C(FColors.Selection);
    Canvas.FillRect(ARect);
    Canvas.Brush.Style := bsClear;
  end;
  Canvas.Font.Assign(FUIFont);
  if FWindow.FOptions.Compact then
  begin
    DrawCompactRow(FWindow.FItems[mRow.Item], mPart);
  end
  else
  begin
    DrawFullRow(FWindow.FItems[mRow.Item], ARect, mPart);
  end;
  Canvas.Brush.Style := bsSolid;
end;

/// <summary>Eine Zeile: Name, Klasse, Caption.</summary>
procedure TAtlasComponentSearchWindow.TPainter.DrawCompactRow(const AItem: TAtlasDesignerItem; const APart: TRect);
var
  mEnd: Integer;
  mFields: TAtlasDesignerFields;
begin
  mFields := FWindow.FState.Fields;
  mEnd := DrawHighlighted(AItem.Name, APart, FColors.Text, TAtlasDesignerField.Name in mFields);
  Canvas.Font.Assign(FSmallFont);
  mEnd := DrawHighlighted(AItem.TypeName, Rect(mEnd + S(10), APart.Top, APart.Right, APart.Bottom),
    FColors.Muted, TAtlasDesignerField.ClassName in mFields);
  if AItem.Caption <> '' then
  begin
    DrawHighlighted('„' + AItem.Caption + '“', Rect(mEnd + S(10), APart.Top, APart.Right, APart.Bottom),
      FColors.Muted, TAtlasDesignerField.Caption in mFields);
  end;
end;

/// <summary>Zeile 1: Name und Caption; Zeile 2: Klasse und Elternelement.</summary>
procedure TAtlasComponentSearchWindow.TPainter.DrawFullRow(const AItem: TAtlasDesignerItem;
  const ARect, APart: TRect);
var
  mEnd: Integer;
  mText: string;
  mFields: TAtlasDesignerFields;
begin
  mFields := FWindow.FState.Fields;
  mEnd := DrawHighlighted(AItem.Name, Rect(APart.Left, ARect.Top + S(2), APart.Right, ARect.Top + S(cRowNameBottom)),
    FColors.Text, TAtlasDesignerField.Name in mFields);
  if AItem.Caption <> '' then
  begin
    DrawHighlighted('„' + AItem.Caption + '“', Rect(mEnd + S(cRowTextGap), ARect.Top + S(2), APart.Right,
      ARect.Top + S(cRowNameBottom)), FColors.Muted, TAtlasDesignerField.Caption in mFields);
  end;
  Canvas.Font.Assign(FSmallFont);
  mEnd := DrawHighlighted(AItem.TypeName, Rect(APart.Left, ARect.Top + S(cRowTypeTop), APart.Right,
    ARect.Bottom - S(2)), FColors.Muted, TAtlasDesignerField.ClassName in mFields);
  if not AItem.Visual then
  begin
    mText := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchNonVisual);
  end
  else if AItem.ParentName <> '' then
  begin
    mText := AItem.ParentName;
  end
  else
  begin
    mText := FWindow.FOptions.FormName;
  end;
  if mText <> '' then
  begin
    DrawHighlighted('· ' + mText, Rect(mEnd + S(cRowParentGap), ARect.Top + S(cRowTypeTop), APart.Right,
      ARect.Bottom - S(2)), FColors.Muted, False);
  end;
end;

function TAtlasComponentSearchWindow.TPainter.DrawHighlighted(const AText: string; const ARect: TRect;
  ABase: TAtlasColor; AMatch: Boolean): Integer;
var
  mPos, mLength, mX: Integer;
  mParts: array[0..2] of string;
  mPart: Integer;
  mRect: TRect;
  mPattern: string;
begin
  mPos := 0;
  mPattern := Trim(FWindow.FState.Pattern);
  mLength := Length(mPattern);
  if AMatch and (mLength > 0) then
  begin
    mPos := Pos(LowerCase(mPattern), LowerCase(AText));
  end;
  mParts[0] := AText;
  mParts[1] := '';
  mParts[2] := '';
  if mPos > 0 then
  begin
    mParts[0] := Copy(AText, 1, mPos - 1);
    mParts[1] := Copy(AText, mPos, mLength);
    mParts[2] := Copy(AText, mPos + mLength, MaxInt);
  end;
  mX := ARect.Left;
  for mPart := 0 to 2 do
  begin
    if (mParts[mPart] = '') or (mX >= ARect.Right) then
    begin
      Continue;
    end;
    if mPart = 1 then
    begin
      Canvas.Font.Style := [fsBold];
      Canvas.Font.Color := C(FColors.Accent);
    end
    else
    begin
      Canvas.Font.Style := [];
      Canvas.Font.Color := C(ABase);
    end;
    mRect := Rect(mX, ARect.Top, ARect.Right, ARect.Bottom);
    DrawText(Canvas.Handle, PChar(mParts[mPart]), -1, mRect, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or
      DT_END_ELLIPSIS);
    Inc(mX, Canvas.TextWidth(mParts[mPart]));
  end;
  Canvas.Font.Style := [];
  Result := Min(mX, ARect.Right);
end;

procedure TAtlasComponentSearchWindow.TPainter.DrawPreview;
var
  mIndex, mTop: Integer;
  mItem: TAtlasDesignerItem;
  mArea, mLine: TRect;
begin
  if not FWindow.FState.PreviewVisible then
  begin
    Exit;
  end;
  Canvas.Pen.Color := C(FColors.Line);
  Canvas.MoveTo(FPreviewRect.Left, FPreviewRect.Top);
  Canvas.LineTo(FPreviewRect.Left, FPreviewRect.Bottom);
  mIndex := FWindow.FState.SelectedItem;
  if mIndex < 0 then
  begin
    Exit;
  end;
  mItem := FWindow.FItems[mIndex];
  mArea := Rect(FPreviewRect.Left + S(cPreviewPaddingX), FPreviewRect.Top + S(cPreviewPaddingY),
    FPreviewRect.Right - S(cPreviewPaddingX), FPreviewRect.Bottom - S(cPreviewPaddingY));
  mTop := mArea.Top;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign(FUIFont);
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := C(FColors.Text);
  mLine := Rect(mArea.Left, mTop, mArea.Right, mTop + S(cPreviewTitleHeight));
  DrawText(Canvas.Handle, PChar(mItem.Name), -1, mLine, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or
    DT_END_ELLIPSIS);
  Canvas.Font.Style := [];
  Inc(mTop, S(cPreviewTitleHeight));
  Canvas.Font.Assign(FSmallFont);
  PreviewLine(mItem.TypeName, FColors.Muted, mArea, mTop);
  Inc(mTop, S(cPreviewSectionGap));
  PreviewPlace(mItem, mArea, mTop);
  PreviewDetails(mItem, mArea, mTop);
  Canvas.Brush.Style := bsSolid;
end;

procedure TAtlasComponentSearchWindow.TPainter.PreviewHead(const ACaption: string; const AArea: TRect;
  var ATop: Integer);
var
  mLine: TRect;
begin
  Canvas.Font.Assign(FSmallFont);
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := C(FColors.Muted);
  mLine := Rect(AArea.Left, ATop, AArea.Right, ATop + S(cPreviewHeadHeight));
  DrawText(Canvas.Handle, PChar(ACaption), -1, mLine, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
  Canvas.Font.Style := [];
  Inc(ATop, S(cPreviewHeadHeight));
end;

procedure TAtlasComponentSearchWindow.TPainter.PreviewLine(const AText: string; AColor: TAtlasColor;
  const AArea: TRect; var ATop: Integer);
var
  mLine: TRect;
begin
  if ATop + S(cPreviewLineHeight) > AArea.Bottom then
  begin
    Exit;
  end;
  Canvas.Font.Color := C(AColor);
  mLine := Rect(AArea.Left + S(cPreviewLineIndent), ATop, AArea.Right, ATop + S(cPreviewLineHeight));
  DrawText(Canvas.Handle, PChar(AText), -1, mLine, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS);
  Inc(ATop, S(cPreviewLineHeight));
end;

/// <summary>Lage: Karte des Formulars, Position und Größe.</summary>
procedure TAtlasComponentSearchWindow.TPainter.PreviewPlace(const AItem: TAtlasDesignerItem; const AArea: TRect;
  var ATop: Integer);
var
  mText: string;
begin
  PreviewHead(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchPosition), AArea, ATop);
  DrawMap(Rect(AArea.Left, ATop, AArea.Right, ATop + S(cPreviewMapHeight)), AItem);
  Canvas.Brush.Style := bsClear;
  if not FWindow.FOptions.FormBounds.IsEmpty then
  begin
    Inc(ATop, S(cPreviewMapHeight + cPreviewSectionGap));
  end;
  Canvas.Font.Assign(FSmallFont);
  if not AItem.Visual then
  begin
    mText := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchNonVisual);
  end
  else
  begin
    mText := TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSearchBounds, [AItem.Bounds.Left,
      AItem.Bounds.Top, AItem.Bounds.Width, AItem.Bounds.Height]);
  end;
  if AItem.ParentName <> '' then
  begin
    mText := mText + ' · ' + AItem.ParentName;
  end;
  PreviewLine(mText, FColors.Text, AArea, ATop);
  Inc(ATop, S(cPreviewSectionGap));
end;

/// <summary>Gesetzte Eigenschaften und belegte Ereignisse.</summary>
procedure TAtlasComponentSearchWindow.TPainter.PreviewDetails(const AItem: TAtlasDesignerItem; const AArea: TRect;
  var ATop: Integer);
var
  mText: string;
begin
  if Length(AItem.Properties) > 0 then
  begin
    PreviewHead(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchProperties), AArea, ATop);
    Canvas.Font.Assign(FSmallFont);
    for mText in AItem.Properties do
    begin
      PreviewLine(mText, FColors.Text, AArea, ATop);
    end;
    Inc(ATop, S(cPreviewSectionGap));
  end;
  PreviewHead(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchEvents), AArea, ATop);
  Canvas.Font.Assign(FSmallFont);
  if Length(AItem.Events) = 0 then
  begin
    PreviewLine(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchNoEvents), FColors.Muted, AArea, ATop);
  end;
  for mText in AItem.Events do
  begin
    PreviewLine(mText, FColors.Text, AArea, ATop);
  end;
end;

procedure TAtlasComponentSearchWindow.TPainter.DrawMap(const AArea: TRect; const AItem: TAtlasDesignerItem);
var
  mForm, mRect, mBounds: TRect;
  mScale: Double;
  mOther: TAtlasDesignerItem;

  function Map(const ABounds: TRect): TRect;
  begin
    Result := Rect(mForm.Left + Round(ABounds.Left * mScale), mForm.Top + Round(ABounds.Top * mScale),
      mForm.Left + Max(Round(ABounds.Left * mScale) + 2, Round(ABounds.Right * mScale)),
      mForm.Top + Max(Round(ABounds.Top * mScale) + 2, Round(ABounds.Bottom * mScale)));
  end;

begin
  mBounds := FWindow.FOptions.FormBounds;
  if mBounds.IsEmpty then
  begin
    Exit;
  end;
  mScale := Min(AArea.Width / mBounds.Width, AArea.Height / mBounds.Height);
  mForm := Rect(AArea.Left, AArea.Top, AArea.Left + Round(mBounds.Width * mScale),
    AArea.Top + Round(mBounds.Height * mScale));
  Canvas.Brush.Color := C(FColors.Gutter);
  Canvas.Pen.Color := C(FColors.Line);
  Canvas.Rectangle(mForm);
  Canvas.Brush.Style := bsClear;
  for mOther in FWindow.FItems do
  begin
    if mOther.Visual and not mOther.Bounds.IsEmpty and not SameText(mOther.Name, AItem.Name) then
    begin
      mRect := Map(mOther.Bounds);
      Canvas.Rectangle(mRect);
    end;
  end;
  if not AItem.Bounds.IsEmpty then
  begin
    mRect := Map(AItem.Bounds);
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := C(FColors.AccentSoft);
    Canvas.Pen.Color := C(FColors.Accent);
    Canvas.Pen.Width := Max(1, S(2));
    Canvas.Rectangle(mRect);
    Canvas.Pen.Width := 1;
  end;
  Canvas.Brush.Style := bsSolid;
end;

procedure TAtlasComponentSearchWindow.TPainter.DrawActions;
var
  mBar, mButton: TRect;
  mX: Integer;
  mAction: TAtlasComponentSearchAction;
  mText: string;
  mEnabled: Boolean;
  mMetrics: TMetrics;
begin
  if FWindow.FOptions.Compact then
  begin
    Exit;
  end;
  mMetrics := Metrics;
  mBar := Rect(0, FWindow.ClientHeight - mMetrics.Footer - mMetrics.Actions, FWindow.ClientWidth,
    FWindow.ClientHeight - mMetrics.Footer);
  Canvas.Pen.Color := C(FColors.Line);
  Canvas.MoveTo(mBar.Left, mBar.Top);
  Canvas.LineTo(mBar.Right, mBar.Top);
  Canvas.Font.Assign(FSmallFont);
  mX := S(10);
  for mAction := Low(TAtlasComponentSearchAction) to High(TAtlasComponentSearchAction) do
  begin
    mText := ActionCaption(mAction);
    mButton := Rect(mX, mBar.Top + S(cButtonInset), mX + Canvas.TextWidth(mText) + S(cButtonPadding),
      mBar.Bottom - S(cButtonInset));
    if mButton.Right > mBar.Right - S(10) then
    begin
      Break;
    end;
    mEnabled := FWindow.FState.ActionEnabled(FWindow.FItems, mAction);
    Canvas.Brush.Color := C(FColors.Gutter);
    Canvas.Pen.Color := C(FColors.Line);
    Canvas.Font.Color := C(FColors.Muted);
    if (mAction = TAtlasComponentSearchAction.Select) and mEnabled then
    begin
      Canvas.Brush.Color := C(FColors.Accent);
      Canvas.Pen.Color := C(FColors.Accent);
      Canvas.Font.Color := C(FColors.Surface);
    end
    else if mEnabled then
    begin
      Canvas.Font.Color := C(FColors.Text);
    end;
    Canvas.RoundRect(mButton.Left, mButton.Top, mButton.Right, mButton.Bottom, S(cButtonRadius), S(cButtonRadius));
    Canvas.Brush.Style := bsClear;
    DrawText(Canvas.Handle, PChar(mText), -1, mButton, DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
    Canvas.Brush.Style := bsSolid;
    AddArea(THit.Action, mButton, Ord(mAction));
    mX := mButton.Right + S(cButtonGap);
  end;
end;

procedure TAtlasComponentSearchWindow.TPainter.DrawFooter;
var
  mBar, mPart: TRect;
  mText: string;
begin
  mBar := Rect(0, FWindow.ClientHeight - Metrics.Footer, FWindow.ClientWidth, FWindow.ClientHeight);
  Canvas.Brush.Color := C(FColors.Gutter);
  Canvas.FillRect(mBar);
  Canvas.Font.Assign(FSmallFont);
  Canvas.Font.Color := C(FColors.Muted);
  Canvas.Brush.Style := bsClear;
  mText := TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSearchCount, [Length(FWindow.FState.Hits),
    Length(FWindow.FItems)]);
  mPart := Rect(mBar.Right - S(10) - Canvas.TextWidth(mText), mBar.Top, mBar.Right - S(10), mBar.Bottom);
  DrawText(Canvas.Handle, PChar(mText), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
  if FWindow.FOptions.Compact then
  begin
    mText := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchKeysPopup);
  end
  else
  begin
    mText := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchKeys);
  end;
  mPart := Rect(mBar.Left + S(10), mBar.Top, mPart.Left - S(cFooterGap), mBar.Bottom);
  DrawText(Canvas.Handle, PChar(mText), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS);
  Canvas.Brush.Style := bsSolid;
end;

function TAtlasComponentSearchWindow.TPainter.Metrics: TMetrics;
begin
  Result.Header := S(cHeaderHeight);
  Result.Group := S(cGroupHeight);
  Result.Footer := S(cFooterHeight);
  if FWindow.FOptions.Compact then
  begin
    Result.Chips := 0;
    Result.Entry := S(cCompactEntryHeight);
    Result.Actions := 0;
  end
  else
  begin
    Result.Chips := S(cChipsHeight);
    Result.Entry := S(cEntryHeight);
    Result.Actions := S(cActionsHeight);
  end;
end;

procedure TAtlasComponentSearchWindow.TPainter.Layout;
var
  mBody: TRect;
  mMetrics: TMetrics;
begin
  mMetrics := Metrics;
  mBody := Rect(0, mMetrics.Header + mMetrics.Chips, FWindow.ClientWidth,
    FWindow.ClientHeight - mMetrics.Footer - mMetrics.Actions);
  FPreviewRect := TRect.Empty;
  if FWindow.FState.PreviewVisible then
  begin
    FPreviewRect := Rect(mBody.Right - Min(S(cPreviewWidth), mBody.Width div 2), mBody.Top, mBody.Right, mBody.Bottom);
    mBody.Right := FPreviewRect.Left;
  end;
  FListRect := mBody;
end;

procedure TAtlasComponentSearchWindow.TPainter.Paint;
begin
  FAreas.Clear;
  Layout;
  Canvas.Brush.Color := C(FColors.Surface);
  Canvas.FillRect(FWindow.ClientRect);
  DrawHeader;
  DrawChips;
  DrawList;
  DrawPreview;
  DrawActions;
  DrawFooter;
  // Rahmen in Akzentfarbe (ältere Windows-Versionen ohne Rahmenfarbe des Fenstermanagers).
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Color := C(FColors.Accent);
  Canvas.Rectangle(FWindow.ClientRect);
  Canvas.Brush.Style := bsSolid;
end;

function TAtlasComponentSearchWindow.TPainter.HitAt(AX, AY: Integer; out AArea: THitArea): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := FAreas.Count - 1 downto 0 do
  begin
    if FAreas[mIndex].Rect.Contains(Point(AX, AY)) then
    begin
      AArea := FAreas[mIndex];
      Exit(True);
    end;
  end;
  AArea := Default(THitArea);
  Result := False;
end;

function TAtlasComponentSearchWindow.TPainter.RowAt(AY: Integer): Integer;
var
  mOffset, mRow: Integer;
  mTops: TArray<Integer>;
begin
  Result := -1;
  if (AY < FListRect.Top) or (AY >= FListRect.Bottom) then
  begin
    Exit;
  end;
  mTops := FWindow.FState.RowTops;
  mOffset := AY - FListRect.Top + FWindow.FState.Scroll;
  for mRow := 0 to High(FWindow.FState.Rows) do
  begin
    if (mOffset >= mTops[mRow]) and (mOffset < mTops[mRow + 1]) then
    begin
      Exit(mRow);
    end;
  end;
end;

{ TAtlasComponentSearchWindow }

constructor TAtlasComponentSearchWindow.CreateSearch(AOwner: TComponent; const AOptions: TAtlasComponentSearchOptions;
  const AItems: TArray<TAtlasDesignerItem>; const AColors: TAtlasColors; ALogic: TAtlasDesignerLogic);
begin
  // Lage setzt ShowOver (gemerkt oder über der Arbeitsfläche); Rahmen, Schatten und Farben die Basis.
  inherited CreatePopup(AOwner, AColors);
  FLogic := ALogic;
  PaintsAll := True;
  Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSearchTitle);
  Rounded := True;
  FOptions := AOptions;
  FItems := AItems;
  FPainter := TPainter.Create(Self, AColors);
  StyleElements := [];
  OnClose := FormClose;
  OnDeactivate := FormDeactivate;
  Font.Assign(FPainter.UIFont);
  FState.Kind := AOptions.Kind;
  FState.Fields := AOptions.Fields;
  if FState.Fields = [] then
  begin
    FState.Fields := [TAtlasDesignerField.Name, TAtlasDesignerField.Caption, TAtlasDesignerField.ClassName];
  end;
  FState.Grouping := AOptions.Grouping;
  FState.PreviewVisible := AOptions.Preview;
  // Klein: ohne Filter, Gruppen und Vorschau.
  if AOptions.Compact then
  begin
    FState.Kind := TAtlasDesignerKind.All;
    FState.Grouping := TAtlasDesignerGrouping.Flat;
    FState.PreviewVisible := False;
  end;
  Refilter(AOptions.Current);
end;

destructor TAtlasComponentSearchWindow.Destroy;
begin
  FreeAndNil(FPainter);
  inherited Destroy;
end;

procedure TAtlasComponentSearchWindow.ColorsChanged;
begin
  FPainter.SetColors(Colors);
end;

procedure TAtlasComponentSearchWindow.Paint;
begin
  FPainter.Paint;
end;

{ Liste }

procedure TAtlasComponentSearchWindow.Resize;
begin
  inherited;
  if Length(FState.RowTops) > 0 then
  begin
    EnsureVisible;
  end;
  Invalidate;
end;

procedure TAtlasComponentSearchWindow.KeyDown(var Key: Word; Shift: TShiftState);
var
  mPage: Integer;
begin
  mPage := Max(1, FPainter.ListRect.Height div FPainter.Metrics.Entry);
  case Key of
    VK_ESCAPE:
      Close;
    VK_RETURN:
      if ssCtrl in Shift then
      begin
        Run(TAtlasComponentSearchAction.Add);
      end
      else if ssShift in Shift then
      begin
        Run(TAtlasComponentSearchAction.Event);
      end
      else
      begin
        Run(TAtlasComponentSearchAction.Select);
      end;
    VK_UP:
      MoveSelection(-1);
    VK_DOWN:
      MoveSelection(1);
    VK_PRIOR:
      MoveSelection(-mPage);
    VK_NEXT:
      MoveSelection(mPage);
  else
    if not EditKey(Key, Shift) then
    begin
      Exit;
    end;
  end;
  Key := 0;
end;

procedure TAtlasComponentSearchWindow.KeyPress(var Key: Char);
begin
  if TTextChars.IsTyped(Key) then
  begin
    SetPattern(FState.Pattern + Key);
  end;
  Key := #0;
end;

procedure TAtlasComponentSearchWindow.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mArea: THitArea;
  mField: TAtlasDesignerField;
begin
  inherited;
  if (Button <> mbLeft) or not FPainter.HitAt(X, Y, mArea) then
  begin
    Exit;
  end;
  case mArea.Kind of
    THit.Chip:
      if mArea.Value < cChipFields then
      begin
        SetKind(TAtlasDesignerKind(mArea.Value - cChipKinds));
      end
      else
      begin
        mField := TAtlasDesignerField(mArea.Value - cChipFields);
        if mField in FState.Fields then
        begin
          SetFields(FState.Fields - [mField]);
        end
        else
        begin
          SetFields(FState.Fields + [mField]);
        end;
      end;
    THit.Grouping:
      SetGrouping(TAtlasDesignerGrouping(mArea.Value));
    THit.Action:
      Run(TAtlasComponentSearchAction(mArea.Value));
    THit.Row:
      if not FState.Rows[mArea.Value].Header then
      begin
        FState.Selected := mArea.Value;
        EnsureVisible;
        Invalidate;
      end;
    THit.None: ;
  end;
end;

procedure TAtlasComponentSearchWindow.DblClick;
var
  mPoint: TPoint;
  mRow: Integer;
begin
  inherited;
  mPoint := ScreenToClient(Mouse.CursorPos);
  mRow := FPainter.RowAt(mPoint.Y);
  if (mRow >= 0) and not FState.Rows[mRow].Header and (mPoint.X < FPainter.ListRect.Right) then
  begin
    FState.Selected := mRow;
    Run(TAtlasComponentSearchAction.Select);
  end;
end;

function TAtlasComponentSearchWindow.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  FState.ScrollBy(-Sign(WheelDelta) * cWheelRows * FPainter.Metrics.Entry, FPainter.ListRect.Height);
  Invalidate;
  Result := True;
end;

procedure TAtlasComponentSearchWindow.Refilter(const AKeep: string);
begin
  FState.Hits := FLogic.Model.DesignerSearch.Find(FItems, FState.Pattern, FState.Fields, FState.Kind, FOptions.Fuzzy);
  FState.Rebuild(FItems, FOptions.FormName, FPainter.Metrics, FLogic.Layout.DesignerRowGroups);
  FState.SelectName(FItems, AKeep);
  if FState.Selected < 0 then
  begin
    FState.Scroll := 0;
    FState.SelectFirstItem;
  end;
  EnsureVisible;
  Invalidate;
end;

procedure TAtlasComponentSearchWindow.EnsureVisible;
begin
  FPainter.Layout;
  FState.Reveal(FPainter.ListRect.Height);
end;

/// <summary>Tasten, die Suchwort und Ansicht ändern; False, wenn die Taste nichts tut.</summary>
function TAtlasComponentSearchWindow.EditKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := True;
  if (AKey = VK_F4) and not FOptions.Compact then
  begin
    FState.PreviewVisible := not FState.PreviewVisible;
    EnsureVisible;
    Invalidate;
  end
  else if (AKey = VK_BACK) and (FState.Pattern <> '') and (ssCtrl in AShift) then
  begin
    SetPattern('');
  end
  else if (AKey = VK_BACK) and (FState.Pattern <> '') then
  begin
    SetPattern(Copy(FState.Pattern, 1, Length(FState.Pattern) - 1));
  end
  else if (ssCtrl in AShift) and (AKey = Ord('C')) then
  begin
    Run(TAtlasComponentSearchAction.CopyName);
  end
  else if (ssCtrl in AShift) and (AKey = Ord('G')) and not FOptions.Compact then
  begin
    SetGrouping(TAtlasDesignerGrouping((Ord(FState.Grouping) + 1) mod (Ord(High(TAtlasDesignerGrouping)) + 1)));
  end
  else
  begin
    Result := AKey in [VK_F4, VK_BACK];
  end;
end;

procedure TAtlasComponentSearchWindow.FormClose(Sender: TObject; var Action: TCloseAction);
var
  mClosed: TProc;
begin
  Action := caFree;
  if FHooks.Closing then
  begin
    Exit;
  end;
  FHooks.Closing := True;
  mClosed := FHooks.OnClosed;
  if Assigned(mClosed) then
  begin
    mClosed();
  end;
end;

procedure TAtlasComponentSearchWindow.FormDeactivate(Sender: TObject);
begin
  // Klein wie Strg+P: Ein Klick daneben schließt.
  if FOptions.Compact and not FHooks.Closing then
  begin
    Close;
  end;
end;

procedure TAtlasComponentSearchWindow.WMNCHitTest(var Message: TWMNCHitTest);
var
  mPoint: TPoint;
  mArea: THitArea;
  mHeader: Integer;
begin
  inherited;
  if FOptions.Compact then
  begin
    Exit;
  end;
  mPoint := ScreenToClient(Point(Message.XPos, Message.YPos));
  Message.Result := EdgeHit(mPoint, ClientRect, ScaleValue(cResizeEdge));
  if Message.Result <> HTNOWHERE then
  begin
    Exit;
  end;
  mHeader := FPainter.Metrics.Header;
  // Freie Stellen im Kopf verschieben das Fenster.
  if (mPoint.Y < mHeader) and not FPainter.HitAt(mPoint.X, mPoint.Y, mArea) and
    ((mPoint.Y < ScaleValue(cInputInset)) or (mPoint.Y > mHeader - ScaleValue(cInputInset))) then
  begin
    Message.Result := HTCAPTION;
  end
  else
  begin
    Message.Result := HTCLIENT;
  end;
end;

procedure TAtlasComponentSearchWindow.WMGetDlgCode(var Message: TWMGetDlgCode);
begin
  inherited;
  Message.Result := Message.Result or DLGC_WANTALLKEYS or DLGC_WANTARROWS or DLGC_WANTCHARS or DLGC_WANTTAB;
end;

{ Eingabe }

procedure TAtlasComponentSearchWindow.ShowOver(const AArea: TRect);
var
  mWidth, mHeight: Integer;
  mMetrics: TMetrics;
begin
  mMetrics := FPainter.Metrics;
  if FOptions.Compact then
  begin
    mWidth := Min(ScaleValue(cCompactWidth), AArea.Width - ScaleValue(cScreenMargin));
    mHeight := mMetrics.Header + cCompactRows * mMetrics.Entry + mMetrics.Footer + ScaleValue(cCompactExtra);
    SetBounds(AArea.Left + (AArea.Width - mWidth) div 2, AArea.Top + ScaleValue(cCompactTop), mWidth, mHeight);
  end
  else if not FOptions.Bounds.IsEmpty and (Screen.MonitorFromRect(FOptions.Bounds, mdNull) <> nil) then
  begin
    SetBounds(FOptions.Bounds.Left, FOptions.Bounds.Top, FOptions.Bounds.Width, FOptions.Bounds.Height);
  end
  else
  begin
    mWidth := Min(ScaleValue(cDefaultWidth), AArea.Width - ScaleValue(cScreenMargin));
    mHeight := Min(ScaleValue(cDefaultHeight), AArea.Height - ScaleValue(cScreenMargin));
    SetBounds(AArea.Left + (AArea.Width - mWidth) div 2,
      AArea.Top + Max(ScaleValue(cDefaultTop), (AArea.Height - mHeight) div cTopShare), mWidth, mHeight);
  end;
  Show;
  SetFocus;
end;

procedure TAtlasComponentSearchWindow.SetPattern(const APattern: string);
begin
  FState.Pattern := APattern;
  Refilter('');
end;

procedure TAtlasComponentSearchWindow.SetKind(AKind: TAtlasDesignerKind);
var
  mKeep: string;
begin
  mKeep := FState.SelectedName(FItems);
  FState.Kind := AKind;
  Refilter(mKeep);
end;

procedure TAtlasComponentSearchWindow.SetFields(AFields: TAtlasDesignerFields);
begin
  // Mindestens ein Feld bleibt gewählt.
  if AFields = [] then
  begin
    Exit;
  end;
  FState.Fields := AFields;
  Refilter('');
end;

procedure TAtlasComponentSearchWindow.SetGrouping(AGrouping: TAtlasDesignerGrouping);
var
  mKeep: string;
begin
  mKeep := FState.SelectedName(FItems);
  FState.Grouping := AGrouping;
  Refilter(mKeep);
end;

procedure TAtlasComponentSearchWindow.MoveSelection(ADelta: Integer);
begin
  if (Length(FState.Rows) = 0) or (ADelta = 0) then
  begin
    Exit;
  end;
  FState.Move(ADelta);
  EnsureVisible;
  Invalidate;
end;

procedure TAtlasComponentSearchWindow.Run(AAction: TAtlasComponentSearchAction);
var
  mItem: TAtlasDesignerItem;
  mHandler: TAtlasComponentSearchActionEvent;
begin
  if not FState.ActionEnabled(FItems, AAction) then
  begin
    Exit;
  end;
  mItem := FItems[FState.SelectedItem];
  if AAction = TAtlasComponentSearchAction.CopyName then
  begin
    Clipboard.AsText := mItem.Name;
    Exit;
  end;
  mHandler := FHooks.OnAction;
  // Zur Auswahl hinzufügen lässt das Fenster offen, damit weitere folgen können.
  if AAction = TAtlasComponentSearchAction.Add then
  begin
    if Assigned(mHandler) then
    begin
      mHandler(AAction, mItem);
    end;
    Exit;
  end;
  // Erst schließen, dann im Designer bzw. Code wirken: Die IDE holt dort den Fokus.
  if HandleAllocated then
  begin
    Close;
  end;
  if Assigned(mHandler) then
  begin
    TAtlasMainThread.ForceQueue(TAtlasFeature.DesignerBar,
      procedure
      begin
        mHandler(AAction, mItem);
      end);
  end;
end;

function TAtlasComponentSearchWindow.SelectedItem: Integer;
begin
  Result := FState.SelectedItem;
end;

end.
