unit Atlas.IDE.BuildPipeline.Pipeline.Providers.BuildEventRules.Tests;

// Tests der Abfrage der Optionen von release-build-events beim Server (#4320): gelesene Optionen, Vorgabe ohne Antwort
// und keine Frage ohne Build-Ereignis.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasBuildEventRulesTests = class
  public
    /// <summary>ignore, cases und configurations kommen aus der Antwort; eine leere Liste gilt als gesetzt.</summary>
    [Test]
    procedure OptionsComeFromTheServer;
    /// <summary>Ohne Sitzung, bei einem Fehler und mit einem älteren Server ohne den Befehl gilt die Vorgabe.</summary>
    [Test]
    procedure WithoutAnswerTheDefaultApplies;
    /// <summary>Ein Projekt ohne Build-Ereignis fragt den Server nicht.</summary>
    [Test]
    procedure WithoutEventsNothingIsAsked;
  end;

implementation

uses
  Atlas.Tests.LspSessionFake,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.BuildEventRules;

/// <summary>Optionen zur Antwort AReply des Servers ('' = keine Sitzung) für ein Projekt, dessen
/// Vergleichskonfiguration den Befehl AOther hat; ASent ist die gestellte Anfrage.</summary>
function RuleOf(const AReply, AOther: string; out ASent: string): TAtlasBuildEventRule;
var
  mFake: TAtlasLspSessionFake;
  mRules: IAtlasBuildEventRules;
  mEvents: TArray<TAtlasReleaseBuildEvent>;
begin
  mEvents := TArray<TAtlasReleaseBuildEvent>.Create(TAtlasReleaseBuildEvent.New('PreBuildEvent', ' ', ''),
    TAtlasReleaseBuildEvent.New('PostBuildEvent', '', AOther));
  ASent := '';
  if AReply = '' then
  begin
    mRules := TAtlasBuildEventRules.Create(TAtlasLspSessionFake.Running(nil));
    Exit(mRules.RuleOf('K.dproj', mEvents));
  end;
  mFake := TAtlasLspSessionFake.Create(AReply);
  try
    mRules := TAtlasBuildEventRules.Create(TAtlasLspSessionFake.Running(mFake.Session));
    Result := mRules.RuleOf('K.dproj', mEvents);
    ASent := mFake.Sent;
  finally
    mFake.Free;
  end;
end;

/// <summary>Ist ARule die Vorgabe ohne Optionen?</summary>
function IsDefault(const ARule: TAtlasBuildEventRule): Boolean;
begin
  Result := (Length(ARule.Ignore) = 0) and not ARule.HasCases and not ARule.HasConfigurations;
end;

{ TAtlasBuildEventRulesTests }

procedure TAtlasBuildEventRulesTests.OptionsComeFromTheServer;
var
  mRule: TAtlasBuildEventRule;
  mSent: string;
begin
  mRule := RuleOf('"result":{"options":{"severity":"error","ignore":["Debug|*|PostBuildEvent"],"cases":[],' +
    '"configurations":["Debug","Store"]}}', 'echo', mSent);
  Assert.AreEqual(1, Integer(Length(mRule.Ignore)));
  Assert.AreEqual('Debug|*|PostBuildEvent', mRule.Ignore[0]);
  Assert.IsTrue(mRule.HasCases);
  Assert.AreEqual(0, Integer(Length(mRule.Cases)));
  Assert.IsTrue(mRule.HasConfigurations);
  Assert.AreEqual(2, Integer(Length(mRule.Configurations)));
  Assert.Contains(mSent, TAtlasBuildEventRules.cCommand);
  Assert.Contains(mSent, '"project":"K.dproj"');
  Assert.Contains(mSent, '"rule":"release-build-events"');
end;

procedure TAtlasBuildEventRulesTests.WithoutAnswerTheDefaultApplies;
var
  mSent: string;
begin
  Assert.IsTrue(IsDefault(RuleOf('', 'echo', mSent)), 'ohne Sitzung');
  Assert.IsTrue(IsDefault(RuleOf('"error":{"code":-32601,"message":"unbekannt"}', 'echo', mSent)), 'älterer Server');
  Assert.IsTrue(IsDefault(RuleOf('"result":{"options":{}}', 'echo', mSent)), 'ohne Optionen');
  Assert.IsTrue(IsDefault(RuleOf('"result":{"options":{"cases":"absolute-path","ignore":1}}', 'echo', mSent)),
    'falscher Typ');
end;

procedure TAtlasBuildEventRulesTests.WithoutEventsNothingIsAsked;
var
  mSent: string;
begin
  Assert.IsTrue(IsDefault(RuleOf('"result":{"options":{"ignore":["*"]}}', '  ', mSent)));
  Assert.AreEqual('', mSent);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildEventRulesTests);

end.
