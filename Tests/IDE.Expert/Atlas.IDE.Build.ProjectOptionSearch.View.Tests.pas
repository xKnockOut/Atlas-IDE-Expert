unit Atlas.IDE.Build.ProjectOptionSearch.View.Tests;

// Optionssuche (#792), Kern ohne IDE: Antwort des Servers lesen, Argumente des Befehls bauen und der Vertrag der
// Treffer (verschiedene Werte, Seite bekannt); dazu die Wahl des Knotens im Seitenbaum der Projektoptionen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasOptionSearchViewTests = class
  public
    [Test]
    procedure ReadsHitsWithCellsAndColumns;
    [Test]
    procedure ReadsUnknownOptionWithoutPage;
    [Test]
    procedure RejectsEmptyAndUnreadableAnswers;
    [Test]
    procedure ArgumentsQuoteProjectAndQuery;
    [Test]
    procedure DistinctValuesKeepOrderAndSkipUnset;
    [Test]
    procedure NodeScoreNeedsMatchingLeaf;
    [Test]
    procedure NodeScoreAcceptsEitherLanguage;
    [Test]
    procedure NodeScorePrefersTheRightGroup;
    [Test]
    procedure NodeScoreIgnoresAccelerators;
    [Test]
    procedure NodeScoreRejectsShortPrefixes;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.ProjectOptionSearch.Contract,
  Atlas.IDE.Build.ProjectOptionSearch.View;

const
  cAnswer =
    '{"bds":"23.0","total":3,"columns":[{"caption":"Debug, Win32"},{"caption":"Release, Win32"}],"hits":[' +
    '{"name":"DCC_RangeChecking","known":true,"display":"Bereichspr\u00FCfung","otherDisplay":"Range checking",' +
    '"page":"Erstellen \u203A Delphi-Compiler \u203A Kompilieren","pageLeaf":["Kompilieren","Compiling"],' +
    '"pageGroup":["Delphi-Compiler","Delphi Compiler"],"kind":"flag","switch":"$R","longSwitch":"$RANGECHECKS",' +
    '"match":"name","differs":true,"set":true,"cells":[' +
    '{"present":true,"value":"true","origin":"Konfiguration Debug"},' +
    '{"present":false,"value":"","origin":""}]},' +
    '{"name":"Foo_Bar","known":false,"display":"Foo_Bar","otherDisplay":"","page":"","pageLeaf":[],"pageGroup":[],' +
    '"kind":"","switch":"","longSwitch":"","match":"listed","differs":false,"set":true,"cells":[' +
    '{"present":true,"value":"1","origin":"Projekt"},{"present":true,"value":"1","origin":"Projekt"}]}]}';

function Leaves(const AItems: array of string): TArray<string>;
var
  mItem: string;
begin
  Result := nil;
  for mItem in AItems do
  begin
    Result := Result + [mItem];
  end;
end;

{ TAtlasOptionSearchViewTests }

procedure TAtlasOptionSearchViewTests.ReadsHitsWithCellsAndColumns;
var
  mResult: TAtlasOptionSearchResult;
begin
  Assert.IsTrue(TAtlasOptionSearchReader.FromText(cAnswer, mResult), 'Antwort lesbar');
  Assert.AreEqual('23.0', mResult.Bds);
  Assert.AreEqual(3, mResult.Total, 'Gesamtzahl aus dem Server');
  Assert.AreEqual(2, Integer(Length(mResult.Columns)));
  Assert.AreEqual('Release, Win32', mResult.Columns[1]);
  Assert.AreEqual(2, Integer(Length(mResult.Hits)));
  Assert.AreEqual('DCC_RangeChecking', mResult.Hits[0].Name);
  Assert.AreEqual('Range checking', mResult.Hits[0].OtherDisplay);
  Assert.AreEqual('Kompilieren', mResult.Hits[0].PageLeaves[0]);
  Assert.AreEqual('Delphi Compiler', mResult.Hits[0].PageGroups[1]);
  Assert.AreEqual('$RANGECHECKS', mResult.Hits[0].LongSwitch);
  Assert.IsTrue(mResult.Hits[0].Known and mResult.Hits[0].Differs and mResult.Hits[0].IsSet);
  Assert.IsTrue(mResult.Hits[0].Cells[0].Present);
  Assert.AreEqual('Konfiguration Debug', mResult.Hits[0].Cells[0].Origin);
  Assert.IsFalse(mResult.Hits[0].Cells[1].Present);
