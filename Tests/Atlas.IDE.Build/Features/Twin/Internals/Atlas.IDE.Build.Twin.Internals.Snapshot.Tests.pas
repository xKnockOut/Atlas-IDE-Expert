unit Atlas.IDE.Build.Twin.Internals.Snapshot.Tests;

// Tests der Vorbereitung des Bau-Zwillings (#2303): Kopie auf echten Dateien im Temp-Ordner, Versionsverwaltung mit
// gefälschtem Prozess, einmal mit echtem git; fehlt es, endet der Test damit ohne Prüfung.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Internals.Snapshot;

type
  /// <summary>git, das auf status eine eigene und sonst immer dieselbe Antwort gibt.</summary>
  TIgnoredRunner = class(TInterfacedObject, IAtlasVcsRunner)
  private
    FOutput: string;
    FStatus: string;
    FExitCode: Integer;
  public
    /// <summary>Antwort AStatus auf status, AOutput auf jeden anderen Aufruf, beides mit AExitCode.</summary>
    constructor Create(const AOutput, AStatus: string; AExitCode: Integer);
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinPreparationTests = class
  private
    FBase: string;
    FRequest: TAtlasTwinSnapshotRequest;
    FSavedLanguage: TAtlasLanguage;
    /// <summary>Antwort von git status.</summary>
    FStatus: string;
    /// <summary>Voller Pfad von ARelative (mit "/") in der Arbeitskopie.</summary>
    function PathOf(const ARelative: string): string;
    /// <summary>Schreibt AText nach ARelative in der Arbeitskopie.</summary>
    procedure Put(const ARelative, AText: string);
    /// <summary>Der Ordner gehört zu einer Arbeitskopie von Git, die AIgnored ignoriert (getrennt durch #0).</summary>
    procedure UseGit(const AIgnored: string; AExitCode: Integer = 0);
    /// <summary>Ungespeicherter Text AText der Datei ARelative.</summary>
    procedure AddBuffer(const ARelative, AText: string);
    /// <summary>Bereitet einen Lauf vor, der sofort wieder endet: Der nächste bekommt die Kopie.</summary>
    function PrepareRun: TAtlasTwinPrepared;
    /// <summary>Gibt es ARelative (mit "/") in der Kopie von APrepared?</summary>
    class function InCopy(const APrepared: TAtlasTwinPrepared; const ARelative: string): Boolean; static;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CopiesTheWholeWorkingCopy;
    [Test]
    procedure WithoutVersionControlCopiesTheProjectFolder;
    [Test]
    procedure IgnoredProjectFolderCountsAsUnversioned;
    [Test]
    procedure IgnoredPathsOfTheWorkingCopyDoNotCountInTheProjectFolder;
    [Test]
    procedure FailedIgnoreListStillLeavesOutOutputs;
    [Test]
    procedure MissingProjectDoesNotStart;
    [Test]
    procedure NoteNamesWhatIsMissingInTheCopy;
    [Test]
    procedure NoteCountsFilesAndBuffers;
    [Test]
    procedure OutsidePathBuildsTheOriginal;
    [Test]
    procedure CopyErrorDoesNotStart;
    [Test]
    procedure CancelledRunHasNoProject;
    [Test]
    procedure NamesRevisionAndChangedFiles;
    [Test]
    procedure SavedStateCountsNoBuffers;
    /// <summary>Von einer Datei außerhalb des kopierten Ordners wird der gespeicherte Stand gebaut.</summary>
    [Test]
    procedure BufferOutsideTheRootIsNamedNotCounted;
    [Test]
    procedure WithoutAnswerTheRevisionIsUnknown;
    /// <summary>Zwei IDEs mit derselben Arbeitskopie: Der zweite Lauf ändert die Kopie nicht.</summary>
    [Test]
    procedure CopyInUseIsLeftAlone;
    [Test]
    procedure FailedCopyIsNotLocked;
    [Test]
    procedure BuildingTheOriginalNeedsNoLock;
    /// <summary>git fasst einen Ordner zusammen, in dem nur einzeln ignorierte Dateien liegen.</summary>
    [Test]
    procedure FolderWithOnlyIgnoredCompilerFilesIsCopied;
    [Test]
    procedure RealGitTellsIgnoredFoldersFromIgnoredFiles;
    /// <summary>Dorthin schreiben Kopie und Arbeitsordner dieselben Dateien.</summary>
    [Test]
    procedure FixedOutputFolderIsNamed;
  end;

