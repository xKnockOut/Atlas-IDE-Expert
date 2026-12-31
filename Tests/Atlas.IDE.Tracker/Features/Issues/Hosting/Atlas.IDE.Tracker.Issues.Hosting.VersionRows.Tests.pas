/// <summary>Tests der Versionszeilen (Kachel und Abschnitt im Board) ohne IDE.</summary>
/// <remarks>
/// Texte, Aufteilung je Breite und Auflösung, Treffer, Klicks, Tastatur, Tooltips und die Farben der Balken. Maße der
/// Fläche sind logische Pixel und werden wie im Fenster skaliert, damit die Tests bei jeder Auflösung gelten.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.VersionRows.Tests;

interface

uses
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Tests.TrackerVersions,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Hosting.VersionRows;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerVersionRowsTests = class
  private
    FLanguage: TAtlasLanguage;
    FHost: TForm;
    FFake: TFakeTrackerVersions;
    FSource: IAtlasTrackerVersionsSource;
    FView: TAtlasTrackerVersionRowsView;
    /// <summary>AValue logische Pixel in der Auflösung der Ansicht.</summary>
    function Px(AValue: Integer): Integer;
    /// <summary>Zeigt AView (höchstens AMaxRows Zeilen) und vergisst die Aufrufe.</summary>
    procedure Show(const AView: TAtlasTrackerVersionsView; AMaxRows: Integer);
    /// <summary>Treffer der Ansicht an (AX, AY) logischen Pixeln als „Art Nummer“.</summary>
    function HitText(AX, AY: Integer): string;
    /// <summary>Drückt AKey in der Ansicht.</summary>
    procedure Press(AKey: Word);
    /// <summary>Aufteilung von AView bei AWidth logischen Pixeln und APpi, Text sieben Pixel je Zeichen.</summary>
    class function LayoutOf(const AView: TAtlasTrackerVersionsView; AWidth, APpi: Integer):
      TAtlasTrackerVersionLayout; static;
    /// <summary>Alle Flächen der Zeilen liegen in der Breite und überdecken sich nicht.</summary>
    class procedure CheckInside(const ALayout: TAtlasTrackerVersionLayout; AWidth: Integer;
      const AMessage: string); static;
  public
    /// <summary>Deutsch, Formular mit der Ansicht 500 breit und Fenster.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Formular und Quelle frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>„12 offen · 2 blockiert“, Einzahl, „mindestens“, unbekannt „–“, „blockiert“ nur über 0.</summary>
    [Test]
    procedure NumbersInWords;
    /// <summary>Datum ohne Jahr, „ohne Datum“, Englisch mit Monat; keine Umrechnung in die Ortszeit.</summary>
    [Test]
    procedure DateWithoutYear;
    /// <summary>Tooltip: Fälligkeit, Zahlen, Meilensteine zählen Pull Requests mit, Klick.</summary>
    [Test]
    procedure HintOfRow;
    /// <summary>Hinweis statt der Zeilen je Status.</summary>
    [Test]
    procedure NoticePerStatus;
    /// <summary>Statuszeile: lädt, alter Stand mit Grund, fehlende Zahlen.</summary>
    [Test]
    procedure StatusLine;
    /// <summary>Titel „Versionen“ und „Meilensteine“, Restzeile in Ein- und Mehrzahl.</summary>
    [Test]
    procedure TitleAndRest;
    /// <summary>Höhe bei 180, 300 und 500 Pixeln ohne Fenster: Befehle untereinander, solange unter 460.</summary>
    [Test]
    procedure HeightPerWidth;
    /// <summary>Bei 150 % und 200 % ist jede Zeile entsprechend höher.</summary>
    [Test]
    procedure HeightPerResolution;
    /// <summary>Mit gemessener Breite entscheidet der Text, ob die Befehle nebeneinander passen.</summary>
    [Test]
    procedure MeasuredTextStacksCommands;
    /// <summary>Breit: Name höchstens 140, Balken mindestens 80, Zahlen und Datum rechts in Spalten.</summary>
    [Test]
    procedure WideColumns;
    /// <summary>Schmal: Balken und Zahlen unter dem Namen; unter 220 ohne Balken.</summary>
    [Test]
    procedure NarrowRows;
    /// <summary>Lange Namen und große Zahlen bleiben bei jeder Breite und Auflösung innen, ohne Überdeckung.</summary>
    [Test]
    procedure LongTextsStayInside;
    /// <summary>Treffer für Zeile, Rest, Befehle und die leere Fläche dazwischen.</summary>
    [Test]
    procedure HitsPerArea;
    /// <summary>Klicks erreichen die Quelle erst über die Nachrichtenschleife; die Zeile ist danach gewählt.</summary>
    [Test]
    procedure ClicksReachSource;
    /// <summary>Befehle gelten der gewählten, sonst der ersten Zeile.</summary>
    [Test]
    procedure CommandsFollowSelection;
    /// <summary>Gesperrte Befehle lösen nichts aus, der Tooltip nennt den Grund.</summary>
    [Test]
    procedure LockedCommandsExplain;
    /// <summary>Ohne offene Issues gibt es den Befehl zum Verschieben nicht.</summary>
    [Test]
    procedure NoMoveWithoutOpenIssues;
    /// <summary>Fortschritt mit „Abbrechen“ anstelle der Befehle.</summary>
    [Test]
    procedure ProgressReplacesCommands;
    /// <summary>„zuordnen …“ ist nur mit CanAssign klickbar, die übrigen Hinweise nie.</summary>
    [Test]
    procedure NoticeOpensSettings;
    /// <summary>Auf und Ab wählen, am Rand bleibt die Auswahl stehen; Enter zeigt die offenen Issues.</summary>
    [Test]
    procedure KeysChooseAndOpen;
    /// <summary>Kontextmenütaste: Menü unter der aktiven Zeile; Rechtsklick: Menü an der Maus und Zeile gewählt.
    /// </summary>
    [Test]
    procedure MenuByKeyAndMouse;
    /// <summary>Neue Daten: Die Auswahl folgt der Version, nicht dem Platz.</summary>
    [Test]
    procedure SelectionFollowsVersion;
    /// <summary>Mehr Zeilen als erlaubt kommen in die Restzeile.</summary>
    [Test]
    procedure SurplusGoesToRest;
    /// <summary>Teil „Zeilen“ und Teil „Befehle“ ergeben zusammen das Ganze.</summary>
    [Test]
    procedure PartsAddUp;
    /// <summary>Maus über einer Zeile: Hand und Tooltip; daneben beides weg.</summary>
    [Test]
    procedure MouseShowsHint;
    /// <summary>Balken in den Farben für erledigt, offen und blockiert, hell und dunkel; ohne Zahlen nur die
    /// Schiene.</summary>
    [Test]
    procedure BarColors;
    /// <summary>Ohne Fenster misst, zeichnet und klickt die Ansicht, ohne eins anzulegen.</summary>
    [Test]
    procedure WorksWithoutWindow;
    /// <summary>Die freigegebene Ansicht hält die Quelle nicht fest.</summary>
    [Test]
    procedure ReleasesSource;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Messages,
  System.Types,
  System.Classes,
  System.SysUtils,
  System.DateUtils,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract.Versions;

