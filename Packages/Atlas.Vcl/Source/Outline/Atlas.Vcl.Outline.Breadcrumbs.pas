/// <summary>Darstellung der Brotkrumenleiste (#590): Glieder des Pfads mit Badge und Name in einer Zeile über dem
/// Editor.</summary>
/// <remarks>
/// Brotkrumenleiste (#590), Darstellung: eine Zeile über dem Editor mit den
/// Gliedern des Pfads, je Glied Badge in den Farben der Vervollständigung
/// (#421) und Name, dazwischen „›“. Die Höhe hängt nur von der DPI ab, nie
/// vom Inhalt. Passt der Pfad nicht in die Breite, entfallen vorn Glieder
/// („…“), das letzte bleibt immer sichtbar.
/// - Klick (beim Loslassen) auf ein Glied mit Geschwistern meldet OnOpenMenu
///   (Sprungmenü).
/// - Klick auf das „›“ hinter einem Glied mit Kindern meldet OnOpenChildren
///   (wie die Adressleiste im Explorer); hat das letzte Glied Kinder, steht
///   auch hinter ihm ein „›“.
/// - Strg+Klick auf ein Glied meldet OnJump (Umschalt dazu: Deklaration);
///   Glieder ohne Geschwister springen schon beim einfachen Klick.
/// - Mit Fokus (Tastenkürzel) wechseln ←/→ das gewählte Glied, ↓ und Enter
///   öffnen sein Menü, Strg+↓ das Menü der Kinder, Strg+Enter springt, Esc
///   gibt den Fokus über OnLeave an den Editor zurück.
/// - Farben über SetColors: Gutter ist die Fläche, Text/Muted die Schrift.
/// Ohne Glieder steht EmptyText gedämpft in der Leiste.
/// - Passt der Pfad nicht, fallen zuerst Glieder mit hohem Rang (Drop) weg,
///   vorn beginnend, erst dann vorn die übrigen.
/// - Ein Glied mit Sichtbarkeitsmarke (#1765) zeigt sie vor dem Namen; der
///   Hinweis nennt Sichtbarkeit und Zeile der Deklaration (MarkHint).
/// - Rechts darf ein Kind-Steuerelement mit alRight stehen (Editorleiste
///   „in der Brotkrumenzeile“, #1101); die Glieder teilen sich dann nur die
///   Breite links davon (ContentRight).
/// - WindowProblem und HitProblem nennen, warum Windows die Maus nicht an die
///   Leiste gibt, obwohl sie oben liegt und kein Geschwister sie verdeckt
///   (die Klicks gehen dann an das Elternfenster). Die Trefferprüfung von WindowFromPoint übergeht ein
///   Kindfenster nur, wenn es ausgeblendet oder gesperrt ist, der Punkt außer-
///   halb seiner Region liegt oder WM_NCHITTEST HTTRANSPARENT liefert; das
///   prüft HitProblem in dieser Reihenfolge, damit das Protokoll die Ursache
///   nennt statt einer Vermutung.
/// - Höhe, Farben, Hervorhebung, Klick beim Loslassen, Kontextmenü (geht nie
///   an den Editor) und OnDisabled kommen vom Vorfahr TAtlasEditorBar (#1248).
///   Teile: Glied i ist i, das „›“ dahinter cSeparatorPart + i.
/// - Rechtsklick auf ein Glied bzw. Menütaste oder Umschalt+F10 mit Fokus
///   meldet OnContextMenu (#1786) mit dem Glied und der Stelle fürs Menü;
///   ohne Ereignis tut der Rechtsklick nichts Eigenes.
/// - Ein Glied mit Überladungen (#1784) zeigt hinter dem Namen den Zähler
///   „(2/3)“. Klick auf den Zähler (Teil cCounterPart + i) bzw. Umschalt+↓ mit
///   Fokus meldet OnOpenOverloads; der Hinweis ist OverloadHint.
/// - Ein Methodenglied, das Interface-Methoden erfüllt (#1785), zeigt ganz
///   rechts die Marke „[IKunde]“ bzw. „[IKunde +1]“. Klick darauf (Teil
///   cInterfacePart + i) bzw. Alt+↓ mit Fokus meldet OnOpenInterfaces; der
///   Hinweis nennt je Interface-Methode Unit und Zeile (InterfaceHint), darunter
///   InterfaceKeyHint.
/// - Kennzahlen-Karte (#1787): Liegt die Maus die Tooltip-Verzögerung lang auf
///   einem Glied, für das HasCard gilt, meldet die Leiste OnShowCard statt des
///   Hinweises; Strg+I mit Fokus zeigt sie für das gewählte Glied. Verlassen,
///   Klick, Taste und Fokusverlust melden OnHideCard.</remarks>
unit Atlas.Vcl.Outline.Breadcrumbs;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.UITypes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  Atlas.Plugin.Outline.Breadcrumbs,
  Atlas.Vcl.Controls.EditorBar,
  Atlas.Text.TestSeam;

