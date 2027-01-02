/// <summary>Tests zu den Entscheidungen des Fensters „Atlas-Board“ ohne Fenster (#4382).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.BoardFrame.Choices.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Klappen, Loslassen, Tooltip, Auswahlen, Statuszeile, Kontextmenü und Texte des Boards.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBoardFrameChoicesTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: Integer;
  public
    /// <summary>Deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Schmal klappt die Kopfzeile ihre Spalte, neben ihr und auf einer Karte nichts.</summary>
    [Test]
    procedure NarrowHeaderFolds;
    /// <summary>Breit klappt der Name die Swimlane, auch die der Karten ohne Wert.</summary>
    [Test]
    procedure LaneNameFolds;
    /// <summary>Gezogen wird erst ab dem Abstand, in jede Richtung.</summary>
    [Test]
    procedure DragStartsBeyondDistance;
    /// <summary>Loslassen auf derselben Karte öffnet, woanders nicht.</summary>
    [Test]
    procedure ReleaseOpensSameCard;
    /// <summary>Dasselbe Tag filtert, verschiedene tun nichts; beides sperrt den Doppelklick.</summary>
    [Test]
    procedure ReleaseOnTagFilters;
    /// <summary>Gezogenes wird nur verschoben, wenn die Regeln es zulassen; nach einer Sperre geschieht nichts.
    /// </summary>
    [Test]
    procedure ReleaseMovesOnlyWhenAllowed;
    /// <summary>Tooltip: der des Chips, sonst der Grund der Sperre über den Tags.</summary>
    [Test]
    procedure HintPutsReasonFirst;
    /// <summary>Links vom Kreis und darunter gilt der Tooltip der Karte nur neben dem Kreis.</summary>
    [Test]
    procedure AreaLeavesOutPerson;
    /// <summary>Boards stehen nur bei mehreren zur Wahl.</summary>
    [Test]
    procedure BoardsNeedMoreThanOne;
    /// <summary>Ein gezeigter Sprint, den der Tracker nicht mehr nennt, steht trotzdem in der Liste.</summary>
    [Test]
    procedure MissingSprintIsAdded;
    /// <summary>Der Grund einer Sperre verdeckt den Text, bis er abgelöst wird oder nicht mehr gilt.</summary>
    [Test]
    procedure ReasonCoversStatus;
    /// <summary>Jeder Eintrag des Kontextmenüs hat seinen Text und seine Sperre.</summary>
    [Test]
    procedure MenuNamesAndLocks;
    /// <summary>Spalten heißen wie im Tracker, bei GitHub ohne Projekt „Offen“ und „Geschlossen“.</summary>
    [Test]
    procedure ColumnNames;
    /// <summary>„Nur meine“ nennt der leere Hinweis nur, wenn es andere Karten gibt.</summary>
    [Test]
    procedure EmptyTextNamesFilter;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Hosting.BoardFrame.Choices,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout.TestSupport;

/// <summary>Anordnung von ASnapshot mit allen vier Karten in der Breite AWidth.</summary>
function LayoutOf(const ASnapshot: TAtlasBoardSnapshot; AWidth: Integer): TAtlasBoardLayout;
begin
  Result := TAtlasBoardLayout.Build(ASnapshot, TArray<Integer>.Create(0, 1, 2, 3), AWidth, nil,
    TAtlasBoardMetrics.Create(15, 0));
end;

/// <summary>Mitte von AArea.</summary>
function MiddleOf(const AArea: TRect): TPoint;
begin
  Result := Point((AArea.Left + AArea.Right) div 2, (AArea.Top + AArea.Bottom) div 2);
end;

/// <summary>Loslassen der Karte 2 über der Karte AUnder, mit den Tags APressed und AReleased.</summary>
function ReleaseOf(AUnder: Integer; const APressed, AReleased: string): TAtlasBoardRelease;
begin
  Result := Default(TAtlasBoardRelease);
  Result.Card := 2;
  Result.Under := AUnder;
  Result.Pressed := APressed;
  Result.Released := AReleased;
end;

/// <summary>Folge von ARelease als Zahl für Assert.</summary>
function OutcomeOf(const ARelease: TAtlasBoardRelease; ACanMove: Boolean): Integer;
begin
  Result := Ord(ARelease.Outcome(ACanMove));
end;

{ TAtlasBoardFrameChoicesTests }

procedure TAtlasBoardFrameChoicesTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasBoardFrameChoicesTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasBoardFrameChoicesTests.NarrowHeaderFolds;
var
  mLayout: TAtlasBoardLayout;
  mFolds: TAtlasBoardFolds;
  mPoint: TPoint;