const
  cBreak = sLineBreak;
  /// <summary>Auflösung, in der die Maße angegeben sind.</summary>
  cDesignPpi = 96;

type
  /// <summary>Zugriff auf die geschützten Ereignisse.</summary>
  TRowsAccess = class(TAtlasTrackerVersionRowsView);

/// <summary>Name der Art AKind.</summary>
function KindName(AKind: TAtlasTrackerVersionHitKind): string;
const
  cNames: array[TAtlasTrackerVersionHitKind] of string = ('none', 'row', 'menu', 'release', 'move', 'cancel', 'more',
    'notice');
begin
  Result := cNames[AKind];
end;

/// <summary>Zwei Versionen: v2.2.0 (12 offen, 2 blockiert) und v2.3.0 (57 offen).</summary>
function TwoVersions: TAtlasTrackerVersionsView;
begin
  Result := TTestVersions.Ready(TArray<TAtlasTrackerVersionRow>.Create(TTestVersions.Row('v2.2.0', 12, 40, 2),
    TTestVersions.Row('v2.3.0', 57, 10, 0)));
end;

{ TAtlasTrackerVersionRowsTests }

procedure TAtlasTrackerVersionRowsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFake := TFakeTrackerVersions.Create;
  FSource := FFake;
  FHost := TForm.CreateNew(nil);
  FHost.Width := FHost.ScaleValue(800);
  FHost.Height := FHost.ScaleValue(600);
  FView := TAtlasTrackerVersionRowsView.Create(FHost);
  FView.Parent := FHost;
  FView.SetBounds(0, 0, FView.ScaleValue(500), FView.ScaleValue(400));
  FView.HandleNeeded;
  FView.Source := FSource;
end;

procedure TAtlasTrackerVersionRowsTests.TearDown;
begin
  FreeAndNil(FHost);
  FView := nil;
  FSource := nil;
  FFake := nil;
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasTrackerVersionRowsTests.Px(AValue: Integer): Integer;
begin
  Result := FView.ScaleValue(AValue);
end;

procedure TAtlasTrackerVersionRowsTests.Show(const AView: TAtlasTrackerVersionsView; AMaxRows: Integer);
begin
  FFake.Shows := AView;
  FView.SetView(AView, AMaxRows);
  FFake.TakeCalls;
end;

function TAtlasTrackerVersionRowsTests.HitText(AX, AY: Integer): string;
var
  mHit: TAtlasTrackerVersionHit;
begin
  mHit := FView.HitTest(Px(AX), Px(AY), FView.ClientWidth);
  Result := KindName(mHit.Kind) + ' ' + IntToStr(mHit.Index);
end;

procedure TAtlasTrackerVersionRowsTests.Press(AKey: Word);
var
  mKey: Word;
begin
  mKey := AKey;
  TRowsAccess(FView).KeyDown(mKey, []);
end;

class function TAtlasTrackerVersionRowsTests.LayoutOf(const AView: TAtlasTrackerVersionsView; AWidth,
  APpi: Integer): TAtlasTrackerVersionLayout;
var
  mInput: TAtlasTrackerVersionLayoutInput;
begin
  mInput := Default(TAtlasTrackerVersionLayoutInput);
  mInput.View := AView;
  mInput.Width := MulDiv(AWidth, APpi, cDesignPpi);
  mInput.PixelsPerInch := APpi;
  mInput.Measure :=
    function(const AText: string): Integer
    begin
      Result := MulDiv(7 * Length(AText), APpi, cDesignPpi);
    end;
  Result := TAtlasTrackerVersionLayout.Build(mInput);
end;

class procedure TAtlasTrackerVersionRowsTests.CheckInside(const ALayout: TAtlasTrackerVersionLayout;
  AWidth: Integer; const AMessage: string);
var
  mLine: TAtlasTrackerVersionLine;
  mRect: TRect;
begin
  for mLine in ALayout.Rows do
  begin
    for mRect in TArray<TRect>.Create(mLine.Name, mLine.Bar, mLine.Numbers, mLine.Date, ALayout.Release,
      ALayout.Move, ALayout.Status) do
    begin
      Assert.IsTrue((mRect.Left >= 0) and (mRect.Right <= AWidth) and (mRect.Left <= mRect.Right), AMessage);
    end;
    Assert.IsFalse(mLine.Name.IntersectsWith(mLine.Date), AMessage + ' Name/Datum');
    Assert.IsFalse(mLine.Bar.IntersectsWith(mLine.Numbers), AMessage + ' Balken/Zahlen');
    Assert.IsFalse(mLine.Name.IntersectsWith(mLine.Bar), AMessage + ' Name/Balken');
    Assert.IsFalse(mLine.Numbers.IntersectsWith(mLine.Date), AMessage + ' Zahlen/Datum');
  end;
  Assert.IsFalse(ALayout.Release.IntersectsWith(ALayout.Move), AMessage + ' Befehle');