type
  /// <summary>Menü zum Glied AIndex öffnen; APoint ist die linke untere Ecke des Glieds am Bildschirm.</summary>
  TAtlasCrumbMenuEvent = reference to procedure(AIndex: Integer; const APoint: TPoint);
  /// <summary>Zum Glied AIndex springen; ADeclaration = zur Deklaration statt zur Implementierung.</summary>
  TAtlasCrumbJumpEvent = reference to procedure(AIndex: Integer; ADeclaration: Boolean);

  /// <summary>Glieder der Brotkrumenleiste und ihre Aufteilung auf die Breite; Grundlage von
  /// TAtlasBreadcrumbBar.</summary>
  TAtlasBreadcrumbLayout = class(TAtlasEditorBar)
  private
    FCrumbs: TAtlasCrumbs;
    FRects: TArray<TRect>;
    /// <summary>„›“ hinter dem Glied; leer, wenn keins steht.</summary>
    FSeparators: TArray<TRect>;
    /// <summary>Glied fällt wegen seines Rangs (Drop) weg.</summary>
    FDropped: TArray<Boolean>;
    FFirstShown: Integer;
    FLaidOut: Boolean;
    FSelected: Integer;
    FEmptyText: string;
    /// <summary>Breite eines Kennzeichens (Badge) in Gerätepixeln für die aktuelle DPI.</summary>
    function BadgeWidth: Integer;
    /// <summary>Breite von Glied AIndex in Gerätepixeln samt Innenabstand und Kennzeichen; das letzte Glied wird fett
    /// gemessen.</summary>
    function CrumbWidth(AIndex: Integer): Integer;
    /// <summary>Breite eines „›“ samt Abstand in Gerätepixeln.</summary>
    function SeparatorWidth: Integer;
    /// <summary>Breite des „…“ vor gekürzten Gliedern samt Abstand in Gerätepixeln.</summary>
    function EllipsisWidth: Integer;
    /// <summary>Teilt die Glieder auf die Breite auf, nur einmal je Stand und nur mit Fenster: erst nach Rang
    /// weglassen, dann vorn kürzen (das letzte Glied bleibt), dann die Flächen setzen. Fällt die Auswahl weg, springt
    /// sie aufs letzte Glied.</summary>
    procedure Layout;
    /// <summary>Breite aller Glieder samt „›“; AWidths je Glied.</summary>
    function TotalWidth(out AWidths: TArray<Integer>): Integer;
    /// <summary>Flächen der gezeigten Glieder und ihrer „›“ ab FFirstShown, rechts bis ARight.</summary>
    procedure PlaceCrumbs(const AWidths: TArray<Integer>; ARight: Integer);
    /// <summary>Erstes gezeigtes Glied; holt die Aufteilung nach, falls sie seit SetCrumbs oder einer Größenänderung
    /// fehlt.</summary>
    function GetFirstShown: Integer;
    /// <summary>Glieder nach Rang weglassen, bis AWidth passt; liefert die Breite danach.</summary>
    function DropByRank(const AWidths: TArray<Integer>; AWidth, AAvailable: Integer): Integer;
    /// <summary>Setzt den Text für eine Leiste ohne Glieder und zeichnet nur dann neu, wenn er sich ändert und gerade
    /// keine Glieder stehen.</summary>
    procedure SetEmptyText(const AValue: string);
    /// <summary>True, wenn hinter dem letzten Glied ein „›“ steht, weil es Kinder hat.</summary>
    function TrailingSeparator: Boolean;
    /// <summary>Neue Schrift: Aufteilung verwerfen und neu zeichnen.</summary>
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
  protected
    procedure Resize; override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
    procedure AlignControls(AControl: TControl; var Rect: TRect); override;
  public
    /// <summary>Rechter Rand der Glieder: Client-Breite ohne sichtbare Kinder mit alRight.</summary>
    function ContentRight: Integer;
    /// <summary>Glieder setzen; gleiche Glieder zeichnen nicht neu. Die Auswahl springt aufs letzte Glied.</summary>
    procedure SetCrumbs(const ACrumbs: TAtlasCrumbs);
    /// <summary>Glied unter dem Punkt (Client); -1 = keins.</summary>
    function CrumbAt(AX, AY: Integer): Integer;
    /// <summary>Fläche des Glieds (Client); leer, wenn es wegen der Breite entfällt.</summary>
    function CrumbRect(AIndex: Integer): TRect;
    /// <summary>„›“ hinter dem Glied unter dem Punkt (Client), nur wenn das Glied Kinder hat; -1 = keins.</summary>
    function SeparatorAt(AX, AY: Integer): Integer;
    /// <summary>Fläche des „›“ hinter dem Glied; leer, wenn keins steht.</summary>
    function SeparatorRect(AIndex: Integer): TRect;
    /// <summary>Was am Fenster der Leiste unabhängig vom Mauspunkt nicht stimmt (kein Fenster, anderer Thread,
    /// anderes Elternfenster, gesperrt, ausgeblendet); '' = in Ordnung.</summary>
    function WindowProblem: string;
    /// <summary>Warum die Trefferprüfung von Windows (WindowFromPoint) am Bildschirmpunkt nicht bei der Leiste
    /// ankommt, in ihrer Reihenfolge: WindowProblem, Punkt außerhalb des Fensters oder der Client-Fläche des
    /// Elternfensters, außerhalb der Fensterregion, durchlässiges Fenster, WM_NCHITTEST liefert HTTRANSPARENT,
    /// ein Geschwisterfenster liegt darüber. '' = Windows gäbe die Maus an die Leiste.</summary>
    function HitProblem(const AScreenPoint: TPoint): string;
    /// <summary>Glieder des Pfads von außen nach innen, wie SetCrumbs sie gesetzt hat.</summary>
    property Crumbs: TAtlasCrumbs read FCrumbs;
    /// <summary>Ausgewähltes Glied für die Tastatur; -1 ohne Glieder, sonst nach SetCrumbs das letzte.</summary>
    property Selected: Integer read FSelected;
    /// <summary>Erstes sichtbares Glied (davor „…“; für Tests).</summary>
    [TestSeam]
    property FirstShown: Integer read GetFirstShown;
    /// <summary>Wird das Glied gezeigt (nicht vorn gekürzt und nicht nach Rang weggelassen)?</summary>
    function Shown(AIndex: Integer): Boolean;
    /// <summary>Gedämpfter Text, den die Leiste ohne Glieder zeigt; '' zeigt nichts.</summary>
    property EmptyText: string read FEmptyText write SetEmptyText;
  end;

  /// <summary>Hinweistexte und Rückrufe der Brotkrumenleiste.</summary>
  TAtlasCrumbBarSetup = record
    /// <summary>Hinweis über einem Glied bzw. über einem „›“ mit Kindern.</summary>
    CrumbHint: string;
    SeparatorHint: string;
    /// <summary>Hinweis zur Sichtbarkeitsmarke (#1765), Format mit Sichtbarkeit (%s) und Zeile (%d).</summary>
    MarkHint: string;
    /// <summary>Hinweis über dem Zähler der Überladungen (#1784), Format mit dem Namen (%s).</summary>
    OverloadHint: string;
    /// <summary>Hinweis je erfüllter Interface-Methode (#1785), Format mit Name (%s), Datei (%s) und Zeile (%d).
    /// </summary>
    InterfaceHint: string;
    /// <summary>Letzte Zeile des Hinweises über der Interface-Marke (Bedienung).</summary>
    InterfaceKeyHint: string;
    OnOpenMenu: TAtlasCrumbMenuEvent;
    OnOpenChildren: TAtlasCrumbMenuEvent;
    OnOpenOverloads: TAtlasCrumbMenuEvent;
    OnOpenInterfaces: TAtlasCrumbMenuEvent;
    OnJump: TAtlasCrumbJumpEvent;
    /// <summary>Rechtsklick-Menü am Glied (#1786); APoint ist die Stelle am Bildschirm.</summary>
    OnContextMenu: TAtlasCrumbMenuEvent;
    OnLeave: TProc;
    /// <summary>Hat das Glied eine Kennzahlen-Karte (#1787)? Ohne Ereignis keine Karte, nur der Hinweis.</summary>
    HasCard: TFunc<Integer, Boolean>;
    /// <summary>Karte zum Glied zeigen; APoint ist die linke untere Ecke des Glieds am Bildschirm.</summary>
    OnShowCard: TAtlasCrumbMenuEvent;
    OnHideCard: TProc;
  end;

  TAtlasBreadcrumbBar = class(TAtlasBreadcrumbLayout)
  private const
    /// <summary>Teil des „›“ hinter Glied i: cSeparatorPart + i.</summary>
    cSeparatorPart = $10000;
    /// <summary>Teil des Zählers der Überladungen (#1784) in Glied i: cCounterPart + i (unter cSeparatorPart).
    /// </summary>
    cCounterPart = $8000;
    /// <summary>Teil der Interface-Marke (#1785) in Glied i: cInterfacePart + i (unter cCounterPart).</summary>
    cInterfacePart = $4000;
  private
    /// <summary>Hinweistexte und Rückrufe aus der Komposition.</summary>
    FSetup: TAtlasCrumbBarSetup;
    FCardTimer: TTimer;
    /// <summary>Glied, dessen Karte nach der Verzögerung erscheint; -1 ohne.</summary>
    FCardCrumb: Integer;
    /// <summary>True, wenn der Teil APart ein Glied mit Kennzahlen-Karte ist (HasCard und OnShowCard gesetzt und
    /// HasCard liefert True).</summary>
    function CardAt(APart: Integer): Boolean;
    /// <summary>Zeigt nach der Hinweisverzögerung die Karte des Glieds, sofern die Maus noch darüber steht.</summary>
    procedure CardTimer(Sender: TObject);
    /// <summary>Zeichnet Glied AIndex: Hervorhebung unter der Maus bzw. mit Fokus, Kennzeichen, Name, Zähler der
    /// Überladungen und Interface-Marke.</summary>
    procedure DrawCrumb(AIndex: Integer);
    /// <summary>Fläche des Zählers der Überladungen im Glied (Client); leer ohne Zähler.</summary>
    function CounterRect(AIndex: Integer): TRect;
    /// <summary>Glied, dessen Zähler der Teil APart ist; -1 sonst.</summary>
    function CounterOf(APart: Integer): Integer;
    /// <summary>Fläche des Texts ATail im Glied (Client), vor dem nur noch AAfter steht; leer ohne ATail.</summary>
    function TailRect(AIndex: Integer; const ATail, AAfter: string): TRect;
    /// <summary>Fläche der Interface-Marke im Glied (Client, #1785); leer ohne Marke.</summary>
    function InterfaceRect(AIndex: Integer): TRect;
    /// <summary>Glied, dessen Interface-Marke der Teil APart ist; -1 sonst.</summary>
    function InterfaceOf(APart: Integer): Integer;
    /// <summary>Hinweis über der Interface-Marke des Glieds: je Interface-Methode eine Zeile, dann die Bedienung.
    /// </summary>
    function InterfaceHintOf(AIndex: Integer): string;
    /// <summary>Hervorhebung des Teils unter der Maus (Zähler, Interface-Marke).</summary>
    procedure DrawHotPart(const ARect: TRect);
    /// <summary>Auswahl zum nächsten gezeigten Glied in Richtung AStep (-1, 1).</summary>
    procedure MoveSelection(AStep: Integer);
    /// <summary>Kennzeichen des Glieds ab ALeft; liefert den linken Rand des Namens dahinter.</summary>
    function DrawBadge(const ACrumb: TAtlasCrumb; ALeft: Integer): Integer;
    /// <summary>Zeichnet AText (etwa „…“) gedämpft und zentriert ab ALeft über die ganze Höhe.</summary>
    procedure DrawSeparator(ALeft: Integer; const AText: string); overload;
    /// <summary>Zeichnet das „›“ hinter Glied AIndex, hervorgehoben, wenn die Maus darüber steht.</summary>
    procedure DrawSeparator(AIndex: Integer); overload;
    /// <summary>Glied mit Menü oder Sprungziel (Hand, Hervorhebung)?</summary>
    function Clickable(AIndex: Integer): Boolean;
    /// <summary>Verlangt Pfeiltasten und alle übrigen Tasten für die Auswahl in der Leiste.</summary>
    procedure WMGetDlgCode(var Message: TWMGetDlgCode); message WM_GETDLGCODE;
  protected
    function PartAt(X, Y: Integer): Integer; override;
    function PartHint(APart: Integer): string; override;
    function PartEnabled(APart: Integer): Boolean; override;
    procedure PartClicked(APart: Integer; AShift: TShiftState; X, Y: Integer); override;
    procedure ContextMenu(const APoint: TPoint; APart: Integer); override;
    function KeyboardMenuPoint: TPoint; override;
    procedure Paint; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure HotChanged; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Fokus und Auswahl aufs letzte Glied (Tastenkürzel).</summary>
    procedure FocusLast;
    /// <summary>Menü des Glieds öffnen, wenn es Geschwister hat.</summary>
    procedure OpenMenu(AIndex: Integer);
    /// <summary>Menü der Kinder des Glieds unter dessen „›“ öffnen, wenn es Kinder hat.</summary>
    procedure OpenChildren(AIndex: Integer);
    /// <summary>Menü der Überladungen des Glieds unter dessen Zähler öffnen, wenn es welche hat (#1784).</summary>
    procedure OpenOverloads(AIndex: Integer);
    /// <summary>Menü der erfüllten Interface-Methoden unter der Marke öffnen, wenn das Glied eine hat (#1785).
    /// </summary>
    procedure OpenInterfaces(AIndex: Integer);
    /// <summary>Zum Glied springen (OnJump), wenn es einen Knoten hat oder die Unit ist.</summary>
    procedure Jump(AIndex: Integer; ADeclaration: Boolean);
    /// <summary>Kennzahlen-Karte des Glieds zeigen (OnShowCard), wenn es eine hat (#1787).</summary>
    procedure ShowCard(AIndex: Integer);
    /// <summary>Karte schließen und die Verzögerung abbrechen.</summary>
    procedure HideCard;
    /// <summary>Hinweistexte und Rückrufe; als Ganzes setzen.</summary>
    property Setup: TAtlasCrumbBarSetup read FSetup write FSetup;
  end;

