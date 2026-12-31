unit Atlas.IDE.Build.PathEditor.Hosting.Editor.Tests;

// Tests des Pfad-Editors ohne IDE (#781): Prüfung der Einträge je Ebene, „In alle Konfigurationen übernehmen“ und „Aus
// allen entfernen“, Einfügen einer ;-Liste, Umordnen, Relativ machen, die Zusammenfassung für die Fußzeile und dass
// die Listen des Aufrufers unberührt bleiben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasPathEditorTests = class
  public
    [Test]
    procedure OpensOnTheActiveLevel;
    /// <summary>Fehlender Ordner, Duplikat in anderer Schreibweise und Makro mit aufgelöstem Pfad.</summary>
    [Test]
    procedure RowsShowMissingDuplicateAndResolvedMacro;
    [Test]
    procedure RowsExpandThePlatformPerLevel;
    [Test]
    procedure RowsTellWhereAnEntryStands;
    /// <summary>Ein Eintrag nur in Debug kommt mit einem Aufruf in Release, vor den Verweis auf die Ebene darüber.
    /// </summary>
    [Test]
    procedure ShareWithPeersCopiesTheEntryIntoRelease;
    [Test]
    procedure ShareWithPeersTwiceChangesNothingMore;
    [Test]
    procedure BaseHasNoPeersToShareWith;
    [Test]
    procedure TheInheritMarkerIsNeverShared;
    [Test]
    procedure RemoveEverywhereTakesTheEntryOutOfEveryPeer;
    [Test]
    procedure RemoveEverywhereKeepsTheInheritMarker;
    [Test]
    procedure AddGoesBeforeTheInheritMarker;
    [Test]
    procedure AddOfAnExistingEntryChangesNothing;
    [Test]
    procedure AddOfNothingReturnsMinusOne;
    /// <summary>Strg+V mit a;b;c ergibt drei Einträge.</summary>
    [Test]
    procedure PasteMakesOneEntryPerListItem;
    [Test]
    procedure PasteInsertsAtThePositionInOrder;
    [Test]
    procedure PasteTakesLinesToo;
    [Test]
    procedure MoveShiftsAndStaysInsideTheList;
    [Test]
    procedure RemoveAndReplace;
    [Test]
    procedure MakeRelativeUsesTheProjectFolder;
    [Test]
    procedure MakeRelativeNeedsAProjectFolder;
    [Test]
    procedure CopyTextJoinsTheSelectionOrAll;
    [Test]
    procedure SummaryCountsAcrossLevels;
    [Test]
    procedure SummaryNamesAReorder;
    [Test]
    procedure NothingChangedMeansEmptySummary;
    [Test]
    procedure TheCallersListsStayUntouched;
    [Test]
    procedure SourceReturnsTheEditedLists;
    [Test]
    procedure LibraryPathPlatformsAreCounterparts;
    [Test]
    procedure FoldersAreProbedOnceAcrossRefreshes;
    [Test]
    procedure CurrentIgnoresInvalidLevels;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.IDE.Build.Framework.Paths.Contract,
  Atlas.IDE.Build.Framework.Paths.List,
  Atlas.IDE.Build.PathEditor.Hosting.Editor;

const
  cProjectDir = 'C:\Proj\App';
  cOption = 'DCC_UnitSearchPath';

function Level(const ACaption, AGroup: string; AIsBase: Boolean; const AEntries: TArray<string>): TAtlasPathLevel;
begin
  Result := Default(TAtlasPathLevel);
  Result.Caption := ACaption;
  Result.Group := AGroup;
  Result.IsBase := AIsBase;
  Result.Entries := AEntries;
end;

/// <summary>Basis, Debug und Release mit den Gegenstücken Debug und Release; Debug ist offen.</summary>
function SearchSource: TAtlasPathSource;
begin
  Result := Default(TAtlasPathSource);
  Result.Kind := TAtlasPathKind.Search;
  Result.Project := 'C:\Proj\App\App.dproj';
  Result.Folder := cProjectDir;
  Result.Option := cOption;
  Result.Levels := TAtlasPathLevels.Create(
    Level('Base', '', True, TArray<string>.Create('..\Common')),
    Level('Debug', 'cfg', False, TArray<string>.Create('..\Debug', '$(DCC_UnitSearchPath)')),
    Level('Release', 'cfg', False, TArray<string>.Create('$(DCC_UnitSearchPath)')));
  Result.Active := 1;