end;

procedure TAtlasTrackerVersionRowsTests.NumbersInWords;
var
  mCounts: TAtlasTrackerVersionCounts;
begin
  mCounts := TTestVersions.Row('v1', 12, 40, 2).Counts;
  Assert.AreEqual('12 offen · 2 blockiert', TAtlasTrackerVersionTexts.NumbersText(mCounts, False));
  Assert.AreEqual('12 offen · 2 bl.', TAtlasTrackerVersionTexts.NumbersText(mCounts, True));
  mCounts.BlockedAtLeast := True;
  Assert.AreEqual('12 offen · mindestens 2 blockiert', TAtlasTrackerVersionTexts.NumbersText(mCounts, False));
  Assert.AreEqual('12 offen · ≥ 2 bl.', TAtlasTrackerVersionTexts.NumbersText(mCounts, True));
  mCounts := TTestVersions.Row('v1', 1, 0, 0).Counts;
  Assert.AreEqual('1 offen', TAtlasTrackerVersionTexts.NumbersText(mCounts, False));
  mCounts.Blocked := TAtlasTrackerVersionCounts.cUnknown;
  Assert.AreEqual('1 offen', TAtlasTrackerVersionTexts.NumbersText(mCounts, False), 'blockiert unbekannt');
  mCounts := TTestVersions.Row('v1', 0, 7, 0).Counts;
  Assert.AreEqual('0 offen', TAtlasTrackerVersionTexts.NumbersText(mCounts, False));
  mCounts := TAtlasTrackerVersionCounts.Unknown;
  Assert.AreEqual('–', TAtlasTrackerVersionTexts.NumbersText(mCounts, False));
  Assert.AreEqual('–', TAtlasTrackerVersionTexts.NumbersText(mCounts, True));
  TAtlasStrings.Language := TAtlasLanguage.English;
  mCounts := TTestVersions.Row('v1', 3, 41, 1).Counts;
  Assert.AreEqual('3 open · 1 blocked', TAtlasTrackerVersionTexts.NumbersText(mCounts, False));
end;

procedure TAtlasTrackerVersionRowsTests.DateWithoutYear;
begin
  Assert.AreEqual('20.11.', TAtlasTrackerVersionTexts.DateText(EncodeDate(2026, 11, 20)));
  Assert.AreEqual('ohne Datum', TAtlasTrackerVersionTexts.DateText(0));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Nov 20', TAtlasTrackerVersionTexts.DateText(EncodeDate(2026, 11, 20)));
  Assert.AreEqual('Mar 1', TAtlasTrackerVersionTexts.DateText(EncodeDate(2027, 3, 1)));
end;

procedure TAtlasTrackerVersionRowsTests.HintOfRow;
var
  mRow: TAtlasTrackerVersionRow;
begin
  mRow := TTestVersions.Row('v2.2.0', 3, 41, 1);
  mRow.ReleaseDate := EncodeDate(2026, 11, 20);
  Assert.AreEqual('v2.2.0 · fällig am 20.11.2026' + cBreak + '41 erledigt · 3 offen, davon 1 blockiert' + cBreak +
    'Klick: offene Issues zeigen',
    TAtlasTrackerVersionTexts.RowHint(mRow, TAtlasTrackerVersionKind.Version));
  mRow.ReleaseDate := 0;
  mRow.Counts.BlockedAtLeast := True;
  Assert.AreEqual('v2.2.0 · ohne Datum' + cBreak + '41 erledigt · 3 offen, davon mindestens 1 blockiert' + cBreak +
    'GitHub zählt Pull Requests mit.' + cBreak + 'Klick: offene Issues zeigen',
    TAtlasTrackerVersionTexts.RowHint(mRow, TAtlasTrackerVersionKind.Milestone));
  mRow.Counts.Blocked := TAtlasTrackerVersionCounts.cUnknown;
  mRow.Counts.BlockedAtLeast := False;
  Assert.AreEqual('v2.2.0 · ohne Datum' + cBreak + '41 erledigt · 3 offen' + cBreak +
    'Blockierte Issues waren nicht zählbar.' + cBreak + 'Klick: offene Issues zeigen',
    TAtlasTrackerVersionTexts.RowHint(mRow, TAtlasTrackerVersionKind.Version));
  mRow.Counts := TAtlasTrackerVersionCounts.Unknown;
  Assert.AreEqual('v2.2.0 · ohne Datum' + cBreak + 'Offene und erledigte Issues waren nicht zählbar.' + cBreak +
    'Klick: offene Issues zeigen',
    TAtlasTrackerVersionTexts.RowHint(mRow, TAtlasTrackerVersionKind.Version));
end;

procedure TAtlasTrackerVersionRowsTests.NoticePerStatus;

  function Notice(AStatus: TAtlasTrackerVersionsStatus; AKind: TAtlasTrackerVersionKind): string;
  var
    mView: TAtlasTrackerVersionsView;
  begin
    mView := Default(TAtlasTrackerVersionsView);
    mView.Status := AStatus;
    mView.Kind := AKind;
    mView.ErrorText := 'Token ungültig';
    Result := TAtlasTrackerVersionTexts.NoticeText(mView);
  end;

const
  cVersion = TAtlasTrackerVersionKind.Version;
