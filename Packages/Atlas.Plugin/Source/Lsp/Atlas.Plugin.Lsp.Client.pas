/// <summary>Schlanker LSP-Client für das IDE-Plugin: JSON-RPC, Zuordnung der Antworten zu Anfragen und Warten mit
/// Zeitlimit.</summary>
/// <remarks>
/// Die Content-Length-Rahmung liegt in Atlas.Plugin.Lsp.Internals.Framing (TLspFrameReader). Der Transport ist
/// ausgelagert: Gesendet wird über ASend (fertig gerahmte Bytes), empfangene Bytes kommen über Receive herein, auch in
/// beliebigen Stücken und aus einem anderen Thread. Anfragen des Servers (z. B. window/workDoneProgress/create)
/// beantwortet der Client mit null; Anfragen und Benachrichtigungen gehen außerdem an OnServerMessage (im Lese-Thread,
/// z. B. workspace/diagnostic/refresh, #398). Anfragen, die OnServerRequest übernimmt (z. B. workspace/applyEdit,
/// #397), beantwortet der Empfänger später selbst mit Respond. Teilergebnisse (#616): Request mit AOnPartial schickt
/// einen partialResultToken mit; $/progress zu diesem Token geht an AOnPartial (im Lese-Thread, vor der Antwort),
/// nicht an OnServerMessage. Das Warten auf eine Antwort endet auch beim gemeinsamen Abbruchsignal (TAtlasShutdown,
/// #493), damit beim Entladen kein Thread im Zeitlimit hängt. Für das Statusfeld (#591) merkt sich der Client die
/// Antwortzeiten der letzten 50 Anfragen (AverageMs) und meldet das Ende der Verbindung über OnClosed (etwa wenn der
/// Serverprozess beendet wurde). workspace/diagnostic zählt nicht mit: Der Server hält es absichtlich bis zu 10 s
/// offen (Long-Polling), das Statusfeld meldete sonst dauerhaft "langsam". Ende der Verbindung: CloseInfo nennt die
/// zuletzt gesendete Anfrage, die beim Ende noch offenen und, wenn der Transport sie über CloseWith mitgibt,
/// Exit-Code, Laufzeit und Zeilen auf stderr des Servers. Fehlerantworten: Abbruch, veralteter Stand und abgelehnte
/// Anfrage (-32800 bis -32803) sind Antworten wie andere und kommen als ELspCancelledError bzw. ELspRefusedError; jede
/// andere ist ein Fehler im Server und kommt als ELspResponseError mit Code. Eine beendete Verbindung bleibt
/// ELspClientError.</remarks>
unit Atlas.Plugin.Lsp.Client;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.JSON,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Internals.Framing;

