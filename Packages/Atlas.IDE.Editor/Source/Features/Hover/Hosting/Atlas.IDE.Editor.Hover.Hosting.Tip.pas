/// <summary>Hover-Tooltip auf Bezeichnern: Satz, Doku, Zeichnen, Maus, Tastatur und Navigation über Typen.</summary>
/// <remarks>
/// Hover-Tooltip auf Bezeichnern (#442) im Stil von Hint und Panel, mit
/// Navigation über Typen (#588):
///   - Pfadzeile (nur angeheftet) auf Randfläche: Zurück-Knopf, besuchte Typen,
///     rechts „angeheftet“.
///   - Kopfzeile: Badge, Art und Herkunft, rechts der Fundort.
///   - Eingefärbte Deklaration; Typnamen darin in Akzentfarbe unterstrichen
///     und anklickbar.
///   - Unter einer Linie: Wert, Veraltung und die XMLDoc (#654, #770) formatiert:
///     Abschnitte unter Überschriften, Parameter dreispaltig in der Reihenfolge der
///     Signatur, Rückgabe, Ausnahmen, Hinweise, Beispiel mit Code, Listen,
///     Tabellen. Zugeklappt nur die Beschreibung mit „Mehr anzeigen ▾“ (Einstellung
///     hints.xmlDocExpand); mit hover.signatureParams (#1919) stehen PARAMETER und
///     RÜCKGABE aus der Deklaration auch zugeklappt und ohne XMLDoc da. Der Klick klappt auf, das Fenster wächst nach
///     unten (ohne Platz dort nach oben), „Weniger anzeigen ▴“ klappt wieder zu. Ist sie höher als der Platz auf dem
///     Bildschirm bzw. als hints.xmlDocMaxLines, scrollt nur sie mit dem
///     Mausrad; Deklaration und Aktionsleiste bleiben stehen. Verweise (cref)
///     zeigen den Typ im Tooltip, mit Strg zur Deklaration; Links öffnen den
///     Browser. Text lässt sich markieren, Strg+C kopiert dann die Markierung.
///   - published-Mitglieder großer Komponenten (#110): Die Tabellen scrollen mit dem
///     Mausrad, wenn sie höher sind als hover.membersMaxLines Zeilen bzw. als der Platz
///     auf dem Bildschirm; Zusammenfassung, Schalter und Aktionsleiste bleiben stehen.
///   - Vererbung bzw. Zieltyp auf Randfläche: Glieder als Kästchen, das
///     angezeigte in Akzentfarbe; mehr als fünf als erste vier, „…“, letztes.
///   - Aktionsleiste auf Randfläche am unteren Rand: Gehe zu, Verwendungen,
///     Deklaration kopieren, Hilfe; Tasten in Akzentfarbe.
/// Probleme an der Mausposition (#398) stehen ganz oben, je mit Farbbalken nach
/// Schweregrad, Meldung, Regel-ID bzw. Meldungsnummer und Herkunft; ohne
/// Bezeichner zeigt der Tooltip nur sie.
/// Im angehaltenen Debugger steht darüber der Wert des Ausdrucks unter der Maus
/// (#891): Akzentbalken, Ausdruck, Wert bzw. „wird ausgewertet …“; bei „kein
/// Zugriff“ die Ursache mit Korrekturen als Verweise (#840, OnDebugFix).
/// Ohne Fokus wie alle Atlas-Fenster; Klicks kommen trotzdem an (MA_NOACTIVATE).
/// Beim Wechsel des Inhalts bleibt die Position, das Fenster wächst höchstens.
/// Satz: Positionen, Klickflächen und Bausteine rechnet
/// Atlas.IDE.Editor.Hover.Hosting.Layout ohne VCL einmal je Inhalt, Breite und Doku-Höhe;
/// Paint zeichnet nur die Bausteine und färbt den Hot-Zustand. Gemessen wird über
/// Atlas.IDE.Editor.Hover.Hosting.TipMeasure (TAtlasHoverMeasures.Factory, eingesetzt von der Kompositionswurzel).
/// </remarks>
unit Atlas.IDE.Editor.Hover.Hosting.Tip;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  Vcl.Controls,
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Contract.Rules,
  Atlas.Plugin.Problems.Explanation,
  Atlas.IDE.Editor.Hover.Hosting.Items,
  Atlas.IDE.Editor.Hover.Hosting.Layout,
  Atlas.IDE.Editor.Hover.Hosting.View,
  Atlas.Vcl.Documentation.View,
  Atlas.Vcl.Popup.Styled,
  Atlas.Vcl.Popup.Window;

