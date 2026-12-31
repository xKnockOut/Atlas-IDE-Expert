/// <summary>Tests der Nennungen je Unit (#2139): Kennungen, Marken an Kopfzeilen, Leiste und Laufzeit.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.MentionBook.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Internals.MentionBook;

type
  /// <summary>Ein Buch mit drei Units und fünf Issues.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasMentionBookTests = class
  private
    /// <summary>Geprüftes Buch.</summary>
    FBook: IAtlasMentionBook;
    /// <summary>Kennungen an ALine der Unit Shop.Kasse ab AMinimum, durch Komma getrennt.</summary>
    function At(const ALine: string; AMinimum: TAtlasMentionPrecision): string;
  public
    /// <summary>Legt das Buch an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Buch frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Kennungen einer Unit ohne Rücksicht auf Groß/Klein, jede einmal.</summary>
    [Test]
    procedure KeysOfUnit;
    /// <summary>Stellen eines Issues in einer Unit, für die Ergebnisliste.</summary>
    [Test]
    procedure PlacesOfIssue;
    /// <summary>Methode und Klasse tragen ihre Issues; jede Überladung dieselben.</summary>
    [Test]
    procedure MarksAtMethodAndClass;
    /// <summary>Ab „line“ zählen nur Permalinks, deren Methode bekannt ist.</summary>
    [Test]
    procedure LineCountsPermalinksOnly;
    /// <summary>Ab „unit“ trägt die Unit-Zeile die Issues ohne Klasse oder Methode, auch Zeilen ohne Commit.
    /// </summary>
    [Test]
    procedure UnitLineCarriesTheRest;
    /// <summary>Die Leiste nennt die ersten drei Issues mit Titel.</summary>
    [Test]
    procedure BarNamesFirstThree;
    /// <summary>Lange Titel werden gekürzt.</summary>
    [Test]
    procedure BarShortensTitles;
    /// <summary>Ohne Nennung keine Leiste.</summary>
    [Test]
    procedure UnknownUnitHasNoBar;
    /// <summary>Unit zur Datei: „/“ und „\“ sind gleich; eine gleichnamige Datei an anderer Stelle ist es nicht.
    /// </summary>
    [Test]
    procedure FilesOfUnits;
    /// <summary>Marken für 5000 Zeilen in weniger als 200 ms.</summary>
    [Test]
    [Category('Benchmark')]
    procedure MarksForManyLinesAreFast;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.IDE.Tracker.Issues.Internals.Mentions;

const
  /// <summary>Unit mit den meisten Nennungen.</summary>
  cUnit = 'Shop.Kasse';

/// <summary>Nennung von AUnitName im Issue AKey.</summary>
function Mention(const AKey, AUnitName, ASymbol: string; AKind: TAtlasMentionKind): TAtlasIssueMention;
begin
  Result := Default(TAtlasIssueMention);
  Result.IssueKey := AKey;
  Result.UnitName := AUnitName;
  Result.Symbol := ASymbol;
  Result.Kind := AKind;
end;

{ TAtlasMentionBookTests }

procedure TAtlasMentionBookTests.Setup;
begin
  FBook := TAtlasMentionBook.Create([
    TAtlasIssueText.Create('#5', 'Runden', ''),
    TAtlasIssueText.Create('#4', 'Ein sehr langer Titel, der in der Leiste keinen Platz mehr hat', ''),
    TAtlasIssueText.Create('#3', 'Buchen', ''),
    TAtlasIssueText.Create('#2', 'Kasse', ''),
    TAtlasIssueText.Create('#1', 'Lager', '')], [
    Mention('#5', cUnit, 'TKasse.Buchen', TAtlasMentionKind.Method),
    Mention('#5', cUnit, '', TAtlasMentionKind.UnitName),
    Mention('#4', cUnit, 'TKasse', TAtlasMentionKind.ClassName),
    Mention('#3', cUnit, 'TKasse.Buchen', TAtlasMentionKind.Permalink),
    Mention('#3', cUnit, '', TAtlasMentionKind.Permalink),
    Mention('#2', cUnit, '', TAtlasMentionKind.FileLine),
    Mention('#1', 'Shop.Lager', '', TAtlasMentionKind.UnitName)], nil, 0);
end;

procedure TAtlasMentionBookTests.TearDown;
begin
  FBook := nil;
end;

function TAtlasMentionBookTests.At(const ALine: string; AMinimum: TAtlasMentionPrecision): string;
begin
  Result := string.Join(',', FBook.KeysAt(cUnit, ALine, AMinimum));
end;

procedure TAtlasMentionBookTests.KeysOfUnit;
begin
  Assert.AreEqual('#5,#4,#3,#2', string.Join(',', FBook.KeysOf('shop.kasse')));
  Assert.AreEqual('#1', string.Join(',', FBook.KeysOf('Shop.Lager')));
  Assert.AreEqual('', string.Join(',', FBook.KeysOf('Shop.Fehlt')));
  Assert.AreEqual('Buchen', FBook.TitleOf('#3'));
  Assert.AreEqual('', FBook.TitleOf('#99'));
end;

procedure TAtlasMentionBookTests.PlacesOfIssue;
var
  mPlaces: TArray<TAtlasIssueMention>;
begin
  mPlaces := FBook.PlacesOf('shop.kasse', '#5');
  Assert.AreEqual(2, Integer(Length(mPlaces)));
  Assert.AreEqual('TKasse.Buchen', mPlaces[0].Symbol);
  Assert.AreEqual(0, Integer(Length(FBook.PlacesOf(cUnit, '#1'))));
  Assert.AreEqual(0, Integer(Length(FBook.PlacesOf('Shop.Fehlt', '#5'))));
