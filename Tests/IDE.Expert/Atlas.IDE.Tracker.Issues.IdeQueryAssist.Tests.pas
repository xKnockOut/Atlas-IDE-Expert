/// <summary>Tests des Hintergrundabrufs der Abfrage-Hilfe (#2438) mit falschem Transport und ohne Threads.</summary>
unit Atlas.IDE.Tracker.Issues.IdeQueryAssist.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.IdeQueryAssist;

type
  /// <summary>Transport mit einer festen Antwort; zählt Anfragen und Abbrüche.</summary>
  TAssistTransport = class(TInterfacedObject, IAtlasCiTransport, IAtlasCiSend, IAtlasCiCancel)
  public
    /// <summary>HTTP-Status der Antwort; 0 = keine Antwort, Fehler Network.</summary>
    Status: Integer;
    /// <summary>Statt zu antworten eine Ausnahme auslösen.</summary>
    Raises: Boolean;
    /// <summary>Gesendete Anfragen.</summary>
    Sent: Integer;
    /// <summary>Abbrüche.</summary>
    Cancelled: Integer;
    /// <inheritdoc/>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer; out AResponse: TAtlasCiResponse): Boolean;
    /// <inheritdoc/>
    procedure Cancel;
  end;

  /// <summary>Reihenfolge, Abbruch, Ablage und Fehlerpause.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeQueryAssistTests = class
  private
    /// <summary>Stand der Uhr in Millisekunden.</summary>
    FNow: UInt64;
    /// <summary>HTTP-Status der nächsten Transporte.</summary>
    FStatus: Integer;
    /// <summary>Die nächsten Transporte lösen eine Ausnahme aus.</summary>
    FRaises: Boolean;
    /// <summary>Ohne Token gibt es keinen Transport.</summary>
    FNoToken: Boolean;
    /// <summary>Gestartete, noch nicht gelaufene Arbeit.</summary>
    FWork: TArray<TProc>;
    /// <summary>Angelegte Transporte.</summary>
    FTransports: TArray<TAssistTransport>;
    /// <summary>Hält die Transporte.</summary>
    FRefs: TArray<IAtlasCiTransport>;
    /// <summary>Angekommene Antworten als „Text^Marke:Vorschläge“, je mit Semikolon.</summary>
    FAnswers: string;
    /// <summary>Prüfling.</summary>
    FAssist: TAtlasIdeQueryAssist;
    /// <summary>Hält den Prüfling.</summary>
    FAssistRef: IAtlasQueryAssist;
    /// <summary>Anbieter zum Namen AName; nil bei fremden.</summary>
    function ProviderOf(const AName: string): IAtlasTrackerProvider;
    /// <summary>Neuer Transport nach den Feldern des Tests.</summary>
    function NewTransport: IAtlasCiTransport;
    /// <summary>Haken des Prüflings.</summary>
    function Hooks: TAtlasQueryAssistHooks;
    /// <summary>Fragt zu AText mit Einfügemarke am Ende.</summary>
    procedure Ask(const ATarget: TAtlasTrackerTarget; const AText: string);
    /// <summary>Führt die gestartete Arbeit der Reihe nach aus.</summary>
    procedure RunWork;
    /// <summary>Alle gesendeten Anfragen.</summary>
    function SentCount: Integer;
  public
    /// <summary>Uhr und Prüfling anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Prüfling anhalten, Felder leeren.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Antwort des Servers kommt an.</summary>
    [Test]
    procedure AnswerArrives;
    /// <summary>Eine neue Frage bricht die laufende ab; nur ihre Antwort kommt an.</summary>
    [Test]
    procedure NewQuestionCancelsTheRunning;
    /// <summary>Nach Cancel kommt nichts mehr an.</summary>
    [Test]
    procedure CancelledAnswerIsDropped;
    /// <summary>Nach Stop kommt nichts mehr an und nichts geht hinaus.</summary>
    [Test]
    procedure NothingArrivesAfterStop;
    /// <summary>Dieselbe Frage kommt eine Weile aus der Ablage.</summary>
    [Test]
    procedure SameQuestionIsRemembered;
    /// <summary>Eine andere Einfügemarke und ein anderes Projekt sind andere Fragen.</summary>
    [Test]
    procedure CaretAndProjectAreOtherQuestions;
    /// <summary>Die Ablage bleibt klein.</summary>
    [Test]
    procedure MemoryStaysSmall;
    /// <summary>Nach Anmelde- und Netzfehlern ruht der Server eine Minute, andere nicht.</summary>
    [Test]
    procedure ErrorsPauseTheServer;
    /// <summary>Eine Abfrage, die der Server ablehnt, hält nichts auf.</summary>
    [Test]
    procedure RejectedTextDoesNotPause;
    /// <summary>Eine Ausnahme beim Fragen bleibt still.</summary>
    [Test]
    procedure ExceptionIsSilent;
    /// <summary>Ohne Anbieter mit Hilfe startet nichts.</summary>
    [Test]
    procedure WithoutProviderNothingStarts;
    /// <summary>GitHub antwortet ohne Netz und ohne Token.</summary>
    [Test]
    procedure GitHubNeedsNoTransport;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.Core.Tracker.TestSupport;