type

  TAtlasHoverRefEvent = procedure(Sender: TObject; const ARef: TAtlasHoverTypeRef; AControl: Boolean) of object;
  TAtlasHoverIndexEvent = procedure(Sender: TObject; AIndex: Integer) of object;
  /// <summary>Zeile AIndex des aufgeklappten Debug-Werts (#895), -1 der Wert selbst; AMenu: Rechtsklick (Aktionen
  /// anbieten), sonst Klick bzw. Pfeil (auf- oder zuklappen).</summary>
  TAtlasHoverDebugRowEvent = procedure(Sender: TObject; AIndex: Integer; AMenu: Boolean) of object;
  TAtlasHoverActionEvent = procedure(Sender: TObject; AAction: TAtlasHoverAction) of object;
  TAtlasHoverUrlEvent = procedure(Sender: TObject; const AUrl: string) of object;
  /// <summary>Klick auf eine Aktion unter einem Problem (#621); AProblem ist der Index in View.Problems.
  /// AItem: Stelle in Problem.Related bei der Aktion Related (#896), sonst 0.</summary>
  TAtlasHoverProblemActionEvent = procedure(Sender: TObject; AProblem: Integer;
    AAction: TAtlasHoverProblemAction; AItem: Integer) of object;

  /// <summary>Schalter des Tooltips aus den Einstellungen.</summary>
  TAtlasHoverTipOptions = record
    ProblemActions: Boolean;
    HideCompilerCode: Boolean;
    SignatureParams: Boolean;
    /// <summary>Link „Beispiel zeigen“ unter Regelbefunden (hover.ruleExamples, #145).</summary>
    RuleExamples: Boolean;
  end;

  /// <summary>Messung für TAtlasHoverLayout in ACanvas: Editorschrift AFont, UI-Schrift AUIFont, eingefärbte
  /// Deklaration ADeclaration. Gilt für einen Satz.</summary>
  TAtlasHoverMeasureFactory = reference to function(ACanvas: TCanvas; AFont, AUIFont: TFont;
    const ADeclaration: TAtlasStyledText): IAtlasHoverMeasure;

  /// <summary>Fabrik der Messung (Atlas.IDE.Editor.Hover.Hosting.TipMeasure); setzt die Kompositionswurzel.</summary>
  TAtlasHoverMeasures = class
  private class var
    FFactory: TAtlasHoverMeasureFactory;
  public
    /// <summary>Messung über ACanvas; löst EInvalidOpException aus, solange keine Fabrik eingesetzt ist.</summary>
    class function Measure(ACanvas: TCanvas; AFont, AUIFont: TFont;
      const ADeclaration: TAtlasStyledText): IAtlasHoverMeasure; static;
    /// <summary>Fabrik der Messung; setzt die Kompositionswurzel.</summary>
    class property Factory: TAtlasHoverMeasureFactory read FFactory write FFactory;
  end;

  /// <summary>Inhalt des Tooltips: Satz, Doku und Zeichnen.</summary>
  TAtlasHoverTipView = class(TAtlasPopupWindow)
  public const
    cMaxWidth = 460;
  private
    FDeclaration: TAtlasStyledText;
    /// <summary>Schalter aus den Einstellungen: Aktionszeile, Compilercode, Signaturparameter.</summary>
    FOptions: TAtlasHoverTipOptions;
    /// <summary>Über dem Wort gezeigt: Beim Auf- und Zuklappen bleibt der untere Rand.</summary>
    FAbove: Boolean;
    /// <summary>Rollbereich der published-Mitglieder: Zeilen aus hover.membersMaxLines, Grenze aus dem Platz auf
    /// dem Bildschirm (0 = keine) und Versatz.</summary>
    FMembers: TAtlasHoverScrollRequest;
    /// <summary>Aufgeklappter Debug-Wert (#895): Rollbereich (höchstens cDebugRows Zeilen) und gewählte Zeile
    /// (1-basiert, 0 ohne).</summary>
    FDebugRows: TAtlasHoverScrollRequest;
    FDebugSelectedRow: Integer;
    /// <summary>Setzt die Doku für die Fensterbreite AWidth (volle Höhe).</summary>
    procedure PrepareDoc(AWidth: Integer);
    /// <summary>Höhe für AWidth mit höchstens AAvailable Pixeln: begrenzt die Doku (scrollt dann).</summary>
    function FitHeight(AWidth, AAvailable: Integer): Integer;
    /// <summary>Schreibzugriff für ProblemActions: setzt den Satz neu.</summary>
    procedure SetProblemActions(AValue: Boolean);
    /// <summary>Schreibzugriff für HideCompilerCode: setzt den Satz neu und zeichnet.</summary>
    procedure SetHideCompilerCode(AValue: Boolean);
    /// <summary>Schlüssel, für den der Satz gilt: Breite AWidth, Doku, Schalter, Schrift, Farben und
    /// Rollstand.</summary>
    function LayoutKey(AWidth: Integer): string;
    /// <summary>Setzt FLayout für die Fensterbreite AWidth mit der jetzigen Doku-Höhe.</summary>
    procedure BuildLayout(AWidth: Integer);
    /// <summary>Zeichnet den Text von AItem in Schrift AFace und Farbe AColor.</summary>
    procedure PaintText(const AItem: TAtlasHoverItem; const AFace: TAtlasHoverFace; AColor: TAtlasColor);
    /// <summary>Zeichnet den Text von AItem zentriert in seinem Rechteck.</summary>
    procedure PaintCenterText(const AItem: TAtlasHoverItem; const AFace: TAtlasHoverFace; AColor: TAtlasColor);
    /// <summary>Zeichnet den Baustein AItem, unter der Maus in seiner Hervorhebungsfarbe.</summary>
    procedure PaintItem(const AItem: TAtlasHoverItem);
    /// <summary>Breite des Fensters: Deklaration in einer Zeile, höchstens die Höchstbreite.</summary>
    function PreferredWidth: Integer;
  protected
    FView: TAtlasHoverView;
    /// <summary>Satz des Inhalts; FLayoutKey: Breite, Doku, Schrift, Farben, für die er gilt.</summary>
    FLayout: TAtlasHoverLayout;
    FLayoutKey: string;
    FHot: Integer;
    FDoc: TAtlasDocView;
    /// <summary>Liegt (AX, AY) in der Doku?</summary>
    function InDoc(AX, AY: Integer): Boolean;
    /// <summary>Verweis der Doku unter (AX, AY); -1 ohne.</summary>
    function DocLinkAt(AX, AY: Integer): Integer;
    /// <summary>„Mehr/Weniger anzeigen“ (#770): klappt um, merkt den Zustand und passt die Höhe an.</summary>
    procedure ToggleDoc;
    /// <summary>Höhe neu nach dem Inhalt, Breite bleibt; wächst nach unten, über dem Wort nach oben.</summary>
    procedure Refit;
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Markierter Text der Doku (#654); '' ohne Markierung.</summary>
    function SelectedText: string;
    /// <summary>Ist in der Doku Text markiert?</summary>
    function HasSelection: Boolean;
    /// <summary>Scrollt die Doku um ASteps Rasterstufen des Mausrads (negativ nach oben).</summary>
    function ScrollDoc(ASteps: Integer): Boolean;
    /// <summary>Scrollt die published-Mitglieder oder die Zeilen des aufgeklappten Debug-Werts (#895, ADebugRows)
    ///  um ASteps Rasterstufen des Mausrads (je drei Zeilen).</summary>
    function ScrollRegion(ADebugRows: Boolean; ASteps: Integer): Boolean;
    /// <summary>Zeigt AView unter AWord (Bildschirmrechteck des Bezeichners).</summary>
    procedure ShowContent(const AView: TAtlasHoverView; const AWord: TRect);
    /// <summary>Tauscht den Inhalt; Position bleibt, Breite und Höhe wachsen höchstens.</summary>
    procedure UpdateContent(const AView: TAtlasHoverView);
    /// <summary>Gezeigter Inhalt.</summary>
    property View: TAtlasHoverView read FView;
    /// <summary>Aktionszeile unter Regelbefunden (hover.problemActions, #909).</summary>
    property ProblemActions: Boolean read FOptions.ProblemActions write SetProblemActions;
    /// <summary>problems.showCompilerCode aus (#1024).</summary>
    property HideCompilerCode: Boolean read FOptions.HideCompilerCode write SetHideCompilerCode;
    /// <summary>hover.ruleExamples (#145): Link „Beispiel zeigen“ in der Aktionszeile; der Satz folgt beim nächsten
    /// Zeichnen (LayoutKey).</summary>
    property RuleExamples: Boolean read FOptions.RuleExamples write FOptions.RuleExamples;
    /// <summary>hover.membersMaxLines: Zeilen der Mitgliedertabellen ohne Scrollen, 0 = bis zur Bildschirmhöhe.
    /// </summary>
    property MembersMaxLines: Integer read FMembers.MaxLines write FMembers.MaxLines;
    /// <summary>hover.signatureParams (#1919): Parameter und Rückgabe immer offen, auch ohne XMLDoc.</summary>
    property SignatureParams: Boolean read FOptions.SignatureParams write FOptions.SignatureParams;
  end;

  /// <summary>Ereignisse von TAtlasHoverTip (Klicks auf Klickflächen und Verweise der Doku).</summary>
  TAtlasHoverTipEvents = record
    Link: TAtlasHoverRefEvent;
    Path: TAtlasHoverIndexEvent;
    Back: TNotifyEvent;
    SourceLine: TAtlasHoverIndexEvent;
    Action: TAtlasHoverActionEvent;
    Url: TAtlasHoverUrlEvent;
    ProblemAction: TAtlasHoverProblemActionEvent;
    DebugFix: TAtlasHoverIndexEvent;
    DebugAction: TAtlasHoverIndexEvent;
    DebugRow: TAtlasHoverDebugRowEvent;
  end;

  /// <summary>Tooltip mit Maus, Tastatur im Befund-Hover und Ereignissen.</summary>
  TAtlasHoverTip = class(TAtlasHoverTipView)
  private
    FEvents: TAtlasHoverTipEvents;
    /// <summary>Klick in die Doku: Verweis, Link oder Beginn einer Markierung.</summary>
    procedure DocMouseDown(AShift: TShiftState; AX, AY: Integer);
    /// <summary>Schalter der published-Mitglieder (#110): schaltet um und passt die Höhe an.</summary>
    procedure TogglePublished(AToggle: TAtlasHoverPublishedToggle);
    /// <summary>Löst die Aktion der Klickfläche AHit (Index in FLayout.Hits) aus, wenn sie zu einem Problem gehört.
    /// </summary>
    function FireProblemAction(AHit: Integer): Boolean;
    /// <summary>Klick auf die Klickfläche AHit (Index in FLayout.Hits).</summary>
    procedure FireHit(AHit: Integer; AShift: TShiftState);
    /// <summary>Klickflächen mit Index: Pfad, Zeilenangabe (#3331), Korrektur, Aktion und Zeile am Debug-Wert.
    /// </summary>
    procedure FireIndexHit(const AHit: TAtlasHoverHit);
    /// <summary>Maus verlässt den Tooltip: Hervorhebung von Klickfläche und Verweis aufheben.</summary>
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    /// <summary>Mausrad um ASteps Stufen: über den Mitgliedern diese, sonst die Doku, ohne Doku die Mitglieder.
    /// </summary>
    procedure Wheel(ASteps: Integer; const AClientPos: TPoint);
  public
    /// <summary>Tastatur im Befund-Hover (#909): Tab bzw. Umschalt+Tab markiert die nächste bzw. vorige Aktion
    /// unter einem Problem; False ohne Aktionen.</summary>
    function StepProblemAction(AForward: Boolean): Boolean;
    /// <summary>Enter: löst die per Tab markierte Aktion aus; False, wenn keine markiert ist.</summary>
    function ActivateProblemAction: Boolean;
    /// <summary>Alt+Enter: Schnellkorrektur des ersten Befunds mit Korrektur; False ohne.</summary>
    function ApplyFix: Boolean;
    /// <summary>Beschreibung und Beispiel unter Problem AProblem auf- (AExample.Id gesetzt) bzw. zuklappen (#145);
    /// APinned: Zustand „angeheftet“. Breite bleibt, die Höhe folgt dem Inhalt, eine per Tab markierte Aktion
    /// bleibt markiert.</summary>
    procedure SetExample(AProblem: Integer; const AExample: TAtlasRuleExplanation; APinned: Boolean);
    /// <summary>Gibt es Aktionen unter einem Problem?</summary>
    function HasProblemActions: Boolean;
    /// <summary>Hat ein Befund eine Schnellkorrektur?</summary>
    function HasFix: Boolean;
    /// <summary>Ist per Tab eine Aktion unter einem Problem markiert?</summary>
    function ProblemActionMarked: Boolean;
    /// <summary>Aufklappbarer Debug-Wert (#895), wenn View.DebugValue.Expandable: Pfeile wählen Zeilen, → klappt
    /// auf, ← zu. Gewählte Zeile um ADelta verschieben (-1 = der Wert selbst); False ohne Zeilen.</summary>
    function MoveDebugSelection(ADelta: Integer): Boolean;
    /// <summary>→ (AExpand) bzw. ←: gewählte Zeile auf- bzw. zuklappen; False, wenn es nichts zu tun gibt.</summary>
    function ToggleDebugSelection(AExpand: Boolean): Boolean;
    /// <summary>Index der gewählten Zeile in View.DebugValue.Rows; -1: der Wert selbst.</summary>
    function DebugSelectedIndex: Integer;
    /// <summary>Klick auf einen Typ; mit Strg zur Deklaration.</summary>
    property OnLink: TAtlasHoverRefEvent read FEvents.Link write FEvents.Link;
    /// <summary>Klick auf einen Eintrag der Pfadzeile.</summary>
    property OnPath: TAtlasHoverIndexEvent read FEvents.Path write FEvents.Path;
    /// <summary>Klick auf „Zurück“.</summary>
    property OnBack: TNotifyEvent read FEvents.Back write FEvents.Back;
    /// <summary>Klick auf eine Zeilenangabe (#3331); Index ist die Zeile (0-basiert).</summary>
    property OnSourceLine: TAtlasHoverIndexEvent read FEvents.SourceLine write FEvents.SourceLine;
    /// <summary>Klick auf eine Aktion der Leiste.</summary>
    property OnAction: TAtlasHoverActionEvent read FEvents.Action write FEvents.Action;
    /// <summary>Klick auf einen Link (href) in der Doku.</summary>
    property OnUrl: TAtlasHoverUrlEvent read FEvents.Url write FEvents.Url;
    /// <summary>Aktion unter einem uses-Hinweis (#621).</summary>
    property OnProblemAction: TAtlasHoverProblemActionEvent read FEvents.ProblemAction write FEvents.ProblemAction;
    /// <summary>Klick auf eine Korrektur unter „kein Zugriff“ (#840); AIndex in View.DebugValue.Note.Fixes.
    /// </summary>
    property OnDebugFix: TAtlasHoverIndexEvent read FEvents.DebugFix write FEvents.DebugFix;
    /// <summary>Klick auf eine Aktion unter dem Wert (#526); AIndex in View.DebugValue.Actions.</summary>
    property OnDebugAction: TAtlasHoverIndexEvent read FEvents.DebugAction write FEvents.DebugAction;
    /// <summary>Klick oder Rechtsklick auf eine Zeile des aufgeklappten Werts (#895); AIndex in
    /// View.DebugValue.Rows, -1 der Wert.</summary>
    property OnDebugRow: TAtlasHoverDebugRowEvent read FEvents.DebugRow write FEvents.DebugRow;
  end;

/// <summary>Wählt die Schrift AFace in ACanvas; Kleinere Schrift für Beschriftungen (UI) bzw. Abschnittstitel
/// (Editorschrift).</summary>
procedure ApplyHoverFace(ACanvas: TCanvas; AFont, AUIFont: TFont; const AFace: TAtlasHoverFace;
  ABadgeHeight: Integer);

implementation

uses
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Documentation.Signature,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  System.Math,
  System.StrUtils,
  Atlas.Plugin.Documentation.Layout,
  Atlas.Plugin.Documentation.Typeset,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Hover.Hosting.Texts,
  Atlas.Vcl.Popup.Draw,
  Atlas.Vcl.Popup.Accessibility,
  Atlas.IDE.Editor.Hover.Hosting.Layout.Input;

const
  /// <summary>Programmierfehler: Die Komposition hat TAtlasHoverMeasures.Factory nicht gesetzt.</summary>
  cNoMeasure = 'Atlas: Messung des Tooltips nicht eingesetzt.'; // german-ok Programmierfehler
  /// <summary>So viele Zeilen des aufgeklappten Debug-Werts (#895) ohne Scrollen.</summary>
  cDebugRows = 12;
  /// <summary>Zeilen je Rasterstufe des Mausrads in den Rollbereichen.</summary>
  cWheelRows = 3;
  /// <summary>Kleine Schriften: Anteil an der UI- bzw. Editorschrift.</summary>
  cSmallUiShare = 0.88;
  cSmallMonoShare = 0.8;
  /// <summary>So viele Zeichen der Doku liest die Sprachausgabe mit vor.</summary>
  cSpokenDocChars = 300;
  /// <summary>Logische Bildpunkte bei 96 dpi. Breite: Einzug von Debug-Wert und Problemen, Ränder zusammen,
  /// kleinste Breite; Rand links und rechts der Doku; Trefferzone neben der Doku links und rechts.</summary>
  cItemIndent = 9;
  cSidePadding = 26;
  cMinWidth = 200;
  cDocInset = 22;
  cDocSlackLeft = 4;
  cDocSlackRight = 8;
  /// <summary>Platz: Abstand zum Wort, Rand zum Arbeitsbereich beim Zeigen, Anpassen und Nachladen, kleinste
  /// Höhe beim Nachladen.</summary>
  cWordGap = 4;
  cWordMargin = 12;
  cScreenMargin = 8;
  cBottomMargin = 4;
  cMinUpdateHeight = 80;

function HoverKindCaption(const AKind: string): string;
const
  cKinds: array[0..15] of string = ('class', 'classref', 'object', 'record', 'interface', 'helper', 'enum', 'type',
    'method', 'constructor', 'routine', 'property', 'field', 'variable', 'constant', 'enumMember');
  cIds: array[0..15] of TAtlasTextId = (TAtlasTextId.KindClass, TAtlasTextId.KindClassRef, TAtlasTextId.KindObject,
    TAtlasTextId.KindRecord, TAtlasTextId.KindInterface, TAtlasTextId.KindHelper, TAtlasTextId.KindEnum,
    TAtlasTextId.KindType, TAtlasTextId.KindMethod, TAtlasTextId.KindConstructor, TAtlasTextId.KindRoutine,
    TAtlasTextId.KindProperty, TAtlasTextId.KindField, TAtlasTextId.KindVariable, TAtlasTextId.KindConstant,
    TAtlasTextId.KindEnumMember);
var
  mIndex: Integer;
begin
  mIndex := IndexStr(AKind, cKinds);
  if mIndex < 0 then
  begin
    Result := '';
  end
  else
  begin
    Result := TAtlasStrings.Text(cIds[mIndex]);
  end;
end;

/// <summary>Kopfzeile, Navigation und Aktionsleiste.</summary>
procedure SetActionTexts(var ATexts: TAtlasHoverTexts);
begin
  ATexts.Pinned := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverPinned);
  ATexts.Inheritance := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverInheritance);
  ATexts.TargetType := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverTargetType);
  ATexts.Navigate := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverGoTo);
  ATexts.Usages := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverUsages);
  ATexts.UsagesCount := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverUsagesCount);
  ATexts.Copy := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverCopy);
  ATexts.CopySelection := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverCopySelection);
  ATexts.Help := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverHelp);
  ATexts.KeyUsages := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverKeyUsages);
  ATexts.KeyCopy := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverKeyCopy);
  ATexts.DebugPending := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverDebugPending);
  ATexts.DebugExplaining := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverDebugExplaining);
  ATexts.DebugChecked := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverDebugChecked);
  ATexts.ReassignedOne := TAtlasHoverStrings.Text(TAtlasHoverTextId.ReassignedOne);
  ATexts.ReassignedCount := TAtlasHoverStrings.Text(TAtlasHoverTextId.ReassignedCount);
  ATexts.Facts := TAtlasHoverFactTexts.Current;
