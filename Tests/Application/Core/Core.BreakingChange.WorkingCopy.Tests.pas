/// <summary>Tests von Core.BreakingChange.WorkingCopy: Ausgangsstand mit einer Auswahl der lokalen Änderungen.
/// </summary>
/// <remarks>
/// Repository und Arbeitskopie liegen im Temp-Ordner, git ist nachgestellt (TFakeWorktreeGit).</remarks>
unit Core.BreakingChange.WorkingCopy.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.FakeWorktreeGit,
  Core.BreakingChange.WorkingCopy;

type
  /// <summary>Tests der Klasse TBreakingChangeWorkingCopy.</summary>
  [TestFixture]
  TBreakingChangeWorkingCopyTests = class
  private
    /// <summary>Repository mit nachgestelltem git.</summary>
    FGit: TFakeWorktreeGit;
    /// <summary>Die geprüfte Arbeitskopie.</summary>
    FCopy: TBreakingChangeWorkingCopy;
    /// <summary>Legt die Arbeitskopie an und liest die Änderungen.</summary>
    procedure Load;
    /// <summary>Vergisst die Änderungen aus Setup.</summary>
    procedure StartOver;
  public
    /// <summary>A.pas mit zwei geänderten Zeilen, Neu.pas neu, Alt.pas gelöscht.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Arbeitskopie frei und räumt den Ordner weg.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Geänderte, gelöschte und neue Dateien mit ihren Blöcken; erzeugte Dateien und gleiche nicht.
    /// </summary>
    [Test]
    procedure LoadsChangedDeletedAndNewFiles;
    /// <summary>Nach dem Laden steht der Ausgangsstand da; mit allen Blöcken steht der jetzige Stand Byte für Byte
    /// da, ohne Blöcke wieder der Ausgangsstand.</summary>
    [Test]
    procedure AppliesAllAndNothing;
    /// <summary>Nur ein Block von zweien: Mischung mit Kodierung und Zeilenenden der neuen Fassung.</summary>
    [Test]
    procedure MixesBlocksInNewEncoding;
    /// <summary>Der Block mit dem Format entscheidet allein über BOM und Zeilenenden, auch bei einem
    /// Formular.</summary>
    [Test]
    procedure FormatBlockDecidesEncoding;
    /// <summary>Eine Datei mit gleicher Auswahl wird nicht noch einmal geschrieben.</summary>
    [Test]
    procedure WritesOnlyChangedSelections;
    /// <summary>Umlaute vorher in Windows-1252, jetzt reines ASCII: Die Mischung bleibt in Windows-1252.</summary>
    [Test]
    procedure MixKeepsOldEncodingForAscii;
    /// <summary>Lässt sich eine geänderte Datei nicht lesen, scheitert das Laden mit ihrem Namen.</summary>
    [Test]
    procedure LockedFileFails;
    /// <summary>Nur andere Zeilenenden: ein Block für die ganze Datei.</summary>
    [Test]
    procedure LineEndingsAreOneBlock;
    /// <summary>Binärdateien und binäre Formulare sind ein Block und bleiben Byte für Byte erhalten.</summary>
    [Test]
    procedure BinaryFilesAreOneBlock;
    /// <summary>Der Benutzer ändert weiter: Es zählt der Stand beim Laden, seine Datei bleibt unberührt.</summary>
    [Test]
    procedure KeepsSnapshotAndUserFiles;
    /// <summary>Scheitert git, nennt AError den Grund.</summary>
    [Test]
    [TestCase('Worktree', 'worktree add')]
    [TestCase('Diff', 'diff')]
    [TestCase('Neue', 'ls-files')]
    procedure GitErrorFails(const ACall: string);
    /// <summary>Die Freigabe entfernt die Arbeitskopie.</summary>
    [Test]
    procedure FreeRemovesCopy;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils;

const
  /// <summary>Datei mit zwei geänderten Zeilen.</summary>
  cUnitPath = 'Quelle/A.pas';
  /// <summary>Ausgangsstand von cUnitPath.</summary>
  cOld = 'unit A;'#10'a := 1;'#10'x'#10'x'#10'x'#10'b := 2;'#10'end.'#10;
  /// <summary>Jetziger Stand von cUnitPath, mit anderen Zeilenenden.</summary>
  cNew = 'unit A;'#13#10'a := 10;'#13#10'x'#13#10'x'#13#10'x'#13#10'b := 20; // ä'#13#10'end.'#13#10;
  /// <summary>Text für eine fehlende Datei.</summary>
  cMissing = TFakeWorktreeGit.cMissing;

procedure TBreakingChangeWorkingCopyTests.StartOver;
begin
  FreeAndNil(FCopy);
  FreeAndNil(FGit);
  FGit := TFakeWorktreeGit.Create;
  FCopy := TBreakingChangeWorkingCopy.Create(FGit.Git(), FGit.Repo, FGit.Worktree);
