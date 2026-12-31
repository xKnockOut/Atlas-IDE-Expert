unit Atlas.IDE.Rules.RulePreview.Internals.Review.Tests;

// Tests für den Ablauf von „Folgen prüfen“ im Regel-Editor (#2602): Dialog zeigen, je nach Wahl nur einschalten
// oder auch die Baseline der Regel anlegen, Meldung dazu.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRulePreviewReviewTests = class
  public
    [Test]
    procedure CancelDoesNothing;
    [Test]
    procedure EnableOnlyEnables;
    [Test]
    procedure EnableWithBaselineAsksBaselineOfTheRule;
    [Test]
    procedure BaselineAnswerIsReported;
    [Test]
    procedure BaselineWithoutAnswerIsReported;
    [Test]
    procedure BaselineWithoutServerIsReported;
    [Test]
    procedure WithoutProjectOnlyEnables;
    [Test]
    procedure DialogGetsTheRun;
    [Test]
    procedure RunEndsWithTheDialog;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.RulePreview.Internals.Texts,
  Atlas.IDE.Rules.RulePreview.Contract,
  Atlas.IDE.Rules.RulePreview.Internals.Run,
  Atlas.IDE.Rules.RulePreview.Internals.Review;

type
  /// <summary>Spielt Server, Dialog und Meldungsansicht und hält fest, was der Ablauf damit tut.</summary>
  TFake = class
  public
    Commands: TList<string>;
    Arguments: TList<string>;
    Pending: TList<TProc<string>>;
    Messages: TList<string>;
    Choice: TAtlasRulePreviewChoice;
    ProjectFile: string;
    Accepts: Boolean;
    ShownRule: string;
    ShownRun: IAtlasRulePreviewRun;
    Enabled: Integer;
    constructor Create;
    destructor Destroy; override;
    function Services: TAtlasRulePreviewServices;
    procedure Review;
  end;

constructor TFake.Create;
begin
  inherited Create;
  Commands := TList<string>.Create;
  Arguments := TList<string>.Create;
  Pending := TList<TProc<string>>.Create;
  Messages := TList<string>.Create;
  ProjectFile := 'C:\P\P.dproj';
  Accepts := True;
end;

destructor TFake.Destroy;
begin
  ShownRun := nil;
  Messages.Free;
  Pending.Free;
  Arguments.Free;
  Commands.Free;
  inherited Destroy;
end;

function TFake.Services: TAtlasRulePreviewServices;
var
  mFake: TFake;
begin
  mFake := Self;
  Result := Default(TAtlasRulePreviewServices);
  Result.Ask :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := mFake.Accepts;
      if Result then
      begin
        mFake.Commands.Add(ACommand);
        mFake.Arguments.Add(AArgumentsJson);
        mFake.Pending.Add(ADone);
      end;
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      mFake.Messages.Add(AText);
    end;
  Result.ProjectFile :=
    function: string
    begin
      Result := mFake.ProjectFile;
    end;
  Result.Show :=
    function(const ARun: IAtlasRulePreviewRun): TAtlasRulePreviewChoice
    begin
      mFake.ShownRun := ARun;
      mFake.ShownRule := ARun.Rule;
      Result := mFake.Choice;
    end;
end;

procedure TFake.Review;
begin
  TAtlasRulePreviewReview.Execute(Services, 'metric-method-length', '{"severity":"warning","max":30}',
    procedure
    begin
      Inc(Enabled);
    end);
end;

