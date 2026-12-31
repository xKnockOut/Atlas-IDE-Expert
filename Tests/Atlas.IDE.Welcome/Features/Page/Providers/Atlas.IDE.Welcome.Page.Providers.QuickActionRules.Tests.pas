unit Atlas.IDE.Welcome.Page.Providers.QuickActionRules.Tests;

// Regeln der Schnellaktionen über den Vertrag.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasQuickActionStepRulesTests = class
  public
    [Test]
    procedure SettingsAreNormalized;
    [Test]
    procedure ButtonsFollowTheProjectState;
    [Test]
    procedure ConsoleStartsInTheFolder;
    [Test]
    procedure LastTargetIsKeptWhenTheProjectKnowsIt;
    [Test]
    procedure BuildStepsAndTestProject;
  end;

implementation

uses
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.QuickActions,
  Atlas.IDE.Welcome.Page.Providers.QuickActionRules;

{ TAtlasQuickActionStepRulesTests }

procedure TAtlasQuickActionStepRulesTests.SettingsAreNormalized;
var
  mRules: IAtlasQuickActionStepRules;
begin
  mRules := TAtlasQuickActionStepRules.Create;
  Assert.AreEqual(mRules.ItemsText([TAtlasQuickAction.Build, TAtlasQuickAction.Pull]),
    mRules.NormalizedItems(' pull, build,pull,unbekannt'));
  Assert.IsTrue(mRules.ParseItems('pull') = [TAtlasQuickAction.Pull]);
  Assert.AreEqual('pwsh.exe', mRules.NormalizedConsole('  pwsh.exe '));
end;

procedure TAtlasQuickActionStepRulesTests.ButtonsFollowTheProjectState;
var
  mRules: IAtlasQuickActionStepRules;
  mVcs: TAtlasProjectVcs;
  mButtons: TAtlasQuickActionButtons;
  mItems: TAtlasQuickActions;
begin
  mRules := TAtlasQuickActionStepRules.Create;
  mVcs := Default(TAtlasProjectVcs);
  mItems := mRules.ShownItems([TAtlasQuickAction.Tests, TAtlasQuickAction.Folder, TAtlasQuickAction.Tasks], False, False);
  Assert.IsTrue(mItems = [TAtlasQuickAction.Folder]);
  mButtons := mRules.Buttons(mItems, mVcs, False, False);
  mRules.AskExternals(mButtons);
  Assert.AreEqual(1, Integer(Length(mButtons)));
  Assert.IsTrue(mButtons[0].Enabled);
  Assert.IsFalse(mRules.IsUpdate(mVcs), 'ohne Versionsverwaltung');
  Assert.AreEqual<TAtlasPullBlock>(TAtlasPullBlock.None, mRules.PullBlock(mVcs), 'unbekannter Stand');
end;

procedure TAtlasQuickActionStepRulesTests.ConsoleStartsInTheFolder;
var
  mRules: IAtlasQuickActionStepRules;
  mFileName, mParameters: string;
begin
  mRules := TAtlasQuickActionStepRules.Create;
  Assert.IsTrue(mRules.ConsoleCommand('cmd.exe', 'C:\Src', mFileName, mParameters));
  Assert.AreEqual('cmd.exe', mFileName);
  Assert.IsFalse(mRules.ConsoleCommand('cmd.exe', '', mFileName, mParameters), 'ohne Ordner');
  Assert.IsTrue(mRules.ConsoleFallback('wt.exe', mFileName));
  Assert.IsFalse(mRules.ConsoleFallback('pwsh.exe', mFileName));
end;

procedure TAtlasQuickActionStepRulesTests.LastTargetIsKeptWhenTheProjectKnowsIt;
var
  mRules: IAtlasQuickActionStepRules;
  mTargets: TAtlasProjectTargets;
  mConfiguration, mPlatform: string;
begin
  mRules := TAtlasQuickActionStepRules.Create;
  mTargets := mRules.ReadTargets('');
  mRules.ChooseTarget(mTargets, 'Fehlt', 'Fehlt', mConfiguration, mPlatform);
  Assert.AreEqual('', mConfiguration);
  Assert.AreEqual('', mPlatform);
end;

procedure TAtlasQuickActionStepRulesTests.BuildStepsAndTestProject;
var
  mRules: IAtlasQuickActionStepRules;
  mCandidates: TArray<string>;
begin
  mRules := TAtlasQuickActionStepRules.Create;
  Assert.IsTrue(mRules.IsGroup('C:\A\B.groupproj'));
  Assert.AreEqual<TAtlasQuickBuildStep>(TAtlasQuickBuildStep.Next, mRules.AfterBuild('', True, 0, 2));
  Assert.AreEqual<TAtlasQuickBuildStep>(TAtlasQuickBuildStep.Done, mRules.AfterBuild('', True, 1, 2));
  Assert.IsTrue(mRules.ByKey(10500, 10000, 1000));
  Assert.IsFalse(mRules.ByKey(11000, 10000, 1000));
  Assert.AreEqual('', mRules.TestProjectFor('C:\A\B.dproj',
    function(const AFileName: string): Boolean
    begin
      Result := False;
    end,
    function(const AFileName: string; out ALines: TArray<string>): Boolean
    begin
      ALines := nil;
      Result := False;
    end, mCandidates), 'keine Datei vorhanden');
  Assert.AreEqual(0, Integer(Length(mCandidates)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQuickActionStepRulesTests);

end.
