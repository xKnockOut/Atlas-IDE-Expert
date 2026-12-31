/// <summary>Tests der Tags auf den Karten des Boards (#3803): Höhe, Lage, Zeichnen, Klick und Suche.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.BoardTags.Tests;

interface

uses
  System.Types,
  Vcl.Graphics,
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Hosting.BoardFrame;

type
  /// <summary>Höhe der Zeile und Lage der Chips ohne Fenster.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBoardTagRowTests = class
  private
    /// <summary>Leinwand zum Messen und Zeichnen.</summary>
    FBitmap: TBitmap;
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Board aus einer Karte mit den Tags ANames, gezeichnet mit der Zeile für Tags (AWithRow) oder ohne;
    /// Ergebnis: Farbe im Rand des ersten Chips.</summary>
    function PaintedColor(const ANames: TArray<string>; AWithRow: Boolean): TColor;
  public
    /// <summary>Deutsche Texte und die Leinwand.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Nur gezeigte Karten mit Tags machen die Karten höher.</summary>
    [Test]
    procedure RowNeedsVisibleTags;
    /// <summary>Doppelte Auflösung mit doppelter Schrift: doppelte Höhe.</summary>
    [Test]
    procedure RowFollowsTheResolution;
    /// <summary>Was nicht passt, entfällt ganz; ein kürzeres Tag dahinter rückt auf. Alles bleibt in der Karte.
    /// </summary>
    [Test]
    procedure ChipsThatDoNotFitAreLeftOut;
    /// <summary>Innenabstand und Höhe der Chips wachsen mit der Auflösung.</summary>
    [Test]
    procedure ChipsFollowTheResolution;
    /// <summary>Der Chip trägt die Farbe des Trackers; ohne die Zeile bleibt die Karte wie zuvor.</summary>
    [Test]
    procedure PainterDrawsChips;
    /// <summary>Über dem Chip steht, was der Klick tut, daneben nur bei fehlenden Chips die ganze Liste.</summary>
    [Test]
    procedure HintNamesAllTagsWhenChipsAreMissing;
  end;

  /// <summary>Tags im Fenster „Atlas-Board“.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBoardTagClickTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Quelle der Einstellungen vor dem Test.</summary>
    FSource: TAtlasSettingsSource;
    /// <summary>Besitzer des Rahmens.</summary>
    FHost: TForm;
    /// <summary>Geprüfter Rahmen, alle Karten gezeigt.</summary>
    FFrame: TAtlasBoardFrame;
    /// <summary>Gemeldete Ereignisse, je mit Semikolon.</summary>
    FSeen: string;
    /// <summary>Einstellungen des Tests: Tags zeigen (AShowTags), Elemente der Leiste ausblenden (AHidden).</summary>
    procedure UseSettings(AShowTags: Boolean; const AHidden: string);
    /// <summary>Rahmen mit dem Board aus TaggedBoard aufbauen.</summary>
    procedure BuildFrame;
    /// <summary>Mitte des Chips AIndex der Karte ACard.</summary>
    function ChipAt(ACard, AIndex: Integer): TPoint;
    /// <summary>Stelle auf der Kennung der Karte ACard, neben jedem Chip.</summary>
    function TitleAt(ACard: Integer): TPoint;
    /// <summary>Linke Taste an AFrom drücken, bis ATo ziehen und dort loslassen.</summary>
    procedure Press(const AFrom, ATo: TPoint);
  public
    /// <summary>Deutsche Texte, Einstellungen des Tests und der Rahmen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Mit Tags sind alle Karten höher, ohne gezeigte Tags so hoch wie zuvor.</summary>
    [Test]
    procedure CardsGrowOnlyWithTags;
    /// <summary>Klick auf einen Chip filtert und öffnet nichts.</summary>
    [Test]
    procedure ClickOnChipFilters;
    /// <summary>Klick neben den Chips öffnet das Issue; ohne Handler für Tags geschieht auf dem Chip nichts.</summary>
    [Test]
    procedure ClickBesideChipOpens;
    /// <summary>Doppelklick auf einen Chip filtert nur; was danach unter der Maus liegt, bleibt unberührt.</summary>
    [Test]
    procedure DoubleClickOnChipOnlyFilters;
    /// <summary>Eine am Chip gegriffene Karte lässt sich ziehen.</summary>
    [Test]
    procedure DragFromChipMovesTheCard;
    /// <summary>Handzeiger und Hinweis über dem Chip, daneben nicht.</summary>
    [Test]
    procedure HandOverChip;
    /// <summary>Gesperrte Karte (#2437): Der Chip nennt sein Tag, die Karte daneben den Grund, dazu die Tags, wenn
    /// nicht alle zu sehen sind.</summary>
    [Test]
    procedure LockedCardKeepsTheTagHint;
    /// <summary>issues.tags aus: Höhe und Klick wie zuvor, tag: findet trotzdem.</summary>
    [Test]
    procedure SwitchedOff;
    /// <summary>issues.tags im Betrieb umgeschaltet: Rearrange zeigt bzw. entfernt die Chips.</summary>
    [Test]
    procedure RearrangeFollowsTheSetting;
    /// <summary>Beim Filtern beginnt das Board wieder oben; sonst bleibt der Bildlauf.</summary>
    [Test]
    procedure FilterScrollsToTheTop;
    /// <summary>Ein ausgeblendetes Suchfeld kommt zurück: Der Filter bliebe sonst unsichtbar.</summary>
    [Test]
    procedure HiddenSearchComesBack;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.UITypes,
  Vcl.Controls,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Style.Palette,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Internals.Board,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout.TestSupport,
  Atlas.IDE.Tracker.Issues.Hosting.BoardPainter,
  Atlas.IDE.Tracker.Issues.Hosting.TagChips,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Hosting.BoardTags;

