unit Atlas.IDE.Search.Find.Internals.FileMasks.Tests;

// Tests für die Dateimasken der Suche über Dateien (#2287): Parser, Abgleich
// (Dateiname bzw. relativer Pfad, Ein- und Ausschluss) und Pfad relativ zum
// Basisordner.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasFileMasksTests = class
  private
    function Accepts(const AMasks, ARelative: string): Boolean;
  public
    [Test]
    procedure EmptyMasksMatchAll;
    [Test]
    procedure IncludeByExtension;
    [Test]
    procedure ExcludeFolder;
    [Test]
    procedure IncludeAndExclude;
    [Test]
    procedure SlashEqualsBackslash;
    [Test]
    procedure CaseInsensitive;
    [Test]
    procedure QuestionMark;
    [Test]
    procedure CharacterSets;
    [Test]
    procedure NegatedSetNeedsACharacter;
    [Test]
    procedure StarBeforeEmoji;
    [Test]
    procedure StarsBacktrack;
    [Test]
    procedure ExcludeOnlyHasNoIncludes;
    [Test]
    procedure InvalidMasks;
    [Test]
    procedure InvalidPatternIsRejectedByParse;
    [Test]
    procedure RelativeToInsideAndOutside;
    [Test]
    procedure PathMaskOutsideBaseDoesNotMatch;
    [Test]
    procedure RelativeToEmptyBaseAndUnc;
    [Test]
    procedure DirOfCutsLastDelimiter;
    [Test]
    procedure ParseOrEmptyIgnoresInvalidText;
    [Test]
    procedure BaseDirFromFallsBackToProject;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Search.Find.Internals.FileMasks,
  Atlas.IDE.Search.Find.Contract;

function TAtlasFileMasksTests.Accepts(const AMasks, ARelative: string): Boolean;
var
  mMasks: TAtlasFileMasks;
  mError: TAtlasFileMaskError;
  mDetail: string;
begin
  Assert.IsTrue(TAtlasFileMasks.Parse(AMasks, mMasks, mError, mDetail), AMasks);
  Result := mMasks.Accepts(ARelative);
end;

procedure TAtlasFileMasksTests.EmptyMasksMatchAll;
var
  mMasks: TAtlasFileMasks;
  mError: TAtlasFileMaskError;
  mDetail: string;
begin
  Assert.IsTrue(TAtlasFileMasks.Parse('', mMasks, mError, mDetail));
  Assert.IsTrue(mMasks.IsEmpty);
  Assert.IsFalse(mMasks.HasIncludes);
  Assert.IsTrue(mMasks.Accepts('Src\A.pas'));
  Assert.IsTrue(TAtlasFileMasks.Parse(' ; ;', mMasks, mError, mDetail));
  Assert.IsTrue(mMasks.IsEmpty);
  Assert.IsTrue(mMasks.Accepts('Src\A.dfm'));
end;

procedure TAtlasFileMasksTests.IncludeByExtension;
begin
  Assert.IsTrue(Accepts('*.dfm', 'Src\A.dfm'));
  Assert.IsFalse(Accepts('*.dfm', 'Src\A.pas'));
end;

procedure TAtlasFileMasksTests.ExcludeFolder;
begin
  Assert.IsFalse(Accepts('!Tests\*', 'tests\X.pas'));
  Assert.IsTrue(Accepts('!Tests\*', 'Src\X.pas'));
end;

procedure TAtlasFileMasksTests.IncludeAndExclude;
const
  cMasks = 'Packages\Atlas.IDE.Search\*; !*.dfm';
begin
  Assert.IsTrue(Accepts(cMasks, 'Packages\Atlas.IDE.Search\Source\A.pas'));
  Assert.IsFalse(Accepts(cMasks, 'Packages\Atlas.IDE.Search\Source\A.dfm'));
  Assert.IsFalse(Accepts(cMasks, 'Packages\Other\A.pas'));
end;

procedure TAtlasFileMasksTests.SlashEqualsBackslash;
begin
  Assert.IsTrue(Accepts('Tests/*', 'Tests\X.pas'));
  Assert.IsFalse(Accepts('Tests/*', 'Src\X.pas'));
  Assert.IsTrue(Accepts('Tests\*', 'Tests/X.pas'));
end;

procedure TAtlasFileMasksTests.CaseInsensitive;
begin
  Assert.IsTrue(Accepts('*.PAS', 'src\a.pas'));
  Assert.IsTrue(Accepts('src\*', 'SRC\A.PAS'));
  // Umlaute in Pfaden: auch außerhalb von ASCII ohne Groß-/Kleinschreibung
  Assert.IsTrue(Accepts('Ärger\*', 'ärger\A.pas'));
end;

procedure TAtlasFileMasksTests.QuestionMark;
begin
  Assert.IsTrue(Accepts('Unit?.pas', 'Src\Unit1.pas'));
  Assert.IsFalse(Accepts('Unit?.pas', 'Src\Unit12.pas'));
