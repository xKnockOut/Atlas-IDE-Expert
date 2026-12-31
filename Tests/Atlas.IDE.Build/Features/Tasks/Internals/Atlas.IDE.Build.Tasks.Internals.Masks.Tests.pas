unit Atlas.IDE.Build.Tasks.Internals.Masks.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Internals.Masks;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskMasksTests = class
  private
    function Masks(const AText: string): TArray<string>;
  public
    [Test]
    procedure DefaultsAreSourceFiles;
    [Test]
    procedure RelativeBelowFolder;
    [Test]
    procedure RelativeAcceptsBothSeparatorsAndCase;
    [Test]
    procedure RelativeRejectsOutsideAndPrefixSibling;
    [Test]
    procedure RelativeRejectsEmptyFolderAndFolderItself;
    [Test]
    procedure EmptyMasksUseDefaults;
    [Test]
    procedure SourceFileMatchesDefaultsInSubfolder;
    [Test]
    procedure ProjectFileDoesNotMatchDefaults;
    [Test]
    procedure MaskLimitsToFolder;
    [Test]
    procedure ExcludeWins;
    [Test]
    procedure OnlyExcludesKeepDefaultsForInclude;
    [Test]
    procedure ExcludeInTrimmedText;
    [Test]
    procedure BlankMasksAreIgnored;
    [Test]
    procedure BackslashPathsMatch;
    [Test]
    procedure FileOutsideFolderNeverMatches;
    [Test]
    procedure NoFolderNeverMatches;
    [Test]
    procedure FolderNameTakesEverythingBelow;
  end;

implementation

const
  cDir = 'C:\Work\App';

{ TAtlasTaskMasksTests }

/// <summary>Masken aus einem Text, durch | getrennt; '' ergibt keine.</summary>
function TAtlasTaskMasksTests.Masks(const AText: string): TArray<string>;
var
  mStart, mIndex: Integer;
begin
  Result := nil;
  if AText = '' then
  begin
    Exit;
  end;
  mStart := 1;
  for mIndex := 1 to Length(AText) + 1 do
  begin
    if (mIndex > Length(AText)) or (AText[mIndex] = '|') then
    begin
      Result := Result + [Copy(AText, mStart, mIndex - mStart)];
      mStart := mIndex + 1;
    end;
  end;
end;

procedure TAtlasTaskMasksTests.DefaultsAreSourceFiles;
var
  mDefaults: TArray<string>;
begin
  mDefaults := TAtlasTaskMasks.Defaults;
  Assert.AreEqual(4, Integer(Length(mDefaults)));
  Assert.AreEqual('**/*.pas', mDefaults[0]);
  Assert.AreEqual('**/*.dpr', mDefaults[1]);
  Assert.AreEqual('**/*.dpk', mDefaults[2]);
  Assert.AreEqual('**/*.inc', mDefaults[3]);
end;

procedure TAtlasTaskMasksTests.RelativeBelowFolder;
var
  mRelative: string;
begin
  Assert.IsTrue(TAtlasTaskMasks.RelativeTo(cDir, 'C:\Work\App\Source\Unit1.pas', mRelative));
  Assert.AreEqual('source/unit1.pas', mRelative);
end;

procedure TAtlasTaskMasksTests.RelativeAcceptsBothSeparatorsAndCase;
var
  mRelative: string;
begin
  Assert.IsTrue(TAtlasTaskMasks.RelativeTo('c:/work/app/', 'C:\WORK\App\A.pas', mRelative));
  Assert.AreEqual('a.pas', mRelative);
end;

procedure TAtlasTaskMasksTests.RelativeRejectsOutsideAndPrefixSibling;
var
  mRelative: string;
begin
  Assert.IsFalse(TAtlasTaskMasks.RelativeTo(cDir, 'C:\Work\Other\A.pas', mRelative));
  Assert.AreEqual('', mRelative);
  Assert.IsFalse(TAtlasTaskMasks.RelativeTo(cDir, 'C:\Work\App2\A.pas', mRelative));
end;

procedure TAtlasTaskMasksTests.RelativeRejectsEmptyFolderAndFolderItself;
var
  mRelative: string;