end;

/// <summary>Setzt $(BDS) und $(Platform) (der Ebene) ein und macht den Pfad absolut zum Projektordner.</summary>
function ExpandFake(const ALevel: TAtlasPathLevel; const AText: string; out AResolved: string): Boolean;
var
  mText: string;
begin
  mText := StringReplace(AText, '$(BDS)', 'C:\Delphi', [rfIgnoreCase]);
  if ALevel.Platform <> '' then
  begin
    mText := StringReplace(mText, '$(Platform)', ALevel.Platform, [rfIgnoreCase]);
  end;
  AResolved := TAtlasPathExpansion.Combine(cProjectDir, mText);
  Result := Pos('$(', AResolved) = 0;
  if not Result then
  begin
    AResolved := '';
  end;
end;

function ProbeFake(const AFolder: string): TAtlasPathFolderFacts;
begin
  Result := Default(TAtlasPathFolderFacts);
  if SameText(AFolder, 'C:\Proj\Common') or SameText(AFolder, 'C:\Proj\lib\Win32') then
  begin
    Result.Exists := True;
    Result.Sources := 3;
  end;
end;

function NewEditor(const ASource: TAtlasPathSource): TAtlasPathEditor;
begin
  Result := TAtlasPathEditor.Create(ASource, ExpandFake, ProbeFake);
end;

procedure TAtlasPathEditorTests.OpensOnTheActiveLevel;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    Assert.AreEqual(3, mEditor.LevelCount);
    Assert.AreEqual(1, mEditor.Current);
    Assert.AreEqual('Debug', mEditor.LevelAt(mEditor.Current).Caption);
    Assert.IsTrue(mEditor.Kind = TAtlasPathKind.Search);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.RowsShowMissingDuplicateAndResolvedMacro;
var
  mSource: TAtlasPathSource;
  mEditor: TAtlasPathEditor;
  mRows: TAtlasPathRows;
