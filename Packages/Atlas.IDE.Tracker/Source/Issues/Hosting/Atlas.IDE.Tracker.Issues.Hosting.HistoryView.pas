/// <summary>Inhalt des Reiters „Verlauf“ im Fenster „Atlas-Issue“: Änderungen als Liste mit Umschalter und
/// „Ältere …“.</summary>
/// <remarks>
/// Reiter „Verlauf“ (#2451), reine VCL ohne Open Tools API. Die Steuerung gibt fertige Zeilen hinein, gefragt und
/// gefiltert wird nicht hier:
///   (•) Nur Felder  ( ) Alles
///   ─────────────────────────────────────────────────────────────────────
///   vor 2 Std.  (MM)  M. Muster   Zustand: Offen → In Arbeit      (alter Wert durchgestrichen)
///   vor 3 Tg.   (AB)  A. Beispiel  Label: Fehler → –               (entfernt)
///   ─────────────────────────────────────────────────────────────────────
///   [Ältere …]  Hinweis (Fehler, abgeschnitten)
/// Statt der Zeilen steht „Verlauf wird geladen …“, ein Hinweis oder „Noch keine Änderungen.“.
/// - Eine eigen gezeichnete TListBox: Pfeiltasten, Bild auf/ab und Mausrad kommen von Windows; der Text jedes Eintrags
///   steht auch in Items, damit die Sprachausgabe ihn liest.
/// - Kommen ältere Einträge dazu, hängt die Liste nur sie an: Bildlauf und Auswahl bleiben stehen. Andere Zeilen
///   (Filter, anderes Issue) beginnen von vorn.
/// - Gefüllt wird erst, wenn die Liste ein Fenster hat; ein Reiter, der noch nicht zu sehen war, hat keines.
/// - Der Tooltip nennt den genauen Zeitpunkt und den vollen Text der Zeile.
/// - Der Kreis mit den Initialen (TAtlasIssuePersonMark) ist eine eigene Zeichenstelle: Ein Bild der Person kann
///   später in dieselbe Fläche.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.HistoryView;

interface

uses
  Winapi.Messages,
  System.Types,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.History;

