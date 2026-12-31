unit Atlas.Text.DocFolders.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Text.DocFolders;

type
  [TestFixture]
  TTextDocFoldersTests = class
  private
    function UnitOf(const AName, AFileName: string; ATotal, ADocumented: Integer): TDocFolderUnit;
    /// <summary>Knoten als Text "Tiefe:Name" je Zeile, Ordner mit "/" am Ende.</summary>
    function Outline(const ANodes: TArray<TDocFolderNode>): string;
  public
    [Test]
    procedure BuildsFoldersFromSlashAndBackslash;
    [Test]
    procedure ParentsAndDepthsFollowFolders;
    [Test]
    procedure SumsUnitsIntoFolders;
    [Test]
    procedure SumsNestedFolders;
    [Test]
    procedure EmptyFolderCountsAsComplete;
    [Test]
    procedure CompactsFoldersWithOnlyOneSubfolder;
    [Test]
    procedure UnitsWithoutFileGoToNoFolder;
    [Test]
    procedure UnitsInCommonFolderStayOnTop;
    [Test]
    procedure IgnoresCaseOfFolders;
    [Test]
    procedure HandlesDrivesAndAbsolutePaths;
    [Test]
    procedure OnlyUndocumentedHidesCompleteUnitsAndFolders;
    [Test]
    procedure ShortensUnitNamesInFolder;
    [Test]
    procedure ShortensSingleUnitByCommonPrefixOfAll;
    [Test]
    procedure KeepsLastPartOfUnitName;
    [Test]
    procedure FolderOfUnifiesSeparators;
    [Test]
    procedure EmptyInputGivesNoNodes;
  end;

implementation

uses
  System.SysUtils;

{ TTextDocFoldersTests }

function TTextDocFoldersTests.UnitOf(const AName, AFileName: string; ATotal, ADocumented: Integer): TDocFolderUnit;
begin
  Result := Default(TDocFolderUnit);
  Result.Name := AName;
  Result.FileName := AFileName;
  Result.Total := ATotal;
  Result.Documented := ADocumented;
end;

function TTextDocFoldersTests.Outline(const ANodes: TArray<TDocFolderNode>): string;
var
  mNode: TDocFolderNode;
begin
  Result := '';
  for mNode in ANodes do
  begin
    Result := Result + IntToStr(mNode.Depth) + ':' + mNode.Name;
    if mNode.IsFolder then
    begin
      Result := Result + '/';
    end;
    Result := Result + ';';
  end;
end;

procedure TTextDocFoldersTests.BuildsFoldersFromSlashAndBackslash;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('U1', 'P/Src/A/U1.pas', 1, 1),
    UnitOf('U2', 'P\Src\B\U2.pas', 1, 1),
    UnitOf('U3', 'P/Src\A/U3.pas', 1, 1)), False);
  Assert.AreEqual('0:A/;1:U1;1:U3;0:B/;1:U2;', Outline(mNodes));
  Assert.AreEqual('A', mNodes[0].Path);
  Assert.AreEqual('B', mNodes[3].Path);
  Assert.AreEqual(2, mNodes[2].UnitIndex, 'Stelle in der Eingabe');
  Assert.AreEqual(-1, mNodes[0].UnitIndex);
end;

procedure TTextDocFoldersTests.ParentsAndDepthsFollowFolders;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('U1', 'R/A/X/U1.pas', 1, 1),
    UnitOf('U2', 'R/A/U2.pas', 1, 1),
    UnitOf('U3', 'R/B/U3.pas', 1, 1)), False);
  Assert.AreEqual('0:A/;1:X/;2:U1;1:U2;0:B/;1:U3;', Outline(mNodes));
  Assert.AreEqual(-1, mNodes[0].Parent);
  Assert.AreEqual(0, mNodes[1].Parent);
  Assert.AreEqual(1, mNodes[2].Parent);
  Assert.AreEqual(0, mNodes[3].Parent);
  Assert.AreEqual(4, mNodes[5].Parent);
  Assert.AreEqual('A/X', mNodes[1].Path);
end;