implementation

uses
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  System.Math,
  Vcl.Forms,
  Atlas.Plugin.Outline.Interfaces;

const
  cSeparator = '›';
  cEllipsis = '…';
  /// <summary>Maße in Pixeln bei 96 dpi: Rand der Leiste, Innenrand und Rundung eines Glieds, Abstände von Marke,
  /// „…“ und leerem Text, Höhe der hervorgehobenen Teilfläche.</summary>
  cEdge = 4;
  cCrumbPadding = 8;
  cCrumbInset = 4;
  cCornerRadius = 4;
  cHotInset = 3;
  cEllipsisPadding = 6;
  cEmptyTextLeft = 8;
  /// <summary>Marke vor dem Namen: Breite, Höhe, Abstand zum Namen, Schrifthöhe als Teil der Höhe.</summary>
  cBadgeWidth = 22;
  cBadgeHeight = 15;
  cBadgeGap = 4;
  cBadgeFontShare = 0.62;
  /// <summary>Gründe, warum die Leiste die Maus nicht bekommt; nur für das Protokoll, daher nicht übersetzt.
  /// </summary>
  cProblemNoWindow = 'Leiste hat kein Fenster';
  cProblemForeignThread = 'Fenster gehört einem anderen Thread';
  cProblemForeignParent = 'Fenster hängt an einem anderen Elternfenster';
  cProblemDisabled = 'Fenster ist gesperrt (Enabled %s)';
  cProblemHidden = 'Fenster ist ausgeblendet';
  cProblemOutsideWindow = 'Punkt (%d, %d) liegt außerhalb des Fensters (%d, %d, %d, %d)';
  cProblemInParentFrame = 'Punkt liegt im Rahmen des Elternfensters, nicht in seiner Client-Fläche';
  cProblemOutsideRegion = 'Punkt liegt außerhalb der Fensterregion (SetWindowRgn)';
  cProblemTransparent = 'Fenster hat WS_EX_TRANSPARENT';
  cProblemLayered = 'Fenster ist geschichtet (WS_EX_LAYERED)';
  cProblemHitTransparent = 'WM_NCHITTEST liefert HTTRANSPARENT';
  cProblemCovered = 'Geschwisterfenster liegt darüber (%s)';

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

