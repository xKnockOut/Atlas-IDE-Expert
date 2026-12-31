unit Atlas.IDE.Welcome.Core.RegistryBackup.Tests;

// Sicherung des Registry-Schlüssels WelcomePage: exakt zurück, auch „gab es nicht“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeBackupTests = class
  public
    [Test]
    procedure RestoresEveryKindExactly;
    [Test]
    procedure RemovesKeyThatDidNotExist;
    [Test]
    procedure MatchesDetectsChanges;
    [Test]
    procedure RejectsInvalidSnapshot;
    [Test]
    procedure KeyAndFileNames;
    [Test]
    procedure NodesKeepNestedKeysAndEmptyKeys;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Core.RegistryBackup,
  Atlas.Tests.MemoryRegistry,
  Atlas.IDE.Welcome.Core.HostLayout.TestSupport,
  Atlas.IDE.Welcome.Foundation.Registry;

{ TAtlasWelcomeBackupTests }

procedure TAtlasWelcomeBackupTests.RestoresEveryKindExactly;
var
  mRegistry: IAtlasRegistryAccess;
  mOriginal, mChanged, mRestored: TAtlasRegKey;
  mSnapshot: string;
  mMulti: TAtlasRegValue;
begin
  mRegistry := TAtlasMemoryRegistry.Create;
  mOriginal := Delphi12Export;
  try
    mOriginal.SetValue(TAtlasRegValue.Create('Pfad', TAtlasRegKind.ExpandText, '%APPDATA%\Atlas'));
    mMulti := TAtlasRegValue.Create('Liste', TAtlasRegKind.MultiText, '');
    mMulti.Lines := ['eins', '', 'drei'];
    mOriginal.SetValue(mMulti);
    mOriginal.SetValue(TAtlasRegValue.Create('Groß', TAtlasRegKind.Number64, '18446744073709551615'));
    mOriginal.SetValue(TAtlasRegValue.Create('Daten', TAtlasRegKind.Binary, '00FF10'));
    mOriginal.SetValue(TAtlasRegValue.Create('Leer', TAtlasRegKind.Binary, ''));
    mOriginal.SetValue(TAtlasRegValue.Create('Höchst', TAtlasRegKind.Number, '4294967295'));
    TAtlasRegistryKeys.Replace(mRegistry, cWelcomePath, mOriginal);
    mSnapshot := TAtlasWelcomeBackup.Snapshot(mRegistry, cWelcomePath);
    // Atlas ändert das Layout …
    mChanged := TAtlasRegKey.Create('WelcomePage');
    try
      mChanged.SetValue(Number('Fremd', 1));
      TAtlasRegistryKeys.Replace(mRegistry, cWelcomePath, mChanged);
    finally
      mChanged.Free;
    end;
    // … und die Sicherung bringt den alten Stand exakt zurück.
    Assert.IsTrue(TAtlasWelcomeBackup.Restore(mRegistry, mSnapshot));
    mRestored := TAtlasRegistryKeys.Read(mRegistry, cWelcomePath);
    try
      Assert.IsTrue(mOriginal.SameAs(mRestored));
      Assert.IsTrue(mRestored.SameAs(mOriginal));
    finally
      mRestored.Free;
    end;
  finally
    mOriginal.Free;
  end;
end;

procedure TAtlasWelcomeBackupTests.NodesKeepNestedKeysAndEmptyKeys;
var
  mKey, mBack: TAtlasRegKey;
  mNodes: TAtlasRegNodes;
begin
  mKey := TAtlasRegKey.Create('WelcomePage');
  try
    mKey.SetValue(Number('Columns', 2));
    mKey.AddKey('Plugins').AddKey('Atlas').SetValue(Number('Row', 3));
    mKey.AddKey('Leer');
    mNodes := mKey.Nodes;
    Assert.AreEqual(4, Integer(Length(mNodes)));
    Assert.AreEqual('', mNodes[0].Path);
    Assert.AreEqual('Plugins\Atlas', mNodes[2].Path);
    mBack := TAtlasRegKey.FromNodes('WelcomePage', mNodes);
    try
      Assert.IsTrue(mKey.SameAs(mBack));
      Assert.IsNotNull(mBack.FindKey('Leer'));
    finally
      mBack.Free;
    end;
  finally
    mKey.Free;
  end;
  Assert.IsNull(TAtlasRegKey.FromNodes('WelcomePage', nil));
