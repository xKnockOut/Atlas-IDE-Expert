unit Atlas.Common.History.Internals.DiffReader.Tests;

// Tests für den gemeinsamen Leser von Unterschieden (TDiffReader): Dateikopf von git und svn, Namen in
// Anführungszeichen, Abschnitte nach ihren Zeilenzahlen, Binärdateien.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDiffReaderTests = class
  public
    /// <summary>Jede Zeile bekommt ihre Art; „-- x“ und „++ x“ im Abschnitt sind kein Dateikopf.</summary>
    [Test]
    procedure NamesTheKindOfEveryLine;
    /// <summary>Namen mit Vorsatz, ohne Vorsatz, in Anführungszeichen und mit Tabulator.</summary>
    [Test]
    procedure ReadsNames;
    /// <summary>„diff --git“ vergisst die Namen der Datei davor.</summary>
    [Test]
    procedure FileStartForgetsNames;
    /// <summary>Gelöschte Datei: Es gilt der alte Pfad.</summary>
    [Test]
    procedure DeletedFileKeepsOldPath;
    /// <summary>Name aus „Binary files … differ“, auch bei neuen und gelöschten Dateien.</summary>
    [Test]
    procedure ReadsBinaryNames;
    /// <summary>Zeilen des neuen Stands zu hinzugefügten, entfernten und unveränderten Zeilen.</summary>
    [Test]
    procedure CountsLinesOfTheNewState;
    /// <summary>Fremde Zeilen beenden einen zu kurzen Abschnitt, „\ No newline“ nicht.</summary>
    [Test]
    procedure ShortHunkEndsAtForeignLine;
    /// <summary>Zeilenangaben mit und ohne Anzahl; andere Zeilen sind kein Abschnitt.</summary>
    [Test]
    procedure ParsesHunkHeader;
    /// <summary>Ein Name in der Codepage des Systems (kein gültiges UTF-8) wird als ANSI gelesen statt
    /// abzubrechen.</summary>
    [Test]
    procedure UnquoteReadsAnsiNames;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.History.Internals.DiffReader;

const
  /// <summary>Ein Buchstabe je Art.</summary>
  cKinds: array[TDiffLineKind] of string = ('.', 'F', 'o', 'n', 'B', '@', '+', '-', ' ');

/// <summary>Arten der Zeilen ALines als ein Buchstabe je Zeile.</summary>
function KindsOf(const ALines: TArray<string>): string;
var
  mReader: TDiffReader;
  mLine: string;
begin
  Result := '';
  mReader := Default(TDiffReader);
  for mLine in ALines do
  begin
    Result := Result + cKinds[mReader.Read(mLine)];
  end;
end;

/// <summary>Leser nach den Zeilen ALines.</summary>
function ReaderAfter(const ALines: TArray<string>): TDiffReader;
var
  mLine: string;
begin
  Result := Default(TDiffReader);
  for mLine in ALines do
  begin
    Result.Read(mLine);
  end;
end;

{ TDiffReaderTests }