type
  /// <summary>Zugriff auf Maus und Leinwand der Zeichenfläche.</summary>
  TViewAccess = class(TAtlasBoardView)
  end;

const
  /// <summary>Auflösungen: gewöhnlich und doppelt.</summary>
  cPpi = 96;
  cDoublePpi = 192;
  /// <summary>Breite des Fensters: drei Spalten nebeneinander.</summary>
  cWidth = 900;
  cHeight = 600;
  /// <summary>Hintergrund der Tags vom Tracker und derselbe als Farbe der VCL.</summary>
  cTagBack = '#ff0000';
  cTagColor = clRed;

/// <summary>Karte mit den Tags ANames in der Farbe cTagBack.</summary>
function TaggedCard(const AKey, AState: string; const ANames: TArray<string>): TAtlasBoardCard;
var
  mName: string;
begin
  Result := SampleCard(AKey, AState, '');
  for mName in ANames do
  begin
    Result.Tags := Result.Tags + [TAtlasIssueTag.Create(mName, mName, cTagBack, '#fff')];
  end;
end;

/// <summary>Board mit vier Karten: ATL-1 mit „Star“ und „Needs review“, ATL-3 mit „Star“, die übrigen ohne.</summary>
function TaggedBoard: TAtlasBoardSnapshot;
begin
  Result := SampleBoard;
  Result.Cards[0] := TaggedCard('ATL-1', 'Open', TArray<string>.Create('Star', 'Needs review'));
  Result.Cards[2] := TaggedCard('ATL-3', 'In Progress', TArray<string>.Create('Star'));
end;

{ TAtlasBoardTagRowTests }

procedure TAtlasBoardTagRowTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FBitmap := TBitmap.Create;
  FBitmap.SetSize(cWidth, cHeight);
end;

procedure TAtlasBoardTagRowTests.TearDown;
begin
  FreeAndNil(FBitmap);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasBoardTagRowTests.RowNeedsVisibleTags;
const
  cLine = 15;
begin
  Assert.IsTrue(TAtlasBoardTagRow.HeightFor(TaggedBoard, TArray<Integer>.Create(1, 2, 3), cLine, cPpi) > cLine);
  Assert.AreEqual(0, TAtlasBoardTagRow.HeightFor(TaggedBoard, TArray<Integer>.Create(1, 3), cLine, cPpi),
    'Karten mit Tags ausgefiltert');
  Assert.AreEqual(0, TAtlasBoardTagRow.HeightFor(SampleBoard, TArray<Integer>.Create(0, 1, 2, 3), cLine, cPpi));