/// <summary>Gleiche Sprungziele (Sichtbarkeitsabschnitte, #1759, mit Marke und Mitgliederzahl, #1768)?</summary>
function SamePlaces(const A, B: TArray<TAtlasCrumbPlace>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(A) = Length(B);
  mIndex := 0;
  while Result and (mIndex <= High(A)) do
  begin
    Result := (A[mIndex].Text = B[mIndex].Text) and (A[mIndex].Line = B[mIndex].Line) and
      (A[mIndex].Character = B[mIndex].Character) and (A[mIndex].Group = B[mIndex].Group) and
      (A[mIndex].Depth = B[mIndex].Depth) and (A[mIndex].Mark = B[mIndex].Mark) and
      (A[mIndex].Count = B[mIndex].Count);
    Inc(mIndex);
  end;
end;

/// <summary>Zähler der Überladungen (#1784) mit Leerzeichen davor, etwa „ (2/3)“; leer ohne.</summary>
function CounterText(const ACrumb: TAtlasCrumb): string;
begin
  Result := '';
  if (ACrumb.Overload >= 0) and (Length(ACrumb.Overloads) > 1) then
  begin
    Result := Format(' (%d/%d)', [ACrumb.Overload + 1, Length(ACrumb.Overloads)]);
  end;
end;

/// <summary>Interface-Marke (#1785) mit Leerzeichen davor, etwa „ [IKunde]“; leer ohne.</summary>
function InterfaceText(const ACrumb: TAtlasCrumb): string;
begin
  Result := TAtlasOutlineInterfaces.MarkText(ACrumb.Interfaces);
  if Result <> '' then
  begin
    Result := ' ' + Result;
  end;
end;

/// <summary>Angezeigter Text des Glieds: Sichtbarkeitsmarke (#1765), Name, Zähler der Überladungen (#1784) und
/// Interface-Marke (#1785).</summary>
function CrumbCaption(const ACrumb: TAtlasCrumb): string;
begin
  Result := ACrumb.Text + CounterText(ACrumb) + InterfaceText(ACrumb);
  if ACrumb.Mark <> '' then
  begin
    Result := ACrumb.Mark + ' ' + Result;
  end;
end;

/// <summary>Gleiche Interface-Methoden mit denselben Sprungzielen (#1785)?</summary>
function SameInterfaces(const A, B: TAtlasInterfaceTargets): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(A) = Length(B);
  mIndex := 0;
  while Result and (mIndex <= High(A)) do
  begin
    Result := (A[mIndex].Name = B[mIndex].Name) and (A[mIndex].UnitName = B[mIndex].UnitName) and
      (A[mIndex].FileName = B[mIndex].FileName) and (A[mIndex].Line = B[mIndex].Line) and
      (A[mIndex].Character = B[mIndex].Character);
    Inc(mIndex);
  end;
end;

function SameCrumbs(const A, B: TAtlasCrumbs): Boolean;
var
  mIndex, mSibling: Integer;
begin
  Result := Length(A) = Length(B);
  mIndex := 0;
  while Result and (mIndex <= High(A)) do
  begin
    Result := (A[mIndex].Text = B[mIndex].Text) and (A[mIndex].Node = B[mIndex].Node) and
      (A[mIndex].Badge.Kind = B[mIndex].Badge.Kind) and (A[mIndex].Badge.Code = B[mIndex].Badge.Code) and
      (A[mIndex].Current = B[mIndex].Current) and (Length(A[mIndex].Siblings) = Length(B[mIndex].Siblings)) and
      (Length(A[mIndex].Children) = Length(B[mIndex].Children)) and (A[mIndex].Implicit = B[mIndex].Implicit) and
      SamePlaces(A[mIndex].Places, B[mIndex].Places) and (A[mIndex].Mark = B[mIndex].Mark) and
      (A[mIndex].MarkVisibility = B[mIndex].MarkVisibility) and (A[mIndex].MarkLine = B[mIndex].MarkLine) and
      (A[mIndex].Drop = B[mIndex].Drop) and (A[mIndex].SectionType = B[mIndex].SectionType) and
      (A[mIndex].Overload = B[mIndex].Overload) and (Length(A[mIndex].Overloads) = Length(B[mIndex].Overloads)) and
      SameInterfaces(A[mIndex].Interfaces, B[mIndex].Interfaces);
    mSibling := 0;
    while Result and (mSibling <= High(A[mIndex].Siblings)) do
    begin
      Result := A[mIndex].Siblings[mSibling] = B[mIndex].Siblings[mSibling];
      Inc(mSibling);
    end;
    mSibling := 0;
    while Result and (mSibling <= High(A[mIndex].Children)) do
    begin
      Result := A[mIndex].Children[mSibling] = B[mIndex].Children[mSibling];
      Inc(mSibling);
    end;
    Inc(mIndex);
  end;
end;

{ TAtlasBreadcrumbBar }

constructor TAtlasBreadcrumbBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // csAcceptsControls: Kinder rechts (Editorleiste, #1101), mit WS_CLIPCHILDREN übermalt Paint sie nicht.
  ControlStyle := ControlStyle + [csAcceptsControls];
  FSelected := -1;
  FCardCrumb := -1;
  FCardTimer := TTimer.Create(Self);
  FCardTimer.Enabled := False;
  FCardTimer.OnTimer := CardTimer;
end;

{ TAtlasBreadcrumbLayout }

function TAtlasBreadcrumbLayout.GetFirstShown: Integer;
begin
  // Die Aufteilung entsteht erst beim Zeichnen; nach SetCrumbs oder Größenänderung hier nachholen.
  Layout;
  Result := FFirstShown;
end;

procedure TAtlasBreadcrumbLayout.SetEmptyText(const AValue: string);
begin
  if AValue = FEmptyText then
  begin
    Exit;
  end;
  FEmptyText := AValue;
  if Length(FCrumbs) = 0 then
  begin
    Invalidate;
  end;
end;

procedure TAtlasBreadcrumbLayout.Resize;
begin
  inherited Resize;
  FLaidOut := False;
  Invalidate;
end;

procedure TAtlasBreadcrumbLayout.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited ChangeScale(M, D, isDpiChange);
  FLaidOut := False;
end;

procedure TAtlasBreadcrumbLayout.AlignControls(AControl: TControl; var Rect: TRect);
begin
  inherited AlignControls(AControl, Rect);
  // Ein Kind rechts kam, ging oder änderte die Breite: Glieder neu verteilen.
  FLaidOut := False;
  Invalidate;
end;

function TAtlasBreadcrumbLayout.BadgeWidth: Integer;
begin
  Result := Scale(cBadgeWidth);
end;

function TAtlasBreadcrumbLayout.CrumbWidth(AIndex: Integer): Integer;
begin
  Canvas.Font := Font;
  if AIndex = High(FCrumbs) then
  begin
    Canvas.Font.Style := [fsBold];
  end;
  Result := Canvas.TextWidth(CrumbCaption(FCrumbs[AIndex])) + Scale(cCrumbPadding);
  if FCrumbs[AIndex].Badge.Code <> '' then
  begin
    Inc(Result, BadgeWidth + Scale(cBadgeGap));
  end;
  Canvas.Font := Font;
end;

function TAtlasBreadcrumbLayout.SeparatorWidth: Integer;
begin
  Canvas.Font := Font;
  Result := Canvas.TextWidth(cSeparator) + Scale(10);
end;

function TAtlasBreadcrumbLayout.EllipsisWidth: Integer;
begin
  Canvas.Font := Font;
  Result := Canvas.TextWidth(cEllipsis) + Scale(cEllipsisPadding);
end;

procedure TAtlasBreadcrumbLayout.Layout;
var
  mWidths: TArray<Integer>;
  mTotal, mAvailable, mRight_: Integer;
begin
  if FLaidOut or not HandleAllocated then
  begin
    Exit;
  end;
  FLaidOut := True;
  SetLength(FRects, Length(FCrumbs));
  SetLength(FSeparators, Length(FCrumbs));
  FDropped := nil;
  SetLength(FDropped, Length(FCrumbs));
  FFirstShown := 0;
  if Length(FCrumbs) = 0 then
  begin
    Exit;
  end;
  mTotal := TotalWidth(mWidths);
  mRight_ := ContentRight;
  mAvailable := mRight_ - 2 * Scale(cEdge);
  mTotal := DropByRank(mWidths, mTotal, mAvailable);
  // Vorn Glieder weglassen, bis der Rest samt „…“ passt; das letzte bleibt.
  while (mTotal > mAvailable) and (FFirstShown < High(FCrumbs)) do
  begin
    if not FDropped[FFirstShown] then
    begin
      Dec(mTotal, mWidths[FFirstShown] + SeparatorWidth);
    end;
    if FFirstShown = 0 then
    begin
      Inc(mTotal, EllipsisWidth + SeparatorWidth);
    end;
    Inc(FFirstShown);
  end;
  PlaceCrumbs(mWidths, mRight_);
  if not Shown(FSelected) then
  begin
    FSelected := High(FCrumbs);
  end;
end;

function TAtlasBreadcrumbLayout.TotalWidth(out AWidths: TArray<Integer>): Integer;
var
  mIndex: Integer;
begin
  SetLength(AWidths, Length(FCrumbs));
  Result := 0;
  for mIndex := 0 to High(FCrumbs) do
  begin
    AWidths[mIndex] := CrumbWidth(mIndex);
    Inc(Result, AWidths[mIndex]);
  end;
  Inc(Result, High(FCrumbs) * SeparatorWidth);
  if TrailingSeparator then
  begin
    Inc(Result, SeparatorWidth);
  end;
end;

procedure TAtlasBreadcrumbLayout.PlaceCrumbs(const AWidths: TArray<Integer>; ARight: Integer);
var
  mIndex, mLeft_: Integer;
begin
  mLeft_ := Scale(cEdge);
  if FFirstShown > 0 then
  begin
    Inc(mLeft_, EllipsisWidth + SeparatorWidth);
  end;
  for mIndex := 0 to High(FCrumbs) do
  begin
    FRects[mIndex] := TRect.Empty;
    FSeparators[mIndex] := TRect.Empty;
    if not Shown(mIndex) then
    begin
      Continue;
    end;
    FRects[mIndex] := Rect(mLeft_, 0, Min(mLeft_ + AWidths[mIndex], ARight), ClientHeight);
    mLeft_ := mLeft_ + AWidths[mIndex];
    if (mIndex < High(FCrumbs)) or TrailingSeparator then
    begin
      FSeparators[mIndex] := Rect(mLeft_, 0, Min(mLeft_ + SeparatorWidth, ARight), ClientHeight);
    end;
    mLeft_ := mLeft_ + SeparatorWidth;
  end;
end;

function TAtlasBreadcrumbLayout.DropByRank(const AWidths: TArray<Integer>; AWidth, AAvailable: Integer): Integer;
var
  mRank, mIndex: Integer;
begin
  Result := AWidth;
  for mRank := 2 downto 1 do
  begin
    // Das letzte Glied bleibt immer.
    for mIndex := 0 to High(FCrumbs) - 1 do
    begin
      if Result <= AAvailable then
      begin
        Exit;
      end;
      if FCrumbs[mIndex].Drop = mRank then
      begin
        FDropped[mIndex] := True;
        Dec(Result, AWidths[mIndex] + SeparatorWidth);
      end;
    end;
  end;
end;

function TAtlasBreadcrumbLayout.TrailingSeparator: Boolean;
begin
  Result := (Length(FCrumbs) > 0) and (Length(FCrumbs[High(FCrumbs)].Children) > 0);
end;

procedure TAtlasBreadcrumbLayout.CMFontChanged(var Message: TMessage);
begin
  inherited;
  FLaidOut := False;
  Invalidate;
end;

function TAtlasBreadcrumbLayout.ContentRight: Integer;
var
  mIndex: Integer;
  mChild: TControl;
begin
  Result := ClientWidth;
  for mIndex := 0 to ControlCount - 1 do
  begin
    mChild := Controls[mIndex];
    if mChild.Visible and (mChild.Align = alRight) then
    begin
      Result := Min(Result, mChild.Left);
    end;
  end;
  Result := Max(0, Result);
end;

procedure TAtlasBreadcrumbLayout.SetCrumbs(const ACrumbs: TAtlasCrumbs);
begin
  if SameCrumbs(ACrumbs, FCrumbs) then
  begin
    Exit;
  end;
  FCrumbs := ACrumbs;
  FSelected := High(FCrumbs);
  SetHot(cPartNone);
  FLaidOut := False;
  Invalidate;
end;

function TAtlasBreadcrumbLayout.CrumbAt(AX, AY: Integer): Integer;
var
  mIndex: Integer;
begin
  Layout;
  if (AY >= 0) and (AY < ClientHeight) then
  begin
    for mIndex := FFirstShown to High(FRects) do
    begin
      if not FRects[mIndex].IsEmpty and (AX >= FRects[mIndex].Left) and (AX < FRects[mIndex].Right) then
      begin
        Exit(mIndex);
      end;
    end;
  end;
  Result := -1;
end;

function TAtlasBreadcrumbLayout.CrumbRect(AIndex: Integer): TRect;
begin
  Layout;
  if (AIndex < 0) or (AIndex > High(FRects)) then
  begin
    Exit(TRect.Empty);
  end;
  Result := FRects[AIndex];
end;

function TAtlasBreadcrumbLayout.SeparatorAt(AX, AY: Integer): Integer;
var
  mIndex: Integer;
begin
  Layout;
  if (AY >= 0) and (AY < ClientHeight) then
  begin
    for mIndex := FFirstShown to High(FSeparators) do
    begin
      if not FSeparators[mIndex].IsEmpty and (AX >= FSeparators[mIndex].Left) and (AX < FSeparators[mIndex].Right) and
        (Length(FCrumbs[mIndex].Children) > 0) then
      begin
        Exit(mIndex);
      end;
    end;
  end;
  Result := -1;
end;

function TAtlasBreadcrumbLayout.SeparatorRect(AIndex: Integer): TRect;
begin
  Layout;
  if (AIndex < 0) or (AIndex > High(FSeparators)) then
  begin
    Exit(TRect.Empty);
  end;
  Result := FSeparators[AIndex];
end;

function TAtlasBreadcrumbLayout.WindowProblem: string;
begin
  Result := '';
  if not HandleAllocated then
  begin
    Result := cProblemNoWindow;
  end
  else if GetWindowThreadProcessId(Handle, nil) <> MainThreadID then
  begin
    Result := cProblemForeignThread;
  end
  else if (Parent = nil) or not Parent.HandleAllocated or (GetParent(Handle) <> Parent.Handle) then
  begin
    Result := cProblemForeignParent;
  end
  else if not IsWindowEnabled(Handle) then
  begin
    Result := Format(cProblemDisabled, [BoolToStr(Enabled, True)]);
  end
  else if GetWindowLongPtr(Handle, GWL_STYLE) and WS_VISIBLE = 0 then
  begin
    Result := cProblemHidden;
  end;
end;

function TAtlasBreadcrumbBar.PartAt(X, Y: Integer): Integer;
var
  mIndex: Integer;
  mCounter: TRect;
begin
  mIndex := SeparatorAt(X, Y);
  if mIndex >= 0 then
  begin
    Exit(cSeparatorPart + mIndex);
  end;
  Result := CrumbAt(X, Y);
  if Result < 0 then
  begin
    Exit(cPartNone);
  end;
  mCounter := InterfaceRect(Result);
  if not mCounter.IsEmpty and (X >= mCounter.Left) and Assigned(FSetup.OnOpenInterfaces) then
  begin
    Exit(cInterfacePart + Result);
  end;
  mCounter := CounterRect(Result);
  if not mCounter.IsEmpty and (X >= mCounter.Left) and (X < mCounter.Right) and Assigned(FSetup.OnOpenOverloads) then
  begin
    Result := cCounterPart + Result;
  end;
end;

function TAtlasBreadcrumbBar.PartEnabled(APart: Integer): Boolean;
begin
  Result := (APart >= cSeparatorPart) or (CounterOf(APart) >= 0) or (InterfaceOf(APart) >= 0) or Clickable(APart);
end;

procedure TAtlasBreadcrumbBar.PartClicked(APart: Integer; AShift: TShiftState; X, Y: Integer);
var
  mIndex: Integer;
begin
  // Erst beim Loslassen (Vorfahr): Beim Drücken holt die IDE den Fokus zurück in den Editor, das Menü ginge sofort
  // wieder zu.
  HideCard;
  if APart >= cSeparatorPart then
  begin
    OpenChildren(APart - cSeparatorPart);
    Exit;
  end;
  if CounterOf(APart) >= 0 then
  begin
    FSelected := CounterOf(APart);
    Invalidate;
    OpenOverloads(FSelected);
    Exit;
  end;
  if InterfaceOf(APart) >= 0 then
  begin
    FSelected := InterfaceOf(APart);
    Invalidate;
    OpenInterfaces(FSelected);
    Exit;
  end;
  mIndex := APart;
  if mIndex < 0 then
  begin
    Exit;
  end;
  FSelected := mIndex;
  Invalidate;
  // Ohne Geschwister gibt es kein Menü; dann springt auch der einfache Klick.
  if (ssCtrl in AShift) or not TAtlasBreadcrumbs.HasMenu(FCrumbs[mIndex]) then
  begin
    Jump(mIndex, ssShift in AShift);
  end
  else
  begin
    OpenMenu(mIndex);
  end;
end;

procedure TAtlasBreadcrumbBar.ContextMenu(const APoint: TPoint; APart: Integer);
begin
  // Auf dem „›“ gilt das Glied davor, auf Zähler und Interface-Marke das Glied selbst.
  if APart >= cSeparatorPart then
  begin
    APart := APart - cSeparatorPart;
  end
  else if CounterOf(APart) >= 0 then
  begin
    APart := CounterOf(APart);
  end
  else if InterfaceOf(APart) >= 0 then
  begin
    APart := InterfaceOf(APart);
  end;
  if (APart < 0) or (APart > High(FCrumbs)) or not Assigned(FSetup.OnContextMenu) then
  begin
    Exit;
  end;
  FSetup.OnContextMenu(APart, ClientToScreen(APoint));
end;

function TAtlasBreadcrumbBar.KeyboardMenuPoint: TPoint;
var
  mArea: TRect;
begin
  Result := inherited KeyboardMenuPoint;
  if (FSelected >= 0) and (FSelected <= High(FCrumbs)) then
  begin
    mArea := CrumbRect(FSelected);
    if not mArea.IsEmpty then
    begin
      Result := Point(mArea.Left, ClientHeight);
    end;
  end;
end;

procedure TAtlasBreadcrumbBar.Paint;
var
  mIndex: Integer;
  mPart: TRect;
begin
  Layout;
  PaintChrome(False);
  if Length(FCrumbs) = 0 then
  begin
    Canvas.Font := Font;
    Canvas.Font.Color := ToColor(Colors.Muted);
    Canvas.Brush.Style := bsClear;
    mPart := Rect(Scale(cEmptyTextLeft), 0, ContentRight - Scale(cEdge), ClientHeight);
    DrawText(Canvas.Handle, PChar(FEmptyText), -1, mPart, DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or
      DT_END_ELLIPSIS);
    Exit;
  end;
  if FFirstShown > 0 then
  begin
    DrawSeparator(Scale(2), cEllipsis);
    DrawSeparator(Scale(cEdge) + EllipsisWidth, cSeparator);
  end;
  for mIndex := FFirstShown to High(FCrumbs) do
  begin
    if not Shown(mIndex) then
    begin
      Continue;
    end;
    DrawCrumb(mIndex);
    if not FSeparators[mIndex].IsEmpty then
    begin
      DrawSeparator(mIndex);
    end;
  end;
end;

procedure TAtlasBreadcrumbBar.DoEnter;
begin
  inherited DoEnter;
  Invalidate;
end;

procedure TAtlasBreadcrumbBar.DoExit;
begin
  inherited DoExit;
  HideCard;
  Invalidate;
end;

procedure TAtlasBreadcrumbBar.HotChanged;
begin
  inherited HotChanged;
  HideCard;
  if CardAt(Hot) then
  begin
    FCardCrumb := Hot;
    FCardTimer.Interval := Max(1, Application.HintPause);
    FCardTimer.Enabled := True;
  end;
end;

function TAtlasBreadcrumbBar.CardAt(APart: Integer): Boolean;
begin
  Result := (APart >= 0) and (APart <= High(FCrumbs)) and Assigned(FSetup.HasCard) and Assigned(FSetup.OnShowCard) and
    FSetup.HasCard(APart);
end;

procedure TAtlasBreadcrumbBar.CardTimer(Sender: TObject);
begin
  FCardTimer.Enabled := False;
  if (FCardCrumb >= 0) and (FCardCrumb = Hot) then
  begin
    ShowCard(FCardCrumb);
  end;
end;

procedure TAtlasBreadcrumbBar.DrawCrumb(AIndex: Integer);
var
  mCrumb: TAtlasCrumb;
  mArea, mPart: TRect;
  mLeft_, mRadius: Integer;
begin
  mCrumb := FCrumbs[AIndex];
  mArea := FRects[AIndex];
  Canvas.Brush.Style := bsSolid;
  if ((Hot = AIndex) and Clickable(AIndex)) or ((AIndex = FSelected) and Focused) then
  begin
    Canvas.Brush.Color := ToColor(Colors.Selection);
    Canvas.Pen.Color := ToColor(Colors.Selection);
    if Focused and (AIndex = FSelected) then
    begin
      Canvas.Pen.Color := ToColor(Colors.Accent);
    end;
    mRadius := Scale(cCornerRadius);
    Canvas.RoundRect(mArea.Left, mArea.Top + Scale(2), mArea.Right, mArea.Bottom - Scale(2), mRadius, mRadius);
  end;
  mLeft_ := DrawBadge(mCrumb, mArea.Left + Scale(cCrumbInset));
  Canvas.Font := Font;
  Canvas.Brush.Style := bsClear;
  if AIndex = High(FCrumbs) then
  begin
    Canvas.Font.Style := [fsBold];
    Canvas.Font.Color := ToColor(Colors.Text);
  end
  else
  begin
    Canvas.Font.Color := ToColor(Colors.Muted);
  end;
  // Implizite Sichtbarkeit (#1759) steht nicht im Quelltext: kursiv.
  if mCrumb.Implicit then
  begin
    Canvas.Font.Style := Canvas.Font.Style + [fsItalic];
  end;
  // Zähler der Überladungen (#1784) bzw. Interface-Marke (#1785) unter der Maus: eigene Hervorhebung.
  if Hot = cCounterPart + AIndex then
  begin
    DrawHotPart(CounterRect(AIndex));
  end
  else if Hot = cInterfacePart + AIndex then
  begin
    DrawHotPart(InterfaceRect(AIndex));
  end;
  mPart := Rect(mLeft_, 0, mArea.Right - Scale(2), ClientHeight);
  DrawText(Canvas.Handle, PChar(CrumbCaption(mCrumb)), -1, mPart,
    DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
  Canvas.Font := Font;
end;

function TAtlasBreadcrumbBar.CounterRect(AIndex: Integer): TRect;
begin
  Result := TailRect(AIndex, CounterText(FCrumbs[AIndex]), InterfaceText(FCrumbs[AIndex]));
end;

function TAtlasBreadcrumbBar.CounterOf(APart: Integer): Integer;
begin
  Result := -1;
  if (APart >= cCounterPart) and (APart < cSeparatorPart) and (APart - cCounterPart <= High(FCrumbs)) then
  begin
    Result := APart - cCounterPart;
  end;
end;

/// <summary>Sichtbarkeitsmarke (#1765) vor AHint: Sichtbarkeit und Zeile der Deklaration (1-basiert) nach
/// AFormat; AHint unverändert ohne Marke oder Format.</summary>
function WithMark(const AHint: string; const ACrumb: TAtlasCrumb; const AFormat: string): string;
var
  mMark: string;
begin
  Result := AHint;
  if (ACrumb.Mark = '') or (AFormat = '') then
  begin
    Exit;
  end;
  mMark := Format(AFormat, [ACrumb.MarkVisibility, ACrumb.MarkLine + 1]);
  if Result = '' then
  begin
    Result := mMark;
  end
  else
  begin
    Result := mMark + sLineBreak + Result;
  end;
end;

function TAtlasBreadcrumbBar.PartHint(APart: Integer): string;
begin
  // Hinweis je Teil: Glied (Menü, Strg+Klick), Zähler der Überladungen oder „›“ (Kinder). Die Kennzahlen-Karte
  // ersetzt den Hinweis des Glieds (#1787).
  Result := '';
  if APart >= cSeparatorPart then
  begin
    Result := FSetup.SeparatorHint;
  end
  else if CounterOf(APart) >= 0 then
  begin
    if FSetup.OverloadHint <> '' then
    begin
      Result := Format(FSetup.OverloadHint, [FCrumbs[CounterOf(APart)].Text]);
    end;
  end
  else if InterfaceOf(APart) >= 0 then
  begin
    Result := InterfaceHintOf(InterfaceOf(APart));
  end
  else if not CardAt(APart) then
  begin
    if Clickable(APart) then
    begin
      Result := FSetup.CrumbHint;
    end;
    if (APart >= 0) and (APart <= High(FCrumbs)) then
    begin
      Result := WithMark(Result, FCrumbs[APart], FSetup.MarkHint);
    end;
  end;
end;

function TAtlasBreadcrumbBar.TailRect(AIndex: Integer; const ATail, AAfter: string): TRect;
var
  mArea: TRect;
  mEnd: Integer;
begin
  mArea := CrumbRect(AIndex);
  if mArea.IsEmpty or (ATail = '') then
  begin
    Exit(TRect.Empty);
  end;
  Canvas.Font := Font;
  if AIndex = High(FCrumbs) then
  begin
    Canvas.Font.Style := [fsBold];
  end;
  // Rechts im Glied, vor AAfter (Breite ohne das führende Leerzeichen, dazu Rand).
  mEnd := mArea.Right - Scale(cCrumbInset);
  if AAfter <> '' then
  begin
    mEnd := mEnd - Canvas.TextWidth(AAfter);
  end;
  Result := Rect(mEnd - Canvas.TextWidth(Trim(ATail)) - Scale(cCrumbInset), mArea.Top, mEnd + Scale(2), mArea.Bottom);
  Canvas.Font := Font;
end;

function TAtlasBreadcrumbBar.InterfaceRect(AIndex: Integer): TRect;
begin
  Result := TailRect(AIndex, InterfaceText(FCrumbs[AIndex]), '');
end;

function TAtlasBreadcrumbBar.InterfaceOf(APart: Integer): Integer;
begin
  Result := -1;
  if (APart >= cInterfacePart) and (APart < cCounterPart) and (APart - cInterfacePart <= High(FCrumbs)) then
  begin
    Result := APart - cInterfacePart;
  end;
end;

function TAtlasBreadcrumbBar.InterfaceHintOf(AIndex: Integer): string;
var
  mTarget: TAtlasInterfaceTarget;
begin
  // Je Interface-Methode eine Zeile, darunter die Bedienung.
  Result := '';
  if FSetup.InterfaceHint = '' then
  begin
    Exit;
  end;
  for mTarget in FCrumbs[AIndex].Interfaces do
  begin
    if Result <> '' then
    begin
      Result := Result + sLineBreak;
    end;
    Result := Result + Format(FSetup.InterfaceHint,
      [mTarget.Name, ExtractFileName(mTarget.FileName), mTarget.Line + 1]);
  end;
  if FSetup.InterfaceKeyHint <> '' then
  begin
    Result := Result + sLineBreak + FSetup.InterfaceKeyHint;
  end;
end;

procedure TAtlasBreadcrumbBar.DrawHotPart(const ARect: TRect);
begin
  if ARect.IsEmpty then
  begin
    Exit;
  end;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Selection);
  Canvas.Pen.Color := ToColor(Colors.Accent);
  Canvas.RoundRect(ARect.Left, ARect.Top + Scale(cHotInset), ARect.Right, ARect.Bottom - Scale(cHotInset),
    Scale(cCornerRadius), Scale(cCornerRadius));
  Canvas.Brush.Style := bsClear;
end;

procedure TAtlasBreadcrumbBar.MoveSelection(AStep: Integer);
var
  mIndex: Integer;
begin
  mIndex := FSelected + AStep;
  while (mIndex >= 0) and (mIndex <= High(FCrumbs)) and not Shown(mIndex) do
  begin
    Inc(mIndex, AStep);
  end;
  if (mIndex >= 0) and (mIndex <= High(FCrumbs)) then
  begin
    FSelected := mIndex;
    Invalidate;
  end;
end;

function TAtlasBreadcrumbBar.DrawBadge(const ACrumb: TAtlasCrumb; ALeft: Integer): Integer;
var
  mBox: TRect;
  mBoxHeight, mRadius: Integer;
begin
  Result := ALeft;
  if ACrumb.Badge.Code = '' then
  begin
    Exit;
  end;
  mBoxHeight := Scale(cBadgeHeight);
  mBox := Rect(ALeft, (ClientHeight - mBoxHeight) div 2, ALeft + BadgeWidth, (ClientHeight - mBoxHeight) div 2 +
    mBoxHeight);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Badges[ACrumb.Badge.Kind].Background);
  Canvas.Pen.Color := Canvas.Brush.Color;
  mRadius := Scale(cCornerRadius);
  Canvas.RoundRect(mBox.Left, mBox.Top, mBox.Right, mBox.Bottom, mRadius, mRadius);
  Canvas.Font := Font;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Height := -Round(mBox.Height * cBadgeFontShare);
  Canvas.Font.Color := ToColor(Colors.Badges[ACrumb.Badge.Kind].Text);
  Canvas.Brush.Style := bsClear;
  DrawText(Canvas.Handle, PChar(ACrumb.Badge.Code), -1, mBox, DT_CENTER or DT_VCENTER or DT_SINGLELINE or
    DT_NOPREFIX);
  Result := mBox.Right + Scale(cBadgeGap);
