/// <summary>Tests der Steuerung hinter dem Dialog „Befehl auf mehrere Issues“ (#3804) mit falschem Transport und ohne
/// Threads.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.IdeBulkSession.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.IdeBulkSession,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

type
  /// <summary>Transport mit Antworten je Adresse, der Abbrüche zählt und beim Senden etwas auslösen kann.</summary>
  TBulkTransport = class(TFakeMethodTransport, IAtlasCiTransport, IAtlasCiSend, IAtlasCiCancel)
  private
    /// <summary>Abbrüche.</summary>
    FCancelled: Integer;
    /// <summary>Läuft vor der nächsten Anfrage, einmal; nil ohne.</summary>
    FOnSend: TProc;
  public
    /// <inheritdoc/>
    function Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer; out AResponse: TAtlasCiResponse): Boolean;
    /// <inheritdoc/>
    procedure Cancel;
    /// <summary>Abbrüche.</summary>
    property Cancelled: Integer read FCancelled;
    /// <summary>Läuft vor der nächsten Anfrage, einmal; nil ohne.</summary>
    property OnSend: TProc read FOnSend write FOnSend;
  end;

  /// <summary>Prüfung, Lauf, Anhalten und Abmelden.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeBulkSessionTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Tracker der Sitzung.</summary>
    FTarget: TAtlasTrackerTarget;
    /// <summary>Ohne Token gibt es keinen Transport.</summary>
    FNoToken: Boolean;
    /// <summary>Gestartete, noch nicht gelaufene Arbeit.</summary>
    FWork: TArray<TProc>;
    /// <summary>Transporte, die die Sitzung der Reihe nach bekommt.</summary>
    FTransports: TArray<TBulkTransport>;
    /// <summary>Hält die Transporte.</summary>
    FRefs: TArray<IAtlasCiTransport>;
    /// <summary>So viele Transporte hat die Sitzung geholt.</summary>
    FTaken: Integer;
    /// <summary>Was angekommen ist, je mit Semikolon.</summary>
    FLog: string;
    /// <summary>Letzte angekommene Prüfung.</summary>
    FCheck: TAtlasCommandCheck;
    /// <summary>Prüfling.</summary>
    FSession: TAtlasIdeBulkSession;
    /// <summary>Hält den Prüfling.</summary>
    FSessionRef: IAtlasBulkSession;
    /// <summary>Anbieter zum Namen AName; nil bei fremden.</summary>
    function ProviderOf(const AName: string): IAtlasTrackerProvider;
    /// <summary>Haken des Prüflings.</summary>
    function Hooks: TAtlasQueryAssistHooks;
    /// <summary>Neue Sitzung zu FTarget.</summary>
    procedure Open;
    /// <summary>Stellt einen Transport bereit, der Prüfungen mit AText und AStatus beantwortet.</summary>
    function Prepare(AStatus: Integer; const AText: string): TBulkTransport;
    /// <summary>Prüft ACommand für ATL-1.</summary>
    procedure Check(const ACommand: string);
    /// <summary>Lässt den geprüften Befehl ACheck auf ATL-1 bis ATL-3 laufen.</summary>
    procedure Run(const ACheck: TAtlasCommandCheck);
    /// <summary>Merkt das Ergebnis AItems eines Laufs.</summary>
    procedure Ended(const AItems: TArray<TAtlasBulkItem>);
    /// <summary>Führt die gestartete Arbeit der Reihe nach aus.</summary>
    procedure RunWork;
    /// <summary>Für das erste Senden über ATransport: hält die Sitzung beim zweiten an.</summary>
    function StopAtSecond(ATransport: TBulkTransport): TProc;
  public
    /// <summary>YouTrack, Hilfe an, Sitzung offen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sitzung anhalten, Felder leeren.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Prüfung läuft im Hintergrund und kommt mit ihrer Wirkung an.</summary>
    [Test]
    procedure CheckArrives;
    /// <summary>Eine neue Prüfung bricht die alte ab; nur die neue kommt an.</summary>
    [Test]
    procedure NewCheckDropsTheOlder;
    /// <summary>Nach CancelCheck kommt nichts mehr an.</summary>
    [Test]
    procedure CancelledCheckIsDropped;
    /// <summary>Scheitert die Prüfung, steht der Grund unter dem Befehl, und er gilt nicht.</summary>
    [Test]
    procedure FailedCheckNamesTheReason;
    /// <summary>Ohne Token und bei einem fremden Tracker fragt nichts.</summary>
    [Test]
    procedure WithoutAccessNothingIsAsked;
    /// <summary>Mit issues.queryAssist aus wird geprüft, aber nichts vorgeschlagen.</summary>
    [Test]
    procedure SuggestionsFollowTheSetting;
    /// <summary>Ein Lauf meldet jeden Schritt und am Ende alle Ergebnisse; eine Ablehnung hält nichts auf.</summary>
    [Test]
    procedure RunReportsStepsAndResults;
    /// <summary>Halt beendet den Lauf nach dem jetzigen Issue.</summary>
    [Test]
    procedure HaltLeavesTheRest;
    /// <summary>Ein zweiter Befehl während des ersten beginnt nichts.</summary>
    [Test]
    procedure SecondRunIsRefused;
    /// <summary>Ohne gültige Prüfung beginnt nichts.</summary>
    [Test]
    procedure UncheckedCommandRunsNothing;
    /// <summary>Nach einem Lauf geht der nächste.</summary>
    [Test]
    procedure NextRunAfterTheFirst;
    /// <summary>Geht das Modul vor dem ersten Issue, ist keines begonnen; das Ergebnis kommt einmal.</summary>
    [Test]
    procedure StopBeforeTheFirst;
    /// <summary>Geht das Modul während eines Issues, ist dieses unklar; was vorher fertig war, bleibt geändert.
    /// </summary>
    [Test]
    procedure StopWhileSending;
    /// <summary>Nach dem Abmelden prüft und schreibt nichts mehr.</summary>
    [Test]
    procedure NothingStartsAfterStop;
    /// <summary>Den Grund je Issue liefern die gemeinsamen Meldungen.</summary>
    [Test]
    procedure ReasonComesFromTheMessages;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Tracker.Issues.Internals.BulkTexts,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.TestSupport,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack;

