unit Core.DocServe.Pages.Tests;

// Tests der HTML-Seiten des Doku-Servers (#2429) aus dem JSON des Doku-Modells: Maskieren, Adressen, Doku-Abschnitte,
// Rahmen mit Baum und Suche, Typ- und Suchseite.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDocServePagesTests = class
  public
    /// <summary>&lt; &gt; &amp; und Anführungszeichen werden maskiert.</summary>
    [Test]
    procedure EscapesHtml;
    /// <summary>Adresse eines Symbols: Punkte als Schrägstriche, Sonderzeichen %-kodiert (UTF-8).</summary>
    [Test]
    procedure BuildsSymbolUrls;
    /// <summary>Kurztext mit fett, Code und Verweis; Parameter als Liste.</summary>
    [Test]
    procedure RendersDocSections;
    /// <summary>Das Aufzählungszeichen kommt aus dem Text, die Ebene als geschützte Leerzeichen (#4584).</summary>
    [Test]
    procedure ListsShowTheirOwnMarks;
    /// <summary>Rahmen: Titel, Suchfeld, Units mit Prozent, helles und dunkles Farbschema.</summary>
    [Test]
    procedure LayoutHasTreeSearchAndThemes;
    /// <summary>Mehrere Projekte: Projekte oben, Units nur unter dem Projekt mit der gezeigten Unit; eine
    /// gemeinsame Unit steht unter jedem Projekt, das "p" öffnet.</summary>
    [Test]
    procedure GroupsTreeByProjects;
    /// <summary>Ordneransicht (#3885): Ordner aus den Pfaden (/ und \) mit summierter Abdeckung, Units gekürzt mit
    /// vollem Namen im title, der Weg zur gezeigten Unit offen, „(ohne Ordner)“ zuletzt; Schalter für Ordner und
    /// „Nur undokumentiert“ mit localStorage, Vollständiges als "done" markiert.</summary>
    [Test]
    procedure FolderViewInNavigation;
    /// <summary>Mehrere Projekte: Ordneransicht nur unter dem geöffneten Projekt, je Projekt eigene Summen.</summary>
    [Test]
    procedure FolderViewUnderOpenProject;
    /// <summary>Ohne Suchtext kein ✕; Übersicht nennt die Projekte mit Abdeckung.</summary>
    [Test]
    procedure NoClearWithoutQueryAndIndexListsProjects;
    /// <summary>Typseite: Signatur, Vorfahren und Mitglieder als Verweise.</summary>
    [Test]
    procedure TypePageLinksHierarchyAndMembers;
    /// <summary>Suche: Treffer als Verweise, Hinweis auf weitere.</summary>
    [Test]
    procedure SearchPageListsResults;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Core.DocServe.Pages;

function Parse(const AJson: string): TJSONObject;
begin
  Result := TJSONObject.ParseJSONValue(AJson) as TJSONObject;
end;

procedure TDocServePagesTests.EscapesHtml;
begin
  Assert.AreEqual('&lt;a href=&quot;x&quot;&gt;A &amp; B&lt;/a&gt;', TDocServePages.Escape('<a href="x">A & B</a>'));
end;

procedure TDocServePagesTests.BuildsSymbolUrls;
begin
  Assert.AreEqual('/doc/Kunden', TDocServePages.SymbolUrl('Kunden', ''));
  Assert.AreEqual('/doc/Kunden/TKunden/Lade', TDocServePages.SymbolUrl('Kunden', 'TKunden.Lade'));
  Assert.AreEqual('/doc/%C3%84nderung/T%20a', TDocServePages.SymbolUrl('Änderung', 'T a'));
end;

procedure TDocServePagesTests.RendersDocSections;
var
  mDoc: TJSONObject;
  mHtml: string;
begin
  mDoc := Parse('{"sections":[{"kind":"summary","runs":[{"kind":"text","text":"Lädt "},' +
    '{"kind":"text","text":"schnell","bold":true},{"kind":"code","text":"nil"},' +
    '{"kind":"ref","target":"TBasis","name":"TBasis","unit":"Basis","file":"Basis.pas","line":4}]},' +
    '{"kind":"param","name":"ANummer","runs":[{"kind":"text","text":"Kundennummer"}]}]}');
  try
    mHtml := TDocServePages.DocHtml(mDoc);
  finally
    mDoc.Free;
  end;
  Assert.IsTrue(mHtml.Contains('<p class="summary">Lädt <b>schnell</b><code>nil</code>' +
    '<a href="/doc/Basis/TBasis">TBasis</a></p>'), mHtml);
  Assert.IsTrue(mHtml.Contains('<dt><code>ANummer</code></dt><dd>Kundennummer</dd>'), mHtml);