begin
  Assert.IsFalse(TAtlasTaskMasks.RelativeTo('', 'C:\Work\App\A.pas', mRelative));
  Assert.IsFalse(TAtlasTaskMasks.RelativeTo(cDir, cDir, mRelative));
  Assert.IsFalse(TAtlasTaskMasks.RelativeTo(cDir, cDir + '\', mRelative));
end;

procedure TAtlasTaskMasksTests.EmptyMasksUseDefaults;
begin
  Assert.IsTrue(TAtlasTaskMasks.Matches(nil, cDir, 'C:\Work\App\Unit1.pas'));
  Assert.IsTrue(TAtlasTaskMasks.Matches(nil, cDir, 'C:\Work\App\App.dpr'));
  Assert.IsTrue(TAtlasTaskMasks.Matches(nil, cDir, 'C:\Work\App\Pkg.dpk'));
  Assert.IsTrue(TAtlasTaskMasks.Matches(nil, cDir, 'C:\Work\App\Source\Defs.inc'));
end;

procedure TAtlasTaskMasksTests.SourceFileMatchesDefaultsInSubfolder;
begin
  Assert.IsTrue(TAtlasTaskMasks.Matches(nil, cDir, 'C:\Work\App\Source\Deep\Unit1.PAS'));
end;

procedure TAtlasTaskMasksTests.ProjectFileDoesNotMatchDefaults;
begin
  Assert.IsFalse(TAtlasTaskMasks.Matches(nil, cDir, 'C:\Work\App\App.dproj'));
  Assert.IsFalse(TAtlasTaskMasks.Matches(nil, cDir, 'C:\Work\App\atlas.json'));
end;

procedure TAtlasTaskMasksTests.MaskLimitsToFolder;
var
  mMasks: TArray<string>;
begin
  mMasks := Masks('Packages/**/*.dpk|Packages/**/*.pas');
  Assert.IsTrue(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Packages\A\Source\X.pas'));
  Assert.IsTrue(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Packages\A\A.dpk'));
  Assert.IsFalse(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Tools\X.pas'));
  Assert.IsFalse(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Packages\A\A.dproj'));
end;

procedure TAtlasTaskMasksTests.ExcludeWins;
var
  mMasks: TArray<string>;
begin
  mMasks := Masks('**/*.pas|!**/*.Tests.pas|!Generated/**');
  Assert.IsTrue(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Source\Unit1.pas'));
  Assert.IsFalse(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Source\Unit1.Tests.pas'));
  Assert.IsFalse(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Generated\Unit1.pas'));
end;

procedure TAtlasTaskMasksTests.OnlyExcludesKeepDefaultsForInclude;
var
  mMasks: TArray<string>;
begin
  mMasks := Masks('!Generated/**');
  Assert.IsTrue(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Unit1.pas'));
  Assert.IsFalse(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Generated\Unit1.pas'));
  Assert.IsFalse(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\App.dproj'));
end;

procedure TAtlasTaskMasksTests.ExcludeInTrimmedText;
var
  mMasks: TArray<string>;
begin
  mMasks := Masks('  **/*.pas  |  ! Generated/**  ');
  Assert.IsTrue(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Unit1.pas'));
  Assert.IsFalse(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Generated\Unit1.pas'));
end;

procedure TAtlasTaskMasksTests.BlankMasksAreIgnored;
var
  mMasks: TArray<string>;
begin
  // Nur leere Einträge und ein einsames "!": gelten wie keine Maske, also die Vorgaben.
  mMasks := Masks(' |!| ');
  Assert.IsTrue(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Unit1.pas'));
  Assert.IsFalse(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\readme.md'));
end;

procedure TAtlasTaskMasksTests.BackslashPathsMatch;
var
  mMasks: TArray<string>;
begin
  mMasks := Masks('Source\Core\*.pas');
  Assert.IsTrue(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Source\Core\A.pas'));
  Assert.IsTrue(TAtlasTaskMasks.Matches(mMasks, 'C:/Work/App', 'C:/Work/App/Source/Core/A.pas'));
  Assert.IsFalse(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Source\Core\Deep\A.pas'));
end;

procedure TAtlasTaskMasksTests.FileOutsideFolderNeverMatches;
begin
  Assert.IsFalse(TAtlasTaskMasks.Matches(Masks('**'), cDir, 'C:\Elsewhere\A.pas'));
end;

procedure TAtlasTaskMasksTests.NoFolderNeverMatches;
begin
  Assert.IsFalse(TAtlasTaskMasks.Matches(nil, '', 'C:\Work\App\A.pas'));
end;

procedure TAtlasTaskMasksTests.FolderNameTakesEverythingBelow;
var
  mMasks: TArray<string>;
begin
  mMasks := Masks('Packages');
  Assert.IsTrue(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Packages\A\B.txt'));
  Assert.IsFalse(TAtlasTaskMasks.Matches(mMasks, cDir, 'C:\Work\App\Tools\B.txt'));
end;

end.