begin
  mSource := SearchSource;
  mSource.Levels[0].Entries := TArray<string>.Create('..\Common', 'Fehlt', '..\common\', '$(BDS)\lib');
  mEditor := NewEditor(mSource);
  try
    mEditor.Current := 0;
    mRows := mEditor.Rows;
    Assert.AreEqual(4, Integer(Length(mRows)));
    Assert.IsTrue(mRows[0].Entry.State = TAtlasPathState.Present);
    Assert.AreEqual('C:\Proj\Common', mRows[0].Entry.Resolved);
    Assert.IsTrue(mRows[1].Entry.State = TAtlasPathState.Missing);
    Assert.IsTrue(mRows[2].Entry.IsDuplicate);
    Assert.AreEqual('C:\Delphi\lib', mRows[3].Entry.Resolved);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.RowsExpandThePlatformPerLevel;
var
  mSource: TAtlasPathSource;
  mEditor: TAtlasPathEditor;
begin
  mSource := SearchSource;
  mSource.Levels[1].Platform := 'Win32';
  mSource.Levels[1].Entries := TArray<string>.Create('..\lib\$(Platform)');
  mSource.Levels[2].Entries := TArray<string>.Create('..\lib\$(Platform)');
  mEditor := NewEditor(mSource);
  try
    Assert.AreEqual('C:\Proj\lib\Win32', mEditor.Rows[0].Entry.Resolved);
    mEditor.Current := 2;
    Assert.IsTrue(mEditor.Rows[0].Entry.State = TAtlasPathState.Unresolved);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.RowsTellWhereAnEntryStands;
var
  mEditor: TAtlasPathEditor;
  mRows: TAtlasPathRows;
begin
  mEditor := NewEditor(SearchSource);
  try
    mRows := mEditor.Rows;
    Assert.AreEqual(1, mRows[0].Peers);
    Assert.AreEqual(0, mRows[0].Having);
    Assert.IsTrue(mRows[0].OnlyHere);
    Assert.IsFalse(mRows[0].InAllPeers);
    Assert.IsTrue(mRows[1].InAllPeers);
    Assert.IsFalse(mRows[1].OnlyHere);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.ShareWithPeersCopiesTheEntryIntoRelease;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    Assert.AreEqual(1, mEditor.ShareWithPeers(0));
    Assert.AreEqual('..\Debug;$(DCC_UnitSearchPath)', TAtlasPathList.Join(mEditor.Source.Levels[2].Entries));
    Assert.AreEqual(1, Integer(Length(mEditor.ChangedLevels)));
    Assert.AreEqual(2, mEditor.ChangedLevels[0]);
    Assert.AreEqual(1, mEditor.Summary.Added);
    Assert.IsTrue(mEditor.Rows[0].InAllPeers);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.ShareWithPeersTwiceChangesNothingMore;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    mEditor.ShareWithPeers(0);
    Assert.AreEqual(0, mEditor.ShareWithPeers(0));
    Assert.AreEqual(1, mEditor.Summary.Added);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.BaseHasNoPeersToShareWith;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    mEditor.Current := 0;
    Assert.IsFalse(mEditor.CanShare(0));
    Assert.AreEqual(0, mEditor.ShareWithPeers(0));
    Assert.AreEqual(1, mEditor.RemoveEverywhere(0));
    Assert.AreEqual(0, Integer(Length(mEditor.Entries)));
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.TheInheritMarkerIsNeverShared;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    Assert.IsFalse(mEditor.CanShare(1));
    Assert.AreEqual(0, mEditor.ShareWithPeers(1));
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.RemoveEverywhereTakesTheEntryOutOfEveryPeer;
var
  mSource: TAtlasPathSource;
  mEditor: TAtlasPathEditor;
begin
  mSource := SearchSource;
  mSource.Levels[2].Entries := TArray<string>.Create('..\debug\', '$(DCC_UnitSearchPath)');
  mEditor := NewEditor(mSource);
  try
    Assert.AreEqual(2, mEditor.RemoveEverywhere(0));
    Assert.AreEqual('$(DCC_UnitSearchPath)', TAtlasPathList.Join(mEditor.Source.Levels[1].Entries));
    Assert.AreEqual('$(DCC_UnitSearchPath)', TAtlasPathList.Join(mEditor.Source.Levels[2].Entries));
    Assert.AreEqual(2, mEditor.Summary.Removed);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.RemoveEverywhereKeepsTheInheritMarker;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    Assert.AreEqual(0, mEditor.RemoveEverywhere(1));
    Assert.IsTrue(mEditor.Summary.IsEmpty);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.AddGoesBeforeTheInheritMarker;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    Assert.AreEqual(1, mEditor.Add('..\Neu'));
    Assert.AreEqual('..\Debug;..\Neu;$(DCC_UnitSearchPath)', TAtlasPathList.Join(mEditor.Entries));
    mEditor.Current := 0;
    Assert.AreEqual(1, mEditor.Add('..\Neu'));
    Assert.AreEqual('..\Common;..\Neu', TAtlasPathList.Join(mEditor.Entries));
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.AddOfAnExistingEntryChangesNothing;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    Assert.AreEqual(0, mEditor.Add('..\DEBUG\'));
    Assert.IsTrue(mEditor.Summary.IsEmpty);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.AddOfNothingReturnsMinusOne;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    Assert.AreEqual(-1, mEditor.Add('   '));
    Assert.IsTrue(mEditor.Summary.IsEmpty);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.PasteMakesOneEntryPerListItem;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    mEditor.Current := 0;
    Assert.AreEqual(3, mEditor.Paste('a;b;c', -1));
    Assert.AreEqual(4, Integer(Length(mEditor.Entries)));
    Assert.AreEqual('..\Common;a;b;c', TAtlasPathList.Join(mEditor.Entries));
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.PasteInsertsAtThePositionInOrder;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    Assert.AreEqual(2, mEditor.Paste('a;b', 0));
    Assert.AreEqual('a;b;..\Debug;$(DCC_UnitSearchPath)', TAtlasPathList.Join(mEditor.Entries));
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.PasteTakesLinesToo;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    mEditor.Current := 2;
    Assert.AreEqual(2, mEditor.Paste('x' + #13#10 + '"y z"', -1));
    Assert.AreEqual('x;y z;$(DCC_UnitSearchPath)', TAtlasPathList.Join(mEditor.Entries));
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.MoveShiftsAndStaysInsideTheList;
var
  mSource: TAtlasPathSource;
  mEditor: TAtlasPathEditor;
begin
  mSource := SearchSource;
  mSource.Levels[0].Entries := TArray<string>.Create('a', 'b', 'c');
  mEditor := NewEditor(mSource);
  try
    mEditor.Current := 0;
    Assert.AreEqual(0, mEditor.Move(1, -1));
    Assert.AreEqual('b;a;c', TAtlasPathList.Join(mEditor.Entries));
    Assert.AreEqual(2, mEditor.Move(0, 9));
    Assert.AreEqual('a;c;b', TAtlasPathList.Join(mEditor.Entries));
    Assert.AreEqual(0, mEditor.Move(0, -3));
    Assert.AreEqual(9, mEditor.Move(9, 1));
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.RemoveAndReplace;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    Assert.IsTrue(mEditor.Replace(0, ' ..\Anders '));
    Assert.AreEqual('..\Anders;$(DCC_UnitSearchPath)', TAtlasPathList.Join(mEditor.Entries));
    Assert.IsFalse(mEditor.Replace(0, ' '));
    Assert.IsFalse(mEditor.Replace(5, 'x'));
    mEditor.Remove(0);
    Assert.AreEqual('$(DCC_UnitSearchPath)', TAtlasPathList.Join(mEditor.Entries));
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.MakeRelativeUsesTheProjectFolder;
var
  mSource: TAtlasPathSource;
  mEditor: TAtlasPathEditor;
begin
  mSource := SearchSource;
  mSource.Levels[1].Entries := TArray<string>.Create('C:\Proj\Common', '$(BDS)\lib', '..\Debug');
  mEditor := NewEditor(mSource);
  try
    Assert.IsTrue(mEditor.MakeRelative(0));
    Assert.IsFalse(mEditor.MakeRelative(1));
    Assert.IsFalse(mEditor.MakeRelative(2));
    Assert.AreEqual('..\Common;$(BDS)\lib;..\Debug', TAtlasPathList.Join(mEditor.Entries));
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.MakeRelativeNeedsAProjectFolder;
var
  mSource: TAtlasPathSource;
  mEditor: TAtlasPathEditor;
begin
  mSource := SearchSource;
  mSource.Folder := '';
  mSource.Levels[1].Entries := TArray<string>.Create('C:\Proj\Common');
  mEditor := NewEditor(mSource);
  try
    Assert.IsFalse(mEditor.MakeRelative(0));
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.CopyTextJoinsTheSelectionOrAll;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    Assert.AreEqual('..\Debug;$(DCC_UnitSearchPath)', mEditor.CopyText(nil));
    Assert.AreEqual('$(DCC_UnitSearchPath)', mEditor.CopyText(TArray<Integer>.Create(1)));
    Assert.AreEqual('$(DCC_UnitSearchPath);..\Debug', mEditor.CopyText(TArray<Integer>.Create(1, 0)));
    Assert.AreEqual('..\Debug', mEditor.CopyText(TArray<Integer>.Create(0, 7)));
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.SummaryCountsAcrossLevels;
var
  mEditor: TAtlasPathEditor;
  mSummary: TAtlasPathSummary;
begin
  mEditor := NewEditor(SearchSource);
  try
    mEditor.Add('..\Neu');
    mEditor.Add('..\Neu2');
    mEditor.Remove(0);
    mEditor.Current := 0;
    mEditor.Remove(0);
    mSummary := mEditor.Summary;
    Assert.AreEqual(2, mSummary.Added);
    Assert.AreEqual(2, mSummary.Removed);
    Assert.AreEqual(2, mSummary.Levels);
    Assert.IsFalse(mSummary.IsEmpty);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.SummaryNamesAReorder;
var
  mSource: TAtlasPathSource;
  mEditor: TAtlasPathEditor;
begin
  mSource := SearchSource;
  mSource.Levels[0].Entries := TArray<string>.Create('a', 'b');
  mEditor := NewEditor(mSource);
  try
    mEditor.Current := 0;
    mEditor.Move(0, 1);
    Assert.IsTrue(mEditor.Summary.Reordered);
    Assert.AreEqual(0, mEditor.Summary.Added);
    Assert.AreEqual(1, mEditor.Summary.Levels);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.NothingChangedMeansEmptySummary;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    Assert.IsTrue(mEditor.Summary.IsEmpty);
    Assert.AreEqual(0, Integer(Length(mEditor.ChangedLevels)));
    mEditor.Add('x');
    mEditor.Remove(mEditor.Add('x'));
    Assert.IsTrue(mEditor.Summary.IsEmpty);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.TheCallersListsStayUntouched;
var
  mSource: TAtlasPathSource;
  mEditor: TAtlasPathEditor;
begin
  mSource := SearchSource;
  mEditor := NewEditor(mSource);
  try
    mEditor.Add('..\Neu');
    mEditor.Remove(0);
    Assert.AreEqual('..\Debug;$(DCC_UnitSearchPath)', TAtlasPathList.Join(mSource.Levels[1].Entries));
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.SourceReturnsTheEditedLists;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    mEditor.Add('..\Neu');
    Assert.AreEqual('..\Debug;..\Neu;$(DCC_UnitSearchPath)', TAtlasPathList.Join(mEditor.Source.Levels[1].Entries));
    Assert.AreEqual(cOption, mEditor.Source.Option);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.LibraryPathPlatformsAreCounterparts;
var
  mSource: TAtlasPathSource;
  mEditor: TAtlasPathEditor;
begin
  mSource := Default(TAtlasPathSource);
  mSource.Kind := TAtlasPathKind.Libraries;
  mSource.Levels := TAtlasPathLevels.Create(
    Level('Win32', 'lib', False, TArray<string>.Create('C:\a')),
    Level('Win64', 'lib', False, TArray<string>.Create('C:\b')));
  mEditor := NewEditor(mSource);
  try
    Assert.IsTrue(mEditor.CanShare(0));
    Assert.AreEqual(1, mEditor.ShareWithPeers(0));
    Assert.AreEqual('C:\b;C:\a', TAtlasPathList.Join(mEditor.Source.Levels[1].Entries));
    Assert.IsFalse(mEditor.MakeRelative(0));
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.FoldersAreProbedOnceAcrossRefreshes;
var
  mEditor: TAtlasPathEditor;
  mCalls: Integer;
begin
  mCalls := 0;
  mEditor := TAtlasPathEditor.Create(SearchSource, ExpandFake,
    function(const AFolder: string): TAtlasPathFolderFacts
    begin
      Inc(mCalls);
      Result := ProbeFake(AFolder);
    end);
  try
    mEditor.Rows;
    mEditor.Rows;
    Assert.AreEqual(1, mCalls);
    mEditor.Add('..\Neu');
    mEditor.Rows;
    Assert.AreEqual(2, mCalls);
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorTests.CurrentIgnoresInvalidLevels;
var
  mEditor: TAtlasPathEditor;
begin
  mEditor := NewEditor(SearchSource);
  try
    mEditor.Current := 9;
    Assert.AreEqual(1, mEditor.Current);
    mEditor.Current := -1;
    Assert.AreEqual(1, mEditor.Current);
    mEditor.Current := 2;
    Assert.AreEqual(2, mEditor.Current);
  finally
    mEditor.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPathEditorTests);

end.
