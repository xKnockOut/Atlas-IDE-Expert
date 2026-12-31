/// <summary>Kachel „Testergebnisse“ des Moduls Tracker, selbst gezeichnet, ohne Open Tools API.</summary>
/// <remarks>
/// Kachel „Testergebnisse“ des Moduls Tracker (#763; Kachel
/// über Atlas.IDE.Base.Foundation.WelcomeTiles), ohne Open Tools API. Selbst
/// gezeichnet:
///   ● Atlas.Tests  [2 fehlgeschlagen]  412 ok · 3 übersprungen · 18,4 s · 19:41
///     ● Jenkins #482 · 2 fehlgeschlagen · vor 40 Min. · main   lokal grün, Server rot
///   ● Kasse.Tests  [alle 57 ok]        2,1 s · gestern
///   ┃ Atlas.Core.Index.Tests.TIndexTests.FindsDeclarations
///   ┃ Erwartet 3 Deklarationen, gefunden 0 · Atlas.Core.Index.Tests.pas:214
///   ┃ Atlas.Server.Tests.TServerTests.Startet                       [Server]
///   Langsamste Tests
///     2,4 s  Atlas.Core.Index.Tests.TIndexTests.Builds
///   [Fehlgeschlagene erneut ausführen] [Im Debugger] [Vergleichen] [Im Browser]
/// Je Projekt eine Zeile mit Ampel und Marke (lokaler Lauf), darunter bei
/// eingetragenem Build-Server die Zeile des letzten Builds; „Stand vom …“, wenn
/// der letzte Abruf fehlschlug. Unter den Zeilen die Fehlschläge des gewählten
/// Projekts (Klick auf eine Zeile wählt), Server-Fehlschläge mit Marke
/// „Server“. Klick wählt einen Fehlschlag (für „Im Debugger“ und „Vergleichen“; diesen Knopf gibt es nur,
/// wenn der Fehlschlag erwarteten und erhaltenen Wert hat, #1779), Doppelklick
/// öffnet den Test. Darunter die langsamsten Tests des lokalen Laufs (#1772,
/// mit tests.showDuration); Doppelklick öffnet den Test. Kontextmenü: Build-Server jetzt abfragen, Zugang zum
/// Build-Server hinterlegen, Projekt öffnen.
/// Texte (Hosting.TestResults.Text), Raster, Trefferflächen und die Folgen eines Klicks
/// (Hosting.TestResults.Choices) entscheiden Units ohne Fenster; Zeichnen (TAtlasTrackerTestResultsPainter) und
/// Kontextmenü (TAtlasTrackerTestResultsMenu) sind eigene Klassen. Daten und Aktionen
/// kommen über IAtlasTestResultsSource aus dem Feature; Aktionen gehen über
/// die Nachrichtenschleife, weil die Quelle die Kachel daraufhin neu füllt.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.TestResults;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Menus,
  Vcl.Graphics,
  Atlas.Vcl.Theme.Canvas,
  Atlas.IDE.Tracker.Issues.Hosting.TileView,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults.Choices,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults.Text,
  Atlas.IDE.Tracker.Issues.Contract.TestResults,
  Atlas.IDE.Tracker.Issues.Contract.TestResultsView;

