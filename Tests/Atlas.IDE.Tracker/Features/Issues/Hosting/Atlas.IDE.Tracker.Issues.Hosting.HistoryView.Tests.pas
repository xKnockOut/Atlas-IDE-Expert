unit Atlas.IDE.Tracker.Issues.Hosting.HistoryView.Tests;

// Reiter „Verlauf“ im Fenster „Atlas-Issue“ (#2451): Laden, Hinweis und Leertext, Zeilen mit genauem Zeitpunkt im
// Tooltip, reine Entfernung, Umschalter „Nur Felder“/„Alles“, „Ältere …“ ohne Sprung in der Liste, Füllen erst mit
// Fenster, Lage der Teile einer Zeile und Farben, Bild bzw. Initialen der Person (#2455).

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.HistoryView;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueHistoryListTests = class
  private
    FLanguage: TAtlasLanguage;
    FHost: TForm;
    FView: TAtlasIssueHistoryList;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LoadingAndNoteReplaceTheRows;
    /// <summary>Ohne Einträge bleibt der Umschalter: „Nur Felder“ kann der Grund sein.</summary>
    [Test]
    procedure EmptyHistoryKeepsTheFilter;
    /// <summary>Sucht „nur Felder“ noch in älteren Seiten, steht „Wird geladen“ da, und der Filter lässt sich
    /// zurückstellen (#4333).</summary>
    [Test]
    procedure SearchingOlderKeepsTheFilter;
    [Test]
    procedure RowsNameTheChange;
    /// <summary>Tooltip: genauer Zeitpunkt, Person und voller Text; „|“ schneidet ihn nicht ab.</summary>
    [Test]
    procedure HintTellsTheExactTime;
    /// <summary>Zeigen setzt den Umschalter, ohne einen Wunsch zu melden; ein Klick meldet ihn einmal.</summary>
    [Test]
    procedure FilterReportsOnlyClicks;
    /// <summary>„Ältere …“: beim Laden ruhen weitere Klicks, die neuen Zeilen kommen hinten dran, die vorhandenen
    /// bleiben unberührt (und damit der Bildlauf).</summary>
    [Test]
    procedure OlderRowsAreAppended;
    /// <summary>Anderer Filter bzw. anderes Issue: die Liste beginnt von vorn.</summary>
    [Test]
    procedure OtherRowsReplaceTheList;
    /// <summary>Ein Reiter, der noch nie zu sehen war, hat kein Fenster: gefüllt wird, sobald es da ist.</summary>
    [Test]
    procedure RowsWaitForTheWindow;
    [Test]
    procedure CellsStayInOrder;
    /// <summary>Ohne Bilder rückt der Name an die Stelle des Kreises, ohne doppelten Abstand.</summary>
    [Test]
    procedure WithoutPicturesTheNameMovesUp;
    /// <summary>Sehr langer alter Wert: Der neue behält die Hälfte des Platzes.</summary>
    [Test]
    procedure LongValuesShareTheSpace;
    [Test]
    procedure SelectedRowIsMarked;
    /// <summary>Kreis nur bei eingeschalteten Bildern, auch für eine Zeile ohne Person („?“).</summary>
    [Test]
    procedure PersonHasAMark;
    /// <summary>Trifft das Bild ein, bleiben die Zeilen, und die Zeile zeigt es.</summary>
    [Test]
    procedure ArrivedPictureKeepsRows;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.DateUtils,
  System.NetEncoding,
  Vcl.Graphics,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.AvatarLook,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars.Tests,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  cHostWidth = 700;
  cHostHeight = 500;
  /// <summary>Jetzt (UTC) der Proben.</summary>
  cNow = 46000.5;
  /// <summary>Höhe und Abstand der Zeilen, deren Lage geprüft wird.</summary>
  cRowHeight = 28;
  cGap = 8;
  cUrl = 'https://firma.youtrack.cloud/hub/marta.png';
  /// <summary>PNG, 8 × 8 Pixel, ganz rot.</summary>
  cRedPng = 'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAEUlEQVR42mP4z8CAFTEMLQkAKP8/wc53yE8AAAAASUVORK5CYII=';