end;

/// <summary>Probleme, uses-Hinweise und Befund-Hover (#621, #909, #1024).</summary>
procedure SetProblemTexts(var ATexts: TAtlasHoverTexts);
begin
  ATexts.SourceAtlas := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsSourceAtlas);
  ATexts.Confirmed := TAtlasStrings.Text(TAtlasTextId.ProblemsCompilerConfirmed);
  ATexts.ConfirmedCode := TAtlasStrings.Text(TAtlasTextId.ProblemsCompilerConfirmedCode);
  ATexts.SourceCompiler := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsSourceCompiler);
  ATexts.SourceInactive := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsSourceInactive);
  ATexts.SourceUses := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsSourceUses);
  ATexts.UsesRemove := TAtlasHoverStrings.Text(TAtlasHoverTextId.UsesRemove);
  ATexts.UsesRemoveAll := TAtlasHoverStrings.Text(TAtlasHoverTextId.UsesRemoveAll);
  ATexts.UsesMove := TAtlasHoverStrings.Text(TAtlasHoverTextId.UsesMove);
  ATexts.ShowGraph := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverShowGraph);
  ATexts.ShowPath := TAtlasHoverStrings.ShowPathText;
  ATexts.KindError := TAtlasStrings.Text(TAtlasTextId.ProblemsKindError);
  ATexts.KindWarning := TAtlasStrings.Text(TAtlasTextId.ProblemsKindWarning);
  ATexts.KindInfo := TAtlasStrings.Text(TAtlasTextId.ProblemsKindInfo);
  ATexts.Suppress := TAtlasStrings.Text(TAtlasTextId.ProblemsMenuSuppress);
  ATexts.Configure := TAtlasStrings.Text(TAtlasTextId.ProblemsMenuConfigure);
  ATexts.ReportFalseAlarm := '';
  if TAtlasHoverFalseAlarm.Offered then
  begin
    ATexts.ReportFalseAlarm := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverReportFalseAlarm);
  end;
  ATexts.Explain := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsExplain);
  ATexts.DocWiki := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsDocWiki);
  ATexts.Compare := TAtlasStrings.Text(TAtlasTextId.TestsCompareValues);
  ATexts.Cause := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsCause);
  ATexts.Stale := TAtlasHoverStrings.Text(TAtlasHoverTextId.ProblemsStale);
  ATexts.ShowExample := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverShowExample);
  ATexts.HideExample := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverHideExample);
  ATexts.ExampleBad := TAtlasStrings.Text(TAtlasTextId.ProblemsExplainBad);
  ATexts.ExampleGood := TAtlasStrings.Text(TAtlasTextId.ProblemsExplainGood);
