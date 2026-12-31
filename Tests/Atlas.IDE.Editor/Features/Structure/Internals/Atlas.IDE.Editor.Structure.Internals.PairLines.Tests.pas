unit Atlas.IDE.Editor.Structure.Internals.PairLines.Tests;

// Paare, Blocklinien und Bänder je Zeile in Editorspalten (#514, #653, #1788).

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Structure.Contract.PairLines;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasPairLinesTests = class
  private
    FSource: TAtlasPairSource;
    FLines: IAtlasPairLines;
    procedure Analyze;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MarksUseEditorColumns;
    [Test]
    procedure MarksEndWithTheRun;
    [Test]
    procedure RunAtAnotherPlaceHasNoMarks;
    [Test]
    procedure OwnersAreMarkedOnlyWhenWanted;
    [Test]
    procedure GuideKnowsOpenerAndCloser;
    [Test]
    procedure GuideStartsAtTheOwner;
    [Test]
    procedure NoGuidesOutsideTheText;
    [Test]
    procedure LineMatchesWithoutTrailingBlanks;
    [Test]
    procedure BandCoversTheLocalRoutine;
    [Test]
    procedure CurrentUntilTextOrSettingsChange;
  end;

implementation

uses
  Atlas.IDE.Editor.Structure.Internals.PairLines;

const
  /// Zeilen des Beispiels.
  cCallLine = 3;
  cIfLine = 6;
  cBeginLine = 7;
  cBodyLine = 8;
  cEndLine = 9;
  /// Spalte der Blocklinie von if … begin … end.
  cInnerColumn = 3;

/// Zahl der Zeichen eines Laufs, die zu einem Paar gehören; -1, wenn der Lauf nicht zur Analyse passt.
function MarkCount(const ALines: IAtlasPairLines; ALine: Integer; const AText: string; AColumn: Integer): Integer;
var
  mMarks: TArray<TAtlasPairMark>;
begin
  Result := -1;
  if ALines.RunMarks(ALine, AText, AColumn, mMarks) then
  begin
    Result := Length(mMarks);
  end;
end;

/// Blocklinie der Zeile ALine in Spalte AColumn.
function FindGuide(const ALines: IAtlasPairLines; ALine, AColumn: Integer; out AGuide: TAtlasPairLineGuide): Boolean;
var
  mGuide: TAtlasPairLineGuide;
begin
  Result := False;
  AGuide := Default(TAtlasPairLineGuide);
  for mGuide in ALines.Guides(ALine) do
  begin
    if mGuide.Column = AColumn then
    begin
      AGuide := mGuide;
      Result := True;
    end;
  end;
end;

{ TAtlasPairLinesTests }

procedure TAtlasPairLinesTests.Setup;
begin
  FSource := Default(TAtlasPairSource);
  FSource.Text := 'procedure A;'#10 +
    #9'procedure B;'#10 +
    #9'begin'#10 +
    #9#9'Foo(1);'#10 +
    #9'end;'#10 +
    'begin'#10 +
    '  if X then'#10 +
    '  begin'#10 +
    '    Y[1] := 2;'#10 +
    '  end;'#10 +
    'end;';
  FSource.TabWidth := 4;
  FSource.RoutineStyle := 'deeper';
  Analyze;
end;

procedure TAtlasPairLinesTests.TearDown;
begin
  FLines := nil;
  FSource := Default(TAtlasPairSource);
end;

procedure TAtlasPairLinesTests.Analyze;
begin
  FLines := TAtlasPairLines.Create(FSource);
end;

procedure TAtlasPairLinesTests.MarksUseEditorColumns;
var
  mMarks: TArray<TAtlasPairMark>;
begin
  // Zwei Tabs zu 4 Spalten: Foo beginnt in Spalte 9.
  Assert.IsTrue(FLines.RunMarks(cCallLine, 'Foo(1);', 9, mMarks));
  Assert.AreEqual(2, Integer(Length(mMarks)));
  Assert.AreEqual(3, mMarks[0].Index);
  Assert.AreEqual(12, mMarks[0].Token.Character);
  Assert.AreEqual(5, mMarks[1].Index);
  Assert.IsFalse(mMarks[1].Token.Unpaired);
end;

procedure TAtlasPairLinesTests.MarksEndWithTheRun;
var
  mMarks: TArray<TAtlasPairMark>;
begin
  Assert.IsTrue(FLines.RunMarks(cCallLine, '1)', 13, mMarks));
  Assert.AreEqual(1, Integer(Length(mMarks)));
  Assert.AreEqual(1, mMarks[0].Index);
end;

procedure TAtlasPairLinesTests.RunAtAnotherPlaceHasNoMarks;
begin
  Assert.AreEqual(-1, MarkCount(FLines, cCallLine, 'Foo(1);', 8));
  Assert.AreEqual(-1, MarkCount(FLines, cBodyLine, 'Foo(1);', 9));
  Assert.AreEqual(-1, MarkCount(FLines, -1, 'Foo(1);', 9));
  Assert.AreEqual(-1, MarkCount(FLines, 11, 'Foo(1);', 9));