end;

procedure TAtlasBreadcrumbBar.DrawSeparator(ALeft: Integer; const AText: string);
var
  mPart: TRect;
begin
  Canvas.Font := Font;
  Canvas.Font.Color := ToColor(Colors.Muted);
  Canvas.Brush.Style := bsClear;
  mPart := Rect(ALeft, 0, ALeft + Canvas.TextWidth(AText) + Scale(10), ClientHeight);
  DrawText(Canvas.Handle, PChar(AText), -1, mPart, DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
end;

procedure TAtlasBreadcrumbBar.DrawSeparator(AIndex: Integer);
var
  mArea: TRect;
  mRadius: Integer;
begin
  mArea := FSeparators[AIndex];
  if Hot = cSeparatorPart + AIndex then
  begin
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := ToColor(Colors.Selection);
    Canvas.Pen.Color := ToColor(Colors.Selection);
    mRadius := Scale(cCornerRadius);
    Canvas.RoundRect(mArea.Left + Scale(1), mArea.Top + Scale(2), mArea.Right - Scale(1), mArea.Bottom - Scale(2),
      mRadius,
      mRadius);
  end;
  DrawSeparator(mArea.Left, cSeparator);
end;

/// <summary>↓ oder Enter auf dem gewählten Glied: Strg+↓ Kinder, Strg+Enter springen (mit Umschalt zur
/// Deklaration), Umschalt+↓ Überladungen (#1784), Alt+↓ erfüllte Interface-Methoden (#1785), sonst das Menü.
/// </summary>
procedure OpenByKey(ABar: TAtlasBreadcrumbBar; AKey: Word; AShift: TShiftState);
begin
  if (ssCtrl in AShift) and (AKey = VK_DOWN) then
  begin
    ABar.OpenChildren(ABar.Selected);
  end
  else if ssCtrl in AShift then
  begin
    ABar.Jump(ABar.Selected, ssShift in AShift);
  end
  else if (ssShift in AShift) and (AKey = VK_DOWN) then
  begin
    ABar.OpenOverloads(ABar.Selected);
  end
  else if (ssAlt in AShift) and (AKey = VK_DOWN) then
  begin
    ABar.OpenInterfaces(ABar.Selected);
  end
  else
  begin
    ABar.OpenMenu(ABar.Selected);
  end;
end;

procedure TAtlasBreadcrumbBar.KeyDown(var Key: Word; Shift: TShiftState);
var
  mHandled: Boolean;
begin
  inherited KeyDown(Key, Shift);
  // Strg+I: Kennzahlen-Karte des gewählten Glieds (#1787); jede andere Taste schließt sie.
  if (Key = Ord('I')) and (Shift * [ssCtrl, ssShift, ssAlt] = [ssCtrl]) then
  begin
    ShowCard(FSelected);
    Key := 0;
    Exit;
  end;
  HideCard;
  mHandled := True;
  case Key of
    VK_LEFT:
      MoveSelection(-1);
    VK_RIGHT:
      MoveSelection(1);
    VK_HOME:
      begin
        FSelected := -1;
        MoveSelection(1);
      end;
    VK_END:
      begin
        FSelected := High(FCrumbs);
        Invalidate;
      end;
    VK_DOWN, VK_RETURN:
      OpenByKey(Self, Key, Shift);
    VK_ESCAPE:
      if Assigned(FSetup.OnLeave) then
      begin
        FSetup.OnLeave();
      end;
    // Menütaste und Umschalt+F10 (#1786): Menü des gewählten Glieds.
    VK_APPS:
      ContextMenu(KeyboardMenuPoint, FSelected);
    VK_F10:
      begin
        mHandled := ssShift in Shift;
        if mHandled then
        begin
          ContextMenu(KeyboardMenuPoint, FSelected);
        end;
      end;
  else
    mHandled := False;
  end;
  if mHandled then
  begin
    Key := 0;
  end;
end;

function TAtlasBreadcrumbBar.Clickable(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FCrumbs)) and
    (TAtlasBreadcrumbs.HasMenu(FCrumbs[AIndex]) or (FCrumbs[AIndex].Node >= 0));