const
  /// <summary>Adresse der Prüfung.</summary>
  cAssistUrl = 'https://beispiel.youtrack.cloud/api/commands/assist';
  /// <summary>Adresse zum Schreiben.</summary>
  cCommandUrl = 'https://beispiel.youtrack.cloud/api/commands';
  /// <summary>Antwort auf einen gültigen Befehl mit einem Vorschlag.</summary>
  cValid = '{"commands":[{"description":"Set Sprint to 42"}],"suggestions":[{"option":"Sprint 42"}]}';
  /// <summary>Befehl der Tests.</summary>
  cCommand = 'Sprint 42';
  /// <summary>HTTP-Status 500.</summary>
  cServerError = 500;

/// <summary>Gültige Prüfung zu cCommand.</summary>
function ValidCheck: TAtlasCommandCheck;
begin
  Result := TAtlasCommandCheck.None(cCommand, Length(cCommand));
  Result.Valid := True;
end;

{ TBulkTransport }

function TBulkTransport.Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
var
  mBefore: TProc;
begin
  mBefore := FOnSend;
  FOnSend := nil;
  if Assigned(mBefore) then
  begin
    mBefore();
  end;
  Result := inherited Send(AMethod, AUrl, ABody, ATimeoutMs, AResponse);
end;

procedure TBulkTransport.Cancel;
begin
  Inc(FCancelled);
end;

{ TAtlasIdeBulkSessionTests }

procedure TAtlasIdeBulkSessionTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
  UseQueryAssist(True);
  FTarget := YouTrackTarget;
  FTaken := 0;
  FLog := '';
  FNoToken := False;
  FCheck := TAtlasCommandCheck.None('', 0);
  Open;
end;

procedure TAtlasIdeBulkSessionTests.TearDown;
begin
  FSession.Stop;
  FSession := nil;
  FSessionRef := nil;
  FWork := nil;
  FTransports := nil;
  FRefs := nil;
  FLog := '';
  FCheck := TAtlasCommandCheck.None('', 0);
  FTarget := Default(TAtlasTrackerTarget);
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

function TAtlasIdeBulkSessionTests.ProviderOf(const AName: string): IAtlasTrackerProvider;
begin
  Result := nil;
  if AName = TAtlasTrackerTarget.cYouTrack then
  begin
    Result := TAtlasYouTrackTracker.Create;
  end;
