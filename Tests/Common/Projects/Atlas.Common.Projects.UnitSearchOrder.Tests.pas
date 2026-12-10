unit Atlas.Common.Projects.UnitSearchOrder.Tests;

// Tests für die Suchreihenfolge des Compilers (#1016, #2624): die Ordner in der Reihenfolge Projektordner, Suchpfade,
// DCU-Ausgabe, Bibliothek; die Namen, unter denen der Compiler sucht (Namespaces, Unit-Aliase); alle Fundorte mit
// Rolle des Ordners; Ordner mit offenem Makro. Das Dateisystem ist gefälscht.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Projects.UnitListings,
  Atlas.Common.Projects.UnitSearchOrder;

type
  [TestFixture]
  TUnitSearchOrderTests = class
  private
    FListings: TUnitFolderListings;
    FOrder: TUnitSearchOrder;
    procedure Open(const ASearchPaths: TArray<string>);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FoldersFollowTheOrderOfTheCompiler;
    [Test]
    procedure CandidatesAddNamespacesAndAliases;
    [Test]
    procedure HitsNameEveryFolderWithItsRole;
    [Test]
    procedure InFoldersAsksForAnyVersion;
    [Test]
    procedure OpenMacroFoldersAreNamed;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Projects.Contract.UnitSources;

function FilesIn(const AFolder: string): TArray<string>;
begin
  Result := nil;
  if SameText(AFolder, 'C:\P\Src') then
  begin
    Result := TArray<string>.Create('C:\P\Src\Kunden.pas');
  end
  else if SameText(AFolder, 'C:\BDS\lib') then
  begin
    Result := TArray<string>.Create('C:\BDS\lib\Kunden.dcu', 'C:\BDS\lib\System.SysUtils.dcu',
      'C:\BDS\lib\Winapi.Windows.dcu');
  end;
end;

{ TUnitSearchOrderTests }

procedure TUnitSearchOrderTests.Setup;
begin
  FListings := nil;
  FOrder := nil;
end;

procedure TUnitSearchOrderTests.TearDown;
begin
  FOrder.Free;
  FListings.Free;
end;

procedure TUnitSearchOrderTests.Open(const ASearchPaths: TArray<string>);
var
  mSetup: TUnitLookupSetup;
begin
  mSetup := Default(TUnitLookupSetup);
  mSetup.Project.FileName := 'C:\P\App.dproj';
  mSetup.Project.SearchPaths := ASearchPaths;
  mSetup.Project.Namespaces := TArray<string>.Create('System', 'Vcl');
  mSetup.Project.Properties := [TPair<string, string>.Create('DCC_DcuOutput', 'C:\P\Out')];
  mSetup.LibraryPaths := TArray<string>.Create('C:\BDS\lib');
  mSetup.LibraryKnown := True;
  mSetup.ListFiles :=
    function(AFolder: string): TArray<string>
    begin
      Result := FilesIn(AFolder);
    end;
  FListings := TUnitFolderListings.Create(mSetup.ListFiles);
  FOrder := TUnitSearchOrder.Create(mSetup, FListings);
end;

procedure TUnitSearchOrderTests.FoldersFollowTheOrderOfTheCompiler;
begin
  Open(TArray<string>.Create('C:\P\Src'));
  Assert.AreEqual('C:\P|C:\P\Src|C:\P\Out|C:\BDS\lib', string.Join('|', FOrder.Folders));
end;

procedure TUnitSearchOrderTests.CandidatesAddNamespacesAndAliases;
var
  mNames: string;
begin
  Open(nil);
  mNames := '|' + string.Join('|', FOrder.Candidates('SysUtils')) + '|';
  Assert.IsTrue(mNames.Contains('|SysUtils|'), 'der Name selbst');
  Assert.IsTrue(mNames.Contains('|System.SysUtils|'), 'Namespace System davor');
  mNames := '|' + string.Join('|', FOrder.Candidates('WinTypes')) + '|';
  Assert.IsTrue(mNames.Contains('|Winapi.Windows|'), 'Unit-Alias');
end;

procedure TUnitSearchOrderTests.HitsNameEveryFolderWithItsRole;
var
  mHits: TUnitHits;
begin
  Open(TArray<string>.Create('C:\P\Src'));
  mHits := FOrder.Hits('Kunden');
  Assert.AreEqual(2, Integer(Length(mHits)));
  Assert.AreEqual(Ord(TUnitHitOrigin.SearchPath), Ord(mHits[0].Origin));
  Assert.AreEqual('C:\P\Src', mHits[0].Folder);
  Assert.IsTrue(mHits[0].Source.Exists);
  Assert.IsFalse(mHits[0].Compiled.Exists);
  Assert.AreEqual(Ord(TUnitHitOrigin.Library_), Ord(mHits[1].Origin));
  Assert.IsTrue(mHits[1].Compiled.Exists);
  Assert.IsFalse(mHits[1].Source.Exists);
  Assert.AreEqual(0, Integer(Length(FOrder.Hits('Gibt.Es.Nicht'))));
end;

procedure TUnitSearchOrderTests.InFoldersAsksForAnyVersion;
begin
  Open(TArray<string>.Create('C:\P\Src'));
  Assert.IsTrue(FOrder.InFolders(TArray<string>.Create('Gibt.Es.Nicht', 'Kunden')));
  Assert.IsFalse(FOrder.InFolders(TArray<string>.Create('Gibt.Es.Nicht')));
end;

procedure TUnitSearchOrderTests.OpenMacroFoldersAreNamed;
begin
  Open(TArray<string>.Create('$(Lib)\Src', 'C:\P\Src'));
  Assert.AreEqual('$(Lib)\Src', string.Join('|', FOrder.OpenFolders));
  Assert.AreEqual(2, Integer(Length(FOrder.Hits('Kunden'))), 'die übrigen Ordner werden gelesen');
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitSearchOrderTests);

end.