type
  /// <summary>Kreis mit den Initialen einer Person.</summary>
  TAtlasIssuePersonMark = class
  public
    /// <summary>Initialen aus dem Anzeige- bzw. Anmeldenamen; „?“ ohne beides.</summary>
    class function TextOf(const AUser: TAtlasTrackerUser): string; static;
    /// <summary>Kreis zu AUser in AArea (quadratisch) zeichnen; Schrifthöhe und -stil bleiben erhalten.</summary>
    class procedure Paint(ACanvas: TCanvas; const AArea: TRect; const AUser: TAtlasTrackerUser;
      const AColors: TAtlasColors); static;
  end;

  /// <summary>Gewünschte Breiten der Teile einer Zeile in Gerätepixeln; 0 = fehlt.</summary>
  TAtlasIssueHistoryWidths = record
    /// <summary>Relative Zeit, gleich für alle Zeilen.</summary>
    Time: Integer;
    /// <summary>Name der Person, gleich für alle Zeilen; belegt höchstens ein Viertel der Zeile.</summary>
    Name: Integer;
    /// <summary>Feld samt Doppelpunkt.</summary>
    What: Integer;
    /// <summary>Alter Wert.</summary>
    Before: Integer;
    /// <summary>Pfeil zwischen altem und neuem Wert.</summary>
    Arrow: Integer;
    /// <summary>Neuer Wert.</summary>
    After: Integer;
  end;

  /// <summary>Lage der Teile einer Zeile; ein leeres Rechteck wird nicht gezeichnet.</summary>
  TAtlasIssueHistoryCells = record
    /// <summary>Relative Zeit.</summary>
    Time: TRect;
    /// <summary>Kreis mit den Initialen.</summary>
    Mark: TRect;
    /// <summary>Name der Person.</summary>
    Name: TRect;
    /// <summary>Feld samt Doppelpunkt.</summary>
    What: TRect;
    /// <summary>Alter Wert.</summary>
    Before: TRect;
    /// <summary>Pfeil zwischen altem und neuem Wert.</summary>
    Arrow: TRect;
    /// <summary>Neuer Wert.</summary>
    After: TRect;
    /// <summary>Verteilt die Zeile ARow von links nach rechts mit dem Abstand AGap. Passen alter und neuer Wert nicht
    /// beide, teilen sie sich den Rest; ein kurzer Wert bleibt dabei ganz.</summary>
    class function Create(const ARow: TRect; const AWidths: TAtlasIssueHistoryWidths; AGap: Integer):
      TAtlasIssueHistoryCells; static;
  end;

  /// <summary>Liste der Änderungen, eigen gezeichnet.</summary>
  TAtlasIssueHistoryRows = class(TAtlasListBox)
  private
    /// <summary>Gezeigte Zeilen und Uhrzeit.</summary>
    FShown: TAtlasIssueHistoryShown;
    /// <summary>Text je Zeile für Items.</summary>
    FTexts: TArray<string>;
    /// <summary>Farben der Zeilen.</summary>
    FColors: TAtlasColors;
    /// <summary>Gemessene Breiten der Spalten Zeit und Name; gelten nur mit FMeasured.</summary>
    FColumns: TAtlasIssueHistoryWidths;
    /// <summary>FColumns passt zu Zeilen und Schrift.</summary>
    FMeasured: Boolean;
    /// <summary>Zeile, zu der Hint gehört; -1 ohne.</summary>
    FHintRow: Integer;
    /// <summary>Farben AColors übernehmen und neu zeichnen.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Items an FTexts angleichen: gleicher Anfang bleibt, der Rest kommt dazu; ohne Fenster nichts.
    /// </summary>
    procedure Fill;
    /// <summary>Zeilenhöhe aus Pixeldichte und Schrift.</summary>
    procedure UpdateRowHeight;
    /// <summary>Spalten Zeit und Name mit der Schrift von ACanvas messen.</summary>
    procedure MeasureColumns(ACanvas: TCanvas);
    /// <summary>Lage der Teile von ARow in AArea.</summary>
    function CellsOf(ACanvas: TCanvas; const ARow: TAtlasIssueActivityRow; const AArea: TRect):
      TAtlasIssueHistoryCells;
    /// <summary>Zeile AIndex für Windows zeichnen.</summary>
    procedure DrawRow(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    /// <summary>Schrift geändert: Zeilenhöhe und Spalten anpassen.</summary>
    procedure CMFontChanged(var AMessage: TMessage); message CM_FONTCHANGED;
  protected
    /// <summary>Mit dem Fenster kommen die Zeilen.</summary>
    procedure CreateWnd; override;
    /// <summary>Andere Pixeldichte: Zeilenhöhe anpassen.</summary>
    procedure ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean); override;
    /// <summary>Tooltip der Zeile unter der Maus setzen.</summary>
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
  public
    /// <summary>Leere Liste in hellen Farben.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeilen und Uhrzeit aus AShown zeigen.</summary>
    procedure ShowRows(const AShown: TAtlasIssueHistoryShown);
    /// <summary>Zeile AIndex auf ACanvas in AArea zeichnen; ohne solche Zeile nur die Fläche.</summary>
    procedure PaintRow(ACanvas: TCanvas; AIndex: Integer; const AArea: TRect; ASelected: Boolean);
    /// <summary>Tooltip der Zeile AIndex: genauer Zeitpunkt, Person, voller Text; '' ohne solche Zeile.</summary>
    function HintAt(AIndex: Integer): string;
    /// <summary>Farben der Zeilen.</summary>
    property Colors: TAtlasColors read FColors write SetColors;
  end;

  /// <summary>Steuerelemente des Reiters; sie gehören der Ansicht.</summary>
  TAtlasIssueHistoryParts = record
    /// <summary>Leiste mit dem Umschalter „Nur Felder“/„Alles“.</summary>
    Filter: TPanel;
    /// <summary>„Nur Felder“.</summary>
    OnlyFields: TRadioButton;
    /// <summary>„Alles“.</summary>
    All: TRadioButton;
    /// <summary>Änderungen, neueste zuerst.</summary>
    Rows: TAtlasIssueHistoryRows;
    /// <summary>Zeile an Stelle der Liste: lädt, Hinweis, keine Änderungen.</summary>
    Message: TAtlasEmptyNote;
    /// <summary>Leiste unter der Liste mit „Ältere …“ und Hinweis.</summary>
    Footer: TPanel;
    /// <summary>„Ältere …“; beim Laden „Wird geladen …“.</summary>
    Older: TButton;
    /// <summary>Hinweis, etwa ein Fehler beim Nachladen.</summary>
    Note: TLabel;
  end;

  /// <summary>Ansicht des Reiters „Verlauf“.</summary>
  TAtlasIssueHistoryList = class(TPanel, IAtlasIssueHistoryView)
  private
    /// <summary>Steuerelemente.</summary>
    FParts: TAtlasIssueHistoryParts;
    /// <summary>Meldungen an die Steuerung.</summary>
    FEvents: TAtlasIssueHistoryEvents;
    /// <summary>Gezeigter Filter; ein Klick meldet nur einen anderen.</summary>
    FOnlyFields: Boolean;
    /// <summary>Ältere werden geladen: Klicks auf „Ältere …“ ruhen.</summary>
    FLoading: Boolean;
    /// <summary>Der Umschalter folgt gerade der Steuerung, das ist kein Klick.</summary>
    FUpdating: Boolean;
    /// <summary>Leiste mit Ausrichtung AAlign anlegen, zunächst verborgen.</summary>
    function AddBar(AAlign: TAlign): TPanel;
    /// <summary>Wahl AText mit Tooltip AHint im Umschalter anlegen, ab ALeft.</summary>
    function AddChoice(ALeft: Integer; const AText, AHint: string): TRadioButton;
    /// <summary>Umschalter anlegen.</summary>
    procedure AddFilter;
    /// <summary>Liste und Zeile an ihrer Stelle anlegen.</summary>
    procedure AddRows;
    /// <summary>„Ältere …“ und Hinweis anlegen.</summary>
    procedure AddFooter;
    /// <summary>Umschalter angeklickt.</summary>
    procedure FilterClick(Sender: TObject);
    /// <summary>„Ältere …“ angeklickt.</summary>
    procedure OlderClick(Sender: TObject);
    /// <summary>Umschalter auf AOnlyFields stellen, ohne es zu melden.</summary>
    procedure SelectFilter(AOnlyFields: Boolean);
    /// <summary>„Ältere …“ und Hinweis nach AShown; verschwindet der Knopf, geht sein Fokus an die Liste.</summary>
    procedure UpdateFooter(const AShown: TAtlasIssueHistoryShown);
    /// <summary>Nur die Zeile AText zeigen; '' = nichts.</summary>
    procedure ShowOnly(const AText: string);
  public
    /// <summary>Leerer Reiter.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <inheritdoc/>
    procedure ShowLoading;
    /// <inheritdoc/>
    procedure ShowNote(const AText: string);
    /// <inheritdoc/>
    procedure ShowHistory(const AShown: TAtlasIssueHistoryShown);
    /// <summary>Farben AColors übernehmen.</summary>
    procedure ApplyColors(const AColors: TAtlasColors);
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueHistoryEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueHistoryEvents);
    /// <summary>Steuerelemente.</summary>
    property Parts: TAtlasIssueHistoryParts read FParts;
    /// <inheritdoc/>
    property Events: TAtlasIssueHistoryEvents read GetEvents write SetEvents;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.SysUtils,
  System.UITypes,
  Vcl.Forms,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Style.Color,
  Atlas.Vcl.Popup.Draw,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Hosting.BoardCards,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  // Maße in logischen Pixeln (96 dpi).
  cRowHeight = 28;
  cCellGap = 8;
  cBarHeight = 32;
  /// <summary>Breite eines Knopfs bzw. einer Wahl: je Zeichen und dazu für Rand bzw. Kreis.</summary>
  cCharWidth = 8;
  cChoiceExtra = 28;
  cButtonExtra = 24;
  /// <summary>Zeilenhöhe in Prozent der Schrifthöhe; zählt nur bei größerer Schrift als üblich.</summary>
  cRowFontPercent = 230;
  /// <summary>Schrift der Initialen in Prozent des Kreises: zwei Großbuchstaben passen nebeneinander.</summary>
  cMarkFontPercent = 45;
  /// <summary>Der Name belegt höchstens diesen Teil der Zeile.</summary>
  cNameShare = 4;
  cPercent = 100;
  /// <summary>Zeichen, die in jeder Sprache gleich sind.</summary>
  cColon = ': ';
  cArrow = ' → ';
  cNoValue = '–';
  cDot = ' · ';
  cUnknownPerson = '?';
  /// <summary>Ab „|“ schneidet die VCL einen Tooltip ab; der durchbrochene Strich liest sich gleich.</summary>
  cHintBreak = '|';
  cHintBar = '¦';