type
  TAtlasTrackerTestResultsView = class;

  /// <summary>Raster, Zeichnen und Trefferflächen der Kachel.</summary>
  TAtlasTrackerTestResultsPainter = class
  public const
    cIndent = TAtlasTestResultsLayout.cIndent;
    cDotSize = 10;
    cLineHeight = TAtlasTestResultsLayout.cLineHeight;
    cCiLineHeight = TAtlasTestResultsLayout.cCiLineHeight;
    cRowGap = TAtlasTestResultsLayout.cRowGap;
    cFailureHeight = TAtlasTestResultsLayout.cFailureHeight;
    cMoreHeight = TAtlasTestResultsLayout.cMoreHeight;
    /// <summary>Höhe eines der langsamsten Tests und Breite der Spalte mit der Dauer (#1772).</summary>
    cSlowHeight = TAtlasTestResultsLayout.cSlowHeight;
    cSlowDurationWidth = 64;
    cButtonsHeight = TAtlasTestResultsLayout.cButtonsHeight;
    cButtonHeight = 24;
    cButtonPadding = 10;
    cPillHeight = 18;
    cPillPadding = 6;
    cBarWidth = 3;
    /// <summary>Abstand zwischen Elementen einer Zeile.</summary>
    cGap = 8;
    cSmallGap = 4;
    /// <summary>Ampel: Abstand nach oben und zum Namen.</summary>
    cDotTop = 6;
    cDotGap = 6;
    /// <summary>Kleiner Punkt der Zeile des Build-Servers.</summary>
    cCiDotTop = 5;
    cMonoTop = 3;
    /// <summary>Fehlschlag: Höhe der Zeile mit dem Testnamen und Unterkante der Meldung.</summary>
    cTestHeight = 18;
    cDetailBottom = 34;
    cCorner = 6;
    cMonoFont = 'Consolas';
  private
    FOwner: TAtlasTrackerTestResultsView;
    FButtonRects: array[TAtlasTestResultsButton] of TRect;
    /// <summary>AValue auf die Bildschirmauflösung skaliert.</summary>
    function Scaled(AValue: Integer): Integer;
    /// <summary>Raster zum gezeigten Stand.</summary>
    function Layout: TAtlasTestResultsLayout;
    /// <summary>Rechte Grenze der Zeichenfläche.</summary>
    function Limit: Integer;
    /// <summary>Punkt der Farbe AColor in AArea zeichnen.</summary>
    procedure PaintDot(ACanvas: TCanvas; const AArea: TRect; AColor: TColor);
    /// <summary>Marke mit weißer Schrift; Ergebnis ist ihre Fläche.</summary>
    function PaintPill(ACanvas: TCanvas; ALeft, ATop: Integer; const AText: string; AColor: TColor): TRect;
    /// <summary>Gewählte Zeile AIndex bei ATop mit einem Balken markieren.</summary>
    procedure PaintSelection(ACanvas: TCanvas; AIndex, ATop: Integer);
    /// <summary>Lokale Zeile des Projekts AIndex zeichnen.</summary>
    procedure PaintLocalLine(ACanvas: TCanvas; AIndex: Integer; ANowUtc: TDateTime);
    /// <summary>Zeile des Build-Servers zum Projekt AIndex zeichnen.</summary>
    procedure PaintCiLine(ACanvas: TCanvas; AIndex: Integer; ANowUtc: TDateTime);
    /// <summary>Widerspruch zwischen lokal und Server zur Zeile ARow ab ALeft zeichnen.</summary>
    procedure PaintMismatch(ACanvas: TCanvas; const ARow: TAtlasTestRow; ALeft, ATop: Integer);
    /// <summary>Fehlschlag AIndex zeichnen.</summary>
    procedure PaintFailure(ACanvas: TCanvas; AIndex: Integer);
    /// <summary>Schalter AButton ab ALeft zeichnen; ALeft rückt weiter.</summary>
    procedure PaintButton(ACanvas: TCanvas; AButton: TAtlasTestResultsButton; var ALeft: Integer);
    /// <summary>Schalter zeichnen.</summary>
    procedure PaintButtons(ACanvas: TCanvas);
    /// <summary>Text ohne Projekte zeichnen.</summary>
    procedure PaintEmpty(ACanvas: TCanvas);
    /// <summary>Hinweis auf weitere Fehlschläge zeichnen.</summary>
    procedure PaintMore(ACanvas: TCanvas);
    /// <summary>Überschrift „Langsamste Tests“ und je Test Dauer und Name (#1772).</summary>
    procedure PaintSlowest(ACanvas: TCanvas);
    /// <summary>Schalter an APoint.</summary>
    function ButtonHit(const APoint: TPoint): TAtlasTestResultsHit;
  public
    /// <summary>Zeichnet die Kachel AOwner.</summary>
    constructor Create(AOwner: TAtlasTrackerTestResultsView);
    /// <summary>Kachel auf ACanvas zeichnen.</summary>
    procedure Paint(ACanvas: TCanvas);
    /// <summary>Treffer an AX, AY.</summary>
    function HitTest(AX, AY: Integer): TAtlasTestResultsHit;
    /// <summary>Höhe der Kachel ohne Titelzeile.</summary>
    function Height: Integer;
    /// <summary>Farbe der Ampel ALevel.</summary>
    class function LevelColor(ALevel: TAtlasTestLevel): TColor; static;
  end;

  /// <summary>Kontextmenü: Build-Server jetzt abfragen, Zugang hinterlegen, Projekt öffnen.</summary>
  TAtlasTrackerTestResultsMenu = class
  private
    FOwner: TAtlasTrackerTestResultsView;
    FMenu: TPopupMenu;
    FQueryItem: TMenuItem;
    FCredentialsItem: TMenuItem;
    FOpenItem: TMenuItem;
    FMenuRow: Integer;
    /// <summary>Eintrag ACaption mit Klick AClick anlegen.</summary>
    function AddItem(const ACaption: string; const AClick: TNotifyEvent): TMenuItem;
    /// <summary>Menü öffnet sich: Zeile unter der Maus merken.</summary>
    procedure MenuPopup(Sender: TObject);
    /// <summary>Eintrag AKind für die Zeile des Menüs ausführen.</summary>
    procedure Send(AKind: TAtlasTestResultsActionKind);
    /// <summary>Build-Server jetzt fragen.</summary>
    procedure QueryClick(Sender: TObject);
    /// <summary>Zugang eintragen.</summary>
    procedure CredentialsClick(Sender: TObject);
    /// <summary>Projekt öffnen.</summary>
    procedure OpenClick(Sender: TObject);
  public
    /// <summary>Kontextmenü der Kachel AOwner.</summary>
    constructor Create(AOwner: TAtlasTrackerTestResultsView);
    /// <summary>Menü.</summary>
    property Menu: TPopupMenu read FMenu;
    /// <summary>Eintrag Abfrage.</summary>
    property QueryItem: TMenuItem read FQueryItem;
    /// <summary>Eintrag Zugang.</summary>
    property CredentialsItem: TMenuItem read FCredentialsItem;
    /// <summary>Eintrag Öffnen.</summary>
    property OpenItem: TMenuItem read FOpenItem;
    /// <summary>Zeile, zu der das Menü gehört.</summary>
    property MenuRow: Integer read FMenuRow write FMenuRow;
  end;

  TAtlasTrackerTestResultsView = class(TAtlasTrackerTileView)
  private
    FSource: IAtlasTestResultsSource;
    FBox: TAtlasStyledCanvas;
    FView: TAtlasTestResultsView;
    FFailure: Integer;
    FPainter: TAtlasTrackerTestResultsPainter;
    FMenus: TAtlasTrackerTestResultsMenu;
    FHintKey: string;
    FLastMouse: TPoint;
    FDoubleDown: Boolean;
    /// <summary>Quelle AValue setzen.</summary>
    procedure SetSource(const AValue: IAtlasTestResultsSource);
    /// <summary>Kachel zeichnen.</summary>
    procedure BoxPaint(Sender: TObject);
    /// <summary>Maus bewegt: Zeiger und Hinweis nachführen.</summary>
    procedure BoxMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
    /// <summary>Maustaste gedrückt: Stelle und Doppelklick merken.</summary>
    procedure BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; AX, AY: Integer);
    /// <summary>Klick ausführen; der zweite Klick eines Doppelklicks nicht.</summary>
    procedure BoxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; AX, AY: Integer);
    /// <summary>Doppelklick ausführen.</summary>
    procedure BoxDblClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function BodyHeight: Integer; override;
    procedure UpdateContent; override;
    /// <summary>Treffer an AX, AY.</summary>
    function HitTest(AX, AY: Integer): TAtlasTestResultsHit;
    /// <summary>Klick wie mit der Maus (auch für Tests): Zeile wählen, Fehlschlag wählen, Schaltfläche.</summary>
    procedure ClickAt(const AHit: TAtlasTestResultsHit);
    /// <summary>Doppelklick: auf einem Fehlschlag den Test öffnen, auf einer Zeile das Projekt.</summary>
    procedure DoubleClickAt(const AHit: TAtlasTestResultsHit);
    /// <summary>Stand der Kachel mit den Antworten auf Klicks.</summary>
    function Choice: TAtlasTestResultsChoice;
    /// <summary>AAction ausführen: Fehlschlag sofort wählen, alles andere nach dem eigenen Ereignis.</summary>
    procedure Execute(const AAction: TAtlasTestResultsAction);
    /// <summary>Quelle der Kachel.</summary>
    property Source: IAtlasTestResultsSource read FSource write SetSource;
    /// <summary>Gezeigter Stand.</summary>
    property View: TAtlasTestResultsView read FView;
    /// <summary>Gewählter Fehlschlag in der Liste; -1 = keiner (Im Debugger nimmt dann den ersten lokalen).
    /// </summary>
    property Failure: Integer read FFailure write FFailure;
    /// <summary>Zeichenfläche.</summary>
    property PaintBox: TAtlasStyledCanvas read FBox;
    /// <summary>Zeichnen.</summary>
    property Painter: TAtlasTrackerTestResultsPainter read FPainter;
    /// <summary>Kontextmenü.</summary>
    property Menus: TAtlasTrackerTestResultsMenu read FMenus;
  end;