end;

/// <summary>published-Mitglieder (#110).</summary>
procedure SetPublishedTexts(var ATexts: TAtlasHoverTexts);
begin
  ATexts.PublishedSummary := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedSummary);
  ATexts.PublishedInherited := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedInherited);
  ATexts.PublishedOnlyDefaults := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedOnlyDefaults);
  ATexts.PublishedProperties := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedProperties);
  ATexts.PublishedEvents := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedEvents);
  ATexts.PublishedName := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedName);
  ATexts.PublishedType := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedType);
  ATexts.PublishedDefault := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedDefault);
  ATexts.PublishedDeclared := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedDeclared);
  ATexts.PublishedImplicit := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedImplicit);
  ATexts.PublishedMoreProperties := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedMoreProperties);
  ATexts.PublishedMoreEvents := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedMoreEvents);
  ATexts.PublishedEventsNote := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedEventsNote);
  ATexts.PublishedArrayProperty := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedArrayProperty);
  ATexts.PublishedDefaultProperty := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedDefaultProperty);
  ATexts.PublishedDefaultPropertyNote := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedDefaultPropertyNote);
  ATexts.PublishedCopyList := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedCopyList);
  ATexts.PublishedVclNote := TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedVclNote);
end;

/// <summary>Texte des Satzes in der Sprache der Oberfläche.</summary>
function HoverTexts(const AView: TAtlasHoverView): TAtlasHoverTexts;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasHoverTexts);
  Result.KindCaption := HoverKindCaption(AView.Data.Kind);
  SetActionTexts(Result);
  SetProblemTexts(Result);
  SetPublishedTexts(Result);
  Result.Confidences := nil;
  SetLength(Result.Confidences, Length(AView.Problems));
  // Hohe Konfidenz ist der Normalfall und bekommt keine eigene Zeile (#909).
  for mIndex := 0 to High(AView.Problems) do
  begin
    if not SameText(AView.Problems[mIndex].Confidence, 'high') then
    begin
      Result.Confidences[mIndex] := TAtlasStrings.Confidence(AView.Problems[mIndex].Confidence);
    end;
  end;
end;

procedure ApplyHoverFace(ACanvas: TCanvas; AFont, AUIFont: TFont; const AFace: TAtlasHoverFace;
  ABadgeHeight: Integer);
begin
  case AFace.Font of
    TAtlasHoverFont.Mono:
      ACanvas.Font := AFont;
    TAtlasHoverFont.SmallUi:
      begin
        ACanvas.Font := AUIFont;
        ACanvas.Font.Height := Round(AUIFont.Height * cSmallUiShare);
      end;
    TAtlasHoverFont.SmallMono:
      begin
        ACanvas.Font := AFont;
        ACanvas.Font.Height := Round(AFont.Height * cSmallMonoShare);
      end;
    TAtlasHoverFont.Badge:
      begin
        // Größe aus der Höhe des Kästchens: nur für Kästchen fester Größe (Kopfzeile), nicht zum Messen.
        ACanvas.Font := AFont;
        ACanvas.Font.Height := -Round(ABadgeHeight * cAtlasBadgeFontShare);
      end;
  else
    ACanvas.Font := AUIFont;
  end;
  ACanvas.Font.Style := [];
  if AFace.Bold then
  begin
    ACanvas.Font.Style := [fsBold];
  end;
  if AFace.Underline then
  begin
    ACanvas.Font.Style := ACanvas.Font.Style + [fsUnderline];
  end;
end;

/// <summary>Braucht der Inhalt die volle Breite (Doku, Kette, Fundort, Pfad, published-Mitglieder)?</summary>
function NeedsFullWidth(const AView: TAtlasHoverView): Boolean;
begin
  Result := (AView.Data.Documentation <> '') or not AView.Data.Doc.IsEmpty or (Length(AView.Data.Ancestors) > 0);
  Result := Result or AView.Data.Location.HasLocation or AView.Pinned or (Length(AView.Data.Members) > 0);
end;

{ TAtlasHoverMeasures }

class function TAtlasHoverMeasures.Measure(ACanvas: TCanvas; AFont, AUIFont: TFont;
  const ADeclaration: TAtlasStyledText): IAtlasHoverMeasure;
begin
  if not Assigned(FFactory) then
  begin
    raise EInvalidOpException.Create(cNoMeasure);
  end;
  Result := FFactory(ACanvas, AFont, AUIFont, ADeclaration);
end;

{ TAtlasHoverTipView }

