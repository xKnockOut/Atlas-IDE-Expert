unit Atlas.Common.Projects.GroupOrder.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TGroupOrderTests = class
  public
    [Test]
    procedure ReadsMembersInFileOrderWithDependencies;
    [Test]
    procedure CorrectGroupHasNoFinding;
    [Test]
    procedure PackageAfterItsUserIsWrongOrder;
    [Test]
    procedure DeclaredDependencyCoversOrder;
    [Test]
    procedure PackageBeforeItsUserNeedsNoDependency;
    [Test]
    procedure PackageOutsideTheGroupIsIgnored;
    [Test]
    procedure CycleNamesItsPath;
    [Test]
    procedure BuildOrderPutsNeededProjectsFirst;
    [Test]
    procedure BuildOrderEndsWithCycle;
    [Test]
    procedure NeededProjectsNamesDirectOnes;
    [Test]
    procedure LoadReadsRequiresOfPackages;
    [Test]
    procedure LoadReadsDcpReferencesAndRuntimePackages;
    [Test]
    procedure LoadKeepsGoingWithUnreadableProject;
    [Test]
    procedure AddsDependencyToEmptyElement;
    [Test]
    procedure AddsDependencyToList;
    [Test]
    procedure AddsDependencyWithoutElement;
    [Test]
    procedure ExistingDependencyIsNotAddedTwice;
    [Test]
    procedure UnknownProjectChangesNothing;
    [Test]
    procedure InvalidXmlRaisesProjectError;
    [Test]
    procedure AddsDependencyWithXmlCharacters;
    [Test]
    procedure SimilarDependencyNameIsNoDuplicate;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.GroupOrder;

const
  cGroupFile = 'C:\Work\Grp\Grp.groupproj';

function Group(const AItems: array of string): string;
var
  mItem: string;
begin
  Result := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><ItemGroup>';
  for mItem in AItems do
  begin
    Result := Result + mItem;
  end;
  Result := Result + '</ItemGroup></Project>';
end;

function Item(const AInclude, ADependencies: string): string;
begin
  Result := '<Projects Include="' + AInclude + '"><Dependencies>' + ADependencies + '</Dependencies></Projects>';
end;

/// <summary>Mitglied ohne Dateien: Package AName, das AUses nutzt.</summary>
function Member(const AName: string; const AUses: array of string;
  const ADependencies: array of string): TGroupMember;
var
  mText: string;
begin
  Result := Default(TGroupMember);
  Result.FileName := 'C:\Work\Grp\' + AName + '.dproj';
  Result.Include := AName + '.dproj';
  Result.PackageName := AName;
  for mText in AUses do
  begin
    Result.UsedPackages := Result.UsedPackages + [mText];
  end;
  for mText in ADependencies do
  begin
    Result.Dependencies := Result.Dependencies + ['C:\Work\Grp\' + mText + '.dproj'];
  end;
end;

procedure TGroupOrderTests.ReadsMembersInFileOrderWithDependencies;
var
  mMembers: TArray<TGroupMember>;
begin
  mMembers := TGroupOrder.Read(cGroupFile, Group([Item('Common.dproj', ''),
    Item('Tools\Win.dproj', 'Common.dproj'), '<Projects Include="Readme.txt"/>']));
  Assert.AreEqual(2, Integer(Length(mMembers)));
  Assert.AreEqual('C:\Work\Grp\Common.dproj', mMembers[0].FileName);
  Assert.AreEqual('C:\Work\Grp\Tools\Win.dproj', mMembers[1].FileName);
  Assert.AreEqual(0, Integer(Length(mMembers[0].Dependencies)));
  Assert.AreEqual(1, Integer(Length(mMembers[1].Dependencies)));
  Assert.AreEqual('C:\Work\Grp\Common.dproj', mMembers[1].Dependencies[0]);
end;

procedure TGroupOrderTests.CorrectGroupHasNoFinding;
begin
  Assert.AreEqual(0, Integer(Length(TGroupOrder.Check([Member('Common', [], []),
    Member('Windows', ['Common'], []), Member('Base', ['Common', 'Windows'], [])]))));
end;

procedure TGroupOrderTests.PackageAfterItsUserIsWrongOrder;
var
  mFindings: TArray<TGroupOrderFinding>;
begin
  mFindings := TGroupOrder.Check([Member('Windows', ['Common'], []), Member('Common', [], [])]);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Kind = TGroupOrderKind.WrongOrder);
  Assert.AreEqual('C:\Work\Grp\Windows.dproj', mFindings[0].Project);
  Assert.AreEqual('C:\Work\Grp\Common.dproj', mFindings[0].Package);
end;

procedure TGroupOrderTests.DeclaredDependencyCoversOrder;
begin
  Assert.AreEqual(0, Integer(Length(TGroupOrder.Check([Member('Windows', ['Common'], ['Common']),
    Member('Common', [], [])]))));
end;

procedure TGroupOrderTests.PackageBeforeItsUserNeedsNoDependency;
begin
  Assert.AreEqual(0, Integer(Length(TGroupOrder.Check([Member('Common', [], []),
    Member('Windows', ['common'], [])]))));