begin
  Assert.AreEqual('Kein einzelnes Projekt gewählt.', Notice(TAtlasTrackerVersionsStatus.NoProject, cVersion));
  Assert.AreEqual('Kein Tracker für dieses Projekt – zuordnen …',
    Notice(TAtlasTrackerVersionsStatus.NoTracker, cVersion));
  Assert.AreEqual('Dieses Projekt hat kein Versionsfeld – wählen …',
    Notice(TAtlasTrackerVersionsStatus.NoField, cVersion));
  Assert.AreEqual('Keine unveröffentlichten Versionen.', Notice(TAtlasTrackerVersionsStatus.NoVersions, cVersion));
  Assert.AreEqual('Keine offenen Meilensteine.',
    Notice(TAtlasTrackerVersionsStatus.NoVersions, TAtlasTrackerVersionKind.Milestone));
  Assert.AreEqual('Wird geladen …', Notice(TAtlasTrackerVersionsStatus.Loading, cVersion));
  Assert.AreEqual('Token ungültig', Notice(TAtlasTrackerVersionsStatus.Failed, cVersion));
  Assert.AreEqual('', Notice(TAtlasTrackerVersionsStatus.Ready, cVersion));
end;

procedure TAtlasTrackerVersionRowsTests.StatusLine;
var
  mView: TAtlasTrackerVersionsView;
begin
  mView := TwoVersions;
  Assert.AreEqual('', TAtlasTrackerVersionTexts.StatusText(mView));
  mView.CountsText := 'Zahlen fehlen: nicht erreichbar';
  Assert.AreEqual('Zahlen fehlen: nicht erreichbar', TAtlasTrackerVersionTexts.StatusText(mView));
  mView.Stale := True;
  mView.ErrorText := 'nicht erreichbar';
  mView.Fetched := EncodeDateTime(2026, 11, 18, 8, 12, 0, 0);
  Assert.AreEqual('Stand vom ' + FormatDateTime('dd.mm. hh:nn', TTimeZone.Local.ToLocalTime(mView.Fetched)) +
    ' · nicht erreichbar', TAtlasTrackerVersionTexts.StatusText(mView));
  mView.Loading := True;
  Assert.IsTrue(TAtlasTrackerVersionTexts.StatusText(mView).StartsWith('Stand vom '), 'der alte Stand bleibt stehen');
  mView.Stale := False;
  mView.CountsText := '';
  Assert.AreEqual('', TAtlasTrackerVersionTexts.StatusText(mView), 'keine Zeile, die gleich wieder geht');
  // Ohne Zeilen steht der Grund schon im Hinweis.
  mView := Default(TAtlasTrackerVersionsView);
  mView.Status := TAtlasTrackerVersionsStatus.Failed;
  mView.ErrorText := 'nicht erreichbar';
  mView.Stale := True;
  mView.Loading := True;
  Assert.AreEqual('', TAtlasTrackerVersionTexts.StatusText(mView));
end;

procedure TAtlasTrackerVersionRowsTests.TitleAndRest;
const
  cVersion = TAtlasTrackerVersionKind.Version;
  cMilestone = TAtlasTrackerVersionKind.Milestone;
begin
  Assert.AreEqual('Versionen', TAtlasTrackerVersionTexts.TitleText(cVersion));
  Assert.AreEqual('Meilensteine', TAtlasTrackerVersionTexts.TitleText(cMilestone));
  Assert.AreEqual('+ 3 weitere Versionen', TAtlasTrackerVersionTexts.MoreText(3, cVersion));
  Assert.AreEqual('+ 1 weitere Version', TAtlasTrackerVersionTexts.MoreText(1, cVersion));
  Assert.AreEqual('+ 2 weitere Meilensteine', TAtlasTrackerVersionTexts.MoreText(2, cMilestone));
  Assert.AreEqual('+ 1 weiterer Meilenstein', TAtlasTrackerVersionTexts.MoreText(1, cMilestone));
  Assert.AreEqual('', TAtlasTrackerVersionTexts.MoreText(0, cVersion));
end;

procedure TAtlasTrackerVersionRowsTests.HeightPerWidth;
var
  mView: TAtlasTrackerVersionRowsView;
  mShown: TAtlasTrackerVersionsView;
begin
  mView := TAtlasTrackerVersionRowsView.Create(nil);
  try
    mView.SetView(TTestVersions.Many(3), 5);
    // Zeilen zu 42 bzw. 26, Befehle je 24: untereinander, ab 460 nebeneinander.
    Assert.AreEqual(3 * mView.ScaleValue(42) + 2 * mView.ScaleValue(24), mView.HeightFor(mView.ScaleValue(180)));
    Assert.AreEqual(3 * mView.ScaleValue(42) + 2 * mView.ScaleValue(24), mView.HeightFor(mView.ScaleValue(300)));
    Assert.AreEqual(3 * mView.ScaleValue(26) + 2 * mView.ScaleValue(24), mView.HeightFor(mView.ScaleValue(400)));
    Assert.AreEqual(3 * mView.ScaleValue(26) + mView.ScaleValue(24), mView.HeightFor(mView.ScaleValue(500)));
    // Restzeile und Statuszeile je 20.
    mShown := TTestVersions.Many(3);
    mShown.More := 4;
    mShown.CountsText := 'Zahlen fehlen: Zeit abgelaufen';
    mView.SetView(mShown, 5);
    Assert.AreEqual(3 * mView.ScaleValue(26) + mView.ScaleValue(24) + 2 * mView.ScaleValue(20),
      mView.HeightFor(mView.ScaleValue(500)));
    // Hinweis statt der Zeilen.
    mShown := Default(TAtlasTrackerVersionsView);
    mShown.Status := TAtlasTrackerVersionsStatus.NoProject;
    mView.SetView(mShown, 5);
    Assert.AreEqual(mView.ScaleValue(40), mView.HeightFor(mView.ScaleValue(500)));
    Assert.IsFalse(mView.HandleAllocated, 'Messen legt kein Fenster an');
  finally
    mView.Free;
  end;
