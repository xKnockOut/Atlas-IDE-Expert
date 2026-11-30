unit Atlas.Common.Pascal.SourceFiles.Tests;

// Tests von TSourceFileCache: Text, Zeilen und Baum je Datei höchstens einmal gelesen bzw. geparst, Groß- und
// Kleinschreibung des Namens egal, nicht lesbare Dateien ohne Ergebnis.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSourceFileCacheTests = class
  public
    /// <summary>Text, Zeilen und Baum kommen aus einem Lesevorgang, auch bei anderer Schreibweise.</summary>
    [Test]
    procedure ReadsEachFileOnce;
    /// <summary>Nicht lesbare Datei: False, keine Zeilen, kein Baum.</summary>
    [Test]
    procedure UnreadableFileGivesNothing;
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SourceFiles;

const
  cFile = 'C:\P\Probe.pas';
  cText = 'unit Probe;'#10'interface'#10'implementation'#10'end.';

procedure TSourceFileCacheTests.ReadsEachFileOnce;
var
  mReads: Integer;
  mRead: TDocumentReadText;
  mFiles: TSourceFileCache;
  mText: string;
  mTree: TSyntaxTree;
begin
  mReads := 0;
  mRead :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Inc(mReads);
      AText := cText;
      Result := AFileName = cFile;
    end;
  mFiles := TSourceFileCache.Create(mRead);
  try
    Assert.IsTrue(mFiles.Text(cFile, mText));
    Assert.AreEqual(cText, mText);
    Assert.AreEqual(4, Integer(Length(mFiles.Lines('c:\p\probe.pas'))));
    mTree := mFiles.Tree(cFile);
    Assert.IsNotNull(mTree);
    Assert.IsTrue(mTree = mFiles.Tree('C:\P\PROBE.PAS'), 'derselbe Baum');
    Assert.AreEqual(1, mReads);
  finally
    mFiles.Free;
  end;
  mRead := nil;
end;

procedure TSourceFileCacheTests.UnreadableFileGivesNothing;
var
  mFiles: TSourceFileCache;
  mText: string;
begin
  mFiles := TSourceFileCache.Create(nil);
  try
    Assert.IsFalse(mFiles.Text(cFile, mText));
    Assert.AreEqual(0, Integer(Length(mFiles.Lines(cFile))));
    Assert.IsNull(mFiles.Tree(cFile));
  finally
    mFiles.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSourceFileCacheTests);

end.