constructor TAtlasHoverTipView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  GuardFeature := TAtlasFeature.Hover;
  FHot := -1;
  FDoc := TAtlasDocView.Create;
  FDebugRows.MaxLines := cDebugRows;
end;

destructor TAtlasHoverTipView.Destroy;
begin
  FDoc.Free;
  inherited Destroy;
end;

procedure TAtlasHoverTipView.SetProblemActions(AValue: Boolean);
begin
  if FOptions.ProblemActions = AValue then
  begin
    Exit;
  end;
  FOptions.ProblemActions := AValue;
  FHot := -1;
  FLayoutKey := '';
  Invalidate;
end;

procedure TAtlasHoverTipView.SetHideCompilerCode(AValue: Boolean);
begin
  if FOptions.HideCompilerCode = AValue then
  begin
    Exit;
  end;
  FOptions.HideCompilerCode := AValue;
  FLayoutKey := '';
  Invalidate;
end;

{ TAtlasHoverTip }

procedure TAtlasHoverTip.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mIndex: Integer;
begin
  inherited;
  mIndex := FLayout.HitAt(Point(X, Y));
  // Rechtsklick auf eine Zeile des Debug-Werts (#895): wählen und ihre Aktionen anbieten.
  if (Button = mbRight) and (mIndex >= 0) and (FLayout.Hits[mIndex].Kind = TAtlasHoverHitKind.DebugRow) and
    Assigned(FEvents.DebugRow) then
  begin
    FDebugSelectedRow := FLayout.Hits[mIndex].Index + 1;
    Invalidate;
    FEvents.DebugRow(Self, FLayout.Hits[mIndex].Index, True);
    Exit;
  end;
  if Button <> mbLeft then
  begin
    Exit;
  end;
  if mIndex < 0 then
  begin
    DocMouseDown(Shift, X, Y);
  end
  else
  begin
    FireHit(mIndex, Shift);
  end;
end;

procedure TAtlasHoverTip.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mHot, mDocHot: Integer;
begin
  inherited;
  // Markieren in der Doku (#654).
  if FDoc.Selecting and (ssLeft in Shift) then
  begin
    FDoc.ExtendSelection(Canvas, X - FLayout.DocLeft, Y - FLayout.DocTop);
    Invalidate;
    Exit;
  end;
  mHot := FLayout.HitAt(Point(X, Y));
  mDocHot := DocLinkAt(X, Y);
  if (mHot >= 0) or (mDocHot >= 0) then
  begin
    Cursor := crHandPoint;
  end
  else if InDoc(X, Y) then
  begin
    Cursor := crIBeam;
  end
  else
  begin
    Cursor := crDefault;
  end;
  if (mHot <> FHot) or (mDocHot <> FDoc.HotLink) then
  begin
    FHot := mHot;
    FDoc.HotLink := mDocHot;
    Invalidate;
  end;
end;

procedure TAtlasHoverTipView.PrepareDoc(AWidth: Integer);
var
  mDoc: TAtlasDoc;
  mContent: TAtlasDocContent;
begin
  // Fremde Server liefern nur Klartext: als Beschreibung setzen, ohne Kürzen.
  mDoc := FView.Data.Doc;
  if mDoc.IsEmpty then
  begin
    mDoc := TAtlasDoc.FromText(FView.Data.Documentation);
  end;
  mContent := TAtlasDocContent.Create(mDoc, TAtlasDocSignatures.Parse(FView.Data.Declaration),
    TAtlasDocExpandState.Initial(FView.Display.Expand, TAtlasDocSurface.Tooltip));
  mContent.OpenSignature := FOptions.SignatureParams;
  // Ohne Doku nur mit offener Signatur (#1919): Parameter und Rückgabe aus der Deklaration.
  if mDoc.IsEmpty and not mContent.SignatureShown then
  begin
    FDoc.Clear;
    Exit;
  end;
  HandleNeeded;
  FDoc.Build(Canvas, mContent, AWidth - Scale(cDocInset), TAtlasDocFonts.Create(Font, UIFont, PPI),
    TAtlasDocLabelTexts.Current);
end;

function TAtlasHoverTipView.FitHeight(AWidth, AAvailable: Integer): Integer;
var
  mNatural: Integer;
begin
  FDoc.FitHeight(FView.Display.MaxLines, 0);
  FMembers.Limit := 0;
  BuildLayout(AWidth);
  mNatural := FLayout.Height;
  // Mitglieder zuerst kürzen (#1841): Sie sind aufgeklappt, um gelesen zu werden; die Doku teilt sich den Rest.
  if (mNatural > AAvailable) and (FLayout.Members.View.Height > 0) then
  begin
    FMembers.Limit := Max(1, FLayout.Members.View.Height - (mNatural - AAvailable));
    BuildLayout(AWidth);
    mNatural := FLayout.Height;
  end;
  if (mNatural > AAvailable) and not FDoc.IsEmpty then
  begin
    FDoc.FitHeight(FView.Display.MaxLines, FDoc.Height - (mNatural - AAvailable));
    BuildLayout(AWidth);
    mNatural := FLayout.Height;
  end;
  Result := mNatural;
end;

function TAtlasHoverTipView.LayoutKey(AWidth: Integer): string;
begin
  Result := Format('%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d', [AWidth, FDoc.Height, Ord(FDoc.IsEmpty),
    Ord(FDoc.HasSelection), Ord(FOptions.ProblemActions), Ord(FOptions.HideCompilerCode), PPI, Font.Height,
    UIFont.Height, Integer(Colors.Surface), Integer(Colors.Text), Integer(Colors.Accent), FMembers.MaxLines,
    FMembers.Limit, FMembers.Scroll]) + '|' + IntToStr(Ord(FOptions.RuleExamples)) + '|' +
    IntToStr(FDebugRows.Scroll) + '|' + IntToStr(FDebugSelectedRow);
end;

procedure TAtlasHoverTipView.BuildLayout(AWidth: Integer);
var
  mInput: TAtlasHoverInput;
begin
  HandleNeeded;
  mInput := Default(TAtlasHoverInput);
  mInput.View := FView;
  mInput.Width := AWidth;
  mInput.PPI := PPI;
  mInput.Colors := Colors;
  mInput.Texts := HoverTexts(FView);
  mInput.HasDoc := not FDoc.IsEmpty;
  mInput.DocHeight := FDoc.Height;
  mInput.HasSelection := FDoc.HasSelection;
  mInput.ProblemActions := FOptions.ProblemActions;
  mInput.HideCompilerCode := FOptions.HideCompilerCode;
  mInput.RuleExamples := FOptions.RuleExamples;
  mInput.Members := FMembers;
  mInput.DebugRows := FDebugRows;
  mInput.DebugSelectedRow := FDebugSelectedRow;
  FLayout := TAtlasHoverLayout.Build(mInput, TAtlasHoverMeasures.Measure(Canvas, Font, UIFont, FDeclaration));
  // Nach Umschalten oder Kürzen kann der Versatz zu groß sein; der Satz hat ihn begrenzt.
  FMembers.Scroll := FLayout.Members.Scroll;
  FDebugRows.Scroll := FLayout.DebugRows.Scroll;
  FLayoutKey := LayoutKey(AWidth);
end;

procedure TAtlasHoverTip.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if FDoc.Selecting then
  begin
    FDoc.EndSelection;
    Invalidate;
  end;
end;

procedure TAtlasHoverTipView.PaintText(const AItem: TAtlasHoverItem; const AFace: TAtlasHoverFace;
  AColor: TAtlasColor);
begin
  ApplyHoverFace(Canvas, Font, UIFont, AFace, 0);
  Canvas.Font.Color := ToColor(AColor);
  Canvas.Brush.Style := bsClear;
  Canvas.TextOut(AItem.Rect.Left, AItem.Rect.Top, AItem.Text);
end;

procedure TAtlasHoverTipView.PaintCenterText(const AItem: TAtlasHoverItem; const AFace: TAtlasHoverFace;
  AColor: TAtlasColor);
var
  mArea: TRect;