/// <summary>Eine Zeile, AHours Stunden vor cNow.</summary>
function Row(AHours: Integer; const AName, AWhat, ABefore, AAfter: string): TAtlasIssueActivityRow;
begin
  Result := Default(TAtlasIssueActivityRow);
  Result.Time := IncHour(cNow, -AHours);
  Result.Author := TAtlasTrackerUser.Create('mmuster', AName);
  Result.What := AWhat;
  Result.Before := ABefore;
  Result.After := AAfter;
end;

/// <summary>Drei Zeilen: Änderung, reine Entfernung, nur ein Vorgang.</summary>
function SampleRows: TArray<TAtlasIssueActivityRow>;
begin
  Result := TArray<TAtlasIssueActivityRow>.Create(Row(1, 'Marta Muster', 'Zustand', 'Offen', 'In Arbeit'),
    Row(3, 'Marta Muster', 'Label', 'Fehler', ''), Row(5, 'Ben Beispiel', 'Beschreibung geändert', '', ''));
end;

/// <summary>Verlauf mit den Zeilen ARows ohne weitere Seite.</summary>
function ShownWith(const ARows: TArray<TAtlasIssueActivityRow>): TAtlasIssueHistoryShown;
begin
  Result := Default(TAtlasIssueHistoryShown);
  Result.Rows := ARows;
  Result.Now := cNow;
end;

/// <summary>Text AId der Oberfläche.</summary>
function UiText(AId: TAtlasIssueHistoryTextId): string;
begin
  Result := TAtlasIssueHistoryStrings.Text(AId);
end;

{ TAtlasIssueHistoryListTests }

procedure TAtlasIssueHistoryListTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FHost := TForm.CreateNew(nil);
  FHost.Width := cHostWidth;
  FHost.Height := cHostHeight;
  FView := TAtlasIssueHistoryList.Create(FHost);
  FView.Parent := FHost;
  FView.HandleNeeded;
end;

procedure TAtlasIssueHistoryListTests.TearDown;
begin
  FreeAndNil(FHost);
  FView := nil;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueHistoryListTests.LoadingAndNoteReplaceTheRows;
begin
  FView.ShowHistory(ShownWith(SampleRows));
  Assert.IsTrue(FView.Parts.Rows.Visible);
  Assert.IsTrue(FView.Parts.Filter.TabOrder < FView.Parts.Rows.TabOrder, 'Tabulator: Umschalter, Liste');
  Assert.IsTrue(FView.Parts.Rows.TabOrder < FView.Parts.Footer.TabOrder, 'dann „Ältere …“');
  Assert.IsFalse(FView.Parts.Message.Visible);
  FView.ShowLoading;
  Assert.IsTrue(FView.Parts.Message.Visible);
  Assert.AreEqual(UiText(TAtlasIssueHistoryTextId.Loading), FView.Parts.Message.Caption);
  Assert.IsFalse(FView.Parts.Rows.Visible);
  Assert.IsFalse(FView.Parts.Filter.Visible);
  Assert.IsFalse(FView.Parts.Footer.Visible);
  Assert.AreEqual(0, Integer(FView.Parts.Rows.Items.Count), 'alter Verlauf weg');
  FView.ShowNote('kein Netz');
  Assert.AreEqual('kein Netz', FView.Parts.Message.Caption);
  Assert.IsTrue(FView.Parts.Message.Visible);
  FView.ShowNote('');
  Assert.IsFalse(FView.Parts.Message.Visible, 'leer');
  Assert.IsFalse(FView.Parts.Rows.Visible);
end;

procedure TAtlasIssueHistoryListTests.EmptyHistoryKeepsTheFilter;
var
  mShown: TAtlasIssueHistoryShown;
begin
  mShown := ShownWith(nil);
  mShown.OnlyFields := True;
  FView.ShowHistory(mShown);
  Assert.AreEqual(UiText(TAtlasIssueHistoryTextId.Empty), FView.Parts.Message.Caption);
  Assert.IsTrue(FView.Parts.Message.Visible);
  Assert.IsTrue(FView.Parts.Filter.Visible);
  Assert.IsFalse(FView.Parts.Footer.Visible, 'nichts Älteres, kein Hinweis');
end;

procedure TAtlasIssueHistoryListTests.SearchingOlderKeepsTheFilter;
var
  mShown: TAtlasIssueHistoryShown;
