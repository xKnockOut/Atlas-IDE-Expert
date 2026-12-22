unit Atlas.IDE.Build.RuleGaps.Adapters.Listener.Tests;

// Hörer auf bewertete Bauten (#3933): reicht die Meldungen weiter, nicht aber die der Prüfung im Hintergrund.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.RuleGaps.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuleGapListenerTests = class
  private
    FCalls: Integer;
    FCount: Integer;
    /// <summary>Meldet einen Bau mit einer Meldung an einen Hörer mit der Senke ASink.</summary>
    procedure Evaluate(const ASink: TAtlasRuleGapSink; ABackground: Boolean);
    function CountingSink: TAtlasRuleGapSink;
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure PassesMessagesOfABuild;
    [Test]
    procedure IgnoresTheBackgroundCheck;
    [Test]
    procedure WithoutSinkItDoesNothing;
  end;

implementation

uses
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.RuleGaps.Adapters.Listener;

{ TAtlasRuleGapListenerTests }

procedure TAtlasRuleGapListenerTests.Setup;
begin
  FCalls := 0;
  FCount := 0;
end;

procedure TAtlasRuleGapListenerTests.Evaluate(const ASink: TAtlasRuleGapSink; ABackground: Boolean);
var
  mListener: IAtlasBuildVerdictListener;
  mProject: TAtlasCompileProject;
begin
  mListener := TAtlasRuleGapBuildListener.Create(ASink);
  mProject := Default(TAtlasCompileProject);
  mProject.Background := ABackground;
  mListener.BuildEvaluated([Default(TAtlasCompilerMessage)], mProject, Default(TAtlasBuildVerdict));
end;

function TAtlasRuleGapListenerTests.CountingSink: TAtlasRuleGapSink;
begin
  Result :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>)
    begin
      Inc(FCalls);
      FCount := Length(AMessages);
    end;
end;

procedure TAtlasRuleGapListenerTests.PassesMessagesOfABuild;
begin
  Evaluate(CountingSink(), False);
  Assert.AreEqual(1, FCalls);
  Assert.AreEqual(1, FCount);
end;

procedure TAtlasRuleGapListenerTests.IgnoresTheBackgroundCheck;
begin
  Evaluate(CountingSink(), True);
  Assert.AreEqual(0, FCalls);
end;

procedure TAtlasRuleGapListenerTests.WithoutSinkItDoesNothing;
var
  mSink: TAtlasRuleGapSink;
begin
  mSink := nil;
  Evaluate(mSink, False);
  Assert.AreEqual(0, FCalls);
end;

end.
