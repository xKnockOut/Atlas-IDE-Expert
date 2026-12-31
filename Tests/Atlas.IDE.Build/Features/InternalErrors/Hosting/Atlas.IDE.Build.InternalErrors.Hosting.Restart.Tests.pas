unit Atlas.IDE.Build.InternalErrors.Hosting.Restart.Tests;

// Hilfe bei internen Compilerfehlern (#566), Neustart der IDE: Ohne Hauptfenster meldet er Abbruch,
// speichert nichts und legt keine Batchdatei an. Rückfrage, Speichern und Neustart gehören in den Handtest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasInternalRestarterTests = class
  public
    [Test]
    procedure WithoutMainFormNothingStarts;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Build.InternalErrors.Contract,
  Atlas.IDE.Build.InternalErrors.Hosting.Restart;

procedure TAtlasInternalRestarterTests.WithoutMainFormNothingStarts;
var
  mScript: string;
  mFiles: TAtlasInternalOpenFiles;
  mSaved: Integer;
begin
  mSaved := 0;
  mFiles.AnyModified :=
    function: Boolean
    begin
      Result := True;
    end;
  mFiles.SaveAll :=
    procedure
    begin
      Inc(mSaved);
    end;
  mFiles.GroupFile :=
    function: string
    begin
      Result := '';
    end;
  mScript := TPath.Combine(TPath.GetTempPath, 'atlas-ide-restart-' + IntToStr(GetCurrentProcessId) + '.cmd');
  Assert.IsFalse(TAtlasInternalRestarter.Restart('C:\P\App.dproj', mFiles));
  Assert.AreEqual(0, mSaved);
  Assert.IsFalse(TFile.Exists(mScript));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInternalRestarterTests);

end.
