unit Atlas.IDE.Tracker.Issues.Hosting.FieldPopup.Tests;

// Auswahlfenster der Feldleiste (#2434): Filtern, Häkchen und „Leer“, Zusammenführen nach dem Nachladen, Lage neben dem
// Feld; Tasten, Klicks und Antworten für einen Wert, mehrere Werte, Zeile und mehrzeiligen Text; Bild bzw. Initialen
// vor Personen (#2455).

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView,
  Atlas.IDE.Tracker.Issues.Hosting.FieldPopup;

type
  /// <summary>Rechnung der Einträge ohne Fenster.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldItemsTests = class
  public
    /// <summary>Jedes Wort muss in Namen oder Zusatz stehen, ohne Groß-/Kleinschreibung; die Reihenfolge bleibt.
    /// </summary>
    [Test]
    procedure FilterFindsEveryWord;
    /// <summary>„Leer“ und Werte schließen sich aus; ohne Häkchen gilt „Leer“.</summary>
    [Test]
    procedure EmptyExcludesValues;
    /// <summary>Neu geladene Einträge behalten die Häkchen des Benutzers; Gewähltes, das in der neuen Liste fehlt,
    /// bleibt stehen.</summary>
    [Test]
    procedure MergeKeepsMarks;
    [Test]
    procedure SameIdsIgnoresOrder;
    /// <summary>Eine Person mit Anmeldenamen genügt; „Leer“ und andere Werte sind keine.</summary>
    [Test]
    procedure OnePersonMakesPeople;
  end;

  /// <summary>Lage und Größe des Fensters ohne Fenster.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldPopupLayoutTests = class
  public
    [Test]
    procedure LeftOfTheField;
    [Test]
    procedure BelowWithoutRoomOnTheLeft;
    [Test]
    procedure AboveWithoutRoomBelow;
    [Test]
    procedure StaysOnTheScreen;
    [Test]
    procedure RowsAndWidthHaveLimits;
  end;

  /// <summary>Zeichenbausteine auf einer Bitmap.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldDrawTests = class
  public
    /// <summary>Ohne lesbare Farbe entfällt das Farbfeld, und der Text rückt nach vorn.</summary>
    [Test]
    procedure SwatchNeedsColor;
    [Test]
    procedure SquareIsCentered;
    /// <summary>Kreis der Person zwischen Häkchen und Namen, nur mit Durchmesser und Anmeldenamen.</summary>
    [Test]
    procedure PersonStandsBeforeName;
  end;

  /// <summary>Fenster mit Tastatur und Maus.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldPopupTests = class
  private
    FLanguage: TAtlasLanguage;
    FHost: TForm;
    FPopup: TAtlasIssueFieldPopup;
    /// <summary>Was das Fenster meldete: Suche, Prüfung, Schließen, Antwort in dieser Reihenfolge.</summary>
    FLog: TStringList;
    /// <summary>Grund, den die Prüfung nennt; '' = in Ordnung.</summary>
    FProblem: string;
    /// <summary>Fenster zu APrompt öffnen.</summary>
    procedure Open(const APrompt: TAtlasIssueFieldPrompt);
    /// <summary>Taste AKey im Suchfeld bzw., ohne Suchfeld, in der Liste oder Eingabe; True, wenn das Fenster sie
    /// verbraucht hat.</summary>
    function Press(AKey: Word; AShift: TShiftState): Boolean;
    /// <summary>Text im Suchfeld eingeben.</summary>
    procedure Search(const AText: string);
    /// <summary>Text im Eingabefeld eingeben.</summary>
    procedure Enter(const AText: string);
    /// <summary>Zeile ARow der Liste mit der linken Maustaste anklicken.</summary>
    procedure ClickRow(ARow: Integer; AShift: TShiftState);
    /// <summary>Protokoll in einer Zeile, danach leer.</summary>
    function Taken: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EnterChoosesSelectedRow;
    /// <summary>Der gewählte Wert ist beim Öffnen markiert; ihn erneut zu wählen schließt ohne Antwort.</summary>
    [Test]
    procedure CurrentValueIsNoAnswer;
    [Test]
    procedure EscapeClosesWithoutAnswer;
    [Test]
    procedure ClickChooses;
    /// <summary>Strg+Klick, Strg+Enter und das Häkchen „Mit Kommentar …“ fragen nach einem Kommentar; ohne Angebot
    /// nicht.</summary>
    [Test]
    procedure AsksForComment;
    [Test]
    procedure SearchFiltersRows;
    /// <summary>Mit Remote fragt die Suche nach der Pause den Tracker und filtert nicht selbst.</summary>
    [Test]
    procedure RemoteSearchAsksAfterPause;
    /// <summary>Treffer des Trackers: Markiert ist der erste, nicht der bisherige Wert, solange der Benutzer nicht
    /// selbst wählt; bis zur Antwort ist nichts markiert, und Enter tut nichts.</summary>
    [Test]
    procedure RemoteSearchMarksFirstHit;
    /// <summary>Wer die Markierung nach der Suche selbst verschiebt, behält sie beim Auffrischen.</summary>
    [Test]
    procedure MovedMarkSurvivesRefresh;
    /// <summary>Beim Laden getippt, und erst danach sucht der Tracker: Der Text geht noch hinaus.</summary>
    [Test]
    procedure TypedWhileLoadingIsSearched;
    [Test]
    procedure SpaceTogglesAndClosingAnswers;
    /// <summary>Beim Suchen ist die Leertaste ein Leerzeichen; Häkchen setzt sie erst nach einer Pfeiltaste oder mit
    /// Strg.</summary>
    [Test]
    procedure SpaceTypesIntoTheSearch;
    /// <summary>Esc verwirft die Häkchen, unverändert gibt es keine Antwort, ein Klick daneben übernimmt.</summary>
    [Test]
    procedure MultiDiscardAndLeave;
    [Test]
    procedure LoadedValuesArriveInOpenWindow;
    [Test]
    procedure StatusLineTellsWhy;
    [Test]
    procedure LineIsCheckedBeforeAnswer;
    [Test]
    procedure MemoNeedsControlEnter;
    /// <summary>Ein Klick daneben schließt eine unveränderte Eingabe; geänderter Text bleibt offen.</summary>
    [Test]
    procedure LeavingKeepsTypedText;
    /// <summary>Personen haben höhere Zeilen für den Kreis, auch ohne Suche beim Tracker; andere Werte und
    /// ausgeschaltete Bilder lassen die Liste, wie sie war.</summary>
    [Test]
    procedure PeopleGetRoomForMark;
    /// <summary>Kommen die Personen erst nach dem Öffnen, wachsen die Zeilen mit.</summary>
    [Test]
    procedure LoadedPeopleGetRoomToo;
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.AvatarLook,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars.Tests,
  Atlas.IDE.Tracker.Issues.IssueFields.TestSupport;