end;

procedure TAtlasWelcomeBackupTests.RemovesKeyThatDidNotExist;
var
  mRegistry: IAtlasRegistryAccess;
  mSnapshot: string;
  mKey, mRead: TAtlasRegKey;
begin
  mRegistry := TAtlasMemoryRegistry.Create;
  mSnapshot := TAtlasWelcomeBackup.Snapshot(mRegistry, cWelcomePath);
  Assert.IsTrue(Pos('"existed":false', mSnapshot) > 0);
  mKey := Delphi12Export;
  try
    TAtlasRegistryKeys.Replace(mRegistry, cWelcomePath, mKey);
  finally
    mKey.Free;
  end;
  Assert.IsTrue(TAtlasWelcomeBackup.Restore(mRegistry, mSnapshot));
  mRead := TAtlasRegistryKeys.Read(mRegistry, cWelcomePath);
  Assert.IsNull(mRead, 'vorher gab es den Schlüssel nicht');
  mRead.Free;
end;

procedure TAtlasWelcomeBackupTests.MatchesDetectsChanges;
var
  mRegistry: IAtlasRegistryAccess;
  mSnapshot: string;
  mKey: TAtlasRegKey;
begin
  mRegistry := TAtlasMemoryRegistry.Create;
  mKey := Delphi12Export;
  try
    TAtlasRegistryKeys.Replace(mRegistry, cWelcomePath, mKey);
    mSnapshot := TAtlasWelcomeBackup.Snapshot(mRegistry, cWelcomePath);
    Assert.IsTrue(TAtlasWelcomeBackup.Matches(mRegistry, mSnapshot));
    mKey.FindKey('Layout').SetValue(Number('RowsCount', 4));
    TAtlasRegistryKeys.Replace(mRegistry, cWelcomePath, mKey);
    Assert.IsFalse(TAtlasWelcomeBackup.Matches(mRegistry, mSnapshot), 'Raster geändert');
    TAtlasRegistryKeys.Replace(mRegistry, cWelcomePath, nil);
    Assert.IsFalse(TAtlasWelcomeBackup.Matches(mRegistry, mSnapshot), 'Schlüssel fehlt');
  finally
    mKey.Free;
  end;
  mSnapshot := TAtlasWelcomeBackup.Snapshot(mRegistry, cWelcomePath);
  Assert.IsTrue(TAtlasWelcomeBackup.Matches(mRegistry, mSnapshot), 'fehlt wie gesichert');
end;

procedure TAtlasWelcomeBackupTests.RejectsInvalidSnapshot;
var
  mRegistry: IAtlasRegistryAccess;
begin
  mRegistry := TAtlasMemoryRegistry.Create;
  Assert.IsFalse(TAtlasWelcomeBackup.Restore(mRegistry, ''));
  Assert.IsFalse(TAtlasWelcomeBackup.Restore(mRegistry, '{"existed":true}'), 'ohne Pfad');
  Assert.IsFalse(TAtlasWelcomeBackup.Restore(mRegistry, '{"path":"x","key":{"values":[{"kind":"neu"}]}}'));
  Assert.IsFalse(TAtlasWelcomeBackup.Matches(mRegistry, 'kaputt'));
end;

procedure TAtlasWelcomeBackupTests.KeyAndFileNames;
begin
  Assert.AreEqual('Software\Embarcadero\BDS\37.0\WelcomePage',
    TAtlasWelcomeBackup.WelcomeKey('\Software\Embarcadero\BDS\37.0\'));
  Assert.AreEqual('C:\Users\x\AppData\Local\Atlas' + PathDelim + 'welcomepage-layout-backup.json',
    TAtlasWelcomeBackup.BackupFile('C:\Users\x\AppData\Local\Atlas'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeBackupTests);

end.
