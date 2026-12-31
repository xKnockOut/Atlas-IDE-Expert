unit Atlas.IDE.VersionControl.LocalHistory.Internals.Filter.Tests;

// Welche Dateien zum lokalen Verlauf gehören (#4005): Ordner, feste Ausschlüsse, Masken, Ausgabeordner, Formulare zur
// Unit und Text statt Binärdaten.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryFilterTests = class
  private
    FRules: TAtlasLocalHistoryRules;
    /// <summary>Voller Pfad von ARelative (mit "/") unter der Wurzel.</summary>
    function PathOf(const ARelative: string): string;
    /// <summary>Gehört ARelative mit FRules zum Verlauf?</summary>
    function Accepts(const ARelative: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OnlyFilesBelowTheRoot;
    [Test]
    procedure AdministrationAndHistoryStayOut;
    [Test]
    procedure MasksStayOut;
    /// <summary>Wie in .gitignore: Ohne Schrägstrich gilt eine Maske in jedem Unterordner.</summary>
    [Test]
    procedure MaskWithoutSlashHoldsEverywhere;
    [Test]
    procedure OutputFoldersStayOut;
    /// <summary>Ausgaben neben der Projektdatei dürfen nicht den ganzen Verlauf ausschließen.</summary>
    [Test]
    procedure OutputFolderAboveTheRootIsIgnored;
    [Test]
    procedure FormsBelongToTheUnit;
    [Test]
    procedure BinaryContentIsNoText;
    [Test]
    procedure Utf16IsText;
  end;

implementation

uses
  Atlas.IDE.VersionControl.LocalHistory.Internals.Filter;

const
  cRoot = 'C:/Projekt';

{ TAtlasLocalHistoryFilterTests }

procedure TAtlasLocalHistoryFilterTests.Setup;
begin
  FRules := Default(TAtlasLocalHistoryRules);
end;

procedure TAtlasLocalHistoryFilterTests.TearDown;
begin
  FRules := Default(TAtlasLocalHistoryRules);
end;

function TAtlasLocalHistoryFilterTests.PathOf(const ARelative: string): string;
begin
  Result := (cRoot + '/' + ARelative).Replace('/', PathDelim);
end;

function TAtlasLocalHistoryFilterTests.Accepts(const ARelative: string): Boolean;
var
  mFilter: TAtlasLocalHistoryFilter;
begin
  mFilter := TAtlasLocalHistoryFilter.Create(cRoot.Replace('/', PathDelim), FRules);
  try
    Result := mFilter.Accepts(PathOf(ARelative));
  finally
    mFilter.Free;
  end;
end;

procedure TAtlasLocalHistoryFilterTests.OnlyFilesBelowTheRoot;
begin
  Assert.IsTrue(Accepts('Kasse.pas'));
  Assert.IsTrue(Accepts('Quellen/Straße/Kasse.pas'));
  Assert.IsFalse(Accepts('../Projekt2/Kasse.pas'));
  Assert.IsFalse(Accepts('../ProjektAlt.pas'));
  Assert.IsFalse(Accepts(''));
end;

procedure TAtlasLocalHistoryFilterTests.AdministrationAndHistoryStayOut;
begin
  Assert.IsFalse(Accepts('.git/config'));
  Assert.IsFalse(Accepts('Quellen/.svn/entries'));
  Assert.IsFalse(Accepts('Quellen/__history/Kasse.pas.~1~'));
  Assert.IsFalse(Accepts('__recovery/Kasse.pas'));
  Assert.IsTrue(Accepts('.gitignore'));
end;

procedure TAtlasLocalHistoryFilterTests.MasksStayOut;
begin
  FRules.Exclude := ['', 'Erzeugt/**', 'Quellen/*.generated.pas'];
  Assert.IsFalse(Accepts('Erzeugt/Tief/Schema.pas'));
  Assert.IsFalse(Accepts('Quellen/Schema.Generated.pas'));
  Assert.IsTrue(Accepts('Quellen/Tief/Schema.generated.pas'));
  Assert.IsTrue(Accepts('Quellen/Schema.pas'));
end;

procedure TAtlasLocalHistoryFilterTests.MaskWithoutSlashHoldsEverywhere;
begin
  FRules.Exclude := ['*.tmp', 'Ablage'];
  Assert.IsFalse(Accepts('a.tmp'));
  Assert.IsFalse(Accepts('Quellen/Tief/a.tmp'));
  Assert.IsFalse(Accepts('Ablage/Kasse.pas'));
  Assert.IsFalse(Accepts('Quellen/Ablage/Tief/Kasse.pas'));
  Assert.IsTrue(Accepts('Quellen/Ablagen.pas'));
end;

procedure TAtlasLocalHistoryFilterTests.OutputFoldersStayOut;
begin
  FRules.OutputFolders := [PathOf('Win64/Debug'), PathOf('Dcu/')];
  Assert.IsFalse(Accepts('Win64/Debug/Kasse.map'));
  Assert.IsFalse(Accepts('Dcu/Kasse.rc'));
  Assert.IsTrue(Accepts('Win64/Kasse.pas'));
  Assert.IsTrue(Accepts('Dcu2/Kasse.pas'));
end;

procedure TAtlasLocalHistoryFilterTests.OutputFolderAboveTheRootIsIgnored;
begin
  FRules.OutputFolders := ['', cRoot, 'C:/'];
  Assert.IsTrue(Accepts('Kasse.pas'));
end;

procedure TAtlasLocalHistoryFilterTests.FormsBelongToTheUnit;
begin
  Assert.AreEqual(PathOf('Kasse.dfm') + ';' + PathOf('Kasse.fmx'),
    string.Join(';', TAtlasLocalHistoryFilter.FormsOf(PathOf('Kasse.pas'))));
  Assert.IsTrue(TAtlasLocalHistoryFilter.FormsOf(PathOf('Kasse.dpr')) = nil);
  Assert.IsTrue(TAtlasLocalHistoryFilter.FormsOf(PathOf('Kasse.dfm')) = nil);
end;

procedure TAtlasLocalHistoryFilterTests.BinaryContentIsNoText;
begin
  Assert.IsFalse(TAtlasLocalHistoryFilter.IsText(TBytes.Create(Ord('T'), Ord('P'), Ord('F'), Ord('0'), 1)), 'TPF0');
  Assert.IsFalse(TAtlasLocalHistoryFilter.IsText(TBytes.Create(Ord('M'), Ord('Z'), 0, 1)), 'Nullbyte');
  Assert.IsTrue(TAtlasLocalHistoryFilter.IsText(TBytes.Create(Ord('a'), $E4, 13, 10)), 'ANSI');
  Assert.IsTrue(TAtlasLocalHistoryFilter.IsText(nil), 'leer');
end;

procedure TAtlasLocalHistoryFilterTests.Utf16IsText;
begin
  Assert.IsTrue(TAtlasLocalHistoryFilter.IsText(TBytes.Create($FF, $FE, Ord('a'), 0)), 'LE');
  Assert.IsTrue(TAtlasLocalHistoryFilter.IsText(TBytes.Create($FE, $FF, 0, Ord('a'))), 'BE');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryFilterTests);

end.