begin
  ApplyHoverFace(Canvas, Font, UIFont, AFace, AItem.Rect.Height);
  Canvas.Font.Color := ToColor(AColor);
  Canvas.Brush.Style := bsClear;
  mArea := AItem.Rect;
  DrawText(Canvas.Handle, PChar(AItem.Text), -1, mArea, DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
end;

function TAtlasHoverTipView.PreferredWidth: Integer;
var
  mWidest: Integer;
  mProblem: TAtlasProblem;
begin
  HandleNeeded;
  // Breite: Deklaration in einer Zeile, sonst die Höchstbreite.
  Canvas.Font := Font;
  Canvas.Font.Style := [fsBold];
  mWidest := Canvas.TextWidth(FView.Data.Declaration);
  if FView.DebugValue.Visible then
  begin
    mWidest := Max(mWidest, Canvas.TextWidth(FView.DebugValue.Expression) + Scale(cItemIndent));
  end;
  Canvas.Font := UIFont;
  if FView.DebugValue.Visible then
  begin
    mWidest := Max(mWidest, Canvas.TextWidth(FView.DebugValue.Text) + Scale(cItemIndent));
  end;
  mWidest := Max(mWidest, Canvas.TextWidth(FView.Data.UnitName));
  for mProblem in FView.Problems do
  begin
    mWidest := Max(mWidest, Canvas.TextWidth(mProblem.Caption) + Scale(cItemIndent));
  end;
  if NeedsFullWidth(FView) then
  begin
    mWidest := Scale(cMaxWidth);
  end;
  Result := EnsureRange(mWidest + Scale(cSidePadding), Scale(cMinWidth), Scale(cMaxWidth));
end;

function TAtlasHoverTipView.InDoc(AX, AY: Integer): Boolean;
begin
  Result := not FDoc.IsEmpty and (AX >= FLayout.DocLeft - Scale(cDocSlackLeft)) and
    (AX < FLayout.DocLeft + FDoc.Width + Scale(cDocSlackRight)) and
    (AY >= FLayout.DocTop) and (AY < FLayout.DocTop + FDoc.Height);
end;

function TAtlasHoverTipView.DocLinkAt(AX, AY: Integer): Integer;
begin
  Result := -1;
  if InDoc(AX, AY) then
  begin
    Result := FDoc.LinkAt(AX - FLayout.DocLeft, AY - FLayout.DocTop);
  end;
end;

procedure TAtlasHoverTipView.ToggleDoc;
begin
  TAtlasDocExpandState.Remember(TAtlasDocSurface.Tooltip, FDoc.Toggle(Canvas));
  FDoc.ClearSelection;
  FDoc.HotLink := -1;
  Refit;
end;

/// <summary>Trennlinie AItem, hervorgehoben dicker.</summary>
procedure PaintHoverLine(ACanvas: TCanvas; const AItem: TAtlasHoverItem; AHot: Boolean; AColor: TAtlasColor);
begin
  ACanvas.Pen.Color := ToColor(AColor);
  if AHot then
  begin
    ACanvas.Pen.Width := AItem.HotPenWidth;
  end
  else
  begin
    ACanvas.Pen.Width := AItem.PenWidth;
  end;
  ACanvas.MoveTo(AItem.Rect.Left, AItem.Rect.Top);
  ACanvas.LineTo(AItem.Rect.Right, AItem.Rect.Top);
  ACanvas.Pen.Width := 1;
end;

/// <summary>Umbrochener Textblock AItem in der Schrift AUIFont.</summary>
procedure PaintHoverBlock(ACanvas: TCanvas; AUIFont: TFont; const AItem: TAtlasHoverItem; AColor: TAtlasColor);
var
  mArea: TRect;
begin
  ACanvas.Font := AUIFont;
  ACanvas.Font.Color := ToColor(AColor);
  ACanvas.Brush.Style := bsClear;
  mArea := AItem.Rect;
  DrawText(ACanvas.Handle, PChar(AItem.Text), -1, mArea, DT_WORDBREAK or DT_NOPREFIX or DT_END_ELLIPSIS);
end;

/// <summary>Beim Baustein AIndex die Clip-Region für den Rollbereich AScroll setzen bzw. aufheben.</summary>
procedure ClipScroll(ACanvas: TCanvas; const AScroll: TAtlasHoverScroll; AIndex: Integer);
begin
  if AIndex = AScroll.ClipFrom then
  begin
    IntersectClipRect(ACanvas.Handle, AScroll.View.Left, AScroll.View.Top, AScroll.View.Right, AScroll.View.Bottom);
  end
  else if (AIndex = AScroll.ClipTill) and (AScroll.ClipFrom >= 0) then
  begin
    SelectClipRgn(ACanvas.Handle, 0);
  end;
end;

procedure TAtlasHoverTipView.Paint;
var
  mIndex: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Surface);
  Canvas.FillRect(ClientRect);
  // Nur neu setzen, wenn sich Breite, Doku-Höhe, Markierung, Schrift, Farben oder Rollbereich geändert haben.
  if LayoutKey(ClientWidth) <> FLayoutKey then
  begin
    BuildLayout(ClientWidth);
  end;
  // Letzte Randfläche am unteren Fensterrand.
  FLayout.Anchor(ClientHeight);
  for mIndex := 0 to High(FLayout.Items) do
  begin
    // Rollbereiche der Mitglieder (#1841) und des Debug-Werts (#895) über die Clip-Region beschneiden.
    // Erst den oberen Bereich (Debug-Wert) beenden, dann den der Mitglieder beginnen.
    ClipScroll(Canvas, FLayout.DebugRows, mIndex);
    ClipScroll(Canvas, FLayout.Members, mIndex);
    PaintItem(FLayout.Items[mIndex]);
  end;
  SelectClipRgn(Canvas.Handle, 0);
  Canvas.Brush.Style := bsSolid;
  PaintBorder;
end;

procedure TAtlasHoverTipView.PaintItem(const AItem: TAtlasHoverItem);
var
  mHot: Boolean;
  mColor: TAtlasColor;
  mFace: TAtlasHoverFace;
  mX: Integer;
begin
  mHot := (AItem.HotIndex >= 0) and FLayout.IsHot(FHot, AItem.HotKind, AItem.HotIndex);
  mColor := AItem.Color;
  mFace := AItem.Face;
  if mHot then
  begin
    mColor := AItem.HotColor;
    mFace.Underline := mFace.Underline or AItem.HotUnderline;
  end;
  case AItem.Kind of
    TAtlasHoverItemKind.Fill:
      begin
        Canvas.Brush.Style := bsSolid;
        Canvas.Brush.Color := ToColor(mColor);
        Canvas.FillRect(AItem.Rect);
      end;
    TAtlasHoverItemKind.Line:
      PaintHoverLine(Canvas, AItem, mHot, mColor);
    TAtlasHoverItemKind.Text:
      PaintText(AItem, mFace, mColor);
    TAtlasHoverItemKind.CenterText:
      PaintCenterText(AItem, mFace, mColor);
    TAtlasHoverItemKind.Frame:
      FrameRounded(AItem.Rect, mColor, AItem.Radius, ToColor(AItem.Back));
    TAtlasHoverItemKind.RoundFill:
      FillRounded(AItem.Rect, mColor, AItem.Radius);
    TAtlasHoverItemKind.Block:
      PaintHoverBlock(Canvas, UIFont, AItem, mColor);
    TAtlasHoverItemKind.Styled:
      begin
        Canvas.Font := Font;
        mX := AItem.Rect.Left;
        FDeclaration.Draw(TAtlasStyledTarget.Create(Canvas, Colors, Scale(TAtlasStyledTarget.cRadius)),
          Point(AItem.From, AItem.Till), mX, AItem.Rect, False);
      end;
    TAtlasHoverItemKind.Doc:
      FDoc.Paint(Canvas, Colors, AItem.Rect.Left, AItem.Rect.Top);
  end;
end;

procedure TAtlasHoverTipView.Refit;
var
  mArea, mBounds: TRect;
  mNewHeight: Integer;