end;

procedure TAtlasFileMasksTests.CharacterSets;
begin
  Assert.IsTrue(Accepts('Unit[1-3].pas', 'Unit2.pas'));
  Assert.IsFalse(Accepts('Unit[1-3].pas', 'Unit4.pas'));
  Assert.IsTrue(Accepts('[A-C]*.pas', 'src\beta.pas'));
  Assert.IsTrue(Accepts('Unit[13x].pas', 'UnitX.pas'));
  Assert.IsFalse(Accepts('Unit[13x].pas', 'Unit2.pas'));
  Assert.IsTrue(Accepts('Unit[!1-3].pas', 'Unit4.pas'));
  Assert.IsFalse(Accepts('Unit[!1-3].pas', 'Unit2.pas'));
end;

procedure TAtlasFileMasksTests.NegatedSetNeedsACharacter;
begin
  // MatchesMask liest hier über das Ende des Namens hinaus, das Ergebnis hängt dann vom Speicher dahinter ab.
  Assert.IsFalse(Accepts('foo[!a]', 'foo'));
  Assert.IsFalse(Accepts('*.pa[!s]', 'A.pa'));
  Assert.IsTrue(Accepts('foo[!a]', 'foob'));
end;

procedure TAtlasFileMasksTests.StarBeforeEmoji;
const
  cEmoji = #$D83D#$DE00;
begin
  // MatchesMask findet nach * nie ein Emoji.
  Assert.IsTrue(Accepts('*' + cEmoji + '.pas', 'a' + cEmoji + '.pas'));
  Assert.IsTrue(Accepts('*' + cEmoji + '.pas', 'ab' + cEmoji + '.pas'));
  Assert.IsFalse(Accepts('*' + cEmoji + '.pas', 'abc.pas'));
end;

procedure TAtlasFileMasksTests.StarsBacktrack;
begin
  Assert.IsTrue(Accepts('*ab*.pas', 'aab.pas'));
  Assert.IsTrue(Accepts('*.Tests.pas', 'Src\A.Tests.B.Tests.pas'));
  Assert.IsFalse(Accepts('*.Tests.pas', 'A.Tests.dfm'));
  Assert.IsTrue(Accepts('A*', 'a'));
  Assert.IsFalse(Accepts('A?', 'a'));
  Assert.IsTrue(Accepts('*?.pas', '.pas'), 'ein ? direkt hinter * zählt wie bisher nicht');
end;

procedure TAtlasFileMasksTests.ExcludeOnlyHasNoIncludes;
var
  mMasks: TAtlasFileMasks;
  mError: TAtlasFileMaskError;
  mDetail: string;
begin
  Assert.IsTrue(TAtlasFileMasks.Parse('!*.dfm', mMasks, mError, mDetail));
  Assert.IsFalse(mMasks.HasIncludes);
  Assert.IsFalse(mMasks.IsEmpty);
  Assert.IsTrue(mMasks.Accepts('A.pas'));
  Assert.IsFalse(mMasks.Accepts('A.dfm'));
end;

procedure TAtlasFileMasksTests.InvalidMasks;
var
  mMasks: TAtlasFileMasks;
  mError: TAtlasFileMaskError;
  mDetail: string;
begin
  Assert.IsFalse(TAtlasFileMasks.Parse('!', mMasks, mError, mDetail));
  Assert.AreEqual(Ord(TAtlasFileMaskError.EmptyExclude), Ord(mError));
  Assert.IsFalse(TAtlasFileMasks.Parse('*.pas; !  ', mMasks, mError, mDetail));
  Assert.AreEqual(Ord(TAtlasFileMaskError.EmptyExclude), Ord(mError));
  Assert.IsFalse(TAtlasFileMasks.Parse('a|b', mMasks, mError, mDetail));
  Assert.AreEqual(Ord(TAtlasFileMaskError.InvalidChar), Ord(mError));
  Assert.AreEqual('a|b', mDetail);
  Assert.IsFalse(TAtlasFileMasks.Parse('<x>', mMasks, mError, mDetail));
  Assert.AreEqual(Ord(TAtlasFileMaskError.InvalidChar), Ord(mError));
  Assert.IsFalse(TAtlasFileMasks.Parse('"a"', mMasks, mError, mDetail));
  Assert.AreEqual(Ord(TAtlasFileMaskError.InvalidChar), Ord(mError));
  Assert.IsTrue(TAtlasFileMasks.Parse('*.pas', mMasks, mError, mDetail));
  Assert.AreEqual(Ord(TAtlasFileMaskError.None), Ord(mError));
  Assert.AreEqual('', mDetail);
end;

procedure TAtlasFileMasksTests.InvalidPatternIsRejectedByParse;
var
  mMasks: TAtlasFileMasks;
  mError: TAtlasFileMaskError;
  mDetail: string;
