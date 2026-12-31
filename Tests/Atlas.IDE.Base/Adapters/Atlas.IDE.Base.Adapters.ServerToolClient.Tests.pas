/// <summary>Tests zur Clientseite eines Serverprozesses, der ein einzelnes MCP-Werkzeug ausführt.</summary>
unit Atlas.IDE.Base.Adapters.ServerToolClient.Tests;

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Base.Foundation.ServerTools,
  Atlas.IDE.Base.Adapters.ServerToolClient;

type
  /// <summary>Spielt den Server über Zeilen; ohne Prozess und ohne Thread.</summary>
  [TestFixture]
  TAtlasServerToolClientTests = class
  private
    /// <summary>Hält den Client; FClient zeigt auf dasselbe Objekt.</summary>
    FConnection: IAtlasLspConnection;
    /// <summary>Client des laufenden Tests.</summary>
    FClient: TAtlasServerToolClient;
    /// <summary>Gesendete Zeilen in ihrer Reihenfolge.</summary>
    FSent: string;
    /// <summary>Gemeldeter Fortschritt, je Meldung „erledigt/geplant “.</summary>
    FProgress: string;
    /// <summary>Gemeldete Ergebnisse, je Meldung „Nummer des Ausgangs:Text “.</summary>
    FAnswers: string;
    /// <summary>Client mit AConfirmed anlegen; er sendet dabei initialize.</summary>
    procedure Connect(AConfirmed: Boolean);
    /// <summary>ALine kommt vom Server an.</summary>
    procedure Reply(const ALine: string);
    /// <summary>Antwort auf initialize; danach ist FSent leer bis auf den Aufruf.</summary>
    procedure Initialized;
  public
    /// <summary>Leert, was der Client gesendet und gemeldet hat.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Client frei und leert die Texte.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der erste Satz meldet Fassung und die Fähigkeit, Rückfragen zu beantworten.</summary>
    [Test]
    procedure StartsWithInitialize;
    /// <summary>Nach der Antwort auf initialize kommt der Aufruf mit Argumenten und Schlüssel für den Fortschritt.
    /// </summary>
    [Test]
    procedure CallsToolAfterInitialize;
    /// <summary>Fortschritt kommt mit erledigten und geplanten Schritten an.</summary>
    [Test]
    procedure ReportsProgress;
    /// <summary>Das Ergebnis kommt genau einmal, auch wenn der Server danach endet.</summary>
    [Test]
    procedure AnswersOnce;
    /// <summary>Ein abgelehnter Aufruf und ein Fehler des Protokolls nennen ihren Grund.</summary>
    [Test]
    procedure FailureCarriesReason;
    /// <summary>Eine bestätigte Aktion beantwortet die Rückfrage mit der ersten Antwort.</summary>
    [Test]
    procedure ConfirmedAnswersFirstOption;
    /// <summary>Ohne Bestätigung lehnt der Client jede Rückfrage ab.</summary>
    [Test]
    procedure UnconfirmedDeclines;
    /// <summary>ping bekommt eine leere Antwort, eine unbekannte Anfrage einen Fehler.</summary>
    [Test]
    procedure AnswersPingRejectsUnknown;
    /// <summary>Abbrechen meldet genau eine Nachricht; das Ergebnis liefert weiter der Server.</summary>
    [Test]
    procedure CancelTellsServerOnce;
    /// <summary>Vor dem Aufruf abgebrochen: Der Client ruft das Werkzeug nicht mehr auf.</summary>
    [Test]
    procedure CancelBeforeCallSkipsTool;
    /// <summary>Endet der Server ohne Antwort, ist der Aufruf getrennt.</summary>
    [Test]
    procedure ServerEndIsDisconnected;
    /// <summary>Nach dem Abbrechen ist jedes Ende ohne Antwort des Werkzeugs ein Abbruch, kein Fehler.</summary>
    [Test]
    [TestCase('Protokollfehler', '{"jsonrpc":"2.0","id":2,"error":{"code":-32800,"message":"cancelled"}}', '~')]
    [TestCase('Werkzeugfehler', '{"jsonrpc":"2.0","id":2,"result":{"isError":true,"content":[]}}', '~')]
    [TestCase('ServerEnde', 'ohne', '~')]
    procedure EndAfterCancelIsCancelled(const AReply: string);
    /// <summary>Zeilen kommen in beliebigen Stücken an, auch mitten in einem Umlaut geteilt.</summary>
    [Test]
    procedure JoinsSplitLines;
  end;