implementation

uses
  System.UITypes,
  Vcl.Forms,
  Vcl.Themes,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Vcl.Theme.Service;

const
  // Dieselben Töne wie die Marken im Bereich „Projekte“: lesbar im hellen und im dunklen Thema.
  cPassedColor = TColor($0043A02E);
  cWarningColor = TColor($001A8CC9);
  cFailedColor = TColor($002E22CF);
  cUnknownColor = TColor($00817666);

{ TAtlasTrackerTestResultsPainter }

constructor TAtlasTrackerTestResultsPainter.Create(AOwner: TAtlasTrackerTestResultsView);
begin
  inherited Create;
  FOwner := AOwner;
end;

function TAtlasTrackerTestResultsPainter.Scaled(AValue: Integer): Integer;
begin
  Result := FOwner.ScaleValue(AValue);
end;

function TAtlasTrackerTestResultsPainter.Layout: TAtlasTestResultsLayout;
begin
  Result := TAtlasTestResultsLayout.Create(FOwner.View,
    function(AValue: Integer): Integer
    begin
      Result := Scaled(AValue);
    end);
end;

function TAtlasTrackerTestResultsPainter.Limit: Integer;
begin
  Result := FOwner.PaintBox.Width - Scaled(cIndent);
end;

procedure TAtlasTrackerTestResultsPainter.PaintDot(ACanvas: TCanvas; const AArea: TRect; AColor: TColor);
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := AColor;
  ACanvas.Pen.Color := AColor;
  ACanvas.Ellipse(AArea.Left, AArea.Top, AArea.Right, AArea.Bottom);
  ACanvas.Brush.Style := bsClear;
