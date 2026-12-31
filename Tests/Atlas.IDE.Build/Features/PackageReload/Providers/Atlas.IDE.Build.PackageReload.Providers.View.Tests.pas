unit Atlas.IDE.Build.PackageReload.Providers.View.Tests;

// Regeln für das Neuladen von Design-Packages (#534): Dateiname, Package-Erkennung, Auswahl des installierten
// Packages, Atlas selbst und die Formulare, die Komponenten daraus nutzen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasPackageReloadViewTests = class
  public
    [Test]
    procedure NameOfSplitsAtBothSeparators;
    [Test]
    procedure OnlyBplIsAPackage;
    [Test]
    procedure FindsInstalledPackageIgnoringCaseAndFolder;
    [Test]
    procedure SkipNamesTheReason;
    [Test]
    procedure FormsUsingMatchesComponentClasses;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.PackageReload.Contract,
  Atlas.IDE.Build.PackageReload.Providers.View;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasPackageReloadLogic;
begin
  Result := TAtlasPackageReloadView.Create;
end;

{ TAtlasPackageReloadViewTests }

procedure TAtlasPackageReloadViewTests.NameOfSplitsAtBothSeparators;
begin
  Assert.AreEqual('A.bpl', Logic.NameOf('C:\x\A.bpl'));
  Assert.AreEqual('A.bpl', Logic.NameOf('/x/A.bpl'));
  Assert.AreEqual('A.bpl', Logic.NameOf('A.bpl'));
  Assert.AreEqual('', Logic.NameOf(''));
end;

procedure TAtlasPackageReloadViewTests.OnlyBplIsAPackage;
begin
  Assert.IsTrue(Logic.IsPackage('C:\o\Tools.bpl'));
  Assert.IsTrue(Logic.IsPackage('C:\o\Tools.BPL'));
  Assert.IsFalse(Logic.IsPackage('C:\o\App.exe'));
  Assert.IsFalse(Logic.IsPackage('C:\o\.bpl'));
  Assert.IsFalse(Logic.IsPackage(''));
end;

procedure TAtlasPackageReloadViewTests.FindsInstalledPackageIgnoringCaseAndFolder;
var
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  mFiles := TArray<string>.Create('C:\a\One.bpl', 'C:\b\Two.bpl');
  Logic.Skip('D:\out\two.BPL', mFiles, mIndex);
  Assert.AreEqual(1, mIndex);
  Logic.Skip('D:\out\Three.bpl', mFiles, mIndex);
  Assert.AreEqual(-1, mIndex);
  Logic.Skip('Two.bpl', nil, mIndex);
  Assert.AreEqual(-1, mIndex);
end;

procedure TAtlasPackageReloadViewTests.SkipNamesTheReason;
var
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  mFiles := TArray<string>.Create('C:\a\Tools.bpl', 'C:\a\Atlas.IDE.Base.bpl');
  Assert.AreEqual(Ord(TAtlasPackageReloadSkip.NotPackage),
    Ord(Logic.Skip('C:\o\App.exe', mFiles, mIndex)));
  Assert.AreEqual(-1, mIndex);
  Assert.AreEqual(Ord(TAtlasPackageReloadSkip.NotInstalled),
    Ord(Logic.Skip('C:\o\Other.bpl', mFiles, mIndex)));
  Assert.AreEqual(-1, mIndex);
  Assert.AreEqual(Ord(TAtlasPackageReloadSkip.None),
    Ord(Logic.Skip('C:\o\tools.bpl', mFiles, mIndex)));
  Assert.AreEqual(0, mIndex);
  Assert.AreEqual(Ord(TAtlasPackageReloadSkip.AtlasItself),
    Ord(Logic.Skip('C:\o\Atlas.IDE.Base.bpl', mFiles, mIndex)));
  Assert.AreEqual(1, mIndex);
end;

procedure TAtlasPackageReloadViewTests.FormsUsingMatchesComponentClasses;
var
  mForms: TArray<TAtlasPackageReloadForm>;
  mUsing: TArray<string>;
begin
  SetLength(mForms, 3);
  mForms[0].Name := 'A.dfm';
  mForms[0].Classes := TArray<string>.Create('TButton', 'TMyGrid');
  mForms[1].Name := 'B.dfm';
  mForms[1].Classes := TArray<string>.Create('TButton');
  mForms[2].Name := 'C.dfm';
  mForms[2].Classes := TArray<string>.Create('tmygrid', 'TMyGrid');
  mUsing := Logic.FormsUsing(mForms, TArray<string>.Create('TMyGrid', 'TMyEdit'));
  Assert.AreEqual(2, Integer(Length(mUsing)));
  Assert.AreEqual('A.dfm', mUsing[0]);
  Assert.AreEqual('C.dfm', mUsing[1]);
  Assert.AreEqual(0, Integer(Length(Logic.FormsUsing(mForms, nil))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPackageReloadViewTests);

end.