begin
  mArea := WorkAreaAt(BoundsRect.TopLeft);
  mNewHeight := FitHeight(Width, mArea.Height - Scale(cScreenMargin));
  mBounds := TRect.Create(BoundsRect.TopLeft, Width, mNewHeight);
  // Wächst nach unten; über dem Wort bzw. ohne Platz darunter nach oben.
  if FAbove or (mBounds.Bottom > mArea.Bottom) then
  begin
    mBounds.SetLocation(mBounds.Left, Max(mArea.Top, BoundsRect.Bottom - mNewHeight));
  end;
  ShowAt(mBounds);
  Invalidate;
end;

function TAtlasHoverTipView.SelectedText: string;
begin
  Result := FDoc.SelectedText;
end;

function TAtlasHoverTipView.HasSelection: Boolean;
begin
  Result := FDoc.HasSelection;
end;

function TAtlasHoverTipView.ScrollDoc(ASteps: Integer): Boolean;
begin
  Result := FDoc.ScrollBy(ASteps * FDoc.WheelStep);
  if Result then
  begin
    Invalidate;
  end;
end;

function TAtlasHoverTip.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
var
  mPos: TPoint;
begin
  // Nur Doku und Mitglieder scrollen; Deklaration und Aktionsleiste bleiben stehen.
  Result := True;
  mPos := ScreenToClient(MousePos);
  if WheelDelta > 0 then
  begin
    Wheel(-Max(1, WheelDelta div WHEEL_DELTA), mPos);
  end
  else if WheelDelta < 0 then
  begin
    Wheel(Max(1, -WheelDelta div WHEEL_DELTA), mPos);
  end;
end;

procedure TAtlasHoverTip.DocMouseDown(AShift: TShiftState; AX, AY: Integer);
var
  mIndex: Integer;
  mLink: TAtlasDocLink;
  mRef: TAtlasHoverTypeRef;
begin
  mIndex := DocLinkAt(AX, AY);
  if mIndex >= 0 then
  begin
    mLink := FDoc.Link(mIndex);
    if mLink.Kind = TAtlasDocLinkKind.Toggle then
    begin
      ToggleDoc;
    end
    else if mLink.Kind = TAtlasDocLinkKind.Url then
    begin
      if Assigned(FEvents.Url) then
      begin
        FEvents.Url(Self, mLink.Url);
      end;
    end
    else if Assigned(FEvents.Link) then
    begin
      // Wie Typnamen der Deklaration (#588): Klick zeigt den Typ, Strg+Klick springt hin.
      mRef := Default(TAtlasHoverTypeRef);
      mRef.Name := mLink.Target.Name;
      mRef.UnitName := mLink.Target.UnitName;
      mRef.FileName := mLink.Target.FileName;
      mRef.Line := mLink.Target.Line;
      mRef.Character := mLink.Target.Character;
      FEvents.Link(Self, mRef, ssCtrl in AShift);
    end;
    Exit;
  end;
  if InDoc(AX, AY) then
  begin
    FDoc.StartSelection(Canvas, AX - FLayout.DocLeft, AY - FLayout.DocTop);
  end
  else
  begin
    FDoc.ClearSelection;
  end;
  Invalidate;
end;

procedure TAtlasHoverTip.TogglePublished(AToggle: TAtlasHoverPublishedToggle);
begin
  FView.Toggle(AToggle);
  FHot := -1;
  FLayoutKey := '';
  Refit;
end;

function TAtlasHoverTip.FireProblemAction(AHit: Integer): Boolean;
var
  mProblemIndex, mItem: Integer;
  mProblemAction: TAtlasHoverProblemAction;
begin
  Result := (AHit >= 0) and (AHit <= High(FLayout.Hits)) and
    (FLayout.Hits[AHit].Kind = TAtlasHoverHitKind.ProblemAction) and Assigned(FEvents.ProblemAction);
  if not Result then
  begin
    Exit;
  end;
  TAtlasHoverProblemActionCode.Decode(FLayout.Hits[AHit].Index, mProblemIndex, mProblemAction, mItem);
  FEvents.ProblemAction(Self, mProblemIndex, mProblemAction, mItem);
end;

procedure TAtlasHoverTip.FireHit(AHit: Integer; AShift: TShiftState);
var
  mHit: TAtlasHoverHit;
begin
  mHit := FLayout.Hits[AHit];
  case mHit.Kind of
    TAtlasHoverHitKind.Link:
      if Assigned(FEvents.Link) then
      begin
        FEvents.Link(Self, FView.Data.Links[mHit.Index].Target, ssCtrl in AShift);
      end;
    TAtlasHoverHitKind.Ancestor:
      if Assigned(FEvents.Link) then
      begin
        FEvents.Link(Self, FView.Data.Ancestors[mHit.Index], ssCtrl in AShift);
      end;
    // Typargument, Handler, Ausnahme (#2566, #2592, #2598): wie ein Verweis der Deklaration.
    TAtlasHoverHitKind.Jump:
      if Assigned(FEvents.Link) then
      begin
        FEvents.Link(Self, FView.Data.Facts.Jumps[mHit.Index], ssCtrl in AShift);
      end;
    TAtlasHoverHitKind.Back:
      if Assigned(FEvents.Back) then
      begin
        FEvents.Back(Self);
      end;
    TAtlasHoverHitKind.Action:
      if Assigned(FEvents.Action) then
      begin
        FEvents.Action(Self, TAtlasHoverAction(mHit.Index));
      end;
    TAtlasHoverHitKind.ProblemAction:
      FireProblemAction(AHit);
    // Schalter und Abschnitte der published-Mitglieder (#110).
    TAtlasHoverHitKind.Published:
      TogglePublished(TAtlasHoverPublishedToggle(mHit.Index));
    TAtlasHoverHitKind.Path, TAtlasHoverHitKind.SourceLine, TAtlasHoverHitKind.DebugFix,
    TAtlasHoverHitKind.DebugAction, TAtlasHoverHitKind.DebugRow:
      FireIndexHit(mHit);
  end;
end;

procedure TAtlasHoverTip.FireIndexHit(const AHit: TAtlasHoverHit);
var
  mEvent: TAtlasHoverIndexEvent;
begin
  if AHit.Kind = TAtlasHoverHitKind.DebugRow then
  begin
    // Zeile wählen, dann auf- bzw. zuklappen, „auswerten“ oder „weitere …“ (#895).
    FDebugSelectedRow := AHit.Index + 1;
    Invalidate;
    if Assigned(FEvents.DebugRow) then
    begin
      FEvents.DebugRow(Self, AHit.Index, False);
    end;
    Exit;
  end;
  case AHit.Kind of
    TAtlasHoverHitKind.Path:
      mEvent := FEvents.Path;
    TAtlasHoverHitKind.SourceLine:
      mEvent := FEvents.SourceLine;
    TAtlasHoverHitKind.DebugFix:
      mEvent := FEvents.DebugFix;
    TAtlasHoverHitKind.DebugAction:
      mEvent := FEvents.DebugAction;
  else
    mEvent := nil;
  end;
  if Assigned(mEvent) then
  begin
    mEvent(Self, AHit.Index);
  end;
end;

procedure TAtlasHoverTip.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  if (FHot >= 0) or (FDoc.HotLink >= 0) then
  begin
    FHot := -1;
    FDoc.HotLink := -1;
    Invalidate;
  end;
end;

procedure TAtlasHoverTip.Wheel(ASteps: Integer; const AClientPos: TPoint);
begin
  if FLayout.DebugRows.Scrollable and FLayout.DebugRows.View.Contains(AClientPos) then
  begin
    ScrollRegion(True, ASteps);
  end
  else if FLayout.Members.Scrollable and FLayout.Members.View.Contains(AClientPos) then
  begin
    ScrollRegion(False, ASteps);
  end
  else if not ScrollDoc(ASteps) and FLayout.Members.Scrollable then
  begin
    ScrollRegion(False, ASteps);
  end;
end;

function TAtlasHoverTip.StepProblemAction(AForward: Boolean): Boolean;
var
  mNext: Integer;
begin
  mNext := FLayout.NextProblemHit(FHot, AForward);
  Result := mNext >= 0;
  if Result and (mNext <> FHot) then
  begin
    FHot := mNext;
    Invalidate;
  end;
end;