/// <summary>Nicht leere Teile mit ASeparator verbunden.</summary>
function JoinFilled(const AParts: TArray<string>; const ASeparator: string): string;
var
  mPart: string;
begin
  Result := '';
  for mPart in AParts do
  begin
    if mPart <> '' then
    begin
      if Result <> '' then
      begin
        Result := Result + ASeparator;
      end;
      Result := Result + mPart;
    end;
  end;
end;

/// <summary>Anzeigename, sonst Anmeldename.</summary>
function PersonText(const AUser: TAtlasTrackerUser): string;
begin
  Result := AUser.Name;
  if Result = '' then
  begin
    Result := AUser.Login;
  end;
end;

/// <summary>Neuer Wert zum Anzeigen: „–“, wenn der alte nur entfernt wurde.</summary>
function AfterText(const ARow: TAtlasIssueActivityRow): string;
begin
  Result := ARow.After;
  if (Result = '') and (ARow.Before <> '') then
  begin
    Result := cNoValue;
  end;
end;

/// <summary>Was geändert wurde, mit Doppelpunkt, wenn Werte folgen.</summary>
function WhatText(const ARow: TAtlasIssueActivityRow): string;
begin
  Result := ARow.What;
  if (Result <> '') and (AfterText(ARow) <> '') then
  begin
    Result := Result + cColon;
  end;
