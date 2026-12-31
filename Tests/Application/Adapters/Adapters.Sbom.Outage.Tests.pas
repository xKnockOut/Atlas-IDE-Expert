/// <summary>Tests der Hülle, die sich einen Ausfall von OSV.dev merkt.</summary>
unit Adapters.Sbom.Outage.Tests;

// Tests von Adapters.Sbom.Outage (#3616): Nach einem vergeblichen Versuch fragt eine Minute lang niemand mehr, der nicht
// länger warten darf; danach, nach einer Antwort und mit mehr Zeit wird wieder gefragt. Netz und Uhr sind gespielt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Sbom.Contract,
  Atlas.Tests.FakeOsv;

type
  /// <summary>Tests von TSbomOutageHttp.</summary>
  [TestFixture]
  TSbomOutageHttpTests = class
  private
    FInner: TRecordingHttp;
    FInnerHold: ISbomHttp;
    FHttp: ISbomHttp;
    /// <summary>Gespielte Uhr in Millisekunden.</summary>
    FTicks: UInt64;
    /// <summary>So oft wurde der eigentliche Zugriff verlangt.</summary>
    FCreated: Integer;
    /// <summary>Fragt mit ATimeoutMs; Grund in AError.</summary>
    function Ask(ATimeoutMs: Integer; out AError: string): TSbomHttpOutcome;
    /// <summary>True, wenn eine Anfrage mit ATimeoutMs den eigentlichen Zugriff erreicht.</summary>
    function Reaches(ATimeoutMs: Integer): Boolean;
  public
    /// <summary>Hülle um einen Zugriff, der antwortet.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt beide frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Ausfall geht jede Anfrage durch, mit Adresse, Rumpf, Zeitlimit und Antwort.</summary>
    [Test]
    procedure AnswersPassThrough;
    /// <summary>Der eigentliche Zugriff entsteht erst mit der ersten Anfrage.</summary>
    [Test]
    procedure InnerIsCreatedOnDemand;
    /// <summary>Nicht erreichbar: Eine Minute lang kommt derselbe Grund ohne Anfrage, danach wird wieder gefragt.
    /// </summary>
    [Test]
    procedure UnreachableIsRememberedForAMinute;
    /// <summary>Zeitlimit: Wer länger warten darf als der vergebliche Versuch, fragt selbst.</summary>
    [Test]
    procedure MoreTimeAsksAgainAfterATimeout;
    /// <summary>Ohne Netz hilft mehr Zeit nicht.</summary>
    [Test]
    procedure MoreTimeDoesNotHelpWithoutNetwork;
    /// <summary>Eine abgelehnte Anfrage ist kein Ausfall.</summary>
    [Test]
    procedure RejectionIsNoOutage;
    /// <summary>Eine Antwort beendet den Ausfall für alle.</summary>
    [Test]
    procedure AnswerEndsTheOutage;
  end;

implementation

uses
  System.SysUtils,
  Adapters.Sbom.Outage;

const
  cUrl = 'https://api.osv.dev/v1/query';
  cShortMs = 2000;
  cLongMs = 20000;

{ TSbomOutageHttpTests }

procedure TSbomOutageHttpTests.Setup;
begin
  FTicks := 1000;
  FCreated := 0;
  FInner := TRecordingHttp.Create;
  FInnerHold := FInner;
  FHttp := TSbomOutageHttp.Create(
    function: ISbomHttp
    begin
      Inc(FCreated);
      Result := FInnerHold;
    end,
    function: UInt64
    begin
      Result := FTicks;
    end);
end;

procedure TSbomOutageHttpTests.TearDown;
begin
  FHttp := nil;
  FInner := nil;
  FInnerHold := nil;
end;

function TSbomOutageHttpTests.Ask(ATimeoutMs: Integer; out AError: string): TSbomHttpOutcome;
var
  mResponse: string;
begin
  Result := FHttp.Post(cUrl, '{}', ATimeoutMs, mResponse, AError);
end;

function TSbomOutageHttpTests.Reaches(ATimeoutMs: Integer): Boolean;
var
  mBefore: Integer;
  mError: string;
begin
  mBefore := FInner.Bodies.Count;
  Ask(ATimeoutMs, mError);
  Result := FInner.Bodies.Count > mBefore;
end;

procedure TSbomOutageHttpTests.AnswersPassThrough;
var
  mResponse, mError: string;
begin
  FInner.Say('spring', '{"vulns":[]}');
  Assert.AreEqual(Ord(TSbomHttpOutcome.Answered), Ord(FHttp.Post(cUrl, '{"spring":1}', cShortMs, mResponse, mError)));
  Assert.AreEqual('{"vulns":[]}', mResponse);
  Assert.AreEqual('', mError);
  Assert.AreEqual(cUrl, FInner.Urls[0]);
  Assert.AreEqual('{"spring":1}', FInner.Bodies[0]);
  Assert.AreEqual(cShortMs, FInner.Timeouts[0]);
  Assert.IsTrue(Reaches(cShortMs));
end;

procedure TSbomOutageHttpTests.InnerIsCreatedOnDemand;
begin
  Assert.AreEqual(0, FCreated);
  Assert.IsTrue(Reaches(cShortMs));
  Assert.AreEqual(1, FCreated);
end;

procedure TSbomOutageHttpTests.UnreachableIsRememberedForAMinute;
var
  mError: string;
begin
  FInner.Failure := 'kein Netz';
  Assert.IsTrue(Reaches(cShortMs));
  FTicks := FTicks + TSbomOutageHttp.cRetryMs - 1;
  Assert.IsFalse(Reaches(cShortMs));
  Assert.AreEqual(Ord(TSbomHttpOutcome.Unreachable), Ord(Ask(cShortMs, mError)));
  Assert.AreEqual('kein Netz', mError);
  Inc(FTicks);
  Assert.IsTrue(Reaches(cShortMs), 'nach einer Minute');
end;

procedure TSbomOutageHttpTests.MoreTimeAsksAgainAfterATimeout;
begin
  FInner.Failure := 'Zeit';
  FInner.FailureOutcome := TSbomHttpOutcome.TimedOut;
  Assert.IsTrue(Reaches(cShortMs));
  Assert.IsFalse(Reaches(cShortMs), 'nicht länger als der vergebliche Versuch');
  Assert.IsTrue(Reaches(cLongMs));
  Assert.IsFalse(Reaches(cLongMs));
end;

procedure TSbomOutageHttpTests.MoreTimeDoesNotHelpWithoutNetwork;
begin
  FInner.Failure := 'kein Netz';
  Assert.IsTrue(Reaches(cShortMs));
  Assert.IsFalse(Reaches(cLongMs));
end;

procedure TSbomOutageHttpTests.RejectionIsNoOutage;
begin
  FInner.Failure := '400';
  FInner.FailureOutcome := TSbomHttpOutcome.Rejected;
  Assert.IsTrue(Reaches(cShortMs));
  Assert.IsTrue(Reaches(cShortMs));
end;

procedure TSbomOutageHttpTests.AnswerEndsTheOutage;
begin
  FInner.Failure := 'Zeit';
  FInner.FailureOutcome := TSbomHttpOutcome.TimedOut;
  Assert.IsTrue(Reaches(cShortMs));
  FInner.Failure := '';
  Assert.IsTrue(Reaches(cLongMs), 'mit mehr Zeit');
  Assert.IsTrue(Reaches(cShortMs), 'die Antwort beendet den Ausfall');
end;

initialization
  TDUnitX.RegisterTestFixture(TSbomOutageHttpTests);

end.