end;

function TAtlasTrackerTestResultsPainter.PaintPill(ACanvas: TCanvas; ALeft, ATop: Integer; const AText: string;
  AColor: TColor): TRect;
var
  mRadius: Integer;
begin
  Result := Rect(ALeft, ATop, ALeft + ACanvas.TextWidth(AText) + 2 * Scaled(cPillPadding), ATop + Scaled(cPillHeight));
  mRadius := Scaled(cPillHeight);
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := AColor;
  ACanvas.Pen.Color := AColor;
  ACanvas.RoundRect(Result.Left, Result.Top, Result.Right, Result.Bottom, mRadius, mRadius);
  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Color := clWhite;
  ACanvas.TextOut(Result.Left + Scaled(cPillPadding), Result.Top + (Result.Height - ACanvas.TextHeight(AText)) div 2,
    AText);
end;

procedure TAtlasTrackerTestResultsPainter.PaintSelection(ACanvas: TCanvas; AIndex, ATop: Integer);
begin
  // Gewählte Zeile mit einem Balken in der Markierungsfarbe des Themas (wie „Projekte“, #758).
  if (AIndex = FOwner.View.Selected) and (Length(FOwner.View.Rows) > 1) then
  begin
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Brush.Color := TAtlasUiTheme.SystemColor(FOwner, clHighlight);
    ACanvas.FillRect(Rect(0, ATop, Scaled(cBarWidth), ATop + Layout.RowHeight(AIndex) - Scaled(cRowGap)));
  end;
end;

procedure TAtlasTrackerTestResultsPainter.PaintLocalLine(ACanvas: TCanvas; AIndex: Integer; ANowUtc: TDateTime);
var
  mRow: TAtlasTestRow;
  mTop, mLeft, mDot: Integer;
  mText: string;
  mLevel: TAtlasTestLevel;
begin
  mRow := FOwner.View.Rows[AIndex];
  mTop := Layout.RowTop(AIndex);
  mLeft := Scaled(cIndent);
  mDot := Scaled(cDotSize);
  PaintSelection(ACanvas, AIndex, mTop);
  // Ampel des lokalen Laufs (ohne lokalen Lauf die des Servers).
  mLevel := mRow.CiLevel;
  if mRow.Local.Known then
  begin
    mLevel := mRow.LocalLevel;
  end;
  PaintDot(ACanvas, Rect(mLeft, mTop + Scaled(cDotTop), mLeft + mDot, mTop + Scaled(cDotTop) + mDot),
    LevelColor(mLevel));
  Inc(mLeft, mDot + Scaled(cDotGap));
  ACanvas.Font.Assign(FOwner.Font);
  ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clWindowText);
  ACanvas.Font.Style := [fsBold];
  ACanvas.TextRect(Rect(mLeft, mTop + Scaled(2), Limit, mTop + Scaled(cLineHeight)), mLeft, mTop + Scaled(2),
    mRow.Name);
  Inc(mLeft, ACanvas.TextWidth(mRow.Name) + Scaled(cGap));
  ACanvas.Font.Style := [];
  // Marke des lokalen Laufs.
  if mRow.Local.Known and (mLeft < Limit) then
  begin
    ACanvas.Font.Size := FOwner.Font.Size - 1;
    mLeft := PaintPill(ACanvas, mLeft, mTop + Scaled(2), TAtlasTrackerTestResultsText.PillText(mRow),
      LevelColor(mRow.LocalLevel)).Right + Scaled(cGap);
    ACanvas.Font.Size := FOwner.Font.Size;
  end;
  // Zahlen, Dauer und Zeit in gedämpfter Schrift.
  mText := TAtlasTrackerTestResultsText.LocalText(mRow, ANowUtc);
  if (mText <> '') and (mLeft < Limit) then
  begin
    ACanvas.Font.Name := cMonoFont;
    ACanvas.Font.Size := FOwner.Font.Size - 1;
    ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
    ACanvas.TextRect(Rect(mLeft, mTop + Scaled(cMonoTop), Limit, mTop + Scaled(cLineHeight)), mLeft,
      mTop + Scaled(cMonoTop), mText);
  end;
  ACanvas.Font.Assign(FOwner.Font);
end;

procedure TAtlasTrackerTestResultsPainter.PaintCiLine(ACanvas: TCanvas; AIndex: Integer; ANowUtc: TDateTime);
var
  mRow: TAtlasTestRow;
  mTop, mLeft, mDot: Integer;
  mText: string;
