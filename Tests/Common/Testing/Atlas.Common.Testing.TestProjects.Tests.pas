unit Atlas.Common.Testing.TestProjects.Tests;

// Projekte unter einem Ordner: DUnitX-Testprojekt am Programmtext erkennen (#69) und dessen Hauptdatei lesen, mit
// genanntem Projekt oder dem ersten Testprojekt; kaputte Projektdateien sind kein Fehler.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTestProjectsTests = class
  private
    FFolder: string;
    /// <summary>Projekt AName.dproj mit AName.dpr, dessen Text AProgram ist.</summary>
    procedure AddProject(const AName, AProgram: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Nur das Projekt mit DUnitX.TestFramework ist ein Testprojekt.</summary>
    [Test]
    procedure RecognizesDUnitXProject;
    /// <summary>Ohne Angabe gilt das erste Testprojekt, sonst das genannte (relativ zum Ordner, .dproj oder .dpr).
    /// </summary>
    [Test]
    procedure ReadsProgramText;
    /// <summary>Kaputte und fehlende Dateien: kein Projekt, kein Text, keine Ausnahme.</summary>
    [Test]
    procedure BrokenAndMissingFilesAreNoError;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Testing.TestProjects;

const
  cTestProgram = 'program Probe;'#13#10'uses'#13#10'  DUnitX.TestFramework;'#13#10'begin'#13#10'end.'#13#10;
  cApplication = 'program App;'#13#10'uses'#13#10'  System.SysUtils;'#13#10'begin'#13#10'end.'#13#10;

{ TTestProjectsTests }

procedure TTestProjectsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-testprojects-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TTestProjectsTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

procedure TTestProjectsTests.AddProject(const AName, AProgram: string);
begin
  TFile.WriteAllText(TPath.Combine(FFolder, AName + '.dproj'),
    '<?xml version="1.0" encoding="utf-8"?><Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' +
    '<PropertyGroup><MainSource>' + AName + '.dpr</MainSource></PropertyGroup></Project>');
  TFile.WriteAllText(TPath.Combine(FFolder, AName + '.dpr'), AProgram);
end;

procedure TTestProjectsTests.RecognizesDUnitXProject;
begin
  AddProject('App', cApplication);
  AddProject('Probe', cTestProgram);
  Assert.AreEqual(2, Integer(Length(TTestProjects.FilesUnder(FFolder))));
  Assert.IsTrue(TTestProjects.IsTestProject(TPath.Combine(FFolder, 'Probe.dproj'), nil));
  Assert.IsFalse(TTestProjects.IsTestProject(TPath.Combine(FFolder, 'App.dproj'), nil));
end;

procedure TTestProjectsTests.ReadsProgramText;
begin
  AddProject('App', cApplication);
  AddProject('Probe', cTestProgram);
  Assert.AreEqual(cTestProgram, TTestProjects.ProgramText('', FFolder, nil), 'erstes Testprojekt');
  Assert.AreEqual(cApplication, TTestProjects.ProgramText('App.dproj', FFolder, nil), 'genanntes Projekt');
  TFile.Delete(TPath.Combine(FFolder, 'App.dproj'));
  Assert.AreEqual(cApplication, TTestProjects.ProgramText('App.dpr', FFolder, nil), 'ohne .dproj');
end;

procedure TTestProjectsTests.BrokenAndMissingFilesAreNoError;
var
  mInfo: TProjectInfo;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'Kaputt.dproj'), '<Project>');
  Assert.IsFalse(TTestProjects.Load(TPath.Combine(FFolder, 'Fehlt.dproj'), '', '', nil, mInfo), 'fehlt');
  Assert.IsFalse(TTestProjects.IsTestProject(TPath.Combine(FFolder, 'Kaputt.dproj'), nil), 'kaputt');
  Assert.AreEqual('', TTestProjects.ProgramText('', FFolder, nil), 'kein Testprojekt');
  Assert.AreEqual(0, Integer(Length(TTestProjects.FilesUnder(TPath.Combine(FFolder, 'leer')))), 'Ordner fehlt');
end;

initialization
  TDUnitX.RegisterTestFixture(TTestProjectsTests);

end.
