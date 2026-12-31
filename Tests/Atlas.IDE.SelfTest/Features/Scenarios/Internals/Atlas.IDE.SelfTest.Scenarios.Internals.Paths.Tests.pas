unit Atlas.IDE.SelfTest.Scenarios.Internals.Paths.Tests;

// Tests für die Pfade eines Szenarios (#3638): das Projekt liegt relativ zur Szenariodatei, die Datei relativ zum
// Projekt, ohne Projekt relativ zur Szenariodatei; absolute Pfade bleiben, die Trenner sind die der Plattform.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioPathsTests = class
  public
    /// <summary>Projekt relativ zur Szenariodatei, Datei relativ zum Projekt.</summary>
    [Test]
    procedure ProjectAndFileAreRelativeToTheirFolders;
    /// <summary>Ohne Projekt liegt die Datei neben der Szenariodatei, ohne Dateinamen gibt es keinen Pfad.</summary>
    [Test]
    procedure WithoutProjectTheFileIsBesideTheScenarioFile;
    /// <summary>Ein absoluter Pfad bleibt, wie er ist.</summary>
    [Test]
    procedure AbsolutePathsStay;
    /// <summary>Rückwärtsstriche der Szenariodatei werden zu den Trennern der Plattform.</summary>
    [Test]
    procedure BackslashesBecomePlatformDelimiters;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.Paths;

/// <summary>Pfad mit / als Trenner, damit der Test auf jeder Plattform gleich liest.</summary>
function Slashed(const APath: string): string;
begin
  Result := StringReplace(APath, PathDelim, '/', [rfReplaceAll]);
end;

function Scenario(const AProject, AFile: string): TAtlasScenario;
begin
  Result := Default(TAtlasScenario);
  Result.SourceFile := 'Tests/Ide/Scenarios/smoke.json';
  Result.Project := AProject;
  Result.FileName := AFile;
end;

{ TAtlasScenarioPathsTests }

procedure TAtlasScenarioPathsTests.ProjectAndFileAreRelativeToTheirFolders;
var
  mScenario: TAtlasScenario;
begin
  mScenario := Scenario('../Demo/Demo.dproj', 'Source/Main.pas');
  Assert.AreEqual('Tests/Ide/Scenarios/../Demo/Demo.dproj', Slashed(TAtlasScenarioPaths.ProjectPath(mScenario)));
  Assert.AreEqual('Tests/Ide/Scenarios/../Demo/Source/Main.pas', Slashed(TAtlasScenarioPaths.FilePath(mScenario)));
end;

procedure TAtlasScenarioPathsTests.WithoutProjectTheFileIsBesideTheScenarioFile;
var
  mScenario: TAtlasScenario;
begin
  mScenario := Scenario('', 'Source/Main.pas');
  Assert.AreEqual('', Slashed(TAtlasScenarioPaths.ProjectPath(mScenario)));
  Assert.AreEqual('Tests/Ide/Scenarios/Source/Main.pas', Slashed(TAtlasScenarioPaths.FilePath(mScenario)));
  mScenario.FileName := '';
  Assert.AreEqual('', TAtlasScenarioPaths.FilePath(mScenario));
end;

procedure TAtlasScenarioPathsTests.AbsolutePathsStay;
var
  mScenario: TAtlasScenario;
begin
  mScenario := Scenario('', '/abs/Main.pas');
  Assert.AreEqual('/abs/Main.pas', Slashed(TAtlasScenarioPaths.FilePath(mScenario)));
  mScenario := Scenario('C:\Demo\Demo.dproj', 'Main.pas');
  Assert.AreEqual('C:/Demo/Demo.dproj', Slashed(TAtlasScenarioPaths.ProjectPath(mScenario)));
end;

procedure TAtlasScenarioPathsTests.BackslashesBecomePlatformDelimiters;
var
  mScenario: TAtlasScenario;
begin
  mScenario := Scenario('..\Demo\Demo.dproj', 'Source\Main.pas');
  Assert.AreEqual('Tests/Ide/Scenarios/../Demo/Source/Main.pas', Slashed(TAtlasScenarioPaths.FilePath(mScenario)));
  Assert.AreEqual(Pos('\', TAtlasScenarioPaths.FilePath(mScenario)) > 0, PathDelim = '\');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioPathsTests);

end.
