unit Atlas.IDE.VersionControl.Shelf.Hosting.View.Tests;

// Zeilen und Texte der Liste „Beiseitegelegt“ (#898): Überschrift, Suche, Zellen, Einzelheiten und der Vergleich bei
// einem Konflikt, auf Deutsch und Englisch.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasShelfViewTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HeadingNamesTheGroup;
    [Test]
    procedure SearchLooksEverywhere;
    [Test]
    procedure CellsShowMethodPlaceAndName;
    [Test]
    procedure TitleFallsBackToThePlace;
    [Test]
    procedure DetailsShowOriginAndLines;
    [Test]
    procedure SummaryCounts;
    [Test]
    procedure ConflictShowsBothSides;
    [Test]
    procedure ConflictStaysInAShortFile;
    /// <summary>Darüber kamen 50 Zeilen dazu: Der Vergleich zeigt die Stelle, an der die Umgebung jetzt steht, nicht
    /// die alte Zeilennummer.</summary>
    [Test]
    procedure ConflictFollowsTheMovedPlace;
    [Test]
    procedure TextsInBothLanguages;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Shelf.Contract,
  Atlas.IDE.VersionControl.Shelf.Hosting.View,
  Atlas.IDE.VersionControl.Shelf.Hosting.Texts;

/// <summary>Zeile 12 von Kasse.pas geändert, mit je einer Zeile Umgebung.</summary>
function Sample(const AMethod, AName: string): TAtlasShelfEntry;
begin
  Result := Default(TAtlasShelfEntry);
  Result.FileName := 'Kasse.pas';
  Result.Method := AMethod;
  Result.Name := AName;
  Result.Hunk.Line := 11;
  Result.Hunk.Before := ['begin'];
  Result.Hunk.OldLines := ['  Alt;'];
  Result.Hunk.NewLines := ['  Neu;', '  Mehr;'];
  Result.Hunk.After := ['end;'];
end;

{ TAtlasShelfViewTests }

procedure TAtlasShelfViewTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasShelfViewTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasShelfViewTests.HeadingNamesTheGroup;
begin
  Assert.AreEqual('Beiseitegelegte Blöcke: Kasse.groupproj', TAtlasShelfView.Heading('Kasse.groupproj'));
  Assert.AreEqual('Beiseitegelegte Blöcke ohne Projekt', TAtlasShelfView.Heading(''));
end;

procedure TAtlasShelfViewTests.SearchLooksEverywhere;
var
  mEntries: TAtlasShelfEntries;
begin
  mEntries := [Sample('TKasse.Buchen', 'Rabatt'), Sample('TKasse.Storno', '')];
  mEntries[1].Hunk.NewLines := ['  Zurueck;'];
  Assert.AreEqual(2, Integer(Length(TAtlasShelfView.Matching(mEntries, ' '))));
  Assert.AreEqual(2, Integer(Length(TAtlasShelfView.Matching(mEntries, 'kasse.pas:12'))));
  Assert.AreEqual('TKasse.Buchen', TAtlasShelfView.Matching(mEntries, 'rabatt')[0].Method);
  Assert.AreEqual('TKasse.Storno', TAtlasShelfView.Matching(mEntries, 'STORNO')[0].Method);
  Assert.AreEqual('TKasse.Storno', TAtlasShelfView.Matching(mEntries, 'zurueck')[0].Method);
  Assert.IsTrue(TAtlasShelfView.Matching(mEntries, 'fehlt') = nil);
end;

procedure TAtlasShelfViewTests.CellsShowMethodPlaceAndName;
var
  mCells: TArray<string>;
begin
  mCells := TAtlasShelfView.Cells(Sample('TKasse.Buchen', 'Rabatt'));
  Assert.AreEqual(4, Integer(Length(mCells)));
  Assert.AreEqual('TKasse.Buchen', mCells[0]);
  Assert.AreEqual('Kasse.pas:12', mCells[1]);
  Assert.AreEqual('Rabatt', mCells[3]);
  Assert.AreEqual('(außerhalb einer Methode)', TAtlasShelfView.Cells(Sample('', ''))[0]);