type
  /// <summary>Anfrage oder Benachrichtigung des Servers; läuft im Lese-Thread, AParams gehört dem Client.</summary>
  TLspServerMessageProc = reference to procedure(const AMethod: string; const AParams: TJSONValue);
  /// <summary>Teilergebnis zu einer Anfrage (#616); läuft im Lese-Thread, AValue gehört dem Client.</summary>
  TLspPartialProc = reference to procedure(const AValue: TJSONValue);
  /// <summary>Anfrage des Servers (#397); läuft im Lese-Thread. True: Der Empfänger antwortet später mit
  /// Respond(AId, …), AId gehört dann ihm. False: Der Client antwortet mit null und gibt AId frei.</summary>
  TLspServerRequestFunc = reference to function(const AMethod: string; const AParams: TJSONValue;
    AId: TJSONValue): Boolean;

  /// <summary>Fehler des Clients (Rahmung, Fehlerantwort, Zeitlimit, Abbruch, beendete Verbindung).</summary>
  ELspClientError = Atlas.Plugin.Lsp.Contract.ELspClientError;
  /// <summary>Keine Antwort innerhalb des Zeitlimits.</summary>
  ELspTimeoutError = class(ELspClientError);
  /// <summary>Der Aufrufer oder der Server hat die Anfrage abgebrochen, oder ihr Stand ist veraltet.</summary>
  ELspCancelledError = class(ELspClientError);
  /// <summary>Der Server lehnt die Anfrage begründet ab (RequestFailed); die Meldung nennt den Grund.</summary>
  ELspRefusedError = class(ELspClientError);
  /// <summary>Fehlerantwort des Servers, die auf einen Fehler im Server deutet (etwa InternalError).</summary>
  ELspResponseError = class(ELspClientError)
  private
    FCode: Integer;
  public
    /// <summary>Fehlerantwort mit der Meldung AMessage und dem JSON-RPC-Code ACode.</summary>
    constructor CreateCode(const AMessage: string; ACode: Integer);
    /// <summary>JSON-RPC-Code der Fehlerantwort.</summary>
    property Code: Integer read FCode;
  end;

  /// <summary>Ringpuffer der Antwortzeiten der letzten cSamples Anfragen (#591); nicht threadsicher, TLspClient
  /// sperrt.</summary>
  TLspResponseTimes = record
  public const
    cSamples = 50;
  private
    FTimes: array[0..cSamples - 1] of Int64;
    FCount: Integer;
    FNext: Integer;
  public
    /// <summary>Nimmt eine Antwortzeit auf; die älteste fällt heraus, wenn cSamples erreicht sind.</summary>
    procedure Add(AMilliseconds: Int64);
    /// <summary>Mittelwert der gemerkten Zeiten, 0 ohne Zeiten; ASamples ist ihre Anzahl.</summary>
    function Average(out ASamples: Integer): Double;
    /// <summary>Geht die Antwortzeit von AMethod in den Durchschnitt ein? Nicht bei Long-Polling.</summary>
    class function Counts(const AMethod: string): Boolean; static;
  end;

  TLspClient = class
  private type
    TPending = class
    public
      Method: string;
      Done: TEvent;
      Result: TJSONValue;
      Error: string;
      /// <summary>Error stammt aus einer Fehlerantwort (sonst: Verbindung beendet); ErrorCode deren Code.
      /// </summary>
      Answered: Boolean;
      ErrorCode: Integer;
      /// <summary>Wartende Anfrage mit nicht gesetztem Ereignis Done.</summary>
      constructor Create;
      destructor Destroy; override;
    end;
  private
    FSend: TLspSendProc;
    FLock: TObject;
    FPending: TDictionary<Integer, TPending>;
    FPartials: TDictionary<string, TLspPartialProc>;
    FNextId: Integer;
    FNextPartial: Integer;
    FReader: TLspFrameReader;
    FClosed: Boolean;
    FLastMethod: string;
    FCloseInfo: TLspCloseInfo;
    FOnServerMessage: TLspServerMessageProc;
    FOnServerRequest: TLspServerRequestFunc;
    FOnClosed: TProc;
    FTimes: TLspResponseTimes;
    /// <summary>Rahmt AText mit Content-Length und schickt ihn über ASend.</summary>
    procedure SendText(const AText: string);
    /// <summary>$/cancelRequest für eine Anfrage, auf die der Client nicht mehr wartet.</summary>
    procedure CancelOnServer(AId: Integer);
    /// <summary>Verarbeitet eine vollständige Nachricht: Antwort, Teilergebnis, Benachrichtigung oder Anfrage des
    /// Servers.</summary>
    procedure HandleMessage(const AText: string);
    /// <summary>$/progress zu einem Token aus Request mit Teilergebnissen; False, wenn es keines ist.</summary>
    function HandlePartial(AMessage: TJSONObject): Boolean;
    /// <summary>Sendet die Anfrage und wartet auf die Antwort, bis zum Zeitlimit oder bis ACancelled
    /// abbricht.</summary>
    function DoRequest(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Cardinal;
      const ACancelled: TFunc<Boolean>): TJSONValue;
  public const
    /// <summary>So oft fragt Request mit Abbruch nach, ob abgebrochen wurde.</summary>
    cCancelPollMs = 100;
  public
    /// <summary>Client, der fertig gerahmte Bytes über ASend schickt.</summary>
    constructor Create(const ASend: TLspSendProc);
    destructor Destroy; override;
    /// <summary>
    /// Sendet eine Anfrage und wartet auf die Antwort. Übernimmt AParams.
    /// Liefert das Ergebnis (nil bei null), der Aufrufer gibt es frei.
    /// Löst ELspClientError bei Fehlerantwort, Zeitüberschreitung oder beendeter Verbindung aus.
    /// </summary>
    function Request(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Cardinal): TJSONValue; overload;
    /// <summary>Ausnahme für eine beendete Verbindung, zum Auslösen.</summary>
    class function ClosedError: ELspClientError; static;
    /// <summary>Wie oben, abbrechbar (#1351): Meldet ACancelled True, schickt der Client $/cancelRequest und löst
    /// ELspClientError aus, ohne auf die Antwort zu warten.</summary>
    function RequestCancellable(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Cardinal;
      const ACancelled: TFunc<Boolean>): TJSONValue;
    /// <summary>Wie oben mit Teilergebnissen (#616): AParams muss ein Objekt sein; es bekommt einen
    /// partialResultToken. AOnPartial läuft im Lese-Thread für jedes Teilergebnis vor der Antwort.</summary>
    function Request(const AMethod: string; AParams: TJSONObject; ATimeoutMs: Cardinal;
      const AOnPartial: TLspPartialProc): TJSONValue; overload;
    /// <summary>Sendet eine Benachrichtigung. Übernimmt AParams.</summary>
    procedure Notify(const AMethod: string; AParams: TJSONValue);
    /// <summary>Antwort auf eine Anfrage des Servers, die OnServerRequest übernommen hat; übernimmt AId und
    /// AResult (nil = null). Ohne Wirkung nach Close.</summary>
    procedure Respond(AId, AResult: TJSONValue);
    /// <summary>Empfangene Bytes vom Server; threadsicher.</summary>
    procedure Receive(const ABytes: TBytes; ACount: Integer);
    /// <summary>Verbindung beendet: Wartende Anfragen schlagen fehl, neue auch.</summary>
    procedure Close;
    /// <summary>Wie Close, mit den Angaben des Transports zum Ende des Servers (Exit-Code, Laufzeit, stderr).
    /// Nur das erste Close zählt.</summary>
    procedure CloseWith(const AInfo: TLspCloseInfo);
    /// <summary>Angaben zum Ende der Verbindung; leer, solange sie offen ist.</summary>
    function CloseInfo: TLspCloseInfo;
    /// <summary>Antwortzeit einer Anfrage merken; Request ruft das selbst (öffentlich für Tests).</summary>
    procedure AddResponseTime(AMilliseconds: Int64);
    /// <summary>Mittlere Antwortzeit der letzten TLspResponseTimes.cSamples Anfragen in ms; ASamples = deren
    /// Anzahl.</summary>
    function AverageMs(out ASamples: Integer): Double;
    /// <summary>Ist die Verbindung beendet?</summary>
    property Closed: Boolean read FClosed;
    /// <summary>Einmal beim Schließen der Verbindung, im Thread des Schließenden (Lese-Thread bei
    /// beendetem Prozess).</summary>
    property OnClosed: TProc read FOnClosed write FOnClosed;
    /// <summary>Vor dem ersten Receive setzen.</summary>
    property OnServerMessage: TLspServerMessageProc read FOnServerMessage write FOnServerMessage;
    /// <summary>Vor dem ersten Receive setzen.</summary>
    property OnServerRequest: TLspServerRequestFunc read FOnServerRequest write FOnServerRequest;
  end;

  /// <summary>Clientseite für den Transport (IAtlasLspConnection, #1443): besitzt den TLspClient und gibt ihn mit
  /// sich frei. Der Transport (TLspServerProcess) hält die einzige Referenz; wer den Client braucht, merkt ihn sich
  /// beim Anlegen (TAtlasLspConnect).</summary>
  TLspClientConnection = class(TInterfacedObject, IAtlasLspConnection)
  private
    FClient: TLspClient;
  public
    /// <summary>Clientseite, deren Client über ASend schickt.</summary>
    constructor Create(const ASend: TLspSendProc);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Receive(const ABytes: TBytes; ACount: Integer);
    /// <inheritdoc/>
    procedure CloseWith(const AInfo: TLspCloseInfo);
    /// <inheritdoc/>
    procedure Close;
    /// <inheritdoc/>
    function IsClosed: Boolean;
    /// <summary>Für TAtlasLspConnect: neue Clientseite mit ASend; AClient ist ihr Client (gehört ihr).</summary>
    class function Open(const ASend: TLspSendProc; out AClient: TLspClient): IAtlasLspConnection; static;
    /// <summary>Client der Verbindung; gehört ihr.</summary>
    property Client: TLspClient read FClient;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.Plugin.Localization.Language,
  Atlas.Plugin.Diagnostics.Guard;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TClientText = (ErrorResponseFromTheServer, ConnectionToTheServerHas, Cancelled, NoAnswerToAtlasIs,
    NoAnswerToWithinMs);
{$SCOPEDENUMS OFF}

