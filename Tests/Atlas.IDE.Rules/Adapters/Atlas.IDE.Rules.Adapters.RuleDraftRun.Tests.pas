unit Atlas.IDE.Rules.Adapters.RuleDraftRun.Tests;

// Tests für die Verbindung von „Regel daraus …“ (#2609) mit dem Probelauf der Regel-Vorschau (#2602): Stand,
// Treffer des Entwurfs (mit der Einstellung der Vorschau), Stellen, Hörer, Start, Abbruch und Sprung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRuleDraftRunTests = class
  public
    [Test]
    procedure HitsAreTheFindingsWithTheDraft;
    [Test]
    procedure HitsKeepBaselineAndProgress;
    [Test]
    procedure EveryStateIsMapped;
    [Test]
    procedure SamplesAreCopied;
    [Test]
    procedure OutcomeFollowsTheRun;
    [Test]
    procedure StartAndCancelReachTheRun;
    [Test]
    procedure OpenPassesTheSampleOn;
    [Test]
    procedure ListenerHearsTheRun;
    [Test]
    procedure RemovingTheListenerReleasesTheRun;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Rules.RuleFromExample.Contract,
  Atlas.IDE.Rules.RulePreview.Contract,
  Atlas.IDE.Rules.Adapters.RuleDraftRun;

type
  /// <summary>Probelauf der Vorschau, der festhält, was die Verbindung mit ihm tut.</summary>
  TFakeRun = class(TInterfacedObject, IAtlasRulePreviewRun)
  private
    FOnChanged: TProc;
    function GetRule: string;
    function GetOutcome: TAtlasRulePreviewResult;
    function GetOnChanged: TProc;
    procedure SetOnChanged(const AValue: TProc);
  public
    Current: TAtlasRulePreviewResult;
    Started: Integer;
    Cancelled: Integer;
    Opened: TAtlasRulePreviewSample;
    procedure Start;
    procedure Cancel;
    procedure Open(const ASample: TAtlasRulePreviewSample);
    procedure Fire;
    function Listening: Boolean;
  end;

function TFakeRun.GetRule: string;
begin
  Result := 'forbidden-symbol';
end;

function TFakeRun.GetOutcome: TAtlasRulePreviewResult;
begin
  Result := Current;
end;

function TFakeRun.GetOnChanged: TProc;
begin
  Result := FOnChanged;
end;

procedure TFakeRun.SetOnChanged(const AValue: TProc);
begin
  FOnChanged := AValue;
end;

procedure TFakeRun.Start;
begin
  Inc(Started);
end;

procedure TFakeRun.Cancel;
begin
  Inc(Cancelled);
end;

procedure TFakeRun.Open(const ASample: TAtlasRulePreviewSample);
begin
  Opened := ASample;
end;

procedure TFakeRun.Fire;
begin
  TAtlasCalls.Call(FOnChanged);
end;

function TFakeRun.Listening: Boolean;
begin
  Result := Assigned(FOnChanged);
end;

function Preview(AState: TAtlasRulePreviewState): TAtlasRulePreviewResult;
begin
  Result := Default(TAtlasRulePreviewResult);
  Result.State := AState;
  Result.Total := 40;
  Result.Checked := 30;
  Result.Before.Findings := 5;
  Result.Before.Files := 2;
  Result.After.Findings := 3;
  Result.After.Files := 1;
  Result.InBaseline := 1;
end;

procedure TAtlasRuleDraftRunTests.HitsAreTheFindingsWithTheDraft;
var
  mHits: TAtlasRuleDraftHits;
begin
  mHits := TAtlasRuleDraftRun.Hits(Preview(TAtlasRulePreviewState.Done));
  Assert.AreEqual(3, mHits.Findings, 'Die Treffer des Entwurfs sind die „danach“ der Vorschau, nicht die bisherigen');
  Assert.AreEqual(1, mHits.Files);
end;

procedure TAtlasRuleDraftRunTests.HitsKeepBaselineAndProgress;
var
  mHits: TAtlasRuleDraftHits;
  mPreview: TAtlasRulePreviewResult;
begin
  mPreview := Preview(TAtlasRulePreviewState.Failed);
  mPreview.Error := 'keine Antwort';
  mHits := TAtlasRuleDraftRun.Hits(mPreview);
  Assert.AreEqual(40, mHits.Total);
  Assert.AreEqual(30, mHits.Checked);
  Assert.AreEqual(1, mHits.InBaseline);
  Assert.AreEqual('keine Antwort', mHits.Error);
end;

