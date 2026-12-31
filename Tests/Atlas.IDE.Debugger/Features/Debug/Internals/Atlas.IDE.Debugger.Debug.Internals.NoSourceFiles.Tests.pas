unit Atlas.IDE.Debugger.Debug.Internals.NoSourceFiles.Tests;

// Tests für das Nachsehen auf der Platte beim Halt ohne Quelltext (#869): Modul im Windows-Ordner und {$D-} im
// Quelltext, auch ohne Datei und bei zu großer Datei.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasNoSourceFilesTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FindsSystemModules;
    [Test]
    procedure ReadsDebugInfoOff;
    [Test]
    procedure MissingOrLargeSourceSaysNothing;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Debugger.Debug.Internals.NoSourceFiles;

{ TAtlasNoSourceFilesTests }

procedure TAtlasNoSourceFilesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'System32'));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'SysWOW64'));
end;

procedure TAtlasNoSourceFilesTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

procedure TAtlasNoSourceFilesTests.FindsSystemModules;
begin
  TFile.WriteAllText(TPath.Combine(TPath.Combine(FFolder, 'System32'), 'KERNELBASE.dll'), '');
  TFile.WriteAllText(TPath.Combine(TPath.Combine(FFolder, 'SysWOW64'), 'winspool.drv'), '');
  TFile.WriteAllText(TPath.Combine(TPath.Combine(FFolder, 'System32'), 'notiz.txt'), '');
  Assert.IsTrue(TAtlasNoSourceFiles.IsSystemModule('KERNELBASE', FFolder));
  Assert.IsTrue(TAtlasNoSourceFiles.IsSystemModule('winspool', FFolder));
  Assert.IsFalse(TAtlasNoSourceFiles.IsSystemModule('notiz', FFolder), 'keine Endung eines Moduls');
  Assert.IsFalse(TAtlasNoSourceFiles.IsSystemModule('Kunde', FFolder));
  Assert.IsFalse(TAtlasNoSourceFiles.IsSystemModule('', FFolder));
  Assert.IsFalse(TAtlasNoSourceFiles.IsSystemModule('KERNELBASE', ''), 'ohne SystemRoot');
end;

procedure TAtlasNoSourceFilesTests.ReadsDebugInfoOff;
var
  mFile: string;
begin
  mFile := TPath.Combine(FFolder, 'A.pas');
  TFile.WriteAllText(mFile, 'unit A;' + sLineBreak + '{$D-}');
  Assert.IsTrue(TAtlasNoSourceFiles.SourceDebugInfoOff(mFile));
  TFile.WriteAllText(mFile, 'unit A;');
  Assert.IsFalse(TAtlasNoSourceFiles.SourceDebugInfoOff(mFile));
end;

procedure TAtlasNoSourceFilesTests.MissingOrLargeSourceSaysNothing;
var
  mFile: string;
begin
  mFile := TPath.Combine(FFolder, 'Gross.pas');
  Assert.IsFalse(TAtlasNoSourceFiles.SourceDebugInfoOff(mFile));
  TFile.WriteAllText(mFile, '{$D-}' + StringOfChar(' ', TAtlasNoSourceFiles.cMaxSourceBytes));
  Assert.IsFalse(TAtlasNoSourceFiles.SourceDebugInfoOff(mFile));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNoSourceFilesTests);

end.