const
  // Fehlercodes nach LSP, die eine Antwort und keinen Fehler im Server bedeuten.
  cLspRequestCancelled = -32800;
  cLspContentModified = -32801;
  cLspServerCancelled = -32802;
  cLspRequestFailed = -32803;
  cTexts: array[TClientText] of TAtlasUiText = (
    (De: 'Fehlerantwort des Servers'; En: 'Error response from the server'),
    (De: 'Verbindung zum Server ist beendet'; En: 'Connection to the server has ended'),
    (De: '%s abgebrochen'; En: '%s cancelled'),
    (De: 'Keine Antwort auf %s: Atlas wird beendet'; En: 'No answer to %s: Atlas is shutting down'),
    (De: 'Keine Antwort auf %s innerhalb von %d ms'; En: 'No answer to %s within %d ms'));

type
  /// <summary>Ablauf einer Anfrage aus TLspClient.DoRequest: anmelden, senden, auf die Antwort warten,
  /// auswerten und abmelden.</summary>
  TLspRequestRun = class
  private
    FClient: TLspClient;
    FPending: TLspClient.TPending;
    FId: Integer;
    FMethod: string;
    FTimeoutMs: Cardinal;
    FCancelled: TFunc<Boolean>;
    procedure Register(AParams: TJSONValue);
    procedure Unregister;
    function WaitSliced: TWaitResult;
    function Wait: TWaitResult;
    procedure Check(AWait: TWaitResult; AElapsedMs: Int64);
    /// <summary>Fehler aus FPending als passende Ausnahme (siehe Kopf der Unit).</summary>
    procedure RaiseError;
  public
    constructor Create(AClient: TLspClient; const AMethod: string; ATimeoutMs: Cardinal;
      const ACancelled: TFunc<Boolean>);
    destructor Destroy; override;
    /// <summary>Sendet die Anfrage mit AParams (gehen in jedem Fall in den Besitz des Ablaufs über) und liefert
    /// das Ergebnis; ELspClientError bei Fehlerantwort, Zeitlimit, Abbruch oder beendeter Verbindung.</summary>
    function Execute(AParams: TJSONValue): TJSONValue;
  end;

