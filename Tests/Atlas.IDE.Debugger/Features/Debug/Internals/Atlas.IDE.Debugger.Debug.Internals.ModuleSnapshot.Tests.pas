unit Atlas.IDE.Debugger.Debug.Internals.ModuleSnapshot.Tests;

// Geladene Module eines Prozesses (#1820), gelesen am Testprogramm selbst.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasModuleSnapshotTests = class
  public
    /// <summary>Das Programm steht zuerst, Bibliotheken von Windows folgen.</summary>
    [Test]
    procedure OwnProgramComesFirst;
    /// <summary>Ohne Prozess ist die Liste leer.</summary>
    [Test]
    procedure WithoutProcessEmpty;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Modules,
  Atlas.IDE.Debugger.Debug.Internals.ModuleSnapshot;

{ TAtlasModuleSnapshotTests }

procedure TAtlasModuleSnapshotTests.OwnProgramComesFirst;
var
  mModules: TAtlasDebugModuleList;
  mModule: TAtlasDebugLoadedModule;
  mKernel: Boolean;
begin
  mModules := TAtlasModuleSnapshot.Read(GetCurrentProcessId);
  Assert.IsTrue(Length(mModules) > 1);
  Assert.IsTrue(SameText(ExtractFileName(ParamStr(0)), mModules[0].Name));
  Assert.IsTrue(mModules[0].Contains(UInt64(NativeUInt(GetModuleHandle(nil)))));
  mKernel := False;
  for mModule in mModules do
  begin
    mKernel := mKernel or SameText(mModule.Name, 'kernel32.dll');
  end;
  Assert.IsTrue(mKernel, 'kernel32.dll');
end;

procedure TAtlasModuleSnapshotTests.WithoutProcessEmpty;
begin
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasModuleSnapshot.Read(0))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasModuleSnapshotTests);

end.