begin
  FView.ShowLoading;
  mShown := ShownWith(nil);
  mShown.OnlyFields := True;
  mShown.HasOlder := True;
  mShown.Loading := True;
  FView.ShowHistory(mShown);
  Assert.AreEqual(UiText(TAtlasIssueHistoryTextId.Loading), FView.Parts.Message.Caption);
  Assert.IsTrue(FView.Parts.Message.Visible);
  Assert.IsTrue(FView.Parts.Filter.Visible);
  Assert.IsTrue(FView.Parts.OnlyFields.Checked);
end;

procedure TAtlasIssueHistoryListTests.RowsNameTheChange;
var
  mRows: TArray<TAtlasIssueActivityRow>;
begin
  mRows := SampleRows;
  FView.ShowHistory(ShownWith(mRows));
  Assert.AreEqual(3, Integer(FView.Parts.Rows.Items.Count));
  // Den Text liest auch die Sprachausgabe von Windows.
  Assert.AreEqual(TAtlasIssueTimeText.Absolute(mRows[0].Time) + ' · Marta Muster · Zustand: Offen → In Arbeit',
    FView.Parts.Rows.Items[0]);
  Assert.AreEqual(TAtlasIssueTimeText.Absolute(mRows[1].Time) + ' · Marta Muster · Label: Fehler → –',
    FView.Parts.Rows.Items[1], 'entfernt');
  Assert.AreEqual(TAtlasIssueTimeText.Absolute(mRows[2].Time) + ' · Ben Beispiel · Beschreibung geändert',
    FView.Parts.Rows.Items[2], 'ohne Werte');
end;

procedure TAtlasIssueHistoryListTests.HintTellsTheExactTime;
var
  mRow: TAtlasIssueActivityRow;
begin
  mRow := Row(1, 'Marta Muster', 'Titel', 'a | b', 'c');
  FView.ShowHistory(ShownWith(TArray<TAtlasIssueActivityRow>.Create(mRow)));
  Assert.AreEqual(TAtlasIssueTimeText.Absolute(mRow.Time) + sLineBreak + 'Marta Muster' + sLineBreak +
    'Titel: a ¦ b → c', FView.Parts.Rows.HintAt(0));
  Assert.AreEqual('', FView.Parts.Rows.HintAt(-1), 'unter der letzten Zeile');
  Assert.AreEqual('', FView.Parts.Rows.HintAt(1));
end;

procedure TAtlasIssueHistoryListTests.FilterReportsOnlyClicks;
var
  mEvents: TAtlasIssueHistoryEvents;
  mShown: TAtlasIssueHistoryShown;
  mWishes: string;
begin
  mWishes := '';
  mEvents := Default(TAtlasIssueHistoryEvents);
  mEvents.Filter :=
    procedure(AOnlyFields: Boolean)
    begin
      mWishes := mWishes + BoolToStr(AOnlyFields, True) + ' ';
    end;
  FView.Events := mEvents;
  mShown := ShownWith(SampleRows);
  FView.ShowHistory(mShown);
  Assert.IsTrue(FView.Parts.All.Checked);
  mShown.OnlyFields := True;
  FView.ShowHistory(mShown);
  Assert.IsTrue(FView.Parts.OnlyFields.Checked);
  Assert.AreEqual('', mWishes, 'Zeigen meldet nichts');
  FView.Parts.All.Checked := True;
  Assert.AreEqual('False ', mWishes);
  mShown.OnlyFields := False;
  FView.ShowHistory(mShown);
  FView.Parts.OnlyFields.Checked := True;
  Assert.AreEqual('False True ', mWishes);
end;

procedure TAtlasIssueHistoryListTests.OlderRowsAreAppended;
var
  mEvents: TAtlasIssueHistoryEvents;
  mShown: TAtlasIssueHistoryShown;
  mOlder: Integer;
