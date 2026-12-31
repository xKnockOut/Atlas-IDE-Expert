unit Atlas.IDE.Tracker.Issues.Internals.CommitPulls.Tests;

// Pull Requests zu einem Commit für den Hover (#2588) mit nachgestelltem Netz und Hintergrund: eine Abfrage je
// Commit, Meldung nur bei Neuem, stille Fehler, nichts ohne GitHub.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Internals.CommitPulls;

type
  /// <summary>Antwort einer Abfrage.</summary>
  TAtlasFakeCommitPullAnswer = reference to function(out APulls: TArray<TAtlasCommitPull>;
    out AError: TAtlasCiFetchError): Boolean;

  /// <summary>Anbieter mit einer Antwort aus dem Test.</summary>
  TFakeCommitPulls = class(TInterfacedObject, IAtlasTrackerCommitPulls)
  private
    FAnswer: TAtlasFakeCommitPullAnswer;
  public
    /// <summary>AAnswer: Antwort jeder Abfrage.</summary>
    constructor Create(const AAnswer: TAtlasFakeCommitPullAnswer);
    /// <inheritdoc/>
    function CommitPulls(const ACall: TAtlasTrackerCall; const ACommit: string;
      out APulls: TArray<TAtlasCommitPull>; out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Tests des Ablaufs; der Hintergrund läuft erst mit Finish.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeCommitPullsTests = class
  private
    FPulls: IAtlasCommitPulls;
    FAnswer: TArray<TAtlasCommitPull>;
    FError: TAtlasCiFetchError;
    FRaise: Boolean;
    FRefuse: Boolean;
    FConnected: Integer;
    FWithProvider: Boolean;
    FWithTransport: Boolean;
    FFetched: Integer;
    /// <summary>Ausnahmen, die der Hintergrund gefangen hat.</summary>
    FFailures: Integer;
    FChanged: Integer;
    FOrigins: Integer;
    FNow: TDateTime;
    FWork: TProc;
    FDone: TProc;
    /// <summary>Hintergrund merken statt starten.</summary>
    function Start(const AWork, ADone: TProc): Boolean;
    /// <summary>Anbieter und Zugang nach FWithProvider und FWithTransport.</summary>
    function Connect: TAtlasCommitPullSource;
    /// <summary>Antwort des Anbieters: FAnswer, FError oder eine Ausnahme.</summary>
    function Answer(out APulls: TArray<TAtlasCommitPull>; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Gemerkten Hintergrund ausführen und melden.</summary>
    procedure Finish;
    /// <summary>Hover zu ACommit im Tracker ATracker mit der Nachricht AMessage.</summary>
    function Hover(const ATracker: TAtlasTrackerTarget; const ACommit, AMessage: string): TAtlasCommitPullView;
    /// <summary>Antwort: Pull Request #418, der #412 schließt.</summary>
    procedure AnswerPull;
  public
    /// <summary>Frischer Ablauf ohne Ordner.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles Gefangene lösen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Erst die Kennungen der Nachricht, nach der einen Abfrage der Pull Request.</summary>
    [Test]
    procedure AsksOnceAndReports;
    /// <summary>Während die Abfrage läuft, startet keine zweite.</summary>
    [Test]
    procedure RunningQueryIsShared;
    /// <summary>Kein Pull Request: der Hover bleibt, wie er ist.</summary>
    [Test]
    procedure NoPullIsNoNews;
    /// <summary>Fehler: keine Meldung, vorerst keine neue Abfrage.</summary>
    [Test]
    procedure FailureStaysSilent;
    /// <summary>Ausnahme in der Abfrage zählt als Fehler des Netzes.</summary>
    [Test]
    procedure ExceptionIsNetworkFailure;
    /// <summary>Anbieter und Zugang holt der Hauptthread, je Abfrage einmal; der Hintergrund fragt nur noch.</summary>
    [Test]
    procedure ConnectsBeforeBackground;
    /// <summary>Ohne Anbieter oder ohne Token fragt niemand; das Repository ruht.</summary>
    [Test]
    [TestCase('Anbieter', 'False,True')]
    [TestCase('Token', 'True,False')]
    procedure MissingSourceIsSilent(AProvider, ATransport: Boolean);
    /// <summary>YouTrack ohne GitHub-Verbindung: keine Abfrage.</summary>
    [Test]
    procedure WithoutGitHubNothingIsAsked;
    /// <summary>Kein Git-Hash (SVN): keine Abfrage.</summary>
    [Test]
    procedure SubversionRevisionIsNotAsked;
    /// <summary>Startet der Hintergrund nicht, fragt der nächste Hover wieder.</summary>
    [Test]
    procedure RefusedRunIsRetried;
    /// <summary>origin wird nicht bei jedem Hover gelesen.</summary>
    [Test]
    procedure OriginIsKeptAMinute;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.CodeLinks,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  cSha = '8d10d40464e2ad3f1e0e3d6a5f5c1e8a7b9c0d11';
  cOther = '66dfddce00112233445566778899aabbccddeeff';
  cSecond = 1 / (24 * 60 * 60);

function GitHub: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('github', '', 'beispiel/atlas', '');
end;

function KeyText(const AView: TAtlasCommitPullView): string;
var
  mMatch: TAtlasIssueKeyMatch;
begin
  Result := '';
  for mMatch in AView.Keys do
  begin
    Result := Result + mMatch.Key + ',';
  end;
end;

{ TFakeCommitPulls }

constructor TFakeCommitPulls.Create(const AAnswer: TAtlasFakeCommitPullAnswer);
begin
  inherited Create;
  FAnswer := AAnswer;
end;

function TFakeCommitPulls.CommitPulls(const ACall: TAtlasTrackerCall; const ACommit: string;
  out APulls: TArray<TAtlasCommitPull>; out AError: TAtlasCiFetchError): Boolean;
begin
  Result := FAnswer(APulls, AError);
end;

{ TAtlasIdeCommitPullsTests }

procedure TAtlasIdeCommitPullsTests.Setup;
var
  mHooks: TAtlasCommitPullHooks;
begin
  FAnswer := nil;
  FError := TAtlasCiFetchError.None;
  FRaise := False;
  FRefuse := False;
  FConnected := 0;
  FWithProvider := True;
  FWithTransport := True;
  FFetched := 0;
  FFailures := 0;
  FChanged := 0;
  FOrigins := 0;
  FNow := 46323.5;
  mHooks.Connect :=
    function(const ATarget: TAtlasTrackerTarget): TAtlasCommitPullSource
    begin
      Result := Connect;
    end;
  mHooks.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := Start(AWork, ADone);
    end;
  mHooks.Now :=
    function: TDateTime
    begin
      Result := FNow;
    end;
  mHooks.Connections :=
    function: TArray<TAtlasTrackerConnection>
    begin
      Result := nil;
    end;
  mHooks.Origin :=
    function(AFolder: string): string
    begin
      Inc(FOrigins);
      Result := 'https://github.com/beispiel/atlas.git';
    end;
  FPulls := TAtlasIdeCommitPulls.Create(mHooks, '', TTrackerTestEnvironment.Files);
end;

procedure TAtlasIdeCommitPullsTests.TearDown;
begin
  FWork := nil;
  FDone := nil;
  FPulls := nil;
  FAnswer := nil;
end;

function TAtlasIdeCommitPullsTests.Start(const AWork, ADone: TProc): Boolean;
begin
  Result := not FRefuse;
  if Result then
  begin
    FWork := AWork;
    FDone := ADone;
  end;
end;

function TAtlasIdeCommitPullsTests.Connect: TAtlasCommitPullSource;
begin
  Inc(FConnected);
  Result := Default(TAtlasCommitPullSource);
  if FWithProvider then
  begin
    Result.Provider := TFakeCommitPulls.Create(
      function(out APulls: TArray<TAtlasCommitPull>; out AError: TAtlasCiFetchError): Boolean
      begin
        Result := Answer(APulls, AError);
      end);
  end;
  if FWithTransport then
  begin
    Result.Transport := TNotFoundTransport.Create;
  end;
end;

function TAtlasIdeCommitPullsTests.Answer(out APulls: TArray<TAtlasCommitPull>;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Inc(FFetched);
  APulls := FAnswer;
  AError := FError;
  if FRaise then
  begin
    raise EInvalidOpException.Create('Abbruch');
  end;
  Result := FError = TAtlasCiFetchError.None;
end;

procedure TAtlasIdeCommitPullsTests.Finish;
var
  mWork, mDone: TProc;
begin
  Assert.IsTrue(Assigned(FWork), 'Abfrage gestartet');
  mWork := FWork;
  mDone := FDone;
  FWork := nil;
  FDone := nil;
  try
    mWork();
  except
    // Wie der Hintergrund des Trackers: Ausnahme fangen, das Ende läuft trotzdem.
    on EInvalidOpException do
      Inc(FFailures);
  end;
  mDone();
end;

function TAtlasIdeCommitPullsTests.Hover(const ATracker: TAtlasTrackerTarget; const ACommit, AMessage: string):
  TAtlasCommitPullView;
var
  mAsk: TAtlasCommitPullAsk;
begin
  mAsk := Default(TAtlasCommitPullAsk);
  mAsk.Folder := 'C:\Beispiel';
  mAsk.Commit := ACommit;
  mAsk.Date := FNow - 30;
  mAsk.Target := ATracker;
  mAsk.Pattern := TAtlasCodeLinks.PatternFor(ATracker);
  mAsk.Keys := TAtlasCodeLinks.FindKeys(mAsk.Pattern, AMessage);
  Result := FPulls.View(mAsk,
    procedure
    begin
      Inc(FChanged);
    end);
end;

procedure TAtlasIdeCommitPullsTests.AnswerPull;
begin
  SetLength(FAnswer, 1);
  FAnswer[0] := Default(TAtlasCommitPull);
  FAnswer[0].Number := 418;
  FAnswer[0].Title := 'Belege erneut drucken';
  FAnswer[0].Body := 'Closes #412';
  FAnswer[0].State := TAtlasTrackerPullState.Merged;
end;

procedure TAtlasIdeCommitPullsTests.AsksOnceAndReports;
var
  mView: TAtlasCommitPullView;
begin
  AnswerPull;
  mView := Hover(GitHub, cSha, 'Beleg je Drucker (#418), #7');
  Assert.AreEqual(0, Integer(Length(mView.Pulls)));
  Assert.AreEqual('#418,#7,', KeyText(mView), 'vor der Antwort');
  Finish;
  Assert.AreEqual(1, FChanged);
  mView := Hover(GitHub, cSha, 'Beleg je Drucker (#418), #7');
  Assert.AreEqual(1, Integer(Length(mView.Pulls)));
  Assert.AreEqual('beispiel/atlas', mView.Target.Project);
  Assert.AreEqual('#7,#412,', KeyText(mView));
  Assert.IsFalse(Assigned(FWork), 'keine zweite Abfrage');
  Assert.AreEqual(1, FFetched);
end;

procedure TAtlasIdeCommitPullsTests.RunningQueryIsShared;
begin
  Hover(GitHub, cSha, '');
  FWork := nil;
  Hover(GitHub, UpperCase(cSha), '');
  Assert.IsFalse(Assigned(FWork), 'läuft schon');
  Hover(GitHub, cOther, '');
  Assert.IsTrue(Assigned(FWork), 'anderer Commit');
end;

procedure TAtlasIdeCommitPullsTests.NoPullIsNoNews;
begin
  Hover(GitHub, cSha, '#7');
  Finish;
  Assert.AreEqual(0, FChanged);
  Assert.AreEqual('#7,', KeyText(Hover(GitHub, cSha, '#7')));
  Assert.IsFalse(Assigned(FWork));
end;

procedure TAtlasIdeCommitPullsTests.FailureStaysSilent;
begin
  FError := TAtlasCiFetchError.Unauthorized;
  Hover(GitHub, cSha, '');
  Finish;
  Assert.AreEqual(0, FChanged);
  Assert.AreEqual('#7,', KeyText(Hover(GitHub, cOther, '#7')));
  Assert.IsFalse(Assigned(FWork), 'das Repository ruht');
end;

procedure TAtlasIdeCommitPullsTests.ExceptionIsNetworkFailure;
begin
  FRaise := True;
  Hover(GitHub, cSha, '');
  Finish;
  Assert.AreEqual(1, FFailures);
  Assert.AreEqual(0, FChanged);
  Hover(GitHub, cOther, '');
  Assert.IsFalse(Assigned(FWork), 'das Repository ruht');
end;

procedure TAtlasIdeCommitPullsTests.ConnectsBeforeBackground;
begin
  AnswerPull;
  Hover(GitHub, cSha, '');
  Assert.AreEqual(1, FConnected, 'vor dem Hintergrund');
  Assert.AreEqual(0, FFetched);
  Finish;
  Assert.AreEqual(1, FConnected);
  Assert.AreEqual(1, FFetched);
end;

procedure TAtlasIdeCommitPullsTests.MissingSourceIsSilent(AProvider, ATransport: Boolean);
begin
  FWithProvider := AProvider;
  FWithTransport := ATransport;
  Hover(GitHub, cSha, '');
  Finish;
  Assert.AreEqual(0, FFetched);
  Assert.AreEqual(0, FChanged);
  Hover(GitHub, cOther, '');
  Assert.IsFalse(Assigned(FWork), 'das Repository ruht');
end;

procedure TAtlasIdeCommitPullsTests.WithoutGitHubNothingIsAsked;
begin
  Assert.AreEqual('ATL-1,', KeyText(Hover(TAtlasTrackerTarget.Create('youtrack', 'https://firma.youtrack.cloud', 'ATL',
    ''), cSha, 'ATL-1: Beleg')));
  Assert.IsFalse(Assigned(FWork));
end;

procedure TAtlasIdeCommitPullsTests.SubversionRevisionIsNotAsked;
begin
  Assert.AreEqual('#7,', KeyText(Hover(GitHub, '48302', '#7')));
  Assert.AreEqual('#7,', KeyText(Hover(GitHub, 'r48302', '#7')));
  Assert.IsFalse(Assigned(FWork));
end;

procedure TAtlasIdeCommitPullsTests.RefusedRunIsRetried;
begin
  FRefuse := True;
  Hover(GitHub, cSha, '');
  FRefuse := False;
  Hover(GitHub, cSha, '');
  Assert.IsTrue(Assigned(FWork));
end;

procedure TAtlasIdeCommitPullsTests.OriginIsKeptAMinute;
begin
  Hover(GitHub, cSha, '');
  Hover(GitHub, cSha, '');
  Assert.AreEqual(1, FOrigins);
  FNow := FNow + 61 * cSecond;
  Hover(GitHub, cSha, '');
  Assert.AreEqual(2, FOrigins);
end;

end.