end;

procedure TAtlasMentionBookTests.MarksAtMethodAndClass;
begin
  Assert.AreEqual('#5,#3', At('procedure TKasse.Buchen(A: Integer);', TAtlasMentionPrecision.Symbol));
  Assert.AreEqual('#5,#3', At('procedure tkasse.buchen;', TAtlasMentionPrecision.Symbol));
  Assert.AreEqual('#4', At('  TKasse = class', TAtlasMentionPrecision.Symbol));
  Assert.AreEqual('', At('procedure TKasse.Runden;', TAtlasMentionPrecision.Symbol));
  Assert.AreEqual('', At('unit Shop.Kasse;', TAtlasMentionPrecision.Symbol));
end;

procedure TAtlasMentionBookTests.LineCountsPermalinksOnly;
begin
  Assert.AreEqual('#3', At('procedure TKasse.Buchen;', TAtlasMentionPrecision.Line));
  Assert.AreEqual('', At('  TKasse = class', TAtlasMentionPrecision.Line));
end;

procedure TAtlasMentionBookTests.UnitLineCarriesTheRest;
begin
  Assert.AreEqual('#5,#3,#2', At('unit Shop.Kasse;', TAtlasMentionPrecision.UnitName));
  Assert.AreEqual('#5,#3', At('procedure TKasse.Buchen;', TAtlasMentionPrecision.UnitName));
end;

procedure TAtlasMentionBookTests.BarNamesFirstThree;
var
  mBar: TAtlasMentionBar;
begin
  Assert.IsTrue(FBook.BarOf('Shop.Lager', mBar));
  Assert.AreEqual(1, mBar.Count);
  Assert.AreEqual('#1 Lager', mBar.List);
  Assert.IsTrue(FBook.BarOf(cUnit, mBar));
  Assert.AreEqual(4, mBar.Count);
  Assert.AreEqual(4, Integer(Length(mBar.List.Split(['·']))), mBar.List);
  Assert.IsTrue(mBar.List.StartsWith('#5 Runden · #4 '), mBar.List);
  Assert.IsTrue(mBar.List.EndsWith(' · #3 Buchen · …'), mBar.List);
end;

procedure TAtlasMentionBookTests.BarShortensTitles;
var
  mBar: TAtlasMentionBar;
  mTitle: string;
begin
  Assert.IsTrue(FBook.BarOf(cUnit, mBar));
  mTitle := mBar.List.Split(['·'])[1].Trim;
  Assert.IsTrue(mTitle.EndsWith('…'), mTitle);
  Assert.IsTrue(Length(mTitle) <= 3 + TAtlasMentionBook.cMaxBarTitle, mTitle);
end;

procedure TAtlasMentionBookTests.UnknownUnitHasNoBar;
var
  mBar: TAtlasMentionBar;
begin
  Assert.IsFalse(FBook.BarOf('Shop.Fehlt', mBar));
  Assert.AreEqual(0, mBar.Count);
end;

procedure TAtlasMentionBookTests.MarksForManyLinesAreFast;
var
  mWatch: TStopwatch;
  mLine, mFound: Integer;
begin
  mFound := 0;
  mWatch := TStopwatch.StartNew;
  for mLine := 1 to 5000 do
  begin
    Inc(mFound, Integer(Length(FBook.KeysAt(cUnit, 'procedure TKasse.Buchen(const AText: string);',
      TAtlasMentionPrecision.Symbol))));
  end;
  mWatch.Stop;
  Assert.AreEqual(10000, mFound);
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 200, 'Dauer ' + IntToStr(mWatch.ElapsedMilliseconds) + ' ms');
end;

procedure TAtlasMentionBookTests.FilesOfUnits;
var
  mIndex: TAtlasMentionIndex;
begin
  mIndex := TAtlasMentionIndex.Create;
  try
    mIndex.AddUnit(cUnit, 'C:\P\Shop.Kasse.pas');
    mIndex.AddUnit('Shop.Lager', '');
    FBook := TAtlasMentionBook.Create([TAtlasIssueText.Create('#1', 'Lager', '')], [
      Mention('#1', cUnit, '', TAtlasMentionKind.UnitName),
      Mention('#1', 'Shop.Lager', '', TAtlasMentionKind.UnitName)], mIndex, 0);
  finally
    mIndex.Free;
  end;
  Assert.AreEqual('shop.kasse', FBook.UnitOf('c:/p/shop.kasse.PAS'));
  Assert.AreEqual('', FBook.UnitOf('D:\Fremd\Shop.Kasse.pas'), 'gleicher Name an anderer Stelle');
  Assert.AreEqual('Shop.Lager', FBook.UnitOf('D:\Fremd\Shop.Lager.pas'), 'der Server nannte keine Datei');
  Assert.AreEqual('Shop.Bon', FBook.UnitOf('Shop.Bon.pas'), 'kein Issue nennt sie');
  Assert.AreEqual('', FBook.UnitOf('C:\P\Shop.Kasse.dfm'));
  Assert.AreEqual('Shop.Kasse', TAtlasMentionBook.NameOf('D:/Fremd/Shop.Kasse.pas'), 'nur der Name, ohne Zuordnung');
  Assert.AreEqual('', TAtlasMentionBook.NameOf('C:/P/Shop.Kasse.dfm'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMentionBookTests);

end.