begin
  mOlder := 0;
  mEvents := Default(TAtlasIssueHistoryEvents);
  mEvents.Older :=
    procedure
    begin
      Inc(mOlder);
    end;
  FView.Events := mEvents;
  mShown := ShownWith(SampleRows);
  mShown.HasOlder := True;
  FView.ShowHistory(mShown);
  Assert.IsTrue(FView.Parts.Footer.Visible);
  Assert.IsTrue(FView.Parts.Older.Visible);
  Assert.AreEqual(UiText(TAtlasIssueHistoryTextId.Older), FView.Parts.Older.Caption);
  FView.Parts.Older.Click;
  Assert.AreEqual(1, mOlder);
  FView.Parts.Rows.Items.Objects[0] := FView;
  mShown.Loading := True;
  FView.ShowHistory(mShown);
  Assert.AreEqual(UiText(TAtlasIssueHistoryTextId.OlderLoading), FView.Parts.Older.Caption);
  FView.Parts.Older.Click;
  Assert.AreEqual(1, mOlder, 'lädt schon');
  // Weitere Seite; die relativen Zeiten rücken vor, die Zeilen bleiben.
  mShown.Loading := False;
  mShown.HasOlder := False;
  mShown.Now := IncHour(cNow, 1);
  mShown.Note := 'Ältere Einträge fehlen';
  mShown.Rows := Copy(mShown.Rows) + [Row(9, 'Ben Beispiel', 'Sprint', '', 'Sprint 12')];
  FView.ShowHistory(mShown);
  Assert.AreEqual(4, Integer(FView.Parts.Rows.Items.Count));
  Assert.AreSame(FView, FView.Parts.Rows.Items.Objects[0], 'vorhandene Zeilen nicht neu gefüllt');
  Assert.IsFalse(FView.Parts.Older.Visible, 'Ende erreicht');
  Assert.IsTrue(FView.Parts.Footer.Visible, 'Hinweis');
  Assert.AreEqual('Ältere Einträge fehlen', FView.Parts.Note.Caption);
  Assert.AreEqual('Ältere Einträge fehlen', FView.Parts.Note.Hint, 'abgeschnitten lesbar');
end;

procedure TAtlasIssueHistoryListTests.OtherRowsReplaceTheList;
var
  mRows: TArray<TAtlasIssueActivityRow>;
begin
  mRows := SampleRows;
  FView.ShowHistory(ShownWith(mRows));
  FView.Parts.Rows.Items.Objects[0] := FView;
  FView.ShowHistory(ShownWith(Copy(mRows, 0, 2)));
  Assert.AreEqual(2, Integer(FView.Parts.Rows.Items.Count));
  Assert.IsTrue(FView.Parts.Rows.Items.Objects[0] = nil, 'neu gefüllt');
  FView.ShowHistory(ShownWith(Copy(mRows, 1, 2)));
  Assert.AreEqual(2, Integer(FView.Parts.Rows.Items.Count));
  Assert.Contains(FView.Parts.Rows.Items[1], 'Beschreibung geändert');
end;

procedure TAtlasIssueHistoryListTests.RowsWaitForTheWindow;
var
  mView: TAtlasIssueHistoryList;
begin
  mView := TAtlasIssueHistoryList.Create(FHost);
  mView.ShowHistory(ShownWith(SampleRows));
  Assert.IsFalse(mView.Parts.Rows.HandleAllocated, 'kein Fenster angelegt');
  mView.Parent := FHost;
  mView.Parts.Rows.HandleNeeded;
  Assert.AreEqual(3, Integer(mView.Parts.Rows.Items.Count));
end;

/// <summary>AParts folgen in AArea von links nach rechts aufeinander, ohne sich zu überlappen; leere zählen nicht.
/// </summary>
procedure CheckOrder(const AArea: TRect; const AParts: TArray<TRect>);
var
  mPart: TRect;
  mLeft: Integer;
begin
  mLeft := AArea.Left;
  for mPart in AParts do
  begin
    if not mPart.IsEmpty then
    begin
      Assert.IsTrue(mPart.Left >= mLeft, 'überlappt');
      Assert.IsTrue(mPart.Right <= AArea.Right, 'ragt hinaus');
      mLeft := mPart.Right;
    end;
  end;
end;

/// <summary>Zeile der Breite AWidth mit üblichen Texten, dem Kreis AMark und den Werten der Breiten ABefore und AAfter.
/// </summary>
function CellsWith(AWidth, AMark, ABefore, AAfter: Integer): TAtlasIssueHistoryCells;
var
  mWidths: TAtlasIssueHistoryWidths;
