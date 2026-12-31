unit Update.Internals.SourceBuild.Tests;

// Tests des Update-Installers (#1519): Bau aus dem Quelltext.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.UpdateFakes;

type
  [TestFixture]
  TUpdateInternalsSourceBuildTests = class
  private
    FFake: TFakeUpdateSystem;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OrdersSourceProjects;
    /// <summary>Eigener Bau (Delphi 12): BPLs und ihre Maps ersetzen die des Release-Pakets; die Map des Linkers
    /// ohne Versionsendung kommt unter dem Namen der BPL.</summary>
    [Test]
    procedure StagesBuiltBplsWithMaps;
  end;

implementation

uses
  System.SysUtils,
  Update.Internals.SourceBuild;

{ TUpdateInternalsSourceBuildTests }

procedure TUpdateInternalsSourceBuildTests.Setup;
begin
  FFake := TFakeUpdateSystem.Create;
end;

procedure TUpdateInternalsSourceBuildTests.TearDown;
begin
  FreeAndNil(FFake);
end;

procedure TUpdateInternalsSourceBuildTests.OrdersSourceProjects;
var
  mProjects: TArray<string>;
begin
  mProjects := TUpdateSourceBuild.Projects(TArray<string>.Create('Packages\Atlas.IDE.Search\Atlas.IDE.Search.dproj',
    'Packages\Atlas.Text\Atlas.Text.dproj', 'Packages\Atlas.IDE.Base\Atlas.IDE.Base.dproj',
    'Packages\Atlas.IDE.Debugger\Atlas.IDE.Debugger.dproj', 'Packages\Atlas.IDE.Base\Source\X.dproj',
    'Packages\Atlas.IDE.Contracts\Atlas.IDE.Contracts.dproj'));
  Assert.AreEqual('Packages\Atlas.IDE.Base\Atlas.IDE.Base.dproj,' +
    'Packages\Atlas.IDE.Contracts\Atlas.IDE.Contracts.dproj,' +
    'Packages\Atlas.IDE.Debugger\Atlas.IDE.Debugger.dproj,Packages\Atlas.IDE.Search\Atlas.IDE.Search.dproj',
    string.Join(',', mProjects));
end;

procedure TUpdateInternalsSourceBuildTests.StagesBuiltBplsWithMaps;
const
  cOut = 'C:\S\Output\Win32\Release\Bpl\';
  cFiles = 'C:\F\Win32\';
begin
  FFake.Files.WriteText(cFiles + 'Atlas.IDE.Base370.bpl', 'alt');
  FFake.Files.WriteText(cFiles + 'Atlas.IDE.Base370.map', 'alt');
  FFake.Files.WriteText(cFiles + 'atlas.json', 'bleibt');
  FFake.Files.WriteText(cOut + 'Atlas.IDE.Base290.bpl', 'base');
  FFake.Files.WriteText(cOut + 'Atlas.IDE.Base.map', 'base map');
  FFake.Files.WriteText(cOut + 'Atlas.IDE.Search290.bpl', 'search');
  FFake.Files.WriteText(cOut + 'Atlas.IDE.Search290.map', 'search map');
  FFake.Files.WriteText(cOut + 'Atlas.IDE.Help290.bpl', 'help');
  TUpdateSourceBuild.Stage(FFake.System.Files, 'C:\S', 'Win32', 'C:\F');
  Assert.IsFalse(FFake.Files.FileExists(cFiles + 'Atlas.IDE.Base370.bpl'));
  Assert.IsFalse(FFake.Files.FileExists(cFiles + 'Atlas.IDE.Base370.map'));
  Assert.AreEqual('bleibt', FFake.Files.ReadText(cFiles + 'atlas.json'));
  Assert.AreEqual('base', FFake.Files.ReadText(cFiles + 'Atlas.IDE.Base290.bpl'));
  Assert.AreEqual('base map', FFake.Files.ReadText(cFiles + 'Atlas.IDE.Base290.map'));
  Assert.AreEqual('search map', FFake.Files.ReadText(cFiles + 'Atlas.IDE.Search290.map'));
  Assert.IsTrue(FFake.Files.FileExists(cFiles + 'Atlas.IDE.Help290.bpl'));
  Assert.IsFalse(FFake.Files.FileExists(cFiles + 'Atlas.IDE.Help290.map'), 'ohne Map nichts erfinden');
end;

initialization
  TDUnitX.RegisterTestFixture(TUpdateInternalsSourceBuildTests);

end.
