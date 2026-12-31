unit Atlas.IDE.Editor.MultiCursor.Internals.Box.Tests;

// Tests für den Rahmen der Mehrfachmarken (#2290): Rahmen über Zeilen wird je Zeile eine Marke, Breite 0 ohne
// Markierung, kurze Zeilen am Ende oder übersprungen, Tabs nach Anzeigespalten, Ziehen nach oben und links, Tasten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasCaretBoxesTests = class
  public
    /// <summary>Ohne laufendes Feature (leere Befehle) behält die IDE die Tasten; gesetzte Befehle bekommen
    /// Richtung und Schritt.</summary>
    [Test]
    procedure ActionsAnswerOnlyWhenSet;
    [Test]
    procedure BoxSelectsSameColumnsInEachLine;
    [Test]
    procedure ZeroWidthSetsCaretsWithoutSelection;
    [Test]
    procedure ShortLinesGetCaretAtLineEnd;
    [Test]
    procedure ShortLinesAreSkipped;
    [Test]
    procedure TabsFollowDisplayColumns;
    [Test]
    procedure DraggingUpAndLeftKeepsAnchorAtStart;
    [Test]
    procedure MissingLinesCountAsEmpty;
    [Test]
    procedure MovedStepsStopWithinText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Editor.MultiCursor.Contract,
  Atlas.IDE.Editor.MultiCursor.Internals.Box;

const
  cTab = 4;

function Box(AStartLine, AStartColumn, AStopLine, AStopColumn: Integer): TAtlasCaretBox;
begin
  Result.StartLine := AStartLine;
  Result.StartColumn := AStartColumn;
  Result.StopLine := AStopLine;
  Result.StopColumn := AStopColumn;
end;

procedure CheckCaret(const ACaret: TAtlasCaret; ALine, AAnchor, ACharacter: Integer; const AWhat: string);
begin
  Assert.AreEqual(ALine, ACaret.Line, AWhat + ': Zeile');
  Assert.AreEqual(ALine, ACaret.AnchorLine, AWhat + ': Ankerzeile');
  Assert.AreEqual(AAnchor, ACaret.AnchorCharacter, AWhat + ': Anker');
  Assert.AreEqual(ACharacter, ACaret.Character, AWhat + ': Zeichen');
end;

function Timer: TArray<string>;
begin
  Result := TArray<string>.Create('  FPreviewTimer := TTimer.Create(Self);', '  FPreviewTimer.Enabled := False;',
    '  FPreviewTimer.Interval := 150;', '  FPreviewTimer.OnTimer := PreviewTick;');
end;

{ TAtlasCaretBoxesTests }

procedure TAtlasCaretBoxesTests.BoxSelectsSameColumnsInEachLine;
var
  mCarets: TAtlasCarets;
  mIndex: Integer;
begin
  mCarets := TAtlasCaretBoxes.Carets(Timer, Box(10, 2, 13, 15), cTab, TAtlasBoxShortLines.LineEnd);
  Assert.AreEqual(4, Integer(Length(mCarets)));
  for mIndex := 0 to High(mCarets) do
  begin
    CheckCaret(mCarets[mIndex], 10 + mIndex, 2, 15, 'Zeile ' + mIndex.ToString);
  end;
end;

procedure TAtlasCaretBoxesTests.ZeroWidthSetsCaretsWithoutSelection;
var
  mCarets: TAtlasCarets;
begin
  mCarets := TAtlasCaretBoxes.Carets(Timer, Box(0, 2, 3, 2), cTab, TAtlasBoxShortLines.LineEnd);
  Assert.AreEqual(4, Integer(Length(mCarets)));
  Assert.IsFalse(mCarets[0].HasSelection, 'erste');
  Assert.IsFalse(mCarets[3].HasSelection, 'letzte');
  CheckCaret(mCarets[3], 3, 2, 2, 'letzte');
end;

procedure TAtlasCaretBoxesTests.ShortLinesGetCaretAtLineEnd;
var
  mCarets: TAtlasCarets;
begin
  mCarets := TAtlasCaretBoxes.Carets(TArray<string>.Create('abcdefgh', 'ab', 'abcdef'), Box(0, 4, 2, 7), cTab,
    TAtlasBoxShortLines.LineEnd);
  Assert.AreEqual(3, Integer(Length(mCarets)));
  CheckCaret(mCarets[0], 0, 4, 7, 'lang');
  CheckCaret(mCarets[1], 1, 2, 2, 'kurz: am Ende ohne Markierung');
  CheckCaret(mCarets[2], 2, 4, 6, 'erreicht nur die linke Kante');
end;

procedure TAtlasCaretBoxesTests.ShortLinesAreSkipped;
var
  mCarets: TAtlasCarets;
begin
  mCarets := TAtlasCaretBoxes.Carets(TArray<string>.Create('abcdefgh', 'ab', 'abcdef'), Box(0, 4, 2, 4), cTab,
    TAtlasBoxShortLines.Skip);
  Assert.AreEqual(2, Integer(Length(mCarets)));
  CheckCaret(mCarets[0], 0, 4, 4, 'erste');
  CheckCaret(mCarets[1], 2, 4, 4, 'dritte');
  Assert.AreEqual(0, Integer(Length(TAtlasCaretBoxes.Carets(TArray<string>.Create('a', ''), Box(0, 5, 1, 6), cTab,
    TAtlasBoxShortLines.Skip))), 'alle zu kurz');