const
  /// <summary>Antwort des Servers mit einem Vorschlag an der Einfügemarke.</summary>
  cAnswer = '{"suggestions":[{"option":"Offen"}]}';
  /// <summary>Eine Minute und etwas, in Millisekunden.</summary>
  cOverAMinuteMs = 61000;
  /// <summary>Mehr Fragen, als die Ablage behält.</summary>
  cManyQuestions = 60;

{ TAssistTransport }

function TAssistTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  AStatus := 0;
  AText := '';
  AError := TAtlasCiFetchError.Network;
  Result := False;
end;

function TAssistTransport.Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
begin
  Inc(Sent);
  if Raises then
  begin
    raise EInvalidOpException.Create('Leitung weg');
  end;
  AResponse := Default(TAtlasCiResponse);
  AResponse.Status := Status;
  AResponse.Text := cAnswer;
  Result := Status > 0;
  if not Result then
  begin
    AResponse.Error := TAtlasCiFetchError.Network;
  end;
end;

procedure TAssistTransport.Cancel;
begin
  Inc(Cancelled);
end;

{ TAtlasIdeQueryAssistTests }

procedure TAtlasIdeQueryAssistTests.Setup;
begin
  FNow := cOverAMinuteMs;
  FStatus := TAtlasHttpStatus.cOk;
  TAtlasTicks.SetClock(
    function: UInt64
    begin
      Result := FNow;
    end);
  FAssist := TAtlasIdeQueryAssist.Create(Hooks);
  FAssistRef := FAssist;
end;

procedure TAtlasIdeQueryAssistTests.TearDown;
begin
  FAssist.Stop;
  FAssist := nil;
  FAssistRef := nil;
  FWork := nil;
  FTransports := nil;
  FRefs := nil;
  FAnswers := '';
  FRaises := False;
  FNoToken := False;
  TAtlasTicks.SetClock(nil);
end;

function TAtlasIdeQueryAssistTests.ProviderOf(const AName: string): IAtlasTrackerProvider;
begin
  Result := nil;
  if AName = TAtlasTrackerTarget.cYouTrack then
  begin
    Result := TAtlasYouTrackTracker.Create;
  end
  else if AName = TAtlasTrackerTarget.cGitHub then
  begin
    Result := TAtlasGitHubTracker.Create;
  end;
end;

function TAtlasIdeQueryAssistTests.NewTransport: IAtlasCiTransport;
var
  mTransport: TAssistTransport;
begin
  Result := nil;
  if not FNoToken then
  begin
    mTransport := TAssistTransport.Create;
    Result := mTransport;
    mTransport.Status := FStatus;
    mTransport.Raises := FRaises;
    FTransports := FTransports + [mTransport];
    FRefs := FRefs + [Result];
  end;