end;

procedure TAtlasBreadcrumbBar.WMGetDlgCode(var Message: TWMGetDlgCode);
begin
  inherited;
  Message.Result := Message.Result or DLGC_WANTARROWS or DLGC_WANTALLKEYS;
end;

/// <summary>Klasse und, wenn es ein VCL-Steuerelement ist, dessen Name.</summary>
function WindowLabel(AWindow: HWND): string;
var
  mWindowClass: array[0..255] of Char;
  mControl: TWinControl;
begin
  mWindowClass[0] := #0;
  GetClassName(AWindow, mWindowClass, Length(mWindowClass));
  Result := string(mWindowClass);
  mControl := FindControl(AWindow);
  if mControl <> nil then
  begin
    Result := Result + ' ' + mControl.Name;
  end;
end;

function TAtlasBreadcrumbLayout.Shown(AIndex: Integer): Boolean;
begin
  // Erst anordnen wie CrumbRect: Nach neuer Breite oder neuen Gliedern gälte sonst die alte Auswahl.
  Layout;
  Result := (AIndex >= FFirstShown) and (AIndex <= High(FCrumbs)) and
    ((AIndex > High(FDropped)) or not FDropped[AIndex]);
end;

/// <summary>Liegt der Bildschirmpunkt außerhalb des Fensters von AControl, außerhalb der Client-Fläche seines
/// Elternfensters oder außerhalb seiner Fensterregion? '' = nein.</summary>
function PlaceProblem(AControl: TWinControl; const AScreenPoint: TPoint): string;
var
  mBounds: TRect;
  mRegion: HRGN;
