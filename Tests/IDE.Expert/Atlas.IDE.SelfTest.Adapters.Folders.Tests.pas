unit Atlas.IDE.SelfTest.Adapters.Folders.Tests;

// Tests für die Suche nach dem Ordner der Szenarien im Selbsttest (#3638): Vorgabe aus der Umgebung, Ordner neben
// der Projektgruppe, in einem Elternordner, ohne Treffer.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestFoldersTests = class
  public
    /// <summary>Eine Vorgabe gilt, ohne dass die Suche etwas prüft.</summary>
    [Test]
    procedure OverrideWins;
    /// <summary>Der Ordner liegt neben der Projektgruppe.</summary>
    [Test]
    procedure FindsFolderNextToGroup;
    /// <summary>Liegt die Gruppe in einem Unterordner, findet die Suche den Ordner weiter oben.</summary>
    [Test]
    procedure FindsFolderInParent;
    /// <summary>Die Gruppe selbst geht vor ihren Projekten; ohne Gruppendatei zählen die Projekte.</summary>
    [Test]
    procedure PrefersGroupOverProjects;
    /// <summary>Ohne Ordner, ohne Gruppe oder ohne Abfrage ist das Ergebnis leer.</summary>
    [Test]
    procedure NothingFoundIsEmpty;
    /// <summary>Die Suche steigt nicht endlos: Weiter als cParentLevels geht sie nicht.</summary>
    [Test]
    procedure StopsAfterParentLevels;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Adapters.Folders;

/// <summary>Pfad aus Teilen mit den Trennern der Plattform.</summary>
function P(const AParts: array of string): string;
var
  mPart: string;
begin
  Result := '';
  for mPart in AParts do
  begin
    Result := Result + PathDelim + mPart;
  end;
end;

/// <summary>Abfrage, die nur AFolder kennt.</summary>
function Only(const AFolder: string): TAtlasSelfTestFolderExists;
begin
  Result :=
    function(const APath: string): Boolean
    begin
      Result := APath = AFolder;
    end;
end;

procedure TAtlasSelfTestFoldersTests.OverrideWins;
begin
  Assert.AreEqual(P(['x']), TAtlasSelfTestFolders.ScenarioFolder(P(['x']), [P(['a', 'G.groupproj'])], Only('')));
end;

procedure TAtlasSelfTestFoldersTests.FindsFolderNextToGroup;
var
  mFolder: string;
begin
  mFolder := P(['repo', 'Tests', 'Ide', 'Scenarios']);
  Assert.AreEqual(mFolder, TAtlasSelfTestFolders.ScenarioFolder('', [P(['repo', 'Atlas.groupproj'])], Only(mFolder)));
end;

procedure TAtlasSelfTestFoldersTests.FindsFolderInParent;
var
  mFolder: string;
begin
  mFolder := P(['repo', 'Tests', 'Ide', 'Scenarios']);
  Assert.AreEqual(mFolder,
    TAtlasSelfTestFolders.ScenarioFolder('', [P(['repo', 'Packages', 'Atlas.groupproj'])], Only(mFolder)));
end;

procedure TAtlasSelfTestFoldersTests.PrefersGroupOverProjects;
var
  mGroupFolder, mProjectFolder: string;
begin
  mGroupFolder := P(['g', 'Tests', 'Ide', 'Scenarios']);
  mProjectFolder := P(['p', 'Tests', 'Ide', 'Scenarios']);
  Assert.AreEqual(mGroupFolder, TAtlasSelfTestFolders.ScenarioFolder('',
    [P(['g', 'A.groupproj']), P(['p', 'P.dproj'])],
    function(const APath: string): Boolean
    begin
      Result := (APath = mGroupFolder) or (APath = mProjectFolder);
    end));
  Assert.AreEqual(mProjectFolder, TAtlasSelfTestFolders.ScenarioFolder('',
    [P(['g', 'A.groupproj']), P(['p', 'P.dproj'])], Only(mProjectFolder)));
end;

procedure TAtlasSelfTestFoldersTests.NothingFoundIsEmpty;
begin
  Assert.AreEqual('', TAtlasSelfTestFolders.ScenarioFolder('', [P(['repo', 'A.groupproj'])], Only('')));
  Assert.AreEqual('', TAtlasSelfTestFolders.ScenarioFolder('', nil, Only('x')));
  Assert.AreEqual('', TAtlasSelfTestFolders.ScenarioFolder('', [P(['repo', 'A.groupproj'])], nil));
end;

procedure TAtlasSelfTestFoldersTests.StopsAfterParentLevels;
var
  mFolder: string;
begin
  // Vier Ordner über der Gruppe ist eine Ebene zu weit.
  mFolder := P(['top', 'Tests', 'Ide', 'Scenarios']);
  Assert.AreEqual('', TAtlasSelfTestFolders.ScenarioFolder('', [P(['top', 'a', 'b', 'c', 'd', 'A.groupproj'])],
    Only(mFolder)));
  Assert.AreEqual(mFolder, TAtlasSelfTestFolders.ScenarioFolder('', [P(['top', 'a', 'b', 'c', 'A.groupproj'])],
    Only(mFolder)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelfTestFoldersTests);

end.