end;

procedure TAtlasCaretBoxesTests.TabsFollowDisplayColumns;
var
  mCarets: TAtlasCarets;
begin
  // Spalte 4 bis 7: hinter dem Tab bzw. hinter vier Leerzeichen.
  mCarets := TAtlasCaretBoxes.Carets(TArray<string>.Create(#9'abcd', '    abcd', 'ab'#9'cdef'), Box(0, 4, 2, 7),
    cTab, TAtlasBoxShortLines.LineEnd);
  Assert.AreEqual(3, Integer(Length(mCarets)));
  CheckCaret(mCarets[0], 0, 1, 4, 'Tab');
  CheckCaret(mCarets[1], 1, 4, 7, 'Leerzeichen');
  CheckCaret(mCarets[2], 2, 3, 6, 'Tab mitten in der Zeile');
end;

procedure TAtlasCaretBoxesTests.DraggingUpAndLeftKeepsAnchorAtStart;
var
  mCarets: TAtlasCarets;
begin
  mCarets := TAtlasCaretBoxes.Carets(Timer, Box(13, 15, 10, 2), cTab, TAtlasBoxShortLines.LineEnd);
  Assert.AreEqual(4, Integer(Length(mCarets)));
  CheckCaret(mCarets[0], 10, 15, 2, 'oben ist die Hauptmarke');
  CheckCaret(mCarets[3], 13, 15, 2, 'unten');
end;

procedure TAtlasCaretBoxesTests.MissingLinesCountAsEmpty;
var
  mCarets: TAtlasCarets;
begin
  mCarets := TAtlasCaretBoxes.Carets(TArray<string>.Create('abc'), Box(5, 1, 6, 2), cTab,
    TAtlasBoxShortLines.LineEnd);
  Assert.AreEqual(2, Integer(Length(mCarets)));
  CheckCaret(mCarets[1], 6, 0, 0, 'fehlende Zeile');
end;

procedure TAtlasCaretBoxesTests.MovedStepsStopWithinText;
var
  mBox: TAtlasCaretBox;
begin
  mBox := TAtlasCaretBox.At(0, 0);
  mBox := TAtlasCaretBoxes.Moved(mBox, TAtlasCaretMove.Up, 3);
  mBox := TAtlasCaretBoxes.Moved(mBox, TAtlasCaretMove.Left, 3);
  Assert.AreEqual(0, mBox.StopLine, 'nicht über die erste Zeile');
  Assert.AreEqual(0, mBox.StopColumn, 'nicht vor Spalte 0');
  mBox := TAtlasCaretBoxes.Moved(mBox, TAtlasCaretMove.Down, 3);
  mBox := TAtlasCaretBoxes.Moved(mBox, TAtlasCaretMove.Down, 3);
  mBox := TAtlasCaretBoxes.Moved(mBox, TAtlasCaretMove.Down, 3);
  mBox := TAtlasCaretBoxes.Moved(mBox, TAtlasCaretMove.Right, 3);
  mBox := TAtlasCaretBoxes.Moved(mBox, TAtlasCaretMove.LineEnd, 3);
  Assert.AreEqual(2, mBox.StopLine, 'nicht hinter die letzte Zeile');
  Assert.AreEqual(1, mBox.StopColumn, 'eine Spalte nach rechts');
  Assert.AreEqual(0, mBox.StartLine, 'Start bleibt');
  Assert.AreEqual(0, mBox.TopLine);
  Assert.AreEqual(2, mBox.BottomLine);
end;

procedure TAtlasCaretBoxesTests.ActionsAnswerOnlyWhenSet;
var
  mActions: TAtlasMultiCursorActions;
  mUp: Boolean;
  mMove: TAtlasCaretMove;
begin
  mActions := Default(TAtlasMultiCursorActions);
  Assert.IsFalse(mActions.RunVertical(True));
  Assert.IsFalse(mActions.RunBox(TAtlasCaretMove.Left));
  Assert.IsFalse(mActions.RunSequence);
  mUp := False;
  mMove := TAtlasCaretMove.Left;
  mActions.TryVertical :=
    function(AUp: Boolean): Boolean
    begin
      mUp := AUp;
      Result := True;
    end;
  mActions.TryBox :=
    function(AMove: TAtlasCaretMove): Boolean
    begin
      mMove := AMove;
      Result := AMove <> TAtlasCaretMove.Up;
    end;
  mActions.TrySequence :=
    function: Boolean
    begin
      Result := True;
    end;
  Assert.IsTrue(mActions.RunVertical(True));
  Assert.IsTrue(mUp, 'Richtung');
  Assert.IsTrue(mActions.RunBox(TAtlasCaretMove.WordRight));
  Assert.AreEqual(Ord(TAtlasCaretMove.WordRight), Ord(mMove));
  Assert.IsFalse(mActions.RunBox(TAtlasCaretMove.Up), 'Antwort des Befehls');
  Assert.IsTrue(mActions.RunSequence);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCaretBoxesTests);

end.
