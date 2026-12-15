unit Atlas.IDE.Build.Tasks.Trust.Tests;

// Tests für die Zustimmung zu selbst startenden Projektaufgaben (F-13) ohne IDE: Fingerabdruck, Frage genau
// einmal je Stand, „Erlauben“, „Nicht jetzt“, „Für dieses Projekt nie“, geänderter Befehl, unbeaufsichtigte Läufe
// und die Ablage im Benutzerprofil statt im Projektordner.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Trust;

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
    function Task(const ACommand: string): TAtlasTaskDefinition;
    function NewTrust: TAtlasTaskTrust;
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
    /// <summary>F-16: WouldAsk und Pending sagen, ob Check fragen würde, ohne selbst zu fragen.</summary>
    [Test]
    procedure PendingNamesOpenQuestionsWithoutAsking;
    /// <summary>F-17: Geänderte files-Masken oder ein anderes Zeitlimit verlangen eine neue Zustimmung.</summary>
    [Test]
    procedure FingerprintCoversFilesAndTimeout;
    /// <summary>Die Ablage liegt im Benutzerprofil, nicht im Projektordner, und überlebt eine neue Sitzung.</summary>
    [Test]
    procedure StoreLivesInUserProfileNotProjectFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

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

function TAtlasTaskTrustTests.Task(const ACommand: string): TAtlasTaskDefinition;
begin
  Result := Default(TAtlasTaskDefinition);
  Result.Name := 'Lint';
  Result.Command := ACommand;
  Result.Args := TArray<string>.Create('--all');
  Result.Cwd := 'src';
  Result.EnvNames := TArray<string>.Create('MODE');
  Result.EnvValues := TArray<string>.Create('ci');
  Result.RunOn := TAtlasTaskRunOn.Save;
end;

