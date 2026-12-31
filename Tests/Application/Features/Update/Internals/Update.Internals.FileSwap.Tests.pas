unit Update.Internals.FileSwap.Tests;

// Tests des Update-Installers (#1519): Dateitausch mit Rückfall.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.UpdateFakes;

type
  [TestFixture]
  TUpdateInternalsFileSwapTests = class
  private
    FFake: TFakeUpdateSystem;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SwapsAndRollsBack;
    [Test]
    procedure MovesLockedExeAside;
    /// <summary>#3164: Läuft die beiseitegelegte EXE eines früheren Updates noch, bekommt die alte einen freien
    /// Namen, statt dass der Tausch scheitert.</summary>
    [Test]
    procedure MovesLockedExeAsideWhileOldOneRuns;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.UpdateRun,
  Update.Internals.FileSwap;

{ TUpdateInternalsFileSwapTests }

procedure TUpdateInternalsFileSwapTests.Setup;
begin
  FFake := TFakeUpdateSystem.Create;
end;

procedure TUpdateInternalsFileSwapTests.TearDown;
begin
  FreeAndNil(FFake);
end;

procedure TUpdateInternalsFileSwapTests.SwapsAndRollsBack;
var
  mSwap: TUpdateFileSwap;
begin
  FFake.Files.WriteText('C:\Atlas\a.txt', 'alt');
  FFake.Files.WriteText('C:\Atlas\weg.txt', 'weg');
  FFake.Files.WriteText('C:\New\a.txt', 'neu');
  FFake.Files.WriteText('C:\New\b.txt', 'neu b');
  mSwap := TUpdateFileSwap.Create(FFake.System.Files, 'C:\Atlas', 'C:\Backup');
  try
    mSwap.CopyIn('C:\New\a.txt', 'a.txt');
    mSwap.CopyIn('C:\New\b.txt', 'b.txt');
    mSwap.Remove('weg.txt');
    mSwap.Remove('gibtsnicht.txt');
    Assert.AreEqual('neu', FFake.Files.ReadText('C:\Atlas\a.txt'));
    Assert.IsFalse(FFake.Files.FileExists('C:\Atlas\weg.txt'));
    Assert.AreEqual(3, Integer(Length(mSwap.Steps)));
    mSwap.Rollback(FFake.System.Log);
  finally
    mSwap.Free;
  end;
  Assert.AreEqual('alt', FFake.Files.ReadText('C:\Atlas\a.txt'));
  Assert.AreEqual('weg', FFake.Files.ReadText('C:\Atlas\weg.txt'));
  Assert.IsFalse(FFake.Files.FileExists('C:\Atlas\b.txt'));
end;

procedure TUpdateInternalsFileSwapTests.MovesLockedExeAside;
var
  mSwap: TUpdateFileSwap;
begin
  FFake.Files.WriteText('C:\Atlas\AtlasServer.exe', 'alt');
  FFake.Files.Lock('C:\Atlas\AtlasServer.exe');
  FFake.Files.WriteText('C:\New\AtlasServer.exe', 'neu');
  mSwap := TUpdateFileSwap.Create(FFake.System.Files, 'C:\Atlas', 'C:\Backup');
  try
    mSwap.CopyIn('C:\New\AtlasServer.exe', 'AtlasServer.exe');
  finally
    mSwap.Free;
  end;
  Assert.AreEqual('neu', FFake.Files.ReadText('C:\Atlas\AtlasServer.exe'));
  Assert.AreEqual('alt', FFake.Files.ReadText('C:\Atlas\AtlasServer.exe' + TUpdateLayout.cOldSuffix));
  // Noch gesperrt: bleibt bis zum nächsten Update.
  TUpdateFileSwap.CleanupOld(FFake.System.Files, 'C:\Atlas', FFake.System.Log);
  Assert.IsTrue(FFake.Files.FileExists('C:\Atlas\AtlasServer.exe' + TUpdateLayout.cOldSuffix));
  FFake.Files.Unlock('C:\Atlas\AtlasServer.exe' + TUpdateLayout.cOldSuffix);
  TUpdateFileSwap.CleanupOld(FFake.System.Files, 'C:\Atlas', FFake.System.Log);
  Assert.IsFalse(FFake.Files.FileExists('C:\Atlas\AtlasServer.exe' + TUpdateLayout.cOldSuffix));
end;

procedure TUpdateInternalsFileSwapTests.MovesLockedExeAsideWhileOldOneRuns;
const
  cExe = 'C:\Atlas\AtlasServer.exe';
var
  mSwap: TUpdateFileSwap;
begin
  FFake.Files.WriteText(cExe + TUpdateLayout.cOldSuffix, 'älter');
  FFake.Files.Lock(cExe + TUpdateLayout.cOldSuffix);
  FFake.Files.WriteText(cExe + '.1' + TUpdateLayout.cOldSuffix, 'noch älter');
  FFake.Files.WriteText(cExe, 'alt');
  FFake.Files.Lock(cExe);
  FFake.Files.WriteText('C:\New\AtlasServer.exe', 'neu');
  mSwap := TUpdateFileSwap.Create(FFake.System.Files, 'C:\Atlas', 'C:\Backup');
  try
    mSwap.CopyIn('C:\New\AtlasServer.exe', 'AtlasServer.exe');
    Assert.AreEqual('neu', FFake.Files.ReadText(cExe));
    Assert.AreEqual('älter', FFake.Files.ReadText(cExe + TUpdateLayout.cOldSuffix), 'Laufende bleibt unberührt');
    Assert.AreEqual('noch älter', FFake.Files.ReadText(cExe + '.1' + TUpdateLayout.cOldSuffix));
    Assert.AreEqual('alt', FFake.Files.ReadText(cExe + '.2' + TUpdateLayout.cOldSuffix), 'Freier Name');
    // Zurücknehmen stellt die alte wieder her (die beiseitegelegte läuft weiter).
    mSwap.Rollback(FFake.System.Log);
    Assert.AreEqual('alt', FFake.Files.ReadText(cExe));
  finally
    mSwap.Free;
  end;
  // Aufräumen löscht alle nicht mehr gesperrten, auch die nummerierten.
  TUpdateFileSwap.CleanupOld(FFake.System.Files, 'C:\Atlas', FFake.System.Log);
  Assert.IsTrue(FFake.Files.FileExists(cExe + TUpdateLayout.cOldSuffix), 'Noch gesperrt');
  Assert.IsFalse(FFake.Files.FileExists(cExe + '.1' + TUpdateLayout.cOldSuffix));
end;

initialization
  TDUnitX.RegisterTestFixture(TUpdateInternalsFileSwapTests);

end.
