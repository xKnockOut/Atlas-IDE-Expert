unit Atlas.IDE.Help.DocBrowser.Internals.Answers.Tests;

// Antworten des Doku-Browsers im Fenster „Atlas-Doku“ (#2430): Baum, Seite samt Sichtbarkeit und Doku-Gerüst,
// Suche, Adresse der Webseiten; Parameter der Anfragen; Seite zur Stelle im Editor.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Help')]
  TAtlasDocAnswersTests = class
  public
    [Test]
    procedure ParsesTree;
    /// <summary>Server rechnet noch ("pending") bzw. liefert einen älteren Baum ("stale").</summary>
    [Test]
    procedure ParsesPendingAndStaleTree;
    /// <summary>"projects": Projekte mit Abdeckung und Units.</summary>
    [Test]
    procedure ParsesTreeProjects;
    /// <summary>Baum passt zum Projekt der IDE nur, wenn er es nennt; ohne Projekt immer; ohne "projects" mit Units.
    /// </summary>
    [Test]
    procedure TreeCoversActiveProject;
    [Test]
    procedure ParsesTypePage;
    [Test]
    procedure NullPageIsNoPage;
    [Test]
    procedure ParsesUnitPage;
    [Test]
    procedure ParsesSearch;
    [Test]
    procedure ParsesServeUrl;
    [Test]
    procedure BuildsParams;
    [Test]
    procedure BuildsPageUrl;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Help')]
  TAtlasDocEditorPlaceTests = class
  public
    [Test]
    procedure MethodBodyGivesMember;
    [Test]
    procedure DeclarationGivesMember;
    [Test]
    procedure TypeHeadGivesType;
    [Test]
    procedure RoutineOutsideTypes;
    [Test]
    procedure ForwardDeclarationIsNoType;
    [Test]
    procedure ElsewhereGivesUnit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Help.DocBrowser.Contract,
  Atlas.IDE.Help.DocBrowser.Internals.Answers,
  Atlas.IDE.Help.DocBrowser.Internals.EditorPlace;

const
  cTypePage = '{"kind":"class","name":"TBasis","unit":"Basis","file":"C:/P/Basis.pas","line":5,' +
    '"signature":"TBasis = class","visibility":"public","doc":{"sections":[{"kind":"summary","runs":' +
    '[{"kind":"text","text":"Basis aller Quellen."}]}]},"ancestors":[],"interfaces":[],"descendants":' +
    '[{"name":"TKunden","unit":"Kunden","file":"Kunden.pas","line":6}],"members":[{"name":"Lade","kind":' +
    '"function","line":9,"signature":"function Lade(ANummer: Integer): string; virtual","summary":' +
    '"Lädt den Kunden ANummer.","visibility":"public"},{"name":"Leer","kind":"procedure","line":10,' +
    '"signature":"procedure Leer","visibility":"protected"}],"skeleton":{"line":5,"lines":["  /// <summary>",' +
    '"  /// </summary>"]}}';