begin
  mWidths := Default(TAtlasIssueHistoryWidths);
  mWidths.Time := 60;
  mWidths.Mark := AMark;
  mWidths.Name := 90;
  mWidths.What := 50;
  mWidths.Before := ABefore;
  mWidths.Arrow := 14;
  mWidths.After := AAfter;
  Result := TAtlasIssueHistoryCells.Create(TRect.Create(0, cRowHeight, AWidth, 2 * cRowHeight), mWidths, cGap);
end;

/// <summary>Wie CellsWith, mit einem Kreis der üblichen Größe.</summary>
function CellsFor(AWidth, ABefore, AAfter: Integer): TAtlasIssueHistoryCells;
begin
  Result := CellsWith(AWidth, cRowHeight - cGap, ABefore, AAfter);
end;

procedure TAtlasIssueHistoryListTests.CellsStayInOrder;
const
  cWidths: array[0..3] of Integer = (900, 480, 220, 40);
var
  mCells: TAtlasIssueHistoryCells;
  mWidth: Integer;
begin
  for mWidth in cWidths do
  begin
    mCells := CellsFor(mWidth, 40, 70);
    CheckOrder(TRect.Create(0, 0, mWidth, 0), TArray<TRect>.Create(mCells.Time, mCells.Mark, mCells.Name,
      mCells.What, mCells.Before, mCells.Arrow, mCells.After));
  end;
  mCells := CellsFor(cWidths[0], 40, 70);
  Assert.AreEqual(mCells.Mark.Width, mCells.Mark.Height, 'Kreis');
  Assert.AreEqual(Integer(cRowHeight - cGap), mCells.Mark.Width);
  Assert.AreEqual(Integer(40), mCells.Before.Width);
  Assert.AreEqual(Integer(70), mCells.After.Width);
  // Nur ein neuer Wert: kein Pfeil, der Wert steht gleich hinter dem Feld.
  mCells := CellsFor(cWidths[0], 0, 70);
  Assert.IsTrue(mCells.Before.IsEmpty);
  Assert.IsTrue(mCells.Arrow.IsEmpty);
  Assert.AreEqual(mCells.What.Right, mCells.After.Left);
end;

procedure TAtlasIssueHistoryListTests.WithoutPicturesTheNameMovesUp;
var
  mCells: TAtlasIssueHistoryCells;
begin
  mCells := CellsWith(cHostWidth, 0, 40, 70);
  Assert.IsTrue(mCells.Mark.IsEmpty);
  Assert.AreEqual(mCells.Time.Right + cGap, mCells.Name.Left);
  Assert.AreEqual(CellsFor(cHostWidth, 40, 70).Mark.Left, mCells.Name.Left);
end;

procedure TAtlasIssueHistoryListTests.LongValuesShareTheSpace;
var
  mCells: TAtlasIssueHistoryCells;
begin
  mCells := CellsFor(cHostWidth, 5000, 5000);
  Assert.IsTrue(Abs(mCells.Before.Width - mCells.After.Width) <= 1, 'beide lang: je die Hälfte');
  mCells := CellsFor(cHostWidth, 5000, 60);
  Assert.AreEqual(Integer(60), mCells.After.Width, 'der kurze neue Wert ganz');
  Assert.IsTrue(mCells.Before.Width > 60);
end;

/// <summary>Farbe der Fläche von Zeile AIndex, gezeichnet auf ein Bild (das Fenster der Probe ist nicht zu sehen).
/// </summary>
function RowBack(ARows: TAtlasIssueHistoryRows; AIndex: Integer; ASelected: Boolean): Integer;
const
  cWidth = 400;
  cHeight = 28;
var
  mBitmap: TBitmap;
begin
  mBitmap := TBitmap.Create;
  try
    mBitmap.SetSize(cWidth, cHeight);
    ARows.PaintRow(mBitmap.Canvas, AIndex, TRect.Create(0, 0, cWidth, cHeight), ASelected);
    Result := Integer(mBitmap.Canvas.Pixels[1, 1]);
  finally
    mBitmap.Free;
  end;
end;