begin
  mRow := FOwner.View.Rows[AIndex];
  if not mRow.HasCi then
  begin
    Exit;
  end;
  // Zeile des Build-Servers: kleiner Punkt, Text, Abweichung hervorgehoben.
  mTop := Layout.RowTop(AIndex) + Scaled(cLineHeight);
  mDot := Scaled(cDotSize);
  mLeft := Scaled(cIndent) + mDot + Scaled(cDotGap);
  PaintDot(ACanvas, Rect(mLeft, mTop + Scaled(cCiDotTop), mLeft + mDot - Scaled(2),
    mTop + Scaled(cCiDotTop) + mDot - Scaled(2)),
    LevelColor(mRow.CiLevel));
  Inc(mLeft, mDot + Scaled(cSmallGap));
  ACanvas.Font.Assign(FOwner.Font);
  ACanvas.Font.Size := FOwner.Font.Size - 1;
  ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
  mText := TAtlasTrackerTestResultsText.CiText(mRow, ANowUtc);
  ACanvas.TextRect(Rect(mLeft, mTop + Scaled(1), Limit, mTop + Scaled(cCiLineHeight)), mLeft, mTop + Scaled(1), mText);
  PaintMismatch(ACanvas, mRow, mLeft + ACanvas.TextWidth(mText) + Scaled(10), mTop);
  ACanvas.Font.Assign(FOwner.Font);
end;

procedure TAtlasTrackerTestResultsPainter.PaintMismatch(ACanvas: TCanvas; const ARow: TAtlasTestRow; ALeft,
  ATop: Integer);
var
  mText: string;
begin
  mText := TAtlasTrackerTestResultsText.MismatchText(ARow.Mismatch);
  if (mText = '') or (ALeft >= Limit) then
  begin
    Exit;
  end;
  ACanvas.Font.Style := [fsBold];
  if ARow.Mismatch = TAtlasTestMismatch.LocalGreenServerRed then
  begin
    ACanvas.Font.Color := LevelColor(TAtlasTestLevel.Failed);
  end
  else
  begin
    ACanvas.Font.Color := LevelColor(TAtlasTestLevel.Warning);
  end;
  ACanvas.TextRect(Rect(ALeft, ATop + Scaled(1), Limit, ATop + Scaled(cCiLineHeight)), ALeft, ATop + Scaled(1), mText);
end;

procedure TAtlasTrackerTestResultsPainter.PaintFailure(ACanvas: TCanvas; AIndex: Integer);
var
  mItem: TAtlasTestFailureItem;
  mTop, mLeft, mLimit: Integer;
begin
  mItem := FOwner.View.Failures[AIndex];
  mTop := Layout.FailureTop(AIndex);
  mLeft := Scaled(cIndent);
  mLimit := Limit;
  ACanvas.Brush.Style := bsSolid;
  if AIndex = FOwner.Failure then
  begin
    ACanvas.Brush.Color := TAtlasUiTheme.SystemColor(FOwner, clBtnFace);
    ACanvas.FillRect(Rect(mLeft, mTop, mLimit, mTop + Scaled(cFailureHeight) - Scaled(cSmallGap)));
  end;
  // Roter Balken links.
  ACanvas.Brush.Color := LevelColor(TAtlasTestLevel.Failed);
  ACanvas.FillRect(Rect(mLeft, mTop, mLeft + Scaled(cBarWidth), mTop + Scaled(cFailureHeight) - Scaled(cSmallGap)));
  ACanvas.Brush.Style := bsClear;
  Inc(mLeft, Scaled(cBarWidth) + Scaled(cGap));
  // Marke „Server“ rechts.
  if mItem.Server then
  begin
    ACanvas.Font.Assign(FOwner.Font);
    ACanvas.Font.Size := FOwner.Font.Size - 2;
    mLimit := PaintPill(ACanvas, mLimit - ACanvas.TextWidth(TAtlasTrackerTestResultsText.ServerTag) -
      2 * Scaled(cPillPadding), mTop + Scaled(2), TAtlasTrackerTestResultsText.ServerTag,
      LevelColor(TAtlasTestLevel.Unknown)).Left - Scaled(cDotGap);
  end;
  ACanvas.Font.Assign(FOwner.Font);
  ACanvas.Font.Name := cMonoFont;
  ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clWindowText);
  ACanvas.TextRect(Rect(mLeft, mTop + Scaled(1), mLimit, mTop + Scaled(cTestHeight)), mLeft, mTop + Scaled(1),
    mItem.Test);
  ACanvas.Font.Assign(FOwner.Font);
  ACanvas.Font.Size := FOwner.Font.Size - 1;
  ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
  ACanvas.TextRect(Rect(mLeft, mTop + Scaled(cTestHeight), Limit, mTop + Scaled(cDetailBottom)), mLeft,
    mTop + Scaled(cTestHeight),
    TAtlasTrackerTestResultsText.FailureDetail(mItem));
  ACanvas.Font.Assign(FOwner.Font);
end;

procedure TAtlasTrackerTestResultsPainter.PaintButton(ACanvas: TCanvas; AButton: TAtlasTestResultsButton;
  var ALeft: Integer);
var
  mText: string;
  mArea: TRect;
  mTop: Integer;
  mEnabled: Boolean;