implementation

uses
  Atlas.Tests.LspSessionFake;

const
  cElicit = '{"jsonrpc":"2.0","id":"a7","method":"elicitation/create","params":{"message":"?","requestedSchema":' +
    '{"type":"object","properties":{"answer":{"type":"string","enum":["Ausf\u00FChren","Nein"]}}}}}';

procedure TAtlasServerToolClientTests.Setup;
begin
  FSent := '';
  FProgress := '';
  FAnswers := '';
end;

procedure TAtlasServerToolClientTests.TearDown;
begin
  FClient := nil;
  FConnection := nil;
  Setup;
end;

procedure TAtlasServerToolClientTests.Connect(AConfirmed: Boolean);
var
  mCall: TAtlasServerToolCall;
begin
  mCall := Default(TAtlasServerToolCall);
  mCall.Tool := 'find_breaking_commit';
  mCall.ArgumentsJson := '{"tests":["A.B.C"]}';
  mCall.Confirmed := AConfirmed;
  mCall.OnProgress :=
    procedure(ADone, ATotal: Integer)
    begin
      FProgress := FProgress + Format('%d/%d ', [ADone, ATotal]);
    end;
  mCall.OnDone :=
    procedure(AAnswer: TAtlasServerToolAnswer)
    begin
      FAnswers := FAnswers + Format('%d:%s ', [Ord(AAnswer.Outcome), AAnswer.Text]);
    end;
  FClient := TAtlasServerToolClient.Create(mCall,
    procedure(const ABytes: TBytes)
    begin
      FSent := FSent + TEncoding.UTF8.GetString(ABytes);
    end);
  FConnection := FClient;
end;

procedure TAtlasServerToolClientTests.Reply(const ALine: string);
begin
  TAtlasServerLines.Send(FConnection, ALine);
end;

procedure TAtlasServerToolClientTests.Initialized;
begin
  FSent := '';
  Reply('{"jsonrpc":"2.0","id":1,"result":{"protocolVersion":"2025-06-18"}}');
end;