end;

procedure TAtlasPairLinesTests.OwnersAreMarkedOnlyWhenWanted;
begin
  Assert.AreEqual(0, MarkCount(FLines, cIfLine, 'if X then', 3));
  FSource.Owners := True;
  Analyze;
  Assert.AreEqual(6, MarkCount(FLines, cIfLine, 'if X then', 3), 'if und then');
end;

procedure TAtlasPairLinesTests.GuideKnowsOpenerAndCloser;
var
  mGuide: TAtlasPairLineGuide;
begin
  Assert.IsFalse(FindGuide(FLines, cIfLine, cInnerColumn, mGuide));
  Assert.IsTrue(FindGuide(FLines, cBeginLine, cInnerColumn, mGuide));
  Assert.IsTrue(mGuide.First and not mGuide.Last, 'Öffner');
  Assert.AreEqual(1, mGuide.Depth);
  Assert.IsTrue(FindGuide(FLines, cBodyLine, cInnerColumn, mGuide));
  Assert.IsFalse(mGuide.First or mGuide.Last, 'dazwischen');
  Assert.IsTrue(FindGuide(FLines, cEndLine, cInnerColumn, mGuide));
  Assert.IsTrue(mGuide.Last and not mGuide.First, 'Schließer');
  // Der Rumpf der Routine umschließt den Block.
  Assert.AreEqual(2, Integer(Length(FLines.Guides(cBodyLine))));
end;

procedure TAtlasPairLinesTests.GuideStartsAtTheOwner;
var
  mGuide: TAtlasPairLineGuide;
begin
  FSource.Owners := True;
  Analyze;
  Assert.IsTrue(FindGuide(FLines, cIfLine, cInnerColumn, mGuide));
  Assert.IsTrue(mGuide.First);
  Assert.IsTrue(FindGuide(FLines, cBeginLine, cInnerColumn, mGuide));
  Assert.IsFalse(mGuide.First);
end;

procedure TAtlasPairLinesTests.NoGuidesOutsideTheText;
begin
  Assert.AreEqual(0, Integer(Length(FLines.Guides(-1))));
  Assert.AreEqual(0, Integer(Length(FLines.Guides(11))));
end;

procedure TAtlasPairLinesTests.LineMatchesWithoutTrailingBlanks;
begin
  Assert.IsTrue(FLines.LineMatches(cCallLine, #9#9'Foo(1);'));
  Assert.IsTrue(FLines.LineMatches(cCallLine, '        Foo(1);  '), 'Tabs aufgelöst, Leerraum am Ende');
  Assert.IsFalse(FLines.LineMatches(cCallLine, '    Foo(1);'));
  Assert.IsFalse(FLines.LineMatches(-1, ''));
  Assert.IsFalse(FLines.LineMatches(11, ''));
end;

procedure TAtlasPairLinesTests.BandCoversTheLocalRoutine;
var
  mDepth, mRoutine: Integer;
begin
  Assert.IsFalse(FLines.BandAt(cCallLine, mDepth, mRoutine), 'ausgeschaltet');
  FSource.RoutineBand := True;
  Analyze;
  Assert.IsTrue(FLines.BandAt(cCallLine, mDepth, mRoutine));
  Assert.AreEqual(1, mRoutine);
  Assert.IsFalse(FLines.BandAt(cBodyLine, mDepth, mRoutine), 'äußere Routine');
  Assert.IsFalse(FLines.BandAt(-1, mDepth, mRoutine));
  Assert.IsFalse(FLines.BandAt(11, mDepth, mRoutine));
end;

procedure TAtlasPairLinesTests.CurrentUntilTextOrSettingsChange;
var
  mSource: TAtlasPairSource;
begin
  mSource := FSource;
  Assert.IsTrue(FLines.Current(mSource));
  mSource.TabWidth := 8;
  Assert.IsTrue(FLines.Current(mSource), 'Tabweite allein zählt nicht');
  mSource.RoutineStyle := 'unbekannt';
  Assert.IsTrue(FLines.Current(mSource), 'gleiche Färbung unter anderem Namen');
  mSource.RoutineStyle := 'color';
  Assert.IsFalse(FLines.Current(mSource), 'Färbung');
  mSource := FSource;
  mSource.RoutineBand := True;
  Assert.IsFalse(FLines.Current(mSource), 'Band');
  mSource := FSource;
  mSource.Owners := True;
  Assert.IsFalse(FLines.Current(mSource), 'Besitzer');
  mSource := FSource;
  mSource.Text := mSource.Text + #10;
  Assert.IsFalse(FLines.Current(mSource), 'Text');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPairLinesTests);

end.