begin
  mFolds := TAtlasBoardFolds.Create;
  try
    mLayout := LayoutOf(SampleBoard, 200);
    Assert.IsTrue(mLayout.Narrow);
    mPoint := MiddleOf(mLayout.Headers[1]);
    Assert.IsTrue(TAtlasBoardFold.At(mLayout, mPoint, -1).Toggle(mFolds));
    Assert.IsTrue(mFolds.Collapsed(mLayout.Columns[1]));
    Assert.IsFalse(TAtlasBoardFold.At(mLayout, mPoint, 0).Toggle(mFolds), 'auf einer Karte');
    Assert.IsFalse(TAtlasBoardFold.At(mLayout, Point(-5, -5), -1).Toggle(mFolds), 'daneben');
    mLayout := LayoutOf(SampleBoard, 2000);
    Assert.IsFalse(TAtlasBoardFold.At(mLayout, MiddleOf(mLayout.Headers[1]), -1).Toggle(mFolds), 'breit');
  finally
    mFolds.Free;
  end;
end;

procedure TAtlasBoardFrameChoicesTests.LaneNameFolds;
var
  mBoard: TAtlasBoardSnapshot;
  mLayout: TAtlasBoardLayout;
  mFolds: TAtlasBoardFolds;
  mIndex: Integer;
begin
  mBoard := SampleBoard;
  mBoard.Swimlanes.Fields := TArray<string>.Create('Assignee');
  mBoard.Cards[0].Lane := 'Marco';
  mBoard.Cards[0].LaneId := 'marco';
  mLayout := LayoutOf(mBoard, 2000);
  Assert.AreEqual(2, Integer(Length(mLayout.Lanes)), 'Marco und die Karten ohne Wert');
  mFolds := TAtlasBoardFolds.Create;
  try
    for mIndex := 0 to High(mLayout.Lanes) do
    begin
      Assert.IsTrue(TAtlasBoardFold.At(mLayout, MiddleOf(mLayout.LaneBoxes[mIndex]), -1).Toggle(mFolds));
      Assert.IsTrue(mFolds.LaneCollapsed(TAtlasBoardLayout.LaneKey(mLayout.Lanes[mIndex])), IntToStr(mIndex));
    end;
  finally
    mFolds.Free;
  end;
end;

procedure TAtlasBoardFrameChoicesTests.DragStartsBeyondDistance;
begin
  Assert.IsFalse(TAtlasBoardPointer.Lifted(Point(10, 10), Point(15, 5), 5));
  Assert.IsTrue(TAtlasBoardPointer.Lifted(Point(10, 10), Point(4, 10), 5));
  Assert.IsTrue(TAtlasBoardPointer.Lifted(Point(10, 10), Point(10, 16), 5));
end;

procedure TAtlasBoardFrameChoicesTests.ReleaseOpensSameCard;
var
  mRelease: TAtlasBoardRelease;
begin
  Assert.AreEqual(Ord(TAtlasBoardReleaseKind.Open), OutcomeOf(ReleaseOf(2, '', ''), False));
  Assert.IsFalse(ReleaseOf(2, '', '').TagClicked);
  Assert.AreEqual(Ord(TAtlasBoardReleaseKind.None), OutcomeOf(ReleaseOf(1, '', ''), True), 'andere Karte');
  mRelease := ReleaseOf(-1, '', '');
  mRelease.Card := -1;
  Assert.AreEqual(Ord(TAtlasBoardReleaseKind.None), OutcomeOf(mRelease, True), 'keine Karte gedrückt');
end;

procedure TAtlasBoardFrameChoicesTests.ReleaseOnTagFilters;
begin
  Assert.AreEqual(Ord(TAtlasBoardReleaseKind.Tag), OutcomeOf(ReleaseOf(2, 'Star', 'Star'), False));
  Assert.AreEqual(Ord(TAtlasBoardReleaseKind.None), OutcomeOf(ReleaseOf(2, 'Star', 'Bug'), False));
  Assert.AreEqual(Ord(TAtlasBoardReleaseKind.None), OutcomeOf(ReleaseOf(2, 'Star', ''), False));
  Assert.AreEqual(Ord(TAtlasBoardReleaseKind.None), OutcomeOf(ReleaseOf(2, '', 'Star'), False));
  Assert.IsTrue(ReleaseOf(2, 'Star', 'Star').TagClicked);
  Assert.IsTrue(ReleaseOf(2, '', 'Star').TagClicked);
  Assert.IsFalse(ReleaseOf(1, 'Star', 'Star').TagClicked, 'kein Klick');
end;

procedure TAtlasBoardFrameChoicesTests.ReleaseMovesOnlyWhenAllowed;
var
  mRelease: TAtlasBoardRelease;
