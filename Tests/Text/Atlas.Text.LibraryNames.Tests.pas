unit Atlas.Text.LibraryNames.Tests;

// Tests für den Vergleich von Bibliotheksnamen (Atlas.Text.LibraryNames, #2659): Dateiname ohne Pfad, Versions-
// endungen, Name ohne Endung, andere Dateien.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextLibraryNamesTests = class
  public
    [Test]
    procedure FileNameDropsPathAndCase;
    [Test]
    procedure WithoutVersionDropsTrailingNumbers;
    [Test]
    procedure SameIgnoresPathAndCase;
    [Test]
    procedure NameWithoutExtensionMatchesAnyExtension;
    [Test]
    procedure VersionSuffixMatchesPlainName;
    [Test]
    procedure OtherFilesDiffer;
  end;

implementation

uses
  Atlas.Text.LibraryNames;

procedure TTextLibraryNamesTests.FileNameDropsPathAndCase;
begin
  Assert.AreEqual('sqlite3.dll', TTextLibraryNames.FileNameOf('C:\Tools\SQLite3.DLL'));
  Assert.AreEqual('libfoo.so', TTextLibraryNames.FileNameOf('/opt/app/libFoo.so'));
  Assert.AreEqual('x.dll', TTextLibraryNames.FileNameOf('  x.dll '));
  Assert.AreEqual('', TTextLibraryNames.FileNameOf(''));
end;

procedure TTextLibraryNamesTests.WithoutVersionDropsTrailingNumbers;
begin
  Assert.AreEqual('libfoo.so', TTextLibraryNames.WithoutVersion('libfoo.so.1.2'));
  Assert.AreEqual('libfoo.so', TTextLibraryNames.WithoutVersion('libfoo.so'));
  Assert.AreEqual('sqlite3.dll', TTextLibraryNames.WithoutVersion('sqlite3.dll'));
  Assert.AreEqual('sqlite3', TTextLibraryNames.WithoutVersion('sqlite3'));
end;

procedure TTextLibraryNamesTests.SameIgnoresPathAndCase;
begin
  Assert.IsTrue(TTextLibraryNames.Same('C:\App\SQLite3.dll', 'sqlite3.DLL'));
  Assert.IsTrue(TTextLibraryNames.Same('/usr/lib/libz.so', 'libz.so'));
end;

procedure TTextLibraryNamesTests.NameWithoutExtensionMatchesAnyExtension;
begin
  Assert.IsTrue(TTextLibraryNames.Same('sqlite3', 'Sqlite3.dll'));
  Assert.IsTrue(TTextLibraryNames.Same('sqlite3.dll', 'sqlite3'));
end;

procedure TTextLibraryNamesTests.VersionSuffixMatchesPlainName;
begin
  Assert.IsTrue(TTextLibraryNames.Same('libfoo.so.1', 'libfoo.so'));
  Assert.IsTrue(TTextLibraryNames.Same('libfoo.so', 'libfoo.so.1.2'));
end;

procedure TTextLibraryNamesTests.OtherFilesDiffer;
begin
  Assert.IsFalse(TTextLibraryNames.Same('sqlite3.dll', 'sqlite3.so'));
  Assert.IsFalse(TTextLibraryNames.Same('libpq.dll', 'libmysql.dll'));
  Assert.IsFalse(TTextLibraryNames.Same('sqlite', 'sqlite3.dll'));
end;

end.
