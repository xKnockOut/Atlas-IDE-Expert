unit Atlas.IDE.Build.Framework.Paths.List.Tests;

// Tests der Pfadlisten (#781): Zerlegen und Zusammensetzen, Vergleichsschlüssel, Prüfung der Einträge (fehlt,
// doppelt, Makro, nur .dcu), Relativ machen, Einfügen, Entfernen, Verschieben und der Vergleich vorher/nachher.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasPathListTests = class
  public
    [Test]
    procedure SplitCutsAtSemicolonsAndTrims;
    [Test]
    procedure SplitTakesLinesFromTheClipboard;
    [Test]
    procedure SplitDropsQuotes;
    [Test]
    procedure SplitOfNothingIsEmpty;
    [Test]
    procedure JoinAndSplitAreInverse;
    [Test]
    procedure KeyIgnoresCaseTrailingSeparatorAndSeparatorKind;
    [Test]
    procedure KeyKeepsDifferentFoldersApart;
    [Test]
    procedure KeyResolvesDotsButKeepsLeadingParents;
    [Test]
    procedure IndexOfFindsAnotherSpelling;
    [Test]
    procedure IsInheritMatchesTheOptionOnly;
    [Test]
    procedure HasMacroSeesDollarParenthesis;
    /// <summary>Fehlender Ordner, Duplikat in anderer Schreibweise und Makro mit aufgelöstem Pfad.</summary>
    [Test]
    procedure AnalyseShowsMissingDuplicateAndResolvedMacro;
    [Test]
    procedure AnalyseCountsUnitsInPresentFolders;
    [Test]
    procedure AnalyseNamesFoldersWithOnlyBinaries;
    [Test]
    procedure AnalyseNamesEmptyFolders;
    [Test]
    procedure AnalyseMarksUnknownMacros;
    [Test]
    procedure AnalyseTakesTheInheritMarkerAsFromParent;
    [Test]
    procedure DuplicateOfNamesTheFirstEntry;
    [Test]
    procedure TwoMacrosWithTheSameValueAreDuplicates;
    [Test]
    procedure RelativeGoesUpAndDown;
    [Test]
    procedure RelativeOfTheSameFolderIsDot;
    [Test]
    procedure RelativeKeepsOtherDrive;
    [Test]
    procedure RelativeKeepsOtherUncServer;
    [Test]
    procedure RelativeWorksOnTheSameUncShare;
    [Test]
    procedure RelativeKeepsPosixSeparator;
    [Test]
    procedure MakeRelativeLeavesMacrosAndRelativeEntries;
    [Test]
    procedure MakeRelativeWritesTheRelativePath;
    [Test]
    procedure InsertDeleteAndMove;
    [Test]
    procedure MoveStaysInsideTheList;
    [Test]
    procedure DeleteTextRemovesEveryWriting;
    [Test]
    procedure CompareCountsAddedAndRemoved;
    [Test]
    procedure CompareSeesAReorder;
    [Test]
    procedure CompareIgnoresWritingOfTheSameFolder;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.IDE.Build.Framework.Paths.Contract,
  Atlas.IDE.Build.Framework.Paths.List;

const
  cProjectDir = 'C:\Proj\App';
  cOption = 'DCC_UnitSearchPath';

/// <summary>Setzt $(BDS) ein und macht den Pfad absolut zu cProjectDir; weitere $(…) sind unbekannt.</summary>
function ExpandFake(const AText: string; out AResolved: string): Boolean;
begin
  AResolved := TAtlasPathExpansion.Combine(cProjectDir, StringReplace(AText, '$(BDS)', 'C:\Delphi', [rfIgnoreCase]));
  Result := Pos('$(', AResolved) = 0;
  if not Result then
  begin
    AResolved := '';
  end;
end;

/// <summary>Die Ordner der Tests: Common mit drei Units, die Bibliothek nur mit .dcu, Leer ohne Dateien.</summary>
function ProbeFake(const AFolder: string): TAtlasPathFolderFacts;
begin
  Result := Default(TAtlasPathFolderFacts);
  if SameText(AFolder, 'C:\Proj\Common') then
  begin
    Result.Exists := True;
    Result.Sources := 3;
  end
  else if SameText(AFolder, 'C:\Delphi\lib') then
  begin
    Result.Exists := True;
    Result.Binaries := 5;
  end
  else if SameText(AFolder, 'C:\Proj\App\Leer') then
  begin
    Result.Exists := True;
  end;
end;

function Analyse(const AEntries: TArray<string>): TAtlasPathEntries;
begin
  Result := TAtlasPathList.Analyse(AEntries, cOption, ExpandFake, ProbeFake);
end;

procedure TAtlasPathListTests.SplitCutsAtSemicolonsAndTrims;
var
  mItems: TArray<string>;