end;

procedure TAtlasTrackerVersionRowsTests.HeightPerResolution;
var
  mPpi: Integer;
begin
  for mPpi in TArray<Integer>.Create(96, 144, 192) do
  begin
    Assert.AreEqual(MulDiv(26, mPpi, 96) * 2 + MulDiv(24, mPpi, 96), LayoutOf(TwoVersions, 700, mPpi).Height);
    Assert.AreEqual(MulDiv(42, mPpi, 96) * 2 + 2 * MulDiv(24, mPpi, 96), LayoutOf(TwoVersions, 300, mPpi).Height);
  end;
  // Ein Element mit ParentFont übernimmt die Auflösung nur von seinem Fenster.
  FHost.ScaleForPPI(FHost.CurrentPPI * 2);
  // Sonst fragt CurrentPPI Windows nach der Auflösung des Fensters statt nach der gesetzten.
  FHost.Scaled := False;
  FView.SetView(TwoVersions, 5);
  Assert.AreEqual(Px(26) * 2 + Px(24), FView.HeightFor(Px(2000)));
end;

procedure TAtlasTrackerVersionRowsTests.MeasuredTextStacksCommands;
var
  mShown: TAtlasTrackerVersionsView;
  mLayout: TAtlasTrackerVersionLayout;
begin
  mShown := TTestVersions.Ready(TArray<TAtlasTrackerVersionRow>.Create(TTestVersions.Row('v1', 2, 3, 0)));
  mShown.Rows[0].ReleaseText := StringOfChar('a', 20);
  mShown.Rows[0].MoveText := StringOfChar('b', 20);
  // 140 + 16 + 140 Pixel Text und 2 * 8 Rand.
  mLayout := LayoutOf(mShown, 312, cDesignPpi);
  Assert.AreEqual(42 + 24, mLayout.Height, 'passt genau nebeneinander');
  Assert.AreEqual(mLayout.Release.Top, mLayout.Move.Top);
  Assert.AreEqual(Integer(mLayout.Release.Right) + 16, Integer(mLayout.Move.Left));
  Assert.AreEqual(304, Integer(mLayout.Move.Right));
  mLayout := LayoutOf(mShown, 311, cDesignPpi);
  Assert.AreEqual(42 + 48, mLayout.Height, 'ein Pixel zu wenig');
  Assert.AreEqual(8, Integer(mLayout.Move.Left));
  // Lange Texte auch breit untereinander, gekürzt am Rand.
  mShown.Rows[0].ReleaseText := StringOfChar('a', 200);
  mLayout := LayoutOf(mShown, 600, cDesignPpi);
  Assert.AreEqual(26 + 48, mLayout.Height);
  Assert.AreEqual(592, Integer(mLayout.Release.Right));
end;

procedure TAtlasTrackerVersionRowsTests.WideColumns;
var
  mLayout: TAtlasTrackerVersionLayout;
  mFirst, mSecond: TAtlasTrackerVersionLine;
begin
  mLayout := LayoutOf(TwoVersions, 480, cDesignPpi);
  mFirst := mLayout.Rows[0];
  mSecond := mLayout.Rows[1];
  Assert.AreEqual(8, Integer(mFirst.Name.Left));
  Assert.AreEqual(134, Integer(mFirst.Name.Width), '28 %');
  Assert.AreEqual(150, Integer(mFirst.Bar.Left));
  Assert.AreEqual(10, Integer(mFirst.Bar.Height));
  Assert.IsTrue(mFirst.Bar.Width >= 80);
  Assert.AreEqual(472, Integer(mFirst.Date.Right));
  Assert.AreEqual('12 offen · 2 blockiert', mFirst.NumbersText);
  // Gemeinsame Spalten: gleich lange Balken lassen sich vergleichen.
  Assert.AreEqual(Integer(mFirst.Bar.Width), Integer(mSecond.Bar.Width));
  Assert.AreEqual(Integer(mFirst.Numbers.Left), Integer(mSecond.Numbers.Left));
  Assert.AreEqual(140, Integer(LayoutOf(TwoVersions, 900, cDesignPpi).Rows[0].Name.Width), 'höchstens 140');
  // Genau an der Grenze reicht der Platz nur für die kurzen Zahlen; der Balken bleibt sichtbar.
  mFirst := LayoutOf(TwoVersions, 380, cDesignPpi).Rows[0];
  Assert.AreEqual(26, Integer(mFirst.Bounds.Height));
  Assert.IsTrue(mFirst.Bar.Width >= 80);
end;

procedure TAtlasTrackerVersionRowsTests.NarrowRows;
var
  mLine: TAtlasTrackerVersionLine;
begin
  mLine := LayoutOf(TwoVersions, 379, cDesignPpi).Rows[1];
  Assert.AreEqual(42, Integer(mLine.Bounds.Height));
  Assert.AreEqual(42, Integer(mLine.Bounds.Top));
  Assert.IsTrue(mLine.Bar.Top >= mLine.Name.Bottom, 'Balken unter dem Namen');
  Assert.IsTrue(mLine.Numbers.Top >= mLine.Date.Bottom, 'Zahlen unter dem Datum');
  Assert.AreEqual(371, Integer(mLine.Date.Right));
  Assert.AreEqual(371, Integer(mLine.Numbers.Right));
  mLine := LayoutOf(TwoVersions, 379, cDesignPpi).Rows[0];
  Assert.AreEqual('12 offen · 2 bl.', mLine.NumbersText);
  Assert.IsTrue(LayoutOf(TwoVersions, 220, cDesignPpi).Rows[0].Bar.Width > 0);
  mLine := LayoutOf(TwoVersions, 219, cDesignPpi).Rows[0];
  Assert.IsTrue(mLine.Bar.IsEmpty, 'kein Platz für den Balken');
  Assert.AreEqual(8, Integer(mLine.Numbers.Left));
  Assert.AreEqual('12 offen · 2 bl.', mLine.NumbersText);
