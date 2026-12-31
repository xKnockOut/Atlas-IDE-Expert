unit Atlas.IDE.Build.StartProfiles.Internals.ProgramName.Tests;

// Name des Programms, das ein Start erzeugt (#2300): Host-Anwendung des Profils, Ziel des Projekts, Projektname.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasStartProgramNameTests = class
  public
    [Test]
    procedure PrefersTheHostOfTheProfile;
    [Test]
    procedure UsesTheTargetWithoutHost;
    [Test]
    procedure FallsBackToTheProjectName;
    [Test]
    procedure KnowsNothingWithoutData;
  end;

implementation

uses
  Atlas.IDE.Build.StartProfiles.Internals.ProgramName;

const
  cProject = 'C:\P\Kasse.dproj';

{ TAtlasStartProgramNameTests }

procedure TAtlasStartProgramNameTests.PrefersTheHostOfTheProfile;
begin
  Assert.AreEqual('bds.exe', TAtlasStartProgramName.NameOf('$(BDS)\bin\bds.exe', 'C:\P\Win64\Kasse.exe', cProject));
  Assert.AreEqual('host.exe', TAtlasStartProgramName.NameOf('..\Host/host.exe', 'C:\P\Kasse.exe', cProject));
end;

procedure TAtlasStartProgramNameTests.UsesTheTargetWithoutHost;
begin
  Assert.AreEqual('Kasse.exe', TAtlasStartProgramName.NameOf('', 'C:\P\Win64\Debug\Kasse.exe', cProject));
  Assert.AreEqual('Kasse.exe', TAtlasStartProgramName.NameOf('  ', 'Kasse.exe', ''));
end;

procedure TAtlasStartProgramNameTests.FallsBackToTheProjectName;
begin
  Assert.AreEqual('Kasse.exe', TAtlasStartProgramName.NameOf('', '', cProject));
end;

procedure TAtlasStartProgramNameTests.KnowsNothingWithoutData;
begin
  Assert.AreEqual('', TAtlasStartProgramName.NameOf('', '', ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStartProgramNameTests);

end.