end;

function TAtlasIdeBulkSessionTests.Hooks: TAtlasQueryAssistHooks;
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
      Result := nil;
      if not FNoToken then
      begin
        Result := FRefs[FTaken];
        Inc(FTaken);
      end;
    end;
  Result.Start :=
    procedure(const AWork: TProc)
    begin
      SetLength(FWork, Length(FWork) + 1);
      FWork[High(FWork)] := AWork;
    end;
end;

procedure TAtlasIdeBulkSessionTests.Open;
begin
  FSession := TAtlasIdeBulkSession.Create(FTarget, Hooks);
  FSessionRef := FSession;
end;

function TAtlasIdeBulkSessionTests.Prepare(AStatus: Integer; const AText: string): TBulkTransport;
begin
  Result := TBulkTransport.Create;
  FTransports := FTransports + [Result];
  FRefs := FRefs + [Result as IAtlasCiTransport];
  Result.Answer('POST', cAssistUrl, AStatus, AText);
end;

procedure TAtlasIdeBulkSessionTests.Check(const ACommand: string);
begin
  FSessionRef.Check(TArray<string>.Create('ATL-1'), ACommand, Length(ACommand),
    procedure(const ACheck: TAtlasCommandCheck)
    begin
      FCheck := ACheck;
      FLog := FLog + ACheck.Answer.Text + '=' + BoolToStr(ACheck.Valid, True) + ';';
    end);
end;

procedure TAtlasIdeBulkSessionTests.Ended(const AItems: TArray<TAtlasBulkItem>);
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  mParts := nil;
  SetLength(mParts, Length(AItems));
  for mIndex := 0 to High(AItems) do
  begin
    mParts[mIndex] := IntToStr(Ord(AItems[mIndex].Outcome));
  end;
  FLog := FLog + 'Ende ' + string.Join(',', mParts) + ';';
end;

procedure TAtlasIdeBulkSessionTests.Run(const ACheck: TAtlasCommandCheck);
begin
  FSessionRef.Run(TArray<string>.Create('ATL-1', 'ATL-2', 'ATL-3'), ACheck,
    procedure(AIndex: Integer; const AItem: TAtlasBulkItem)
    begin
      FLog := FLog + Format('%d %s=%d;', [AIndex, AItem.Key, Ord(AItem.Outcome)]);
    end,
    procedure(const AItems: TArray<TAtlasBulkItem>)
    begin
      Ended(AItems);
    end);
end;

procedure TAtlasIdeBulkSessionTests.RunWork;
begin
  RunTestWork(FWork);
end;

function TAtlasIdeBulkSessionTests.StopAtSecond(ATransport: TBulkTransport): TProc;
var
  mTransport: TBulkTransport;
begin
  mTransport := ATransport;
  Result :=
    procedure
    begin
      mTransport.OnSend :=
        procedure
        begin
          FSession.Stop;
        end;
    end;
end;

procedure TAtlasIdeBulkSessionTests.CheckArrives;
begin
  Prepare(TAtlasHttpStatus.cOk, cValid);
  Check(cCommand);
  Assert.AreEqual('', FLog, 'erst im Hintergrund');
  RunWork;
  Assert.AreEqual('Sprint 42=True;', FLog);
  Assert.AreEqual('Set Sprint to 42', string.Join('|', FCheck.Effects));
  Assert.AreEqual(1, Integer(Length(FCheck.Answer.Suggestions)));
  Assert.Contains(FTransports[0].Bodies[0], 'ATL-1');
end;

procedure TAtlasIdeBulkSessionTests.NewCheckDropsTheOlder;
begin
  Prepare(TAtlasHttpStatus.cOk, cValid);
  Prepare(TAtlasHttpStatus.cOk, cValid);
  Check('Sprint 4');
  Check(cCommand);
  Assert.AreEqual(1, FTransports[0].Cancelled);
  Assert.AreEqual(0, FTransports[1].Cancelled);
  RunWork;
  Assert.AreEqual('Sprint 42=True;', FLog);
end;