begin
  mText := TAtlasTrackerTestResultsText.ButtonText(AButton);
  mTop := Layout.ButtonsTop + (Scaled(cButtonsHeight) - Scaled(cButtonHeight)) div 2;
  mArea := Rect(ALeft, mTop, ALeft + ACanvas.TextWidth(mText) + 2 * Scaled(cButtonPadding),
    mTop + Scaled(cButtonHeight));
  FButtonRects[AButton] := mArea;
  mEnabled := FOwner.Choice.ButtonEnabled(AButton);
  // „Fehlgeschlagene erneut ausführen“ ist die Hauptaktion.
  if (AButton = TAtlasTestResultsButton.Rerun) and mEnabled then
  begin
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Brush.Color := TAtlasUiTheme.SystemColor(FOwner, clHighlight);
    ACanvas.Pen.Color := TAtlasUiTheme.SystemColor(FOwner, clHighlight);
    ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clHighlightText);
  end
  else
  begin
    ACanvas.Brush.Style := bsClear;
    ACanvas.Pen.Color := TAtlasUiTheme.SystemColor(FOwner, clBtnShadow);
    ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
    if mEnabled then
    begin
      ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clWindowText);
    end;
  end;
  ACanvas.RoundRect(mArea.Left, mArea.Top, mArea.Right, mArea.Bottom, Scaled(cCorner), Scaled(cCorner));
  ACanvas.Brush.Style := bsClear;
  ACanvas.TextOut(mArea.Left + (mArea.Width - ACanvas.TextWidth(mText)) div 2,
    mArea.Top + (mArea.Height - ACanvas.TextHeight(mText)) div 2, mText);
  ALeft := mArea.Right + Scaled(cGap);
end;

procedure TAtlasTrackerTestResultsPainter.PaintButtons(ACanvas: TCanvas);
var
  mButton: TAtlasTestResultsButton;
  mLeft: Integer;
begin
  mLeft := Scaled(cIndent);
  ACanvas.Font.Assign(FOwner.Font);
  for mButton := Low(TAtlasTestResultsButton) to High(TAtlasTestResultsButton) do
  begin
    FButtonRects[mButton] := TRect.Empty;
    if FOwner.Choice.ButtonVisible(mButton) then
    begin
      PaintButton(ACanvas, mButton, mLeft);
    end;
  end;
end;

procedure TAtlasTrackerTestResultsPainter.PaintEmpty(ACanvas: TCanvas);
begin
  ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
  ACanvas.TextRect(Rect(Scaled(cIndent), Scaled(cSmallGap), Limit, Height), Scaled(cIndent), Scaled(cSmallGap),
    TAtlasTrackerTestResultsText.EmptyText);
end;

procedure TAtlasTrackerTestResultsPainter.PaintMore(ACanvas: TCanvas);
begin
  if FOwner.View.More > 0 then
  begin
    ACanvas.Font.Assign(FOwner.Font);
    ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
    ACanvas.TextOut(Scaled(cIndent) + Scaled(cBarWidth) + Scaled(cGap),
      Layout.FailureTop(Length(FOwner.View.Failures)) + Scaled(1),
      TAtlasTrackerTestResultsText.MoreText(FOwner.View.More));
  end;
end;

procedure TAtlasTrackerTestResultsPainter.PaintSlowest(ACanvas: TCanvas);
var
  mIndex, mLeft, mTop: Integer;
begin
  if Length(FOwner.View.Slowest) = 0 then
  begin
    Exit;
  end;
  mLeft := Scaled(cIndent) + Scaled(cBarWidth) + Scaled(cGap);
  ACanvas.Font.Assign(FOwner.Font);
  ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
  ACanvas.TextOut(Scaled(cIndent), Layout.SlowTop(0) - Scaled(cMoreHeight) + Scaled(1),
    TAtlasTrackerTestResultsText.SlowestTitle);
  for mIndex := 0 to High(FOwner.View.Slowest) do
  begin
    mTop := Layout.SlowTop(mIndex) + Scaled(1);
    ACanvas.Font.Assign(FOwner.Font);
    ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
    ACanvas.TextOut(mLeft, mTop, TAtlasTrackerTestResultsText.SlowDuration(FOwner.View.Slowest[mIndex]));
    ACanvas.Font.Name := cMonoFont;
    ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clWindowText);
    ACanvas.TextRect(Rect(mLeft + Scaled(cSlowDurationWidth), mTop, Limit, mTop + Scaled(cSlowHeight)),
      mLeft + Scaled(cSlowDurationWidth), mTop, FOwner.View.Slowest[mIndex].Test);
  end;
  ACanvas.Font.Assign(FOwner.Font);
end;

function TAtlasTrackerTestResultsPainter.ButtonHit(const APoint: TPoint): TAtlasTestResultsHit;
var
  mButton: TAtlasTestResultsButton;
begin
  Result := TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.None, -1);
  for mButton := Low(TAtlasTestResultsButton) to High(TAtlasTestResultsButton) do
  begin
    if not FButtonRects[mButton].IsEmpty and FButtonRects[mButton].Contains(APoint) then
    begin
      Result := TAtlasTestResultsHit.OfButton(mButton);
    end;
  end;
end;

procedure TAtlasTrackerTestResultsPainter.Paint(ACanvas: TCanvas);
var
  mIndex: Integer;
  mStamp: TDateTime;