procedure TAtlasRulePreviewReviewTests.CancelDoesNothing;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Choice := TAtlasRulePreviewChoice.Cancel;
    mFake.Review;
    Assert.AreEqual(0, mFake.Enabled);
    Assert.AreEqual(0, Integer(mFake.Commands.Count));
    Assert.AreEqual(0, Integer(mFake.Messages.Count));
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRulePreviewReviewTests.EnableOnlyEnables;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Choice := TAtlasRulePreviewChoice.Enable;
    mFake.Review;
    Assert.AreEqual(1, mFake.Enabled);
    Assert.AreEqual(0, Integer(mFake.Commands.Count), 'keine Baseline');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRulePreviewReviewTests.EnableWithBaselineAsksBaselineOfTheRule;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Choice := TAtlasRulePreviewChoice.EnableWithBaseline;
    mFake.Review;
    Assert.AreEqual(1, mFake.Enabled);
    Assert.AreEqual(1, Integer(mFake.Commands.Count));
    Assert.AreEqual(TAtlasRulePreviewRun.cBaselineCommand, mFake.Commands[0]);
    Assert.AreEqual(TAtlasRulePreviewRun.BaselineArgumentsJson('metric-method-length', 'C:\P\P.dproj',
      '{"severity":"warning","max":30}'), mFake.Arguments[0]);
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRulePreviewReviewTests.BaselineAnswerIsReported;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Choice := TAtlasRulePreviewChoice.EnableWithBaseline;
    mFake.Review;
    mFake.Pending[0]('{"format": 2, "file": "atlas-baseline.json", "rule": "metric-method-length", "skipped": 0, ' +
      '"total": 12, "files": 3, "added": 4, "removed": 0, "unchanged": 3}');
    Assert.AreEqual(1, Integer(mFake.Messages.Count));
    Assert.AreEqual(TAtlasRulesPreviewStrings.Fmt(TAtlasRulesPreviewTextId.BaselineDone,
      ['metric-method-length', 7, 12]), mFake.Messages[0]);
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRulePreviewReviewTests.BaselineWithoutAnswerIsReported;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Choice := TAtlasRulePreviewChoice.EnableWithBaseline;
    mFake.Review;
    mFake.Pending[0]('');
    Assert.AreEqual(1, Integer(mFake.Messages.Count));
    Assert.AreEqual(TAtlasRulesPreviewStrings.Fmt(TAtlasRulesPreviewTextId.BaselineFailed,
      ['metric-method-length', TAtlasStrings.Text(TAtlasTextId.ProblemsNoServer)]), mFake.Messages[0]);
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRulePreviewReviewTests.BaselineWithoutServerIsReported;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Choice := TAtlasRulePreviewChoice.EnableWithBaseline;
    mFake.Accepts := False;
    mFake.Review;
    Assert.AreEqual(1, mFake.Enabled, 'die Regel ist trotzdem eingeschaltet');
    Assert.AreEqual(1, Integer(mFake.Messages.Count));
    Assert.AreEqual(TAtlasRulesPreviewStrings.Fmt(TAtlasRulesPreviewTextId.BaselineFailed,
      ['metric-method-length', TAtlasStrings.Text(TAtlasTextId.ProblemsNoServer)]), mFake.Messages[0]);
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRulePreviewReviewTests.WithoutProjectOnlyEnables;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.ProjectFile := '';
    mFake.Choice := TAtlasRulePreviewChoice.EnableWithBaseline;
    mFake.Review;
    Assert.AreEqual(1, mFake.Enabled);
    Assert.AreEqual(0, Integer(mFake.Commands.Count), 'ohne Projekt gibt es keine Baseline');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRulePreviewReviewTests.DialogGetsTheRun;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Choice := TAtlasRulePreviewChoice.Cancel;
    mFake.Review;
    Assert.AreEqual('metric-method-length', mFake.ShownRule);
    Assert.AreEqual(0, Integer(mFake.Commands.Count), 'der Dialog startet den Lauf selbst, hier gab es keinen');
  finally
    mFake.Free;
  end;
end;

procedure TAtlasRulePreviewReviewTests.RunEndsWithTheDialog;
var
  mFake: TFake;
begin
  mFake := TFake.Create;
  try
    mFake.Choice := TAtlasRulePreviewChoice.Cancel;
    mFake.Review;
    // Der Dialog hat den Lauf nie gestartet; er ist trotzdem beendet, eine späte Antwort ändert nichts.
    Assert.AreEqual(Ord(TAtlasRulePreviewState.Cancelled), Ord(mFake.ShownRun.Outcome.State));
  finally
    mFake.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRulePreviewReviewTests);

end.
