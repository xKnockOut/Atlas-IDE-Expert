unit Atlas.IDE.Rules.RulePreview.Providers.Previews.Tests;

// Tests der Probeläufe einer Regel hinter dem Vertrag (#2602, #2609).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRulePreviewsTests = class
  public
    [Test]
    procedure NewRunBelongsToTheRuleAndWaits;
    [Test]
    procedure ReviewShowsTheRunAndEnables;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Rules.RulePreview.Contract,
  Atlas.IDE.Rules.RulePreview.Providers.Previews;

{ TAtlasRulePreviewsTests }

procedure TAtlasRulePreviewsTests.NewRunBelongsToTheRuleAndWaits;
var
  mPreviews: IAtlasRulePreviews;
  mRun: IAtlasRulePreviewRun;
begin
  mPreviews := TAtlasRulePreviews.Create;
  mRun := mPreviews.NewRun('no-with', '', '"error"', nil, nil);
  Assert.AreEqual('no-with', mRun.Rule);
  Assert.IsTrue(mRun.Outcome.State = TAtlasRulePreviewState.Waiting, 'nicht gestartet');
  mRun.Start;
  Assert.IsTrue(mRun.Outcome.State = TAtlasRulePreviewState.NoProject, 'ohne Projekt');
end;

procedure TAtlasRulePreviewsTests.ReviewShowsTheRunAndEnables;
var
  mPreviews: IAtlasRulePreviews;
  mServices: TAtlasRulePreviewServices;
  mShown: string;
  mEnabled: Boolean;
begin
  mShown := '';
  mEnabled := False;
  mServices := Default(TAtlasRulePreviewServices);
  mServices.Show :=
    function(const ARun: IAtlasRulePreviewRun): TAtlasRulePreviewChoice
    begin
      mShown := ARun.Rule;
      Result := TAtlasRulePreviewChoice.Enable;
    end;
  mPreviews := TAtlasRulePreviews.Create;
  mPreviews.Review(mServices, 'no-with', '"error"',
    procedure
    begin
      mEnabled := True;
    end);
  Assert.AreEqual('no-with', mShown);
  Assert.IsTrue(mEnabled);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRulePreviewsTests);

end.
