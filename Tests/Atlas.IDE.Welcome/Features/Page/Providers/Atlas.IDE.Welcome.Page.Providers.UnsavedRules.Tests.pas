unit Atlas.IDE.Welcome.Page.Providers.UnsavedRules.Tests;

// Regeln des Bereichs „Nicht gesichert“ über den Vertrag.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasUnsavedRulesTests = class
  public
    [Test]
    procedure StateSurvivesTheProjectSummary;
    [Test]
    procedure OnlyChangesBelowTheFolderCount;
    [Test]
    procedure TimesDecideAboutTheQuery;
    [Test]
    procedure MissingOutcomeCountsAsFailed;
  end;

implementation

uses
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Unsaved,
  Atlas.IDE.Welcome.Page.Providers.UnsavedRules;

const
  /// <summary>Fester Zeitpunkt für alle Fälle.</summary>
  cNow = 46000.5;

{ TAtlasUnsavedRulesTests }

procedure TAtlasUnsavedRulesTests.StateSurvivesTheProjectSummary;
var
  mRules: IAtlasUnsavedRules;
  mSummary: TAtlasProjectSummary;
  mState, mRead: TAtlasUnsavedState;
begin
  mRules := TAtlasUnsavedRules.Create;
  mSummary := Default(TAtlasProjectSummary);
  mState := Default(TAtlasUnsavedState);
  Assert.IsFalse(mRules.Read(mSummary, mRead), 'noch nichts gespeichert');
  mState.Branch := 'feature/1';
  mRules.Ignore(mState, TAtlasUnsavedKind.Changes, cNow + 1);
  mRules.Write(mSummary, mState);
  Assert.IsTrue(mRules.Read(mSummary, mRead));
  Assert.AreEqual('feature/1', mRead.Branch);
  Assert.AreEqual('feature/1', mRules.Merge(mRead, mState, cNow).Branch);
  Assert.IsTrue(mRules.View(nil, cNow, Default(TAtlasUnsavedOptions)).Clean, 'ohne Projekte');
  Assert.IsTrue(mRules.Tomorrow(cNow) > cNow);
end;

procedure TAtlasUnsavedRulesTests.OnlyChangesBelowTheFolderCount;
var
  mRules: IAtlasUnsavedRules;
  mChanges: TArray<TAtlasVcsChange>;
begin
  mRules := TAtlasUnsavedRules.Create;
  SetLength(mChanges, 2);
  mChanges[0].Path := 'Src/A.pas';
  mChanges[1].Path := 'Docs/B.md';
  mChanges := mRules.ChangesBelow(mChanges, 'Src');
  Assert.AreEqual(1, Integer(Length(mChanges)));
  Assert.AreEqual('Src/A.pas', mChanges[0].Path);
  mChanges := nil;
end;

procedure TAtlasUnsavedRulesTests.TimesDecideAboutTheQuery;
var
  mRules: IAtlasUnsavedRules;
begin
  mRules := TAtlasUnsavedRules.Create;
  Assert.IsTrue(mRules.Due(True, True, 100000, 100001));
  Assert.IsFalse(mRules.Due(False, True, 100000, 100001));
  Assert.IsTrue(mRules.Running(True, 1000, 2000));
  Assert.IsFalse(mRules.Running(False, 1000, 2000));
  Assert.IsFalse(mRules.TimedOut(1000, 1001));
  Assert.IsTrue(mRules.Reorder(True, True, True, True));
  Assert.IsFalse(mRules.Reorder(False, True, True, True));
end;

procedure TAtlasUnsavedRulesTests.MissingOutcomeCountsAsFailed;
var
  mRules: IAtlasUnsavedRules;
  mPlans: TArray<TAtlasUnsavedPush>;
  mItem: TAtlasUnsavedItem;
  mState: TAtlasUnsavedState;
begin
  mRules := TAtlasUnsavedRules.Create;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mRules.OutcomeAt(nil, 0));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    mRules.OutcomeAt(TArray<TAtlasVcsOutcome>.Create(TAtlasVcsOutcome.Ok), 0));
  Assert.AreEqual<TAtlasUnsavedChangeText>(TAtlasUnsavedChangeText.Conflicted,
    mRules.ChangeText(TAtlasVcsChangeKind.Conflicted));
  mItem := Default(TAtlasUnsavedItem);
  Assert.AreNotEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mRules.PushPlans(nil, mItem, mPlans));
  Assert.IsFalse(mRules.Probe(nil, Default(TAtlasUnsavedQuery), mState));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnsavedRulesTests);

end.