end;

function TAtlasIdeQueryAssistTests.Hooks: TAtlasQueryAssistHooks;
begin
  Result := Default(TAtlasQueryAssistHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := ProviderOf(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := NewTransport;
    end;
  Result.Start :=
    procedure(const AWork: TProc)
    begin
      SetLength(FWork, Length(FWork) + 1);
      FWork[High(FWork)] := AWork;
    end;
end;

procedure TAtlasIdeQueryAssistTests.Ask(const ATarget: TAtlasTrackerTarget; const AText: string);
begin
  FAssistRef.Ask(ATarget, AText, Length(AText),
    procedure(const AAnswer: TAtlasQueryAnswer)
    begin
      FAnswers := FAnswers + Format('%s^%d:%d;', [AAnswer.Text, AAnswer.Caret, Length(AAnswer.Suggestions)]);
    end);
end;

procedure TAtlasIdeQueryAssistTests.RunWork;
var
  mWork: TArray<TProc>;
  mIndex: Integer;
begin
  mWork := FWork;
  FWork := nil;
  for mIndex := 0 to High(mWork) do
  begin
    mWork[mIndex]();
  end;
end;

function TAtlasIdeQueryAssistTests.SentCount: Integer;
var
  mTransport: TAssistTransport;
begin
  Result := 0;
  for mTransport in FTransports do
  begin
    Inc(Result, mTransport.Sent);
  end;
end;

procedure TAtlasIdeQueryAssistTests.AnswerArrives;
begin
  Ask(YouTrackTarget, 'Status: Of');
  Assert.AreEqual('', FAnswers, 'erst im Hintergrund');
  RunWork;
  Assert.AreEqual('Status: Of^10:1;', FAnswers);
end;

procedure TAtlasIdeQueryAssistTests.NewQuestionCancelsTheRunning;
begin
  Ask(YouTrackTarget, 'Status: O');
  Ask(YouTrackTarget, 'Status: Of');
  Assert.AreEqual(2, Integer(Length(FTransports)), 'je Anfrage ein Transport');
  Assert.AreEqual(1, FTransports[0].Cancelled);
  Assert.AreEqual(0, FTransports[1].Cancelled);
  RunWork;
  Assert.AreEqual('Status: Of^10:1;', FAnswers);
end;

procedure TAtlasIdeQueryAssistTests.CancelledAnswerIsDropped;
begin
  Ask(YouTrackTarget, 'Status: Of');
  FAssistRef.Cancel;
  Assert.AreEqual(1, FTransports[0].Cancelled);
  RunWork;
  Assert.AreEqual('', FAnswers);
  FAssistRef.Cancel;
  Assert.AreEqual(1, FTransports[0].Cancelled, 'nichts läuft mehr');
end;

procedure TAtlasIdeQueryAssistTests.NothingArrivesAfterStop;
begin
  Ask(YouTrackTarget, 'Status: Of');
  FAssist.Stop;
  RunWork;
  Ask(YouTrackTarget, 'Status: Off');
  RunWork;
  Assert.AreEqual('', FAnswers);
  Assert.AreEqual(1, Integer(Length(FTransports)));
end;

procedure TAtlasIdeQueryAssistTests.SameQuestionIsRemembered;
begin
  Ask(YouTrackTarget, 'a');
  RunWork;
  Ask(YouTrackTarget, 'a');
  Assert.AreEqual('a^1:1;a^1:1;', FAnswers, 'sofort aus der Ablage');
  Assert.AreEqual(1, SentCount);
  Inc(FNow, cOverAMinuteMs);
  Ask(YouTrackTarget, 'a');
  RunWork;
  Assert.AreEqual(2, SentCount, 'nach der Frist neu gefragt');
end;

procedure TAtlasIdeQueryAssistTests.CaretAndProjectAreOtherQuestions;
var
  mTarget: TAtlasTrackerTarget;
begin
  Ask(YouTrackTarget, 'ab');
  RunWork;
  FAssistRef.Ask(YouTrackTarget, 'ab', 1,
    procedure(const AAnswer: TAtlasQueryAnswer)
    begin
      FAnswers := FAnswers + 'x;';
    end);
  RunWork;
  mTarget := YouTrackTarget;
  mTarget.Project := 'ANDERS';
  Ask(mTarget, 'ab');
  RunWork;
  Assert.AreEqual('ab^2:1;x;ab^2:1;', FAnswers);
  Assert.AreEqual(3, SentCount);
end;

procedure TAtlasIdeQueryAssistTests.MemoryStaysSmall;
var
  mIndex: Integer;
begin
  for mIndex := 1 to cManyQuestions do
  begin
    Ask(YouTrackTarget, 'a' + IntToStr(mIndex));
    RunWork;
  end;
  Ask(YouTrackTarget, 'a' + IntToStr(cManyQuestions));
  Assert.AreEqual(cManyQuestions, SentCount, 'die letzte Antwort ist noch da');
  Ask(YouTrackTarget, 'a1');
  RunWork;
  Assert.AreEqual(cManyQuestions + 1, SentCount, 'die erste ist vergessen');
end;

procedure TAtlasIdeQueryAssistTests.ErrorsPauseTheServer;
var
  mOther: TAtlasTrackerTarget;
begin
  FStatus := 0;
  Ask(YouTrackTarget, 'a');
  RunWork;
  FStatus := TAtlasHttpStatus.cOk;
  Ask(YouTrackTarget, 'ab');
  RunWork;
  Assert.AreEqual(1, SentCount, 'Netzfehler: Pause');
  mOther := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://andere.youtrack.cloud', 'ATL', '');
  FStatus := TAtlasHttpStatus.cUnauthorized;
  Ask(mOther, 'a');
  RunWork;
  Assert.AreEqual(2, SentCount, 'anderer Server');
  FStatus := TAtlasHttpStatus.cOk;
  Ask(mOther, 'ab');
  RunWork;
  Assert.AreEqual(2, SentCount, 'Anmeldefehler: Pause');
  Inc(FNow, cOverAMinuteMs);
  Ask(YouTrackTarget, 'ab');
  RunWork;
  Assert.AreEqual('ab^2:1;', FAnswers, 'nach der Pause wieder');
end;

procedure TAtlasIdeQueryAssistTests.RejectedTextDoesNotPause;
begin
  FStatus := TAtlasHttpStatus.cBadRequest;
  Ask(YouTrackTarget, '((');
  RunWork;
  FStatus := TAtlasHttpStatus.cOk;
  Ask(YouTrackTarget, 'a');
  RunWork;
  Assert.AreEqual('a^1:1;', FAnswers);
end;

procedure TAtlasIdeQueryAssistTests.ExceptionIsSilent;
begin
  FRaises := True;
  Ask(YouTrackTarget, 'a');
  RunWork;
  Assert.AreEqual(1, SentCount);
  Assert.AreEqual('', FAnswers);
end;

procedure TAtlasIdeQueryAssistTests.WithoutProviderNothingStarts;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := YouTrackTarget;
  mTarget.Provider := 'fremd';
  Ask(mTarget, 'a');
  Assert.AreEqual(0, Integer(Length(FWork)));
  Assert.AreEqual(0, Integer(Length(FTransports)));
end;

procedure TAtlasIdeQueryAssistTests.GitHubNeedsNoTransport;
begin
  FNoToken := True;
  Ask(GitHubTarget, 'is:op');
  RunWork;
  Assert.AreEqual('is:op^5:1;', FAnswers);
  Ask(YouTrackTarget, 'a');
  RunWork;
  Assert.AreEqual('is:op^5:1;', FAnswers, 'YouTrack ohne Token bleibt still');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeQueryAssistTests);

end.
