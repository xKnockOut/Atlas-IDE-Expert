unit Atlas.IDE.Build.PackageReload.View.Tests;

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
  Atlas.IDE.Build.PackageReload.View;

{ TAtlasPackageReloadViewTests }

procedure TAtlasPackageReloadViewTests.NameOfSplitsAtBothSeparators;
begin
  Assert.AreEqual('A.bpl', TAtlasPackageReloadView.NameOf('C:\x\A.bpl'));
  Assert.AreEqual('A.bpl', TAtlasPackageReloadView.NameOf('/x/A.bpl'));
  Assert.AreEqual('A.bpl', TAtlasPackageReloadView.NameOf('A.bpl'));
  Assert.AreEqual('', TAtlasPackageReloadView.NameOf(''));
end;

procedure TAtlasPackageReloadViewTests.OnlyBplIsAPackage;
begin
  Assert.IsTrue(TAtlasPackageReloadView.IsPackage('C:\o\Tools.bpl'));
  Assert.IsTrue(TAtlasPackageReloadView.IsPackage('C:\o\Tools.BPL'));
  Assert.IsFalse(TAtlasPackageReloadView.IsPackage('C:\o\App.exe'));
  Assert.IsFalse(TAtlasPackageReloadView.IsPackage('C:\o\.bpl'));
  Assert.IsFalse(TAtlasPackageReloadView.IsPackage(''));
end;

procedure TAtlasPackageReloadViewTests.FindsInstalledPackageIgnoringCaseAndFolder;
var
  mFiles: TArray<string>;
begin
  mFiles := TArray<string>.Create('C:\a\One.bpl', 'C:\b\Two.bpl');
  Assert.AreEqual(1, TAtlasPackageReloadView.FindIndex(mFiles, 'D:\out\two.BPL'));
  Assert.AreEqual(-1, TAtlasPackageReloadView.FindIndex(mFiles, 'D:\out\Three.bpl'));
  Assert.AreEqual(-1, TAtlasPackageReloadView.FindIndex(nil, 'Two.bpl'));
end;

procedure TAtlasPackageReloadViewTests.SkipNamesTheReason;
var
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  mFiles := TArray<string>.Create('C:\a\Tools.bpl', 'C:\a\Atlas.IDE.Base.bpl');
  Assert.AreEqual(Ord(TAtlasPackageReloadSkip.NotPackage),
    Ord(TAtlasPackageReloadView.Skip('C:\o\App.exe', mFiles, mIndex)));
  Assert.AreEqual(-1, mIndex);
  Assert.AreEqual(Ord(TAtlasPackageReloadSkip.NotInstalled),
    Ord(TAtlasPackageReloadView.Skip('C:\o\Other.bpl', mFiles, mIndex)));
  Assert.AreEqual(-1, mIndex);
  Assert.AreEqual(Ord(TAtlasPackageReloadSkip.None),
    Ord(TAtlasPackageReloadView.Skip('C:\o\tools.bpl', mFiles, mIndex)));
  Assert.AreEqual(0, mIndex);
  Assert.AreEqual(Ord(TAtlasPackageReloadSkip.AtlasItself),
    Ord(TAtlasPackageReloadView.Skip('C:\o\Atlas.IDE.Base.bpl', mFiles, mIndex)));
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
  mUsing := TAtlasPackageReloadView.FormsUsing(mForms, TArray<string>.Create('TMyGrid', 'TMyEdit'));
  Assert.AreEqual(2, Integer(Length(mUsing)));
  Assert.AreEqual('A.dfm', mUsing[0]);
  Assert.AreEqual('C.dfm', mUsing[1]);
  Assert.AreEqual(0, Integer(Length(TAtlasPackageReloadView.FormsUsing(mForms, nil))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPackageReloadViewTests);

end.