end;

procedure TDocServePagesTests.LayoutHasTreeSearchAndThemes;
var
  mTree: TJSONObject;
  mHtml: string;
begin
  mTree := Parse('{"total":4,"documented":3,"percent":75,"units":[{"name":"Basis","file":"Basis.pas","total":2,' +
    '"documented":2,"percent":100},{"name":"Kunden","file":"Kunden.pas","total":2,"documented":1,"percent":50}]}');
  try
    mHtml := TDocServePages.Page('Kunden & Co', 'Projekt', mTree, '<p>Inhalt</p>', 'Kun', '', '');
  finally
    mTree.Free;
  end;
  Assert.IsTrue(mHtml.StartsWith('<!DOCTYPE html>'), mHtml);
  Assert.IsTrue(mHtml.Contains('<title>Kunden &amp; Co – Projekt</title>'), mHtml);
  Assert.IsTrue(mHtml.Contains('<form class="find" action="/search"'), mHtml);
  Assert.IsTrue(mHtml.Contains('value="Kun"'), mHtml);
  Assert.IsTrue(mHtml.Contains('class="clear" href="/"'), mHtml);
  Assert.IsTrue(mHtml.IndexOf('<form class="find"') < mHtml.IndexOf('<ul>'), 'Suchfeld über dem Baum');
  Assert.IsFalse(mHtml.Contains('class="proj"'), 'ein Projekt: flach');
  Assert.IsTrue(mHtml.Contains('<a href="/doc/Kunden">Kunden</a> <span class="pct">50 %</span>'), mHtml);
  Assert.IsTrue(mHtml.Contains('prefers-color-scheme: dark'), mHtml);
  Assert.IsTrue(mHtml.Contains('<p>Inhalt</p>'), mHtml);
end;

const
  cGrouped = '{"total":6,"documented":3,"percent":50,"units":[{"name":"Basis","file":"Basis.pas","total":2,' +
    '"documented":2,"percent":100},{"name":"Kunden","file":"Kunden.pas","total":2,"documented":1,"percent":50},' +
    '{"name":"Lager","file":"Lager.pas","total":2,"documented":0,"percent":0}],"projects":[' +
    '{"file":"A.dproj","name":"A","total":4,"documented":3,"percent":75,"units":["Basis","Kunden"]},' +
    '{"file":"B.dproj","name":"B","total":4,"documented":2,"percent":50,"units":["Basis","Lager"]}]}';

procedure TDocServePagesTests.GroupsTreeByProjects;
var
  mTree: TJSONObject;
  mAuto, mWanted, mNone: string;
begin
  mTree := Parse(cGrouped);
  try
    mAuto := TDocServePages.Page('Lager', 'P', mTree, '', '', 'Lager', '');
    mWanted := TDocServePages.Page('Basis', 'P', mTree, '', '', 'Basis', 'B');
    mNone := TDocServePages.Page('P', 'P', mTree, '', '', '', '');
  finally
    mTree.Free;
  end;
  Assert.IsTrue(mAuto.Contains('<a href="/?p=A">▸ A</a> <span class="pct">75 %</span>'), mAuto);
  Assert.IsTrue(mAuto.Contains('<a href="/?p=B">▾ B</a>'), mAuto);
  Assert.IsTrue(mAuto.Contains('<li class="cur"><a href="/doc/Lager?p=B">Lager</a>'), mAuto);
  Assert.IsFalse(mAuto.Contains('/doc/Kunden'), 'Units geschlossener Projekte fehlen');
  Assert.IsTrue(mWanted.Contains('<a href="/doc/Basis?p=B">Basis</a>'), mWanted);
  Assert.IsFalse(mWanted.Contains('/doc/Kunden'), mWanted);
  Assert.IsFalse(mNone.Contains('<a href="/doc/'), 'ohne Unit und "p" alle Projekte zu');
  Assert.IsTrue(mNone.IndexOf('<form class="find"') < mNone.IndexOf('class="projects"'), 'Suchfeld über dem Baum');
end;