begin
  Result := '';
  GetWindowRect(AControl.Handle, mBounds);
  if not PtInRect(mBounds, AScreenPoint) then
  begin
    Exit(Format(cProblemOutsideWindow, [AScreenPoint.X,
      AScreenPoint.Y, mBounds.Left, mBounds.Top, mBounds.Right, mBounds.Bottom]));
  end;
  // Kinder trifft Windows nur in der Client-Fläche des Elternfensters; im Rahmen bekommt es das Elternfenster.
  if not PtInRect(AControl.Parent.ClientRect, AControl.Parent.ScreenToClient(AScreenPoint)) then
  begin
    Exit(cProblemInParentFrame);
  end;
  mRegion := CreateRectRgn(0, 0, 0, 0);
  try
    // Die Region ist relativ zur linken oberen Ecke des Fensters; ERROR = keine Region gesetzt.
    if (GetWindowRgn(AControl.Handle, mRegion) <> ERROR) and
      not PtInRegion(mRegion, AScreenPoint.X - mBounds.Left, AScreenPoint.Y - mBounds.Top) then
    begin
      Result := cProblemOutsideRegion;
    end;
  finally
    DeleteObject(mRegion);
  end;
end;

/// <summary>Lässt das Fenster von AControl die Maus durch (Stil, WM_NCHITTEST)? '' = nein.</summary>
function PassThroughProblem(AControl: TWinControl; const AScreenPoint: TPoint): string;
var
  mExStyle: NativeInt;
  mHitTest: LRESULT;
