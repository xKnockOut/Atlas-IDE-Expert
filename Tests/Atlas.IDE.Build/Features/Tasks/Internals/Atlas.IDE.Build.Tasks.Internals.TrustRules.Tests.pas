unit Atlas.IDE.Build.Tasks.Internals.TrustRules.Tests;

// Tests für die Zustimmung zu mehreren Aufgaben vor dem Build (F-13, F-16): welche starten dürfen, welche abgelehnt
// sind und nach welchen Atlas noch fragen würde.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Trust,
  Atlas.IDE.Build.Tasks.Internals.TrustStore;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskTrustRulesTests = class
  private const
    cProject = 'C:\Work\App.dproj';
  private
    FStore: IAtlasTaskTrustStore;
    FAnswer: TAtlasTaskTrustAnswer;
    FAsks: Integer;
    function NewTrust: IAtlasTaskTrust;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>Allows ohne Zustimmungsobjekt startet nichts.</summary>
    [Test]
    procedure AllowsWithoutTrustIsFalse;
    /// <summary>Filter fragt mit AAsk und nennt die abgelehnten Aufgaben, ohne AAsk zählt nur Gemerktes.</summary>
    [Test]
    procedure FilterAsksOnlyWhenAsked;
    /// <summary>Filter ohne Zustimmungsobjekt lässt nichts durch.</summary>
    [Test]
    procedure FilterWithoutTrustRefusesAll;
    /// <summary>F-16: Pending nennt die Aufgaben, nach denen Check fragen würde, ohne selbst zu fragen.</summary>
    [Test]
    procedure PendingNamesOpenQuestionsWithoutAsking;
  end;

implementation

uses
  Atlas.Tests.TaskSamples,
  Atlas.IDE.Build.Tasks.Internals.TrustRules,
  Atlas.IDE.Build.Tasks.Providers.Trust;

{ TAtlasTaskTrustRulesTests }

procedure TAtlasTaskTrustRulesTests.SetUp;
begin
  FStore := TAtlasTaskTrustMemoryStore.Create;
  FAnswer := TAtlasTaskTrustAnswer.NotNow;
  FAsks := 0;
end;

procedure TAtlasTaskTrustRulesTests.TearDown;
begin
  FStore := nil;
end;

function TAtlasTaskTrustRulesTests.NewTrust: IAtlasTaskTrust;
begin
  Result := TAtlasTaskTrust.Create(FStore,
    function(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): TAtlasTaskTrustAnswer
    begin
      Inc(FAsks);
      Result := FAnswer;
    end);
end;

procedure TAtlasTaskTrustRulesTests.AllowsWithoutTrustIsFalse;
var
  mTrust: IAtlasTaskTrust;
begin
  Assert.IsFalse(TAtlasTaskTrustRules.Allows(nil, cProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
  FAnswer := TAtlasTaskTrustAnswer.Allow;
  mTrust := NewTrust;
  Assert.IsTrue(TAtlasTaskTrustRules.Allows(mTrust, cProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.Save));
  Assert.AreEqual(1, FAsks);
end;

procedure TAtlasTaskTrustRulesTests.FilterAsksOnlyWhenAsked;
var
  mTrust: IAtlasTaskTrust;
  mTasks, mAllowed: TAtlasTaskDefinitions;
  mRefused: TArray<string>;
begin
  mTasks := [TTaskSamples.Lint('lint.exe'), TTaskSamples.Lint('test.exe')];
  mTasks[1].Name := 'Test';
  mTrust := NewTrust;
  FStore.Allow(cProject, TAtlasTaskTrust.Fingerprint(mTasks[0], TAtlasTaskTrustKind.BeforeBuild));
  mAllowed := TAtlasTaskTrustRules.Filter(mTrust, cProject, mTasks, False, mRefused);
  Assert.AreEqual(1, Integer(Length(mAllowed)), 'ohne Frage nur Gemerktes');
  Assert.AreEqual('Lint', mAllowed[0].Name);
  // Auch ohne Frage nennt Filter die nicht gemerkte Aufgabe (F-16: keine modale Frage im Compile-Ereignis).
  Assert.AreEqual(1, Integer(Length(mRefused)), 'ohne Frage abgelehnt');
  Assert.AreEqual('Test', mRefused[0]);
  Assert.AreEqual(0, FAsks);
  mAllowed := TAtlasTaskTrustRules.Filter(mTrust, cProject, mTasks, True, mRefused);
  Assert.AreEqual(1, Integer(Length(mAllowed)));
  Assert.AreEqual(1, Integer(Length(mRefused)));
  Assert.AreEqual('Test', mRefused[0]);
  Assert.AreEqual(1, FAsks, 'gefragt wird nur nach der unbekannten Aufgabe');
end;

procedure TAtlasTaskTrustRulesTests.FilterWithoutTrustRefusesAll;
var
  mAllowed: TAtlasTaskDefinitions;
  mRefused: TArray<string>;
begin
  mAllowed := TAtlasTaskTrustRules.Filter(nil, cProject, [TTaskSamples.Lint('lint.exe')], True, mRefused);
  Assert.AreEqual(0, Integer(Length(mAllowed)));
  Assert.AreEqual(1, Integer(Length(mRefused)));
  Assert.AreEqual('Lint', mRefused[0]);
  mAllowed := TAtlasTaskTrustRules.Filter(nil, cProject, [TTaskSamples.Lint('lint.exe')], False, mRefused);
  Assert.AreEqual(0, Integer(Length(mAllowed)));
  Assert.AreEqual(1, Integer(Length(mRefused)), 'auch ohne Frage abgelehnt');
  Assert.AreEqual('Lint', mRefused[0]);
end;

procedure TAtlasTaskTrustRulesTests.PendingNamesOpenQuestionsWithoutAsking;
var
  mTrust: IAtlasTaskTrust;
  mPending: TAtlasTaskDefinitions;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasTaskTrustRules.Pending(nil, cProject, [TTaskSamples.Lint('lint.exe')]))), 'ohne Trust');
  mTrust := NewTrust;
  mPending := TAtlasTaskTrustRules.Pending(mTrust, cProject, [TTaskSamples.Lint('lint.exe')]);
  Assert.AreEqual(1, Integer(Length(mPending)));
  Assert.AreEqual('lint.exe', mPending[0].Command);
  Assert.AreEqual(0, FAsks, 'Pending fragt nicht');
  mTrust.Check(cProject, TTaskSamples.Lint('lint.exe'), TAtlasTaskTrustKind.BeforeBuild);
  Assert.AreEqual(0, Integer(Length(TAtlasTaskTrustRules.Pending(mTrust, cProject, [TTaskSamples.Lint('lint.exe')]))),
    'in dieser Sitzung schon gefragt');
end;

end.
