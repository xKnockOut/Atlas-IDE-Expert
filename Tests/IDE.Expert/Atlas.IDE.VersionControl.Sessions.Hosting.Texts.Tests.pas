unit Atlas.IDE.VersionControl.Sessions.Hosting.Texts.Tests;

// Texte der Arbeitssitzung je Branch (#513): jede Id in beiden Sprachen und der Satz zu jeder Nachricht.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.Sessions.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchSessionTextsTests = class
  private
    FLanguage: TAtlasLanguage;
    /// <summary>Satz zur Nachricht AKind über „feature/x“ mit AFiles Dateien und AMissing fehlenden.</summary>
    function NewsOf(AKind: TAtlasBranchSessionNewsKind; AFiles, AMissing: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Jeder Text ist auf Deutsch und Englisch da, mit denselben Platzhaltern.</summary>
    [Test]
    procedure EveryTextExistsInBothLanguages;
    /// <summary>Jede Nachricht hat einen Satz in beiden Sprachen.</summary>
    [Test]
    procedure EveryNewsHasASentence;
    /// <summary>Das Angebot nennt Branch, Zahl der Dateien und was das Wiederherstellen schließt.</summary>
    [Test]
    procedure OfferNamesBranchAndFiles;
    /// <summary>Fehlende Dateien stehen dahinter; ohne sie fehlt der Satz.</summary>
    [Test]
    procedure MissingFilesAreNamed;
    /// <summary>Keine Sitzung und „alle Dateien weg“ sind zweierlei.</summary>
    [Test]
    procedure NoSessionTellsWhy;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.VersionControl.Sessions.Hosting.Texts;

{ TAtlasBranchSessionTextsTests }

procedure TAtlasBranchSessionTextsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasBranchSessionTextsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasBranchSessionTextsTests.NewsOf(AKind: TAtlasBranchSessionNewsKind; AFiles, AMissing: Integer): string;
var
  mNews: TAtlasBranchSessionNews;
begin
  mNews.Kind := AKind;
  mNews.Branch := 'feature/x';
  mNews.Files := AFiles;
  mNews.Missing := AMissing;
  Result := TAtlasBranchSessionTexts.NewsText(mNews);
end;

procedure TAtlasBranchSessionTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasBranchSessionTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasBranchSessionTextId) to High(TAtlasBranchSessionTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasBranchSessionTexts.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    AssertTextPair(mGerman, TAtlasBranchSessionTexts.Text(mId), Ord(mId));
  end;
end;

procedure TAtlasBranchSessionTextsTests.EveryNewsHasASentence;
var
  mKind: TAtlasBranchSessionNewsKind;
  mGerman: string;
begin
  for mKind := Low(TAtlasBranchSessionNewsKind) to High(TAtlasBranchSessionNewsKind) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := NewsOf(mKind, 2, 0);
    Assert.IsTrue(mGerman <> '', 'leer');
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreNotEqual(mGerman, NewsOf(mKind, 2, 0));
  end;
end;

procedure TAtlasBranchSessionTextsTests.OfferNamesBranchAndFiles;
begin
  Assert.AreEqual('Zu „feature/x“ ist eine Sitzung gespeichert: 3 Dateien. Wiederherstellen öffnet sie und schließt ' +
    'andere unveränderte Dateien.', NewsOf(TAtlasBranchSessionNewsKind.Offer, 3, 0));
  Assert.Contains(NewsOf(TAtlasBranchSessionNewsKind.Offer, 1, 0), 'gespeichert: 1 Datei.');
end;

procedure TAtlasBranchSessionTextsTests.MissingFilesAreNamed;
begin
  Assert.AreEqual('Sitzung für „feature/x“ wiederhergestellt: 2 Dateien. In diesem Branch nicht vorhanden: 1 Datei.',
    NewsOf(TAtlasBranchSessionNewsKind.Restored, 2, 1));
  Assert.AreEqual('Sitzung für „feature/x“ wiederhergestellt: 2 Dateien.',
    NewsOf(TAtlasBranchSessionNewsKind.Restored, 2, 0));
end;

procedure TAtlasBranchSessionTextsTests.NoSessionTellsWhy;
begin
  Assert.AreEqual('Für „feature/x“ ist keine Sitzung gespeichert.', NewsOf(TAtlasBranchSessionNewsKind.NoSession, 0, 0));
  Assert.AreEqual('Von der Sitzung für „feature/x“ gibt es in diesem Branch keine Datei mehr.',
    NewsOf(TAtlasBranchSessionNewsKind.NoSession, 0, 4));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchSessionTextsTests);

end.