function TAtlasHoverTip.ActivateProblemAction: Boolean;
begin
  Result := ProblemActionMarked and FireProblemAction(FHot);
end;

function TAtlasHoverTip.ApplyFix: Boolean;
begin
  Result := HasFix and Assigned(FEvents.ProblemAction);
  if Result then
  begin
    FEvents.ProblemAction(Self, FLayout.FixProblem, TAtlasHoverProblemAction.Fix, 0);
  end;
end;

function TAtlasHoverTipView.ScrollRegion(ADebugRows: Boolean; ASteps: Integer): Boolean;
var
  mRegion: TAtlasHoverScroll;
  mScroll: Integer;
begin
  mRegion := FLayout.Members;
  if ADebugRows then
  begin
    mRegion := FLayout.DebugRows;
  end;
  mScroll := EnsureRange(mRegion.Scroll + ASteps * cWheelRows * mRegion.Row, 0, mRegion.MaxScroll);
  Result := mScroll <> mRegion.Scroll;
  if Result and ADebugRows then
  begin
    FDebugRows.Scroll := mScroll;
  end
  else if Result then
  begin
    FMembers.Scroll := mScroll;
  end;
  if Result then
  begin
    // Sofort neu setzen: Klickflächen unter der Maus gelten schon vor dem nächsten Paint.
    BuildLayout(ClientWidth);
    FLayout.Anchor(ClientHeight);
    Invalidate;
  end;
end;

procedure TAtlasHoverTipView.ShowContent(const AView: TAtlasHoverView; const AWord: TRect);
var
  mWidth, mHeight: Integer;
  mSpoken: string;
  mArea, mBounds: TRect;
begin
  FView := AView;
  FDeclaration := TAtlasStyledText.Create(AView.Data.Declaration);
  FHot := -1;
  FMembers.Scroll := 0;
  FDebugRows.Scroll := 0;
  FDebugSelectedRow := 0;
  mWidth := PreferredWidth;
  PrepareDoc(mWidth);
  mArea := WorkAreaAt(AWord.TopLeft);
  // Höchstens so hoch wie der größere Platz unter bzw. über dem Wort; darüber scrollt die Doku.
  mHeight := FitHeight(mWidth, Max(mArea.Bottom - AWord.Bottom, AWord.Top - mArea.Top) - Scale(cWordMargin));
  mBounds := TRect.Create(Point(AWord.Left, AWord.Bottom + Scale(cWordGap)), mWidth, mHeight);
  FAbove := mBounds.Bottom > mArea.Bottom;
  if FAbove then
  begin
    mBounds.SetLocation(mBounds.Left, AWord.Top - mHeight - Scale(cWordGap));
  end;
  if mBounds.Right > mArea.Right then
  begin
    mBounds.SetLocation(Max(mArea.Left, mArea.Right - mWidth), mBounds.Top);
  end;
  ShowAt(mBounds);
  // Sprachausgabe (#447): Deklaration und Anfang der Doku.
  SetAccessible(cUiaToolTipControlType, TAtlasHoverStrings.Text(TAtlasHoverTextId.AccessHover));
  mSpoken := Trim(AView.Data.Declaration + '. ' + Copy(AView.Data.Documentation, 1, cSpokenDocChars));
  // Wert im Debugger (#891) zuerst.
  if AView.DebugValue.PlainText <> '' then
  begin
    mSpoken := AView.DebugValue.PlainText + '. ' + mSpoken;
  end;
  Announce(mSpoken);
end;

procedure TAtlasHoverTip.SetExample(AProblem: Integer; const AExample: TAtlasRuleExplanation;
  APinned: Boolean);
begin
  if (AProblem < 0) or (AProblem > High(FView.Problems)) then
  begin
    Exit;
  end;
  if Length(FView.Examples) <> Length(FView.Problems) then
  begin
    SetLength(FView.Examples, Length(FView.Problems));
  end;
  FView.Examples[AProblem] := AExample;
  // Ohne Katalogtext zur Regel steht der Hinweis als Beschreibung da.
  if (AExample.Id <> '') and (AExample.Description = '') and (AExample.Bad = '') and (AExample.Good = '') then
  begin
    FView.Examples[AProblem].Description := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverNoExample);
  end;
  FView.Pinned := APinned;
  // Die Klickflächen der Aktionszeile behalten ihren Index: Beschreibung und Beispiel haben keine.
  FLayoutKey := '';
  Refit;
end;

function TAtlasHoverTip.HasProblemActions: Boolean;
begin
  Result := FLayout.NextProblemHit(-1, True) >= 0;
end;

function TAtlasHoverTip.HasFix: Boolean;
begin
  Result := FLayout.FixProblem >= 0;
end;

function TAtlasHoverTip.ProblemActionMarked: Boolean;
begin
  Result := (FHot >= 0) and (FHot <= High(FLayout.Hits)) and
    (FLayout.Hits[FHot].Kind = TAtlasHoverHitKind.ProblemAction);
end;

function TAtlasHoverTip.MoveDebugSelection(ADelta: Integer): Boolean;
var
  mRow: Integer;
begin
  Result := FView.DebugValue.Expandable;
  if not Result then
  begin
    Exit;
  end;
  mRow := EnsureRange(FDebugSelectedRow + ADelta, 0, Length(FView.DebugValue.Rows));
  if mRow <> FDebugSelectedRow then
  begin
    FDebugSelectedRow := mRow;
    // Gewählte Zeile sichtbar halten.
    if FLayout.DebugRows.Scrollable and (mRow > 0) then
    begin
      FDebugRows.Scroll := EnsureRange(FDebugRows.Scroll, (mRow - FDebugRows.MaxLines) * FLayout.DebugRows.Row,
        (mRow - 1) * FLayout.DebugRows.Row);
    end;
    Invalidate;
  end;
end;

function TAtlasHoverTip.ToggleDebugSelection(AExpand: Boolean): Boolean;
var
  mIndex: Integer;
  mExpandable, mExpanded: Boolean;
begin
  mIndex := DebugSelectedIndex;
  if mIndex < 0 then
  begin
    mExpandable := FView.DebugValue.Expandable;
    mExpanded := FView.DebugValue.Expanded;
  end
  else
  begin
    mExpandable := FView.DebugValue.Rows[mIndex].Expandable;
    mExpanded := FView.DebugValue.Rows[mIndex].Expanded;
  end;
  Result := mExpandable and (mExpanded <> AExpand) and Assigned(FEvents.DebugRow);
  if Result then
  begin
    FEvents.DebugRow(Self, mIndex, False);
  end;
end;

function TAtlasHoverTip.DebugSelectedIndex: Integer;
begin
  Result := FDebugSelectedRow - 1;
end;

procedure TAtlasHoverTipView.UpdateContent(const AView: TAtlasHoverView);
var
  mWidth, mHeight: Integer;
  mBounds, mArea: TRect;
begin
  if not IsShown then
  begin
    Exit;
  end;
  // Auf- und Zuklappen (#895) tauscht nur die Zeilen: Versatz und Auswahl bleiben beim selben Ausdruck.
  if AView.DebugValue.Expression <> FView.DebugValue.Expression then
  begin
    FDebugRows.Scroll := 0;
    FDebugSelectedRow := 0;
  end;
  FDebugSelectedRow := Min(FDebugSelectedRow, Length(AView.DebugValue.Rows));
  FView := AView;
  FDeclaration := TAtlasStyledText.Create(AView.Data.Declaration);
  FHot := -1;
  FMembers.Scroll := 0;
  mWidth := Max(BoundsRect.Width, PreferredWidth);
  PrepareDoc(mWidth);
  mArea := WorkAreaAt(BoundsRect.TopLeft);
  mHeight := Max(BoundsRect.Height, FitHeight(mWidth, mArea.Bottom - BoundsRect.Top - Scale(cBottomMargin)));
  mHeight := Min(mHeight, Max(mArea.Bottom - BoundsRect.Top, Scale(cMinUpdateHeight)));
  mBounds := TRect.Create(BoundsRect.TopLeft, mWidth, mHeight);
  ShowAt(mBounds);
  Invalidate;
end;

end.