begin
  Assert.IsFalse(TAtlasFileMasks.Parse('*.pas; [a', mMasks, mError, mDetail));
  Assert.AreEqual(Ord(TAtlasFileMaskError.InvalidPattern), Ord(mError));
  Assert.AreEqual('[a', mDetail);
  Assert.IsFalse(TAtlasFileMasks.Parse('!Src\[b', mMasks, mError, mDetail));
  Assert.AreEqual(Ord(TAtlasFileMaskError.InvalidPattern), Ord(mError));
end;
procedure TAtlasFileMasksTests.RelativeToInsideAndOutside;
begin
  Assert.AreEqual('Src\A.pas', TAtlasFileMasks.RelativeTo('C:\P', 'C:\P\Src\A.pas'));
  Assert.AreEqual('Src\A.pas', TAtlasFileMasks.RelativeTo('C:\P\', 'c:\p\Src\A.pas'));
  Assert.AreEqual('Src\A.pas', TAtlasFileMasks.RelativeTo('C:/P', 'C:/P/Src/A.pas'));
  Assert.AreEqual('D:\X\A.pas', TAtlasFileMasks.RelativeTo('C:\P', 'D:\X\A.pas'));
  Assert.AreEqual('C:\Pxy\A.pas', TAtlasFileMasks.RelativeTo('C:\P', 'C:\Pxy\A.pas'));
  Assert.AreEqual('C:\P Alt\A.pas', TAtlasFileMasks.RelativeTo('C:\P', 'C:\P Alt\A.pas'),
    'Nachbarordner mit Leerzeichen');
end;

procedure TAtlasFileMasksTests.PathMaskOutsideBaseDoesNotMatch;
begin
  Assert.IsFalse(Accepts('*\A.pas', 'D:\X\A.pas'));
  Assert.IsFalse(Accepts('d:\x\*', 'D:\X\A.pas'));
  Assert.IsTrue(Accepts('*.pas', 'D:\X\A.pas'));
  Assert.IsTrue(Accepts('!*\A.pas', 'D:\X\A.pas'));
end;

procedure TAtlasFileMasksTests.RelativeToEmptyBaseAndUnc;
begin
  Assert.AreEqual('C:\P\A.pas', TAtlasFileMasks.RelativeTo('', 'C:\P\A.pas'));
  Assert.AreEqual('A.pas', TAtlasFileMasks.RelativeTo('\\srv\share', '\\srv\share\A.pas'));
  Assert.AreEqual('\\srv\other\A.pas', TAtlasFileMasks.RelativeTo('\\srv\share', '\\srv\other\A.pas'));
  Assert.IsFalse(Accepts('*\a.pas', '\\srv\x\A.pas'));
  Assert.IsTrue(Accepts('*.pas', '\\srv\x\A.pas'));
end;

procedure TAtlasFileMasksTests.DirOfCutsLastDelimiter;
begin
  Assert.AreEqual('C:\P\Src', TAtlasFileMasks.DirOf('C:\P\Src\A.pas'));
  Assert.AreEqual('C:/P/Src', TAtlasFileMasks.DirOf('C:/P/Src/A.pas'));
  Assert.AreEqual('C:/P\Src', TAtlasFileMasks.DirOf('C:/P\Src/A.pas'));
  Assert.AreEqual('C:', TAtlasFileMasks.DirOf('C:\A.pas'));
  Assert.AreEqual('', TAtlasFileMasks.DirOf('A.pas'));
  Assert.AreEqual('', TAtlasFileMasks.DirOf(''));
end;

procedure TAtlasFileMasksTests.BaseDirFromFallsBackToProject;
begin
  Assert.AreEqual('C:\G', TAtlasFileMasks.BaseDirFrom('C:\G\All.groupproj', 'C:\P\A.dproj'));
  Assert.AreEqual('C:\P', TAtlasFileMasks.BaseDirFrom('', 'C:\P\A.dproj'));
  Assert.AreEqual('C:\P', TAtlasFileMasks.BaseDirFrom('ProjectGroup1.groupproj', 'C:\P\A.dproj'));
  Assert.AreEqual('', TAtlasFileMasks.BaseDirFrom('', ''));
end;

procedure TAtlasFileMasksTests.ParseOrEmptyIgnoresInvalidText;
var
  mMasks: TAtlasFileMasks;
begin
  mMasks := TAtlasFileMasks.ParseOrEmpty('*.pas; !Test\*');
  Assert.AreEqual(1, Integer(Length(mMasks.Includes)));
  Assert.AreEqual(1, Integer(Length(mMasks.Excludes)));
  Assert.IsTrue(TAtlasFileMasks.ParseOrEmpty('').IsEmpty);
  Assert.IsTrue(TAtlasFileMasks.ParseOrEmpty('*.pas; [a').IsEmpty);
  Assert.IsTrue(TAtlasFileMasks.ParseOrEmpty('!').IsEmpty);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFileMasksTests);

end.
