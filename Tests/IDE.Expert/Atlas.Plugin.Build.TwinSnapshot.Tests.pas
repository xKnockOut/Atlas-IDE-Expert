unit Atlas.Plugin.Build.TwinSnapshot.Tests;

// Tests der Kopie des Arbeitsstands für den Bau-Zwilling (#2303) auf echten Dateien im Temp-Ordner.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Build.TwinSnapshot;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasTwinSnapshotTests = class
  private
    FBase: string;
    FOrder: TAtlasTwinSnapshotOrder;
    /// <summary>Schreibt AText nach ARelative unter der Wurzel, eine Stunde alt.</summary>
    procedure Put(const ARelative, AText: string);
    /// <summary>Voller Pfad von ARelative (mit "/") unter AFolder.</summary>
    function PathOf(const AFolder, ARelative: string): string;
    /// <summary>Inhalt von ARelative in der Kopie, '-' ohne Datei.</summary>
    function Copied(const ARelative: string): string;
    /// <summary>Puffer AText für ARelative.</summary>
    procedure AddBuffer(const ARelative, AText: string);
    /// <summary>Pfade, die in der Kopie nicht gelten, für ein Projekt App/App.dproj mit dem Inhalt AText.</summary>
    function OutsideOf(const AText: string): string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CopiesSourcesWithFolders;
    [Test]
    procedure LeavesOutAdministrationHistoryAndDesktop;
    [Test]
    procedure LeavesOutTheGitFileOfAWorktree;
    [Test]
    procedure CountsLinksInsteadOfFollowingThem;
    [Test]
    procedure MissingRootIsAnErrorAndKeepsTheCopy;
    [Test]
    procedure OnlyTheEndOfTheListingEndsIt;
    [Test]
    procedure WithoutRootNothingIsCopied;
    [Test]
    procedure WholeDriveIsRecognized;
    [Test]
    procedure LeavesOutIgnoredFoldersAndOutputs;
    [Test]
    procedure KeepsIgnoredFilesTheCompilerReads;
    [Test]
    procedure WithoutVersionControlLeavesOutOutputs;
    [Test]
    procedure SecondRunCopiesOnlyWhatChanged;
    [Test]
    procedure OlderContentIsCopiedToo;
    [Test]
    procedure CopiedFileGetsTheCurrentTime;
    [Test]
    procedure MissingCopyIsWrittenAgain;
    [Test]
    procedure DeletedSourceDisappearsBuildOutputStays;
    [Test]
    procedure BufferWinsOverTheFile;
    [Test]
    procedure SavedBufferIsReplacedByTheFile;
    [Test]
    procedure BufferOfANewFileIsWritten;
    [Test]
    procedure BufferOutsideTheRootIsLeftOut;
    [Test]
    procedure CancelKeepsWhatIsThere;
    [Test]
    procedure UnreadableFileIsAnErrorWithItsName;
    [Test]
    procedure LockedDataFileDoesNotStopTheRun;
    [Test]
    procedure TargetInsideTheRootIsNotCopied;
    [Test]
    procedure TargetFolderIsStableAndDistinct;
    [Test]
    procedure MovedTranslatesOnlyPathsBelow;
    [Test]
    procedure OutsidePathsNamesRelativePathsLeavingTheRoot;
    [Test]
    procedure OutsidePathsFindsDotsInsideAPath;
    [Test]
    procedure OutsidePathsNamesFixedPathsIntoTheRoot;
    [Test]
    procedure OutsidePathsIgnoresWhatTheCompilerDoesNotRead;
    [Test]
    procedure OutsidePathsFollowsTheProjectsOfAGroup;
    [Test]
    procedure FixedOutputsNamesFoldersOutsideTheRoot;
    [Test]
    procedure FixedOutputsFollowsTheProjectsOfAGroup;
    [Test]
    procedure DeleteOldRemovesOnlyOldCopies;
    [Test]
    procedure DeleteOldLeavesACopyInUse;
    [Test]
    procedure LockFileInsideTheRootIsNotCopied;
    [Test]
    procedure FormWithAncestorKeepsTheSavedState;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  Atlas.Text.Files,
  Atlas.Plugin.Build.Contract.Twin,
  Atlas.Plugin.Build.TwinCopyLock,
  Atlas.Tests.Files;