procedure TAtlasIdeBulkSessionTests.CancelledCheckIsDropped;
begin
  Prepare(TAtlasHttpStatus.cOk, cValid);
  Check(cCommand);
  FSessionRef.CancelCheck;
  Assert.AreEqual(1, FTransports[0].Cancelled);
  RunWork;
  Assert.AreEqual('', FLog);
  FSessionRef.CancelCheck;
  Assert.AreEqual(1, FTransports[0].Cancelled, 'nichts läuft mehr');
end;

procedure TAtlasIdeBulkSessionTests.FailedCheckNamesTheReason;
begin
  Prepare(TAtlasHttpStatus.cUnauthorized, '');
  Check(cCommand);
  RunWork;
  Assert.AreEqual('Sprint 42=False;', FLog);
  Assert.AreEqual(TAtlasBulkMessages.Text(TAtlasBulkMessageId.CheckDenied), FCheck.Problem);
  Prepare(cServerError, '');
  Check(cCommand);
  RunWork;
  Assert.AreEqual(TAtlasBulkMessages.Text(TAtlasBulkMessageId.CheckFailed), FCheck.Problem);
  Prepare(TAtlasHttpStatus.cNotFound, '{"error_description":"ATL-2 not found"}');
  Check(cCommand);
  RunWork;
  Assert.AreEqual('ATL-2 not found', FCheck.Problem, 'in den Worten des Trackers');
  Prepare(TAtlasHttpStatus.cOk, cValid).OnSend :=
    procedure
    begin
      raise EInvalidOpException.Create('Leitung weg');
    end;
  Check('x');
  RunWork;
  Assert.AreEqual('Sprint 42=False;Sprint 42=False;Sprint 42=False;x=False;', FLog, 'eine Ausnahme kommt nicht durch');
  Assert.AreEqual(TAtlasBulkMessages.Text(TAtlasBulkMessageId.CheckFailed), FCheck.Problem);
end;

procedure TAtlasIdeBulkSessionTests.WithoutAccessNothingIsAsked;
begin
  FNoToken := True;
  Check(cCommand);
  RunWork;
  Assert.AreEqual('Sprint 42=False;', FLog);
  Assert.AreEqual(TAtlasBulkMessages.CheckProblem(TAtlasCiFetchError.NotConfigured), FCheck.Problem);
  FSession.Stop;
  FTarget.Provider := 'fremd';
  FLog := '';
  Open;
  Check(cCommand);
  Assert.AreEqual('Sprint 42=False;', FLog, 'sofort');
  Assert.AreEqual(TAtlasBulkMessages.CheckProblem(TAtlasCiFetchError.UnknownProvider), FCheck.Problem);
  Run(ValidCheck);
  Assert.AreEqual('Sprint 42=False;Ende 0,0,0;', FLog);
  Assert.AreEqual(0, Integer(Length(FWork)));
end;

procedure TAtlasIdeBulkSessionTests.SuggestionsFollowTheSetting;
begin
  UseQueryAssist(False);
  Prepare(TAtlasHttpStatus.cOk, cValid);
  Check(cCommand);
  RunWork;
  Assert.IsTrue(FCheck.Valid);
  Assert.AreEqual(0, Integer(Length(FCheck.Answer.Suggestions)));
end;

procedure TAtlasIdeBulkSessionTests.RunReportsStepsAndResults;
var
  mFake: TBulkTransport;
begin
  mFake := Prepare(TAtlasHttpStatus.cOk, cValid);
  mFake.AnswerOnce('POST', cCommandUrl, TAtlasHttpStatus.cOk, '{}');
  mFake.AnswerOnce('POST', cCommandUrl, TAtlasHttpStatus.cBadRequest, '{"error_description":"Kein Recht"}');
  mFake.Answer('POST', cCommandUrl, TAtlasHttpStatus.cOk, '{}');
  Run(ValidCheck);
  Assert.AreEqual('', FLog, 'erst im Hintergrund');
  RunWork;
  Assert.AreEqual('0 ATL-1=1;1 ATL-2=2;2 ATL-3=1;Ende 1,2,1;', FLog);
  Assert.AreEqual(3, Integer(Length(mFake.Calls)));
end;

procedure TAtlasIdeBulkSessionTests.HaltLeavesTheRest;
var
  mFake: TBulkTransport;
