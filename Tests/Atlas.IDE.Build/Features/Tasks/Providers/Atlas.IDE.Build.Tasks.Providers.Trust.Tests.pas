unit Atlas.IDE.Build.Tasks.Providers.Trust.Tests;

// Tests für die Zustimmung zu selbst startenden Projektaufgaben (F-13) ohne IDE: Fingerabdruck, Frage genau
// einmal je Stand, „Erlauben“, „Nicht jetzt“, „Für dieses Projekt nie“, geänderter Befehl, unbeaufsichtigte Läufe
// und die Ablage im Benutzerprofil statt im Projektordner. Datei und JSON der Ablage: Internals.TrustStore.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Internals.TrustStore,
  Atlas.IDE.Build.Tasks.Providers.Trust;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskTrustTests = class
  private
    FFolder: string;
    FProject: string;
    FStore: IAtlasTaskTrustStore;
    FAnswer: TAtlasTaskTrustAnswer;
    FAsks: Integer;
    function NewTrust: TAtlasTaskTrust;
    /// <summary>Wie NewTrust, mit AStore als Ablage (nil: ohne).</summary>
    function NewTrustOn(const AStore: IAtlasTaskTrustStore): TAtlasTaskTrust;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Zustimmung startet nichts, die Frage kommt genau einmal je Stand.</summary>
    [Test]
    procedure WithoutConsentNothingAndAskOnce;
    /// <summary>Nach „Erlauben“ ohne Frage, auch in einer neuen Sitzung.</summary>
    [Test]
    procedure AfterAllowNoQuestion;
    /// <summary>Geänderter Befehl, Argumente, cwd, env oder Auslöser fragen wieder.</summary>
    [Test]
    procedure ChangedTaskAsksAgain;
    /// <summary>„Für dieses Projekt nie“ sperrt alle Aufgaben des Projekts ohne weitere Frage.</summary>
    [Test]
    procedure NeverRefusesWholeProject;
    /// <summary>Ohne Frage (fehlende Shell) startet nichts.</summary>
    [Test]
    procedure WithoutAskNothingStarts;
    /// <summary>Grant und Unattended für unbeaufsichtigte Läufe.</summary>
    [Test]
    procedure GrantAndUnattendedAllowWithoutAsking;
    /// <summary>Der Fingerabdruck ist SHA-256 (64 Hexziffern) und hängt nicht vom Projektordner ab.</summary>
    [Test]
    procedure FingerprintIsShaAndWithoutPaths;
    /// <summary>F-16: WouldAsk sagt, ob Check fragen würde, ohne selbst zu fragen.</summary>
    [Test]
    procedure WouldAskSaysWithoutAsking;
    /// <summary>F-17: Geänderte files-Masken oder ein anderes Zeitlimit verlangen eine neue Zustimmung.</summary>
    [Test]
    procedure FingerprintCoversFilesAndTimeout;
    /// <summary>Die Ablage liegt im Benutzerprofil, nicht im Projektordner, und überlebt eine neue Sitzung.</summary>
    [Test]
    procedure StoreLivesInUserProfileNotProjectFolder;
    /// <summary>„Nicht jetzt“ gilt nur für die Sitzung: Eine neue Sitzung fragt wieder.</summary>
    [Test]
    procedure NotNowAsksAgainInNewSession;
    /// <summary>Projektschlüssel ohne Groß-/Kleinschreibung; nach „nie“ zählt auch eine gemerkte Zustimmung
    /// nicht mehr.</summary>
    [Test]
    procedure RefusalIgnoresCaseAndOverridesAllowed;
    /// <summary>Ohne Ablage startet nichts und es wird nicht gefragt; Grant schadet nicht; Unattended gilt.</summary>
    [Test]
    procedure WithoutStoreOnlyUnattendedAllows;
    /// <summary>Fehlt ein env-Wert, zählt er als leer; ein anderer Wert ändert den Fingerabdruck.</summary>
    [Test]
    procedure MissingEnvValueCountsAsEmpty;
    /// <summary>Feldgrenzen verschieben sich nicht: ['a', 'b'] ist nicht ['ab'], Name+Befehl nicht verschoben.
    /// </summary>
    [Test]
    procedure FingerprintKeepsFieldBoundaries;
    /// <summary>Das Format des Fingerabdrucks ist festgeschrieben: Ändert es sich, fragt Atlas bei jeder gemerkten
    /// Zustimmung erneut. Der Name der Aufgabe gehört dazu.</summary>
    [Test]
    procedure FingerprintFormatIsPinned;
    /// <summary>Ohne genannte Ablage gilt die des Benutzers: Ein unbekanntes Projekt fragt, außer im unbeaufsichtigten
    /// Lauf.</summary>
    [Test]
    procedure UsersTrustAsksUnlessUnattended;
  end;