end;

procedure TAtlasOptionSearchViewTests.ReadsUnknownOptionWithoutPage;
var
  mResult: TAtlasOptionSearchResult;
begin
  Assert.IsTrue(TAtlasOptionSearchReader.FromText(cAnswer, mResult));
  Assert.IsFalse(mResult.Hits[1].Known);
  Assert.IsFalse(mResult.Hits[1].HasPage, 'ohne Katalogeintrag kennt Atlas keine Seite');
  Assert.IsTrue(mResult.Hits[0].HasPage);
end;

procedure TAtlasOptionSearchViewTests.RejectsEmptyAndUnreadableAnswers;
var
  mResult: TAtlasOptionSearchResult;
begin
  Assert.IsFalse(TAtlasOptionSearchReader.FromText('', mResult), 'leer');
  Assert.IsFalse(TAtlasOptionSearchReader.FromText('null', mResult), 'null');
  Assert.IsFalse(TAtlasOptionSearchReader.FromText('{"columns":[]}', mResult), 'ohne Treffer');
  Assert.IsFalse(TAtlasOptionSearchReader.FromText('kein JSON', mResult), 'unlesbar');
  Assert.AreEqual(0, Integer(Length(mResult.Hits)));
end;

procedure TAtlasOptionSearchViewTests.ArgumentsQuoteProjectAndQuery;
var
  mText: string;
begin
  mText := TAtlasOptionSearchReader.Arguments('C:\P\App.dproj', '"$R"');
  Assert.AreEqual('[{"projects":["C:\\P\\App.dproj"],"query":"\"$R\"","limit":' +
    IntToStr(TAtlasOptionSearchReader.cLimit) + '}]', mText);
end;

procedure TAtlasOptionSearchViewTests.DistinctValuesKeepOrderAndSkipUnset;
var
  mHit: TAtlasOptionSearchHit;
begin
  mHit := Default(TAtlasOptionSearchHit);
  SetLength(mHit.Cells, 4);
  mHit.Cells[0].Present := True;
  mHit.Cells[0].Value := 'False';
  mHit.Cells[1].Present := False;
  mHit.Cells[1].Value := 'x';
  mHit.Cells[2].Present := True;
  mHit.Cells[2].Value := 'false';
  mHit.Cells[3].Present := True;
  mHit.Cells[3].Value := 'True';
  Assert.AreEqual(2, Integer(Length(mHit.DistinctValues)), 'Groß-/Kleinschreibung zählt nicht, ungesetzte fallen weg');
  Assert.AreEqual('False', mHit.DistinctValues[0]);
  Assert.AreEqual('True', mHit.DistinctValues[1]);
end;

procedure TAtlasOptionSearchViewTests.NodeScoreNeedsMatchingLeaf;
var
  mLeaves, mGroups: TArray<string>;
begin
  mLeaves := Leaves(['Kompilieren', 'Compiling']);
  mGroups := Leaves(['Delphi-Compiler', 'Delphi Compiler']);
  Assert.AreEqual(TAtlasOptionSearchPages.cExact,
    TAtlasOptionSearchPages.Score(mLeaves, mGroups, 'Kompilieren', nil), 'gleiche Beschriftung');
  Assert.AreEqual(0, TAtlasOptionSearchPages.Score(mLeaves, mGroups, 'Linken', nil), 'andere Seite');
  Assert.AreEqual(0, TAtlasOptionSearchPages.Score(mLeaves, mGroups, '', nil), 'leer');
  Assert.AreEqual(0, TAtlasOptionSearchPages.Score(nil, nil, 'Kompilieren', nil), 'Seite ohne Namen');