procedure TDiffReaderTests.NamesTheKindOfEveryLine;
begin
  Assert.AreEqual('F.on@-+@ +.F.B', KindsOf(['diff --git a/A.sql b/A.sql', 'index 1..2 100644', '--- a/A.sql',
    '+++ b/A.sql', '@@ -1 +1 @@', '--- alt', '+++ neu', '@@ -7,1 +7,2 @@ procedure X;', ' a', '+b',
    '\ No newline at end of file', 'diff --git a/B.dcu b/B.dcu', 'index 1..2 100644',
    'Binary files a/B.dcu and b/B.dcu differ']));
  Assert.AreEqual('..on@ -+..', KindsOf(['Index: A.pas', StringOfChar('=', 67), '--- A.pas'#9'(revision 1)',
    '+++ A.pas'#9'(working copy)', '@@ -1,2 +1,2 @@', ' a', '-b', '+c', '', 'Property changes on: A.pas']));
end;

procedure TDiffReaderTests.ReadsNames;
var
  mReader: TDiffReader;
begin
  mReader := ReaderAfter(['--- a/Alt.pas', '+++ b/Meine Units/Neu.pas'#9]);
  Assert.AreEqual('a/Alt.pas', mReader.OldName);
  Assert.AreEqual('Alt.pas', mReader.OldPath);
  Assert.AreEqual('b/Meine Units/Neu.pas', mReader.NewName);
  Assert.AreEqual('Meine Units/Neu.pas', mReader.NewPath);
  Assert.AreEqual('Meine Units/Neu.pas', mReader.Path);
  Assert.AreEqual('Src/'#$00FC'.pas', ReaderAfter(['+++ "b/Src/\303\274.pas"']).NewPath);
  Assert.AreEqual('', ReaderAfter(['--- ', '+++ ']).Path, 'Kopf ohne Namen');
  // svn schreibt keinen Vorsatz.
  mReader := ReaderAfter(['+++ Src/A.pas'#9'(working copy)']);
  Assert.AreEqual('Src/A.pas', mReader.NewName);
  Assert.AreEqual('', mReader.NewPath);
end;

procedure TDiffReaderTests.FileStartForgetsNames;
var
  mReader: TDiffReader;
begin
  mReader := ReaderAfter(['diff --git a/A.pas b/A.pas', '--- a/A.pas', '+++ b/A.pas', 'diff --git a/X b/X']);
  Assert.AreEqual('', mReader.Path);
  Assert.AreEqual('', mReader.OldName);
end;

procedure TDiffReaderTests.DeletedFileKeepsOldPath;
var
  mReader: TDiffReader;
begin
  mReader := ReaderAfter(['diff --git a/Weg.pas b/Weg.pas', '--- a/Weg.pas', '+++ /dev/null']);
  Assert.AreEqual('', mReader.NewPath);
  Assert.AreEqual('Weg.pas', mReader.Path);
end;

procedure TDiffReaderTests.ReadsBinaryNames;
begin
  Assert.AreEqual('Neu.dcu', ReaderAfter(['Binary files a/Alt.dcu and b/Neu.dcu differ']).Path);
  Assert.AreEqual('Neu.dcu', ReaderAfter(['Binary files /dev/null and b/Neu.dcu differ']).Path);
  Assert.AreEqual('Alt.dcu', ReaderAfter(['Binary files a/Alt.dcu and /dev/null differ']).Path);
  Assert.AreEqual(#$00FC'.dcu', ReaderAfter(['Binary files "a/\303\274.dcu" and "b/\303\274.dcu" differ']).Path);
  Assert.AreEqual('.', KindsOf(['Binary files gibt es hier nicht']));
end;

procedure TDiffReaderTests.CountsLinesOfTheNewState;
var
  mReader: TDiffReader;
begin
  mReader := ReaderAfter(['@@ -10,3 +12,3 @@', ' a']);
  Assert.AreEqual(11, mReader.NewLine);
  mReader.Read('-b');
  Assert.AreEqual(12, mReader.NewLine);
  mReader.Read('+c');
  Assert.AreEqual(12, mReader.NewLine);
  mReader.Read(' d');
  Assert.AreEqual(13, mReader.NewLine);
  // Nichts im neuen Stand: Die entfernte Zeile stand hinter Zeile 7, also vor der 0-basierten Zeile 7.
  Assert.AreEqual(7, ReaderAfter(['@@ -8 +7,0 @@', '-weg']).NewLine);
end;

procedure TDiffReaderTests.ShortHunkEndsAtForeignLine;
begin
  Assert.AreEqual('@+Fon', KindsOf(['@@ -1,3 +1,3 @@', '+a', 'diff --git a/B b/B', '--- a/B', '+++ b/B']));
  Assert.AreEqual('@-.+n', KindsOf(['@@ -1 +1 @@', '-a', '\ No newline at end of file', '+b', '+++ b/B']));
  // Eine Zeile mehr, als der Kopf nennt.
  Assert.AreEqual('@+.', KindsOf(['@@ -1,0 +1 @@', '+a', '-b']));
  Assert.AreEqual('@+.', KindsOf(['@@ -1,2 +1 @@', '+a', '+b']));
end;

procedure TDiffReaderTests.ParsesHunkHeader;
var
  mHunk: TDiffHunk;
begin
  Assert.IsTrue(TDiffHunk.TryParse('@@ -3,0 +4,2 @@ procedure X; // @@', mHunk));
  Assert.AreEqual(3, mHunk.OldStart);
  Assert.AreEqual(0, mHunk.OldCount);
  Assert.AreEqual(4, mHunk.NewStart);
  Assert.AreEqual(2, mHunk.NewCount);
  Assert.IsTrue(TDiffHunk.TryParse('@@ -10 +12 @@', mHunk));
  Assert.AreEqual(1, mHunk.OldCount);
  Assert.AreEqual(1, mHunk.NewCount);
  Assert.IsFalse(TDiffHunk.TryParse('@@@ -1,2 -1,2 +1,3 @@@', mHunk));
  Assert.IsFalse(TDiffHunk.TryParse('@@ -x +1 @@', mHunk));
  Assert.IsFalse(TDiffHunk.TryParse('@@ -1 +1', mHunk));
  Assert.IsFalse(TDiffHunk.TryParse('', mHunk));
end;

procedure TDiffReaderTests.UnquoteReadsAnsiNames;
var
  mExpected: string;
begin
  // $FC ist „ü“ in Windows-1252 und allein kein gültiges UTF-8.
  mExpected := TEncoding.ANSI.GetString(TBytes.Create($41, $FC, $2E, $70, $61, $73));
  Assert.AreEqual(mExpected, TDiffReader.UnquotePath('"A\374.pas"'));
  Assert.AreEqual('ü.pas', TDiffReader.UnquotePath('"\303\274.pas"'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDiffReaderTests);

end.