const
  cFolders = '{"total":12,"documented":8,"percent":66.7,"units":[' +
    '{"name":"App.Debug.Composition","file":"Src\\Debug\\App.Debug.Composition.pas","total":4,"documented":2},' +
    '{"name":"App.Debug.Profiler","file":"Src/Debug/App.Debug.Profiler.pas","total":4,"documented":4},' +
    '{"name":"App.Shell.Module","file":"Src/Shell/App.Shell.Module.pas","total":2,"documented":2},' +
    '{"name":"App.Generated","file":"","total":2,"documented":0}]}';

procedure TDocServePagesTests.FolderViewInNavigation;
var
  mTree: TJSONObject;
  mHtml, mFolders: string;
begin
  mTree := Parse(cFolders);
  try
    mHtml := TDocServePages.Page('X', 'P', mTree, '', '', 'App.Debug.Profiler', '');
  finally
    mTree.Free;
  end;
  Assert.IsTrue(mHtml.Contains('<input type="checkbox" id="byFolder">'), mHtml);
  Assert.IsTrue(mHtml.Contains('<input type="checkbox" id="undoc">'), mHtml);
  Assert.IsTrue(mHtml.Contains('localStorage'), 'Wahl gemerkt im Browser');
  Assert.IsTrue(mHtml.Contains('<div class="flat">'), mHtml);
  Assert.IsTrue(mHtml.Contains('<div class="folders">'), 'Ordneransicht fehlt: ' + mHtml);
  mFolders := Copy(mHtml, mHtml.IndexOf('<div class="folders">') + 1, MaxInt);
  Assert.IsTrue(mFolders.Contains('<li class="dir"><details open><summary>Debug <span class="pct">75 %</span>'),
    'Ordner mit Summe 6 von 8, offen zur gezeigten Unit: ' + mFolders);
  Assert.IsTrue(mFolders.Contains('<li class="dir done"><details><summary>Shell <span class="pct">100 %</span>'),
    mFolders);
  Assert.IsTrue(mFolders.Contains(
    '<a href="/doc/App.Debug.Composition" title="App.Debug.Composition">…Composition</a>'),
    'gekürzt mit vollem Namen: ' + mFolders);
  Assert.IsTrue(mFolders.Contains('<li class="cur done"><a href="/doc/App.Debug.Profiler"'), mFolders);
  Assert.IsTrue(mFolders.IndexOf('>Shell <') < mFolders.IndexOf('App.Generated'), 'ohne Ordner zuletzt');
  Assert.IsTrue(mFolders.Contains('(ohne Ordner)') or mFolders.Contains('(no folder)'), mFolders);
  Assert.IsTrue(mHtml.Contains('nav.undoc .done{display:none}'), 'Filter in beiden Ansichten');
end;

procedure TDocServePagesTests.FolderViewUnderOpenProject;
var
  mTree: TJSONObject;
  mHtml, mFolders: string;
begin
  mTree := Parse(cFolders.Replace('"units":[{"name":"App.Debug.Composition"',
    '"projects":[{"file":"A.dproj","name":"A","total":4,"documented":2,"percent":50,' +
    '"units":["App.Debug.Composition","App.Shell.Module"]},{"file":"B.dproj","name":"B","total":4,' +
    '"documented":4,"percent":100,"units":["App.Debug.Profiler"]}],"units":[{"name":"App.Debug.Composition"'));
  try
    mHtml := TDocServePages.Page('X', 'P', mTree, '', '', '', 'A');
  finally
    mTree.Free;
  end;
  mFolders := Copy(mHtml, mHtml.IndexOf('<div class="folders">') + 1, MaxInt);
  Assert.IsTrue(mFolders.Contains('<summary>Debug <span class="pct">50 %</span>'), 'nur Units von A: ' + mFolders);
  Assert.IsTrue(mFolders.Contains('<a href="/doc/App.Debug.Composition?p=A"'), mFolders);
  Assert.IsFalse(mHtml.Contains('App.Debug.Profiler'), 'Units von B fehlen: ' + mHtml);
  Assert.IsTrue(mHtml.Contains('<li class="proj done"><a href="/?p=B">'), 'B ist vollständig: ' + mHtml);
end;

procedure TDocServePagesTests.NoClearWithoutQueryAndIndexListsProjects;
var
  mTree: TJSONObject;
  mPage, mIndex, mAll: string;
