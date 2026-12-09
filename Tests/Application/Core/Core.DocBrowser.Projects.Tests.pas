unit Core.DocBrowser.Projects.Tests;

// Projekte im Baum des Doku-Fensters (#2430): Units je Projekt in der Reihenfolge des Baums, eine Unit mehrerer
// Projekte unter jedem, Abdeckung je Projekt; Umfang ändert sich mit Projekten und Dateien.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDocTreeProjectsTests = class
  public
    /// <summary>Zwei Projekte mit einer gemeinsamen Unit: Units und Abdeckung je Projekt.</summary>
    [Test]
    procedure UnitsAndCoveragePerProject;
    /// <summary>Projekt ohne Datei fällt weg; ohne Projekte ein leeres "projects".</summary>
    [Test]
    procedure ProjectWithoutFileIsSkipped;
    /// <summary>Andere Projekte oder Dateien ergeben einen anderen Umfang.</summary>
    [Test]
    procedure ScopeFollowsProjectsAndFiles;
    /// <summary>Das erwartete Projekt muss unter den geladenen stehen; ohne Erwartung oder ohne Projekte passt es.
    /// </summary>
    [Test]
    procedure ContainsExpectedProject;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Core.DocBrowser.Projects;

const
  cTree = '{"units":[' +
    '{"name":"Gemeinsam","total":4,"documented":2},' +
    '{"name":"NurA","total":2,"documented":2},' +
    '{"name":"NurB","total":4,"documented":0}]}';

function Project(const AFileName: string; const AFiles: TArray<string>): TDocTreeProject;
begin
  Result := Default(TDocTreeProject);
  Result.FileName := AFileName;
  Result.Name := ChangeFileExt(ExtractFileName(AFileName), '');
  Result.Files := AFiles;
end;

/// <summary>Baum cTree mit den Projekten AProjects als Text.</summary>
function TreeWith(const AProjects: TArray<TDocTreeProject>): string;
var
  mTree: TJSONObject;
begin
  mTree := TJSONObject.ParseJSONValue(cTree) as TJSONObject;
  try
    TDocTreeProjects.AddTo(mTree, AProjects);
    Result := mTree.ToJSON([]);
  finally
    mTree.Free;
  end;
end;

procedure TDocTreeProjectsTests.UnitsAndCoveragePerProject;
var
  mText: string;
begin
  mText := TreeWith(TArray<TDocTreeProject>.Create(
    Project('C:\A\ProjA.dproj', TArray<string>.Create('C:\A\NurA.pas', 'C:\G\Gemeinsam.pas', 'C:\A\Fremd.pas')),
    Project('C:\B\ProjB.dproj', TArray<string>.Create('C:\B\NurB.pas', 'C:\G\Gemeinsam.pas'))));
  // Reihenfolge des Baums, nicht der Dateien; Fremd steht nicht im Baum.
  Assert.Contains(mText, '{"file":"C:\\A\\ProjA.dproj","name":"ProjA","total":6,"documented":4,' +
    '"percent":66.7,"units":["Gemeinsam","NurA"]}');
  // Ganze Prozente schreibt Delphi als 25.0, FPC als 25: beide gelten.
  Assert.IsTrue(mText.Contains('{"file":"C:\\B\\ProjB.dproj","name":"ProjB","total":8,"documented":2,' +
    '"percent":25,"units":["Gemeinsam","NurB"]}') or
    mText.Contains('{"file":"C:\\B\\ProjB.dproj","name":"ProjB","total":8,"documented":2,' +
    '"percent":25.0,"units":["Gemeinsam","NurB"]}'), mText);
end;

procedure TDocTreeProjectsTests.ProjectWithoutFileIsSkipped;
begin
  Assert.Contains(TreeWith(TArray<TDocTreeProject>.Create(Project('', TArray<string>.Create('C:\A\NurA.pas')))),
    '"projects":[]');
  Assert.Contains(TreeWith(nil), '"projects":[]');
end;

procedure TDocTreeProjectsTests.ScopeFollowsProjectsAndFiles;
var
  mA, mB, mA2: TArray<TDocTreeProject>;
begin
  mA := TArray<TDocTreeProject>.Create(Project('C:\A\ProjA.dproj', TArray<string>.Create('C:\A\NurA.pas')));
  mA2 := TArray<TDocTreeProject>.Create(Project('C:\A\ProjA.dproj', TArray<string>.Create('C:\A\NurA.pas',
    'C:\A\Neu.pas')));
  mB := TArray<TDocTreeProject>.Create(Project('C:\B\ProjB.dproj', TArray<string>.Create('C:\B\NurB.pas')));
  Assert.AreEqual(TDocTreeProjects.Scope(mA), TDocTreeProjects.Scope(Copy(mA)));
  Assert.AreNotEqual(TDocTreeProjects.Scope(mA), TDocTreeProjects.Scope(mB));
  Assert.AreNotEqual(TDocTreeProjects.Scope(mA), TDocTreeProjects.Scope(mA2));
end;

procedure TDocTreeProjectsTests.ContainsExpectedProject;
var
  mLoaded: TArray<TDocTreeProject>;
begin
  mLoaded := TArray<TDocTreeProject>.Create(Project('C:\A\ProjA.dproj', TArray<string>.Create('C:\A\NurA.pas')));
  Assert.IsTrue(TDocTreeProjects.Contains(mLoaded, 'C:\A\ProjA.dproj'), 'geladen');
  Assert.IsTrue(TDocTreeProjects.Contains(mLoaded, 'c:\a\proja.dproj'), 'ohne Groß-/Kleinschreibung');
  Assert.IsFalse(TDocTreeProjects.Contains(mLoaded, 'C:\B\ProjB.dproj'), 'noch nicht geladen: pending');
  Assert.IsTrue(TDocTreeProjects.Contains(mLoaded, ''), 'keine Erwartung');
  Assert.IsTrue(TDocTreeProjects.Contains(nil, 'C:\B\ProjB.dproj'), 'ohne Projekte im Arbeitsbereich');
end;

initialization
  TDUnitX.RegisterTestFixture(TDocTreeProjectsTests);

end.