function TAtlasTaskTrustTests.NewTrust: TAtlasTaskTrust;
begin
  Result := TAtlasTaskTrust.Create(FStore,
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
    Assert.IsFalse(mTrust.Check(FProject, Task('lint.exe'), TAtlasTaskTrustKind.Save), 'Nicht jetzt');
    Assert.IsFalse(mTrust.Check(FProject, Task('lint.exe'), TAtlasTaskTrustKind.Save), 'weiter nicht');
    Assert.AreEqual(1, FAsks, 'genau eine Frage je Stand');
    Assert.IsFalse(mTrust.Known(FProject, Task('lint.exe'), TAtlasTaskTrustKind.Save));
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
    Assert.IsTrue(mTrust.Check(FProject, Task('lint.exe'), TAtlasTaskTrustKind.Save));
    Assert.IsTrue(mTrust.Check(FProject, Task('lint.exe'), TAtlasTaskTrustKind.Save));
    Assert.AreEqual(1, FAsks);
  finally
    mTrust.Free;
  end;
  mTrust := NewTrust;
  try
    Assert.IsTrue(mTrust.Check(FProject, Task('lint.exe'), TAtlasTaskTrustKind.Save), 'neue Sitzung');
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
    Assert.IsTrue(mTrust.Check(FProject, Task('lint.exe'), TAtlasTaskTrustKind.Save));
    FAnswer := TAtlasTaskTrustAnswer.NotNow;
    Assert.IsFalse(mTrust.Check(FProject, Task('evil.exe'), TAtlasTaskTrustKind.Save), 'anderer Befehl');
    Assert.AreEqual(2, FAsks, 'geänderter Befehl fragt wieder');
    mTask := Task('lint.exe');
    mTask.Args := TArray<string>.Create('--fix');
    Assert.IsFalse(mTrust.Check(FProject, mTask, TAtlasTaskTrustKind.Save), 'andere Argumente');
    mTask := Task('lint.exe');
    mTask.Cwd := '..';
    Assert.IsFalse(mTrust.Check(FProject, mTask, TAtlasTaskTrustKind.Save), 'anderer Arbeitsordner');
    mTask := Task('lint.exe');
    mTask.EnvValues := TArray<string>.Create('prod');
    Assert.IsFalse(mTrust.Check(FProject, mTask, TAtlasTaskTrustKind.Save), 'andere Umgebung');
    Assert.IsFalse(mTrust.Check(FProject, Task('lint.exe'), TAtlasTaskTrustKind.BeforeBuild), 'anderer Auslöser');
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
    Assert.IsFalse(mTrust.Check(FProject, Task('lint.exe'), TAtlasTaskTrustKind.Save));
    Assert.IsFalse(mTrust.Check(FProject, Task('other.exe'), TAtlasTaskTrustKind.StartProfile));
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
    Assert.IsFalse(mTrust.Check(FProject, Task('lint.exe'), TAtlasTaskTrustKind.Save));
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
    mTrust.Grant(FProject, Task('lint.exe'), TAtlasTaskTrustKind.Save);
    Assert.IsTrue(mTrust.Check(FProject, Task('lint.exe'), TAtlasTaskTrustKind.Save), 'vorab gesetzt');
    Assert.AreEqual(0, FAsks);
    mTrust.Unattended := True;
    Assert.IsTrue(mTrust.Check(FProject, Task('other.exe'), TAtlasTaskTrustKind.BeforeBuild), 'unbeaufsichtigt');
    Assert.AreEqual(0, FAsks);
  finally
    mTrust.Free;
  end;
end;

procedure TAtlasTaskTrustTests.FingerprintIsShaAndWithoutPaths;
var
  mPrint: string;
begin
  mPrint := TAtlasTaskTrust.Fingerprint(Task('lint.exe'), TAtlasTaskTrustKind.Save);
  Assert.AreEqual(64, Integer(Length(mPrint)));
  Assert.AreEqual(mPrint, LowerCase(mPrint));
  Assert.AreEqual(mPrint, TAtlasTaskTrust.Fingerprint(Task('lint.exe'), TAtlasTaskTrustKind.Save), 'stabil');
  Assert.AreNotEqual(mPrint, TAtlasTaskTrust.Fingerprint(Task('lint.exe'), TAtlasTaskTrustKind.StartProfile));
end;

procedure TAtlasTaskTrustTests.PendingNamesOpenQuestionsWithoutAsking;
var
  mTrust: TAtlasTaskTrust;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasTaskTrust.Pending(nil, FProject, [Task('lint.exe')]))), 'ohne Trust');
  FAnswer := TAtlasTaskTrustAnswer.NotNow;
  mTrust := NewTrust;
  try
    Assert.AreEqual(1, Integer(Length(TAtlasTaskTrust.Pending(mTrust, FProject, [Task('lint.exe')]))));
    Assert.AreEqual(0, FAsks, 'Pending fragt nicht');
    mTrust.Check(FProject, Task('lint.exe'), TAtlasTaskTrustKind.BeforeBuild);
    Assert.AreEqual(1, FAsks);
    Assert.IsFalse(mTrust.WouldAsk(FProject, Task('lint.exe'), TAtlasTaskTrustKind.BeforeBuild),
      'in dieser Sitzung schon gefragt');
    Assert.IsTrue(mTrust.WouldAsk(FProject, Task('other.exe'), TAtlasTaskTrustKind.BeforeBuild), 'anderer Stand');
    mTrust.Grant(FProject, Task('other.exe'), TAtlasTaskTrustKind.BeforeBuild);
    Assert.IsFalse(mTrust.WouldAsk(FProject, Task('other.exe'), TAtlasTaskTrustKind.BeforeBuild), 'erlaubt');
    mTrust.Unattended := True;
    Assert.IsFalse(mTrust.WouldAsk(FProject, Task('third.exe'), TAtlasTaskTrustKind.BeforeBuild), 'unbeaufsichtigt');
  finally
    mTrust.Free;
  end;
end;

procedure TAtlasTaskTrustTests.FingerprintCoversFilesAndTimeout;
var
  mTask: TAtlasTaskDefinition;
  mPrint: string;
begin
  mTask := Task('lint.exe');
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
  mAppData := IncludeTrailingPathDelimiter(GetEnvironmentVariable('APPDATA'));
  Assert.IsTrue(TAtlasTaskTrust.StoreFile.StartsWith(mAppData, True), 'im Benutzerprofil: ' +
    TAtlasTaskTrust.StoreFile);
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskTrustTests);

end.
