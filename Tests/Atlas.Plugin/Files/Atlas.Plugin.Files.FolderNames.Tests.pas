unit Atlas.Plugin.Files.FolderNames.Tests;

// Tests für den Ordnernamen zu einem Quellordner (TAtlasFolderNames).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasFolderNamesTests = class
  public
    [Test]
    procedure BelowIsStableAndDistinct;
    [Test]
    procedure LongNamesAreCut;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.FolderNames;

{ TAtlasFolderNamesTests }

procedure TAtlasFolderNamesTests.BelowIsStableAndDistinct;
var
  mBase, mFirst, mParent: string;
begin
  mBase := TPath.GetTempPath;
  mParent := TPath.Combine(mBase, 'a');
  mFirst := TAtlasFolderNames.Below(mBase, TPath.Combine(mParent, 'Projekt'));
  Assert.AreEqual(mFirst, TAtlasFolderNames.Below(mBase,
    IncludeTrailingPathDelimiter(TPath.Combine(mParent, 'PROJEKT'))), True, 'gleicher Ordner, andere Schreibweise');
  Assert.AreNotEqual(mFirst, TAtlasFolderNames.Below(mBase, TPath.Combine(mBase, 'b' + PathDelim + 'Projekt')),
    'gleicher Name, anderer Ordner');
  Assert.StartsWith(IncludeTrailingPathDelimiter(mBase) + 'Projekt-', mFirst);
end;

procedure TAtlasFolderNamesTests.LongNamesAreCut;
begin
  Assert.AreEqual(30, TAtlasFolderNames.Below('', PathDelim + StringOfChar('x', 40)).LastIndexOf('-') - 1);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFolderNamesTests);

end.
