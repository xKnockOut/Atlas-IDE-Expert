unit Atlas.IDE.Welcome.Page.Providers.WorkRules.Tests;

// Regeln von „Weiterarbeiten“ über den Vertrag: Schritte, Issues und gemerkte Stellen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasContinueStepRulesTests = class
  public
    [Test]
    procedure StateBecomesAPlan;
    [Test]
    procedure PositionsInTextAndList;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasIssueWorkRulesTests = class
  public
    [Test]
    procedure EntriesAreStoredAndRemoved;
    [Test]
    procedure StatesAreMatchedByKey;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasSavedRulesTests = class
  public
    [Test]
    procedure PlacesInTextAndGroup;
    [Test]
    procedure SavedListAddsTheFavorites;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Favorites,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Work,
  Atlas.IDE.Welcome.Page.Providers.WorkRules;

const
  cFile = 'C:\Src\Kunde.pas';

{ TAtlasContinueStepRulesTests }

procedure TAtlasContinueStepRulesTests.StateBecomesAPlan;
var
  mRules: IAtlasContinueStepRules;
  mTab: TAtlasWorkTab;
  mState: TAtlasWorkState;
  mPlan: TAtlasContinuePlan;
  mIncoming: TAtlasContinueIncoming;
begin
  mRules := TAtlasContinueStepRules.Create;
  mTab := Default(TAtlasWorkTab);
  mTab.FileName := cFile;
  mState := mRules.Build(TArray<TAtlasWorkTab>.Create(mTab), cFile, nil, Default(TAtlasWorkState), 46000);
  Assert.AreEqual(1, Integer(Length(mState.Tabs)));
  mPlan := mRules.Plan('C:\Src\App.dproj', mState,
    function(const AFileName: string): Boolean
    begin
      Result := False;
    end);
  Assert.AreEqual('Kunde.pas', mRules.MissingNames(mPlan.Missing));
  Assert.IsFalse(mRules.ProbeHead(nil, mState), 'ohne Versionsverwaltung');
  Assert.IsFalse(mRules.ProbeIncoming(nil, nil, Default(TAtlasContinueProbe), mIncoming));
end;

procedure TAtlasContinueStepRulesTests.PositionsInTextAndList;
var
  mRules: IAtlasContinueStepRules;
  mFiles: TArray<string>;
begin
  mRules := TAtlasContinueStepRules.Create;
  Assert.AreEqual('', mRules.MethodAt('', 1));
  Assert.IsTrue(mRules.ActiveInPlan(0, 1));
  Assert.IsFalse(mRules.ActiveInPlan(1, 1));
  mFiles := mRules.OwnFirst(TArray<string>.Create('b.pas'), TArray<string>.Create('a.pas', 'b.pas'));
  Assert.AreEqual('b.pas', mFiles[0]);
end;

{ TAtlasIssueWorkRulesTests }

procedure TAtlasIssueWorkRulesTests.EntriesAreStoredAndRemoved;
var
  mRules: IAtlasIssueWorkRules;
  mEntries, mRead: TAtlasIssueWorkEntries;
  mEntry: TAtlasIssueWorkEntry;
  mState: TAtlasWorkState;
  mSummary: TAtlasProjectSummary;
begin
  mRules := TAtlasIssueWorkRules.Create;
  mState := Default(TAtlasWorkState);
  mState.At := 46000;
  SetLength(mState.Tabs, 1);
  mState.Tabs[0].FileName := cFile;
  mEntries := mRules.Store(nil, TAtlasIssueWorkEntry.Create('#1', 'Titel', 'feature/1', mState), 5);
  Assert.IsTrue(mRules.Find(mEntries, '#1', mEntry));
  Assert.AreEqual('Titel', mEntry.Title);
  Assert.AreEqual('Titel', mRules.KeepNames(TAtlasIssueWorkEntry.Create('#1', '', '', mState), mEntry).Title);
  Assert.AreEqual('#1', string.Join(',', mRules.Keys(mEntries)));
  mSummary := Default(TAtlasProjectSummary);
  mRules.Write(mSummary, mEntries);
  Assert.IsTrue(mRules.Read(mSummary, mRead));
  Assert.AreEqual(1, Integer(Length(mRead)));
  Assert.AreEqual(0, Integer(Length(mRules.Without(mEntries, TArray<string>.Create('#1')))));
  Assert.AreEqual(0, Integer(Length(mRules.Rows(nil, nil, nil, 5))));
  Assert.AreEqual(0, Integer(Length(mRules.ChangesSince(nil, 0))));
end;

procedure TAtlasIssueWorkRulesTests.StatesAreMatchedByKey;
var
  mRules: IAtlasIssueWorkRules;
  mStates: TArray<TAtlasIssueStateKind>;
begin
  mRules := TAtlasIssueWorkRules.Create;
  mStates := mRules.MatchStates(TArray<string>.Create('#1', '#2'), TArray<string>.Create('#2'),
    TArray<TAtlasIssueStateKind>.Create(TAtlasIssueStateKind.Resolved));
  Assert.AreEqual<TAtlasIssueStateKind>(TAtlasIssueStateKind.Unknown, mStates[0]);
  Assert.AreEqual<TAtlasIssueStateKind>(TAtlasIssueStateKind.Resolved, mStates[1]);
  Assert.AreEqual('#2', string.Join(',', mRules.ResolvedKeys(TArray<string>.Create('#1', '#2'), mStates)));
  Assert.AreNotEqual<TAtlasIssueBranchStep>(mRules.BranchStep('feature/1', 'feature/1', True),
    mRules.BranchStep('feature/1', 'main', True), 'anderer Branch: nachfragen');
end;

{ TAtlasSavedRulesTests }

procedure TAtlasSavedRulesTests.PlacesInTextAndGroup;
var
  mRules: IAtlasSavedRules;
begin
  mRules := TAtlasSavedRules.Create;
  Assert.AreEqual(-1, mRules.DeclarationLine('', 'TKunde', 'Laden'));
  Assert.AreEqual(0, Integer(Length(mRules.GroupProjects('C:\Src\App.groupproj', ''))));
end;

procedure TAtlasSavedRulesTests.SavedListAddsTheFavorites;
var
  mList: IAtlasSavedList;
  mFavorite: TAtlasFavorite;
  mItems: TAtlasSavedItems;
begin
  mFavorite := Default(TAtlasFavorite);
  mFavorite.TypeName := 'TDataSet';
  mFavorite.Member := 'Open';
  mList := TAtlasSavedList.Create(
    function: TArray<TAtlasFavorite>
    begin
      Result := TArray<TAtlasFavorite>.Create(mFavorite);
    end);
  mItems := mList.Collect(nil);
  Assert.AreEqual(1, Integer(Length(mItems)));
  Assert.AreEqual<TAtlasSavedKind>(TAtlasSavedKind.Favorite, mItems[0].Kind);
  Assert.AreEqual('TDataSet.Open', mItems[0].Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasContinueStepRulesTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueWorkRulesTests);
  TDUnitX.RegisterTestFixture(TAtlasSavedRulesTests);

end.