begin
  Result := '';
  mExStyle := GetWindowLongPtr(AControl.Handle, GWL_EXSTYLE);
  if mExStyle and WS_EX_TRANSPARENT <> 0 then
  begin
    Exit(cProblemTransparent);
  end;
  if mExStyle and WS_EX_LAYERED <> 0 then
  begin
    Exit(cProblemLayered);
  end;
  // Über die ganze Fensterprozedur, also auch über Unterklassen und Stil-Hooks der IDE.
  mHitTest := SendMessage(AControl.Handle, WM_NCHITTEST, 0, MakeLParam(Word(AScreenPoint.X), Word(AScreenPoint.Y)));
  if Integer(mHitTest) = HTTRANSPARENT then
  begin
    Result := cProblemHitTransparent;
  end;
end;

/// <summary>Liegt ein Geschwisterfenster über AControl? '' = nein.</summary>
function CoverProblem(AControl: TWinControl; const AScreenPoint: TPoint): string;
var
  mTopmost: HWND;
begin
  Result := '';
  mTopmost := ChildWindowFromPointEx(AControl.Parent.Handle, AControl.Parent.ScreenToClient(AScreenPoint),
    CWP_SKIPINVISIBLE);
  if (mTopmost <> 0) and (mTopmost <> AControl.Handle) and (mTopmost <> AControl.Parent.Handle) then
  begin
    Result := Format(cProblemCovered, [WindowLabel(mTopmost)]);
  end;
end;

function TAtlasBreadcrumbLayout.HitProblem(const AScreenPoint: TPoint): string;
begin
  Result := WindowProblem;
  if Result = '' then
  begin
    Result := PlaceProblem(Self, AScreenPoint);
  end;
  if Result = '' then
  begin
    Result := PassThroughProblem(Self, AScreenPoint);
  end;
  if Result = '' then
  begin
    Result := CoverProblem(Self, AScreenPoint);
  end;
end;

procedure TAtlasBreadcrumbBar.FocusLast;
begin
  FSelected := High(FCrumbs);
  if CanFocus then
  begin
    SetFocus;
  end;
  Invalidate;
end;

procedure TAtlasBreadcrumbBar.OpenMenu(AIndex: Integer);
var
  mArea: TRect;
begin
  if (AIndex < 0) or (AIndex > High(FCrumbs)) or not TAtlasBreadcrumbs.HasMenu(FCrumbs[AIndex]) or
    not Assigned(FSetup.OnOpenMenu) then
  begin
    Exit;
  end;
  mArea := CrumbRect(AIndex);
  FSetup.OnOpenMenu(AIndex, ClientToScreen(Point(mArea.Left, ClientHeight)));
end;

procedure TAtlasBreadcrumbBar.OpenChildren(AIndex: Integer);
var
  mArea: TRect;
begin
  if (AIndex < 0) or (AIndex > High(FCrumbs)) or (Length(FCrumbs[AIndex].Children) = 0) or
    not Assigned(FSetup.OnOpenChildren) then
  begin
    Exit;
  end;
  mArea := SeparatorRect(AIndex);
  // Ohne „›“ (letztes Glied ohne Platz) unter dem Glied selbst.
  if mArea.IsEmpty then
  begin
    mArea := CrumbRect(AIndex);
  end;
  FSetup.OnOpenChildren(AIndex, ClientToScreen(Point(mArea.Left, ClientHeight)));
end;

procedure TAtlasBreadcrumbBar.OpenOverloads(AIndex: Integer);
var
  mArea: TRect;
begin
  if (AIndex < 0) or (AIndex > High(FCrumbs)) or (CounterText(FCrumbs[AIndex]) = '') or
    not Assigned(FSetup.OnOpenOverloads) then
  begin
    Exit;
  end;
  mArea := CounterRect(AIndex);
  if mArea.IsEmpty then
  begin
    mArea := CrumbRect(AIndex);
  end;
  FSetup.OnOpenOverloads(AIndex, ClientToScreen(Point(mArea.Left, ClientHeight)));
end;

procedure TAtlasBreadcrumbBar.OpenInterfaces(AIndex: Integer);
var
  mArea: TRect;
begin
  if (AIndex < 0) or (AIndex > High(FCrumbs)) or (Length(FCrumbs[AIndex].Interfaces) = 0) or
    not Assigned(FSetup.OnOpenInterfaces) then
  begin
    Exit;
  end;
  mArea := InterfaceRect(AIndex);
  if mArea.IsEmpty then
  begin
    mArea := CrumbRect(AIndex);
  end;
  FSetup.OnOpenInterfaces(AIndex, ClientToScreen(Point(mArea.Left, ClientHeight)));
end;

procedure TAtlasBreadcrumbBar.Jump(AIndex: Integer; ADeclaration: Boolean);
begin
  if (AIndex < 0) or (AIndex > High(FCrumbs)) or not Assigned(FSetup.OnJump) then
  begin
    Exit;
  end;
  if (FCrumbs[AIndex].Node < 0) and (FCrumbs[AIndex].Badge.Kind <> TAtlasBadgeKind.Unit_) then
  begin
    Exit;
  end;
  FSetup.OnJump(AIndex, ADeclaration);
end;

procedure TAtlasBreadcrumbBar.ShowCard(AIndex: Integer);
var
  mArea: TRect;
begin
  FCardTimer.Enabled := False;
  if not CardAt(AIndex) or not Assigned(FSetup.OnShowCard) then
  begin
    Exit;
  end;
  mArea := CrumbRect(AIndex);
  if mArea.IsEmpty then
  begin
    Exit;
  end;
  Application.CancelHint;
  FSetup.OnShowCard(AIndex, ClientToScreen(Point(mArea.Left, ClientHeight)));
end;

procedure TAtlasBreadcrumbBar.HideCard;
begin
  FCardTimer.Enabled := False;
  FCardCrumb := -1;
  if Assigned(FSetup.OnHideCard) then
  begin
    FSetup.OnHideCard();
  end;
end;

end.
