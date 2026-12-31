unit Atlas.IDE.Bookmarks.Marks.Internals.Preview.Tests;

// Codevorschau eines Lesezeichens (#2560): Ausschnitt aus dem aktuellen Text
// mit umgebender Methode; nicht gefunden die gemerkten Zeilen mit Hinweis.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasBookmarkPreviewTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CutsFromCurrentText;
    [Test]
    procedure LostShowsRememberedLines;
    [Test]
    procedure UnknownIdIsEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.Store,
  Atlas.IDE.Bookmarks.Marks.Internals.Preview;

const
  cProject = 'C:\Projekt\Projekt.dproj';
  cUnit = 'C:\Projekt\Kunde.pas';
  cText = 'unit Kunde;'#13#10'interface'#13#10'type'#13#10'  TKunde = class'#13#10'    procedure Laden;'#13#10 +
    '  end;'#13#10'implementation'#13#10'procedure TKunde.Laden;'#13#10'begin'#13#10'  Pruefen;'#13#10'end;'#13#10 +
    'end.';

function TextOf(const AText: string): TFunc<string, string>;
begin
  Result :=
    function(AFileName: string): string
    begin
      Result := AText;
    end;
end;

procedure TAtlasBookmarkPreviewTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasBookmarkPreviewTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasBookmarkPreviewTests.CutsFromCurrentText;
var
  mList: TAtlasBookmarkList;
  mCode: TAtlasCodeSnippet;
begin
  mList := TAtlasBookmarkList.Create(cProject);
  mList.Add(cUnit, cText, 9, 'Prüfung', 0);
  mCode := TAtlasBookmarkPreviews.PreviewOf(mList, mList.Bookmarks[0].Id, TextOf(cText));
  Assert.AreEqual('TKunde.Laden', mCode.Title);
  Assert.AreEqual('  Pruefen;', mCode.Lines[mCode.Marked]);
  Assert.AreEqual('', mCode.Hint);
end;

procedure TAtlasBookmarkPreviewTests.LostShowsRememberedLines;
var
  mList: TAtlasBookmarkList;
  mCode: TAtlasCodeSnippet;
begin
  mList := TAtlasBookmarkList.Create(cProject);
  mList.Add(cUnit, cText, 9, 'Prüfung', 0);
  mList.LoseFile(cUnit);
  mCode := TAtlasBookmarkPreviews.PreviewOf(mList, mList.Bookmarks[0].Id, TextOf('ganz anderer Text'));
  Assert.AreEqual('Pruefen;', mCode.Lines[mCode.Marked], 'gemerkte Zeile statt des Textes von jetzt');
  Assert.AreEqual(10, mCode.FirstLine + mCode.Marked);
  Assert.IsTrue(mCode.Hint.StartsWith('Nicht gefunden'), mCode.Hint);
  // Datei ohne Text (geschlossen und gelöscht): ebenso die gemerkten Zeilen.
  mList := TAtlasBookmarkList.Create(cProject);
  mList.Add(cUnit, cText, 9, 'Prüfung', 0);
  mCode := TAtlasBookmarkPreviews.PreviewOf(mList, mList.Bookmarks[0].Id, TextOf(''));
  Assert.AreEqual('Pruefen;', mCode.Lines[mCode.Marked]);
  Assert.AreNotEqual('', mCode.Hint);
end;

procedure TAtlasBookmarkPreviewTests.UnknownIdIsEmpty;
var
  mList: TAtlasBookmarkList;
begin
  mList := TAtlasBookmarkList.Create(cProject);
  Assert.IsTrue(TAtlasBookmarkPreviews.PreviewOf(mList, 'fehlt', TextOf(cText)).IsEmpty);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBookmarkPreviewTests);

end.
