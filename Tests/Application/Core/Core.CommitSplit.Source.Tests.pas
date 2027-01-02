unit Core.CommitSplit.Source.Tests;

// Tests des Ladens für die Aufteilung in Commits (#2589) mit echtem git und svn: ausgewählter und übriger Teil
// derselben Datei, neue, gelöschte, binäre und nur in den Zeilenenden geänderte Dateien, Kennung, ungelöster Konflikt,
// SVN. Fehlt git bzw. svn, enden die Tests damit ohne Prüfung.

interface

uses
  DUnitX.TestFramework,
  Core.CommitSplit.Source;

type
  [TestFixture]
  TCommitSplitSourceTests = class
  private
    FFolder: string;
    /// <summary>Ablage des Tests mit svn neben dem Testordner.</summary>
    FRepository: string;
    procedure WriteFile(const AName, AText: string);
    /// <summary>git-Repository mit Kasse.pas (fünf Zeilen), Alt.pas und Bild.bin; False ohne git.</summary>
    function CommitFiles: Boolean;
    /// <summary>git im Testordner; nach CommitFiles.</summary>
    procedure Git(const AArguments: TArray<string>);
    /// <summary>Geladener Stand des Testordners.</summary>
    function Load: TCommitSplitState;
    /// <summary>Index der Datei AName in AState ab AFrom; -1 ohne.</summary>
    function FileIn(const AState: TCommitSplitState; const AName: string; AFrom: Integer): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Eine Datei teils im Index: zuerst HEAD gegen Index, dann Index gegen Platte.</summary>
    [Test]
    procedure StagedAndRestOfSameFile;
    [Test]
    procedure NewDeletedAndBinaryFiles;
    [Test]
    procedure OnlyLineEndsIsWholeBlock;
    /// <summary>UTF-16 und Zeilen, die nur mit CR enden, lassen sich nicht zeilenweise auf Commits verteilen.</summary>
    [Test]
    procedure FilesWithoutByteLinesAreWhole;
    /// <summary>Wechselt die Kodierung, passen die Blöcke nicht zu den Bytes: Die Datei zählt als Ganzes.</summary>
    [Test]
    procedure ChangedEncodingIsWhole;
    /// <summary>Kennung je Datei: die der Bytes auf der Platte, im Index keine.</summary>
    [Test]
    procedure FilesCarryStampOfDisk;
    /// <summary>Geänderte Dateien in einem Submodul kommen in keinen Commit des äußeren Repositorys.</summary>
    [Test]
    procedure DirtySubmoduleIsLeftOut;
    [Test]
    procedure RenamedInIndexKeepsOldPath;
    [Test]
    procedure StampFollowsContent;
    [Test]
    procedure ConflictIsRejected;
    /// <summary>Ordner mit eigenem Repository gehört nicht dazu.</summary>
    [Test]
    procedure NestedRepositoryIsLeftOut;
    [Test]
    procedure SvnComparesWithBase;
    /// <summary>Nur andere Zeilenenden mit core.autocrlf: git überträgt nichts, obwohl git status die Datei nennt.
    /// </summary>
    [Test]
    procedure LineEndingOnlyChangeIsLeftOut;
    /// <summary>Eine vorgemerkte (git add -N) und wieder gelöschte Datei fehlt.</summary>
    [Test]
    procedure VanishedIntentToAddIsLeftOut;
    /// <summary>Eine Datei, die sich nicht öffnen lässt, steht mit Namen in der Meldung.</summary>
    [Test]
    procedure UnreadableFileIsNamed;
    /// <summary>Eine Datei über cMaxTextBytes zählt als Ganzes.</summary>
    [Test]
    procedure LargeFileIsWhole;
    /// <summary>Beim Lesen hört der Aufrufer von jeder Datei, ausgewählte und übrige Teile zusammengezählt.</summary>
    [Test]
    procedure ReadingReportsEveryFile;
    /// <summary>Eine Ausnahme des Aufrufers beendet das Lesen vor der nächsten Datei.</summary>
    [Test]
    procedure ReadingStopsBetweenFiles;
    /// <summary>Unter SVN stehen Ordner nicht als eigene Datei da, ihre Dateien schon.</summary>
    [Test]
    procedure SvnFoldersAreLeftOut;
    /// <summary>Konflikt nach svn update: abgelehnt wie bei git.</summary>
    [Test]
    procedure SvnConflictIsRejected;
    /// <summary>Viele Dateien, teils im Index, kommen mit wenigen Aufrufen von git und ihren richtigen Ständen.
    /// </summary>
    [Test]
    procedure ManyFilesNeedFewCalls;
    /// <summary>Scheitert git beim Lesen der Stände, gibt es einen Fehler statt lauter neuer Dateien.</summary>
    [Test]
    procedure FailedReadIsReported;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Tests.VcsTools,
  Atlas.Common.CommitMessage.Progress,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.VersionControl.Repository.CommitSplit,
  Atlas.VersionControl.Repository.Contract,
  Core.CommitMessage,
  Core.VersionControl.TestSupport,
  Core.VersionControlChanges,
  Shell.Composition.Platform,
  Atlas.VersionControl.Repository.TestSupport;