begin
  mTree := Parse(cGrouped);
  try
    mPage := TDocServePages.Page('P', 'P', mTree, '', '', '', '');
    mIndex := TDocServePages.IndexBody('P', mTree, 'B');
    mAll := TDocServePages.IndexBody('P', mTree, '');
  finally
    mTree.Free;
  end;
  Assert.IsFalse(mPage.Contains('class="clear"'), mPage);
  Assert.IsTrue(mIndex.Contains('<h2>Projekte</h2>') or mIndex.Contains('<h2>Projects</h2>'), mIndex);
  Assert.IsTrue(mIndex.Contains('<a href="/?p=B">B</a></td><td class="pct">50 %</td>'), mIndex);
  Assert.IsTrue(mIndex.Contains('<a href="/doc/Lager?p=B">Lager</a>'), 'Units des geöffneten Projekts: ' + mIndex);
  Assert.IsFalse(mIndex.Contains('/doc/Kunden'), 'Units anderer Projekte fehlen: ' + mIndex);
  Assert.IsFalse(mAll.Contains('/doc/'), 'ohne "p" keine Unit-Tabelle: ' + mAll);
end;

procedure TDocServePagesTests.TypePageLinksHierarchyAndMembers;
var
  mPage: TJSONObject;
  mHtml: string;
begin
  mPage := Parse('{"kind":"class","name":"TKunden","unit":"Kunden","file":"Kunden.pas","line":6,' +
    '"signature":"TKunden = class(TBasis)","doc":{"sections":[]},' +
    '"ancestors":[{"name":"TBasis","unit":"Basis","file":"Basis.pas","line":5}],"interfaces":[],"descendants":[],' +
    '"members":[{"name":"Lade","kind":"function","line":9,"signature":"function Lade(ANummer: Integer): string",' +
    '"summary":"Lädt."}]}');
  try
    mHtml := TDocServePages.SymbolBody(mPage);
  finally
    mPage.Free;
  end;
  Assert.IsTrue(mHtml.Contains('<h1>class TKunden</h1>'), mHtml);
  Assert.IsTrue(mHtml.Contains('<pre class="sig">TKunden = class(TBasis)</pre>'), mHtml);
  Assert.IsTrue(mHtml.Contains('<a href="/doc/Basis/TBasis">TBasis</a>'), mHtml);
  Assert.IsTrue(mHtml.Contains('<a href="/doc/Kunden/TKunden/Lade">Lade</a>'), mHtml);
  Assert.IsTrue(mHtml.Contains('Lädt.'), mHtml);
  Assert.IsTrue(mHtml.Contains('Kunden.pas:6'), mHtml);
end;

procedure TDocServePagesTests.SearchPageListsResults;
var
  mResults: TJSONObject;
  mHtml: string;
begin
  mResults := Parse('{"results":[{"name":"Lade","container":"TKunden","unit":"Kunden","kind":"function",' +
    '"match":"name","line":9,"summary":"Lädt."},{"name":"Zaehle","container":"","unit":"Kunden",' +
    '"kind":"function","match":"doc","line":12}],"more":true}');
  try
    mHtml := TDocServePages.SearchBody('La', mResults);
  finally
    mResults.Free;
  end;
  Assert.IsTrue(mHtml.Contains('<a href="/doc/Kunden/TKunden/Lade">TKunden.Lade</a>'), mHtml);
  Assert.IsTrue(mHtml.Contains('<a href="/doc/Kunden/Zaehle">Zaehle</a>'), mHtml);
  Assert.IsTrue(mHtml.Contains('<p class="more'), mHtml);
end;

procedure TDocServePagesTests.ListsShowTheirOwnMarks;
var
  mDoc: TJSONObject;
  mHtml: string;
begin
  mDoc := Parse('{"sections":[{"kind":"summary","runs":[{"kind":"bullet","text":"•"},{"kind":"text","text":"Eins"},' +
    '{"kind":"bullet","text":"1.","level":1},{"kind":"text","text":"Zwei"},' +
    '{"kind":"bullet","text":""},{"kind":"text","text":"Zelle"}]}]}');
  try
    mHtml := TDocServePages.DocHtml(mDoc);
  finally
    mDoc.Free;
  end;
  Assert.IsTrue(mHtml.Contains('<p class="summary"><br>• Eins<br>&nbsp;&nbsp;1. Zwei<br>Zelle</p>'), mHtml);
end;

initialization
  TDUnitX.RegisterTestFixture(TDocServePagesTests);

end.