end;

procedure TBreakingChangeWorkingCopyTests.Setup;
begin
  StartOver;
  FGit.Remove('Alt.pas', 'unit Alt;'#10'end.'#10);
  FGit.Change(cUnitPath, cOld, #$FEFF + cNew);
  FGit.AddNew('Neu.pas', TEncoding.UTF8.GetBytes('unit Neu;'#10'end.'#10));
end;

procedure TBreakingChangeWorkingCopyTests.TearDown;
begin
  FreeAndNil(FCopy);
  FreeAndNil(FGit);
end;

procedure TBreakingChangeWorkingCopyTests.Load;
var
  mError: string;
begin
  Assert.IsTrue(FCopy.Load('HEAD', mError), mError);
end;

procedure TBreakingChangeWorkingCopyTests.LoadsChangedDeletedAndNewFiles;
begin
  FGit.Change('Gleich.pas', 'unit Gleich;', 'unit Gleich;');
  FGit.AddNew('Alt.dcu', [1, 2, 3]);
  Load;
  Assert.AreEqual(3, Integer(Length(FCopy.Files)));
  Assert.AreEqual('Alt.pas', FCopy.Files[0].Path);
  Assert.AreEqual(0, Integer(Length(FCopy.Files[0].NewLines)));
  Assert.AreEqual(cUnitPath, FCopy.Files[1].Path);
  Assert.AreEqual('Neu.pas', FCopy.Files[2].Path);
  Assert.AreEqual(0, Integer(Length(FCopy.Files[2].OldLines)));
  Assert.AreEqual(5, Integer(Length(FCopy.Blocks)));
  Assert.IsTrue(FCopy.Blocks[3].IsFormat);
end;

procedure TBreakingChangeWorkingCopyTests.AppliesAllAndNothing;
begin
  Load;
  Assert.AreEqual(cOld, FGit.Copied(cUnitPath));
  FCopy.Apply([True, True, True, True, True]);
  Assert.AreEqual(#$FEFF + cNew, FGit.Copied(cUnitPath));
  Assert.AreEqual(cMissing, FGit.Copied('Alt.pas'));
  Assert.AreEqual('unit Neu;'#10'end.'#10, FGit.Copied('Neu.pas'));
  FCopy.Apply([False, False, False, False, False]);
  Assert.AreEqual(cOld, FGit.Copied(cUnitPath));
  Assert.AreEqual('unit Alt;'#10'end.'#10, FGit.Copied('Alt.pas'));
  Assert.AreEqual(cMissing, FGit.Copied('Neu.pas'));
end;

procedure TBreakingChangeWorkingCopyTests.MixesBlocksInNewEncoding;
begin
  Load;
  FCopy.Apply([False, False, True, True, False]);
  Assert.AreEqual(#$FEFF'unit A;'#13#10'a := 1;'#13#10'x'#13#10'x'#13#10'x'#13#10'b := 20; // ä'#13#10'end.'#13#10,
    FGit.Copied(cUnitPath));
  Assert.AreEqual(cMissing, FGit.Copied('Neu.pas'));
end;

procedure TBreakingChangeWorkingCopyTests.FormatBlockDecidesEncoding;
const
  /// <summary>Formular im Ausgangsstand.</summary>
  cForm = 'object Main: TMain'#10'  Tag = 1'#10'end'#10;
var
  mText: string;
begin
  StartOver;
  FGit.Change(cUnitPath, cOld, #$FEFF + cNew);
  mText := cForm;
  mText := mText.Replace('1', '2').Replace(#10, #13#10);
  FGit.Change('Main.dfm', cForm, mText);
  Load;
  Assert.AreEqual(5, Integer(Length(FCopy.Blocks)));
  FCopy.Apply([True, True, False, True, False]);
  mText := cNew;
  Assert.AreEqual(mText.Replace(#13, ''), FGit.Copied(cUnitPath));
  Assert.AreEqual('object Main: TMain'#10'  Tag = 2'#10'end'#10, FGit.Copied('Main.dfm'));
  FCopy.Apply([False, False, True, False, True]);
  mText := cOld;
  Assert.AreEqual(#$FEFF + mText.Replace(#10, #13#10), FGit.Copied(cUnitPath));
  Assert.AreEqual('object Main: TMain'#13#10'  Tag = 1'#13#10'end'#13#10, FGit.Copied('Main.dfm'));
end;

procedure TBreakingChangeWorkingCopyTests.WritesOnlyChangedSelections;
begin
  Load;
  FCopy.Apply([False, False, True, True, False]);
  TFile.WriteAllText(FGit.CopyName(cUnitPath), 'Marke');
  FCopy.Apply([True, False, True, True, True]);
  Assert.AreEqual('Marke', FGit.Copied(cUnitPath));
  FCopy.Apply([True, True, True, True, True]);
  Assert.AreEqual(#$FEFF + cNew, FGit.Copied(cUnitPath));
end;

procedure TBreakingChangeWorkingCopyTests.MixKeepsOldEncodingForAscii;
const
  /// <summary>Erste Zeile bis zum Umlaut.</summary>
  cOldLine = 'a := 1; // ';
var
  mOld: TBytes;
  mBytes: TBytes;
begin
  mOld := TEncoding.ANSI.GetBytes(cOldLine) + [$E4, 13, 10] + TEncoding.ANSI.GetBytes('x'#13#10'x'#13#10'b := 2;'#13#10);
  StartOver;
  FGit.ChangeBytes(cUnitPath, mOld, TEncoding.ANSI.GetBytes('a := 1;'#13#10'x'#13#10'x'#13#10'b := 3;'#13#10));
  Load;
  Assert.AreEqual(2, Integer(Length(FCopy.Blocks)));
  FCopy.Apply([False, True]);
  mBytes := TFile.ReadAllBytes(FGit.CopyName(cUnitPath));
  Assert.AreEqual($E4, Integer(mBytes[Length(cOldLine)]));
  Assert.AreEqual(Integer(Length(mOld)), Integer(Length(mBytes)));
end;

procedure TBreakingChangeWorkingCopyTests.LockedFileFails;
var
  mLock: TFileStream;
  mError: string;
begin
  mLock := TFileStream.Create(TPath.Combine(FGit.Repo, cUnitPath), fmOpenReadWrite or fmShareExclusive);
  try
    Assert.IsFalse(FCopy.Load('HEAD', mError));
  finally
    mLock.Free;
  end;
  Assert.Contains(mError, cUnitPath);
end;

procedure TBreakingChangeWorkingCopyTests.LineEndingsAreOneBlock;
var
  mText: string;
begin
  StartOver;
  mText := cOld;
  mText := mText.Replace(#10, #13#10);
  FGit.Change(cUnitPath, cOld, mText);
  Load;
  Assert.AreEqual(1, Integer(Length(FCopy.Blocks)));
  Assert.IsTrue(FCopy.Blocks[0].IsFormat);
  FCopy.Apply([True]);
  Assert.AreEqual(mText, FGit.Copied(cUnitPath));
end;

procedure TBreakingChangeWorkingCopyTests.BinaryFilesAreOneBlock;
var
  mForm: TBytes;
begin
  mForm := TEncoding.ANSI.GetBytes('TPF0') + [0, 7, 200, 255];
  StartOver;
  FGit.Remove('Bild.res', 'alt');
  FGit.Remove('Main.dfm', 'object Main: TMain'#10'end'#10);
  FGit.Write('Bild.res', [0, 1, 2, 255]);
  FGit.Write('Main.dfm', mForm);
  Load;
  Assert.AreEqual(2, Integer(Length(FCopy.Blocks)));
  FCopy.Apply([True, True]);
  Assert.AreEqual(4, Integer(Length(TFile.ReadAllBytes(FGit.CopyName('Bild.res')))));
  Assert.AreEqual(Integer(Length(mForm)), Integer(Length(TFile.ReadAllBytes(FGit.CopyName('Main.dfm')))));
  FCopy.Apply([False, True]);
  Assert.AreEqual('alt', FGit.Copied('Bild.res'));
end;

procedure TBreakingChangeWorkingCopyTests.KeepsSnapshotAndUserFiles;
begin
  Load;
  FGit.Write(cUnitPath, TEncoding.UTF8.GetBytes('weiter'));
  FCopy.Apply([True, True, True, True, True]);
  Assert.AreEqual(#$FEFF + cNew, FGit.Copied(cUnitPath));
  FCopy.Apply([False, False, False, False, False]);
  Assert.AreEqual('weiter', TEncoding.UTF8.GetString(TFile.ReadAllBytes(TPath.Combine(FGit.Repo, cUnitPath))));
  Assert.IsTrue(FileExists(TPath.Combine(FGit.Repo, 'Neu.pas')));
end;

procedure TBreakingChangeWorkingCopyTests.GitErrorFails(const ACall: string);
var
  mError: string;
begin
  FGit.Failing := ACall;
  Assert.IsFalse(FCopy.Load('HEAD', mError));
  Assert.AreEqual('Exit-Code 128: ' + TFakeWorktreeGit.cFailure, mError);
end;

procedure TBreakingChangeWorkingCopyTests.FreeRemovesCopy;
var
  mFolder: string;
begin
  Load;
  mFolder := FCopy.Folder;
  Assert.IsTrue(DirectoryExists(mFolder));
  FreeAndNil(FCopy);
  Assert.IsFalse(DirectoryExists(mFolder));
end;

initialization
  TDUnitX.RegisterTestFixture(TBreakingChangeWorkingCopyTests);

end.