begin
  mItems := TAtlasPathList.Split('a; b ;;c;');
  Assert.AreEqual(3, Integer(Length(mItems)));
  Assert.AreEqual('b', mItems[1]);
end;

procedure TAtlasPathListTests.SplitTakesLinesFromTheClipboard;
var
  mItems: TArray<string>;
begin
  mItems := TAtlasPathList.Split('a' + #13#10 + 'b;c' + #10 + 'd');
  Assert.AreEqual(4, Integer(Length(mItems)));
  Assert.AreEqual('d', mItems[3]);
end;

procedure TAtlasPathListTests.SplitDropsQuotes;
var
  mItems: TArray<string>;
begin
  mItems := TAtlasPathList.Split('"C:\Mit Leerzeichen";d');
  Assert.AreEqual(2, Integer(Length(mItems)));
  Assert.AreEqual('C:\Mit Leerzeichen', mItems[0]);
end;

procedure TAtlasPathListTests.SplitOfNothingIsEmpty;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasPathList.Split(''))));
  Assert.AreEqual(0, Integer(Length(TAtlasPathList.Split(' ; ;'))));
end;

procedure TAtlasPathListTests.JoinAndSplitAreInverse;
var
  mItems: TArray<string>;
begin
  mItems := TArray<string>.Create('..\Common', '$(BDS)\lib', 'C:\X');
  Assert.AreEqual('..\Common;$(BDS)\lib;C:\X', TAtlasPathList.Join(mItems));
  Assert.AreEqual(TAtlasPathList.Join(mItems), TAtlasPathList.Join(TAtlasPathList.Split(TAtlasPathList.Join(mItems))));
end;