procedure TAtlasIssueHistoryListTests.SelectedRowIsMarked;
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasColors.Dark;
  FView.ApplyColors(mColors);
  FView.ShowHistory(ShownWith(SampleRows));
  Assert.AreEqual(Integer(mColors.Surface), RowBack(FView.Parts.Rows, 0, False));
  Assert.AreEqual(Integer(mColors.Selection), RowBack(FView.Parts.Rows, 1, True));
  Assert.AreEqual(Integer(mColors.Surface), Integer(FView.Parts.Rows.Color), 'Fläche unter den Zeilen');
  Assert.AreEqual(Integer(mColors.Surface), RowBack(FView.Parts.Rows, 99, False), 'ohne Zeile nur die Fläche');
end;

/// <summary>Zeile 0 von ARows zeichnen: Kommt die Farbe AColor darin vor?</summary>
function RowHasColor(ARows: TAtlasIssueHistoryRows; AColor: TColor): Boolean;
const
  cWidth = 400;
var
  mBitmap: TBitmap;
  mX, mY: Integer;
begin
  Result := False;
  mBitmap := TBitmap.Create;
  try
    mBitmap.PixelFormat := pf32bit;
    mBitmap.SetSize(cWidth, cRowHeight);
    ARows.PaintRow(mBitmap.Canvas, 0, TRect.Create(0, 0, cWidth, cRowHeight), False);
    for mY := 0 to cRowHeight - 1 do
    begin
      for mX := 0 to cWidth - 1 do
      begin
        Result := Result or (ColorToRGB(mBitmap.Canvas.Pixels[mX, mY]) = ColorToRGB(AColor));
      end;
    end;
  finally
    mBitmap.Free;
  end;
end;

/// <summary>Farbe des Kreises mit den Initialen von AUser.</summary>
function DiscColor(const AUser: TAtlasTrackerUser): TColor;
begin
  Result := TColor(TAtlasAvatarLook.ColorsAt(TAtlasAvatarLook.ColorIndex(AUser, TAtlasAvatarLook.cColorCount),
    TAtlasColors.Light).Background);
end;

procedure TAtlasIssueHistoryListTests.PersonHasAMark;
var
  mAvatars: IAtlasAvatars;
  mRow: TAtlasIssueActivityRow;
begin
  mRow := Row(1, 'Marta Muster', 'Zustand', 'Offen', 'In Arbeit');
  FView.ShowHistory(ShownWith(TArray<TAtlasIssueActivityRow>.Create(mRow)));
  Assert.IsFalse(RowHasColor(FView.Parts.Rows, DiscColor(mRow.Author)), 'Bilder aus');
  mAvatars := TAtlasFakeAvatars.Create;
  TAtlasAvatarPainter.Source := mAvatars;
  try
    Assert.IsTrue(RowHasColor(FView.Parts.Rows, DiscColor(mRow.Author)), 'Kreis');
    mRow.Author := TAtlasTrackerUser.Create('', '');
    FView.ShowHistory(ShownWith(TArray<TAtlasIssueActivityRow>.Create(mRow)));
    Assert.IsTrue(RowHasColor(FView.Parts.Rows, DiscColor(mRow.Author)), 'unbekannte Person');
  finally
    TAtlasAvatarPainter.Source := nil;
  end;
end;

procedure TAtlasIssueHistoryListTests.ArrivedPictureKeepsRows;
var
  mAvatars: TAtlasFakeAvatars;
  mKeep: IAtlasAvatars;
  mRows: TArray<TAtlasIssueActivityRow>;
begin
  mAvatars := TAtlasFakeAvatars.Create;
  mKeep := mAvatars;
  TAtlasAvatarPainter.Source := mKeep;
  try
    mRows := SampleRows;
    mRows[0].Author.Avatar := cUrl;
    FView.ShowHistory(ShownWith(mRows));
    FView.Parts.Rows.Items.Objects[0] := FView;
    FView.Parts.Rows.ItemIndex := 1;
    Assert.IsFalse(RowHasColor(FView.Parts.Rows, clRed), 'noch kein Bild');
    mAvatars.Arrive(cUrl, TNetEncoding.Base64.DecodeStringToBytes(cRedPng));
    Assert.IsTrue(RowHasColor(FView.Parts.Rows, clRed), 'Bild');
    Assert.AreEqual(1, FView.Parts.Rows.ItemIndex);
    Assert.AreSame(FView, FView.Parts.Rows.Items.Objects[0], 'Zeilen nicht neu gefüllt');
  finally
    TAtlasAvatarPainter.Source := nil;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueHistoryListTests);

end.