const
  cManifest = '.atlas-twin';

{ TAtlasTwinSnapshotTests }

procedure TAtlasTwinSnapshotTests.SetUp;
begin
  FBase := TPath.Combine(TPath.GetTempPath, 'atlas-twin-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  FOrder := Default(TAtlasTwinSnapshotOrder);
  FOrder.Root := TPath.Combine(FBase, 'Quelle');
  FOrder.Target := TPath.Combine(FBase, 'Kopie');
  FOrder.Versioned := True;
  ForceDirectories(FOrder.Root);
end;

procedure TAtlasTwinSnapshotTests.TearDown;
begin
  TTestData.DeleteFolder(FBase);
  FOrder := Default(TAtlasTwinSnapshotOrder);
  FBase := '';
end;

function TAtlasTwinSnapshotTests.PathOf(const AFolder, ARelative: string): string;
begin
  Result := IncludeTrailingPathDelimiter(AFolder) + ARelative.Replace('/', PathDelim);
end;

procedure TAtlasTwinSnapshotTests.Put(const ARelative, AText: string);
var
  mFile: string;
begin
  mFile := PathOf(FOrder.Root, ARelative);
  ForceDirectories(ExtractFilePath(mFile));
  TFile.WriteAllText(mFile, AText);
  TFile.SetLastWriteTime(mFile, IncHour(Now, -1));
end;

function TAtlasTwinSnapshotTests.Copied(const ARelative: string): string;
var
  mFile: string;
begin
  mFile := PathOf(FOrder.Target, ARelative);
  Result := '-';
  if FileExists(mFile) then
  begin
    Result := TFile.ReadAllText(mFile);
  end;
end;

procedure TAtlasTwinSnapshotTests.AddBuffer(const ARelative, AText: string);
begin
  SetLength(FOrder.Buffers, Length(FOrder.Buffers) + 1);
  FOrder.Buffers[High(FOrder.Buffers)].FileName := PathOf(FOrder.Root, ARelative);
  FOrder.Buffers[High(FOrder.Buffers)].Content := TEncoding.UTF8.GetBytes(AText);
end;

procedure TAtlasTwinSnapshotTests.CopiesSourcesWithFolders;
var
  mResult: TAtlasTwinSnapshotResult;
begin
  Put('App.dproj', 'p');
  Put('Source/Sub/Main.pas', 'unit Main;');
  mResult := TAtlasTwinSnapshot.Update(FOrder);
  Assert.AreEqual('', mResult.Error);
  Assert.AreEqual(2, mResult.Files);
  Assert.AreEqual(2, mResult.Copied);
  Assert.AreEqual('p', Copied('App.dproj'));
  Assert.AreEqual('unit Main;', Copied('Source/Sub/Main.pas'));
end;

procedure TAtlasTwinSnapshotTests.LeavesOutAdministrationHistoryAndDesktop;
begin
  Put('.git/config', 'x');
  Put('.svn/wc.db', 'x');
  Put('Source/__history/Main.pas.~1~', 'x');
  Put('Source/__recovery/Main.pas', 'x');
  Put('App.dsk', 'x');
  Put('Main.~pas', 'x');
  Put('Main.pas', 'm');
  Assert.AreEqual(1, TAtlasTwinSnapshot.Update(FOrder).Files);
  Assert.AreEqual('m', Copied('Main.pas'));
  Assert.IsFalse(TDirectory.Exists(PathOf(FOrder.Target, '.git')));
end;

procedure TAtlasTwinSnapshotTests.LeavesOutTheGitFileOfAWorktree;
begin
  // In einem Worktree und in einem Submodul ist .git eine Datei, die auf das Repository zeigt: In der Kopie hielte
  // git sie für dieselbe Arbeitskopie.
  Put('.git', 'gitdir: C:/Repo/.git/worktrees/x');
  Put('Sub/.git', 'gitdir: ../.git/modules/Sub');
  Put('Main.pas', 'm');
  Assert.AreEqual(1, TAtlasTwinSnapshot.Update(FOrder).Files);
  Assert.AreEqual('-', Copied('.git'));
  Assert.AreEqual('-', Copied('Sub/.git'));
end;

procedure TAtlasTwinSnapshotTests.CountsLinksInsteadOfFollowingThem;
var
  mForeign: string;
  mResult: TAtlasTwinSnapshotResult;
begin
  mForeign := TPath.Combine(FBase, 'Fremd');
  ForceDirectories(mForeign);
  TFile.WriteAllText(TPath.Combine(mForeign, 'X.pas'), 'x');
  Put('A.pas', 'a');
  if not FileCreateSymLink(PathOf(FOrder.Root, 'Link'), mForeign) then
  begin
    // Ohne das Recht, Verknüpfungen anzulegen (Windows ohne Entwicklermodus), gibt es hier nichts zu prüfen.
    Assert.IsFalse(TDirectory.Exists(PathOf(FOrder.Root, 'Link')), 'keine Verknüpfung angelegt');
    Exit;
  end;
  mResult := TAtlasTwinSnapshot.Update(FOrder);
  Assert.AreEqual(1, mResult.Files);
  Assert.AreEqual(1, mResult.Links, 'das Ergebnis nennt, was fehlt');
  Assert.AreEqual('-', Copied('Link/X.pas'));
end;

procedure TAtlasTwinSnapshotTests.MissingRootIsAnErrorAndKeepsTheCopy;
var
  mResult: TAtlasTwinSnapshotResult;
begin
  Put('A.pas', 'a');
  TAtlasTwinSnapshot.Update(FOrder);
  TTestData.DeleteFolder(FOrder.Root);
  mResult := TAtlasTwinSnapshot.Update(FOrder);
  Assert.AreNotEqual('', mResult.Error, 'eine nicht lesbare Wurzel ist nicht dasselbe wie eine leere');
  Assert.AreEqual(0, mResult.Removed);
  Assert.AreEqual('a', Copied('A.pas'));
end;

procedure TAtlasTwinSnapshotTests.OnlyTheEndOfTheListingEndsIt;
const
  cNoMoreFiles = 18;
  cAccessDenied = 5;
  cNetNameDeleted = 64;
var
  mSearch: TSearchRec;
  mCode: Integer;
begin
  Assert.IsTrue(TAtlasTwinSnapshot.IsEndOfListing(cNoMoreFiles));
  Assert.IsFalse(TAtlasTwinSnapshot.IsEndOfListing(cNetNameDeleted),
    'Netzordner fort: Der Rest fehlt nur in der Liste');
  Assert.IsFalse(TAtlasTwinSnapshot.IsEndOfListing(cAccessDenied));
  // Was das System am Ende wirklich nennt, gilt als Ende.
  Put('A.pas', 'a');
  Assert.AreEqual(0, FindFirst(PathOf(FOrder.Root, '*'), faAnyFile, mSearch));
  try
    repeat
      mCode := FindNext(mSearch);
    until mCode <> 0;
  finally
    FindClose(mSearch);
  end;
  Assert.IsTrue(TAtlasTwinSnapshot.IsEndOfListing(mCode), IntToStr(mCode));
end;

procedure TAtlasTwinSnapshotTests.WithoutRootNothingIsCopied;
var
  mResult: TAtlasTwinSnapshotResult;
begin
  FOrder.Root := '';
  // Ohne die Sperre liefe der Abgleich über das ganze Laufwerk; der Abbruch hält den Test dann kurz.
  FOrder.Cancelled := function: Boolean begin Result := True; end;
  mResult := TAtlasTwinSnapshot.Update(FOrder);
  Assert.AreNotEqual('', mResult.Error, 'eine leere Wurzel stünde für das ganze Laufwerk');
  Assert.IsFalse(TDirectory.Exists(FOrder.Target));
end;

procedure TAtlasTwinSnapshotTests.WholeDriveIsRecognized;
begin
  Assert.IsTrue(TAtlasTwinSnapshot.IsWholeDrive(''));
  Assert.IsTrue(TAtlasTwinSnapshot.IsWholeDrive(ExtractFileDrive(FBase) + PathDelim));
  Assert.IsFalse(TAtlasTwinSnapshot.IsWholeDrive(FBase));
  Assert.IsFalse(TAtlasTwinSnapshot.IsWholeDrive(IncludeTrailingPathDelimiter(FBase)));
end;

procedure TAtlasTwinSnapshotTests.LeavesOutIgnoredFoldersAndOutputs;
begin
  Put('Output/App.exe', 'x');
  Put('Output/Main.pas', 'x');
  Put('Source/Main.dcu', 'x');
  Put('Source/Main.pas', 'm');
  FOrder.Ignored := ['Output', 'source/Main.dcu'];
  Assert.AreEqual(1, TAtlasTwinSnapshot.Update(FOrder).Files);
  Assert.AreEqual('-', Copied('Output/Main.pas'), 'ein ignorierter Ordner fehlt ganz');
  Assert.AreEqual('-', Copied('Source/Main.dcu'), 'Groß- und Kleinschreibung zählt nicht');
end;

procedure TAtlasTwinSnapshotTests.KeepsIgnoredFilesTheCompilerReads;
begin
  Put('Version.inc', 'v');
  Put('App.res', 'r');
  Put('App.exe', 'e');
  FOrder.Ignored := ['Version.inc', 'App.res', 'App.exe'];
  TAtlasTwinSnapshot.Update(FOrder);
  Assert.AreEqual('v', Copied('Version.inc'), 'erzeugte Include-Dateien stehen oft in .gitignore');
  Assert.AreEqual('r', Copied('App.res'));
  Assert.AreEqual('-', Copied('App.exe'));
end;

procedure TAtlasTwinSnapshotTests.WithoutVersionControlLeavesOutOutputs;
begin
  FOrder.Versioned := False;
  Put('App.exe', 'x');
  Put('App.map', 'x');
  Put('Dcu/Main.dcu', 'x');
  Put('Lib/Fremd.dcu', 'f');
  Put('Source/Main.pas', 'm');
  Assert.AreEqual(2, TAtlasTwinSnapshot.Update(FOrder).Files);
  Assert.AreEqual('f', Copied('Lib/Fremd.dcu'), 'eine .dcu ohne Quelltext gehört zum Projekt');
  Assert.AreEqual('-', Copied('Dcu/Main.dcu'));
end;

procedure TAtlasTwinSnapshotTests.SecondRunCopiesOnlyWhatChanged;
var
  mResult: TAtlasTwinSnapshotResult;
begin
  Put('A.pas', 'a');
  Put('B.pas', 'b');
  TAtlasTwinSnapshot.Update(FOrder);
  Put('B.pas', 'bb');
  mResult := TAtlasTwinSnapshot.Update(FOrder);
  Assert.AreEqual(2, mResult.Files);
  Assert.AreEqual(1, mResult.Copied);
  Assert.AreEqual('bb', Copied('B.pas'));
end;

procedure TAtlasTwinSnapshotTests.OlderContentIsCopiedToo;
begin
  Put('A.pas', 'neu');
  TAtlasTwinSnapshot.Update(FOrder);
  Put('A.pas', 'alt');
  TFile.SetLastWriteTime(PathOf(FOrder.Root, 'A.pas'), IncDay(Now, -9));
  Assert.AreEqual(1, TAtlasTwinSnapshot.Update(FOrder).Copied, 'ein älterer Stand (Branchwechsel) zählt als Änderung');
  Assert.AreEqual('alt', Copied('A.pas'));
end;

procedure TAtlasTwinSnapshotTests.CopiedFileGetsTheCurrentTime;
begin
  Put('A.pas', 'a');
  TAtlasTwinSnapshot.Update(FOrder);
  Assert.IsTrue(MinutesBetween(Now, TFile.GetLastWriteTime(PathOf(FOrder.Target, 'A.pas'))) < 10,
    'make übersetzt neu, auch wenn die Quelle älter ist als die .dcu');
end;

procedure TAtlasTwinSnapshotTests.MissingCopyIsWrittenAgain;
begin
  Put('A.pas', 'a');
  TAtlasTwinSnapshot.Update(FOrder);
  TFile.Delete(PathOf(FOrder.Target, 'A.pas'));
  Assert.AreEqual(1, TAtlasTwinSnapshot.Update(FOrder).Copied);
  Assert.AreEqual('a', Copied('A.pas'));
end;

procedure TAtlasTwinSnapshotTests.DeletedSourceDisappearsBuildOutputStays;
var
  mResult: TAtlasTwinSnapshotResult;
begin
  Put('A.pas', 'a');
  Put('B.pas', 'b');
  TAtlasTwinSnapshot.Update(FOrder);
  TFile.WriteAllText(PathOf(FOrder.Target, 'A.dcu'), 'dcu');
  TFile.Delete(PathOf(FOrder.Root, 'B.pas'));
  mResult := TAtlasTwinSnapshot.Update(FOrder);
  Assert.AreEqual(1, mResult.Removed);
  Assert.AreEqual('-', Copied('B.pas'));
  Assert.AreEqual('dcu', Copied('A.dcu'), 'Ausgaben des Zwillings bleiben für den nächsten make');
end;

procedure TAtlasTwinSnapshotTests.BufferWinsOverTheFile;
var
  mResult: TAtlasTwinSnapshotResult;
begin
  Put('A.pas', 'platte');
  AddBuffer('A.pas', 'puffer');
  mResult := TAtlasTwinSnapshot.Update(FOrder);
  Assert.AreEqual(1, mResult.Files);
  Assert.AreEqual(1, mResult.Buffers);
  Assert.AreEqual('puffer', Copied('A.pas'));
  Assert.AreEqual('platte', TFile.ReadAllText(PathOf(FOrder.Root, 'A.pas')), 'das Original bleibt unberührt');
  Assert.AreEqual(0, TAtlasTwinSnapshot.Update(FOrder).Copied, 'gleicher Puffer: nichts zu schreiben');
end;

procedure TAtlasTwinSnapshotTests.SavedBufferIsReplacedByTheFile;
begin
  Put('A.pas', 'platte');
  AddBuffer('A.pas', 'puffer');
  TAtlasTwinSnapshot.Update(FOrder);
  FOrder.Buffers := nil;
  Assert.AreEqual(1, TAtlasTwinSnapshot.Update(FOrder).Copied);
  Assert.AreEqual('platte', Copied('A.pas'), 'verworfene Änderung: wieder der Stand der Platte');
end;

procedure TAtlasTwinSnapshotTests.BufferOfANewFileIsWritten;
begin
  AddBuffer('Neu/Unit1.pas', 'unit Unit1;');
  Assert.AreEqual(1, TAtlasTwinSnapshot.Update(FOrder).Buffers);
  Assert.AreEqual('unit Unit1;', Copied('Neu/Unit1.pas'));
end;

procedure TAtlasTwinSnapshotTests.BufferOutsideTheRootIsLeftOut;
begin
  Put('A.pas', 'a');
  AddBuffer('A.pas', 'x');
  FOrder.Buffers[0].FileName := TPath.Combine(FBase, 'Fremd.pas');
  Assert.AreEqual(0, TAtlasTwinSnapshot.Update(FOrder).Buffers);
  Assert.AreEqual('a', Copied('A.pas'));
end;

procedure TAtlasTwinSnapshotTests.CancelKeepsWhatIsThere;
var
  mResult: TAtlasTwinSnapshotResult;
begin
  Put('A.pas', 'a');
  Put('B.pas', 'b');
  TAtlasTwinSnapshot.Update(FOrder);
  TFile.Delete(PathOf(FOrder.Root, 'B.pas'));
  FOrder.Cancelled := function: Boolean begin Result := True; end;
  mResult := TAtlasTwinSnapshot.Update(FOrder);
  Assert.IsTrue(mResult.Cancelled);
  Assert.AreEqual('b', Copied('B.pas'), 'ein Abbruch löscht nichts');
  FOrder.Cancelled := nil;
  mResult := TAtlasTwinSnapshot.Update(FOrder);
  Assert.AreEqual(1, mResult.Removed, 'der nächste Lauf holt es nach');
  Assert.AreEqual(0, mResult.Copied);
end;

procedure TAtlasTwinSnapshotTests.UnreadableFileIsAnErrorWithItsName;
var
  mResult: TAtlasTwinSnapshotResult;
begin
  Put('A.pas', 'a');
  // Ein Ordner an der Stelle der Datei: Das Schreiben scheitert auf jedem System gleich.
  ForceDirectories(PathOf(FOrder.Target, 'A.pas'));
  mResult := TAtlasTwinSnapshot.Update(FOrder);
  Assert.Contains(mResult.Error, 'A.pas');
  Assert.IsFalse(mResult.Cancelled);
end;

procedure TAtlasTwinSnapshotTests.LockedDataFileDoesNotStopTheRun;
var
  mResult: TAtlasTwinSnapshotResult;
begin
  Put('A.pas', 'a');
  Put('Daten.fdb', 'd');
  ForceDirectories(PathOf(FOrder.Target, 'Daten.fdb'));
  mResult := TAtlasTwinSnapshot.Update(FOrder);
  Assert.AreEqual('', mResult.Error, 'eine offene Datenbank im Projektordner braucht der Compiler nicht');
  Assert.AreEqual(1, mResult.Skipped);
  Assert.AreEqual('a', Copied('A.pas'));
end;

procedure TAtlasTwinSnapshotTests.TargetInsideTheRootIsNotCopied;
begin
  Put('A.pas', 'a');
  FOrder.Target := PathOf(FOrder.Root, 'Kopie');
  TAtlasTwinSnapshot.Update(FOrder);
  Assert.AreEqual(1, TAtlasTwinSnapshot.Update(FOrder).Files);
end;

procedure TAtlasTwinSnapshotTests.TargetFolderIsStableAndDistinct;
var
  mFirst, mParent: string;
begin
  mParent := TPath.Combine(FBase, 'a');
  mFirst := TAtlasTwinSnapshot.TargetFolder(FBase, TPath.Combine(mParent, 'Projekt'));
  Assert.AreEqual(mFirst, TAtlasTwinSnapshot.TargetFolder(FBase,
    IncludeTrailingPathDelimiter(TPath.Combine(mParent, 'PROJEKT'))), True, 'gleicher Ordner, andere Schreibweise');
  Assert.AreNotEqual(mFirst, TAtlasTwinSnapshot.TargetFolder(FBase, TPath.Combine(FBase, 'b' + PathDelim +
    'Projekt')), 'gleicher Name, anderer Ordner');
  Assert.StartsWith(IncludeTrailingPathDelimiter(FBase) + 'Projekt-', mFirst);
end;

procedure TAtlasTwinSnapshotTests.MovedTranslatesOnlyPathsBelow;
var
  mRoot, mCopy: string;
begin
  mRoot := TPath.Combine(FBase, 'Quelle');
  mCopy := TPath.Combine(FBase, 'Kopie');
  Assert.AreEqual(PathOf(mRoot, 'S/A.pas'), TAtlasTwinSnapshot.Moved(PathOf(mCopy, 'S/A.pas'), mCopy, mRoot));
  Assert.AreEqual(PathOf(FBase, 'Kopie2/A.pas'), TAtlasTwinSnapshot.Moved(PathOf(FBase, 'Kopie2/A.pas'), mCopy, mRoot));
  Assert.AreEqual('A.pas', TAtlasTwinSnapshot.Moved('A.pas', mCopy, mRoot));
end;

procedure TAtlasTwinSnapshotTests.OutsidePathsNamesRelativePathsLeavingTheRoot;
var
  mPaths: TArray<string>;
begin
  Put('App/App.dproj', '<DCC_UnitSearchPath>..\Lib;..\..\Fremd\Source;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>' +
    '<DCCReference Include="..\Lib\A.pas"/><DCCReference Include="..\..\Fremd\Source"/>' +
    '<DCCReference Include="C:\Fest\B.pas"/>');
  mPaths := TAtlasTwinSnapshot.OutsidePaths(PathOf(FOrder.Root, 'App/App.dproj'), FOrder.Root);
  Assert.AreEqual(1, Integer(Length(mPaths)), string.Join('|', mPaths));
  Assert.AreEqual('..\..\Fremd\Source', mPaths[0]);
end;

function TAtlasTwinSnapshotTests.OutsideOf(const AText: string): string;
begin
  Put('App/App.dproj', AText);
  Result := string.Join('|', TAtlasTwinSnapshot.OutsidePaths(PathOf(FOrder.Root, 'App/App.dproj'), FOrder.Root));
end;

procedure TAtlasTwinSnapshotTests.OutsidePathsFindsDotsInsideAPath;
begin
  Assert.AreEqual('.\..\..\Fremd', OutsideOf('<DCC_UnitSearchPath>.\..\..\Fremd;.\..\Lib</DCC_UnitSearchPath>'));
  Assert.AreEqual('Sub\..\..\..\Fremd', OutsideOf('<DCCReference Include="Sub\..\..\..\Fremd"/>'));
  Assert.AreEqual('$(ProjectDir)\..\..\Fremd',
    OutsideOf('<DCC_Include>$(ProjectDir)\..\..\Fremd;$(PROJECTDIR)\..\Lib</DCC_Include>'));
  Assert.AreEqual('', OutsideOf('<DCC_Include>$(BDS)\..\..\..\Fremd</DCC_Include>'),
    'ein Pfad ab einer anderen Variablen hängt nicht vom Ort des Projekts ab');
end;

procedure TAtlasTwinSnapshotTests.OutsidePathsNamesFixedPathsIntoTheRoot;
var
  mFixed: string;
begin
  mFixed := PathOf(FOrder.Root, 'Output');
  Assert.AreEqual(mFixed, OutsideOf('<DCC_ExeOutput>' + mFixed + '</DCC_ExeOutput>'),
    'die Bau-IDE schriebe ihre Ausgaben in den Arbeitsordner');
  Assert.AreEqual(FOrder.Root, OutsideOf('<DCC_UnitSearchPath>' + FOrder.Root + '</DCC_UnitSearchPath>'));
  Assert.AreEqual('', OutsideOf('<DCC_ExeOutput>' + FOrder.Root + '2</DCC_ExeOutput>'), 'anderer Ordner');
end;

procedure TAtlasTwinSnapshotTests.OutsidePathsIgnoresWhatTheCompilerDoesNotRead;
begin
  Assert.AreEqual('', OutsideOf('<Debugger_HostApplication>' + PathOf(FOrder.Root, 'Output/Host.exe') +
    '</Debugger_HostApplication><DeployFile LocalName="..\..\Fremd\A.dll" Configuration="Debug">' +
    '<Debugger_CWD Condition="1">..\..\Fremd</Debugger_CWD>'), 'Debugger und Bereitstellung');
end;

procedure TAtlasTwinSnapshotTests.OutsidePathsFollowsTheProjectsOfAGroup;
var
  mPaths: TArray<string>;
begin
  Put('All.groupproj', '<Projects Include="App\App.dproj"/><Projects Include="Fehlt\Weg.dproj"/>');
  Put('App/App.dproj', '<DCC_DcuOutput>..\..\Dcu</DCC_DcuOutput>');
  mPaths := TAtlasTwinSnapshot.OutsidePaths(PathOf(FOrder.Root, 'All.groupproj'), FOrder.Root);
  Assert.AreEqual(1, Integer(Length(mPaths)), string.Join('|', mPaths));
  Assert.AreEqual('..\..\Dcu', mPaths[0]);
end;

procedure TAtlasTwinSnapshotTests.FixedOutputsNamesFoldersOutsideTheRoot;
var
  mFixed: string;
begin
  mFixed := PathOf(FBase, 'Bin/$(Platform)');
  Put('App/App.dproj', '<DCC_ExeOutput Condition="''$(Base)''!=''''">' + mFixed + '</DCC_ExeOutput>'#13#10 +
    '<DCC_DcuOutput>' + mFixed + '</DCC_DcuOutput><DCC_BplOutput>..\Bpl</DCC_BplOutput>' +
    '<DCC_DcpOutput>$(BDSCOMMONDIR)\Dcp</DCC_DcpOutput><DCC_HppOutput></DCC_HppOutput>' +
    '<DCC_ObjOutput>' + PathOf(FOrder.Root, 'Obj') + '</DCC_ObjOutput>' +
    '<DCC_UnitSearchPath>' + PathOf(FBase, 'Lib') + '</DCC_UnitSearchPath>');
  Assert.AreEqual(mFixed, string.Join('|', TAtlasTwinSnapshot.FixedOutputs(PathOf(FOrder.Root, 'App/App.dproj'),
    FOrder.Root)), 'nur feste Ausgabeordner außerhalb der Wurzel, je einmal');
end;

procedure TAtlasTwinSnapshotTests.FixedOutputsFollowsTheProjectsOfAGroup;
var
  mFixed: string;
begin
  mFixed := PathOf(FBase, 'Bin');
  Put('All.groupproj', '<Projects Include="App\App.dproj"/><Projects Include="Fehlt\Weg.dproj"/>');
  Put('App/App.dproj', '<DCC_BplOutput>' + mFixed + '</DCC_BplOutput>');
  Assert.AreEqual(mFixed, string.Join('|', TAtlasTwinSnapshot.FixedOutputs(PathOf(FOrder.Root, 'All.groupproj'),
    FOrder.Root)));
end;

procedure TAtlasTwinSnapshotTests.DeleteOldRemovesOnlyOldCopies;
var
  mCopies: string;
begin
  mCopies := TPath.Combine(FBase, 'Kopien');
  Put('A.pas', 'a');
  FOrder.Target := PathOf(mCopies, 'Alt');
  TAtlasTwinSnapshot.Update(FOrder);
  TFile.SetLastWriteTime(PathOf(FOrder.Target, cManifest), IncDay(Now, -40));
  FOrder.Target := PathOf(mCopies, 'Neu');
  TAtlasTwinSnapshot.Update(FOrder);
  ForceDirectories(PathOf(mCopies, 'Fremd'));
  Assert.AreEqual(1, TAtlasTwinSnapshot.DeleteOld(mCopies, Now, 30));
  Assert.IsFalse(TDirectory.Exists(PathOf(mCopies, 'Alt')));
  Assert.IsTrue(TDirectory.Exists(PathOf(mCopies, 'Neu')));
  Assert.IsTrue(TDirectory.Exists(PathOf(mCopies, 'Fremd')), 'ohne Merkdatei gehört der Ordner nicht Atlas');
  Assert.AreEqual(0, TAtlasTwinSnapshot.DeleteOld(PathOf(mCopies, 'Fehlt'), Now, 30));
end;

procedure TAtlasTwinSnapshotTests.DeleteOldLeavesACopyInUse;
var
  mCopies, mError: string;
  mLock: IAtlasTwinCopyLock;
begin
  mCopies := TPath.Combine(FBase, 'Kopien');
  Put('A.pas', 'a');
  FOrder.Target := PathOf(mCopies, 'Alt');
  TAtlasTwinSnapshot.Update(FOrder);
  TFile.SetLastWriteTime(PathOf(FOrder.Target, cManifest), IncDay(Now, -40));
  Assert.AreEqual(Ord(TTextExclusiveOpen.Opened), Ord(TAtlasTwinCopyLocks.Take(FOrder.Target, mLock, mError)));
  Assert.AreEqual(0, TAtlasTwinSnapshot.DeleteOld(mCopies, Now, 30), 'ein Lauf gleicht sie gerade ab');
  Assert.AreEqual('a', Copied('A.pas'));
  mLock.Release;
  Assert.AreEqual(1, TAtlasTwinSnapshot.DeleteOld(mCopies, Now, 30));
  Assert.IsFalse(FileExists(FOrder.Target + TAtlasTwinCopyLocks.cExtension), 'auch die Sperrdatei ist weg');
end;

procedure TAtlasTwinSnapshotTests.LockFileInsideTheRootIsNotCopied;
var
  mError: string;
  mLock: IAtlasTwinCopyLock;
  mResult: TAtlasTwinSnapshotResult;
begin
  Put('A.pas', 'a');
  FOrder.Target := PathOf(FOrder.Root, 'Kopie');
  Assert.AreEqual(Ord(TTextExclusiveOpen.Opened), Ord(TAtlasTwinCopyLocks.Take(FOrder.Target, mLock, mError)));
  mResult := TAtlasTwinSnapshot.Update(FOrder);
  mLock.Release;
  Assert.AreEqual(1, mResult.Files);
  Assert.AreEqual(0, mResult.Skipped, 'die Sperre zählt nicht als gesperrte Datei des Projekts');
end;

procedure TAtlasTwinSnapshotTests.FormWithAncestorKeepsTheSavedState;
begin
  Assert.IsFalse(TAtlasTwinSnapshot.FormHasAncestor(''), 'neues Formular');
  Assert.IsFalse(TAtlasTwinSnapshot.FormHasAncestor('object MainForm: TMainForm'#13#10
    + '  Caption = ''inherited x'''#13#10'end'#13#10));
  Assert.IsTrue(TAtlasTwinSnapshot.FormHasAncestor('inherited ChildForm: TChildForm'#13#10'end'#13#10));
  Assert.IsTrue(TAtlasTwinSnapshot.FormHasAncestor('object MainForm: TMainForm'#10'  inline Frame1: TFrame1'#10
    + '  end'#10'end'#10), 'eingebetteter Frame');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinSnapshotTests);

end.