begin
  mRelease := ReleaseOf(2, '', '');
  mRelease.Dragging := True;
  Assert.AreEqual(Ord(TAtlasBoardReleaseKind.Move), OutcomeOf(mRelease, True));
  Assert.AreEqual(Ord(TAtlasBoardReleaseKind.None), OutcomeOf(mRelease, False), 'auch über sich selbst kein Klick');
  mRelease.Dragging := False;
  mRelease.Refused := True;
  Assert.AreEqual(Ord(TAtlasBoardReleaseKind.None), OutcomeOf(mRelease, True), 'gesperrt');
end;

procedure TAtlasBoardFrameChoicesTests.HintPutsReasonFirst;
begin
  Assert.AreEqual('Tag Star', TAtlasBoardPointer.CardHint('Star', 'Tag Star', 'Kein Recht'));
  Assert.AreEqual('Kein Recht' + sLineBreak + 'Star, Bug', TAtlasBoardPointer.CardHint('', 'Star, Bug', 'Kein Recht'));
  Assert.AreEqual('Kein Recht', TAtlasBoardPointer.CardHint('', '', 'Kein Recht'));
  Assert.AreEqual('Star, Bug', TAtlasBoardPointer.CardHint('', 'Star, Bug', ''));
end;

procedure TAtlasBoardFrameChoicesTests.AreaLeavesOutPerson;
var
  mCard, mPerson: TRect;
begin
  mCard := Rect(0, 0, 100, 60);
  mPerson := Rect(80, 4, 96, 20);
  Assert.AreEqual(80, TAtlasBoardPointer.WithoutPerson(mCard, mPerson, Point(10, 10)).Right);
  Assert.AreEqual(20, TAtlasBoardPointer.WithoutPerson(mCard, mPerson, Point(90, 40)).Top);
  Assert.IsTrue(TAtlasBoardPointer.WithoutPerson(mCard, TRect.Empty, Point(90, 10)) = mCard, 'ohne Zuständigen');
end;

procedure TAtlasBoardFrameChoicesTests.BoardsNeedMoreThanOne;
var
  mBoard: TAtlasBoardSnapshot;
  mPick: TAtlasBoardPick;
  mId: string;
begin
  mBoard := SampleBoard;
  mBoard.Boards := [TAtlasBoardRef.Create('b1', 'Kasse')];
  mBoard.Board := TAtlasBoardRef.Create('B2', 'Lager');
  Assert.IsFalse(TAtlasBoardPick.Boards(mBoard).Shown);
  Assert.AreEqual(-1, TAtlasBoardPick.Boards(mBoard).Selected);
  mBoard.Boards := [TAtlasBoardRef.Create('b1', 'Kasse'), TAtlasBoardRef.Create('b2', 'Lager')];
  mPick := TAtlasBoardPick.Boards(mBoard);
  Assert.IsTrue(mPick.Shown);
  Assert.AreEqual('Kasse,Lager', string.Join(',', mPick.Names));
  Assert.AreEqual(1, mPick.Selected, 'ohne auf Groß- und Kleinschreibung zu achten');
  Assert.IsTrue(mPick.IdAt(0, mId));
  Assert.AreEqual('b1', mId);
  Assert.IsFalse(mPick.IdAt(2, mId));
  Assert.IsFalse(mPick.IdAt(-1, mId));
  Assert.AreEqual('', mId);
end;

procedure TAtlasBoardFrameChoicesTests.MissingSprintIsAdded;
var
  mBoard: TAtlasBoardSnapshot;
  mSprint: TAtlasBoardSprint;
  mPick: TAtlasBoardPick;
begin
  mBoard := SampleBoard;
  Assert.IsFalse(TAtlasBoardPick.Sprints(mBoard).Shown, 'ohne Sprints');
  mSprint := Default(TAtlasBoardSprint);
  mSprint.Id := 's1';
  mSprint.Name := 'Sprint 1';
  mBoard.Sprints := [mSprint];
  mBoard.Sprint := mSprint;
  mPick := TAtlasBoardPick.Sprints(mBoard);
  Assert.AreEqual('Sprint 1', string.Join(',', mPick.Names));
  Assert.AreEqual(0, mPick.Selected);
  mBoard.Sprint.Id := 's0';
  mBoard.Sprint.Name := 'Sprint 0';
  mPick := TAtlasBoardPick.Sprints(mBoard);
  Assert.AreEqual('Sprint 1,Sprint 0', string.Join(',', mPick.Names));
  Assert.AreEqual(1, mPick.Selected);
  Assert.AreEqual('s0', mPick.Ids[1]);
end;