function Lines(const AText: string): TArray<string>;
begin
  Result := AText.Split([#10]);
end;

{ TAtlasDocAnswersTests }

procedure TAtlasDocAnswersTests.ParsesTree;
var
  mTree: TAtlasDocTreeInfo;
begin
  Assert.IsTrue(TAtlasDocAnswers.ParseTree('{"total":12,"documented":9,"percent":75,"units":[{"name":"Basis",' +
    '"file":"Basis.pas","total":4,"documented":4,"percent":100},{"name":"Kunden","file":"Kunden.pas",' +
    '"total":8,"documented":5,"percent":62.5}]}', mTree));
  Assert.AreEqual(12, mTree.Total);
  Assert.AreEqual(Integer(2), Integer(Length(mTree.Units)));
  Assert.AreEqual('Kunden', mTree.Units[1].Name);
  Assert.AreEqual(Double(62.5), mTree.Units[1].Percent, 0.001);
  Assert.IsFalse(TAtlasDocAnswers.ParseTree('', mTree), 'leere Antwort');
end;

procedure TAtlasDocAnswersTests.ParsesTreeProjects;
var
  mTree: TAtlasDocTreeInfo;
begin
  Assert.IsTrue(TAtlasDocAnswers.ParseTree('{"total":1,"documented":0,"percent":0,"units":[{"name":"Basis",' +
    '"file":"Basis.pas","total":1,"documented":0,"percent":0}],"projects":[{"file":"C:\\A\\ProjA.dproj",' +
    '"name":"ProjA","total":1,"documented":0,"percent":0,"units":["Basis"]}]}', mTree));
  Assert.AreEqual(Integer(1), Integer(Length(mTree.Projects)));
  Assert.AreEqual('C:\A\ProjA.dproj', mTree.Projects[0].FileName);
  Assert.AreEqual('ProjA', mTree.Projects[0].Name);
  Assert.AreEqual(Integer(1), Integer(Length(mTree.Projects[0].Units)));
  Assert.AreEqual('Basis', mTree.Projects[0].Units[0]);
end;

procedure TAtlasDocAnswersTests.TreeCoversActiveProject;
var
  mTree: TAtlasDocTreeInfo;
begin
  Assert.IsTrue(TAtlasDocAnswers.ParseTree('{"units":[{"name":"Basis"}],"projects":[{"file":"C:\\A\\ProjA.dproj",' +
    '"name":"ProjA","units":["Basis"]}]}', mTree));
  Assert.IsTrue(TAtlasDocAnswers.Covers(mTree, 'c:\a\proja.dproj'));
  Assert.IsFalse(TAtlasDocAnswers.Covers(mTree, 'C:\B\ProjB.dproj'), 'Baum des vorigen Projekts');
  Assert.IsTrue(TAtlasDocAnswers.Covers(mTree, ''), 'ohne gespeichertes Projekt');
  Assert.IsTrue(TAtlasDocAnswers.ParseTree('{"units":[],"projects":[]}', mTree));
  Assert.IsFalse(TAtlasDocAnswers.Covers(mTree, 'C:\B\ProjB.dproj'), 'neues Projekt noch nicht geladen');
  Assert.IsTrue(TAtlasDocAnswers.ParseTree('{"units":[{"name":"Basis"}]}', mTree));
  Assert.IsTrue(TAtlasDocAnswers.Covers(mTree, 'C:\B\ProjB.dproj'), 'Ordner ohne Projekt');
end;

procedure TAtlasDocAnswersTests.ParsesPendingAndStaleTree;
var
  mTree: TAtlasDocTreeInfo;
begin
  Assert.IsTrue(TAtlasDocAnswers.ParseTree('{"pending":true}', mTree));
  Assert.IsTrue(mTree.Pending);
  Assert.IsFalse(mTree.Stale);
  Assert.AreEqual(Integer(0), Integer(Length(mTree.Units)));
  Assert.IsTrue(TAtlasDocAnswers.ParseTree('{"total":1,"documented":0,"percent":0,"units":[{"name":"Basis",' +
    '"file":"Basis.pas","total":1,"documented":0,"percent":0}],"stale":true}', mTree));
  Assert.IsFalse(mTree.Pending);
  Assert.IsTrue(mTree.Stale);
  Assert.AreEqual('Basis', mTree.Units[0].Name);
  Assert.IsTrue(TAtlasDocAnswers.ParseTree('{"total":0,"documented":0,"percent":100,"units":[]}', mTree));
  Assert.IsFalse(mTree.Pending or mTree.Stale);
end;

procedure TAtlasDocAnswersTests.ParsesTypePage;
var
  mPage: TAtlasDocPage;
begin
  Assert.IsTrue(TAtlasDocAnswers.ParsePage(cTypePage, mPage));
  Assert.AreEqual('class', mPage.Kind);
  Assert.AreEqual('Basis', mPage.UnitName);
  Assert.AreEqual('TBasis', mPage.Address.Path);
  Assert.AreEqual(5, mPage.Line);
  Assert.IsTrue(mPage.Doc.Has(TAtlasDocSectionKind.Summary), 'Doku');
  Assert.AreEqual(Integer(2), Integer(Length(mPage.Members)));
  Assert.IsTrue(mPage.Members[0].Documented);
  Assert.IsFalse(mPage.Members[1].Documented);
  Assert.AreEqual('protected', mPage.Members[1].Visibility);
  Assert.AreEqual('TKunden', mPage.Descendants[0].Name);
  Assert.AreEqual(6, mPage.Descendants[0].Line);
  Assert.IsTrue(mPage.Skeleton.Exists, 'Gerüst');
  Assert.AreEqual(5, mPage.Skeleton.Line);
  Assert.AreEqual('  /// </summary>', mPage.Skeleton.Lines[1]);
end;

procedure TAtlasDocAnswersTests.NullPageIsNoPage;
var
  mPage: TAtlasDocPage;
begin
  Assert.IsFalse(TAtlasDocAnswers.ParsePage('null', mPage));
  Assert.IsFalse(TAtlasDocAnswers.ParsePage('{}', mPage));
  Assert.IsFalse(mPage.Skeleton.Exists);
end;

procedure TAtlasDocAnswersTests.ParsesUnitPage;
var
  mPage: TAtlasDocPage;
begin
  Assert.IsTrue(TAtlasDocAnswers.ParsePage('{"kind":"unit","name":"Basis","file":"Basis.pas","types":[{"name":' +
    '"TBasis","kind":"class","line":5,"summary":"Basis."}],"routines":[{"name":"Hilfe","kind":"function",' +
    '"line":20}]}', mPage));
  Assert.IsTrue(mPage.IsUnit);
  Assert.AreEqual('Basis', mPage.Address.UnitName);
  Assert.AreEqual('', mPage.Address.Path);
  Assert.AreEqual('TBasis', mPage.Types[0].Name);
  Assert.AreEqual('Hilfe', mPage.Routines[0].Name);
end;

procedure TAtlasDocAnswersTests.ParsesSearch;
var
  mResult: TAtlasDocSearchResult;
begin
  Assert.IsTrue(TAtlasDocAnswers.ParseSearch('{"results":[{"name":"Lade","container":"TBasis","unit":"Basis",' +
    '"kind":"function","match":"name","line":9,"summary":"Lädt."}],"more":true}', mResult));
  Assert.IsTrue(mResult.More);
  Assert.AreEqual('TBasis.Lade', mResult.Hits[0].Address.Path);
  Assert.AreEqual('Basis', mResult.Hits[0].Address.UnitName);
end;

procedure TAtlasDocAnswersTests.ParsesServeUrl;
var
  mUrl: string;
begin
  Assert.IsTrue(TAtlasDocAnswers.ParseServeUrl('{"url":"http://127.0.0.1:4711/"}', mUrl));
  Assert.AreEqual('http://127.0.0.1:4711/', mUrl);
  Assert.IsFalse(TAtlasDocAnswers.ParseServeUrl('null', mUrl), 'kein Port');
end;

procedure TAtlasDocAnswersTests.BuildsParams;
begin
  Assert.AreEqual('{"visibility":"all"}', TAtlasDocAnswers.TreeParams('all', ''));
  Assert.AreEqual('{"visibility":"all","expectedProject":"C:\\P\\A.dproj"}',
    TAtlasDocAnswers.TreeParams('all', 'C:\P\A.dproj'), 'erwartetes Projekt');
  Assert.AreEqual('{"unit":"Basis","path":"TBasis.Lade","visibility":"public"}',
    TAtlasDocAnswers.PageParams(TAtlasDocAddress.Create('Basis', 'TBasis.Lade'), 'public'));
  Assert.AreEqual('{"unit":"Basis","visibility":"public"}',
    TAtlasDocAnswers.PageParams(TAtlasDocAddress.Create('Basis', ''), 'public'));
  Assert.AreEqual('{"query":"lade \"x\"","limit":50,"visibility":"public"}',
    TAtlasDocAnswers.SearchParams('lade "x"', 50, 'public'));
end;

procedure TAtlasDocAnswersTests.BuildsPageUrl;
begin
  Assert.AreEqual('http://127.0.0.1:4711/doc/Basis/TBasis/Lade',
    TAtlasDocAnswers.PageUrl('http://127.0.0.1:4711/', TAtlasDocAddress.Create('Basis', 'TBasis.Lade')));
  Assert.AreEqual('http://127.0.0.1:4711/doc/Basis',
    TAtlasDocAnswers.PageUrl('http://127.0.0.1:4711', TAtlasDocAddress.Create('Basis', '')));
  Assert.AreEqual('http://127.0.0.1:4711/', TAtlasDocAnswers.PageUrl('http://127.0.0.1:4711/',
    Default(TAtlasDocAddress)), 'Startseite');
end;

{ TAtlasDocEditorPlaceTests }

const
  cSource =
    'unit Kunden.Basis;'#10 +                                   // 0
    ''#10 +                                                     // 1
    'interface'#10 +                                            // 2
    ''#10 +                                                     // 3
    'type'#10 +                                                 // 4
    '  TVorab = class;'#10 +                                    // 5
    '  TBasis<T> = class(TObject)'#10 +                         // 6
    '  private'#10 +                                            // 7
    '    FWert: Integer;'#10 +                                  // 8
    '  public'#10 +                                             // 9
    '    function Lade(ANummer: Integer): string; virtual;'#10 + // 10
    '    property Wert: Integer read FWert;'#10 +               // 11
    '  end;'#10 +                                               // 12
    ''#10 +                                                     // 13
    'function Hilfe: Integer;'#10 +                             // 14
    ''#10 +                                                     // 15
    'implementation'#10 +                                       // 16
    ''#10 +                                                     // 17
    'function TBasis<T>.Lade(ANummer: Integer): string;'#10 +    // 18
    'begin'#10 +                                                // 19
    '  Result := '''';'#10 +                                    // 20
    'end;'#10 +                                                 // 21
    ''#10 +                                                     // 22
    'function Hilfe: Integer;'#10 +                             // 23
    'begin'#10 +                                                // 24
    '  Result := 0;'#10 +                                       // 25
    'end;'#10 +                                                 // 26
    ''#10 +                                                     // 27
    'end.';                                                     // 28

function PathAt(ALine: Integer): string;
var
  mAddress: TAtlasDocAddress;
begin
  mAddress := TAtlasDocEditorPlace.AddressAt(Lines(cSource), ALine, 'C:\P\Kunden.Basis.pas');
  Assert.AreEqual('Kunden.Basis', mAddress.UnitName);
  Result := mAddress.Path;
end;

procedure TAtlasDocEditorPlaceTests.MethodBodyGivesMember;
begin
  Assert.AreEqual('TBasis.Lade', PathAt(20));
  Assert.AreEqual('TBasis.Lade', PathAt(18), 'Kopf');
end;

procedure TAtlasDocEditorPlaceTests.DeclarationGivesMember;
begin
  Assert.AreEqual('TBasis.Lade', PathAt(10));
  Assert.AreEqual('TBasis.Wert', PathAt(11), 'Property');
  Assert.AreEqual('TBasis', PathAt(8), 'Feld: der Typ');
end;

procedure TAtlasDocEditorPlaceTests.TypeHeadGivesType;
begin
  Assert.AreEqual('TBasis', PathAt(6));
end;

procedure TAtlasDocEditorPlaceTests.RoutineOutsideTypes;
begin
  Assert.AreEqual('Hilfe', PathAt(14), 'Deklaration');
  Assert.AreEqual('Hilfe', PathAt(25), 'Rumpf');
end;

procedure TAtlasDocEditorPlaceTests.ForwardDeclarationIsNoType;
begin
  Assert.AreEqual('', PathAt(5));
end;

procedure TAtlasDocEditorPlaceTests.ElsewhereGivesUnit;
var
  mAddress: TAtlasDocAddress;
begin
  Assert.AreEqual('', PathAt(2));
  Assert.AreEqual('', PathAt(17), 'vor dem ersten Rumpf');
  mAddress := TAtlasDocEditorPlace.AddressAt(Lines('// leer'), 0, 'C:\P\Ohne.pas');
  Assert.AreEqual('Ohne', mAddress.UnitName, 'Dateiname');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDocAnswersTests);
  TDUnitX.RegisterTestFixture(TAtlasDocEditorPlaceTests);

end.