implementation

uses
  System.IOUtils,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.IDE.Build.Twin.Contract.Run,
  Atlas.IDE.Build.Twin.Internals.CopyFiles,
  Atlas.Tests.VcsTools,
  Atlas.Tests.Files,
  Core.VersionControl.TestSupport,
  Shell.Composition.Platform;

const
  cHash = 'a7340db1c0de0000000000000000000000000001';

{ TIgnoredRunner }

constructor TIgnoredRunner.Create(const AOutput, AStatus: string; AExitCode: Integer);
begin
  inherited Create;
  FOutput := AOutput;
  FStatus := AStatus;
  FExitCode := AExitCode;
end;

function TIgnoredRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Result := Default(TAtlasVcsRunResult);
  Result.Outcome := TAtlasVcsOutcome.Ok;
  Result.ExitCode := FExitCode;
  Result.Output := TEncoding.UTF8.GetBytes(FOutput);
  // Vor dem Befehl stehen Optionen von git.
  if string.Join(' ', AArguments).Contains(' status ') then
  begin
    Result.Output := TEncoding.UTF8.GetBytes(FStatus);
  end;
end;

{ TAtlasTwinPreparationTests }

procedure TAtlasTwinPreparationTests.SetUp;
begin
  FBase := TPath.Combine(TPath.GetTempPath, 'atlas-twinprep-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  FStatus := '';
  FRequest := Default(TAtlasTwinSnapshotRequest);
  FRequest.Base := TPath.Combine(FBase, 'Kopien');
  FRequest.Project := PathOf('App/App.dproj');
  Put('App/App.dproj', '<DCCReference Include="..\Lib\Lib.pas"/>');
  Put('Lib/Lib.pas', 'unit Lib;');
  UseGit('');
  FSavedLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasTwinPreparationTests.TearDown;
begin
  TAtlasStrings.Language := FSavedLanguage;
  FRequest := Default(TAtlasTwinSnapshotRequest);
  TTestData.DeleteFolder(FBase);
  FBase := '';
  FStatus := '';
end;

function TAtlasTwinPreparationTests.PathOf(const ARelative: string): string;
begin
  Result := TPath.Combine(FBase, 'Arbeit') + PathDelim + ARelative.Replace('/', PathDelim);
end;

procedure TAtlasTwinPreparationTests.Put(const ARelative, AText: string);
begin
  ForceDirectories(ExtractFilePath(PathOf(ARelative)));
  TFile.WriteAllText(PathOf(ARelative), AText);
end;

procedure TAtlasTwinPreparationTests.UseGit(const AIgnored: string; AExitCode: Integer);
var
  mRoot: string;
begin
  mRoot := ExcludeTrailingPathDelimiter(PathOf(''));
  FRequest.Open :=
    function(AFolder: string): IAtlasVersionControl
    begin
      Result := TAtlasGitVersionControl.Create(mRoot, TIgnoredRunner.Create(AIgnored, FStatus, AExitCode),
        'git', 1000);
    end;
end;

procedure TAtlasTwinPreparationTests.AddBuffer(const ARelative, AText: string);
var
  mBuffer: TAtlasTwinBuffer;
begin
  mBuffer.FileName := PathOf(ARelative);
  mBuffer.Content := TEncoding.UTF8.GetBytes(AText);
  FRequest.Buffers := FRequest.Buffers + [mBuffer];
end;

function TAtlasTwinPreparationTests.PrepareRun: TAtlasTwinPrepared;
begin
  Result := TAtlasTwinPreparation.Prepare(FRequest);
  if Result.Lock <> nil then
  begin
    Result.Lock.Release;
  end;
end;

class function TAtlasTwinPreparationTests.InCopy(const APrepared: TAtlasTwinPrepared; const ARelative: string): Boolean;
begin
  Result := FileExists(IncludeTrailingPathDelimiter(APrepared.Copy) + ARelative.Replace('/', PathDelim));
end;

procedure TAtlasTwinPreparationTests.CopiesTheWholeWorkingCopy;
var
  mPrepared: TAtlasTwinPrepared;
begin
  Put('Output/App.exe', 'x');
  UseGit('Output/'#0);
  mPrepared := PrepareRun;
  Assert.AreEqual('', mPrepared.Error);
  Assert.AreEqual(ExcludeTrailingPathDelimiter(PathOf('')), mPrepared.Root);
  Assert.StartsWith(FRequest.Base, mPrepared.Copy);
  Assert.AreEqual(IncludeTrailingPathDelimiter(mPrepared.Copy) + 'App' + PathDelim + 'App.dproj', mPrepared.Project);
  Assert.IsTrue(InCopy(mPrepared, 'App/App.dproj'));
  Assert.IsTrue(InCopy(mPrepared, 'Lib/Lib.pas'), 'auch neben dem Projekt');
  Assert.IsFalse(InCopy(mPrepared, 'Output/App.exe'));
end;

procedure TAtlasTwinPreparationTests.WithoutVersionControlCopiesTheProjectFolder;
var
  mPrepared: TAtlasTwinPrepared;
begin
  FRequest.Open := nil;
  Put('App/App.dproj', '<DCCReference Include="Main.pas"/>');
  Put('App/Main.pas', 'unit Main;');
  Put('App/App.exe', 'x');
  mPrepared := PrepareRun;
  Assert.AreEqual('', mPrepared.Error);
  Assert.AreEqual(ExcludeTrailingPathDelimiter(PathOf('App/')), mPrepared.Root);
  Assert.IsTrue(InCopy(mPrepared, 'Main.pas'));
  Assert.IsFalse(InCopy(mPrepared, 'App.exe'));
end;

procedure TAtlasTwinPreparationTests.IgnoredProjectFolderCountsAsUnversioned;
var
  mPrepared: TAtlasTwinPrepared;
begin
  Put('App/App.dproj', '<DCCReference Include="Main.pas"/>');
  Put('App/Main.pas', 'unit Main;');
  UseGit('App/'#0);
  mPrepared := PrepareRun;
  Assert.AreEqual(ExcludeTrailingPathDelimiter(PathOf('App/')), mPrepared.Root);
  Assert.IsTrue(InCopy(mPrepared, 'Main.pas'), 'ein ignoriertes Projekt fehlte sonst in der Kopie');
end;

procedure TAtlasTwinPreparationTests.IgnoredPathsOfTheWorkingCopyDoNotCountInTheProjectFolder;
begin
  Put('App/App.dproj', '<DCCReference Include="Lib\Main.pas"/>');
  Put('App/Lib/Main.pas', 'unit Main;');
  UseGit('App/'#0'Lib/'#0);
  Assert.IsTrue(InCopy(PrepareRun, 'Lib/Main.pas'),
    'Lib ist in der Wurzel ignoriert, nicht im Ordner des Projekts');
end;

procedure TAtlasTwinPreparationTests.MissingProjectDoesNotStart;
var
  mPrepared: TAtlasTwinPrepared;
begin
  // Die Vorgabegruppe der IDE hat einen Namen, aber keine Datei und keinen Ordner.
  FRequest.Project := 'ProjectGroup1';
  mPrepared := PrepareRun;
  Assert.Contains(mPrepared.Error, 'ProjectGroup1');
  Assert.IsFalse(TDirectory.Exists(FRequest.Base), 'nichts kopiert');
end;

procedure TAtlasTwinPreparationTests.NoteNamesWhatIsMissingInTheCopy;
var
  mPrepared: TAtlasTwinPrepared;
begin
  mPrepared := PrepareRun;
  Assert.IsFalse(mPrepared.Note.Contains('Nicht in der Kopie'), mPrepared.Note);
  Put('Daten.fdb', 'd');
  ForceDirectories(IncludeTrailingPathDelimiter(mPrepared.Copy) + 'Daten.fdb');
  mPrepared := PrepareRun;
  Assert.AreEqual('', mPrepared.Error);
  Assert.Contains(mPrepared.Note, 'Nicht in der Kopie: 1 gesperrte Dateien, 0 Verknüpfungen');
end;

procedure TAtlasTwinPreparationTests.FailedIgnoreListStillLeavesOutOutputs;
var
  mPrepared: TAtlasTwinPrepared;
begin
  Put('App/App.exe', 'x');
  UseGit('', 128);
  mPrepared := PrepareRun;
  Assert.IsTrue(InCopy(mPrepared, 'Lib/Lib.pas'), 'die Wurzel gilt weiter');
  Assert.IsFalse(InCopy(mPrepared, 'App/App.exe'));
end;

procedure TAtlasTwinPreparationTests.NoteCountsFilesAndBuffers;
var
  mNote: string;
begin
  SetLength(FRequest.Buffers, 1);
  FRequest.Buffers[0].FileName := PathOf('Lib/Lib.pas');
  FRequest.Buffers[0].Content := TEncoding.UTF8.GetBytes('unit Lib; // neu');
  PrepareRun;
  FRequest.Buffers := nil;
  mNote := PrepareRun.Note;
  Assert.Contains(mNote, '2 Dateien');
  Assert.Contains(mNote, '1 neu kopiert');
  Assert.Contains(mNote, '0 ungespeichert');
end;

procedure TAtlasTwinPreparationTests.OutsidePathBuildsTheOriginal;
var
  mPrepared: TAtlasTwinPrepared;
begin
  Put('App/App.dproj', '<DCCReference Include="..\..\Fremd\X.pas"/>');
  mPrepared := PrepareRun;
  Assert.AreEqual('', mPrepared.Error);
  Assert.AreEqual(FRequest.Project, mPrepared.Project);
  Assert.AreEqual('', mPrepared.Root);
  Assert.Contains(mPrepared.Note, '..\..\Fremd\X.pas');
  Assert.IsFalse(TDirectory.Exists(FRequest.Base), 'nichts kopiert');
end;

procedure TAtlasTwinPreparationTests.CopyErrorDoesNotStart;
var
  mPrepared: TAtlasTwinPrepared;
begin
  // Ein Ordner an der Stelle der Datei: Das Schreiben scheitert auf jedem System gleich.
  mPrepared := PrepareRun;
  TFile.Delete(IncludeTrailingPathDelimiter(mPrepared.Copy) + 'Lib' + PathDelim + 'Lib.pas');
  ForceDirectories(IncludeTrailingPathDelimiter(mPrepared.Copy) + 'Lib' + PathDelim + 'Lib.pas');
  mPrepared := PrepareRun;
  Assert.Contains(mPrepared.Error, 'Lib.pas');
end;

procedure TAtlasTwinPreparationTests.CancelledRunHasNoProject;
var
  mPrepared: TAtlasTwinPrepared;
begin
  FRequest.Cancelled := function: Boolean begin Result := True; end;
  mPrepared := PrepareRun;
  Assert.AreEqual('', mPrepared.Project);
  Assert.AreNotEqual('', mPrepared.Error, 'eine unvollständige Kopie wird nie gebaut');
end;

procedure TAtlasTwinPreparationTests.NamesRevisionAndChangedFiles;
var
  mPrepared: TAtlasTwinPrepared;
begin
  Put('App/Main.pas', 'unit Main;');
  FStatus := '# branch.oid ' + cHash + #0'# branch.head main'#0 +
    '1 .M N... 100644 100644 100644 ' + cHash + ' ' + cHash + ' Lib/Lib.pas'#0 + '? App/Neu.pas'#0;
  AddBuffer('Lib/Lib.pas', 'unit Lib; // neu');
  AddBuffer('App/Main.pas', 'unit Main; // neu');
  mPrepared := PrepareRun;
  Assert.AreEqual(cHash, mPrepared.Revision);
  Assert.AreEqual(3, mPrepared.Changed, 'eine geändert und ungespeichert, eine neu, eine nur ungespeichert');
  Assert.AreEqual(2, mPrepared.Unsaved);
end;

procedure TAtlasTwinPreparationTests.SavedStateCountsNoBuffers;
var
  mPrepared: TAtlasTwinPrepared;
begin
  Put('App/App.dproj', '<DCCReference Include="..\..\Fremd\X.pas"/>');
  FStatus := '# branch.oid ' + cHash + #0'# branch.head main'#0'? App/Neu.pas'#0;
  AddBuffer('Lib/Lib.pas', 'unit Lib; // neu');
  mPrepared := PrepareRun;
  Assert.AreEqual(cHash, mPrepared.Revision);
  Assert.AreEqual(1, mPrepared.Changed);
  Assert.AreEqual(0, mPrepared.Unsaved, 'gebaut wird der gespeicherte Stand');
end;

procedure TAtlasTwinPreparationTests.BufferOutsideTheRootIsNamedNotCounted;
var
  mPrepared: TAtlasTwinPrepared;
begin
  AddBuffer('Lib/Lib.pas', 'unit Lib; // neu');
  mPrepared := PrepareRun;
  Assert.IsFalse(mPrepared.Note.Contains('Außerhalb'), mPrepared.Note);
  AddBuffer('X.pas', 'unit X; // neu');
  FRequest.Buffers[1].FileName := TPath.Combine(TPath.Combine(FBase, 'Fremd'), 'X.pas');
  mPrepared := PrepareRun;
  Assert.AreEqual(1, mPrepared.Unsaved);
  Assert.AreEqual(1, mPrepared.Changed);
  Assert.Contains(mPrepared.Note, '1 ungespeichert');
  Assert.Contains(mPrepared.Note, 'Außerhalb des kopierten Ordners: 1 ungespeicherte Dateien');
end;

procedure TAtlasTwinPreparationTests.WithoutAnswerTheRevisionIsUnknown;
var
  mPrepared: TAtlasTwinPrepared;
begin
  UseGit('', 128);
  AddBuffer('Lib/Lib.pas', 'unit Lib; // neu');
  mPrepared := PrepareRun;
  Assert.AreEqual('', mPrepared.Error);
  Assert.AreEqual('', mPrepared.Revision);
  Assert.AreEqual(1, mPrepared.Unsaved);
end;

procedure TAtlasTwinPreparationTests.CopyInUseIsLeftAlone;
var
  mFirst, mSecond: TAtlasTwinPrepared;
begin
  mFirst := TAtlasTwinPreparation.Prepare(FRequest);
  Put('Lib/Lib.pas', 'unit Lib; // zweiter Stand');
  mSecond := TAtlasTwinPreparation.Prepare(FRequest);
  Assert.IsTrue(mSecond.CopyInUse, 'der erste Lauf baut noch daraus');
  Assert.Contains(mSecond.Error, mFirst.Root);
  Assert.AreEqual('', mSecond.Project);
  Assert.IsTrue(mSecond.Lock = nil);
  Assert.AreEqual('unit Lib;', TFile.ReadAllText(IncludeTrailingPathDelimiter(mFirst.Copy) + 'Lib' + PathDelim +
    'Lib.pas'));
  mFirst.Lock.Release;
  mSecond := PrepareRun;
  Assert.AreEqual('', mSecond.Error, 'nach dem Ende des ersten');
  Assert.IsFalse(mSecond.CopyInUse);
end;

procedure TAtlasTwinPreparationTests.FailedCopyIsNotLocked;
var
  mCancelled: Boolean;
begin
  mCancelled := True;
  FRequest.Cancelled := function: Boolean begin Result := mCancelled; end;
  Assert.IsTrue(TAtlasTwinPreparation.Prepare(FRequest).Lock = nil, 'daraus baut niemand');
  mCancelled := False;
  Assert.AreEqual('', PrepareRun.Error);
end;

procedure TAtlasTwinPreparationTests.BuildingTheOriginalNeedsNoLock;
var
  mFirst, mSecond: TAtlasTwinPrepared;
begin
  Put('App/App.dproj', '<DCCReference Include="..\..\Fremd\X.pas"/>');
  mFirst := TAtlasTwinPreparation.Prepare(FRequest);
  mSecond := TAtlasTwinPreparation.Prepare(FRequest);
  Assert.IsTrue((mFirst.Lock = nil) and (mSecond.Lock = nil));
  Assert.AreEqual('', mSecond.Error);
end;

procedure TAtlasTwinPreparationTests.FolderWithOnlyIgnoredCompilerFilesIsCopied;
var
  mPrepared: TAtlasTwinPrepared;
begin
  Put('Res/B.res', 'r');
  Put('Res/B.log', 'l');
  Put('Output/X.res', 'x');
  UseGit('Output/'#0'Res/'#0'Res/B.log'#0'Res/B.res'#0);
  mPrepared := PrepareRun;
  Assert.IsTrue(InCopy(mPrepared, 'Res/B.res'), 'ignoriert sind die Dateien, nicht der Ordner');
  Assert.IsFalse(InCopy(mPrepared, 'Res/B.log'), 'der Compiler liest sie nicht');
  Assert.IsFalse(InCopy(mPrepared, 'Output/X.res'), 'Output selbst ist ignoriert');
end;

procedure TAtlasTwinPreparationTests.RealGitTellsIgnoredFoldersFromIgnoredFiles;
var
  mRunner: IAtlasVcsRunner;
  mGit, mRoot: string;
  mPrepared: TAtlasTwinPrepared;
begin
  mGit := TNeededVcsTools.Git('Atlas.IDE.Build.Twin.Internals.Snapshot.Tests');
  if mGit = '' then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mRoot := ExcludeTrailingPathDelimiter(PathOf(''));
  InitGit(mRunner, mGit, mRoot, 'Atlas Test');
  Put('.gitignore', '*.res'#10'*.log'#10'Output/'#10'Bin/*'#10);
  Put('Res/B.res', 'r');
  Put('Res/B.log', 'l');
  Put('Tief/Unter/Größe [1]/C.res', 'c');
  Put('Tief/Output/X.res', 'x');
  Put('Bin/Win32/Y.res', 'y');
  FRequest.Open :=
    function(AFolder: string): IAtlasVersionControl
    begin
      Result := TAtlasGitVersionControl.Create(mRoot, mRunner, mGit, 60000);
    end;
  mPrepared := PrepareRun;
  Assert.AreEqual('', mPrepared.Error);
  Assert.IsTrue(InCopy(mPrepared, 'Res/B.res'));
  Assert.IsFalse(InCopy(mPrepared, 'Res/B.log'));
  Assert.IsTrue(InCopy(mPrepared, 'Tief/Unter/Größe [1]/C.res'), 'auch über mehrere Ebenen');
  Assert.IsFalse(InCopy(mPrepared, 'Tief/Output/X.res'), 'selbst ignoriert, der Ordner darüber nicht');
  Assert.IsFalse(InCopy(mPrepared, 'Bin/Win32/Y.res'), 'selbst ignoriert über Bin/*');
  RemoveFolder(PathOf('.git'));
end;

procedure TAtlasTwinPreparationTests.FixedOutputFolderIsNamed;
var
  mFixed: string;
  mPrepared: TAtlasTwinPrepared;
begin
  Assert.DoesNotContain(PrepareRun.Note, 'Fester Ausgabeordner');
  mFixed := TPath.Combine(FBase, 'Bin');
  Put('App/App.dproj', '<DCC_ExeOutput>' + mFixed + '</DCC_ExeOutput>');
  mPrepared := PrepareRun;
  Assert.Contains(mPrepared.Note, 'Fester Ausgabeordner');
  Assert.Contains(mPrepared.Note, mFixed);
  Assert.AreNotEqual('', mPrepared.Copy, 'gebaut wird trotzdem die Kopie');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinPreparationTests);

end.
