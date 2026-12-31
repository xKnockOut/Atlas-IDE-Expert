unit Atlas.IDE.Build.Tasks.Internals.TrustStore.Tests;

// Tests für die Ablage der Zustimmungen zu Projektaufgaben ohne IDE: JSON hin und zurück, unbrauchbare Einträge,
// kaputte Datei beiseitelegen, Schreibfehler.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Internals.TrustStore;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskTrustStoreTests = class
  private
    FFolder: string;
    FProject: string;
    FFile: string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>ToJson und FromJson geben Zustimmungen und Sperren sortiert und vollständig wieder.</summary>
    [Test]
    procedure JsonRoundTripKeepsAllowedAndRefused;
    /// <summary>FromJson lehnt Text ohne Objekt ab und leert die Ablage.</summary>
    [Test]
    procedure FromJsonRejectsNonObjectAndClears;
    /// <summary>FromJson überspringt Einträge, die kein Text sind, leere Texte und Listen, die keine sind.</summary>
    [Test]
    procedure FromJsonSkipsUnusableEntries;
    /// <summary>Die Dateiablage merkt auch „nie“ über eine Sitzung hinweg.</summary>
    [Test]
    procedure FileStoreRemembersRefusal;
    /// <summary>Eine kaputte Datei wird beiseitegelegt, die Ablage beginnt leer und schreibt neu.</summary>
    [Test]
    procedure FileStoreSetsDefectFileAside;
    /// <summary>Lässt sich die Datei nicht schreiben, bleibt die Zustimmung in der Sitzung, ohne Ausnahme.</summary>
    [Test]
    procedure FileStoreWriteFailureKeepsSession;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

{ TAtlasTaskTrustStoreTests }

procedure TAtlasTaskTrustStoreTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasTaskTrustStore' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  FProject := TPath.Combine(FFolder, 'App.dproj');
  FFile := TPath.Combine(FFolder, 'task-trust.json');
end;

procedure TAtlasTaskTrustStoreTests.TearDown;
begin
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FProject := '';
  FFile := '';
end;

procedure TAtlasTaskTrustStoreTests.JsonRoundTripKeepsAllowedAndRefused;
var
  mStore, mCopy: TAtlasTaskTrustMemoryStore;
begin
  mStore := TAtlasTaskTrustMemoryStore.Create;
  mCopy := TAtlasTaskTrustMemoryStore.Create;
  try
    mStore.Allow('C:\B.dproj', 'f2');
    mStore.Allow('C:\A.dproj', 'f1');
    mStore.Refuse('C:\Z.dproj');
    Assert.AreEqual('{"allowed":["c:\\a.dproj|f1","c:\\b.dproj|f2"],"refused":["c:\\z.dproj"]}', mStore.ToJson);
    Assert.IsTrue(mCopy.FromJson(mStore.ToJson));
    Assert.IsTrue(mCopy.Allowed('c:\a.DPROJ', 'f1'));
    Assert.IsTrue(mCopy.Allowed('C:\B.dproj', 'f2'));
    Assert.IsFalse(mCopy.Allowed('C:\B.dproj', 'f1'));
    Assert.IsTrue(mCopy.Refused('C:\Z.dproj'));
    Assert.IsFalse(mCopy.Refused('C:\A.dproj'));
  finally
    mCopy.Free;
    mStore.Free;
  end;
end;

procedure TAtlasTaskTrustStoreTests.FromJsonRejectsNonObjectAndClears;
var
  mStore: TAtlasTaskTrustMemoryStore;
begin
  mStore := TAtlasTaskTrustMemoryStore.Create;
  try
    mStore.Allow(FProject, 'f1');
    mStore.Refuse(FProject);
    Assert.IsFalse(mStore.FromJson('["x"]'), 'Liste statt Objekt');
    Assert.IsFalse(mStore.Allowed(FProject, 'f1'), 'geleert');
    Assert.IsFalse(mStore.Refused(FProject), 'geleert');
    Assert.IsFalse(mStore.FromJson('kein json'));
    Assert.IsFalse(mStore.FromJson(''));
  finally
    mStore.Free;
  end;
end;

procedure TAtlasTaskTrustStoreTests.FromJsonSkipsUnusableEntries;
var
  mStore: TAtlasTaskTrustMemoryStore;
begin
  mStore := TAtlasTaskTrustMemoryStore.Create;
  try
    Assert.IsTrue(mStore.FromJson('{"allowed":[1,"",true,null,"P.DPROJ|F1"],"refused":"p.dproj"}'));
    Assert.IsTrue(mStore.Allowed('p.dproj', 'f1'), 'Text übernommen, klein');
    Assert.IsFalse(mStore.Refused('p.dproj'), 'refused ist keine Liste');
    Assert.AreEqual('{"allowed":["p.dproj|f1"],"refused":[]}', mStore.ToJson, 'nur der Text');
  finally
    mStore.Free;
  end;
end;

procedure TAtlasTaskTrustStoreTests.FileStoreRemembersRefusal;
var
  mStore: IAtlasTaskTrustStore;
begin
  mStore := TAtlasTaskTrustFileStore.Create(FFile);
  Assert.IsFalse(mStore.Refused(FProject), 'ohne Datei leer');
  mStore.Refuse(FProject);
  mStore := TAtlasTaskTrustFileStore.Create(FFile);
  Assert.IsTrue(mStore.Refused(FProject), 'neue Sitzung');
end;

procedure TAtlasTaskTrustStoreTests.FileStoreSetsDefectFileAside;
var
  mStore: IAtlasTaskTrustStore;
begin
  TFile.WriteAllText(FFile, '{"allowed":["' + LowerCase(FProject) + '|abc"], kaputt');
  mStore := TAtlasTaskTrustFileStore.Create(FFile);
  Assert.IsFalse(mStore.Allowed(FProject, 'abc'), 'nichts aus der kaputten Datei');
  Assert.IsTrue(TFile.Exists(FFile + '.defekt'), 'beiseitegelegt');
  mStore.Allow(FProject, 'abd');
  mStore := TAtlasTaskTrustFileStore.Create(FFile);
  Assert.IsTrue(mStore.Allowed(FProject, 'abd'), 'neu geschrieben');
end;

procedure TAtlasTaskTrustStoreTests.FileStoreWriteFailureKeepsSession;
var
  mBlocker: string;
  mStore: IAtlasTaskTrustStore;
begin
  // Der Ordner der Ablage ist eine Datei: Schreiben scheitert.
  mBlocker := TPath.Combine(FFolder, 'Blockiert');
  TFile.WriteAllText(mBlocker, 'x');
  mStore := TAtlasTaskTrustFileStore.Create(TPath.Combine(mBlocker, 'task-trust.json'));
  mStore.Allow(FProject, 'abc');
  mStore.Refuse(FProject);
  Assert.IsTrue(mStore.Allowed(FProject, 'abc'), 'in der Sitzung gemerkt');
  Assert.IsTrue(mStore.Refused(FProject));
  Assert.IsFalse(TDirectory.Exists(mBlocker), 'kein Ordner angelegt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskTrustStoreTests);

end.
