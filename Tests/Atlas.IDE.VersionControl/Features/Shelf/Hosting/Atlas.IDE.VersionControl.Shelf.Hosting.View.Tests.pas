unit Atlas.IDE.VersionControl.Shelf.Hosting.View.Tests;

// Zeilen und Texte der Liste „Beiseitegelegt“ (#898): Überschrift, Suche, Zellen, Einzelheiten und Hinweise,
// auf Deutsch und Englisch.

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
    /// <summary>Jeder Hinweis hat seine Worte; nur None bleibt leer.</summary>
    [Test]
    procedure NoticesHaveTheirWords;
    [Test]
    procedure TextsInBothLanguages;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Shelf.Contract,
  Atlas.IDE.VersionControl.Shelf.Contract.Flow,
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

procedure TAtlasShelfViewTests.NoticesHaveTheirWords;
var
  mNotice: TAtlasShelfNotice;
  mKind: TAtlasShelfNoticeKind;
begin
  mNotice := Default(TAtlasShelfNotice);
  mNotice.Entry := Sample('TKasse.Buchen', '');
  mNotice.Line := 7;
  mNotice.Error := 'schreibgeschützt';
  Assert.AreEqual('', TAtlasShelfView.NoticeText(mNotice), 'None');
  for mKind := Succ(TAtlasShelfNoticeKind.None) to High(TAtlasShelfNoticeKind) do
  begin
    mNotice.Kind := mKind;
    Assert.AreNotEqual('', TAtlasShelfView.NoticeText(mNotice));
  end;
  mNotice.Kind := TAtlasShelfNoticeKind.EditFailed;
  Assert.AreEqual('schreibgeschützt', TAtlasShelfView.NoticeText(mNotice));
  mNotice.Kind := TAtlasShelfNoticeKind.Applied;
  Assert.AreEqual('Wieder angewendet: Kasse.pas, Zeile 7. „Zurückholen“ legt den Block erneut in die Liste.',
    TAtlasShelfView.NoticeText(mNotice));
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