begin
  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Assign(FOwner.Font);
  if FOwner.View.Empty then
  begin
    PaintEmpty(ACanvas);
    Exit;
  end;
  mStamp := TAtlasTrackerTestResultsText.NowUtc;
  for mIndex := 0 to High(FOwner.View.Rows) do
  begin
    PaintLocalLine(ACanvas, mIndex, mStamp);
    PaintCiLine(ACanvas, mIndex, mStamp);
  end;
  for mIndex := 0 to High(FOwner.View.Failures) do
  begin
    PaintFailure(ACanvas, mIndex);
  end;
  PaintMore(ACanvas);
  PaintSlowest(ACanvas);
  PaintButtons(ACanvas);
end;

function TAtlasTrackerTestResultsPainter.HitTest(AX, AY: Integer): TAtlasTestResultsHit;
begin
  Result := Layout.Hit(AY);
  if (Result.Kind = TAtlasTestResultsHitKind.None) and not FOwner.View.Empty then
  begin
    Result := ButtonHit(Point(AX, AY));
  end;
end;

function TAtlasTrackerTestResultsPainter.Height: Integer;
begin
  Result := Layout.Height;
end;

class function TAtlasTrackerTestResultsPainter.LevelColor(ALevel: TAtlasTestLevel): TColor;
begin
  case ALevel of
    TAtlasTestLevel.Passed:
      begin
        Result := cPassedColor;
      end;
    TAtlasTestLevel.Warning:
      begin
        Result := cWarningColor;
      end;
    TAtlasTestLevel.Failed:
      begin
        Result := cFailedColor;
      end;
  else
    Result := cUnknownColor;
  end;
end;

{ TAtlasTrackerTestResultsMenu }

constructor TAtlasTrackerTestResultsMenu.Create(AOwner: TAtlasTrackerTestResultsView);
begin
  inherited Create;
  FOwner := AOwner;
  FMenuRow := -1;
  FMenu := TPopupMenu.Create(AOwner);
  FMenu.OnPopup := MenuPopup;
  FQueryItem := AddItem(TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsQueryNow), QueryClick);
  FCredentialsItem := AddItem(TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.CiLoginCommand), CredentialsClick);
  FOpenItem := AddItem(TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsOpenProject), OpenClick);
end;

function TAtlasTrackerTestResultsMenu.AddItem(const ACaption: string; const AClick: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(FMenu);
  Result.Caption := ACaption;
  Result.OnClick := AClick;
  FMenu.Items.Add(Result);
end;

procedure TAtlasTrackerTestResultsMenu.MenuPopup(Sender: TObject);
var
  mPosition: TPoint;
  mChoice: TAtlasTestResultsChoice;
begin
  mPosition := FOwner.PaintBox.ScreenToClient(FMenu.PopupPoint);
  mChoice := FOwner.Choice;
  FMenuRow := mChoice.MenuRow(FOwner.HitTest(mPosition.X, mPosition.Y));
  FQueryItem.Visible := mChoice.MenuShows(TAtlasTestResultsActionKind.Query, FMenuRow);
  FCredentialsItem.Visible := mChoice.MenuShows(TAtlasTestResultsActionKind.Credentials, FMenuRow);
  FOpenItem.Enabled := mChoice.MenuShows(TAtlasTestResultsActionKind.OpenProject, FMenuRow);
end;

procedure TAtlasTrackerTestResultsMenu.Send(AKind: TAtlasTestResultsActionKind);
begin
  FOwner.Execute(FOwner.Choice.MenuAction(AKind, FMenuRow));
end;

procedure TAtlasTrackerTestResultsMenu.QueryClick(Sender: TObject);
begin
  Send(TAtlasTestResultsActionKind.Query);
end;

procedure TAtlasTrackerTestResultsMenu.CredentialsClick(Sender: TObject);
begin
  Send(TAtlasTestResultsActionKind.Credentials);
end;

procedure TAtlasTrackerTestResultsMenu.OpenClick(Sender: TObject);
begin
  Send(TAtlasTestResultsActionKind.OpenProject);
end;

{ TAtlasTrackerTestResultsView }

constructor TAtlasTrackerTestResultsView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FFailure := -1;
  FView := Default(TAtlasTestResultsView);
  FView.Selected := -1;
  FPainter := TAtlasTrackerTestResultsPainter.Create(Self);
  FBox := TAtlasStyledCanvas.Create(Self);
  FBox.Parent := Self;
  FBox.Align := alClient;
  FBox.ShowHint := True;
  FBox.OnPaint := BoxPaint;
  FBox.OnMouseMove := BoxMouseMove;
  FBox.OnMouseDown := BoxMouseDown;
  FBox.OnMouseUp := BoxMouseUp;
  FBox.OnDblClick := BoxDblClick;
  FMenus := TAtlasTrackerTestResultsMenu.Create(Self);
  FBox.PopupMenu := FMenus.Menu;
end;

destructor TAtlasTrackerTestResultsView.Destroy;
begin
  // Steuerelemente und Menü gehören der Ansicht (Owner) und gehen mit inherited; die Helfer nur sich selbst.
  FreeAndNil(FMenus);
  FreeAndNil(FPainter);
  inherited;
end;

procedure TAtlasTrackerTestResultsView.SetSource(const AValue: IAtlasTestResultsSource);
begin
  FSource := AValue;
  SourceChanged(FSource);
end;

function TAtlasTrackerTestResultsView.BodyHeight: Integer;
begin
  Result := FPainter.Height;
end;

procedure TAtlasTrackerTestResultsView.UpdateContent;
var
  mOldHeight: Integer;
  mOldProject, mOldTest: string;
  mRow: TAtlasTestRow;
begin
  if not HasWindow then
  begin
    Exit;
  end;
  mOldHeight := BodyHeight;
  mOldProject := '';
  if FView.SelectedRow(mRow) then
  begin
    mOldProject := mRow.Project;
  end;
  mOldTest := '';
  if (FFailure >= 0) and (FFailure <= High(FView.Failures)) then
  begin
    mOldTest := FView.Failures[FFailure].Test;
  end;
  FView := Default(TAtlasTestResultsView);
  FView.Selected := -1;
  if FSource <> nil then
  begin
    FView := FSource.View;
  end;
  // Die Auswahl folgt dem Test, nicht seinem Platz: Ein neuer Lauf ordnet die Liste anders. Anderes Projekt gewählt
  // oder Test nicht mehr dabei: Auswahl aufheben.
  FFailure := -1;
  if (mOldTest <> '') and FView.SelectedRow(mRow) and SameText(mRow.Project, mOldProject) then
  begin
    FFailure := FView.FailureIndex(mOldTest);
  end;
  FHintKey := '';
  FBox.Invalidate;
  inherited;
  if mOldHeight <> BodyHeight then
  begin
    HeightChanged;
  end;
end;

procedure TAtlasTrackerTestResultsView.BoxPaint(Sender: TObject);
begin
  FPainter.Paint(FBox.Canvas);
end;

procedure TAtlasTrackerTestResultsView.BoxMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
var
  mHit: TAtlasTestResultsHit;
  mKey: string;
begin
  mHit := HitTest(AX, AY);
  FBox.Cursor := crDefault;
  if mHit.Reacts then
  begin
    FBox.Cursor := crHandPoint;
  end;
  mKey := IntToStr(Ord(mHit.Kind)) + ':' + IntToStr(mHit.Index);
  if mKey <> FHintKey then
  begin
    FHintKey := mKey;
    FBox.Hint := Choice.Hint(mHit);
    Application.CancelHint;
  end;
end;

procedure TAtlasTrackerTestResultsView.BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; AX,
  AY: Integer);
