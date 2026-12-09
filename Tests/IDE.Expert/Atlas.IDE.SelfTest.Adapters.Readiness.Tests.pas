unit Atlas.IDE.SelfTest.Adapters.Readiness.Tests;

// Tests für „Ist Atlas bereit?“ im Selbsttest (#3638): bereit nur bei laufendem Server ohne Indizierung; jeder
// andere Stand nennt seinen Grund (Texte der Sprache der Oberfläche).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestReadinessTests = class
  public
    /// <summary>Läuft der Server und indexiert nicht, ist Atlas bereit und es gibt keinen Grund.</summary>
    [Test]
    procedure RunningWithoutIndexingIsReady;
    /// <summary>Indexiert der Server, nennt der Grund den Fortschritt, ohne Wert nur das Indexieren.</summary>
    [Test]
    procedure IndexingNamesProgress;
    /// <summary>Nicht gestartet, startet, beendet: nicht bereit, jeweils mit eigenem Grund.</summary>
    [Test]
    procedure StoppedStatesAreNotReady;
    /// <summary>Ein ausgefallener Server nennt den Grund des Ausfalls.</summary>
    [Test]
    procedure FailedNamesError;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Status.Lines,
  Atlas.IDE.SelfTest.Adapters.Texts,
  Atlas.IDE.SelfTest.Adapters.Readiness;

/// <summary>Stand des Servers in der Phase APhase.</summary>
function State(APhase: TAtlasServerPhase): TAtlasSelfTestServerState;
begin
  Result := Default(TAtlasSelfTestServerState);
  Result.Phase := APhase;
  Result.Percent := -1;
end;

procedure TAtlasSelfTestReadinessTests.RunningWithoutIndexingIsReady;
var
  mReason: string;
begin
  Assert.IsTrue(TAtlasSelfTestReadiness.Check(State(TAtlasServerPhase.Running), mReason));
  Assert.AreEqual('', mReason);
end;

procedure TAtlasSelfTestReadinessTests.IndexingNamesProgress;
var
  mState: TAtlasSelfTestServerState;
  mReason: string;
begin
  mState := State(TAtlasServerPhase.Running);
  mState.Indexing := True;
  mState.Percent := 62;
  Assert.IsFalse(TAtlasSelfTestReadiness.Check(mState, mReason));
  Assert.AreEqual(TAtlasSelfTestAdapterTexts.Fmt(TAtlasSelfTestAdapterTextId.ServerIndexing, [62]), mReason);
  mState.Percent := -1;
  Assert.IsFalse(TAtlasSelfTestReadiness.Check(mState, mReason));
  Assert.AreEqual(TAtlasSelfTestAdapterTexts.Text(TAtlasSelfTestAdapterTextId.ServerIndexingUnknown), mReason);
end;

procedure TAtlasSelfTestReadinessTests.StoppedStatesAreNotReady;
var
  mReason: string;
begin
  Assert.IsFalse(TAtlasSelfTestReadiness.Check(State(TAtlasServerPhase.NotStarted), mReason));
  Assert.AreEqual(TAtlasSelfTestAdapterTexts.Text(TAtlasSelfTestAdapterTextId.ServerNotStarted), mReason);
  Assert.IsFalse(TAtlasSelfTestReadiness.Check(State(TAtlasServerPhase.Starting), mReason));
  Assert.AreEqual(TAtlasSelfTestAdapterTexts.Text(TAtlasSelfTestAdapterTextId.ServerStarting), mReason);
  Assert.IsFalse(TAtlasSelfTestReadiness.Check(State(TAtlasServerPhase.Stopped), mReason));
  Assert.AreEqual(TAtlasSelfTestAdapterTexts.Text(TAtlasSelfTestAdapterTextId.ServerStopped), mReason);
end;

procedure TAtlasSelfTestReadinessTests.FailedNamesError;
var
  mState: TAtlasSelfTestServerState;
  mReason: string;
begin
  mState := State(TAtlasServerPhase.Failed);
  mState.Error := 'Stapelüberlauf';
  Assert.IsFalse(TAtlasSelfTestReadiness.Check(mState, mReason));
  Assert.IsTrue(mReason.Contains('Stapelüberlauf'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelfTestReadinessTests);

end.