end;

procedure TAtlasTrackerVersionRowsTests.LongTextsStayInside;
var
  mShown: TAtlasTrackerVersionsView;
  mWidth, mPpi: Integer;
begin
  mShown := TTestVersions.Ready(TArray<TAtlasTrackerVersionRow>.Create(
    TTestVersions.Row('Jahresabschluss mit Datenübernahme und Schnittstellen 2026/2027', 12345, 67890, 1234),
    TTestVersions.Row('v2', 1, 1, 0)));
  mShown.Rows[0].Counts.BlockedAtLeast := True;
  mShown.CountsText := 'Zahlen fehlen: Der Server hat innerhalb der Zeitgrenze nicht geantwortet.';
  mShown.More := 12;
  for mPpi in TArray<Integer>.Create(96, 144, 192) do
  begin
    for mWidth := 12 to 90 do
    begin
      CheckInside(LayoutOf(mShown, mWidth * 10, mPpi), MulDiv(mWidth * 10, mPpi, cDesignPpi),
        Format('Breite %d bei %d dpi', [mWidth * 10, mPpi]));
    end;
  end;
end;

procedure TAtlasTrackerVersionRowsTests.HitsPerArea;
var
  mShown: TAtlasTrackerVersionsView;
begin
  mShown := TwoVersions;
  mShown.More := 3;
  mShown.Rows[0].ReleaseText := 'A markieren';
  mShown.Rows[0].MoveText := 'B verschieben';
  Show(mShown, 5);
  Assert.AreEqual('row 0', HitText(20, 13));
  Assert.AreEqual('row 0', HitText(490, 13), 'die ganze Zeile');
  Assert.AreEqual('row 1', HitText(20, 40));
  Assert.AreEqual('more -1', HitText(12, 62));
  Assert.AreEqual('none -1', HitText(480, 62));
  Assert.AreEqual('release -1', HitText(12, 84));
  Assert.AreEqual('none -1', HitText(490, 84));
  Assert.AreEqual('none -1', HitText(12, 200));
end;

procedure TAtlasTrackerVersionRowsTests.ClicksReachSource;
var
  mShown: TAtlasTrackerVersionsView;
begin
  mShown := TwoVersions;
  mShown.More := 3;
  Show(mShown, 5);
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Row, 1));
  Assert.AreEqual(1, FView.Selected);
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.More, -1));
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Release, -1));
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Move, -1));
  Assert.AreEqual('open id-v2.3.0,browse,release id-v2.3.0,move id-v2.3.0', FFake.TakeCalls);
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.None, -1));
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Row, 7));
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Cancel, -1));
  Assert.AreEqual('', FFake.TakeCalls, 'daneben, unbekannte Zeile, nichts abzubrechen');
  // Mit der Maus.
  TRowsAccess(FView).MouseUp(mbLeft, [], Px(20), Px(10));
  Assert.AreEqual('open id-v2.2.0', FFake.TakeCalls);
  Assert.AreEqual(0, FView.Selected);
end;

procedure TAtlasTrackerVersionRowsTests.CommandsFollowSelection;
begin
  Show(TwoVersions, 5);
  Assert.AreEqual(-1, FView.Selected);
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Release, -1));
  Assert.AreEqual('release id-v2.2.0', FFake.TakeCalls, 'ohne Auswahl die erste');
  FView.Selected := 1;
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Move, -1));
  Assert.AreEqual('move id-v2.3.0', FFake.TakeCalls);
  FView.Selected := 9;
  Assert.AreEqual(-1, FView.Selected, 'keine Zeile dieses Platzes');
end;

procedure TAtlasTrackerVersionRowsTests.LockedCommandsExplain;
var
  mShown: TAtlasTrackerVersionsView;
  mLayout: TAtlasTrackerVersionLayout;
begin
  mShown := TwoVersions;
  mShown.Rows[0].ReleaseLocked := 'Sie dürfen Versionen von ATL nicht ändern.';
  mShown.Rows[0].MoveLocked := 'Issues verschieben ist nicht verfügbar.';
  Show(mShown, 5);
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Release, -1));
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Move, -1));
  Assert.AreEqual('', FFake.TakeCalls);
  mLayout := FView.LayoutFor(FView.ClientWidth);
  Assert.AreEqual('Sie dürfen Versionen von ATL nicht ändern.',
    FView.HintAt(mLayout.Release.Left + 2, mLayout.Release.Top + 2, FView.ClientWidth));
  Assert.AreEqual('Issues verschieben ist nicht verfügbar.',
    FView.HintAt(mLayout.Move.Left + 2, mLayout.Move.Top + 2, FView.ClientWidth));
  TRowsAccess(FView).MouseMove([], mLayout.Release.Left + 2, mLayout.Release.Top + 2);
  Assert.AreEqual(Integer(crDefault), Integer(FView.Cursor), 'kein Zeiger für Klickbares');
  // Die zweite Version ist frei.
  FView.Selected := 1;
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Release, -1));
  Assert.AreEqual('release id-v2.3.0', FFake.TakeCalls);
end;

procedure TAtlasTrackerVersionRowsTests.NoMoveWithoutOpenIssues;
var
  mShown: TAtlasTrackerVersionsView;
begin
  mShown := TTestVersions.Ready(TArray<TAtlasTrackerVersionRow>.Create(TTestVersions.Row('v1', 0, 7, 0)));
  Show(mShown, 5);
  Assert.IsTrue(FView.LayoutFor(FView.ClientWidth).Move.IsEmpty);
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Move, -1));
  Assert.AreEqual('', FFake.TakeCalls);
  Assert.AreEqual(Px(26) + Px(24), FView.HeightFor(FView.ClientWidth));