begin
  FLastMouse := Point(AX, AY);
  FDoubleDown := ssDouble in Shift;
end;

procedure TAtlasTrackerTestResultsView.BoxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; AX,
  AY: Integer);
begin
  // Der zweite Klick eines Doppelklicks löst nichts noch einmal aus: BoxDblClick öffnet.
  if (Button = mbLeft) and not FDoubleDown then
  begin
    ClickAt(HitTest(AX, AY));
  end;
  FDoubleDown := False;
end;

procedure TAtlasTrackerTestResultsView.BoxDblClick(Sender: TObject);
begin
  DoubleClickAt(HitTest(FLastMouse.X, FLastMouse.Y));
end;

function TAtlasTrackerTestResultsView.HitTest(AX, AY: Integer): TAtlasTestResultsHit;
begin
  Result := FPainter.HitTest(AX, AY);
end;

procedure TAtlasTrackerTestResultsView.ClickAt(const AHit: TAtlasTestResultsHit);
begin
  Execute(Choice.Click(AHit));
end;

procedure TAtlasTrackerTestResultsView.DoubleClickAt(const AHit: TAtlasTestResultsHit);
begin
  Execute(Choice.DoubleClick(AHit));
end;

function TAtlasTrackerTestResultsView.Choice: TAtlasTestResultsChoice;
begin
  Result := Default(TAtlasTestResultsChoice);
  Result.View := FView;
  Result.Failure := FFailure;
  Result.Source := FSource;
end;

procedure TAtlasTrackerTestResultsView.Execute(const AAction: TAtlasTestResultsAction);
var
  mAction: TAtlasTestResultsAction;
  mSource: IAtlasTestResultsSource;
begin
  if AAction.Kind = TAtlasTestResultsActionKind.None then
  begin
    Exit;
  end;
  if FFailure <> AAction.Failure then
  begin
    FFailure := AAction.Failure;
    FBox.Invalidate;
  end;
  if AAction.Kind <> TAtlasTestResultsActionKind.Choose then
  begin
    mAction := AAction;
    mSource := FSource;
    // Die Quelle füllt die Kachel danach neu: nicht im eigenen Maus- bzw. Menüereignis.
    TAtlasMainThread.ForceQueue(TAtlasFeature.Tracker,
      procedure
      begin
        mAction.Run(mSource);
      end);
  end;
end;

end.