procedure TAtlasPathListTests.KeyIgnoresCaseTrailingSeparatorAndSeparatorKind;
begin
  Assert.AreEqual(TAtlasPathList.KeyOf('..\Common'), TAtlasPathList.KeyOf('..\common\'));
  Assert.AreEqual(TAtlasPathList.KeyOf('..\Common'), TAtlasPathList.KeyOf('../COMMON/.'));
  Assert.AreEqual(TAtlasPathList.KeyOf('..\Common'), TAtlasPathList.KeyOf(' ..\Common\Sub\.. '));
end;

procedure TAtlasPathListTests.KeyKeepsDifferentFoldersApart;
begin
  Assert.AreNotEqual(TAtlasPathList.KeyOf('..\Common'), TAtlasPathList.KeyOf('..\Common2'));
  Assert.AreNotEqual(TAtlasPathList.KeyOf('..\Common'), TAtlasPathList.KeyOf('Common'));
  Assert.AreNotEqual(TAtlasPathList.KeyOf('C:\Common'), TAtlasPathList.KeyOf('D:\Common'));
end;

procedure TAtlasPathListTests.KeyResolvesDotsButKeepsLeadingParents;
begin
  Assert.AreEqual('..\..\x', TAtlasPathList.KeyOf('a\..\..\..\X'));
  Assert.AreEqual('c:\x', TAtlasPathList.KeyOf('C:\a\..\..\X'));
  Assert.AreEqual('\\srv\share\x', TAtlasPathList.KeyOf('\\srv\share\a\..\..\..\X'));
end;

procedure TAtlasPathListTests.IndexOfFindsAnotherSpelling;
var
  mItems: TArray<string>;
begin
  mItems := TArray<string>.Create('a', '..\Common', 'c');
  Assert.AreEqual(1, TAtlasPathList.IndexOf(mItems, '..\common\'));
  Assert.AreEqual(-1, TAtlasPathList.IndexOf(mItems, 'd'));
  Assert.IsTrue(TAtlasPathList.Contains(mItems, 'C'));
end;

procedure TAtlasPathListTests.IsInheritMatchesTheOptionOnly;
begin
  Assert.IsTrue(TAtlasPathList.IsInherit('$(DCC_UnitSearchPath)', cOption));
  Assert.IsTrue(TAtlasPathList.IsInherit(' $(dcc_unitsearchpath) ', cOption));
  Assert.IsFalse(TAtlasPathList.IsInherit('$(BDS)', cOption));
  Assert.IsFalse(TAtlasPathList.IsInherit('$(DCC_UnitSearchPath)', ''));
end;

procedure TAtlasPathListTests.HasMacroSeesDollarParenthesis;
begin
  Assert.IsTrue(TAtlasPathList.HasMacro('$(BDS)\lib'));
  Assert.IsFalse(TAtlasPathList.HasMacro('..\lib'));
end;

procedure TAtlasPathListTests.AnalyseShowsMissingDuplicateAndResolvedMacro;
var
  mRows: TAtlasPathEntries;
begin
  mRows := Analyse(TArray<string>.Create('..\Common', 'Fehlt', '..\common\', '$(BDS)\lib'));
  Assert.AreEqual(4, Integer(Length(mRows)));
  Assert.IsTrue(mRows[0].State = TAtlasPathState.Present);
  Assert.AreEqual('C:\Proj\Common', mRows[0].Resolved);
  Assert.IsTrue(mRows[1].State = TAtlasPathState.Missing);
  Assert.AreEqual('C:\Proj\App\Fehlt', mRows[1].Resolved);
  Assert.IsTrue(mRows[2].IsDuplicate);
  Assert.AreEqual(1, mRows[2].DuplicateOf);
  Assert.AreEqual('C:\Delphi\lib', mRows[3].Resolved);
  Assert.AreEqual(4, mRows[3].Number);
end;

procedure TAtlasPathListTests.AnalyseCountsUnitsInPresentFolders;
var
  mRows: TAtlasPathEntries;
begin
  mRows := Analyse(TArray<string>.Create('..\Common'));
  Assert.AreEqual(3, mRows[0].Facts.Sources);
  Assert.AreEqual(0, mRows[0].Facts.Binaries);
  Assert.IsFalse(mRows[0].IsDuplicate);
end;

procedure TAtlasPathListTests.AnalyseNamesFoldersWithOnlyBinaries;
var
  mRows: TAtlasPathEntries;
begin
  mRows := Analyse(TArray<string>.Create('$(BDS)\lib'));
  Assert.IsTrue(mRows[0].State = TAtlasPathState.OnlyBinary);
  Assert.AreEqual(5, mRows[0].Facts.Binaries);
end;

procedure TAtlasPathListTests.AnalyseNamesEmptyFolders;
var
  mRows: TAtlasPathEntries;
begin
  mRows := Analyse(TArray<string>.Create('Leer'));
  Assert.IsTrue(mRows[0].State = TAtlasPathState.Empty);
end;

procedure TAtlasPathListTests.AnalyseMarksUnknownMacros;
var
  mRows: TAtlasPathEntries;
begin
  mRows := Analyse(TArray<string>.Create('$(Unbekannt)\x', '..\Common'));
  Assert.IsTrue(mRows[0].State = TAtlasPathState.Unresolved);
  Assert.AreEqual('', mRows[0].Resolved);
  Assert.IsTrue(mRows[1].State = TAtlasPathState.Present);
end;

procedure TAtlasPathListTests.AnalyseTakesTheInheritMarkerAsFromParent;
var
  mRows: TAtlasPathEntries;
begin
  mRows := Analyse(TArray<string>.Create('..\Common', '$(DCC_UnitSearchPath)', '$(DCC_UnitSearchPath)'));
  Assert.IsTrue(mRows[1].State = TAtlasPathState.FromParent);
  Assert.AreEqual('', mRows[1].Resolved);
  Assert.IsFalse(mRows[2].IsDuplicate);
end;

procedure TAtlasPathListTests.DuplicateOfNamesTheFirstEntry;
var
  mRows: TAtlasPathEntries;
begin
  mRows := Analyse(TArray<string>.Create('..\Common', 'x', '..\Common\', 'C:\Proj\Common'));
  Assert.AreEqual(1, mRows[2].DuplicateOf);
  Assert.AreEqual(1, mRows[3].DuplicateOf);
  Assert.AreEqual(0, mRows[0].DuplicateOf);
end;

procedure TAtlasPathListTests.TwoMacrosWithTheSameValueAreDuplicates;
var
  mRows: TAtlasPathEntries;
begin
  mRows := Analyse(TArray<string>.Create('$(BDS)\lib', 'C:\Delphi\lib\'));
  Assert.AreEqual(1, mRows[1].DuplicateOf);
end;

procedure TAtlasPathListTests.RelativeGoesUpAndDown;
begin
  Assert.AreEqual('..\Common', TAtlasPathList.Relative('C:\Proj\App', 'C:\Proj\Common'));
  Assert.AreEqual('Lib\Sub', TAtlasPathList.Relative('C:\Proj', 'C:\Proj\Lib\Sub'));
  Assert.AreEqual('..\..\Other\X', TAtlasPathList.Relative('C:\Proj\App\Src', 'C:\Proj\Other\X'));
  Assert.AreEqual('..\Common', TAtlasPathList.Relative('c:\proj\app\', 'C:\Proj\Common\'));
end;

procedure TAtlasPathListTests.RelativeOfTheSameFolderIsDot;
begin
  Assert.AreEqual('.', TAtlasPathList.Relative('C:\Proj\App', 'C:\Proj\App'));
end;

procedure TAtlasPathListTests.RelativeKeepsOtherDrive;
begin
  Assert.AreEqual('D:\Lib', TAtlasPathList.Relative('C:\Proj\App', 'D:\Lib'));
end;

procedure TAtlasPathListTests.RelativeKeepsOtherUncServer;
begin
  Assert.AreEqual('\\b\share\x', TAtlasPathList.Relative('\\a\share\app', '\\b\share\x'));
end;

procedure TAtlasPathListTests.RelativeWorksOnTheSameUncShare;
begin
  Assert.AreEqual('..\lib', TAtlasPathList.Relative('\\a\share\app', '\\a\share\lib'));
end;

procedure TAtlasPathListTests.RelativeKeepsPosixSeparator;
begin
  Assert.AreEqual('../lib', TAtlasPathList.Relative('/home/u/app', '/home/u/lib'));
end;

procedure TAtlasPathListTests.MakeRelativeLeavesMacrosAndRelativeEntries;
var
  mText: string;
begin
  Assert.IsFalse(TAtlasPathList.MakeRelative(cProjectDir, '$(BDS)\lib', mText));
  Assert.AreEqual('$(BDS)\lib', mText);
  Assert.IsFalse(TAtlasPathList.MakeRelative(cProjectDir, '..\Common', mText));
  Assert.IsFalse(TAtlasPathList.MakeRelative(cProjectDir, 'D:\Lib', mText));
end;

procedure TAtlasPathListTests.MakeRelativeWritesTheRelativePath;
var
  mText: string;
begin
  Assert.IsTrue(TAtlasPathList.MakeRelative(cProjectDir, 'C:\Proj\Common', mText));
  Assert.AreEqual('..\Common', mText);
end;

procedure TAtlasPathListTests.InsertDeleteAndMove;
var
  mItems: TArray<string>;
begin
  mItems := TArray<string>.Create('a', 'b', 'c');
  Assert.AreEqual('a;x;b;c', TAtlasPathList.Join(TAtlasPathList.Insert(mItems, 'x', 1)));
  Assert.AreEqual('a;b;c;x', TAtlasPathList.Join(TAtlasPathList.Insert(mItems, 'x', -1)));
  Assert.AreEqual('a;c', TAtlasPathList.Join(TAtlasPathList.Delete(mItems, 1)));
  Assert.AreEqual('a;b;c', TAtlasPathList.Join(TAtlasPathList.Delete(mItems, 7)));
  Assert.AreEqual('b;a;c', TAtlasPathList.Join(TAtlasPathList.Move(mItems, 0, 1)));
  Assert.AreEqual('c;a;b', TAtlasPathList.Join(TAtlasPathList.Move(mItems, 2, 0)));
  Assert.AreEqual('a;b;c', TAtlasPathList.Join(mItems));
end;

procedure TAtlasPathListTests.MoveStaysInsideTheList;
var
  mItems: TArray<string>;
begin
  mItems := TArray<string>.Create('a', 'b', 'c');
  Assert.AreEqual('b;c;a', TAtlasPathList.Join(TAtlasPathList.Move(mItems, 0, 9)));
  Assert.AreEqual('c;a;b', TAtlasPathList.Join(TAtlasPathList.Move(mItems, 2, -4)));
  Assert.AreEqual('a;b;c', TAtlasPathList.Join(TAtlasPathList.Move(mItems, 5, 0)));
end;

procedure TAtlasPathListTests.DeleteTextRemovesEveryWriting;
var
  mItems: TArray<string>;
begin
  mItems := TArray<string>.Create('..\Common', 'x', '..\common\');
  Assert.AreEqual('x', TAtlasPathList.Join(TAtlasPathList.DeleteText(mItems, '../COMMON')));
end;

procedure TAtlasPathListTests.CompareCountsAddedAndRemoved;
var
  mChange: TAtlasPathChange;
begin
  mChange := TAtlasPathList.Compare(TArray<string>.Create('a', 'b'), TArray<string>.Create('b', 'c', 'd'));
  Assert.AreEqual(2, mChange.Added);
  Assert.AreEqual(1, mChange.Removed);
  Assert.IsFalse(mChange.Reordered);
  Assert.IsFalse(mChange.IsEmpty);
end;

procedure TAtlasPathListTests.CompareSeesAReorder;
var
  mChange: TAtlasPathChange;
begin
  mChange := TAtlasPathList.Compare(TArray<string>.Create('a', 'b'), TArray<string>.Create('b', 'a'));
  Assert.AreEqual(0, mChange.Added);
  Assert.AreEqual(0, mChange.Removed);
  Assert.IsTrue(mChange.Reordered);
end;

procedure TAtlasPathListTests.CompareIgnoresWritingOfTheSameFolder;
var
  mChange: TAtlasPathChange;
begin
  mChange := TAtlasPathList.Compare(TArray<string>.Create('..\Common'), TArray<string>.Create('..\common\'));
  Assert.IsTrue(mChange.IsEmpty);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPathListTests);

end.