end;

procedure TAtlasTrackerVersionRowsTests.ProgressReplacesCommands;
var
  mShown: TAtlasTrackerVersionsView;
  mLayout: TAtlasTrackerVersionLayout;
begin
  mShown := TwoVersions;
  mShown.Progress := 'Verschiebe 50 von 57 …';
  Show(mShown, 5);
  mLayout := FView.LayoutFor(FView.ClientWidth);
  Assert.IsTrue(mLayout.Release.IsEmpty and mLayout.Move.IsEmpty);
  Assert.AreEqual(2 * Px(26) + Px(24), mLayout.Height, 'gleiche Höhe wie die Befehle');
  Assert.IsTrue(mLayout.Cancel.Left >= mLayout.Progress.Right);
  FView.ClickAt(FView.HitTest(mLayout.Cancel.Left + 2, mLayout.Cancel.Top + 2, FView.ClientWidth));
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Release, -1));
  Assert.AreEqual('cancel', FFake.TakeCalls, 'die Befehle ruhen');
  // Schmal bleibt „Abbrechen“ ganz sichtbar, der Fortschritt kürzt sich.
  mShown.Progress := StringOfChar('x', 100);
  mLayout := LayoutOf(mShown, 200, cDesignPpi);
  Assert.AreEqual(192, Integer(mLayout.Cancel.Right));
  Assert.AreEqual(7 * Length('Abbrechen'), Integer(mLayout.Cancel.Width));
end;

procedure TAtlasTrackerVersionRowsTests.NoticeOpensSettings;
var
  mShown: TAtlasTrackerVersionsView;
begin
  mShown := Default(TAtlasTrackerVersionsView);
  mShown.Status := TAtlasTrackerVersionsStatus.NoField;
  mShown.CanAssign := True;
  Show(mShown, 5);
  Assert.AreEqual('notice -1', HitText(20, 20));
  FView.ClickAt(FView.HitTest(Px(20), Px(20), FView.ClientWidth));
  Press(VK_RETURN);
  Assert.AreEqual('assign,assign', FFake.TakeCalls, 'Klick und Enter');
  mShown.CanAssign := False;
  Show(mShown, 5);
  Assert.AreEqual('none -1', HitText(20, 20));
  mShown.CanAssign := True;
  mShown.Status := TAtlasTrackerVersionsStatus.Loading;
  Show(mShown, 5);
  Assert.AreEqual('none -1', HitText(20, 20));
  Press(VK_RETURN);
  Assert.AreEqual('', FFake.TakeCalls);
end;

procedure TAtlasTrackerVersionRowsTests.KeysChooseAndOpen;
begin
  Show(TTestVersions.Many(3), 5);
  Assert.IsTrue(FView.TabStop);
  Press(VK_DOWN);
  Assert.AreEqual(1, FView.Selected, 'aktiv war die erste');
  Press(VK_DOWN);
  Press(VK_DOWN);
  Assert.AreEqual(2, FView.Selected);
  Press(VK_UP);
  Assert.AreEqual(1, FView.Selected);
  Press(VK_RETURN);
  Assert.AreEqual('open id-v2', FFake.TakeCalls);
  Press(VK_UP);
  Press(VK_UP);
  Assert.AreEqual(0, FView.Selected);
  Assert.AreEqual('', FFake.TakeCalls, 'Wählen allein löst nichts aus');
  Assert.AreEqual(Integer(DLGC_WANTARROWS), Integer(FView.Perform(WM_GETDLGCODE, 0, 0) and DLGC_WANTARROWS));
end;

procedure TAtlasTrackerVersionRowsTests.MenuByKeyAndMouse;
var
  mHandled: Boolean;
begin
  Show(TwoVersions, 5);
  FView.Selected := 1;
  mHandled := False;
  TRowsAccess(FView).DoContextPopup(Point(-1, -1), mHandled);
  Assert.IsTrue(mHandled);
  Assert.AreEqual('menu id-v2.3.0', FFake.TakeCalls);
  Assert.AreEqual(Integer(FView.ClientToScreen(Point(0, 2 * Px(26))).Y), Integer(FFake.MenuPoint.Y));
  mHandled := False;
  TRowsAccess(FView).DoContextPopup(Point(Px(30), Px(5)), mHandled);
  Assert.IsTrue(mHandled);
  Assert.AreEqual(0, FView.Selected);
  Assert.AreEqual('menu id-v2.2.0', FFake.TakeCalls);
  Assert.AreEqual(Integer(FView.ClientToScreen(Point(Px(30), Px(5))).X), Integer(FFake.MenuPoint.X));
  // Neben den Zeilen bleibt es beim Menü der Umgebung.
  mHandled := False;
  TRowsAccess(FView).DoContextPopup(Point(Px(30), Px(300)), mHandled);
  Assert.IsFalse(mHandled);
  Assert.AreEqual('', FFake.TakeCalls);
end;

procedure TAtlasTrackerVersionRowsTests.SelectionFollowsVersion;
var
  mShown: TAtlasTrackerVersionsView;
begin
  Show(TwoVersions, 5);
  FView.Selected := 1;
  mShown := TTestVersions.Ready(TArray<TAtlasTrackerVersionRow>.Create(TTestVersions.Row('v2.3.0', 57, 10, 0),
    TTestVersions.Row('v2.4.0', 1, 0, 0)));
  Show(mShown, 5);
  Assert.AreEqual(0, FView.Selected, 'v2.3.0 ist aufgerückt');
  Show(TTestVersions.Many(3), 5);
  Assert.AreEqual(-1, FView.Selected, 'veröffentlicht');
end;

procedure TAtlasTrackerVersionRowsTests.SurplusGoesToRest;
var
  mShown: TAtlasTrackerVersionsView;
