unit Atlas.IDE.Base.Core.Diagnostics.SafeMode.Tests;

// Abgesicherter Start: Ablageordner und Verlassen im normalen Betrieb ohne Zugriff auf die Einstellungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIdeSafeModeTests = class
  public
    [Test]
    procedure DefaultFolderIsAtlasSession;
    [Test]
    procedure LeaveInNormalModeKeepsSettings;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Diagnostics.SafeMode;

procedure TAtlasIdeSafeModeTests.DefaultFolderIsAtlasSession;
var
  mFolder: string;
begin
  mFolder := TAtlasIdeSafeMode.DefaultFolder;
  Assert.AreEqual('Session', TPath.GetFileName(mFolder));
  Assert.AreEqual('Atlas', TPath.GetFileName(TPath.GetDirectoryName(mFolder)));
end;

procedure TAtlasIdeSafeModeTests.LeaveInNormalModeKeepsSettings;
var
  mSafeMode: TAtlasIdeSafeMode;
  mSettings: TAtlasSafeModeSettings;
  mLeft: Boolean;
begin
  mLeft := False;
  mSettings := Default(TAtlasSafeModeSettings);
  mSettings.LeaveSafeSession :=
    procedure
    begin
      mLeft := True;
    end;
  mSafeMode := TAtlasIdeSafeMode.Create(nil);
  try
    mSafeMode.Settings := mSettings;
    Assert.IsTrue(mSafeMode.Level = TAtlasSafeLevel.Normal, 'ohne Start normaler Betrieb');
    mSafeMode.Leave;
    Assert.IsFalse(mLeft, 'im normalen Betrieb bleiben die Sitzungswerte');
  finally
    mSafeMode.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeSafeModeTests);

end.