/// <summary>JSON-RPC-Nachricht mit jsonrpc, id (nur wenn AId > 0), method und params (AParams geht in die
/// Nachricht über).</summary>
function MessageText(AId: Integer; const AMethod: string; AParams: TJSONValue): string;
var
  mMessage: TJSONObject;
begin
  mMessage := TJSONObject.Create;
  try
    mMessage.AddPair('jsonrpc', '2.0');
    if AId > 0 then
    begin
      mMessage.AddPair('id', TJSONNumber.Create(AId));
    end;
    mMessage.AddPair('method', AMethod);
    if AParams <> nil then
    begin
      mMessage.AddPair('params', AParams);
    end;
    Result := mMessage.ToJSON;
  finally
    mMessage.Free;
  end;
end;

/// <summary>Antwort mit result null auf die Anfrage mit AId (AId bleibt beim Aufrufer).</summary>
function NullReplyText(AId: TJSONValue): string;
var
  mReply: TJSONObject;
begin
  mReply := TJSONObject.Create;
  try
    mReply.AddPair('jsonrpc', '2.0');
    mReply.AddPair('id', TJSONValue(AId.Clone));
    mReply.AddPair('result', TJSONNull.Create);
    Result := mReply.ToJSON;
  finally
    mReply.Free;
  end;
end;

/// <summary>Gibt die Anfrage AMessage an OnServerRequest; True, wenn der Empfänger sie übernommen hat und
/// später selbst antwortet.</summary>
function OfferServerRequest(AClient: TLspClient; AMessage: TJSONObject; AIdValue: TJSONValue): Boolean;
var
  mIdCopy: TJSONValue;