begin
  mFake := Prepare(TAtlasHttpStatus.cOk, cValid);
  mFake.Answer('POST', cCommandUrl, TAtlasHttpStatus.cOk, '{}');
  mFake.OnSend :=
    procedure
    begin
      FSessionRef.Halt;
    end;
  Run(ValidCheck);
  RunWork;
  Assert.AreEqual('0 ATL-1=1;Ende 1,0,0;', FLog);
  Assert.AreEqual(0, mFake.Cancelled, 'das begonnene Issue wird fertig');
end;

procedure TAtlasIdeBulkSessionTests.SecondRunIsRefused;
var
  mFake: TBulkTransport;
begin
  mFake := Prepare(TAtlasHttpStatus.cOk, cValid);
  mFake.Answer('POST', cCommandUrl, TAtlasHttpStatus.cOk, '{}');
  Run(ValidCheck);
  Run(ValidCheck);
  Assert.AreEqual('Ende 0,0,0;', FLog, 'der zweite');
  FLog := '';
  RunWork;
  Assert.AreEqual('0 ATL-1=1;1 ATL-2=1;2 ATL-3=1;Ende 1,1,1;', FLog, 'der erste läuft weiter');
end;

procedure TAtlasIdeBulkSessionTests.UncheckedCommandRunsNothing;
begin
  Run(TAtlasCommandCheck.None(cCommand, 0));
  Assert.AreEqual('Ende 0,0,0;', FLog);
  Assert.AreEqual(0, FTaken);
  Assert.AreEqual(0, Integer(Length(FWork)));
end;

procedure TAtlasIdeBulkSessionTests.NextRunAfterTheFirst;
begin
  Prepare(TAtlasHttpStatus.cOk, cValid).Answer('POST', cCommandUrl, TAtlasHttpStatus.cUnauthorized, '');
  Prepare(TAtlasHttpStatus.cOk, cValid).Answer('POST', cCommandUrl, TAtlasHttpStatus.cOk, '{}');
  Run(ValidCheck);
  FSessionRef.Halt;
  RunWork;
  Run(ValidCheck);
  RunWork;
  Assert.AreEqual('Ende 0,0,0;0 ATL-1=1;1 ATL-2=1;2 ATL-3=1;Ende 1,1,1;', FLog);
end;

procedure TAtlasIdeBulkSessionTests.StopBeforeTheFirst;
begin
  Prepare(TAtlasHttpStatus.cOk, cValid).Answer('POST', cCommandUrl, TAtlasHttpStatus.cOk, '{}');
  Run(ValidCheck);
  FSession.Stop;
  Assert.AreEqual('Ende 0,0,0;', FLog);
  Assert.AreEqual(1, FTransports[0].Cancelled);
  RunWork;
  Assert.AreEqual('Ende 0,0,0;', FLog, 'nur einmal');
  Assert.AreEqual(0, Integer(Length(FTransports[0].Calls)), 'nichts gesendet');
end;

procedure TAtlasIdeBulkSessionTests.StopWhileSending;
var
  mFake: TBulkTransport;
begin
  mFake := Prepare(TAtlasHttpStatus.cOk, cValid);
  mFake.Answer('POST', cCommandUrl, TAtlasHttpStatus.cOk, '{}');
  mFake.OnSend := StopAtSecond(mFake);
  Run(ValidCheck);
  RunWork;
  Assert.AreEqual('0 ATL-1=1;Ende 1,3,0;', FLog);
end;

procedure TAtlasIdeBulkSessionTests.NothingStartsAfterStop;
begin
  FSession.Stop;
  Check(cCommand);
  Assert.AreEqual(cCommand + '=False;', FLog, 'der Dialog wartet nicht vergeblich');
  Assert.AreEqual(TAtlasBulkMessages.Text(TAtlasBulkMessageId.CheckFailed), FCheck.Problem);
  FLog := '';
  Run(ValidCheck);
  Assert.AreEqual('Ende 0,0,0;', FLog);
  Assert.AreEqual(0, Integer(Length(FWork)));
end;

procedure TAtlasIdeBulkSessionTests.ReasonComesFromTheMessages;
var
  mItem: TAtlasBulkItem;
begin
  mItem := TAtlasBulkItem.Sent('ATL-1', TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Timeout, 0, ''));
  Assert.AreEqual(TAtlasBulkMessages.Text(TAtlasBulkMessageId.NoAnswer), FSessionRef.Reason(mItem));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeBulkSessionTests);

end.