procedure TAtlasRuleDraftRunTests.EveryStateIsMapped;
begin
  Assert.IsTrue(TAtlasRuleDraftRun.Hits(Preview(TAtlasRulePreviewState.Waiting)).State = TAtlasRuleDraftState.Waiting);
  Assert.IsTrue(TAtlasRuleDraftRun.Hits(Preview(TAtlasRulePreviewState.Running)).State = TAtlasRuleDraftState.Running);
  Assert.IsTrue(TAtlasRuleDraftRun.Hits(Preview(TAtlasRulePreviewState.Done)).State = TAtlasRuleDraftState.Done);
  Assert.IsTrue(TAtlasRuleDraftRun.Hits(Preview(TAtlasRulePreviewState.Cancelled)).State =
    TAtlasRuleDraftState.Cancelled);
  Assert.IsTrue(TAtlasRuleDraftRun.Hits(Preview(TAtlasRulePreviewState.Failed)).State = TAtlasRuleDraftState.Failed);
  Assert.IsTrue(TAtlasRuleDraftRun.Hits(Preview(TAtlasRulePreviewState.NoProject)).State =
    TAtlasRuleDraftState.NoProject);
end;

procedure TAtlasRuleDraftRunTests.SamplesAreCopied;
var
  mPreview: TAtlasRulePreviewResult;
  mHits: TAtlasRuleDraftHits;
begin
  mPreview := Preview(TAtlasRulePreviewState.Done);
  SetLength(mPreview.Samples, 2);
  mPreview.Samples[0].FileName := 'A.pas';
  mPreview.Samples[0].Line := 3;
  mPreview.Samples[0].Character := 7;
  mPreview.Samples[0].Message := 'erste';
  mPreview.Samples[1].FileName := 'B.pas';
  mHits := TAtlasRuleDraftRun.Hits(mPreview);
  Assert.AreEqual(2, Integer(Length(mHits.Samples)));
  Assert.AreEqual('A.pas', mHits.Samples[0].FileName);
  Assert.AreEqual(3, mHits.Samples[0].Line);
  Assert.AreEqual(7, mHits.Samples[0].Character);
  Assert.AreEqual('erste', mHits.Samples[0].Message);
  Assert.AreEqual('B.pas', mHits.Samples[1].FileName);
end;

procedure TAtlasRuleDraftRunTests.OutcomeFollowsTheRun;
var
  mFake: TFakeRun;
  mRun: IAtlasRuleDraftRun;
begin
  mFake := TFakeRun.Create;
  mRun := TAtlasRuleDraftRun.Create(mFake);
  mFake.Current := Preview(TAtlasRulePreviewState.Running);
  Assert.IsTrue(mRun.Outcome.State = TAtlasRuleDraftState.Running);
  mFake.Current := Preview(TAtlasRulePreviewState.Done);
  Assert.IsTrue(mRun.Outcome.State = TAtlasRuleDraftState.Done);
  Assert.AreEqual(3, mRun.Outcome.Findings);
end;

procedure TAtlasRuleDraftRunTests.StartAndCancelReachTheRun;
var
  mFake: TFakeRun;
  mRun: IAtlasRuleDraftRun;
begin
  mFake := TFakeRun.Create;
  mRun := TAtlasRuleDraftRun.Create(mFake);
  mRun.Start;
  mRun.Cancel;
  Assert.AreEqual(1, mFake.Started);
  Assert.AreEqual(1, mFake.Cancelled);
end;

procedure TAtlasRuleDraftRunTests.OpenPassesTheSampleOn;
var
  mFake: TFakeRun;
  mRun: IAtlasRuleDraftRun;
  mSample: TAtlasRuleDraftSample;
begin
  mFake := TFakeRun.Create;
  mRun := TAtlasRuleDraftRun.Create(mFake);
  mSample := Default(TAtlasRuleDraftSample);
  mSample.FileName := 'C:\Demo\A.pas';
  mSample.Line := 11;
  mSample.Character := 4;
  mRun.Open(mSample);
  Assert.AreEqual('C:\Demo\A.pas', mFake.Opened.FileName);
  Assert.AreEqual(11, mFake.Opened.Line);
  Assert.AreEqual(4, mFake.Opened.Character);
end;

procedure TAtlasRuleDraftRunTests.ListenerHearsTheRun;
var
  mFake: TFakeRun;
  mRun: IAtlasRuleDraftRun;
  mHeard: Integer;
begin
  mFake := TFakeRun.Create;
  mRun := TAtlasRuleDraftRun.Create(mFake);
  mHeard := 0;
  mRun.OnChanged :=
    procedure
    begin
      Inc(mHeard);
    end;
  mFake.Fire;
  mFake.Fire;
  Assert.AreEqual(2, mHeard);
  Assert.IsTrue(Assigned(mRun.OnChanged));
end;

procedure TAtlasRuleDraftRunTests.RemovingTheListenerReleasesTheRun;
var
  mFake: TFakeRun;
  mRun: IAtlasRuleDraftRun;
  mHeard: Integer;
begin
  mFake := TFakeRun.Create;
  mRun := TAtlasRuleDraftRun.Create(mFake);
  mHeard := 0;
  mRun.OnChanged :=
    procedure
    begin
      Inc(mHeard);
    end;
  Assert.IsTrue(mFake.Listening);
  mRun.OnChanged := nil;
  Assert.IsFalse(mFake.Listening, 'Ohne Hörer hält der Lauf nichts mehr fest');
  mFake.Fire;
  Assert.AreEqual(0, mHeard);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRuleDraftRunTests);

end.