end;

procedure TGroupOrderTests.PackageOutsideTheGroupIsIgnored;
begin
  Assert.AreEqual(0, Integer(Length(TGroupOrder.Check([Member('Windows', ['rtl', 'vcl'], [])]))));
end;

procedure TGroupOrderTests.BuildOrderPutsNeededProjectsFirst;
var
  mOrder: TArray<string>;
begin
  // App braucht Win (genutztes Package), Win braucht Common (eingetragen); Tools braucht nichts und behält seinen
  // Platz hinter App.
  mOrder := TGroupOrder.BuildOrder([Member('App', ['Win', 'rtl'], []), Member('Tools', [], []),
    Member('Win', [], ['Common']), Member('Common', [], [])]);
  Assert.AreEqual('C:\Work\Grp\Common.dproj;C:\Work\Grp\Win.dproj;C:\Work\Grp\App.dproj;' +
    'C:\Work\Grp\Tools.dproj', string.Join(';', mOrder));
end;

procedure TGroupOrderTests.BuildOrderEndsWithCycle;
begin
  Assert.AreEqual(2, Integer(Length(TGroupOrder.BuildOrder([Member('A', ['B'], []), Member('B', ['A'], [])]))),
    'jedes Projekt genau einmal');
end;

procedure TGroupOrderTests.NeededProjectsNamesDirectOnes;
var
  mMembers: TArray<TGroupMember>;
begin
  mMembers := [Member('App', ['Win', 'rtl'], []), Member('Win', [], ['Common']), Member('Common', [], [])];
  Assert.AreEqual('C:\Work\Grp\Win.dproj', string.Join(';', TGroupOrder.NeededProjects(mMembers,
    'c:\work\grp\App.dproj')));
  Assert.AreEqual('C:\Work\Grp\Common.dproj', string.Join(';', TGroupOrder.NeededProjects(mMembers,
    'C:\Work\Grp\Win.dproj')));
  Assert.AreEqual(0, Integer(Length(TGroupOrder.NeededProjects(mMembers, 'C:\Work\Grp\Common.dproj'))));
  Assert.AreEqual(0, Integer(Length(TGroupOrder.NeededProjects(mMembers, 'C:\Work\Grp\Fremd.dproj'))));
end;

procedure TGroupOrderTests.CycleNamesItsPath;
var
  mFindings: TArray<TGroupOrderFinding>;
  mCycles: Integer;
  mFinding: TGroupOrderFinding;
begin
  mFindings := TGroupOrder.Check([Member('A', ['B'], []), Member('B', ['C'], []), Member('C', ['A'], [])]);
  mCycles := 0;
  for mFinding in mFindings do
  begin
    if mFinding.Kind = TGroupOrderKind.Cycle then
    begin
      Inc(mCycles);
      Assert.AreEqual(4, Integer(Length(mFinding.Cycle)));
      Assert.AreEqual(mFinding.Cycle[0], mFinding.Cycle[3]);
    end;
  end;
  Assert.AreEqual(1, mCycles);
end;

const
  cProject = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>%s</MainSource>%s</PropertyGroup></Project>';

function ProjectText(const AMain, AExtra: string): string;
begin
  Result := Format(cProject, [AMain, AExtra]);
end;

function Reader(const AFiles: array of string): TGroupReadText;
var
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mFiles, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    mFiles[mIndex] := AFiles[mIndex];
  end;
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    var
      mAt: Integer;
    begin
      Result := False;
      AText := '';
      mAt := 0;
      while mAt < Length(mFiles) do
      begin
        if SameText(mFiles[mAt], AFileName) then
        begin
          AText := mFiles[mAt + 1];
          Result := True;
        end;
        Inc(mAt, 2);
      end;
    end;
end;

procedure TGroupOrderTests.LoadReadsRequiresOfPackages;
var
  mMembers: TArray<TGroupMember>;
begin
  mMembers := TGroupOrder.Load(cGroupFile, Reader([cGroupFile, Group([Item('Win.dproj', ''),
    Item('Common.dproj', '')]), 'C:\Work\Grp\Win.dproj', ProjectText('Win.dpk', ''), 'C:\Work\Grp\Win.dpk',
    'package Win; requires rtl, Common; end.', 'C:\Work\Grp\Common.dproj', ProjectText('Common.dpk', ''),
    'C:\Work\Grp\Common.dpk', 'package Common; requires rtl; end.']));
  Assert.AreEqual(2, Integer(Length(mMembers)));
  Assert.AreEqual('Win', mMembers[0].PackageName);
  Assert.AreEqual('Common', mMembers[1].PackageName);
  Assert.AreEqual(2, Integer(Length(mMembers[0].UsedPackages)));
  Assert.AreEqual(1, Integer(Length(TGroupOrder.Check(mMembers))));
end;

procedure TGroupOrderTests.LoadReadsDcpReferencesAndRuntimePackages;
var
  mMembers: TArray<TGroupMember>;