const
  cUnit = 'unit Kasse;'#10'// eins'#10'// zwei'#10'// drei'#10'end.'#10;

{ TCommitSplitSourceTests }

procedure TCommitSplitSourceTests.WriteFile(const AName, AText: string);
begin
  TFile.WriteAllBytes(TPath.Combine(FFolder, AName), TEncoding.UTF8.GetBytes(AText));
end;

procedure TCommitSplitSourceTests.Git(const AArguments: TArray<string>);
begin
  Exec(TShellPlatformAdapters.CreateVcsRunner(True, nil), TVcsChanges.ToolFor(TAtlasVcsKind.Git, ''), AArguments,
    FFolder);
end;

function TCommitSplitSourceTests.CommitFiles: Boolean;
var
  mGit: string;
begin
  mGit := TNeededVcsTools.Git('Core.CommitSplit.Source.Tests');
  Result := mGit <> '';
  if not Result then
  begin
    Exit;
  end;
  InitGit(TShellPlatformAdapters.CreateVcsRunner(True, nil), mGit, FFolder, 'Atlas Test');
  WriteFile('Kasse.pas', cUnit);
  WriteFile('Alt.pas', 'unit Alt;'#10'end.'#10);
  WriteFile('Bild.bin', 'a'#0'b');
  Git(['add', '-A']);
  Git(['commit', '-q', '-m', 'Start']);
end;

function TCommitSplitSourceTests.Load: TCommitSplitState;
begin
  Result := TCoreCommitMessage.LoadSplit(TShellPlatformAdapters.VcsAccess(nil), TServerSettings.Default, FFolder);
end;

function TCommitSplitSourceTests.FileIn(const AState: TCommitSplitState; const AName: string;
  AFrom: Integer): Integer;
var
  mFile: Integer;
begin
  for mFile := AFrom to High(AState.Input.Files) do
  begin
    if SameText(ExtractFileName(AState.Input.Files[mFile].Path), AName) then
    begin
      Exit(mFile);
    end;
  end;
  Result := -1;
end;

procedure TCommitSplitSourceTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Split-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
  FRepository := FFolder + '-svn';
end;

procedure TCommitSplitSourceTests.TearDown;
begin
  RemoveFolder(FFolder);
  RemoveFolder(FRepository);
  FFolder := '';
  FRepository := '';
end;

procedure TCommitSplitSourceTests.StagedAndRestOfSameFile;
var
  mState: TCommitSplitState;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  WriteFile('Kasse.pas', cUnit.Replace('eins', 'EINS'));
  Git(['add', 'Kasse.pas']);
  WriteFile('Kasse.pas', cUnit.Replace('eins', 'EINS').Replace('drei', 'DREI'));
  mState := Load;
  Assert.IsTrue(mState.Kind = TAtlasVcsKind.Git);
  Assert.AreEqual(1, mState.Input.Staged);
  Assert.AreEqual(2, Integer(Length(mState.Input.Files)));
  Assert.AreEqual(2, Integer(Length(mState.Input.Blocks)));
  Assert.AreEqual('// eins', mState.Input.Files[0].OldLines[1]);
  Assert.AreEqual('// EINS', mState.Input.Files[0].NewLines[1]);
  Assert.AreEqual('// EINS', mState.Input.Files[1].OldLines[1]);
  Assert.AreEqual('// DREI', mState.Input.Files[1].NewLines[3]);
  Assert.AreEqual(3, mState.Input.Blocks[1].NewStart);
end;

procedure TCommitSplitSourceTests.NewDeletedAndBinaryFiles;
var
  mState: TCommitSplitState;
  mFile: Integer;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  WriteFile('Neu.pas', 'unit Neu;'#10'end.'#10);
  WriteFile('Bild.bin', 'a'#0'c');
  TFile.Delete(TPath.Combine(FFolder, 'Alt.pas'));
  mState := Load;
  Assert.AreEqual(0, mState.Input.Staged);
  Assert.AreEqual(3, Integer(Length(mState.Input.Files)));
  Assert.AreEqual(3, Integer(Length(mState.Input.Blocks)));
  mFile := FileIn(mState, 'Neu.pas', 0);
  Assert.AreEqual(0, Integer(Length(mState.Input.Files[mFile].OldLines)));
  Assert.AreEqual(2, Integer(Length(mState.Input.Files[mFile].NewLines)));
  mFile := FileIn(mState, 'Alt.pas', 0);
  Assert.AreEqual(2, Integer(Length(mState.Input.Files[mFile].OldLines)));
  Assert.AreEqual(0, Integer(Length(mState.Input.Files[mFile].NewLines)));
  mFile := FileIn(mState, 'Bild.bin', 0);
  Assert.AreEqual(0, Integer(Length(mState.Input.Files[mFile].OldLines)));
  Assert.AreEqual(0, Integer(Length(mState.Input.Files[mFile].NewLines)));
end;

procedure TCommitSplitSourceTests.OnlyLineEndsIsWholeBlock;
var
  mState: TCommitSplitState;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  WriteFile('Alt.pas', 'unit Alt;'#13#10'end.'#13#10);
  mState := Load;
  Assert.AreEqual(1, Integer(Length(mState.Input.Blocks)));
  Assert.AreEqual(0, mState.Input.Blocks[0].NewCount);
  Assert.AreEqual(2, Integer(Length(mState.Input.Files[0].NewLines)));
end;

procedure TCommitSplitSourceTests.FilesWithoutByteLinesAreWhole;
var
  mState: TCommitSplitState;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  WriteFile('Alt.pas', 'unit Alt;'#13'// neu'#13#10'end.'#10);
  TFile.WriteAllBytes(TPath.Combine(FFolder, 'Breit.pas'), TEncoding.Unicode.GetPreamble +
    TEncoding.Unicode.GetBytes('unit Breit;'#13#10'end.'#13#10));
  mState := Load;
  Assert.AreEqual(2, Integer(Length(mState.Input.Blocks)));
  Assert.AreEqual(0, mState.Input.Blocks[0].NewCount);
  Assert.AreEqual(0, mState.Input.Blocks[1].NewCount);
end;

procedure TCommitSplitSourceTests.ChangedEncodingIsWhole;
const
  /// <summary>„ü“ in Windows-1252, allein kein gültiges UTF-8.</summary>
  cAnsiUmlaut = $FC;
var
  mState: TCommitSplitState;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  TFile.WriteAllBytes(TPath.Combine(FFolder, 'Alt.pas'), TEncoding.UTF8.GetBytes('unit Alt;'#10'// f') +
    TBytes.Create(cAnsiUmlaut) + TEncoding.UTF8.GetBytes('r'#10'end.'#10));
  Git(['commit', '-q', '-a', '-m', 'ANSI']);
  TFile.WriteAllBytes(TPath.Combine(FFolder, 'Alt.pas'), TEncoding.UTF8.GetPreamble +
    TEncoding.UTF8.GetBytes('unit Alt;'#10'// für'#10'// neu'#10'end.'#10));
  mState := Load;
  Assert.AreEqual(1, Integer(Length(mState.Input.Files)));
  Assert.AreEqual(0, Integer(Length(mState.Input.Files[0].NewLines)));
  Assert.AreEqual(1, Integer(Length(mState.Input.Blocks)));
  Assert.AreEqual(0, mState.Input.Blocks[0].NewCount);
end;

procedure TCommitSplitSourceTests.FilesCarryStampOfDisk;
var
  mState: TCommitSplitState;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  WriteFile('Kasse.pas', cUnit.Replace('eins', 'EINS'));
  Git(['add', '-A']);
  WriteFile('Kasse.pas', cUnit.Replace('eins', 'EINER'));
  mState := Load;
  Assert.AreEqual(2, Integer(Length(mState.Input.Stamps)));
  Assert.AreEqual('', mState.Input.Stamps[0]);
  Assert.AreEqual(TAtlasVcsSplitContent.Stamp(TEncoding.UTF8.GetBytes(cUnit.Replace('eins', 'EINER'))),
    mState.Input.Stamps[1]);
end;

procedure TCommitSplitSourceTests.DirtySubmoduleIsLeftOut;
var
  mRunner: IAtlasVcsRunner;
  mGit: string;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mGit := TNeededVcsTools.Git('Core.CommitSplit.Source.Tests');
  ForceDirectories(FRepository);
  InitGit(mRunner, mGit, FRepository, 'Atlas Test');
  TFile.WriteAllText(TPath.Combine(FRepository, 'Teil.pas'), 'unit Teil;'#10);
  Exec(mRunner, mGit, ['add', '-A'], FRepository);
  Exec(mRunner, mGit, ['commit', '-q', '-m', 'Teil'], FRepository);
  Git(['-c', 'protocol.file.allow=always', 'submodule', '--quiet', 'add', FRepository, 'Teil']);
  Git(['commit', '-q', '-m', 'Submodul']);
  WriteFile('Teil/Teil.pas', 'unit Teil;'#10'end.'#10);
  WriteFile('Neu.pas', 'unit Neu;'#10'end.'#10);
  Assert.AreEqual(1, Integer(Length(Load.Input.Files)));
end;

procedure TCommitSplitSourceTests.RenamedInIndexKeepsOldPath;
var
  mState: TCommitSplitState;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  Git(['mv', 'Kasse.pas', 'Laden.pas']);
  WriteFile('Laden.pas', cUnit.Replace('drei', 'DREI'));
  mState := Load;
  Assert.AreEqual(1, mState.Input.Staged);
  Assert.AreEqual('Kasse.pas', ExtractFileName(mState.Input.Files[0].OldPath));
  Assert.AreEqual(5, Integer(Length(mState.Input.Files[0].OldLines)));
  Assert.AreEqual('', mState.Input.Files[1].OldPath);
  Assert.AreEqual('// drei', mState.Input.Files[1].OldLines[3]);
end;

procedure TCommitSplitSourceTests.StampFollowsContent;
var
  mFirst, mSecond: TCommitSplitState;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  WriteFile('Kasse.pas', cUnit.Replace('eins', 'EINS'));
  mFirst := Load;
  mSecond := Load;
  Assert.AreNotEqual('', mFirst.Stamp);
  Assert.AreEqual(mFirst.Stamp, mSecond.Stamp);
  WriteFile('Kasse.pas', cUnit.Replace('eins', 'EINSER'));
  mSecond := Load;
  Assert.AreNotEqual(mFirst.Stamp, mSecond.Stamp);
  // Ausgewählt ist etwas anderes als nur geändert.
  mFirst := mSecond;
  Git(['add', '-A']);
  mSecond := Load;
  Assert.AreNotEqual(mFirst.Stamp, mSecond.Stamp);
end;

procedure TCommitSplitSourceTests.ConflictIsRejected;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  Git(['checkout', '-q', '-b', 'zweig']);
  WriteFile('Kasse.pas', cUnit.Replace('eins', 'A'));
  Git(['commit', '-q', '-a', '-m', 'A']);
  Git(['checkout', '-q', '-']);
  WriteFile('Kasse.pas', cUnit.Replace('eins', 'B'));
  Git(['commit', '-q', '-a', '-m', 'B']);
  Assert.WillRaise(
    procedure
    begin
      Git(['merge', '-q', 'zweig']);
    end);
  Assert.WillRaise(
    procedure
    begin
      Load;
    end, EVcsChanges);
end;

procedure TCommitSplitSourceTests.NestedRepositoryIsLeftOut;
var
  mState: TCommitSplitState;
  mNested: string;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  mNested := TPath.Combine(FFolder, 'Fremd');
  ForceDirectories(mNested);
  InitGit(TShellPlatformAdapters.CreateVcsRunner(True, nil), TVcsChanges.ToolFor(TAtlasVcsKind.Git, ''), mNested,
    'Atlas Test');
  WriteFile('Fremd/Eins.pas', 'unit Eins;'#10'end.'#10);
  WriteFile('Neu.pas', 'unit Neu;'#10'end.'#10);
  mState := Load;
  Assert.AreEqual(1, Integer(Length(mState.Input.Files)));
  Assert.AreEqual('Neu.pas', ExtractFileName(mState.Input.Files[0].Path));
end;

procedure TCommitSplitSourceTests.SvnComparesWithBase;
var
  mState: TCommitSplitState;
  mSvn: string;
  mRunner: IAtlasVcsRunner;
  mFile: Integer;
begin
  mSvn := TNeededVcsTools.Svn('Core.CommitSplit.Source.Tests');
  if SvnAdminOf(mSvn) = '' then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  CreateSvnWorkingCopy(mRunner, mSvn, FFolder, FRepository, FFolder);
  WriteFile('Kasse.pas', cUnit);
  Exec(mRunner, mSvn, ['add', '-q', 'Kasse.pas'], FFolder);
  Exec(mRunner, mSvn, ['commit', '-q', '-m', 'Start', '--non-interactive', '--username', 'atlas'], FFolder);
  WriteFile('Kasse.pas', cUnit.Replace('drei', 'DREI'));
  WriteFile('Neu.pas', 'unit Neu;'#10'end.'#10);
  mState := Load;
  Assert.IsTrue(mState.Kind = TAtlasVcsKind.Svn);
  Assert.AreEqual(0, mState.Input.Staged);
  Assert.AreEqual(2, Integer(Length(mState.Input.Files)));
  mFile := FileIn(mState, 'Kasse.pas', 0);
  Assert.AreEqual('// drei', mState.Input.Files[mFile].OldLines[3]);
  Assert.AreEqual('// DREI', mState.Input.Files[mFile].NewLines[3]);
end;

procedure TCommitSplitSourceTests.LineEndingOnlyChangeIsLeftOut;
var
  mState: TCommitSplitState;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  Git(['config', 'core.autocrlf', 'true']);
  WriteFile('Alt.pas', 'unit Alt;'#13#10'end.'#13#10);
  WriteFile('Kasse.pas', cUnit.Replace('eins', 'EINS'));
  mState := Load;
  Assert.AreEqual(1, Integer(Length(mState.Input.Files)));
  Assert.AreEqual('Kasse.pas', ExtractFileName(mState.Input.Files[0].Path));
end;

procedure TCommitSplitSourceTests.VanishedIntentToAddIsLeftOut;
var
  mState: TCommitSplitState;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  WriteFile('Weg.pas', 'unit Weg;'#10);
  WriteFile('Da.pas', 'unit Da;'#10);
  Git(['add', '-N', 'Weg.pas', 'Da.pas']);
  TFile.Delete(TPath.Combine(FFolder, 'Weg.pas'));
  mState := Load;
  Assert.AreEqual(1, Integer(Length(mState.Input.Files)));
  Assert.AreEqual('Da.pas', ExtractFileName(mState.Input.Files[0].Path));
end;

procedure TCommitSplitSourceTests.UnreadableFileIsNamed;
var
  mReader: TFileBytesReader;
  mMessage: string;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  WriteFile('Kasse.pas', cUnit.Replace('eins', 'EINS'));
  WriteFile('Gesperrt.mdb', 'x'#10);
  mReader := TFileEncoding.Reader;
  TFileEncoding.Reader :=
    function(const AFileName: string): TBytes
    begin
      if SameText(ExtractFileName(AFileName), 'Gesperrt.mdb') then
      begin
        raise EFOpenError.CreateFmt('gesperrt', []);
      end;
      Result := TFile.ReadAllBytes(AFileName);
    end;
  mMessage := '';
  try
    try
      Load;
    except
      on E: EVcsChanges do
      begin
        mMessage := E.Message;
      end;
    end;
  finally
    TFileEncoding.Reader := mReader;
  end;
  Assert.Contains(mMessage, 'Gesperrt.mdb');
end;

procedure TCommitSplitSourceTests.LargeFileIsWhole;
var
  mFirst, mSecond: TCommitSplitState;
  mText: string;
  mFile: Integer;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  mText := StringOfChar(Char('a'), TCommitSplitSource.cMaxTextBytes) + #10;
  WriteFile('Kasse.pas', cUnit + mText);
  WriteFile('Protokoll.txt', mText);
  mFirst := Load;
  Assert.AreEqual(2, Integer(Length(mFirst.Input.Files)));
  Assert.AreEqual(2, Integer(Length(mFirst.Input.Blocks)));
  for mFile := 0 to High(mFirst.Input.Files) do
  begin
    Assert.AreEqual(0, Integer(Length(mFirst.Input.Files[mFile].OldLines)));
    Assert.AreEqual(0, Integer(Length(mFirst.Input.Files[mFile].NewLines)));
    Assert.AreEqual(0, mFirst.Input.Blocks[mFile].NewCount);
  end;
  mFile := FileIn(mFirst, 'Protokoll.txt', 0);
  Assert.AreEqual(TAtlasVcsSplitContent.Stamp(TEncoding.UTF8.GetBytes(mText)), mFirst.Input.Stamps[mFile]);
  WriteFile('Protokoll.txt', mText.Replace('a'#10, 'b'#10));
  mSecond := Load;
  Assert.AreNotEqual(mFirst.Stamp, mSecond.Stamp);
end;

procedure TCommitSplitSourceTests.SvnFoldersAreLeftOut;
var
  mState: TCommitSplitState;
  mSvn: string;
  mRunner: IAtlasVcsRunner;

  procedure Svn(const AArguments: TArray<string>);
  begin
    Exec(mRunner, mSvn, AArguments, FFolder);
  end;

begin
  mSvn := TNeededVcsTools.Svn('Core.CommitSplit.Source.Tests');
  if SvnAdminOf(mSvn) = '' then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  CreateSvnWorkingCopy(mRunner, mSvn, FFolder, FRepository, FFolder);
  ForceDirectories(TPath.Combine(FFolder, 'weg'));
  ForceDirectories(TPath.Combine(FFolder, 'alt'));
  WriteFile('weg/Weg.pas', cUnit);
  WriteFile('alt/Alt.pas', cUnit);
  Svn(['add', '-q', 'weg', 'alt']);
  Svn(['commit', '-q', '-m', 'Start', '--non-interactive', '--username', 'atlas']);
  Svn(['update', '-q']);
  Svn(['delete', '-q', 'weg']);
  Svn(['move', '-q', 'alt', 'um']);
  WriteFile('um/Alt.pas', cUnit.Replace('eins', 'EINS'));
  ForceDirectories(TPath.Combine(FFolder, 'neu'));
  WriteFile('neu/Neu.pas', cUnit);
  Svn(['add', '-q', 'neu']);
  mState := Load;
  Assert.AreNotEqual(-1, FileIn(mState, 'Weg.pas', 0));
  Assert.AreNotEqual(-1, FileIn(mState, 'Neu.pas', 0));
  Assert.AreNotEqual(-1, FileIn(mState, 'Alt.pas', 0));
  Assert.AreEqual(-1, FileIn(mState, 'weg', 0));
  Assert.AreEqual(-1, FileIn(mState, 'neu', 0));
  Assert.AreEqual(-1, FileIn(mState, 'um', 0));
end;

procedure TCommitSplitSourceTests.ReadingReportsEveryFile;
var
  mHeard: string;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  mHeard := '';
  WriteFile('Kasse.pas', cUnit.Replace('eins', 'EINS'));
  Git(['add', 'Kasse.pas']);
  WriteFile('Kasse.pas', cUnit.Replace('eins', 'EINS').Replace('drei', 'DREI'));
  WriteFile('Neu.pas', cUnit);
  TCoreCommitMessage.LoadSplit(TShellPlatformAdapters.VcsAccess(nil), TServerSettings.Default, FFolder,
    procedure(AStage: TCommitStage; ADone, ATotal: Integer)
    begin
      Assert.AreEqual(Ord(TCommitStage.Reading), Ord(AStage));
      mHeard := mHeard + Format('%d/%d ', [ADone, ATotal]);
    end);
  // Kasse.pas einmal aus dem Index, einmal von der Platte, dazu Neu.pas.
  Assert.AreEqual('0/3 1/3 2/3 ', mHeard);
end;

procedure TCommitSplitSourceTests.ReadingStopsBetweenFiles;
var
  mSteps: Integer;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  mSteps := 0;
  WriteFile('Neu.pas', cUnit);
  WriteFile('Neu2.pas', cUnit);
  WriteFile('Neu3.pas', cUnit);
  Assert.WillRaise(
    procedure
    begin
      TCoreCommitMessage.LoadSplit(TShellPlatformAdapters.VcsAccess(nil), TServerSettings.Default, FFolder,
        procedure(AStage: TCommitStage; ADone, ATotal: Integer)
        begin
          Inc(mSteps);
          if ADone = 1 then
          begin
            raise EAbort.Create('genug');
          end;
        end);
    end, EAbort);
  Assert.AreEqual(2, mSteps);
end;

procedure TCommitSplitSourceTests.SvnConflictIsRejected;
var
  mSvn: string;
  mRunner: IAtlasVcsRunner;
  mCommit: TArray<string>;
begin
  mSvn := TNeededVcsTools.Svn('Core.CommitSplit.Source.Tests');
  if SvnAdminOf(mSvn) = '' then
  begin
    Exit;
  end;
  mCommit := ['commit', '-q', '-m', 'Stand', '--non-interactive', '--username', 'atlas'];
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  CreateSvnWorkingCopy(mRunner, mSvn, FFolder, FRepository, FFolder);
  WriteFile('Kasse.pas', cUnit);
  Exec(mRunner, mSvn, ['add', '-q', 'Kasse.pas'], FFolder);
  Exec(mRunner, mSvn, mCommit, FFolder);
  WriteFile('Kasse.pas', cUnit.Replace('drei', 'fremd'));
  Exec(mRunner, mSvn, mCommit, FFolder);
  Exec(mRunner, mSvn, ['update', '-q', '-r', '2', '--non-interactive'], FFolder);
  WriteFile('Kasse.pas', cUnit.Replace('drei', 'eigen'));
  Exec(mRunner, mSvn, ['update', '-q', '--accept', 'postpone', '--non-interactive'], FFolder);
  Assert.WillRaise(
    procedure
    begin
      Load;
    end, EVcsChanges);
end;

procedure TCommitSplitSourceTests.ManyFilesNeedFewCalls;
const
  cFiles = 60;
  /// <summary>Suche der Arbeitskopie, Status, Index und je Teil zwei Aufrufe; nicht einer je Datei.</summary>
  cMaxCalls = 20;
var
  mAccess: TCoreVcsAccess;
  mRunner: TVcsCountingRunner;
  mState: TCommitSplitState;
  mFile: Integer;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  for mFile := 0 to cFiles - 1 do
  begin
    WriteFile(Format('Unit%d.pas', [mFile]), Format('unit Unit%d;'#10'// alt'#10'end.'#10, [mFile]));
  end;
  Git(['add', '-A']);
  Git(['commit', '-q', '-m', 'Units']);
  for mFile := 0 to cFiles - 1 do
  begin
    WriteFile(Format('Unit%d.pas', [mFile]), Format('unit Unit%d;'#10'// neu'#10'end.'#10, [mFile]));
  end;
  Git(['add', 'Unit0.pas', 'Unit1.pas', 'Unit2.pas']);
  mAccess := TShellPlatformAdapters.VcsAccess(nil);
  mRunner := TVcsCountingRunner.Create(mAccess.Runner);
  mAccess.Runner := mRunner;
  mState := TCoreCommitMessage.LoadSplit(mAccess, TServerSettings.Default, FFolder);
  Assert.AreEqual(3, mState.Input.Staged);
  Assert.AreEqual(cFiles, Integer(Length(mState.Input.Files)));
  Assert.IsTrue(mRunner.Calls <= cMaxCalls, mRunner.Calls.ToString);
  for mFile := 0 to High(mState.Input.Files) do
  begin
    Assert.AreEqual('unit ' + ChangeFileExt(ExtractFileName(mState.Input.Files[mFile].Path), '') + ';',
      mState.Input.Files[mFile].OldLines[0]);
    Assert.AreEqual('// alt', mState.Input.Files[mFile].OldLines[1]);
    Assert.AreEqual('// neu', mState.Input.Files[mFile].NewLines[1]);
  end;
end;

procedure TCommitSplitSourceTests.FailedReadIsReported;
var
  mAccess: TCoreVcsAccess;
  mRunner: TVcsCountingRunner;
begin
  if not CommitFiles then
  begin
    Exit;
  end;
  WriteFile('Kasse.pas', cUnit.Replace('eins', 'EINS'));
  mAccess := TShellPlatformAdapters.VcsAccess(nil);
  mRunner := TVcsCountingRunner.Create(mAccess.Runner);
  mRunner.FailPart := 'cat-file';
  mAccess.Runner := mRunner;
  Assert.WillRaise(
    procedure
    begin
      TCoreCommitMessage.LoadSplit(mAccess, TServerSettings.Default, FFolder);
    end, EVcsChanges);
end;

initialization
  TDUnitX.RegisterTestFixture(TCommitSplitSourceTests);

end.