end;

/// <summary>Änderung als Text: „Zustand: Offen → In Arbeit“.</summary>
function ChangeText(const ARow: TAtlasIssueActivityRow): string;
begin
  Result := WhatText(ARow) + JoinFilled(TArray<string>.Create(ARow.Before, AfterText(ARow)), cArrow);
end;

/// <summary>Zeitpunkt, Person und Änderung von ARow, mit ASeparator verbunden.</summary>
function RowText(const ARow: TAtlasIssueActivityRow; const ASeparator: string): string;
begin
  Result := JoinFilled(TArray<string>.Create(TAtlasIssueTimeText.Absolute(ARow.Time), PersonText(ARow.Author),
    ChangeText(ARow)), ASeparator);
end;

/// <summary>Breite von AText; 0 für ''.</summary>
function WidthOf(ACanvas: TCanvas; const AText: string): Integer;
begin
  Result := 0;
  if AText <> '' then
  begin
    Result := ACanvas.TextWidth(AText);
  end;
end;

/// <summary>AText einzeilig in AArea zeichnen, zu langer Text endet mit „…“.</summary>
procedure DrawCell(ACanvas: TCanvas; const AArea: TRect; const AText: string; AColor: TAtlasColor;
  AStyle: TFontStyles);
var
  mArea: TRect;
begin
  if AArea.IsEmpty or (AText = '') then
  begin
    Exit;
  end;
  mArea := AArea;
  ACanvas.Font.Color := ToColor(AColor);
  ACanvas.Font.Style := AStyle;
  DrawText(ACanvas.Handle, PChar(AText), Length(AText), mArea, DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or
    DT_END_ELLIPSIS);
end;

{ TAtlasIssuePersonMark }

class function TAtlasIssuePersonMark.TextOf(const AUser: TAtlasTrackerUser): string;
begin
  Result := TAtlasBoardCards.Initials(PersonText(AUser));
  if Result = '' then
  begin
    Result := cUnknownPerson;
  end;
end;

class procedure TAtlasIssuePersonMark.Paint(ACanvas: TCanvas; const AArea: TRect; const AUser: TAtlasTrackerUser;
  const AColors: TAtlasColors);
var
  mArea: TRect;
  mText: string;
  mHeight: Integer;
  mStyle: TFontStyles;
begin
  if AArea.IsEmpty then
  begin
    Exit;
  end;
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := ToColor(AColors.AccentSoft);
  ACanvas.Pen.Style := psSolid;
  ACanvas.Pen.Color := ToColor(AColors.Line);
  ACanvas.Ellipse(AArea.Left, AArea.Top, AArea.Right, AArea.Bottom);
  ACanvas.Brush.Style := bsClear;
  mHeight := ACanvas.Font.Height;
  mStyle := ACanvas.Font.Style;
  ACanvas.Font.Height := -MulDiv(AArea.Height, cMarkFontPercent, cPercent);
  ACanvas.Font.Style := [fsBold];
  ACanvas.Font.Color := ToColor(AColors.Text);
  mArea := AArea;
  mText := TextOf(AUser);
  DrawText(ACanvas.Handle, PChar(mText), Length(mText), mArea, DT_CENTER or DT_VCENTER or DT_SINGLELINE or
    DT_NOPREFIX);
  ACanvas.Font.Height := mHeight;
  ACanvas.Font.Style := mStyle;
