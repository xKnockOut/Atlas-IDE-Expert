unit Atlas.IDE.Bookmarks.Marks.Hosting.TipTexts.Tests;

// Tooltips der Notizen und Lesezeichen: Ort mit gekürztem Pfad (#3337), „Zeile geändert“ (#3334), Erinnerung (#2553).

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasMarksTipTextTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NoteShowsStateAndPlace;
    [Test]
    procedure SeveralNotesShowPlaceOnce;
    [Test]
    procedure BookmarksShowNameAndPlace;
    /// <summary>Lesezeichen einer Gruppe haben keinen Namen; es gilt der, den auch die Liste zeigt.</summary>
    [Test]
    procedure UnnamedBookmarksShowDisplayName;
    [Test]
    procedure NothingWithoutMarks;
    [Test]
    procedure PlaceNamesReason;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Hosting.TipTexts;

const
  cPlace = 'C:\P\Kunde.pas:42 › TKunde.Runde';

function Note(const AText: string): TAtlasNoteView;
begin
  Result := Default(TAtlasNoteView);
  Result.Text := AText;
  Result.Created := EncodeDate(2026, 10, 15) + 0.5;
  Result.Location := cPlace;
end;

function Bookmark(const AName: string): TAtlasBookmarkView;
begin
  Result := Default(TAtlasBookmarkView);
  Result.Name := AName;
  Result.DisplayName := AName;
  Result.Location := cPlace;
end;

{ TAtlasMarksTipTextTests }

procedure TAtlasMarksTipTextTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasMarksTipTextTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasMarksTipTextTests.NoteShowsStateAndPlace;
var
  mNote: TAtlasNoteView;
  mTitle, mText: string;
begin
  mNote := Note('Rundung prüfen');
  TAtlasMarksTipTexts.Notes([mNote], mTitle, mText);
  Assert.AreEqual('Notiz vom ' + DateToStr(EncodeDate(2026, 10, 15), FormatSettings), mTitle);
  Assert.AreEqual('Rundung prüfen'#10#10 + cPlace, mText);
  mNote.LineChanged := True;
  mNote.RemindText := 'am 01.11.2026';
  TAtlasMarksTipTexts.Notes([mNote], mTitle, mText);
  Assert.AreEqual('Rundung prüfen'#10#10'Zeile geändert'#10#10'Erinnerung: am 01.11.2026'#10#10 + cPlace, mText);
  mNote.Due := True;
  TAtlasMarksTipTexts.Notes([mNote], mTitle, mText);
  Assert.AreEqual('Rundung prüfen'#10#10'Zeile geändert'#10#10'Fällig: am 01.11.2026'#10#10 + cPlace, mText);
end;

procedure TAtlasMarksTipTextTests.SeveralNotesShowPlaceOnce;
var
  mTitle, mText: string;
begin
  TAtlasMarksTipTexts.Notes([Note('Eins'), Note('Zwei')], mTitle, mText);
  Assert.AreEqual('2 Notizen an dieser Zeile', mTitle);
  Assert.AreEqual('Eins'#10#10'Zwei'#10#10 + cPlace, mText);
end;

procedure TAtlasMarksTipTextTests.BookmarksShowNameAndPlace;
var
  mTitle, mText: string;
begin
  TAtlasMarksTipTexts.Bookmarks([Bookmark('Rundung')], mTitle, mText);
  Assert.AreEqual('Lesezeichen', mTitle);
  Assert.AreEqual('Rundung · ' + cPlace, mText);
  TAtlasMarksTipTexts.Bookmarks([Bookmark('Rundung'), Bookmark('Faktor')], mTitle, mText);
  Assert.AreEqual('2 Lesezeichen an dieser Zeile', mTitle);
  Assert.AreEqual('Rundung'#10'Faktor'#10 + cPlace, mText);
end;

procedure TAtlasMarksTipTextTests.UnnamedBookmarksShowDisplayName;
var
  mUnnamed: TAtlasBookmarkView;
  mTitle, mText: string;
begin
  mUnnamed := Bookmark('');
  mUnnamed.DisplayName := 'Kunde.pas:42';
  TAtlasMarksTipTexts.Bookmarks([mUnnamed], mTitle, mText);
  Assert.AreEqual('Kunde.pas:42 · ' + cPlace, mText);
  TAtlasMarksTipTexts.Bookmarks([mUnnamed, Bookmark('Faktor')], mTitle, mText);
  Assert.AreEqual('Kunde.pas:42'#10'Faktor'#10 + cPlace, mText);
end;

procedure TAtlasMarksTipTextTests.NothingWithoutMarks;
var
  mTitle, mText: string;
begin
  TAtlasMarksTipTexts.Notes(nil, mTitle, mText);
  Assert.AreEqual('', mTitle + mText);
  TAtlasMarksTipTexts.Bookmarks(nil, mTitle, mText);
  Assert.AreEqual('', mTitle + mText);
end;

procedure TAtlasMarksTipTextTests.PlaceNamesReason;
var
  mMark: TAtlasBookmarkView;
begin
  mMark := Bookmark('Rundung');
  Assert.AreEqual(cPlace, TAtlasMarksTipTexts.Place(mMark));
  mMark.LostReason := 'Variable $(X) unbekannt';
  Assert.AreEqual(cPlace + ' · Variable $(X) unbekannt', TAtlasMarksTipTexts.Place(mMark));
end;

end.