begin
  Result := False;
  if not Assigned(AClient.FOnServerRequest) then
  begin
    Exit;
  end;
  mIdCopy := TJSONValue(AIdValue.Clone);
  try
    Result := AClient.FOnServerRequest(AMessage.GetValue<string>('method', ''), AMessage.GetValue('params'), mIdCopy);
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('LSP: Fehler im Empfänger: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      Result := False;
    end;
  end;
  if not Result then
  begin
    mIdCopy.Free;
  end;
end;

/// <summary>Anfrage oder Benachrichtigung des Servers: Teilergebnis, OnServerMessage und bei Anfragen
/// OnServerRequest oder eine Antwort mit null, damit der Server nicht wartet.</summary>
procedure HandleServerMessage(AClient: TLspClient; AMessage: TJSONObject; AIdValue: TJSONValue);
begin
  if (AIdValue = nil) and AClient.HandlePartial(AMessage) then
  begin
    Exit;
  end;
  if Assigned(AClient.FOnServerMessage) then
    try
      AClient.FOnServerMessage(AMessage.GetValue<string>('method', ''), AMessage.GetValue('params'));
    except
      // Ein Fehler im Empfänger darf den Lese-Thread nicht beenden.
      on E: Exception do
      begin
        TAtlasGuard.Log('LSP: Fehler im Empfänger: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      end;
    end;
  if (AIdValue <> nil) and not OfferServerRequest(AClient, AMessage, AIdValue) then
  begin
    AClient.SendText(NullReplyText(AIdValue));
  end;
end;

/// <summary>Antwort auf die eigene Anfrage AId: Ergebnis oder Fehler an die wartende Anfrage geben.</summary>
procedure AnswerPending(AClient: TLspClient; AMessage: TJSONObject; AId: Integer);
var
  mPending: TLspClient.TPending;
  mResultValue, mErrorValue: TJSONValue;
begin
  TMonitor.Enter(AClient.FLock);
  try
    if not AClient.FPending.TryGetValue(AId, mPending) then
    begin
      Exit;
    end;
    mErrorValue := AMessage.GetValue('error');
    mResultValue := AMessage.GetValue('result');
    if mErrorValue is TJSONObject then
    begin
      mPending.Error := TJSONObject(mErrorValue).GetValue<string>('message',
        cTexts[TClientText.ErrorResponseFromTheServer].Text);
      mPending.Answered := True;
      mPending.ErrorCode := TJSONObject(mErrorValue).GetValue<Integer>('code', 0);
    end
    else if (mResultValue <> nil) and not (mResultValue is TJSONNull) then
    begin
      mPending.Result := TJSONValue(mResultValue.Clone);
    end;
    mPending.Done.SetEvent;
  finally
    TMonitor.Exit(AClient.FLock);
  end;
end;

{ TLspRequestRun }

constructor TLspRequestRun.Create(AClient: TLspClient; const AMethod: string; ATimeoutMs: Cardinal;
  const ACancelled: TFunc<Boolean>);
begin
  inherited Create;
  FClient := AClient;
  FMethod := AMethod;
  FTimeoutMs := ATimeoutMs;
  FCancelled := ACancelled;
  FPending := TLspClient.TPending.Create;
  FPending.Method := AMethod;
end;

destructor TLspRequestRun.Destroy;
begin
  FPending.Free;
  inherited;
end;

procedure TLspRequestRun.Register(AParams: TJSONValue);
begin
  TMonitor.Enter(FClient.FLock);
  try
    if FClient.FClosed then
    begin
      AParams.Free;
      raise TLspClient.ClosedError;
    end;
    Inc(FClient.FNextId);
    FId := FClient.FNextId;
    FClient.FPending.Add(FId, FPending);
    if TLspResponseTimes.Counts(FMethod) then
    begin
      FClient.FLastMethod := FMethod;
    end;
  finally
    TMonitor.Exit(FClient.FLock);
  end;
end;

procedure TLspRequestRun.Unregister;
begin
  TMonitor.Enter(FClient.FLock);
  try
    FClient.FPending.Remove(FId);
  finally
    TMonitor.Exit(FClient.FLock);
  end;
end;

function TLspRequestRun.WaitSliced: TWaitResult;
var
  mSlice, mWaited: Cardinal;
begin
  // In Scheiben warten, damit „Abbrechen“ nicht bis zum Zeitlimit hängt.
  mWaited := 0;
  repeat
    mSlice := TLspClient.cCancelPollMs;
    if FTimeoutMs - mWaited < mSlice then
    begin
      mSlice := FTimeoutMs - mWaited;
    end;
    Result := TAtlasShutdown.WaitFor(FPending.Done, mSlice);
    Inc(mWaited, mSlice);
    if (Result = wrTimeout) and FCancelled() then
    begin
      FClient.CancelOnServer(FId);
      raise ELspCancelledError.CreateFmt(cTexts[TClientText.Cancelled].Text, [FMethod]);
    end;
  until (Result <> wrTimeout) or (mWaited >= FTimeoutMs);
end;

function TLspRequestRun.Wait: TWaitResult;
begin
  if Assigned(FCancelled) then
  begin
    Result := WaitSliced;
  end
  else
  begin
    Result := TAtlasShutdown.WaitFor(FPending.Done, FTimeoutMs);
  end;
end;

procedure TLspRequestRun.Check(AWait: TWaitResult; AElapsedMs: Int64);
var
  mCounts: Boolean;
begin
  mCounts := TLspResponseTimes.Counts(FMethod);
  case AWait of
    wrSignaled:
      // Beendete Verbindung ist keine Antwort und zählt nicht.
      if not FClient.FClosed and mCounts then
      begin
        FClient.AddResponseTime(AElapsedMs);
      end;
    wrAbandoned:
      raise ELspClientError.CreateFmt(cTexts[TClientText.NoAnswerToAtlasIs].Text, [FMethod]);
  else
    begin
      if mCounts then
      begin
        FClient.AddResponseTime(FTimeoutMs);
      end;
      // Sonst rechnet der Server weiter, während schon die nächste Anfrage kommt (CPU-Last).
      FClient.CancelOnServer(FId);
      raise ELspTimeoutError.CreateFmt(cTexts[TClientText.NoAnswerToWithinMs].Text, [FMethod, FTimeoutMs]);
    end;
  end;
end;

function TLspRequestRun.Execute(AParams: TJSONValue): TJSONValue;
var
  mText: string;
  mWatch: TStopwatch;
begin
  Register(AParams);
  mText := MessageText(FId, FMethod, AParams);
  try
    mWatch := TStopwatch.StartNew;
    FClient.SendText(mText);
    Check(Wait, mWatch.ElapsedMilliseconds);
  finally
    Unregister;
  end;
  // Eine Fehlerantwort darf ohne Meldung kommen; sie ist trotzdem kein Ergebnis.
  if FPending.Answered or (FPending.Error <> '') then
  begin
    RaiseError;
  end;
  Result := FPending.Result;
  FPending.Result := nil;
end;

procedure TLspRequestRun.RaiseError;
begin
  if not FPending.Answered then
  begin
    raise ELspClientError.Create(FPending.Error);
  end;
  case FPending.ErrorCode of
    cLspRequestCancelled, cLspContentModified, cLspServerCancelled:
      raise ELspCancelledError.Create(FPending.Error);
    cLspRequestFailed:
      raise ELspRefusedError.Create(FPending.Error);
  end;
  raise ELspResponseError.CreateCode(FPending.Error, FPending.ErrorCode);
end;

{ ELspResponseError }

constructor ELspResponseError.CreateCode(const AMessage: string; ACode: Integer);
begin
  inherited Create(AMessage);
  FCode := ACode;
end;

{ TLspClient.TPending }

constructor TLspClient.TPending.Create;
begin
  inherited Create;
  Done := TEvent.Create(nil, True, False, '');
end;

destructor TLspClient.TPending.Destroy;
begin
  Result.Free;
  Done.Free;
  inherited;
end;

{ TLspClient }

class function TLspClient.ClosedError: ELspClientError;
begin
  Result := ELspClientError.Create(cTexts[TClientText.ConnectionToTheServerHas].Text);
end;

constructor TLspClient.Create(const ASend: TLspSendProc);
begin
  inherited Create;
  FSend := ASend;
  FLock := TObject.Create;
  FPending := TDictionary<Integer, TPending>.Create;
  FPartials := TDictionary<string, TLspPartialProc>.Create;
  FReader := TLspFrameReader.Create;
end;

destructor TLspClient.Destroy;
begin
  Close;
  FReader.Free;
  FPartials.Free;
  FPending.Free;
  FLock.Free;
  inherited;
end;

procedure TLspClient.SendText(const AText: string);
begin
  FSend(TLspFrameReader.Frame(AText));
end;

procedure TLspClient.CancelOnServer(AId: Integer);
begin
  try
    Notify('$/cancelRequest', TJSONObject.Create.AddPair('id', TJSONNumber.Create(AId)));
  except
    // Abbruch ist ein Hinweis an den Server; scheitert das Senden, bleibt es bei der Zeitüberschreitung.
    on ELspClientError do
      ;
  end;
end;

procedure TLspClient.HandleMessage(const AText: string);
var
  mValue: TJSONValue;
  mMessage: TJSONObject;
  mIdValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(AText);
  try
    if mValue is TJSONObject then
    begin
      mMessage := TJSONObject(mValue);
      mIdValue := mMessage.GetValue('id');
      if mMessage.GetValue('method') <> nil then
      begin
        HandleServerMessage(Self, mMessage, mIdValue);
      end
      else if mIdValue is TJSONNumber then
      begin
        AnswerPending(Self, mMessage, TJSONNumber(mIdValue).AsInt);
      end;
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>Name der Anfrage im Diagnose-Fenster: bei workspace/executeCommand mit dem Befehl
/// (2.0-stable: alle Serverbefehle standen in einer Zeile, ohne zu zeigen, welcher scheitert).</summary>
function RequestLabel(const AMethod: string; AParams: TJSONValue): string;
var
  mCommand: string;
begin
  Result := AMethod;
  if (AMethod = 'workspace/executeCommand') and (AParams is TJSONObject) and
    TJSONObject(AParams).TryGetValue<string>('command', mCommand) then
  begin
    Result := AMethod + ' ' + mCommand;
  end;
end;

function TLspClient.HandlePartial(AMessage: TJSONObject): Boolean;
var
  mParams, mToken: TJSONValue;
  mPartial: TLspPartialProc;
begin
  Result := False;
  if AMessage.GetValue<string>('method', '') <> '$/progress' then
  begin
    Exit;
  end;
  mParams := AMessage.GetValue('params');
  if not (mParams is TJSONObject) then
  begin
    Exit;
  end;
  mToken := TJSONObject(mParams).GetValue('token');
  if not (mToken is TJSONString) then
  begin
    Exit;
  end;
  TMonitor.Enter(FLock);
  try
    if not FPartials.TryGetValue(TJSONString(mToken).Value, mPartial) then
    begin
      Exit;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
  Result := True;
  try
    mPartial(TJSONObject(mParams).GetValue('value'));
  except
    // Ein Fehler im Empfänger darf den Lese-Thread nicht beenden.
    on E: Exception do
    begin
      TAtlasGuard.Log('LSP: Fehler im Empfänger: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
    end;
  end;
end;


function TLspClient.DoRequest(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Cardinal;
  const ACancelled: TFunc<Boolean>): TJSONValue;
var
  mRun: TLspRequestRun;
begin
  mRun := TLspRequestRun.Create(Self, AMethod, ATimeoutMs, ACancelled);
  try
    Result := mRun.Execute(AParams);
  finally
    mRun.Free;
  end;
end;


function TLspClient.Request(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Cardinal): TJSONValue;
begin
  Result := RequestCancellable(AMethod, AParams, ATimeoutMs, nil);
end;

function TLspClient.RequestCancellable(const AMethod: string; AParams: TJSONValue; ATimeoutMs: Cardinal;
  const ACancelled: TFunc<Boolean>): TJSONValue;
var
  mWatch: TStopwatch;
  mOutcome: TAtlasRequestOutcome;
  mLabel: string;
begin
  if not TAtlasPluginTimings.Enabled then
  begin
    Exit(DoRequest(AMethod, AParams, ATimeoutMs, ACancelled));
  end;
  // Diagnose-Fenster, Reiter „Server“: Dauer und Ausgang jeder Anfrage. Der Name vorher: DoRequest übernimmt
  // AParams.
  mLabel := RequestLabel(AMethod, AParams);
  mWatch := TStopwatch.StartNew;
  mOutcome := TAtlasRequestOutcome.Failed;
  try
    try
      Result := DoRequest(AMethod, AParams, ATimeoutMs, ACancelled);
      mOutcome := TAtlasRequestOutcome.Done;
    except
      on ELspTimeoutError do
      begin
        mOutcome := TAtlasRequestOutcome.TimedOut;
        raise;
      end;
      on ELspCancelledError do
      begin
        mOutcome := TAtlasRequestOutcome.Cancelled;
        raise;
      end;
    end;
  finally
    TAtlasPluginTimings.NoteRequest(mLabel, mWatch.Elapsed.TotalMilliseconds, mOutcome);
  end;
end;

function TLspClient.Request(const AMethod: string; AParams: TJSONObject; ATimeoutMs: Cardinal;
  const AOnPartial: TLspPartialProc): TJSONValue;
var
  mToken: string;
begin
  if not Assigned(AOnPartial) then
  begin
    Exit(Request(AMethod, AParams, ATimeoutMs));
  end;
  TMonitor.Enter(FLock);
  try
    Inc(FNextPartial);
    mToken := 'atlas-partial-' + IntToStr(FNextPartial);
    FPartials.Add(mToken, AOnPartial);
  finally
    TMonitor.Exit(FLock);
  end;
  try
    AParams.AddPair('partialResultToken', mToken);
    Result := Request(AMethod, AParams, ATimeoutMs);
  finally
    TMonitor.Enter(FLock);
    try
      FPartials.Remove(mToken);
    finally
      TMonitor.Exit(FLock);
    end;
  end;
end;

procedure TLspClient.Notify(const AMethod: string; AParams: TJSONValue);
var
  mText: string;
begin
  mText := MessageText(0, AMethod, AParams);
  if not FClosed then
  begin
    SendText(mText);
  end;
end;

procedure TLspClient.Respond(AId, AResult: TJSONValue);
var
  mReply: TJSONObject;
  mText: string;
begin
  mReply := TJSONObject.Create;
  try
    mReply.AddPair('jsonrpc', '2.0');
    mReply.AddPair('id', AId);
    if AResult = nil then
    begin
      mReply.AddPair('result', TJSONNull.Create);
    end
    else
    begin
      mReply.AddPair('result', AResult);
    end;
    mText := mReply.ToJSON;
  finally
    mReply.Free;
  end;
  if not FClosed then
  begin
    SendText(mText);
  end;
end;

procedure TLspClient.Receive(const ABytes: TBytes; ACount: Integer);
var
  mMessages: TList<string>;
  mText: string;
begin
  mMessages := TList<string>.Create;
  try
    TMonitor.Enter(FLock);
    try
      FReader.Append(ABytes, ACount);
      mText := '';
      while FReader.TakeMessage(mText) do
      begin
        if mText <> '' then
        begin
          mMessages.Add(mText);
          mText := '';
        end;
      end;
    finally
      TMonitor.Exit(FLock);
    end;
    // Außerhalb der Sperre: HandleMessage sperrt selbst und sendet ggf.
    for mText in mMessages do
    begin
      HandleMessage(mText);
    end;
  finally
    mMessages.Free;
  end;
end;

procedure TLspClient.Close;
begin
  CloseWith(Default(TLspCloseInfo));
end;

procedure TLspClient.CloseWith(const AInfo: TLspCloseInfo);
var
  mPending: TPending;
  mWasOpen: Boolean;
  mHandler: TProc;
begin
  TMonitor.Enter(FLock);
  try
    mWasOpen := not FClosed;
    FClosed := True;
    if mWasOpen then
    begin
      FCloseInfo := AInfo;
      FCloseInfo.LastMethod := FLastMethod;
      FCloseInfo.OpenMethods := nil;
      for mPending in FPending.Values do
      begin
        if TLspResponseTimes.Counts(mPending.Method) then
        begin
          FCloseInfo.OpenMethods := FCloseInfo.OpenMethods + [mPending.Method];
        end;
      end;
    end;
    for mPending in FPending.Values do
    begin
      mPending.Error := cTexts[TClientText.ConnectionToTheServerHas].Text;
      mPending.Done.SetEvent;
    end;
    mHandler := FOnClosed;
  finally
    TMonitor.Exit(FLock);
  end;
  if mWasOpen and Assigned(mHandler) then
    try
      mHandler();
    except
      // Ein Fehler im Empfänger darf das Schließen nicht abbrechen.
      on E: Exception do
      begin
        TAtlasGuard.Log('LSP: Fehler beim Schließen: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      end;
    end;
end;

function TLspClient.CloseInfo: TLspCloseInfo;
begin
  TMonitor.Enter(FLock);
  try
    Result := FCloseInfo;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TLspClient.AddResponseTime(AMilliseconds: Int64);
begin
  TMonitor.Enter(FLock);
  try
    FTimes.Add(AMilliseconds);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TLspClient.AverageMs(out ASamples: Integer): Double;
begin
  TMonitor.Enter(FLock);
  try
    Result := FTimes.Average(ASamples);
  finally
    TMonitor.Exit(FLock);
  end;
end;

{ TLspResponseTimes }

procedure TLspResponseTimes.Add(AMilliseconds: Int64);
begin
  FTimes[FNext] := AMilliseconds;
  FNext := (FNext + 1) mod cSamples;
  if FCount < cSamples then
  begin
    Inc(FCount);
  end;
end;

function TLspResponseTimes.Average(out ASamples: Integer): Double;
var
  mIndex: Integer;
  mSum: Int64;
begin
  ASamples := FCount;
  mSum := 0;
  for mIndex := 0 to FCount - 1 do
  begin
    Inc(mSum, FTimes[mIndex]);
  end;
  Result := 0;
  if ASamples > 0 then
  begin
    Result := mSum / ASamples;
  end;
end;

class function TLspResponseTimes.Counts(const AMethod: string): Boolean;
begin
  Result := not SameText(AMethod, 'workspace/diagnostic');
end;

{ TLspClientConnection }

constructor TLspClientConnection.Create(const ASend: TLspSendProc);
begin
  inherited Create;
  FClient := TLspClient.Create(ASend);
end;

destructor TLspClientConnection.Destroy;
begin
  FClient.Free;
  inherited;
end;

procedure TLspClientConnection.Receive(const ABytes: TBytes; ACount: Integer);
begin
  FClient.Receive(ABytes, ACount);
end;

procedure TLspClientConnection.CloseWith(const AInfo: TLspCloseInfo);
begin
  FClient.CloseWith(AInfo);
end;

procedure TLspClientConnection.Close;
begin
  FClient.Close;
end;

function TLspClientConnection.IsClosed: Boolean;
begin
  Result := FClient.Closed;
end;

class function TLspClientConnection.Open(const ASend: TLspSendProc; out AClient: TLspClient): IAtlasLspConnection;
var
  mConnection: TLspClientConnection;
begin
  mConnection := TLspClientConnection.Create(ASend);
  AClient := mConnection.Client;
  Result := mConnection;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Lsp.Client', cTexts);

end.