end;

procedure TAtlasBoardTagRowTests.RowFollowsTheResolution;
const
  cLine = 15;
var
  mPlain: Integer;
begin
  mPlain := TAtlasBoardTagRow.HeightFor(TaggedBoard, TArray<Integer>.Create(0), cLine, cPpi);
  Assert.AreEqual(2 * mPlain,
    TAtlasBoardTagRow.HeightFor(TaggedBoard, TArray<Integer>.Create(0), 2 * cLine, cDoublePpi));
end;

procedure TAtlasBoardTagRowTests.ChipsThatDoNotFitAreLeftOut;
var
  mCard: TAtlasBoardCard;
  mBounds: TRect;
  mPlaces: TArray<TRect>;
begin
  mCard := TaggedCard('ATL-1', 'Open', TArray<string>.Create('Star', StringOfChar(Char('w'), 80), 'Bug'));
  mBounds := TRect.Create(10, 20, 260, 120);
  mPlaces := TAtlasBoardTagRow.Places(FBitmap.Canvas, mCard, mBounds, cPpi);
  Assert.AreEqual(3, Integer(Length(mPlaces)));
  Assert.IsFalse(mPlaces[0].IsEmpty, 'Star passt');
  Assert.IsTrue(mPlaces[1].IsEmpty, 'zu lang');
  Assert.IsFalse(mPlaces[2].IsEmpty, 'Bug passt dahinter');
  Assert.IsTrue(mPlaces[2].Left > mPlaces[0].Right, 'mit Abstand');
  Assert.AreEqual(mPlaces[0].Top, mPlaces[2].Top, 'eine Zeile');
  Assert.IsTrue(mBounds.Contains(mPlaces[0]) and mBounds.Contains(mPlaces[2]), 'in der Karte');
end;

procedure TAtlasBoardTagRowTests.ChipsFollowTheResolution;
var
  mCard: TAtlasBoardCard;
  mPlain, mDouble: TRect;
begin
  mCard := TaggedCard('ATL-1', 'Open', TArray<string>.Create('Star'));
  mPlain := TAtlasBoardTagRow.Places(FBitmap.Canvas, mCard, TRect.Create(0, 0, 400, 200), cPpi)[0];
  mDouble := TAtlasBoardTagRow.Places(FBitmap.Canvas, mCard, TRect.Create(0, 0, 400, 200), cDoublePpi)[0];
  Assert.AreEqual(mPlain.Width + 2 * TAtlasTagChip.cPadding, mDouble.Width, 'gleiche Schrift, doppelter Rand');
  Assert.AreEqual(mPlain.Height + TAtlasTagChip.cExtraHeight, mDouble.Height);
  Assert.IsTrue(mDouble.Bottom < mPlain.Bottom, 'mehr Abstand nach unten');
end;

function TAtlasBoardTagRowTests.PaintedColor(const ANames: TArray<string>; AWithRow: Boolean): TColor;
const
  // Zwischen dem Rand des Chips und seinem Text.
  cInside = 3;
var
  mInput: TAtlasBoardPaintInput;
  mPainter: TAtlasBoardPainter;
  mChip: TRect;
  mVisible: TArray<Integer>;
  mLine, mRow: Integer;
begin
  mInput := Default(TAtlasBoardPaintInput);
  mInput.Snapshot := SampleBoard;
  mInput.Snapshot.Cards := [TaggedCard('ATL-1', 'Open', ANames)];
  mInput.Colors := TAtlasColors.Light;
  mInput.PixelsPerInch := cPpi;
  mVisible := TArray<Integer>.Create(0);
  mLine := FBitmap.Canvas.TextHeight('Ag');
  mRow := TAtlasBoardTagRow.HeightFor(mInput.Snapshot, mVisible, mLine, cPpi) * Ord(AWithRow);
  mInput.Layout := TAtlasBoardLayout.Build(mInput.Snapshot, mVisible, cWidth, nil,
    TAtlasBoardMetrics.Create(mLine, mRow));
  mPainter := TAtlasBoardPainter.Create(FBitmap.Canvas, mInput);
  try
    mPainter.Paint(TRect.Create(0, 0, cWidth, cHeight));
  finally
    mPainter.Free;
  end;
  mChip := TAtlasBoardTagRow.Places(FBitmap.Canvas, mInput.Snapshot.Cards[0], mInput.Layout.Places[0].Bounds, cPpi)[0];
  Result := FBitmap.Canvas.Pixels[mChip.Left + cInside, mChip.CenterPoint.Y];