begin
  mMembers := TGroupOrder.Load(cGroupFile, Reader([cGroupFile, Group([Item('App.dproj', '')]),
    'C:\Work\Grp\App.dproj', ProjectText('App.dpr', '<DCC_UsePackage>Common;vcl;$(DCC_UsePackage)</DCC_UsePackage>'),
    'C:\Work\Grp\App.dpr', 'program App; begin end.']));
  Assert.AreEqual('', mMembers[0].PackageName);
  Assert.IsTrue(Length(mMembers[0].UsedPackages) >= 2);
  Assert.AreEqual('Common', mMembers[0].UsedPackages[0]);
end;

procedure TGroupOrderTests.LoadKeepsGoingWithUnreadableProject;
var
  mMembers: TArray<TGroupMember>;
begin
  mMembers := TGroupOrder.Load(cGroupFile, Reader([cGroupFile, Group([Item('Gone.dproj', ''),
    Item('Bad.dproj', '')]), 'C:\Work\Grp\Bad.dproj', '<Project>']));
  Assert.AreEqual(2, Integer(Length(mMembers)));
  Assert.AreEqual(0, Integer(Length(mMembers[0].UsedPackages)));
  Assert.AreEqual(0, Integer(Length(mMembers[1].UsedPackages)));
end;

procedure TGroupOrderTests.AddsDependencyToEmptyElement;
var
  mText: string;
begin
  mText := '<ItemGroup><Projects Include="Win.dproj"><Dependencies/></Projects></ItemGroup>';
  Assert.IsTrue(TGroupOrder.AddDependency(mText, 'Win.dproj', 'Common.dproj'));
  Assert.AreEqual('<ItemGroup><Projects Include="Win.dproj"><Dependencies>Common.dproj</Dependencies></Projects>' +
    '</ItemGroup>', mText);
end;

procedure TGroupOrderTests.AddsDependencyToList;
var
  mText: string;
begin
  mText := '<Projects Include="A.dproj"><Dependencies/></Projects><Projects Include="Win.dproj">' +
    '<Dependencies>Rtl.dproj</Dependencies></Projects>';
  Assert.IsTrue(TGroupOrder.AddDependency(mText, 'Win.dproj', 'Common.dproj'));
  Assert.AreEqual('<Projects Include="A.dproj"><Dependencies/></Projects><Projects Include="Win.dproj">' +
    '<Dependencies>Rtl.dproj;Common.dproj</Dependencies></Projects>', mText);
end;

procedure TGroupOrderTests.AddsDependencyWithoutElement;
var
  mText: string;
begin
  mText := '<Projects Include="Win.dproj"></Projects>';
  Assert.IsTrue(TGroupOrder.AddDependency(mText, 'Win.dproj', 'Common.dproj'));
  Assert.AreEqual('<Projects Include="Win.dproj"><Dependencies>Common.dproj</Dependencies></Projects>', mText);
end;

procedure TGroupOrderTests.ExistingDependencyIsNotAddedTwice;
var
  mText, mBefore: string;
begin
  mText := '<Projects Include="Win.dproj"><Dependencies>Common.dproj</Dependencies></Projects>';
  mBefore := mText;
  Assert.IsFalse(TGroupOrder.AddDependency(mText, 'Win.dproj', 'Common.dproj'));
  Assert.AreEqual(mBefore, mText);
end;

procedure TGroupOrderTests.UnknownProjectChangesNothing;
var
  mText, mBefore: string;
begin
  mText := '<Projects Include="A.dproj"><Dependencies/></Projects>';
  mBefore := mText;
  Assert.IsFalse(TGroupOrder.AddDependency(mText, 'B.dproj', 'Common.dproj'));
  Assert.AreEqual(mBefore, mText);
end;

procedure TGroupOrderTests.InvalidXmlRaisesProjectError;
begin
  Assert.WillRaise(
    procedure
    begin
      TGroupOrder.Read(cGroupFile, '<Project><ItemGroup>');
    end, EProjectError);
end;

procedure TGroupOrderTests.AddsDependencyWithXmlCharacters;
var
  mText: string;
begin
  // Pfade stehen in der .groupproj als XML (#4546).
  mText := '<Projects Include="R&amp;D\Win.dproj"><Dependencies/></Projects>';
  Assert.IsTrue(TGroupOrder.AddDependency(mText, 'R&D\Win.dproj', 'R&D\Common.dproj'));
  Assert.AreEqual('<Projects Include="R&amp;D\Win.dproj"><Dependencies>R&amp;D\Common.dproj</Dependencies></Projects>',
    mText);
  Assert.IsFalse(TGroupOrder.AddDependency(mText, 'R&D\Win.dproj', 'R&D\Common.dproj'));
end;

procedure TGroupOrderTests.SimilarDependencyNameIsNoDuplicate;
var
  mText: string;
begin
  // CoreLib.dproj ist nicht Lib.dproj (#4586).
  mText := '<Projects Include="Win.dproj"><Dependencies>CoreLib.dproj</Dependencies></Projects>';
  Assert.IsTrue(TGroupOrder.AddDependency(mText, 'Win.dproj', 'Lib.dproj'));
  Assert.AreEqual('<Projects Include="Win.dproj"><Dependencies>CoreLib.dproj;Lib.dproj</Dependencies></Projects>', mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TGroupOrderTests);

end.