implementation

uses
  Atlas.Tests.TaskSamples,
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.AppData;

{ TAtlasTaskTrustTests }

procedure TAtlasTaskTrustTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasTaskTrust' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  FProject := TPath.Combine(FFolder, 'App.dproj');
  FStore := TAtlasTaskTrustMemoryStore.Create;
  FAnswer := TAtlasTaskTrustAnswer.NotNow;
  FAsks := 0;
end;

procedure TAtlasTaskTrustTests.TearDown;
begin
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FProject := '';
  FStore := nil;
end;

function TAtlasTaskTrustTests.NewTrust: TAtlasTaskTrust;
begin
  Result := NewTrustOn(FStore);
end;

function TAtlasTaskTrustTests.NewTrustOn(const AStore: IAtlasTaskTrustStore): TAtlasTaskTrust;
begin
  Result := TAtlasTaskTrust.Create(AStore,
    function(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): TAtlasTaskTrustAnswer
    begin
      Inc(FAsks);
      Result := FAnswer;
    end);
end;

procedure TAtlasTaskTrustTests.WithoutConsentNothingAndAskOnce;
var
  mTrust: TAtlasTaskTrust;
begin
  mTrust := NewTrust;
  try
    Assert.IsFalse(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save), 'Nicht jetzt');
    Assert.IsFalse(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save), 'weiter nicht');
    Assert.AreEqual(1, FAsks, 'genau eine Frage je Stand');
    Assert.IsFalse(mTrust.Known(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
  finally
    mTrust.Free;
  end;
end;

procedure TAtlasTaskTrustTests.AfterAllowNoQuestion;
var
  mTrust: TAtlasTaskTrust;
begin
  FAnswer := TAtlasTaskTrustAnswer.Allow;
  mTrust := NewTrust;
  try
    Assert.IsTrue(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
    Assert.IsTrue(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
    Assert.AreEqual(1, FAsks);
  finally
    mTrust.Free;
  end;
  mTrust := NewTrust;
  try
    Assert.IsTrue(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save), 'neue Sitzung');
    Assert.AreEqual(1, FAsks, 'keine weitere Frage');
  finally
    mTrust.Free;
  end;
end;

procedure TAtlasTaskTrustTests.ChangedTaskAsksAgain;
var
  mTrust: TAtlasTaskTrust;
  mTask: TAtlasTaskDefinition;
begin
  FAnswer := TAtlasTaskTrustAnswer.Allow;
  mTrust := NewTrust;
  try
    Assert.IsTrue(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
    FAnswer := TAtlasTaskTrustAnswer.NotNow;
    Assert.IsFalse(mTrust.Check(FProject, TTaskSamples.Lint('evil.exe'), TAtlasTaskTrustKind.Save), 'anderer Befehl');
    Assert.AreEqual(2, FAsks, 'geänderter Befehl fragt wieder');
    mTask := TTaskSamples.Lint('lint.exe');
    mTask.Args := TArray<string>.Create('--fix');
    Assert.IsFalse(mTrust.Check(FProject, mTask, TAtlasTaskTrustKind.Save), 'andere Argumente');
    mTask := TTaskSamples.Lint('lint.exe');
    mTask.Cwd := '..';
    Assert.IsFalse(mTrust.Check(FProject, mTask, TAtlasTaskTrustKind.Save), 'anderer Arbeitsordner');
    mTask := TTaskSamples.Lint('lint.exe');
    mTask.EnvValues := TArray<string>.Create('prod');
    Assert.IsFalse(mTrust.Check(FProject, mTask, TAtlasTaskTrustKind.Save), 'andere Umgebung');
    Assert.IsFalse(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.BeforeBuild), 'anderer Auslöser');
    Assert.AreEqual(6, FAsks);
  finally
    mTrust.Free;
  end;
end;

procedure TAtlasTaskTrustTests.NeverRefusesWholeProject;
var
  mTrust: TAtlasTaskTrust;
begin
  FAnswer := TAtlasTaskTrustAnswer.Never;
  mTrust := NewTrust;
  try
    Assert.IsFalse(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
    Assert.IsFalse(mTrust.Check(FProject, TTaskSamples.Lint('other.exe'), TAtlasTaskTrustKind.StartProfile));
    Assert.AreEqual(1, FAsks, 'nach „nie“ keine Frage mehr im Projekt');
    Assert.IsTrue(FStore.Refused(FProject));
  finally
    mTrust.Free;
  end;
end;

procedure TAtlasTaskTrustTests.WithoutAskNothingStarts;
var
  mTrust: TAtlasTaskTrust;
begin
  mTrust := TAtlasTaskTrust.Create(FStore, nil);
  try
    Assert.IsFalse(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
  finally
    mTrust.Free;
  end;
end;

procedure TAtlasTaskTrustTests.GrantAndUnattendedAllowWithoutAsking;
var
  mTrust: TAtlasTaskTrust;
begin
  mTrust := NewTrust;
  try
    mTrust.Grant(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save);
    Assert.IsTrue(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save), 'vorab gesetzt');
    Assert.AreEqual(0, FAsks);
    mTrust.Unattended := True;
    Assert.IsTrue(mTrust.Check(FProject, TTaskSamples.Lint('other.exe'), TAtlasTaskTrustKind.BeforeBuild), 'unbeaufsichtigt');
    Assert.AreEqual(0, FAsks);
  finally
    mTrust.Free;
  end;
end;

procedure TAtlasTaskTrustTests.FingerprintIsShaAndWithoutPaths;
var
  mPrint: string;
begin
  mPrint := TAtlasTaskTrust.Fingerprint(TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save);
  Assert.AreEqual(64, Integer(Length(mPrint)));
  Assert.AreEqual(mPrint, LowerCase(mPrint));
  Assert.AreEqual(mPrint, TAtlasTaskTrust.Fingerprint(TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save), 'stabil');
  Assert.AreNotEqual(mPrint, TAtlasTaskTrust.Fingerprint(TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.StartProfile));
end;

procedure TAtlasTaskTrustTests.WouldAskSaysWithoutAsking;
var
  mTrust: TAtlasTaskTrust;
begin
  FAnswer := TAtlasTaskTrustAnswer.NotNow;
  mTrust := NewTrust;
  try
    Assert.IsTrue(mTrust.WouldAsk(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.BeforeBuild));
    Assert.AreEqual(0, FAsks, 'WouldAsk fragt nicht');
    mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.BeforeBuild);
    Assert.AreEqual(1, FAsks);
    Assert.IsFalse(mTrust.WouldAsk(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.BeforeBuild),
      'in dieser Sitzung schon gefragt');
    Assert.IsTrue(mTrust.WouldAsk(FProject, TTaskSamples.Lint('other.exe'), TAtlasTaskTrustKind.BeforeBuild), 'anderer Stand');
    mTrust.Grant(FProject, TTaskSamples.Lint('other.exe'), TAtlasTaskTrustKind.BeforeBuild);
    Assert.IsFalse(mTrust.WouldAsk(FProject, TTaskSamples.Lint('other.exe'), TAtlasTaskTrustKind.BeforeBuild), 'erlaubt');
    mTrust.Unattended := True;
    Assert.IsFalse(mTrust.WouldAsk(FProject, TTaskSamples.Lint('third.exe'), TAtlasTaskTrustKind.BeforeBuild), 'unbeaufsichtigt');
  finally
    mTrust.Free;
  end;
end;

procedure TAtlasTaskTrustTests.FingerprintCoversFilesAndTimeout;
var
  mTask: TAtlasTaskDefinition;
  mPrint: string;
begin
  mTask := TTaskSamples.Lint('lint.exe');
  mTask.Files := ['*.md'];
  mPrint := TAtlasTaskTrust.Fingerprint(mTask, TAtlasTaskTrustKind.Save);
  mTask.Files := ['**'];
  Assert.AreNotEqual(mPrint, TAtlasTaskTrust.Fingerprint(mTask, TAtlasTaskTrustKind.Save), 'Maske erweitert');
  mTask.Files := ['*.md', '!x.md'];
  Assert.AreNotEqual(mPrint, TAtlasTaskTrust.Fingerprint(mTask, TAtlasTaskTrustKind.Save), 'Maske ergänzt');
  // Grenzen zwischen den Masken zählen: ['a', 'b'] ist nicht ['ab'].
  mTask.Files := ['*.m', 'd'];
  Assert.AreNotEqual(mPrint, TAtlasTaskTrust.Fingerprint(mTask, TAtlasTaskTrustKind.Save), 'Grenzen');
  mTask.Files := ['*.md'];
  Assert.AreEqual(mPrint, TAtlasTaskTrust.Fingerprint(mTask, TAtlasTaskTrustKind.Save), 'unverändert');
  mTask.TimeoutSec := 30;
  Assert.AreNotEqual(mPrint, TAtlasTaskTrust.Fingerprint(mTask, TAtlasTaskTrustKind.Save), 'Zeitlimit');
end;

procedure TAtlasTaskTrustTests.StoreLivesInUserProfileNotProjectFolder;
var
  mFile, mAppData: string;
  mStore: IAtlasTaskTrustStore;
begin
  // Nie relativ: ohne APPDATA läge die Ablage sonst im aktuellen Ordner, in der IDE oft der Projektordner.
  Assert.IsTrue(TPath.IsPathRooted(TAtlasTaskTrust.StoreFile), 'absolut: ' + TAtlasTaskTrust.StoreFile);
  mAppData := TAppData.Roaming;
  Assert.IsTrue(TAtlasTaskTrust.StoreFile.StartsWith(IncludeTrailingPathDelimiter(mAppData), True),
    'im Benutzerprofil: ' + TAtlasTaskTrust.StoreFile);
  Assert.IsFalse(TAtlasTaskTrust.StoreFile.StartsWith(IncludeTrailingPathDelimiter(FFolder), True));
  // Dateiablage: Zustimmung überlebt eine neue Sitzung; im Projektordner entsteht nichts.
  mFile := TPath.Combine(TPath.Combine(FFolder, 'Profil'), TAtlasTaskTrust.cFileName);
  mStore := TAtlasTaskTrustFileStore.Create(mFile);
  mStore.Allow(FProject, 'abc');
  mStore := TAtlasTaskTrustFileStore.Create(mFile);
  Assert.IsTrue(mStore.Allowed(FProject, 'abc'));
  Assert.IsFalse(mStore.Allowed(FProject, 'abd'));
  Assert.IsFalse(TFile.Exists(TPath.Combine(FFolder, TAtlasTaskTrust.cFileName)), 'nicht neben dem Projekt');
end;

procedure TAtlasTaskTrustTests.NotNowAsksAgainInNewSession;
var
  mTrust: TAtlasTaskTrust;
begin
  mTrust := NewTrust;
  try
    Assert.IsFalse(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
  finally
    mTrust.Free;
  end;
  Assert.IsFalse(FStore.Refused(FProject), '„Nicht jetzt“ sperrt nicht');
  FAnswer := TAtlasTaskTrustAnswer.Allow;
  mTrust := NewTrust;
  try
    Assert.IsTrue(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save), 'neue Sitzung fragt');
    Assert.AreEqual(2, FAsks);
  finally
    mTrust.Free;
  end;
end;

procedure TAtlasTaskTrustTests.RefusalIgnoresCaseAndOverridesAllowed;
var
  mTrust: TAtlasTaskTrust;
begin
  mTrust := NewTrust;
  try
    mTrust.Grant(UpperCase(FProject), TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save);
    Assert.IsTrue(mTrust.Known(LowerCase(FProject), TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save), 'Schreibweise');
    FStore.Refuse(LowerCase(FProject));
    Assert.IsTrue(FStore.Refused(UpperCase(FProject)));
    Assert.IsFalse(mTrust.Known(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save), 'Known nach „nie“');
    Assert.IsFalse(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save), 'Check nach „nie“');
    Assert.AreEqual(0, FAsks);
  finally
    mTrust.Free;
  end;
end;

procedure TAtlasTaskTrustTests.WithoutStoreOnlyUnattendedAllows;
var
  mTrust: TAtlasTaskTrust;
begin
  FAnswer := TAtlasTaskTrustAnswer.Allow;
  mTrust := NewTrustOn(nil);
  try
    mTrust.Grant(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save);
    Assert.IsFalse(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
    Assert.IsFalse(mTrust.Known(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
    Assert.AreEqual(0, FAsks, 'ohne Ablage keine Frage');
    mTrust.Unattended := True;
    Assert.IsTrue(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
    Assert.IsTrue(mTrust.Known(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
  finally
    mTrust.Free;
  end;
end;

procedure TAtlasTaskTrustTests.MissingEnvValueCountsAsEmpty;
var
  mShort, mEmpty, mOther: TAtlasTaskDefinition;
begin
  mShort := TTaskSamples.Lint('lint.exe');
  mShort.EnvNames := TArray<string>.Create('MODE', 'LEVEL');
  mEmpty := mShort;
  mEmpty.EnvValues := TArray<string>.Create('ci', '');
  mOther := mShort;
  mOther.EnvValues := TArray<string>.Create('ci', '2');
  Assert.AreEqual(TAtlasTaskTrust.Fingerprint(mEmpty, TAtlasTaskTrustKind.Save),
    TAtlasTaskTrust.Fingerprint(mShort, TAtlasTaskTrustKind.Save));
  Assert.AreNotEqual(TAtlasTaskTrust.Fingerprint(mOther, TAtlasTaskTrustKind.Save),
    TAtlasTaskTrust.Fingerprint(mShort, TAtlasTaskTrustKind.Save));
end;

procedure TAtlasTaskTrustTests.FingerprintKeepsFieldBoundaries;
var
  mSplit, mJoined, mShifted: TAtlasTaskDefinition;
begin
  mSplit := TTaskSamples.Lint('lint.exe');
  mSplit.Args := TArray<string>.Create('a', 'b');
  mJoined := TTaskSamples.Lint('lint.exe');
  mJoined.Args := TArray<string>.Create('ab');
  Assert.AreNotEqual(TAtlasTaskTrust.Fingerprint(mSplit, TAtlasTaskTrustKind.Save),
    TAtlasTaskTrust.Fingerprint(mJoined, TAtlasTaskTrustKind.Save), 'Argumente');
  mShifted := TTaskSamples.Lint('t.exe');
  mShifted.Name := 'Lin';
  Assert.AreNotEqual(TAtlasTaskTrust.Fingerprint(TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save),
    TAtlasTaskTrust.Fingerprint(mShifted, TAtlasTaskTrustKind.Save), 'Name und Befehl');
  Assert.AreNotEqual(TAtlasTaskTrust.Fingerprint(TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Manual),
    TAtlasTaskTrust.Fingerprint(TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.BeforeBuild), 'Auslöser');
end;

procedure TAtlasTaskTrustTests.FingerprintFormatIsPinned;
var
  mRenamed: TAtlasTaskDefinition;
begin
  // SHA-256 über "18:atlas-task-trust-24:Lint8:lint.exe1:15:--all3:src1:14:MODE2:ci4:save1:01:0" (Version 2 mit
  // files-Masken und Zeitlimit, F-17).
  Assert.AreEqual('2657e132e27a7d400dc2c62f2b03fdcbf520fed46b63ac2df0475b6a099cc3a3',
    TAtlasTaskTrust.Fingerprint(TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
  mRenamed := TTaskSamples.Lint('lint.exe');
  mRenamed.Name := 'Lint2';
  Assert.AreNotEqual(TAtlasTaskTrust.Fingerprint(TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save),
    TAtlasTaskTrust.Fingerprint(mRenamed, TAtlasTaskTrustKind.Save), 'anderer Name');
end;

procedure TAtlasTaskTrustTests.UsersTrustAsksUnlessUnattended;
var
  mTrust: TAtlasTaskTrust;
  mAsks: Integer;
begin
  mAsks := 0;
  mTrust := TAtlasTaskTrust.Create(
    function(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): TAtlasTaskTrustAnswer
    begin
      Inc(mAsks);
      Result := TAtlasTaskTrustAnswer.NotNow;
    end);
  try
    Assert.IsTrue(mTrust.Unattended = TAtlasTaskTrust.UnattendedFromEnvironment);
    Assert.IsTrue(mTrust.Check(FProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save) =
      mTrust.Unattended);
    Assert.AreEqual(Integer(Ord(not mTrust.Unattended)), mAsks);
  finally
    mTrust.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskTrustTests);

end.