procedure TTextDocFoldersTests.SumsUnitsIntoFolders;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('U1', 'P/A/U1.pas', 10, 5),
    UnitOf('U2', 'P/A/U2.pas', 10, 10),
    UnitOf('U3', 'P/B/U3.pas', 3, 1)), False);
  Assert.AreEqual(20, mNodes[0].Total);
  Assert.AreEqual(15, mNodes[0].Documented);
  Assert.AreEqual(Double(75), mNodes[0].Percent, 0.001);
  Assert.IsFalse(mNodes[0].Complete);
  Assert.AreEqual(Double(50), mNodes[1].Percent, 0.001, 'Unit');
  Assert.AreEqual(Double(33.3), mNodes[3].Percent, 0.001, 'auf eine Stelle gerundet');
end;

procedure TTextDocFoldersTests.SumsNestedFolders;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('U1', 'R/A/X/U1.pas', 4, 1),
    UnitOf('U2', 'R/A/U2.pas', 4, 4),
    UnitOf('U3', 'R/B/U3.pas', 2, 2)), False);
  Assert.AreEqual('A', mNodes[0].Name);
  Assert.AreEqual(8, mNodes[0].Total, 'A mit Unterordner X');
  Assert.AreEqual(5, mNodes[0].Documented);
  Assert.AreEqual(Double(62.5), mNodes[0].Percent, 0.001);
  Assert.AreEqual(4, mNodes[1].Total, 'X');
  Assert.AreEqual(1, mNodes[1].Documented);
  Assert.IsTrue(mNodes[4].Complete, 'B');
end;

procedure TTextDocFoldersTests.EmptyFolderCountsAsComplete;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('U1', 'P/A/U1.pas', 0, 0),
    UnitOf('U2', 'P/B/U2.pas', 1, 0)), False);
  Assert.AreEqual(Double(100), mNodes[0].Percent, 0.001);
  Assert.IsTrue(mNodes[0].Complete);
  Assert.AreEqual(Double(100), TDocFolders.Percent(0, 0), 0.001);
end;

procedure TTextDocFoldersTests.CompactsFoldersWithOnlyOneSubfolder;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('U1', 'Pk/Source/Debug/Composition/U1.pas', 1, 1),
    UnitOf('U2', 'Pk/Source/Debug/Composition/U2.pas', 1, 1),
    UnitOf('U3', 'Pk/Other/U3.pas', 1, 1)), False);
  Assert.AreEqual('0:Other/;1:U3;0:Source/Debug/Composition/;1:U1;1:U2;', Outline(mNodes));
  Assert.AreEqual('Source/Debug/Composition', mNodes[2].Path);
end;

procedure TTextDocFoldersTests.UnitsWithoutFileGoToNoFolder;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('Ohne', '', 2, 1),
    UnitOf('U1', 'P/A/U1.pas', 1, 1),
    UnitOf('U2', 'P/B/U2.pas', 1, 1)), False);
  Assert.AreEqual(6, Integer(Length(mNodes)));
  Assert.IsTrue(mNodes[4].IsFolder);
  Assert.IsTrue(mNodes[4].NoFolder, 'zuletzt');
  Assert.AreEqual('', mNodes[4].Name);
  Assert.AreEqual('Ohne', mNodes[5].Name);
  Assert.AreEqual(4, mNodes[5].Parent);
  Assert.AreEqual(2, mNodes[4].Total);
  Assert.IsFalse(mNodes[0].NoFolder);
end;

procedure TTextDocFoldersTests.UnitsInCommonFolderStayOnTop;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('A', 'Src/A.pas', 1, 1),
    UnitOf('B', 'Src/Sub/B.pas', 1, 1)), False);
  Assert.AreEqual('0:Sub/;1:B;0:A;', Outline(mNodes));
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('A', 'Src/A.pas', 1, 1),
    UnitOf('B', 'Src/B.pas', 1, 1)), False);
  Assert.AreEqual('0:A;0:B;', Outline(mNodes), 'alle in einem Ordner');
end;

procedure TTextDocFoldersTests.IgnoresCaseOfFolders;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('U1', 'p/src/a/U1.pas', 1, 1),
    UnitOf('U2', 'P/Src/A/U2.pas', 1, 1),
    UnitOf('U3', 'P/Src/b/U3.pas', 1, 1)), False);
  Assert.AreEqual('0:a/;1:U1;1:U2;0:b/;1:U3;', Outline(mNodes));
end;