begin
  mShown := TTestVersions.Many(8);
  mShown.More := 2;
  Show(mShown, 5);
  Assert.AreEqual(5 * Px(26) + Px(20), Integer(FView.LayoutFor(FView.ClientWidth).More.Bottom));
  Assert.AreEqual('none -1', HitText(20, 300));
  FView.Selected := 5;
  Assert.AreEqual(-1, FView.Selected);
  Assert.AreEqual(5, FView.Shown.More);
  Assert.AreEqual(Integer(8), Integer(Length(mShown.Rows)), 'der Stand der Quelle bleibt');
end;

procedure TAtlasTrackerVersionRowsTests.PartsAddUp;
var
  mShown: TAtlasTrackerVersionsView;
  mAll, mRows: Integer;
begin
  mShown := TwoVersions;
  mShown.More := 3;
  mShown.CountsText := 'Zahlen fehlen: nicht erreichbar';
  Show(mShown, 5);
  mAll := FView.HeightFor(FView.ClientWidth);
  FView.Part := TAtlasTrackerVersionPart.Rows;
  mRows := FView.HeightFor(FView.ClientWidth);
  Assert.AreEqual(2 * Px(26) + Px(20), mRows);
  Assert.AreEqual('none -1', HitText(12, 84));
  FView.Part := TAtlasTrackerVersionPart.Commands;
  Assert.AreEqual(mAll - mRows, FView.HeightFor(FView.ClientWidth));
  Assert.AreEqual('release -1', HitText(12, 10));
  Assert.IsFalse(FView.TabStop, 'die Tasten gehören den Zeilen');
end;

procedure TAtlasTrackerVersionRowsTests.MouseShowsHint;
begin
  Show(TwoVersions, 5);
  Assert.IsTrue(FView.ShowHint);
  TRowsAccess(FView).MouseMove([], Px(20), Px(10));
  Assert.AreEqual(Integer(crHandPoint), Integer(FView.Cursor));
  Assert.StartsWith('v2.2.0 · ohne Datum', FView.Hint);
  TRowsAccess(FView).MouseMove([], Px(20), Px(350));
  Assert.AreEqual(Integer(crDefault), Integer(FView.Cursor));
  Assert.AreEqual('', FView.Hint);
end;

procedure TAtlasTrackerVersionRowsTests.BarColors;

  procedure CheckBar(const AColors: TAtlasColors; const AMessage: string);
  var
    mBitmap: TBitmap;
    mBar: TRect;
  begin
    mBitmap := TBitmap.Create;
    try
      mBitmap.PixelFormat := pf32bit;
      mBitmap.SetSize(FView.ClientWidth, Px(100));
      FView.DrawTo(mBitmap.Canvas, FView.ClientWidth, AColors);
      mBar := FView.LayoutFor(FView.ClientWidth).Rows[0].Bar;
      Assert.AreEqual(ColorToRGB(TColor(AColors.Add)), ColorToRGB(mBitmap.Canvas.Pixels[mBar.Left, mBar.Top]),
        AMessage + ' erledigt');
      Assert.AreEqual(ColorToRGB(TColor(AColors.Accent)),
        ColorToRGB(mBitmap.Canvas.Pixels[mBar.Left + mBar.Width * 6 div 10, mBar.Top]), AMessage + ' offen');
      Assert.AreEqual(ColorToRGB(TColor(AColors.Error)), ColorToRGB(mBitmap.Canvas.Pixels[mBar.Right - 1, mBar.Top]),
        AMessage + ' blockiert');
      mBar := FView.LayoutFor(FView.ClientWidth).Rows[1].Bar;
      Assert.AreEqual(ColorToRGB(TColor(AColors.Line)), ColorToRGB(mBitmap.Canvas.Pixels[mBar.Left, mBar.Top]),
        AMessage + ' Schiene links');
      Assert.AreEqual(ColorToRGB(TColor(AColors.Line)), ColorToRGB(mBitmap.Canvas.Pixels[mBar.Right - 1, mBar.Top]),
        AMessage + ' Schiene rechts');
    finally
      mBitmap.Free;
    end;
  end;

var
  mShown: TAtlasTrackerVersionsView;
begin
  mShown := TTestVersions.Ready(TArray<TAtlasTrackerVersionRow>.Create(TTestVersions.Row('v1', 50, 50, 25),
    TTestVersions.Row('v2', 0, 0, 0)));
  mShown.Rows[1].Counts := TAtlasTrackerVersionCounts.Unknown;
  Show(mShown, 5);
  CheckBar(TAtlasColors.Light, 'hell');
  CheckBar(TAtlasColors.Dark, 'dunkel');
end;

procedure TAtlasTrackerVersionRowsTests.WorksWithoutWindow;
var
  mView: TAtlasTrackerVersionRowsView;
begin
  mView := TAtlasTrackerVersionRowsView.Create(nil);
  try
    mView.SetView(TwoVersions, 5);
    mView.SetColors(TAtlasColors.Dark);
    mView.Source := FSource;
    mView.Selected := 1;
    Assert.IsTrue(mView.HeightFor(500) > 0);
    mView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Row, 0));
    mView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Menu, 0));
    Assert.AreEqual('open id-v2.2.0', FFake.TakeCalls, 'ein Menü braucht das Fenster');
    Assert.IsFalse(mView.HandleAllocated);
  finally
    mView.Free;
  end;
end;

procedure TAtlasTrackerVersionRowsTests.ReleasesSource;
begin
  Show(TwoVersions, 5);
  FView.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Row, 0));
  FreeAndNil(FHost);
  Assert.AreEqual('open id-v2.2.0', FFake.TakeCalls, 'der Klick gilt noch');
  Assert.AreEqual(1, Integer(FFake.RefCount), 'nur der Test hält die Quelle');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerVersionRowsTests);

end.