procedure TAtlasServerToolClientTests.StartsWithInitialize;
begin
  Connect(True);

  Assert.Contains(FSent, '"method":"initialize"');
  Assert.Contains(FSent, '"elicitation":{}');
  Assert.EndsWith(#10, FSent);
  Assert.DoesNotContain(FSent, 'tools/call');
end;

procedure TAtlasServerToolClientTests.CallsToolAfterInitialize;
begin
  Connect(True);

  Initialized;

  Assert.Contains(FSent, '"method":"notifications/initialized"');
  Assert.Contains(FSent, '"method":"tools/call"');
  Assert.Contains(FSent, '"name":"find_breaking_commit","arguments":{"tests":["A.B.C"]},"_meta":{"progressToken":2}');
end;

procedure TAtlasServerToolClientTests.ReportsProgress;
begin
  Connect(True);
  Initialized;

  Reply('{"jsonrpc":"2.0","method":"notifications/progress","params":{"progressToken":2,"progress":1,"total":5}}');
  Reply('{"jsonrpc":"2.0","method":"notifications/progress","params":{"progressToken":2,"progress":2}}');
  Reply('{"jsonrpc":"2.0","method":"notifications/message","params":{"level":"info"}}');

  Assert.AreEqual('1/5 2/0 ', FProgress);
end;

procedure TAtlasServerToolClientTests.AnswersOnce;
begin
  Connect(True);
  Initialized;

  Reply('{"jsonrpc":"2.0","id":2,"result":{"content":[{"type":"text","text":"gefunden"}],"isError":false}}');
  Assert.IsTrue(FConnection.IsClosed);
  FConnection.Close;

  Assert.AreEqual(Format('%d:gefunden ', [Ord(TAtlasServerToolOutcome.Answered)]), FAnswers);
end;

procedure TAtlasServerToolClientTests.FailureCarriesReason;
begin
  Connect(True);
  Initialized;
  Reply('{"jsonrpc":"2.0","id":2,"result":{"content":[{"type":"text","text":"abgeschaltet"}],"isError":true}}');
  Connect(True);
  Reply('{"jsonrpc":"2.0","id":1,"error":{"code":-32602,"message":"unbekannt"}}');

  Assert.AreEqual(Format('%0:d:abgeschaltet %0:d:unbekannt ', [Ord(TAtlasServerToolOutcome.Failed)]), FAnswers);
end;

procedure TAtlasServerToolClientTests.ConfirmedAnswersFirstOption;
begin
  Connect(True);
  Initialized;
  FSent := '';

  Reply(cElicit);

  Assert.Contains(FSent, '"id":"a7"');
  Assert.Contains(FSent, '"action":"accept"');
  Assert.Contains(FSent, 'hren"}');
  Assert.DoesNotContain(FSent, 'Nein');
end;

procedure TAtlasServerToolClientTests.UnconfirmedDeclines;
begin
  Connect(False);
  Initialized;
  FSent := '';

  Reply(cElicit);

  Assert.Contains(FSent, '"action":"decline"');
  Assert.DoesNotContain(FSent, 'content');
end;

procedure TAtlasServerToolClientTests.AnswersPingRejectsUnknown;
begin
  Connect(True);
  FSent := '';

  Reply('{"jsonrpc":"2.0","id":7,"method":"ping"}');
  Assert.Contains(FSent, '"id":7,"result":{}');
  Reply('{"jsonrpc":"2.0","id":8,"method":"roots/list"}');
  Assert.Contains(FSent, '"id":8,"error":{"code":-32601');
end;

procedure TAtlasServerToolClientTests.CancelTellsServerOnce;
begin
  Connect(True);
  Initialized;
  FSent := '';

  FClient.Cancel;
  FClient.Cancel;

  Assert.AreEqual('{"jsonrpc":"2.0","method":"notifications/cancelled","params":{"requestId":2}}'#10, FSent);
  Assert.AreEqual('', FAnswers);
  Reply('{"jsonrpc":"2.0","id":2,"result":{"content":[{"type":"text","text":"abgebrochen"}]}}');
  Assert.AreEqual(Format('%d:abgebrochen ', [Ord(TAtlasServerToolOutcome.Answered)]), FAnswers);
end;

procedure TAtlasServerToolClientTests.CancelBeforeCallSkipsTool;
begin
  Connect(True);

  FClient.Cancel;
  Initialized;

  Assert.AreEqual('', FSent);
  Assert.AreEqual(Format('%d: ', [Ord(TAtlasServerToolOutcome.Cancelled)]), FAnswers);
end;

procedure TAtlasServerToolClientTests.ServerEndIsDisconnected;
begin
  Connect(True);
  Initialized;

  FConnection.CloseWith(Default(TLspCloseInfo));

  Assert.AreEqual(Format('%d: ', [Ord(TAtlasServerToolOutcome.Disconnected)]), FAnswers);
end;

procedure TAtlasServerToolClientTests.EndAfterCancelIsCancelled(const AReply: string);
begin
  Connect(True);
  Initialized;
  FClient.Cancel;

  if AReply <> 'ohne' then
  begin
    Reply(AReply);
  end;
  FConnection.Close;

  Assert.AreEqual(Format('%d: ', [Ord(TAtlasServerToolOutcome.Cancelled)]), FAnswers);
end;

procedure TAtlasServerToolClientTests.JoinsSplitLines;
var
  mBytes: TBytes;
  mIndex: Integer;
begin
  Connect(True);
  Initialized;
  mBytes := TEncoding.UTF8.GetBytes('kein JSON'#13#10 +
    '{"jsonrpc":"2.0","id":2,"result":{"content":[{"type":"text","text":"' + Char($00E4) + '"}]}}'#13#10);

  for mIndex := 0 to High(mBytes) do
  begin
    FConnection.Receive([mBytes[mIndex]], 1);
  end;

  Assert.AreEqual(Format('%d:%s ', [Ord(TAtlasServerToolOutcome.Answered), Char($00E4)]), FAnswers);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasServerToolClientTests);

end.