end;

{ TAtlasIssueHistoryCells }

class function TAtlasIssueHistoryCells.Create(const ARow: TRect; const AWidths: TAtlasIssueHistoryWidths;
  AGap: Integer): TAtlasIssueHistoryCells;
var
  mLeft, mRight, mSpace, mSize: Integer;

  /// <summary>Nächstes Stück der Zeile, höchstens AWidth breit.</summary>
  function Take(AWidth: Integer): TRect;
  begin
    Result := TRect.Create(mLeft, ARow.Top, Min(mLeft + AWidth, mRight), ARow.Bottom);
    mLeft := Result.Right;
  end;

  /// <summary>Abstand vor dem nächsten Stück.</summary>
  procedure Skip;
  begin
    mLeft := Min(mLeft + AGap, mRight);
  end;

begin
  Result := Default(TAtlasIssueHistoryCells);
  mLeft := ARow.Left;
  mRight := Max(ARow.Left, ARow.Right - AGap);
  Skip;
  Result.Time := Take(AWidths.Time);
  Skip;
  mSize := ARow.Height - AGap;
  if mRight - mLeft >= mSize then
  begin
    Result.Mark := Take(mSize);
    Result.Mark.Top := ARow.Top + (ARow.Height - mSize) div 2;
    Result.Mark.Bottom := Result.Mark.Top + mSize;
    Skip;
  end;
  Result.Name := Take(Min(AWidths.Name, ARow.Width div cNameShare));
  Skip;
  Result.What := Take(AWidths.What);
  if AWidths.Before > 0 then
  begin
    mSpace := Max(0, mRight - mLeft - AWidths.Arrow);
    Result.Before := Take(Min(AWidths.Before, Max(mSpace - AWidths.After, mSpace div 2)));
    Result.Arrow := Take(AWidths.Arrow);
  end;
  Result.After := Take(AWidths.After);
end;

{ TAtlasIssueHistoryRows }

constructor TAtlasIssueHistoryRows.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHintRow := -1;
  FColors := TAtlasColors.Light;
  BorderStyle := bsNone;
  Style := lbOwnerDrawFixed;
  // Zeilen und Fläche darunter malt die Liste in ihren Farben, nicht der Stil.
  StyleElements := StyleElements - [seClient];
  ShowHint := True;
  OnDrawItem := DrawRow;
  UpdateRowHeight;
end;

procedure TAtlasIssueHistoryRows.CreateWnd;
begin
  inherited CreateWnd;
  Fill;
end;

procedure TAtlasIssueHistoryRows.CMFontChanged(var AMessage: TMessage);
begin
  inherited;
  UpdateRowHeight;
end;

procedure TAtlasIssueHistoryRows.ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean);
begin
  inherited ChangeScale(AM, AD, AIsDpiChange);
  UpdateRowHeight;
end;

procedure TAtlasIssueHistoryRows.UpdateRowHeight;
begin
  FMeasured := False;
  ItemHeight := Max(ScaleValue(cRowHeight), MulDiv(Abs(Font.Height), cRowFontPercent, cPercent));
end;

procedure TAtlasIssueHistoryRows.SetColors(const AColors: TAtlasColors);
begin
  FColors := AColors;
  Color := ToColor(AColors.Surface);
  Invalidate;
end;

procedure TAtlasIssueHistoryRows.ShowRows(const AShown: TAtlasIssueHistoryShown);
var
  mIndex: Integer;
begin
  FShown := AShown;
  FTexts := nil;
  SetLength(FTexts, Length(AShown.Rows));
  for mIndex := 0 to High(AShown.Rows) do
  begin
    FTexts[mIndex] := RowText(AShown.Rows[mIndex], cDot);
  end;
  FMeasured := False;
  FHintRow := -1;
  Hint := '';
  Fill;
  Invalidate;
end;

procedure TAtlasIssueHistoryRows.Fill;
var
  mKept, mIndex: Integer;