type
  /// <summary>Zugriff auf die Tasten- und Mausereignisse der Steuerelemente.</summary>
  TWinControlAccess = class(TWinControl);

const
  cFieldLeft = 800;
  cFieldTop = 100;
  cFieldWidth = 220;
  cFieldHeight = 34;

/// <summary>Eintrag; ADetail und AChecked wie im Vertrag.</summary>
function Item(const AId, ACaption, ADetail: string; AChecked: Boolean): TAtlasIssueFieldItem;
begin
  Result := Default(TAtlasIssueFieldItem);
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.Detail := ADetail;
  Result.Checked := AChecked;
end;

/// <summary>Kennungen der Einträge AIndexes von AItems, durch Leerzeichen getrennt.</summary>
function IdsOf(const AItems: TArray<TAtlasIssueFieldItem>; const AIndexes: TArray<Integer>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex in AIndexes do
  begin
    Result := Trim(Result + ' ' + AItems[mIndex].Id);
  end;
end;

/// <summary>Kennungen mit Häkchen; „Leer“ als „-“.</summary>
function Marks(const AItems: TArray<TAtlasIssueFieldItem>): string;
var
  mId: string;
begin
  Result := '';
  for mId in TAtlasIssueFieldItems.CheckedIds(AItems) do
  begin
    if mId = '' then
    begin
      Result := Trim(Result + ' -');
    end
    else
    begin
      Result := Trim(Result + ' ' + mId);
    end;
  end;
end;

/// <summary>Leer, zwei Versionen und eine Person.</summary>
function SampleItems: TArray<TAtlasIssueFieldItem>;
begin
  SetLength(Result, 4);
  Result[0] := Item('', 'Keine', '', False);
  Result[1] := Item('v1', '2.1.0', '', True);
  Result[2] := Item('v2', '2.2.0 RC', '', False);
  Result[3] := Item('u1', 'Änne Berger', 'aberger', False);
end;

/// <summary>Einträge von SampleItems, Änne Berger als Person.</summary>
function PeopleItems: TArray<TAtlasIssueFieldItem>;
begin
  Result := SampleItems;
  Result[High(Result)].Person := TAtlasTrackerUser.Create('aberger', 'Änne Berger');
end;

/// <summary>Auswahl eines oder mehrerer Werte mit Suchfeld.</summary>
function ListPrompt(AEditor: TAtlasIssueFieldEditor): TAtlasIssueFieldPrompt;
begin
  Result := Default(TAtlasIssueFieldPrompt);
  Result.FieldId := '82-1';
  Result.Caption := 'Version';
  Result.Editor := AEditor;
  Result.SearchHint := 'Suchen';
  Result.Items := SampleItems;
end;

/// <summary>Auswahl von Personen, die der Tracker sucht: „Ich“, Leer und die gewählte Person Max.</summary>
function PeoplePrompt(AEditor: TAtlasIssueFieldEditor): TAtlasIssueFieldPrompt;
begin
  Result := ListPrompt(AEditor);
  Result.Remote := True;
  Result.Items := [Item('ich', 'Ich (Mara)', 'mara', False), Item('', 'Keine', '', False),
    Item('max', 'Max', 'max', True)];
end;

/// <summary>APrompt nach der Antwort des Trackers: Anna gefunden, vor dem gewählten Max.</summary>
function WithAnna(const APrompt: TAtlasIssueFieldPrompt): TAtlasIssueFieldPrompt;
begin
  Result := APrompt;
  Result.Items := [APrompt.Items[0], APrompt.Items[1], Item('anna', 'Anna Berger', 'aberger', False),
    APrompt.Items[2]];
  Result.Hit := 'anna';
end;

/// <summary>Eingabe einer Zeile bzw. mehrerer Zeilen mit dem Text AText.</summary>
function InputPrompt(AEditor: TAtlasIssueFieldEditor; const AText: string): TAtlasIssueFieldPrompt;
begin
  Result := Default(TAtlasIssueFieldPrompt);
  Result.FieldId := '82-2';
  Result.Caption := 'Schätzung';
  Result.Editor := AEditor;
  Result.Text := AText;
  Result.InputHint := 'z. B. 2h 30m';
end;

{ TAtlasIssueFieldItemsTests }

procedure TAtlasIssueFieldItemsTests.FilterFindsEveryWord;
var
  mItems: TArray<TAtlasIssueFieldItem>;
begin
  mItems := SampleItems;
  Assert.AreEqual(Integer(4), Integer(Length(TAtlasIssueFieldItems.Filter(mItems, ' '))), 'ohne Text alles');
  Assert.AreEqual('v2', IdsOf(mItems, TAtlasIssueFieldItems.Filter(mItems, 'rc 2.')), 'jedes Wort, beliebig');
  Assert.AreEqual('v1 v2', IdsOf(mItems, TAtlasIssueFieldItems.Filter(mItems, '.')), 'Reihenfolge bleibt');
  Assert.AreEqual('u1', IdsOf(mItems, TAtlasIssueFieldItems.Filter(mItems, 'änne')), 'Umlaut');
  Assert.AreEqual('u1', IdsOf(mItems, TAtlasIssueFieldItems.Filter(mItems, 'ABER')), 'Anmeldename');
  Assert.AreEqual('', IdsOf(mItems, TAtlasIssueFieldItems.Filter(mItems, 'rc 3')));
end;

procedure TAtlasIssueFieldItemsTests.EmptyExcludesValues;
var
  mItems, mFixed: TArray<TAtlasIssueFieldItem>;
begin
  mItems := TAtlasIssueFieldItems.Toggle(SampleItems, 2);
  Assert.AreEqual('v1 v2', Marks(mItems));
  mItems := TAtlasIssueFieldItems.Toggle(mItems, 0);
  Assert.AreEqual('-', Marks(mItems), '„Leer“ nimmt die Werte weg');
  mItems := TAtlasIssueFieldItems.Toggle(mItems, 0);
  Assert.AreEqual('-', Marks(mItems), '„Leer“ lässt sich nicht abwählen');
  mItems := TAtlasIssueFieldItems.Toggle(mItems, 3);
  Assert.AreEqual('u1', Marks(mItems), 'ein Wert nimmt „Leer“ weg');
  mItems := TAtlasIssueFieldItems.Toggle(mItems, 3);
  Assert.AreEqual('-', Marks(mItems), 'ohne Werte gilt „Leer“');
  // Ohne den Eintrag „Leer“ bleibt die Auswahl leer; was das heißt, entscheidet die Steuerung.
  mFixed := [Item('v1', '2.1.0', '', True)];
  Assert.AreEqual('', Marks(TAtlasIssueFieldItems.Toggle(mFixed, 0)));
  Assert.AreEqual('v1', Marks(mFixed), 'die Vorlage bleibt unverändert');
end;

procedure TAtlasIssueFieldItemsTests.MergeKeepsMarks;
var
  mOld, mNew, mMerged: TArray<TAtlasIssueFieldItem>;
begin
  mOld := TAtlasIssueFieldItems.Toggle(TAtlasIssueFieldItems.Toggle(SampleItems, 1), 3);
  Assert.AreEqual('u1', Marks(mOld));
  mNew := [Item('', 'Keine', '', False), Item('v1', '2.1.0', '', True), Item('u2', 'Bernd', 'bernd', False)];
  mMerged := TAtlasIssueFieldItems.Merge(mOld, mNew);
  Assert.AreEqual('u1', Marks(mMerged), 'Häkchen des Benutzers, nicht die des Felds');
  Assert.AreEqual(Integer(4), Integer(Length(mMerged)), 'Gewähltes hängt hinten an');
  Assert.AreEqual('Änne Berger', mMerged[3].Caption);
  mMerged := TAtlasIssueFieldItems.Merge(nil, mNew);
  Assert.AreEqual('v1', Marks(mMerged), 'erste Liste gilt, wie sie kommt');
end;

procedure TAtlasIssueFieldItemsTests.SameIdsIgnoresOrder;
begin
  Assert.IsTrue(TAtlasIssueFieldItems.SameIds(['a', 'b'], ['b', 'a']));
  Assert.IsTrue(TAtlasIssueFieldItems.SameIds(nil, nil));
  Assert.IsFalse(TAtlasIssueFieldItems.SameIds(['a'], ['a', 'b']));
  Assert.IsFalse(TAtlasIssueFieldItems.SameIds([''], nil), '„Leer“ ist nicht nichts');
end;

procedure TAtlasIssueFieldItemsTests.OnePersonMakesPeople;
var
  mItems: TArray<TAtlasIssueFieldItem>;
begin
  Assert.IsFalse(TAtlasIssueFieldItems.HasPeople(nil));
  Assert.IsFalse(TAtlasIssueFieldItems.HasPeople(SampleItems), 'Namen allein sind keine Personen');
  Assert.IsTrue(TAtlasIssueFieldItems.HasPeople(PeopleItems));
  mItems := SampleItems;
  mItems[0].Person := TAtlasTrackerUser.Create('', 'Keine');
  Assert.IsFalse(TAtlasIssueFieldItems.HasPeople(mItems), 'ohne Anmeldenamen');
end;

{ TAtlasIssueFieldPopupLayoutTests }

const
  cArea: TRect = (Left: 0; Top: 0; Right: 1920; Bottom: 1040);
  cSize: TSize = (cx: 260; cy: 300);
  cGap = 6;

procedure TAtlasIssueFieldPopupLayoutTests.LeftOfTheField;
var
  mPlace: TRect;
begin
  mPlace := TAtlasIssueFieldPopupLayout.Place(TRect.Create(800, 100, 1040, 134), cArea, cSize, cGap);
  Assert.AreEqual(800 - cGap, mPlace.Right, 'links daneben');
  Assert.AreEqual(100, mPlace.Top, 'oben bündig');
  Assert.AreEqual(cSize.cx, mPlace.Width);
  Assert.AreEqual(cSize.cy, mPlace.Height);
  mPlace := TAtlasIssueFieldPopupLayout.Place(TRect.Create(800, 1000, 1040, 1034), cArea, cSize, cGap);
  Assert.AreEqual(cArea.Bottom, mPlace.Bottom, 'nicht unter den Bildschirm');
  Assert.AreEqual(800 - cGap, mPlace.Right);
end;

procedure TAtlasIssueFieldPopupLayoutTests.BelowWithoutRoomOnTheLeft;
var
  mPlace: TRect;
begin
  mPlace := TAtlasIssueFieldPopupLayout.Place(TRect.Create(100, 100, 340, 134), cArea, cSize, cGap);
  Assert.AreEqual(100, mPlace.Left, 'links bündig mit dem Feld');
  Assert.AreEqual(134, mPlace.Top, 'direkt darunter');
end;

procedure TAtlasIssueFieldPopupLayoutTests.AboveWithoutRoomBelow;
var
  mPlace: TRect;
begin
  mPlace := TAtlasIssueFieldPopupLayout.Place(TRect.Create(100, 900, 340, 934), cArea, cSize, cGap);
  Assert.AreEqual(900, mPlace.Bottom, 'darüber');
  Assert.AreEqual(100, mPlace.Left);
end;

procedure TAtlasIssueFieldPopupLayoutTests.StaysOnTheScreen;
var
  mArea, mPlace: TRect;
begin
  // Zweiter Bildschirm links vom ersten: negative Koordinaten.
  mArea := TRect.Create(-1000, 0, -700, 320);
  mPlace := TAtlasIssueFieldPopupLayout.Place(TRect.Create(-900, 150, -710, 184), mArea, cSize, cGap);
  Assert.IsTrue(mPlace.Left >= mArea.Left, 'links');
  Assert.IsTrue(mPlace.Right <= mArea.Right, 'rechts');
  Assert.IsTrue(mPlace.Top >= mArea.Top, 'oben');
  Assert.IsTrue(mPlace.Bottom <= mArea.Bottom, 'unten');
end;

procedure TAtlasIssueFieldPopupLayoutTests.RowsAndWidthHaveLimits;
begin
  Assert.AreEqual(1, TAtlasIssueFieldPopupLayout.Rows(0), 'Platz für die erste Zeile');
  Assert.AreEqual(3, TAtlasIssueFieldPopupLayout.Rows(3));
  Assert.AreEqual(TAtlasIssueFieldPopupLayout.cMaxRows, TAtlasIssueFieldPopupLayout.Rows(1000));
  Assert.AreEqual(200, TAtlasIssueFieldPopupLayout.Width(50, 200, 400));
  Assert.AreEqual(300, TAtlasIssueFieldPopupLayout.Width(300, 200, 400));
  Assert.AreEqual(400, TAtlasIssueFieldPopupLayout.Width(900, 200, 400));
end;

{ TAtlasIssueFieldDrawTests }

procedure TAtlasIssueFieldDrawTests.SwatchNeedsColor;
var
  mBitmap: Vcl.Graphics.TBitmap;
  mArea: TRect;
begin
  mBitmap := Vcl.Graphics.TBitmap.Create;
  try
    mBitmap.SetSize(20, 20);
    mArea := TRect.Create(0, 0, 10, 10);
    Assert.IsTrue(TAtlasIssueFieldDraw.Swatch(mBitmap.Canvas, mArea, '#cc0000', TAtlasColors.Light));
    Assert.IsFalse(TAtlasIssueFieldDraw.Swatch(mBitmap.Canvas, mArea, '', TAtlasColors.Light));
    Assert.IsFalse(TAtlasIssueFieldDraw.Swatch(mBitmap.Canvas, mArea, 'rot', TAtlasColors.Light));
  finally
    mBitmap.Free;
  end;
end;

procedure TAtlasIssueFieldDrawTests.SquareIsCentered;
var
  mSquare: TRect;
begin
  mSquare := TAtlasIssueFieldDraw.Square(TRect.Create(5, 10, 100, 30), 12);
  Assert.AreEqual(5, mSquare.Left);
  Assert.AreEqual(14, mSquare.Top);
  Assert.AreEqual(12, mSquare.Width);
  Assert.AreEqual(12, mSquare.Height);
end;

procedure TAtlasIssueFieldDrawTests.PersonStandsBeforeName;
const
  // Zehn Punkte rechts vom linken Rand des Kreises, oberhalb der Initialen.
  cX = 34;
  cY = 5;
var
  mBitmap: Vcl.Graphics.TBitmap;
  mLook: TAtlasIssueFieldItemLook;
  mItem: TAtlasIssueFieldItem;
  mPerson: TAtlasTrackerUser;
  mDisc, mSurface: Integer;

  /// <summary>Zeile zu mItem mit mLook zeichnen: Der Punkt im Kreis hat die Farbe AColor.</summary>
  procedure Expect(AColor: Integer; const AWhat: string);
  begin
    TAtlasIssueFieldDraw.Item(mBitmap.Canvas, TRect.Create(0, 0, 200, 26), mItem, mLook);
    Assert.AreEqual(AColor, Integer(ColorToRGB(mBitmap.Canvas.Pixels[cX, cY])), AWhat);
  end;

begin
  mPerson := TAtlasTrackerUser.Create('anna', 'Anna Berger');
  mItem := Item('1-1', 'Anna Berger', 'anna', False);
  mLook := Default(TAtlasIssueFieldItemLook);
  mLook.Colors := TAtlasColors.Light;
  mLook.Gap := 6;
  mLook.Mark := 12;
  mLook.Swatch := 10;
  mSurface := ColorToRGB(TColor(mLook.Colors.Surface));
  mDisc := ColorToRGB(TColor(TAtlasAvatarLook.ColorsAt(TAtlasAvatarLook.ColorIndex(mPerson,
    TAtlasAvatarLook.cColorCount), mLook.Colors).Background));
  mBitmap := Vcl.Graphics.TBitmap.Create;
  try
    mBitmap.PixelFormat := pf32bit;
    mBitmap.SetSize(200, 26);
    mLook.Avatar := 20;
    Expect(mSurface, 'niemand: Platz bleibt frei');
    mItem.Person := mPerson;
    Expect(mDisc, 'Kreis');
    mLook.Avatar := 0;
    Expect(mSurface, 'ohne Durchmesser kein Kreis');
  finally
    mBitmap.Free;
    // Den gezeichneten Kreis hält der gemeinsame Bildspeicher.
    TAtlasAvatarPainter.Forget;
  end;
end;

{ TAtlasIssueFieldPopupTests }

procedure TAtlasIssueFieldPopupTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FLog := TStringList.Create;
  FHost := TForm.CreateNew(nil);
  FProblem := '';
end;

procedure TAtlasIssueFieldPopupTests.TearDown;
begin
  // Das Fenster gehört dem Host.
  FHost.Free;
  FPopup := nil;
  FLog.Free;
  FProblem := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueFieldPopupTests.Open(const APrompt: TAtlasIssueFieldPrompt);
var
  mEvents: TAtlasIssueFieldPopupEvents;
begin
  mEvents := Default(TAtlasIssueFieldPopupEvents);
  mEvents.Search :=
    procedure(AText: string)
    begin
      FLog.Add('Suche ' + AText);
    end;
  mEvents.Check :=
    function(AField, AText: string): string
    begin
      FLog.Add('Prüfung ' + StringReplace(AText, #10, '/', [rfReplaceAll]));
      Result := FProblem;
    end;
  mEvents.Closed :=
    procedure(AFocus: Boolean)
    begin
      if AFocus then
      begin
        FLog.Add('zu');
      end
      else
      begin
        FLog.Add('verlassen');
      end;
    end;
  mEvents.Answer :=
    procedure(AAnswer: TAtlasIssueFieldAnswer)
    var
      mLine: string;
    begin
      mLine := AAnswer.FieldId + ' [' + string.Join(',', AAnswer.Ids) + ']';
      if AAnswer.Text <> '' then
      begin
        mLine := mLine + ' "' + StringReplace(AAnswer.Text, #10, '/', [rfReplaceAll]) + '"';
      end;
      if AAnswer.WithComment then
      begin
        mLine := mLine + ' +Kommentar';
      end;
      FLog.Add(mLine);
    end;
  FPopup := TAtlasIssueFieldPopup.CreateField(FHost, TAtlasColors.Light, mEvents);
  FPopup.Open(APrompt, TRect.Create(cFieldLeft, cFieldTop, cFieldLeft + cFieldWidth, cFieldTop + cFieldHeight));
end;

function TAtlasIssueFieldPopupTests.Press(AKey: Word; AShift: TShiftState): Boolean;
var
  mKey: Word;
  mTarget: TWinControl;
begin
  mTarget := FPopup.Parts.List;
  if FPopup.Parts.Input <> nil then
  begin
    mTarget := FPopup.Parts.Input;
  end
  else if FPopup.Parts.Search <> nil then
  begin
    mTarget := FPopup.Parts.Search;
  end;
  mKey := AKey;
  TWinControlAccess(mTarget).KeyDown(mKey, AShift);
  Result := mKey = 0;
end;

procedure TAtlasIssueFieldPopupTests.Search(const AText: string);
begin
  FPopup.Parts.Search.Text := AText;
end;

procedure TAtlasIssueFieldPopupTests.Enter(const AText: string);
begin
  FPopup.Parts.Input.Text := AText;
end;

procedure TAtlasIssueFieldPopupTests.ClickRow(ARow: Integer; AShift: TShiftState);
var
  mRect: TRect;
begin
  FPopup.Parts.List.ItemIndex := ARow;
  mRect := FPopup.Parts.List.ItemRect(ARow);
  TWinControlAccess(FPopup.Parts.List).MouseUp(TMouseButton.mbLeft, AShift, mRect.Left + 1, mRect.Top + 1);
end;

function TAtlasIssueFieldPopupTests.Taken: string;
begin
  Result := TakeLog(FLog);
end;

procedure TAtlasIssueFieldPopupTests.EnterChoosesSelectedRow;
begin
  Open(ListPrompt(TAtlasIssueFieldEditor.Single));
  Assert.AreEqual('82-1', FPopup.FieldId);
  Assert.AreEqual(Integer(4), FPopup.Parts.List.Items.Count);
  Press(VK_DOWN, []);
  Press(VK_RETURN, []);
  Assert.AreEqual('zu | 82-1 [v2]', Taken, 'erst zu, dann die Antwort');
  Press(VK_RETURN, []);
  Assert.AreEqual('', Taken, 'nur einmal');
end;

procedure TAtlasIssueFieldPopupTests.CurrentValueIsNoAnswer;
begin
  Open(ListPrompt(TAtlasIssueFieldEditor.Single));
  Assert.AreEqual(1, FPopup.Parts.List.ItemIndex, 'gewählter Wert markiert');
  Press(VK_RETURN, []);
  Assert.AreEqual('zu', Taken);
end;

procedure TAtlasIssueFieldPopupTests.EscapeClosesWithoutAnswer;
begin
  Open(ListPrompt(TAtlasIssueFieldEditor.Single));
  Press(VK_DOWN, []);
  Press(VK_ESCAPE, []);
  Assert.AreEqual('zu', Taken);
end;

procedure TAtlasIssueFieldPopupTests.ClickChooses;
begin
  Open(ListPrompt(TAtlasIssueFieldEditor.Single));
  ClickRow(0, []);
  Assert.AreEqual('zu | 82-1 []', Taken, '„Leer“ ist ein Eintrag ohne Kennung');
end;

procedure TAtlasIssueFieldPopupTests.AsksForComment;
var
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mPrompt := ListPrompt(TAtlasIssueFieldEditor.Single);
  mPrompt.CommentCaption := 'Mit Kommentar … (Strg+Klick)';
  Open(mPrompt);
  Assert.IsTrue(FPopup.Parts.Comment.Visible);
  ClickRow(2, [ssCtrl]);
  Assert.AreEqual('zu | 82-1 [v2] +Kommentar', Taken);
  Open(mPrompt);
  Press(VK_DOWN, []);
  Press(VK_RETURN, [ssCtrl]);
  Assert.AreEqual('zu | 82-1 [v2] +Kommentar', Taken);
  Open(mPrompt);
  FPopup.Parts.Comment.Checked := True;
  ClickRow(2, []);
  Assert.AreEqual('zu | 82-1 [v2] +Kommentar', Taken, 'Häkchen, dann Klick');
  Open(ListPrompt(TAtlasIssueFieldEditor.Single));
  Assert.IsFalse(FPopup.Parts.Comment.Visible, 'nicht angeboten');
  ClickRow(2, [ssCtrl]);
  Assert.AreEqual('zu | 82-1 [v2]', Taken);
end;

procedure TAtlasIssueFieldPopupTests.SearchFiltersRows;
begin
  Open(ListPrompt(TAtlasIssueFieldEditor.Single));
  Search('berger');
  Assert.AreEqual(Integer(1), FPopup.Parts.List.Items.Count);
  Assert.AreEqual(0, FPopup.Parts.List.ItemIndex, 'erster Treffer');
  Search('gibt es nicht');
  Assert.AreEqual(Integer(0), FPopup.Parts.List.Items.Count);
  Assert.AreEqual('Keine Treffer', FPopup.Parts.Note.Caption);
  Press(VK_RETURN, []);
  Assert.AreEqual('', Taken, 'ohne Zeile bleibt das Fenster offen');
  Search('');
  Assert.AreEqual(1, FPopup.Parts.List.ItemIndex, 'wieder der gewählte Wert');
  Assert.IsFalse(FPopup.Parts.Note.Visible);
end;

procedure TAtlasIssueFieldPopupTests.RemoteSearchAsksAfterPause;
var
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mPrompt := ListPrompt(TAtlasIssueFieldEditor.Single);
  mPrompt.Remote := True;
  Open(mPrompt);
  Search('be');
  Assert.AreEqual('', Taken, 'erst nach der Pause');
  Assert.AreEqual(Integer(4), FPopup.Parts.List.Items.Count, 'der Tracker filtert');
  Assert.IsTrue(FPopup.Parts.Timer.Enabled);
  FPopup.Parts.Timer.OnTimer(FPopup.Parts.Timer);
  Assert.AreEqual('Suche be', Taken);
  Assert.IsFalse(FPopup.Parts.Timer.Enabled);
  mPrompt.Items := [Item('u1', 'Änne Berger', 'aberger', False), Item('u2', 'Bernd', 'bernd', False)];
  mPrompt.Hit := 'u1';
  FPopup.Refresh(mPrompt);
  Assert.AreEqual('be', FPopup.Parts.Search.Text, 'Suchtext bleibt');
  Press(VK_DOWN, []);
  Press(VK_RETURN, []);
  Assert.AreEqual('zu | 82-1 [u2]', Taken);
end;

procedure TAtlasIssueFieldPopupTests.RemoteSearchMarksFirstHit;
var
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mPrompt := PeoplePrompt(TAtlasIssueFieldEditor.Single);
  Open(mPrompt);
  Assert.AreEqual(2, FPopup.Parts.List.ItemIndex, 'beim Öffnen der gewählte Wert');
  Search('anna');
  Press(VK_RETURN, []);
  Assert.AreEqual('', Taken, 'vor der Antwort gibt es nichts zu wählen');
  FPopup.Refresh(mPrompt);
  Assert.AreEqual(-1, FPopup.Parts.List.ItemIndex, 'ohne Treffer nichts markiert');
  mPrompt := WithAnna(mPrompt);
  FPopup.Refresh(mPrompt);
  Assert.AreEqual(2, FPopup.Parts.List.ItemIndex, 'Anna, nicht „Ich“ und nicht Max');
  Press(VK_RETURN, []);
  Assert.AreEqual('zu | 82-1 [anna]', Taken);
  Open(PeoplePrompt(TAtlasIssueFieldEditor.Multi));
  Search('anna');
  FPopup.Refresh(WithAnna(PeoplePrompt(TAtlasIssueFieldEditor.Multi)));
  Press(VK_SPACE, [ssCtrl]);
  Assert.AreEqual('anna max', Marks(FPopup.Items), 'Max behält sein Häkchen');
  Search('');
  FPopup.Refresh(PeoplePrompt(TAtlasIssueFieldEditor.Multi));
  Assert.AreEqual(2, FPopup.Parts.List.ItemIndex, 'ohne Suchtext wieder der gewählte Wert');
end;

procedure TAtlasIssueFieldPopupTests.MovedMarkSurvivesRefresh;
begin
  Open(PeoplePrompt(TAtlasIssueFieldEditor.Single));
  Search('anna');
  FPopup.Refresh(WithAnna(PeoplePrompt(TAtlasIssueFieldEditor.Single)));
  Press(VK_UP, []);
  Press(VK_UP, []);
  FPopup.Refresh(WithAnna(PeoplePrompt(TAtlasIssueFieldEditor.Single)));
  Assert.AreEqual(0, FPopup.Parts.List.ItemIndex, 'selbst gewählt');
  Search('anna b');
  FPopup.Refresh(WithAnna(PeoplePrompt(TAtlasIssueFieldEditor.Single)));
  Assert.AreEqual(2, FPopup.Parts.List.ItemIndex, 'neue Suche, erster Treffer');
end;

procedure TAtlasIssueFieldPopupTests.TypedWhileLoadingIsSearched;
var
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mPrompt := PeoplePrompt(TAtlasIssueFieldEditor.Single);
  mPrompt.Remote := False;
  mPrompt.Loading := True;
  Open(mPrompt);
  Search('anna');
  Assert.IsFalse(FPopup.Parts.Timer.Enabled, 'noch sucht die Liste');
  FPopup.Refresh(PeoplePrompt(TAtlasIssueFieldEditor.Single));
  Assert.IsTrue(FPopup.Parts.Timer.Enabled);
  FPopup.Parts.Timer.OnTimer(FPopup.Parts.Timer);
  Assert.AreEqual('Suche anna', Taken);
  FPopup.Refresh(PeoplePrompt(TAtlasIssueFieldEditor.Single));
  Assert.IsFalse(FPopup.Parts.Timer.Enabled, 'nur einmal');
  FPopup.Discard;
  Open(mPrompt);
  FPopup.Refresh(PeoplePrompt(TAtlasIssueFieldEditor.Single));
  Assert.IsFalse(FPopup.Parts.Timer.Enabled, 'ohne Text keine Suche');
end;

procedure TAtlasIssueFieldPopupTests.SpaceTypesIntoTheSearch;
begin
  Open(ListPrompt(TAtlasIssueFieldEditor.Multi));
  Search('2.2.0');
  Assert.IsFalse(Press(VK_SPACE, []), 'das Leerzeichen gehört ins Suchfeld');
  Assert.AreEqual('v1', Marks(FPopup.Items), 'kein Häkchen');
  Search('2.2.0 rc');
  Assert.AreEqual(Integer(1), FPopup.Parts.List.Items.Count);
  Assert.IsTrue(Press(VK_SPACE, [ssCtrl]), 'Strg+Leertaste setzt das Häkchen');
  Assert.AreEqual('v1 v2', Marks(FPopup.Items));
  Press(VK_DOWN, []);
  Assert.IsTrue(Press(VK_SPACE, []), 'nach einer Pfeiltaste auch die Leertaste');
  Assert.AreEqual('v1', Marks(FPopup.Items));
  Search('2.2.0 r');
  Assert.IsFalse(Press(VK_SPACE, []), 'weiter getippt');
  Search('');
  Assert.IsTrue(Press(VK_SPACE, []), 'ohne Suchtext');
end;

procedure TAtlasIssueFieldPopupTests.SpaceTogglesAndClosingAnswers;
begin
  Open(ListPrompt(TAtlasIssueFieldEditor.Multi));
  Press(VK_DOWN, []);
  Press(VK_SPACE, []);
  Assert.AreEqual('v1 v2', Marks(FPopup.Items));
  Assert.AreEqual(2, FPopup.Parts.List.ItemIndex, 'Markierung bleibt');
  ClickRow(3, []);
  Assert.AreEqual('v1 v2 u1', Marks(FPopup.Items), 'ein Klick setzt nur das Häkchen');
  Assert.AreEqual('', Taken);
  Press(VK_RETURN, []);
  Assert.AreEqual('zu | 82-1 [v1,v2,u1]', Taken);
end;

procedure TAtlasIssueFieldPopupTests.MultiDiscardAndLeave;
begin
  Open(ListPrompt(TAtlasIssueFieldEditor.Multi));
  Press(VK_SPACE, []);
  Press(VK_ESCAPE, []);
  Assert.AreEqual('zu', Taken, 'Esc verwirft');
  Open(ListPrompt(TAtlasIssueFieldEditor.Multi));
  Press(VK_SPACE, []);
  Press(VK_DOWN, []);
  Press(VK_UP, []);
  Assert.AreEqual('-', Marks(FPopup.Items));
  Press(VK_SPACE, []);
  Press(VK_RETURN, []);
  Assert.AreEqual('zu', Taken, 'wie vorher');
  Open(ListPrompt(TAtlasIssueFieldEditor.Multi));
  Press(VK_SPACE, []);
  FPopup.OnDeactivate(FPopup);
  Assert.AreEqual('verlassen | 82-1 []', Taken, 'Klick daneben übernimmt');
end;

procedure TAtlasIssueFieldPopupTests.LoadedValuesArriveInOpenWindow;
var
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mPrompt := ListPrompt(TAtlasIssueFieldEditor.Multi);
  mPrompt.Items := nil;
  mPrompt.Loading := True;
  Open(mPrompt);
  Assert.AreEqual('Werte werden geladen …', FPopup.Parts.Note.Caption);
  Assert.IsFalse(FPopup.Parts.List.Visible, 'keine leere Liste');
  Search('2.');
  Press(VK_SPACE, []);
  mPrompt.Items := SampleItems;
  mPrompt.Loading := False;
  FPopup.Refresh(mPrompt);
  Assert.IsTrue(FPopup.Parts.List.Visible);
  Assert.AreEqual(Integer(2), FPopup.Parts.List.Items.Count, 'schon gefiltert');
  Assert.AreEqual('v1', Marks(FPopup.Items));
  Press(VK_RETURN, []);
  Assert.AreEqual('zu', Taken, 'die geladene Auswahl ist der Ausgangspunkt');
end;

procedure TAtlasIssueFieldPopupTests.StatusLineTellsWhy;
var
  mPrompt: TAtlasIssueFieldPrompt;
begin
  mPrompt := ListPrompt(TAtlasIssueFieldEditor.Single);
  mPrompt.Heading := 'Erlaubte Übergänge';
  mPrompt.Items := nil;
  Open(mPrompt);
  Assert.AreEqual('Keine Werte', FPopup.Parts.Note.Caption);
  Assert.AreEqual('Erlaubte Übergänge', FPopup.Parts.Heading.Caption);
  mPrompt.Heading := '';
  mPrompt.Note := 'Der Tracker antwortet nicht.';
  FPopup.Refresh(mPrompt);
  Assert.AreEqual('Der Tracker antwortet nicht.', FPopup.Parts.Note.Caption);
  Assert.IsFalse(FPopup.Parts.Heading.Visible);
  mPrompt.Note := '';
  mPrompt.Items := SampleItems;
  FPopup.Refresh(mPrompt);
  Assert.IsFalse(FPopup.Parts.Note.Visible);
end;

procedure TAtlasIssueFieldPopupTests.LineIsCheckedBeforeAnswer;
begin
  Open(InputPrompt(TAtlasIssueFieldEditor.Line, '2h'));
  Assert.AreEqual('2h', FPopup.Parts.Input.Text);
  Assert.AreEqual('z. B. 2h 30m', FPopup.Parts.Hint.Caption);
  Enter('zwei');
  FProblem := 'Kein Zeitraum.';
  Press(VK_RETURN, []);
  Assert.AreEqual('Prüfung zwei', Taken, 'bleibt offen');
  Assert.AreEqual('Kein Zeitraum.', FPopup.Parts.Note.Caption);
  Enter('3h');
  Assert.IsFalse(FPopup.Parts.Note.Visible, 'nächste Eingabe nimmt die Meldung weg');
  FProblem := '';
  Press(VK_RETURN, []);
  Assert.AreEqual('Prüfung 3h | zu | 82-2 [] "3h"', Taken);
  Open(InputPrompt(TAtlasIssueFieldEditor.Line, '2h'));
  Press(VK_RETURN, []);
  Assert.AreEqual('zu', Taken, 'unverändert');
end;

procedure TAtlasIssueFieldPopupTests.MemoNeedsControlEnter;
begin
  Open(InputPrompt(TAtlasIssueFieldEditor.Memo, 'eins'#10'zwei'));
  Enter('eins'#13#10'drei');
  Press(VK_RETURN, []);
  Assert.AreEqual('', Taken, 'Enter ist eine neue Zeile');
  Press(VK_RETURN, [ssCtrl]);
  Assert.AreEqual('Prüfung eins/drei | zu | 82-2 [] "eins/drei"', Taken, 'Zeilenenden wie beim Tracker');
end;

procedure TAtlasIssueFieldPopupTests.LeavingKeepsTypedText;
begin
  Open(InputPrompt(TAtlasIssueFieldEditor.Memo, 'alt'));
  Enter('lange getippt');
  FPopup.OnDeactivate(FPopup);
  Assert.AreEqual('', Taken, 'bleibt offen');
  Enter('alt');
  FPopup.OnDeactivate(FPopup);
  Assert.AreEqual('verlassen', Taken);
end;

procedure TAtlasIssueFieldPopupTests.PeopleGetRoomForMark;
var
  mPeople, mValues: TAtlasIssueFieldPrompt;
  mAvatars: IAtlasAvatars;
  mPlain: Integer;
begin
  mPeople := ListPrompt(TAtlasIssueFieldEditor.Multi);
  mPeople.Items := PeopleItems;
  mValues := ListPrompt(TAtlasIssueFieldEditor.Multi);
  mValues.Remote := True;
  Open(mPeople);
  mPlain := FPopup.Parts.List.ItemHeight;
  FPopup.Discard;
  mAvatars := TAtlasFakeAvatars.Create;
  TAtlasAvatarPainter.Source := mAvatars;
  try
    Open(mValues);
    Assert.AreEqual(mPlain, FPopup.Parts.List.ItemHeight, 'eine Suche allein macht keine Personen');
    FPopup.Discard;
    Open(mPeople);
    Assert.IsTrue(FPopup.Parts.List.ItemHeight > mPlain, 'Platz für den Kreis');
    Press(VK_DOWN, []);
    Press(VK_SPACE, []);
    Assert.AreEqual('v1 v2', Marks(FPopup.Items), 'bedient wie vorher');
    Press(VK_ESCAPE, []);
  finally
    TAtlasAvatarPainter.Source := nil;
  end;
end;

procedure TAtlasIssueFieldPopupTests.LoadedPeopleGetRoomToo;
var
  mPrompt: TAtlasIssueFieldPrompt;
  mAvatars: IAtlasAvatars;
  mPlain: Integer;
begin
  mAvatars := TAtlasFakeAvatars.Create;
  TAtlasAvatarPainter.Source := mAvatars;
  try
    mPrompt := ListPrompt(TAtlasIssueFieldEditor.Single);
    mPrompt.Items := Copy(mPrompt.Items, 0, 2);
    Open(mPrompt);
    mPlain := FPopup.Parts.List.ItemHeight;
    mPrompt.Items := PeopleItems;
    FPopup.Refresh(mPrompt);
    Assert.IsTrue(FPopup.Parts.List.ItemHeight > mPlain);
    FPopup.Discard;
  finally
    TAtlasAvatarPainter.Source := nil;
  end;
end;

procedure TAtlasIssueFieldPopupTests.EnglishTexts;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Open(ListPrompt(TAtlasIssueFieldEditor.Multi));
  Assert.AreEqual('Space (Ctrl+Space while searching): check mark · Enter: apply · Esc: discard',
    FPopup.Parts.Hint.Caption);
  Search('nothing here');
  Assert.AreEqual('No matches', FPopup.Parts.Note.Caption);
  FPopup.Discard;
  Open(InputPrompt(TAtlasIssueFieldEditor.Memo, ''));
  Assert.AreEqual('z. B. 2h 30m'#13#10'Ctrl+Enter: apply · Esc: discard', FPopup.Parts.Hint.Caption);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldItemsTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldPopupLayoutTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldDrawTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldPopupTests);

end.
