unit Atlas.IDE.Build.PathEditor.Providers.Folders.Tests;

// Ordnerprüfung des Pfad-Editors (#781) mit echten Dateien in einem eigenen Ordner.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.PathEditor.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasPathFoldersTests = class
  private
    FFolders: IAtlasPathFolders;
    FFolder: string;
    /// <summary>Legt eine leere Datei AName im Ordner an.</summary>
    procedure Touch(const AName: string);
  public
    /// <summary>Eigener leerer Ordner.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt ihn weg.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>.pas zählt als Quelltext, .dcu und .dcp als Übersetztes, anderes und Unterordner gar nicht.</summary>
    [Test]
    procedure CountsByExtension;
    /// <summary>Ein leerer Ordner gibt es, er enthält nichts.</summary>
    [Test]
    procedure EmptyFolderExists;
    /// <summary>Ohne Ordner ist alles leer.</summary>
    [Test]
    procedure MissingFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Build.Framework.Paths.Contract,
  Atlas.IDE.Build.PathEditor.Providers.Folders;

{ TAtlasPathFoldersTests }

procedure TAtlasPathFoldersTests.Setup;
begin
  FFolders := TAtlasPathFolders.Create;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasPathFolders_' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAtlasPathFoldersTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolders := nil;
  FFolder := '';
end;

procedure TAtlasPathFoldersTests.Touch(const AName: string);
begin
  TFile.WriteAllText(TPath.Combine(FFolder, AName), '');
end;

procedure TAtlasPathFoldersTests.CountsByExtension;
var
  mFacts: TAtlasPathFolderFacts;
begin
  Touch('A.pas');
  Touch('B.PAS');
  Touch('C.pasx');
  Touch('A.dcu');
  Touch('P.dcp');
  Touch('Q.txt');
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Sub'));
  Touch('Sub' + PathDelim + 'D.pas');
  mFacts := FFolders.Probe(FFolder);
  Assert.IsTrue(mFacts.Exists);
  Assert.AreEqual(2, mFacts.Sources);
  Assert.AreEqual(2, mFacts.Binaries);
end;

procedure TAtlasPathFoldersTests.EmptyFolderExists;
var
  mFacts: TAtlasPathFolderFacts;
begin
  mFacts := FFolders.Probe(FFolder);
  Assert.IsTrue(mFacts.Exists);
  Assert.AreEqual(0, mFacts.Sources + mFacts.Binaries);
end;

procedure TAtlasPathFoldersTests.MissingFolder;
var
  mFacts: TAtlasPathFolderFacts;
begin
  mFacts := FFolders.Probe(TPath.Combine(FFolder, 'Fehlt'));
  Assert.IsFalse(mFacts.Exists);
  Assert.AreEqual(0, mFacts.Sources + mFacts.Binaries);
end;

end.