procedure TTextDocFoldersTests.HandlesDrivesAndAbsolutePaths;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('U1', 'C:\Work\P\A\U1.pas', 1, 1),
    UnitOf('U2', 'C:\Work\P\B\U2.pas', 1, 1)), False);
  Assert.AreEqual('0:A/;1:U1;0:B/;1:U2;', Outline(mNodes));
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('U1', '/home/p/A/U1.pas', 1, 1),
    UnitOf('U2', '../Other/U2.pas', 1, 1)), False);
  Assert.AreEqual('0:../Other/;1:U2;0:home/p/A/;1:U1;', Outline(mNodes), 'kein gemeinsamer Ordner');
end;

procedure TTextDocFoldersTests.OnlyUndocumentedHidesCompleteUnitsAndFolders;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('U1', 'P/A/U1.pas', 10, 5),
    UnitOf('U2', 'P/A/U2.pas', 10, 10),
    UnitOf('U3', 'P/B/U3.pas', 3, 3),
    UnitOf('U4', '', 1, 1)), True);
  Assert.AreEqual('0:A/;1:U1;', Outline(mNodes));
  Assert.AreEqual(20, mNodes[0].Total, 'Summen über alle Units des Ordners');
  Assert.AreEqual(15, mNodes[0].Documented);
  Assert.AreEqual(0, mNodes[1].Parent);
end;

procedure TTextDocFoldersTests.ShortensUnitNamesInFolder;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('Atlas.IDE.Debugger.Debug.Composition', 'P/Debug/A.pas', 1, 1),
    UnitOf('Atlas.IDE.Debugger.Debug.Internals.Profiler', 'P/Debug/B.pas', 1, 1),
    UnitOf('Atlas.IDE.Debugger.Shell.Module', 'P/Shell/C.pas', 1, 1),
    UnitOf('Atlas.IDE.Debugger.Shell.Texts', 'P/Shell/D.pas', 1, 1)), False);
  Assert.AreEqual('Atlas.IDE.Debugger.Debug.Composition', mNodes[1].Name, 'voller Name bleibt');
  Assert.AreEqual('…Composition', mNodes[1].ShortName);
  Assert.AreEqual('…Profiler', mNodes[2].ShortName);
  Assert.AreEqual('…Texts', mNodes[5].ShortName);
  Assert.AreEqual('Debug', mNodes[0].ShortName, 'Ordner wie Name');
end;

procedure TTextDocFoldersTests.ShortensSingleUnitByCommonPrefixOfAll;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('Atlas.IDE.Debugger.Debug.Composition', 'P/Debug/A.pas', 1, 1),
    UnitOf('Atlas.IDE.Debugger.Shell.Module', 'P/Shell/C.pas', 1, 1)), False);
  Assert.AreEqual('…Debug.Composition', mNodes[1].ShortName);
  Assert.AreEqual('…Shell.Module', mNodes[3].ShortName);
end;

procedure TTextDocFoldersTests.KeepsLastPartOfUnitName;
var
  mNodes: TArray<TDocFolderNode>;
begin
  mNodes := TDocFolders.Build(TArray<TDocFolderUnit>.Create(
    UnitOf('Atlas.Main', 'P/A/A.pas', 1, 1),
    UnitOf('Atlas.Main.Sub', 'P/A/B.pas', 1, 1),
    UnitOf('Other', 'P/B/C.pas', 1, 1)), False);
  Assert.AreEqual('…Main', mNodes[1].ShortName, 'höchstens bis vor den letzten Teil');
  Assert.AreEqual('…Main.Sub', mNodes[2].ShortName);
  Assert.AreEqual('Other', mNodes[4].ShortName, 'nichts gemeinsam: ungekürzt');
end;

procedure TTextDocFoldersTests.FolderOfUnifiesSeparators;
begin
  Assert.AreEqual('P/Src/A', TDocFolders.FolderOf('P\Src/A\U1.pas'));
  Assert.AreEqual('P/A', TDocFolders.FolderOf('./P/A/U.pas'));
  Assert.AreEqual('', TDocFolders.FolderOf('U.pas'));
  Assert.AreEqual('', TDocFolders.FolderOf(''));
end;

procedure TTextDocFoldersTests.EmptyInputGivesNoNodes;
begin
  Assert.AreEqual(0, Integer(Length(TDocFolders.Build(nil, False))));
end;

end.