begin
  if not HandleAllocated then
  begin
    Exit;
  end;
  mKept := 0;
  while (mKept < Items.Count) and (mKept <= High(FTexts)) and (Items[mKept] = FTexts[mKept]) do
  begin
    Inc(mKept);
  end;
  Items.BeginUpdate;
  try
    if mKept < Items.Count then
    begin
      Items.Clear;
      mKept := 0;
    end;
    for mIndex := mKept to High(FTexts) do
    begin
      Items.Add(FTexts[mIndex]);
    end;
  finally
    Items.EndUpdate;
  end;
end;

procedure TAtlasIssueHistoryRows.MeasureColumns(ACanvas: TCanvas);
var
  mRow: TAtlasIssueActivityRow;
begin
  if FMeasured then
  begin
    Exit;
  end;
  FColumns := Default(TAtlasIssueHistoryWidths);
  for mRow in FShown.Rows do
  begin
    FColumns.Time := Max(FColumns.Time, WidthOf(ACanvas, TAtlasIssueTimeText.Age(mRow.Time, FShown.Now)));
    FColumns.Name := Max(FColumns.Name, WidthOf(ACanvas, PersonText(mRow.Author)));
  end;
  FMeasured := True;
end;

function TAtlasIssueHistoryRows.CellsOf(ACanvas: TCanvas; const ARow: TAtlasIssueActivityRow; const AArea: TRect):
  TAtlasIssueHistoryCells;
var
  mWidths: TAtlasIssueHistoryWidths;
begin
  MeasureColumns(ACanvas);
  mWidths := FColumns;
  mWidths.What := WidthOf(ACanvas, WhatText(ARow));
  mWidths.Before := WidthOf(ACanvas, ARow.Before);
  mWidths.Arrow := WidthOf(ACanvas, cArrow);
  mWidths.After := WidthOf(ACanvas, AfterText(ARow));
  Result := TAtlasIssueHistoryCells.Create(AArea, mWidths, ScaleValue(cCellGap));
end;

procedure TAtlasIssueHistoryRows.PaintRow(ACanvas: TCanvas; AIndex: Integer; const AArea: TRect;
  ASelected: Boolean);
var
  mRow: TAtlasIssueActivityRow;
  mCells: TAtlasIssueHistoryCells;
begin
  ACanvas.Font := Font;
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := ToColor(FColors.Surface);
  if ASelected then
  begin
    ACanvas.Brush.Color := ToColor(FColors.Selection);
  end;
  ACanvas.FillRect(AArea);
  if (AIndex < 0) or (AIndex > High(FShown.Rows)) then
  begin
    Exit;
  end;
  mRow := FShown.Rows[AIndex];
  mCells := CellsOf(ACanvas, mRow, AArea);
  TAtlasDraw.Separator(ACanvas, AArea.Left, AArea.Right, AArea.Bottom - 1, FColors.Line);
  TAtlasIssuePersonMark.Paint(ACanvas, mCells.Mark, mRow.Author, FColors);
  ACanvas.Brush.Style := bsClear;
  DrawCell(ACanvas, mCells.Time, TAtlasIssueTimeText.Age(mRow.Time, FShown.Now), FColors.Muted, []);
  DrawCell(ACanvas, mCells.Name, PersonText(mRow.Author), FColors.Text, []);
  DrawCell(ACanvas, mCells.What, WhatText(mRow), FColors.Muted, []);
  DrawCell(ACanvas, mCells.Before, mRow.Before, FColors.Muted, [TFontStyle.fsStrikeOut]);
  DrawCell(ACanvas, mCells.Arrow, cArrow, FColors.Muted, []);
  DrawCell(ACanvas, mCells.After, AfterText(mRow), FColors.Text, []);
  ACanvas.Brush.Style := bsSolid;
end;