end;

procedure TAtlasOptionSearchViewTests.NodeScoreAcceptsEitherLanguage;
var
  mLeaves, mGroups: TArray<string>;
begin
  mLeaves := Leaves(['Kompilieren', 'Compiling']);
  mGroups := Leaves(['Delphi-Compiler', 'Delphi Compiler']);
  // Die IDE kann englisch laufen, während der Server deutsch antwortet (und umgekehrt).
  Assert.AreEqual(TAtlasOptionSearchPages.cExact,
    TAtlasOptionSearchPages.Score(mLeaves, mGroups, 'Compiling', nil));
  Assert.AreEqual(TAtlasOptionSearchPages.cExact,
    TAtlasOptionSearchPages.Score(mLeaves, mGroups, 'COMPILING', nil), 'Groß-/Kleinschreibung egal');
end;

procedure TAtlasOptionSearchViewTests.NodeScorePrefersTheRightGroup;
var
  mLeaves, mGroups: TArray<string>;
  mRight, mWrong: Integer;
begin
  mLeaves := Leaves(['Kompilieren', 'Compiling']);
  mGroups := Leaves(['Delphi-Compiler', 'Delphi Compiler']);
  // Gleich benannte Seiten unter anderen Gruppen (etwa „Compiling“ des C++-Compilers) verlieren.
  mRight := TAtlasOptionSearchPages.Score(mLeaves, mGroups, 'Compiling', Leaves(['Delphi Compiler', 'Building']));
  mWrong := TAtlasOptionSearchPages.Score(mLeaves, mGroups, 'Compiling', Leaves(['C++ Compiler', 'Building']));
  Assert.AreEqual(TAtlasOptionSearchPages.cExact + TAtlasOptionSearchPages.cGroupBonus, mRight);
  Assert.AreEqual(TAtlasOptionSearchPages.cExact, mWrong);
  Assert.IsTrue(mRight > mWrong);
end;

procedure TAtlasOptionSearchViewTests.NodeScoreIgnoresAccelerators;
var
  mLeaves, mGroups: TArray<string>;
begin
  mLeaves := Leaves(['Linken', 'Linking']);
  mGroups := Leaves(['Delphi-Compiler', 'Delphi Compiler']);
  Assert.AreEqual(TAtlasOptionSearchPages.cExact, TAtlasOptionSearchPages.Score(mLeaves, mGroups, '&Linking', nil),
    'Tastenkürzel');
  Assert.AreEqual(TAtlasOptionSearchPages.cExact, TAtlasOptionSearchPages.Score(mLeaves, mGroups, 'Linking...', nil),
    'Auslassungspunkte');
  Assert.AreEqual(TAtlasOptionSearchPages.cExact, TAtlasOptionSearchPages.Score(mLeaves, mGroups, ' Linking ', nil),
    'Leerraum');
end;

procedure TAtlasOptionSearchViewTests.NodeScoreRejectsShortPrefixes;
var
  mLeaves, mGroups: TArray<string>;
begin
  mGroups := nil;
  mLeaves := Leaves(['Versionsinformationen', 'Version Info']);
  Assert.AreEqual(TAtlasOptionSearchPages.cPrefix,
    TAtlasOptionSearchPages.Score(mLeaves, mGroups, 'Version Info (Tab)', nil), 'Zusatz hinter der Beschriftung');
  mLeaves := Leaves(['Manifest', 'Manifest']);
  Assert.AreEqual(0, TAtlasOptionSearchPages.Score(mLeaves, mGroups, 'Man', nil), 'zu kurz für einen Anfang');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOptionSearchViewTests);

end.