procedure TAtlasBoardFrameChoicesTests.ReasonCoversStatus;
var
  mStatus: TAtlasBoardStatusText;
  mLock: TAtlasBoardCardLock;
begin
  mStatus := Default(TAtlasBoardStatusText);
  mStatus.Show('Stand vom Montag');
  Assert.IsFalse(mStatus.Refuse(''), 'frei');
  Assert.AreEqual('Stand vom Montag', mStatus.Shown);
  Assert.IsTrue(mStatus.Refuse('Kein Recht'));
  Assert.AreEqual('Kein Recht', mStatus.Shown);
  mLock := Default(TAtlasBoardCardLock);
  mLock.Start := 'Kein Recht';
  mStatus.LocksChanged([Default(TAtlasBoardCardLock), mLock]);
  Assert.AreEqual('Kein Recht', mStatus.Shown, 'gilt noch für eine Karte');
  mStatus.LocksChanged([Default(TAtlasBoardCardLock)]);
  Assert.AreEqual('Stand vom Montag', mStatus.Shown);
  mStatus.Refuse('Kein Recht');
  mLock := Default(TAtlasBoardCardLock);
  mLock.Move := 'Kein Recht';
  mStatus.LocksChanged([mLock]);
  Assert.AreEqual('Kein Recht', mStatus.Shown, '#4629: Grund fürs Verschieben');
  mStatus.Refuse('Kein Recht');
  mStatus.Show('');
  Assert.AreEqual('', mStatus.Shown, 'der neue Text löst den Grund ab');
end;

procedure TAtlasBoardFrameChoicesTests.MenuNamesAndLocks;
var
  mLock: TAtlasBoardCardLock;
begin
  mLock := Default(TAtlasBoardCardLock);
  mLock.Move := 'M';
  mLock.Change := 'C';
  mLock.Start := 'S';
  mLock.Review := 'R';
  Assert.AreEqual('Beginnen', TAtlasBoardMenuText.Caption(TAtlasBoardMenuCommand.Start));
  Assert.AreEqual('Mir zuweisen', TAtlasBoardMenuText.Caption(TAtlasBoardMenuCommand.Assign));
  Assert.AreEqual('Vorschau', TAtlasBoardMenuText.Caption(TAtlasBoardMenuCommand.Preview));
  Assert.AreEqual('Im Browser öffnen', TAtlasBoardMenuText.Caption(TAtlasBoardMenuCommand.Browse));
  Assert.AreEqual('Kennung kopieren', TAtlasBoardMenuText.Caption(TAtlasBoardMenuCommand.Copy));
  Assert.AreEqual('S', TAtlasBoardMenuText.Lock(TAtlasBoardMenuCommand.Start, mLock));
  Assert.AreEqual('R', TAtlasBoardMenuText.Lock(TAtlasBoardMenuCommand.Review, mLock));
  Assert.AreEqual('C', TAtlasBoardMenuText.Lock(TAtlasBoardMenuCommand.Assign, mLock));
  Assert.AreEqual('', TAtlasBoardMenuText.Lock(TAtlasBoardMenuCommand.Preview, mLock));
  Assert.AreEqual('', TAtlasBoardMenuText.Lock(TAtlasBoardMenuCommand.Browse, mLock));
  Assert.AreEqual('', TAtlasBoardMenuText.Lock(TAtlasBoardMenuCommand.Copy, mLock));
end;

procedure TAtlasBoardFrameChoicesTests.ColumnNames;
var
  mBoard: TAtlasBoardSnapshot;
begin
  mBoard := SampleBoard;
  Assert.AreEqual('In Arbeit', TAtlasBoardText.ColumnCaption(mBoard, 1));
  Assert.AreEqual('Ohne Spalte', TAtlasBoardText.ColumnCaption(mBoard, -1));
  Assert.AreEqual('Ohne Spalte', TAtlasBoardText.ColumnCaption(mBoard, 3));
  mBoard.Kind := TAtlasBoardKind.Repository;
  Assert.AreEqual('Offen', TAtlasBoardText.ColumnCaption(mBoard, 1));
  Assert.AreEqual('Geschlossen', TAtlasBoardText.ColumnCaption(mBoard, 2));
end;

procedure TAtlasBoardFrameChoicesTests.EmptyTextNamesFilter;
begin
  Assert.IsTrue(TAtlasBoardText.EmptyText(SampleBoard, True).Contains('„Alle“'));
  Assert.IsFalse(TAtlasBoardText.EmptyText(SampleBoard, False).Contains('„Alle“'));
  Assert.IsFalse(TAtlasBoardText.EmptyText(TAtlasBoardSnapshot.Empty, True).Contains('„Alle“'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBoardFrameChoicesTests);

end.