procedure TAtlasIssueHistoryRows.DrawRow(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  PaintRow(Canvas, Index, Rect, odSelected in State);
end;

function TAtlasIssueHistoryRows.HintAt(AIndex: Integer): string;
begin
  Result := '';
  if (AIndex >= 0) and (AIndex <= High(FShown.Rows)) then
  begin
    Result := StringReplace(RowText(FShown.Rows[AIndex], sLineBreak), cHintBreak, cHintBar, [rfReplaceAll]);
  end;
end;

procedure TAtlasIssueHistoryRows.MouseMove(AShift: TShiftState; AX, AY: Integer);
var
  mRow: Integer;
begin
  inherited MouseMove(AShift, AX, AY);
  mRow := ItemAtPos(TPoint.Create(AX, AY), True);
  if mRow <> FHintRow then
  begin
    FHintRow := mRow;
    Hint := HintAt(mRow);
    Application.CancelHint;
  end;
end;

{ TAtlasIssueHistoryList }

constructor TAtlasIssueHistoryList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ShowCaption := False;
  // In dieser Folge springt auch die Tabulatortaste.
  AddFilter;
  AddRows;
  AddFooter;
  ApplyColors(TAtlasColors.Light);
end;

function TAtlasIssueHistoryList.AddBar(AAlign: TAlign): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Height := Result.ScaleValue(cBarHeight);
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
  Result.Visible := False;
  Result.Align := AAlign;
  Result.Parent := Self;
end;

function TAtlasIssueHistoryList.AddChoice(ALeft: Integer; const AText, AHint: string): TRadioButton;
begin
  Result := TRadioButton.Create(Self);
  Result.Left := ALeft;
  Result.Width := Result.ScaleValue(Length(AText) * cCharWidth + cChoiceExtra);
  Result.AlignWithMargins := True;
  Result.Align := alLeft;
  Result.Parent := FParts.Filter;
  Result.Caption := AText;
  Result.Hint := AHint;
  Result.ShowHint := True;
end;

procedure TAtlasIssueHistoryList.AddFilter;
begin
  FParts.Filter := AddBar(alTop);
  FParts.OnlyFields := AddChoice(0, TAtlasIssueHistoryStrings.Text(TAtlasIssueHistoryTextId.OnlyFields),
    TAtlasIssueHistoryStrings.Text(TAtlasIssueHistoryTextId.OnlyFieldsHint));
  // Hinter der ersten Wahl: alLeft ordnet nach Left.
  FParts.All := AddChoice(2 * FParts.OnlyFields.Width, TAtlasIssueHistoryStrings.Text(TAtlasIssueHistoryTextId.All),
    TAtlasIssueHistoryStrings.Text(TAtlasIssueHistoryTextId.AllHint));
  FParts.All.Checked := True;
  FParts.OnlyFields.OnClick := FilterClick;
  FParts.All.OnClick := FilterClick;
end;

procedure TAtlasIssueHistoryList.AddRows;
begin
  FParts.Rows := TAtlasIssueHistoryRows.Create(Self);
  FParts.Rows.Visible := False;
  FParts.Rows.Align := alClient;
  FParts.Rows.Parent := Self;
  FParts.Message := TAtlasEmptyNote.Create(Self);
  FParts.Message.Parent := Self;
end;

procedure TAtlasIssueHistoryList.AddFooter;
var
  mText: string;
begin
  FParts.Footer := AddBar(alBottom);
  FParts.Older := TButton.Create(Self);
  mText := TAtlasIssueHistoryStrings.Text(TAtlasIssueHistoryTextId.OlderLoading);
  FParts.Older.Width := FParts.Older.ScaleValue(Length(mText) * cCharWidth + cButtonExtra);
  FParts.Older.AlignWithMargins := True;
  FParts.Older.Align := alLeft;
  FParts.Older.Parent := FParts.Footer;
  FParts.Older.Caption := TAtlasIssueHistoryStrings.Text(TAtlasIssueHistoryTextId.Older);
  FParts.Older.Hint := TAtlasIssueHistoryStrings.Text(TAtlasIssueHistoryTextId.OlderHint);
  FParts.Older.ShowHint := True;
  FParts.Older.OnClick := OlderClick;
  FParts.Note := TLabel.Create(Self);
  FParts.Note.AlignWithMargins := True;
  FParts.Note.Align := alClient;
  FParts.Note.Parent := FParts.Footer;
  FParts.Note.Layout := tlCenter;
  FParts.Note.ShowAccelChar := False;
  FParts.Note.EllipsisPosition := epEndEllipsis;
  FParts.Note.ShowHint := True;
  TAtlasUiTheme.UseFontColor(FParts.Note, clGrayText);
end;

procedure TAtlasIssueHistoryList.FilterClick(Sender: TObject);
var
  mOnlyFields: Boolean;
begin
  mOnlyFields := FParts.OnlyFields.Checked;
  if FUpdating or (mOnlyFields = FOnlyFields) then
  begin
    Exit;
  end;
  FOnlyFields := mOnlyFields;
  if Assigned(FEvents.Filter) then
  begin
    FEvents.Filter(mOnlyFields);
  end;
end;

procedure TAtlasIssueHistoryList.OlderClick(Sender: TObject);
begin
  if not FLoading then
  begin
    TAtlasCalls.Call(FEvents.Older);
  end;
end;

procedure TAtlasIssueHistoryList.SelectFilter(AOnlyFields: Boolean);
begin
  FOnlyFields := AOnlyFields;
  FUpdating := True;
  try
    FParts.OnlyFields.Checked := AOnlyFields;
    FParts.All.Checked := not AOnlyFields;
  finally
    FUpdating := False;
  end;
end;

procedure TAtlasIssueHistoryList.UpdateFooter(const AShown: TAtlasIssueHistoryShown);
var
  mHadFocus: Boolean;
begin
  FLoading := AShown.Loading;
  mHadFocus := FParts.Older.Focused;
  // Beim Laden nicht gesperrt: Ein gesperrter Knopf verlöre den Fokus, und die Tastatur stünde im Leeren.
  FParts.Older.Caption := TAtlasIssueHistoryStrings.Text(TAtlasIssueHistoryTextId.Older);
  if AShown.Loading then
  begin
    FParts.Older.Caption := TAtlasIssueHistoryStrings.Text(TAtlasIssueHistoryTextId.OlderLoading);
  end;
  FParts.Older.Visible := AShown.HasOlder or AShown.Loading;
  FParts.Note.Caption := AShown.Note;
  FParts.Note.Hint := StringReplace(AShown.Note, cHintBreak, cHintBar, [rfReplaceAll]);
  FParts.Footer.Visible := FParts.Older.Visible or (AShown.Note <> '');
  if mHadFocus and not FParts.Older.Visible and FParts.Rows.Showing and FParts.Rows.CanFocus then
  begin
    FParts.Rows.SetFocus;
  end;
end;

procedure TAtlasIssueHistoryList.ShowOnly(const AText: string);
begin
  FLoading := False;
  FParts.Filter.Visible := False;
  FParts.Footer.Visible := False;
  FParts.Rows.Visible := False;
  FParts.Rows.ShowRows(Default(TAtlasIssueHistoryShown));
  FParts.Message.Caption := AText;
  FParts.Message.Visible := AText <> '';
end;

procedure TAtlasIssueHistoryList.ShowLoading;
begin
  ShowOnly(TAtlasIssueHistoryStrings.Text(TAtlasIssueHistoryTextId.Loading));
end;

procedure TAtlasIssueHistoryList.ShowNote(const AText: string);
begin
  ShowOnly(AText);
end;

procedure TAtlasIssueHistoryList.ShowHistory(const AShown: TAtlasIssueHistoryShown);
var
  mEmpty: Boolean;
begin
  mEmpty := Length(AShown.Rows) = 0;
  SelectFilter(AShown.OnlyFields);
  FParts.Filter.Visible := True;
  FParts.Rows.ShowRows(AShown);
  FParts.Message.Caption := TAtlasIssueHistoryStrings.Text(TAtlasIssueHistoryTextId.Empty);
  FParts.Message.Visible := mEmpty;
  FParts.Rows.Visible := not mEmpty;
  UpdateFooter(AShown);
end;

/// <summary>Leiste ABar in der Farbe AColor statt der des Stils.</summary>
procedure PaintFlat(ABar: TPanel; AColor: TColor);
begin
  ABar.ParentBackground := False;
  ABar.StyleElements := ABar.StyleElements - [seClient];
  ABar.Color := AColor;
end;

procedure TAtlasIssueHistoryList.ApplyColors(const AColors: TAtlasColors);
begin
  PaintFlat(Self, ToColor(AColors.Surface));
  PaintFlat(FParts.Filter, ToColor(AColors.Surface));
  PaintFlat(FParts.Footer, ToColor(AColors.Surface));
  FParts.Rows.Colors := AColors;
end;

function TAtlasIssueHistoryList.GetEvents: TAtlasIssueHistoryEvents;
begin
  Result := FEvents;
end;

procedure TAtlasIssueHistoryList.SetEvents(const AEvents: TAtlasIssueHistoryEvents);
begin
  FEvents := AEvents;
end;

end.