end;

procedure TAtlasShelfViewTests.TitleFallsBackToThePlace;
begin
  Assert.AreEqual('TKasse.Buchen', TAtlasShelfView.Title(Sample('TKasse.Buchen', 'x')));
  Assert.AreEqual('Kasse.pas:12', TAtlasShelfView.Title(Sample('', 'x')));
end;

procedure TAtlasShelfViewTests.DetailsShowOriginAndLines;
var
  mEntry: TAtlasShelfEntry;
begin
  mEntry := Sample('TKasse.Buchen', '');
  Assert.AreEqual(string.Join(sLineBreak, ['Kasse.pas', 'Alter Stand: Branch „develop“', '', '@@ -11,3 +11,4 @@',
    ' begin', '-  Alt;', '+  Neu;', '+  Mehr;', ' end;']), TAtlasShelfView.Details(mEntry, 'Branch „develop“'));
  mEntry.Revision := 'r42';
  Assert.Contains(TAtlasShelfView.Details(mEntry, 'BASE'), 'Alter Stand: BASE · Revision r42');
end;

procedure TAtlasShelfViewTests.SummaryCounts;
begin
  Assert.AreEqual('1 Block', TAtlasShelfView.Summary(1));
  Assert.AreEqual('3 Blöcke', TAtlasShelfView.Summary(3));
end;

procedure TAtlasShelfViewTests.ConflictShowsBothSides;
var
  mLines: TArray<string>;
  mSides: TAtlasShelfSides;
begin
  mLines := nil;
  SetLength(mLines, 20);
  mLines[10] := 'begin';
  mLines[11] := '  Anders;';
  mLines[12] := 'end;';
  mSides := TAtlasShelfView.Conflict(Sample('', ''), mLines);
  Assert.AreEqual('begin|  Anders;|end;', string.Join('|', mSides.Current));
  Assert.AreEqual('begin|  Neu;|  Mehr;|end;', string.Join('|', mSides.Shelved));
end;

procedure TAtlasShelfViewTests.ConflictStaysInAShortFile;
begin
  Assert.AreEqual('b|c|d', string.Join('|', TAtlasShelfView.Conflict(Sample('', ''), ['a', 'b', 'c', 'd']).Current));
  Assert.AreEqual('a', string.Join('|', TAtlasShelfView.Conflict(Sample('', ''), ['a']).Current));
end;

procedure TAtlasShelfViewTests.ConflictFollowsTheMovedPlace;
const
  cCount = 100;
  cMoved = 60;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := nil;
  SetLength(mLines, cCount);
  for mIndex := 0 to High(mLines) do
  begin
    mLines[mIndex] := 'x' + IntToStr(mIndex);
  end;
  mLines[cMoved] := 'begin';
  mLines[cMoved + 1] := '  Anders;';
  mLines[cMoved + 2] := 'end;';
  Assert.AreEqual('begin|  Anders;|end;', string.Join('|', TAtlasShelfView.Conflict(Sample('', ''), mLines).Current));
  // Eine einzelne gleiche Zeile an der alten Stelle zählt weniger als zwei an der neuen.
  mLines[10] := 'begin';
  Assert.AreEqual('begin|  Anders;|end;', string.Join('|', TAtlasShelfView.Conflict(Sample('', ''), mLines).Current));
end;

procedure TAtlasShelfViewTests.TextsInBothLanguages;
var
  mId: TAtlasShelfTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasShelfTextId) to High(TAtlasShelfTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasShelfTexts.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreNotEqual('', mGerman);
    Assert.AreNotEqual('', TAtlasShelfTexts.Text(mId));
    // Gleich viele Platzhalter, damit Fmt in beiden Sprachen geht.
    Assert.AreEqual(Integer(Length(mGerman.Split(['%']))), Integer(Length(TAtlasShelfTexts.Text(mId).Split(['%']))));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasShelfViewTests);

end.
