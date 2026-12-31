unit Update.Internals.Archive.Tests;

// Tests des Update-Installers (#1519): sicheres Entpacken.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.UpdateFakes;

type
  [TestFixture]
  TUpdateInternalsArchiveTests = class
  private
    FFake: TFakeUpdateSystem;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RejectsUnsafeEntries;
    [Test]
    procedure ExtractsArchive;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Updates.Contract,
  Update.Internals.Archive;

{ TUpdateInternalsArchiveTests }

procedure TUpdateInternalsArchiveTests.Setup;
begin
  FFake := TFakeUpdateSystem.Create;
end;

procedure TUpdateInternalsArchiveTests.TearDown;
begin
  FreeAndNil(FFake);
end;

procedure TUpdateInternalsArchiveTests.RejectsUnsafeEntries;
begin
  Assert.IsTrue(TUpdateArchives.IsSafeEntry('Win32/Atlas.IDE.Base370.bpl'));
  Assert.IsTrue(TUpdateArchives.IsSafeEntry('Doku/a..b.html'));
  Assert.IsFalse(TUpdateArchives.IsSafeEntry('../böse.exe'));
  Assert.IsFalse(TUpdateArchives.IsSafeEntry('Win32\..\..\böse.exe'));
  Assert.IsFalse(TUpdateArchives.IsSafeEntry('/etc/x'));
  Assert.IsFalse(TUpdateArchives.IsSafeEntry('C:\Windows\x.dll'));
  Assert.IsFalse(TUpdateArchives.IsSafeEntry('a'#9'b'));
  Assert.IsFalse(TUpdateArchives.IsSafeEntry(''));
end;

procedure TUpdateInternalsArchiveTests.ExtractsArchive;
begin
  FFake.Archive.Add('zip1', 'Win32/', '');
  FFake.Archive.Add('zip1', 'Win32/Atlas.IDE.Base370.bpl', 'base');
  FFake.Archive.Add('zip1', 'AtlasServer.exe', 'server');
  FFake.Files.WriteText('C:\S\p.zip', 'zip1');
  TUpdateArchives.ExtractAll(FFake.System.Archive, 'C:\S\p.zip', 'C:\S\files');
  Assert.AreEqual('base', FFake.Files.ReadText('C:\S\files\Win32\Atlas.IDE.Base370.bpl'));
  Assert.AreEqual('server', FFake.Files.ReadText('C:\S\files\AtlasServer.exe'));
  FFake.Archive.Add('zip2', 'gut.txt', 'gut');
  FFake.Archive.Add('zip2', '../böse.txt', 'böse');
  FFake.Files.WriteText('C:\S\q.zip', 'zip2');
  Assert.WillRaise(
    procedure
    begin
      TUpdateArchives.ExtractAll(FFake.System.Archive, 'C:\S\q.zip', 'C:\S\q');
    end, EUpdateError);
  // Nichts geschrieben, bevor das ganze Archiv geprüft ist.
  Assert.IsFalse(FFake.Files.FileExists('C:\S\q\gut.txt'));
end;

initialization
  TDUnitX.RegisterTestFixture(TUpdateInternalsArchiveTests);

end.