end;

procedure TAtlasBoardTagRowTests.PainterDrawsChips;
begin
  Assert.AreEqual(Integer(cTagColor), Integer(PaintedColor(TArray<string>.Create('Star'), True)));
  Assert.AreNotEqual(Integer(cTagColor), Integer(PaintedColor(TArray<string>.Create('Star'), False)));
end;

procedure TAtlasBoardTagRowTests.HintNamesAllTagsWhenChipsAreMissing;
var
  mBoard: TAtlasBoardSnapshot;
  mLayout: TAtlasBoardLayout;
  mPlace: TRect;

  function SpotAt(const APoint: TPoint): TAtlasBoardTagSpot;
  begin
    Result := TAtlasBoardTagSpot.At(FBitmap.Canvas, mBoard, mLayout, APoint, cPpi);
  end;

begin
  mBoard := TaggedBoard;
  mBoard.Cards[0].Tags[1].Name := StringOfChar(Char('w'), 80);
  mLayout := TAtlasBoardLayout.Build(mBoard, TArray<Integer>.Create(0, 1, 2, 3), cWidth, nil,
    TAtlasBoardMetrics.Create(15, 30));
  mPlace := TAtlasBoardTagRow.Places(FBitmap.Canvas, mBoard.Cards[0], mLayout.Places[0].Bounds, cPpi)[0];
  Assert.AreEqual('Star', SpotAt(mPlace.CenterPoint).Name);
  Assert.AreEqual('Star'#13#10'Klick: nur Issues mit diesem Tag', SpotAt(mPlace.CenterPoint).Hint);
  Assert.AreEqual('', SpotAt(mLayout.Places[0].Bounds.CenterPoint).Name, 'neben den Chips');
  Assert.AreEqual('Tags: Star, ' + mBoard.Cards[0].Tags[1].Name, SpotAt(mLayout.Places[0].Bounds.CenterPoint).Hint);
  Assert.AreEqual('', SpotAt(mLayout.Places[2].Bounds.CenterPoint).Hint, 'alle Chips zu sehen');
  Assert.AreEqual('', SpotAt(TPoint.Create(1, 1)).Hint, 'keine Karte');
end;

{ TAtlasBoardTagClickTests }

procedure TAtlasBoardTagClickTests.UseSettings(AShowTags: Boolean; const AHidden: string);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.IssuesTags := AShowTags;
  mSettings.WindowBarsHidden := AHidden;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasBoardTagClickTests.BuildFrame;
var
  mRules: IAtlasBoardRules;
  mEvents: TAtlasBoardFrameEvents;
begin
  FreeAndNil(FFrame);
  FFrame := TAtlasBoardFrame.Create(FHost);
  FFrame.Parent := FHost;
  FFrame.SetBounds(0, 0, cWidth, cHeight);
  mRules := TAtlasBoardRules.Create;
  FFrame.SetRules(mRules);
  FFrame.SetOnlyMine(False);
  mEvents := Default(TAtlasBoardFrameEvents);
  mEvents.Open :=
    procedure(ACard: Integer)
    begin
      FSeen := FSeen + 'open ' + IntToStr(ACard) + ';';
    end;
  mEvents.Start :=
    procedure(ACard: Integer)
    begin
      FSeen := FSeen + 'start ' + IntToStr(ACard) + ';';
    end;
  mEvents.Move :=
    procedure(ACard, AColumn: Integer)
    begin
      FSeen := FSeen + 'move ' + IntToStr(ACard) + '>' + IntToStr(AColumn) + ';';
    end;
  FFrame.SetEvents(mEvents);
  FFrame.HandleNeeded;
  FFrame.SetSnapshot(TaggedBoard, '');
  FFrame.Parts.View.HandleNeeded;
  FFrame.Parts.View.Relayout(cWidth);
end;

procedure TAtlasBoardTagClickTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FSource := TAtlasSettings.Source;
  FSeen := '';
  UseSettings(True, '');
  FHost := TForm.CreateNew(nil);
  FHost.SetBounds(0, 0, cWidth, cHeight);
  BuildFrame;
end;

procedure TAtlasBoardTagClickTests.TearDown;
begin
  FFrame := nil;
  FreeAndNil(FHost);
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  FSeen := '';
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasBoardTagClickTests.ChipAt(ACard, AIndex: Integer): TPoint;
var
  mPlace: TAtlasBoardPlace;
  mView: TAtlasBoardView;
begin
  mView := FFrame.Parts.View;
  mView.Layout.PlaceOf(ACard, mPlace);
  TViewAccess(mView).Canvas.Font := TViewAccess(mView).Font;
  Result := TAtlasBoardTagRow.Places(TViewAccess(mView).Canvas, mView.Snapshot.Cards[ACard], mPlace.Bounds,
    mView.CurrentPPI)[AIndex].CenterPoint;
end;

function TAtlasBoardTagClickTests.TitleAt(ACard: Integer): TPoint;
const
  cInset = 12;
var
  mPlace: TAtlasBoardPlace;
begin
  FFrame.Parts.View.Layout.PlaceOf(ACard, mPlace);
  Result := TPoint.Create(mPlace.Bounds.Left + cInset, mPlace.Bounds.Top + cInset);
end;

procedure TAtlasBoardTagClickTests.Press(const AFrom, ATo: TPoint);
var
  mView: TViewAccess;
begin
  mView := TViewAccess(FFrame.Parts.View);
  mView.MouseDown(mbLeft, [ssLeft], AFrom.X, AFrom.Y);
  if ATo <> AFrom then
  begin
    mView.MouseMove([ssLeft], ATo.X, ATo.Y);
  end;
  mView.MouseUp(mbLeft, [], ATo.X, ATo.Y);
end;

procedure TAtlasBoardTagClickTests.CardsGrowOnlyWithTags;
var
  mLayout: TAtlasBoardLayout;
  mGrown: Integer;
begin
  mLayout := FFrame.Parts.View.Layout;
  mGrown := mLayout.Places[0].Bounds.Height;
  Assert.IsTrue(mLayout.TagRow > 0);
  Assert.AreEqual(mGrown, mLayout.Places[1].Bounds.Height, 'auch Karten ohne Tags');
  FFrame.Parts.Search.Text := 'ATL-2';
  mLayout := FFrame.Parts.View.Layout;
  Assert.AreEqual(0, mLayout.TagRow, 'kein Tag zu sehen');
  Assert.IsTrue(mLayout.Places[0].Bounds.Height < mGrown);
end;

procedure TAtlasBoardTagClickTests.ClickOnChipFilters;
begin
  Press(ChipAt(0, 1), ChipAt(0, 1));
  Assert.AreEqual('tag:"Needs review"', FFrame.Parts.Search.Text);
  Assert.AreEqual(1, Integer(Length(FFrame.Parts.View.Layout.Places)), 'nur ATL-1');
  Assert.AreEqual('', FSeen, 'nichts geöffnet');
  Press(ChipAt(0, 0), ChipAt(0, 0));
  Assert.AreEqual('tag:"Star"', FFrame.Parts.Search.Text, 'ersetzt die Suche');
  Assert.AreEqual(2, Integer(Length(FFrame.Parts.View.Layout.Places)), 'ATL-1 und ATL-3');
end;

procedure TAtlasBoardTagClickTests.ClickBesideChipOpens;
var
  mEvents: TAtlasBoardViewEvents;
begin
  Press(TitleAt(0), TitleAt(0));
  Assert.AreEqual('open 0;', FSeen);
  Press(ChipAt(0, 0), TitleAt(0));
  Press(TitleAt(0), ChipAt(0, 0));
  Assert.AreEqual('open 0;', FSeen, 'vom Chip gerutscht');
  Assert.AreEqual('', FFrame.Parts.Search.Text);
  mEvents := FFrame.Parts.View.Events;
  mEvents.Tag := nil;
  FFrame.Parts.View.Events := mEvents;
  Press(ChipAt(0, 0), ChipAt(0, 0));
  Assert.AreEqual('open 0;', FSeen, 'ohne Handler');
end;

procedure TAtlasBoardTagClickTests.DoubleClickOnChipOnlyFilters;
var
  mBoard: TAtlasBoardSnapshot;
  mView: TViewAccess;
  mChip: TPoint;
begin
  // Der Filter blendet ATL-1 aus: An die Stelle von ATL-2 rückt ATL-3, ohne Chip unter der Maus.
  mBoard := SampleBoard;
  mBoard.Cards := [SampleCard('ATL-1', 'Open', ''),
    TaggedCard('ATL-2', 'Open', TArray<string>.Create('Needs review', 'Star')),
    TaggedCard('ATL-3', 'Open', TArray<string>.Create('Star'))];
  FFrame.SetSnapshot(mBoard, '');
  FFrame.Parts.View.Relayout(cWidth);
  mView := TViewAccess(FFrame.Parts.View);
  mChip := ChipAt(1, 1);
  Press(mChip, mChip);
  Assert.AreEqual(2, mView.Layout.CardAt(mChip), 'andere Karte unter der Maus');
  // Reihenfolge der VCL: DblClick kommt vor dem zweiten MouseDown.
  mView.DblClick;
  mView.MouseDown(mbLeft, [ssLeft, ssDouble], mChip.X, mChip.Y);
  mView.MouseUp(mbLeft, [], mChip.X, mChip.Y);
  Assert.AreEqual('', FSeen);
  Assert.AreEqual('tag:"Star"', FFrame.Parts.Search.Text);
  Press(mChip, mChip);
  Assert.AreEqual('open 2;', FSeen, 'der nächste Klick zählt wieder');
end;

procedure TAtlasBoardTagClickTests.DragFromChipMovesTheCard;
begin
  FFrame.SetCanDrag(True);
  Press(ChipAt(0, 0), TitleAt(2));
  Assert.AreEqual('move 0>1;', FSeen);
  Assert.AreEqual('', FFrame.Parts.Search.Text);
end;

procedure TAtlasBoardTagClickTests.HandOverChip;
var
  mView: TViewAccess;
begin
  mView := TViewAccess(FFrame.Parts.View);
  Assert.IsTrue(mView.ShowHint);
  mView.MouseMove([], ChipAt(0, 0).X, ChipAt(0, 0).Y);
  Assert.AreEqual(Integer(crHandPoint), Integer(mView.Cursor));
  Assert.AreEqual('Star'#13#10'Klick: nur Issues mit diesem Tag', mView.Hint);
  mView.MouseMove([], TitleAt(0).X, TitleAt(0).Y);
  Assert.AreEqual(Integer(crDefault), Integer(mView.Cursor));
  Assert.AreEqual('', mView.Hint);
end;

procedure TAtlasBoardTagClickTests.LockedCardKeepsTheTagHint;
const
  cReason = 'Kein Recht';
var
  mBoard: TAtlasBoardSnapshot;
  mLocks: TArray<TAtlasBoardCardLock>;

  function HintAt(const APoint: TPoint): string;
  var
    mInfo: THintInfo;
  begin
    mInfo := Default(THintInfo);
    mInfo.HintControl := FFrame.Parts.View;
    mInfo.CursorPos := APoint;
    Result := '';
    if FFrame.Parts.View.Perform(CM_HINTSHOW, 0, NativeInt(@mInfo)) = 0 then
    begin
      Result := mInfo.HintStr;
    end;
  end;

begin
  Assert.AreEqual('Star'#13#10'Klick: nur Issues mit diesem Tag', HintAt(ChipAt(0, 0)), 'frei');
  Assert.AreEqual('', HintAt(TitleAt(0)), 'frei, neben den Chips');
  mLocks := nil;
  SetLength(mLocks, 1);
  mLocks[0].Move := cReason;
  FFrame.Parts.View.Locks := mLocks;
  Assert.AreEqual('Star'#13#10'Klick: nur Issues mit diesem Tag', HintAt(ChipAt(0, 0)), 'gesperrt');
  Assert.AreEqual(cReason, HintAt(TitleAt(0)));
  mBoard := TaggedBoard;
  mBoard.Cards[0].Tags[1].Name := StringOfChar(Char('w'), 80);
  FFrame.SetSnapshot(mBoard, '');
  FFrame.Parts.View.Locks := mLocks;
  FFrame.Parts.View.Relayout(cWidth);
  Assert.AreEqual(cReason + sLineBreak + 'Tags: Star, ' + mBoard.Cards[0].Tags[1].Name, HintAt(TitleAt(0)));
end;

procedure TAtlasBoardTagClickTests.SwitchedOff;
var
  mChip: TPoint;
  mGrown: Integer;
begin
  mGrown := FFrame.Parts.View.Layout.Places[0].Bounds.Height;
  UseSettings(False, '');
  BuildFrame;
  Assert.AreEqual(0, FFrame.Parts.View.Layout.TagRow);
  Assert.IsTrue(FFrame.Parts.View.Layout.Places[0].Bounds.Height < mGrown);
  mChip := ChipAt(0, 0);
  TViewAccess(FFrame.Parts.View).MouseMove([], mChip.X, mChip.Y);
  Assert.AreEqual('', FFrame.Parts.View.Hint);
  Press(mChip, mChip);
  Assert.AreEqual('open 0;', FSeen, 'öffnet wie zuvor');
  FFrame.Parts.Search.Text := 'tag:"Needs review"';
  Assert.AreEqual(1, Integer(Length(FFrame.VisibleCards)));
end;

procedure TAtlasBoardTagClickTests.RearrangeFollowsTheSetting;
begin
  UseSettings(False, '');
  FFrame.Rearrange;
  Assert.AreEqual(0, FFrame.Parts.View.Layout.TagRow);
  UseSettings(True, '');
  FFrame.Rearrange;
  Assert.IsTrue(FFrame.Parts.View.Layout.TagRow > 0);
  FFrame.ShowNotice('Kein Board');
  FFrame.Rearrange;
  Assert.IsTrue(FFrame.Parts.Empty.Visible, 'ohne Stand bleibt der Hinweis');
end;

procedure TAtlasBoardTagClickTests.FilterScrollsToTheTop;
const
  cScrolled = 40;
var
  mParts: TAtlasBoardFrameParts;
begin
  mParts := FFrame.Parts;
  mParts.Scroll.Height := cScrolled;
  mParts.Scroll.VertScrollBar.Position := cScrolled;
  FFrame.Rearrange;
  Assert.AreEqual(-mParts.Scroll.VertScrollBar.Position, mParts.View.Top, 'Zeichenfläche folgt dem Bildlauf');
  mParts.Search.Text := 'ATL-1';
  Assert.AreEqual(0, mParts.Scroll.VertScrollBar.Position);
  Assert.AreEqual(0, mParts.View.Top);
end;

procedure TAtlasBoardTagClickTests.HiddenSearchComesBack;
begin
  UseSettings(True, 'tracker.board:search,refresh');
  BuildFrame;
  Assert.IsFalse(FFrame.Parts.Search.Parent.Visible, 'ausgeblendet');
  Press(ChipAt(0, 0), ChipAt(0, 0));
  Assert.IsTrue(FFrame.Parts.Search.Parent.Visible);
  Assert.AreEqual('tag:"Star"', FFrame.Parts.Search.Text);
  Assert.IsFalse(FFrame.Parts.Refresh.Visible, 'das übrige bleibt ausgeblendet');
  Assert.AreEqual('tracker.board:refresh', TAtlasSettings.Current.WindowBarsHidden);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBoardTagRowTests);
  TDUnitX.RegisterTestFixture(TAtlasBoardTagClickTests);

end.
