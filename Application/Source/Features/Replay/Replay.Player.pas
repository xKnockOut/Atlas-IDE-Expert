/// <summary>Absturzfall nachstellen (AtlasServer --replay): spielt die Nachrichten eines Falls in einen eigenen Server
/// ein.</summary>
/// <remarks>
/// Hosted-Feature Replay: Absturzfall nachstellen (AtlasServer --replay
/// &lt;anfrage.json&gt;, #1355). Ein Server läuft im eigenen Prozess gegen einen
/// Transport, der die Nachrichten des Falls einspielt (den vollständigen Server
/// TServerComposition legt Shell.ReplayServer an, Tests einen eigenen):
///   initialize, initialized, didOpen mit dem Schnappschuss, die Anfrage des
///   Falls, nach ihrer Antwort shutdown und exit.
/// Ort der Datei:
/// - Original (Vorgabe, wenn die Datei des Falls noch existiert): dieselbe Uri
///   und dieselben Parameter von initialize wie beim Absturz (Projekte und
///   Ordner auf diesem Rechner); der Puffer kommt aus dem Schnappschuss.
/// - Isoliert (sonst, und immer für die Testunits aus Tools/New-CrashTest.ps1):
///   Schnappschuss und atlas.json in einem eigenen Ordner unter %TEMP%, die
///   Uri der Anfrage zeigt dorthin, initialize nennt nur diesen Ordner.
/// settings.json kommt in beiden Fällen aus dem Fall (Zugangsdaten sind dort
/// schon entfernt), nicht vom Benutzer. Vor der Anfrage wartet der Transport,
/// bis die Indizierung ruht ($/progress ohne offene Vorgänge für cSettleQuietMs,
/// höchstens cSettleMaxMs).
/// Ergebnis: „reproduziert“, wenn die Antwort wieder ein interner Fehler mit
/// derselben Ausnahmeklasse ist (beim Watchdog-Fall: wieder RequestCancelled
/// wegen des Zeitlimits), sonst „nicht reproduziert“. Der Server sichert beim
/// Nachstellen keine eigenen Fälle und überspringt nichts.
/// Ausgabe nur über den Logger (stderr, Shell.ReplayServer), nie auf stdout.</remarks>
unit Replay.Player;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Diagnostics.CrashCase,
  Replay.Contract;

type
{$SCOPEDENUMS ON}
  TReplayOutcome = (Reproduced, NotReproduced, Unreadable);
  TReplayPlace = (Automatic, Isolated);
{$SCOPEDENUMS OFF}

  /// <summary>Lässt einen Server gegen ATransport laufen, bis die Eingabe endet; settings.json aus ASettingsFile,
  /// ohne eigene Absturzfälle.</summary>
  TReplayServer = reference to procedure(const ATransport: IJsonRpcTransport; const ALogger: ILogger;
    const ASettingsFile: string);

  TReplayResult = record
    Outcome: TReplayOutcome;
    /// <summary>Antwort des Servers bzw. Grund, kurz.</summary>
    Detail: string;
    /// <summary>Lief der Fall mit der Uri und den Projekten des Absturzes?</summary>
    Original: Boolean;
    /// <summary>„reproduziert: …“ bzw. „nicht reproduziert: …“.</summary>
    function Text: string;
  end;

  TReplayPlayer = class
  public const
    cSettleQuietMs = 1500;
    cSettleMaxMs = 120000;
    /// <summary>So lange wartet das Nachstellen höchstens auf die Antwort (ohne Zeitlimit im Fall).</summary>
    cAnswerMs = 60000;
    cExitReproduced = 1;
    cExitNotReproduced = 0;
    cExitUnreadable = 2;
    /// <summary>id der nachgestellten Anfrage; der Transport erkennt daran ihre Antwort.</summary>
    cRequestId = 'atlas-replay';
  public
    /// <summary>Spielt ACase mit AServer nach; ALogger bekommt die Meldungen des Servers.</summary>
    class function Run(const ACase: TCrashCase; APlace: TReplayPlace; const ALogger: ILogger;
      const AServer: TReplayServer; const ANewTransport: TReplayTransportFactory): TReplayResult; overload; static;
    /// <summary>Liest anfrage.json und spielt den Fall nach.</summary>
    class function Run(const AFileName: string; const ALogger: ILogger; const AServer: TReplayServer;
      const ANewTransport: TReplayTransportFactory): TReplayResult; overload; static;
    /// <summary>Exit-Code der Kommandozeile zum Ergebnis.</summary>
    class function ExitCodeOf(const AResult: TReplayResult): Integer; static;
    /// <summary>Ist AResponse die Antwort, die den Absturz von ACase wiederholt?</summary>
    class function Reproduces(const ACase: TCrashCase; const AResponse: TJSONObject; out ADetail: string): Boolean;
      static;
  end;

implementation

uses
  System.Classes,
  System.SyncObjs,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.JsonRpc.Messages,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Atlas.Text.Files;

type
{$SCOPEDENUMS ON}
  TReplayText = (Original, Isolated, Reproduced, NotReproduced, Unreadable, NoAnswer, NoError, Error);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TReplayText] of TAtlasText = (
    (De: 'mit den Projekten des Absturzes'; En: 'with the projects of the crash'),
    (De: 'isoliert'; En: 'isolated'),
    (De: 'reproduziert (%s): %s'; En: 'reproduced (%s): %s'),
    (De: 'nicht reproduziert (%s): %s'; En: 'not reproduced (%s): %s'),
    (De: 'Fall nicht lesbar: %s'; En: 'Case not readable: %s'),
    (De: 'keine Antwort'; En: 'no answer'),
    (De: 'Antwort ohne Fehler'; En: 'answer without error'),
    (De: 'Fehler %d: %s'; En: 'Error %d: %s'));

const
  cRequestId = TReplayPlayer.cRequestId;
  cInitializeId = 'atlas-replay-initialize';
  cShutdownId = 'atlas-replay-shutdown';

{ TReplayResult }

function TReplayResult.Text: string;
var
  mPlace: string;
begin
  if Original then
  begin
    mPlace := cTexts[TReplayText.Original].Text;
  end
  else
  begin
    mPlace := cTexts[TReplayText.Isolated].Text;
  end;
  case Outcome of
    TReplayOutcome.Reproduced:
      Result := cTexts[TReplayText.Reproduced].Fmt([mPlace, Detail]);
    TReplayOutcome.NotReproduced:
      Result := cTexts[TReplayText.NotReproduced].Fmt([mPlace, Detail]);
  else
    Result := cTexts[TReplayText.Unreadable].Fmt([Detail]);
  end;
end;

{ TReplayPlayer }

function NewMessage(const AId: string; const AMethod: string; AParams: TJSONValue): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('jsonrpc', TJsonRpcMessages.cVersion);
  if AId <> '' then
  begin
    Result.AddPair('id', AId);
  end;
  Result.AddPair('method', AMethod);
  if AParams <> nil then
  begin
    Result.AddPair('params', AParams);
  end;
end;

/// <summary>Ersetzt in AValue jede Zeichenkette AFrom durch ATo (Uri der Anfrage).</summary>
procedure ReplaceStrings(const AValue: TJSONValue; const AFrom, ATo: string);
var
  mIndex: Integer;
  mObject: TJSONObject;
  mName: string;
begin
  if AValue is TJSONObject then
  begin
    mObject := TJSONObject(AValue);
    for mIndex := mObject.Count - 1 downto 0 do
    begin
      if (mObject.Pairs[mIndex].JsonValue is TJSONString) and
        not (mObject.Pairs[mIndex].JsonValue is TJSONNumber) and
        SameText(mObject.Pairs[mIndex].JsonValue.Value, AFrom) then
      begin
        mName := mObject.Pairs[mIndex].JsonString.Value;
        mObject.RemovePair(mName).Free;
        mObject.AddPair(mName, ATo);
      end
      else
      begin
        ReplaceStrings(mObject.Pairs[mIndex].JsonValue, AFrom, ATo);
      end;
    end;
  end
  else if AValue is TJSONArray then
  begin
    for mIndex := 0 to TJSONArray(AValue).Count - 1 do
    begin
      ReplaceStrings(TJSONArray(AValue).Items[mIndex], AFrom, ATo);
    end;
  end;
end;

function IsolatedInitialize(const AFolder: string; const AOriginal: TJSONValue): TJSONObject;
var
  mFolders: TJSONArray;
  mFolder: TJSONObject;
  mCapabilities: TJSONValue;
begin
  Result := TJSONObject.Create;
  Result.AddPair('processId', TJSONNull.Create);
  Result.AddPair('rootUri', TDocumentUris.FromPath(AFolder));
  mFolders := TJSONArray.Create;
  mFolder := TJSONObject.Create;
  mFolder.AddPair('uri', TDocumentUris.FromPath(AFolder));
  mFolder.AddPair('name', 'replay');
  mFolders.AddElement(mFolder);
  Result.AddPair('workspaceFolders', mFolders);
  // Fähigkeiten des Clients wie beim Absturz (Pull-Diagnosen, Fortschritt, Markdown), ohne seine Projekte.
  mCapabilities := nil;
  if AOriginal is TJSONObject then
  begin
    mCapabilities := TJSONObject(AOriginal).GetValue('capabilities');
  end;
  if mCapabilities <> nil then
  begin
    Result.AddPair('capabilities', TJSONValue(mCapabilities.Clone));
  end
  else
  begin
    Result.AddPair('capabilities', TJSONObject.Create);
  end;
end;

function OriginalInitialize(const AOriginal: TJSONValue): TJSONObject;
begin
  Result := TJSONObject(AOriginal.Clone);
  // Den Editor von damals gibt es nicht mehr: sonst beendete sich der Server sofort.
  Result.RemovePair('processId').Free;
  Result.AddPair('processId', TJSONNull.Create);
end;

{ TReplayPlayer }

class function TReplayPlayer.Run(const AFileName: string; const ALogger: ILogger;
  const AServer: TReplayServer; const ANewTransport: TReplayTransportFactory): TReplayResult;
var
  mCase: TCrashCase;
  mError: string;
begin
  if not TCrashCases.Load(AFileName, mCase, mError) then
  begin
    Result := Default(TReplayResult);
    Result.Outcome := TReplayOutcome.Unreadable;
    Result.Detail := mError;
    Exit;
  end;
  Result := Run(mCase, TReplayPlace.Automatic, ALogger, AServer, ANewTransport);
end;

type
  /// <summary>Was das Nachstellen eines Falls vorbereitet: Ordner, Einstellungen, Dokument und Anfrage.</summary>
  TReplaySetup = record
    Folder: string;
    SettingsFile: string;
    Uri: string;
    /// <summary>Im Originalordner des Falls statt in einer Kopie.</summary>
    Original: Boolean;
    Initialize: TJSONValue;
    Params: TJSONValue;
  end;

function NewReplayFolder: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'Atlas' + PathDelim + 'replay' + PathDelim +
    FormatDateTime('yyyymmdd"-"hhnnsszzz', Now) + '-' + Copy(TGUID.NewGuid.ToString, 2, 8));
end;

/// <summary>Schreibt die Einstellungsdatei AName des Falls nach AFolder; False, wenn der Fall keine hat.</summary>
function WriteCaseSetting(const ACase: TCrashCase; const AName, AFolder: string): Boolean;
var
  mSetting: TCrashCaseSetting;
begin
  Result := False;
  for mSetting in ACase.Settings do
  begin
    if SameText(mSetting.Name, AName) then
    begin
      TAtomicFile.WriteText(TPath.Combine(AFolder, AName), mSetting.Text, TEncoding.UTF8);
      Result := True;
    end;
  end;
end;

/// <summary>settings.json des Falls (ohne: leer) in AFolder; liefert den Pfad.</summary>
function WriteSettingsFile(const ACase: TCrashCase; const AFolder: string): string;
begin
  Result := TPath.Combine(AFolder, 'settings.json');
  if not WriteCaseSetting(ACase, 'settings.json', AFolder) then
  begin
    TAtomicFile.WriteText(Result, '{}', TEncoding.UTF8);
  end;
end;

/// <summary>Eigener Ordner mit Schnappschuss und atlas.json des Falls; Uri und Params zeigen danach auf die Kopie.
/// </summary>
procedure IsolateCase(const ACase: TCrashCase; var ASetup: TReplaySetup);
var
  mFileName: string;
begin
  WriteCaseSetting(ACase, 'atlas.json', ASetup.Folder);
  mFileName := ACase.SnapshotName;
  if mFileName = '' then
  begin
    mFileName := TCrashCases.cBufferName;
  end;
  mFileName := TPath.Combine(ASetup.Folder, mFileName);
  if ACase.HasText then
  begin
    TAtomicFile.WriteText(mFileName, ACase.Text, TEncoding.UTF8);
  end;
  if ASetup.Uri = '' then
  begin
    Exit;
  end;
  if ASetup.Params <> nil then
  begin
    ReplaceStrings(ASetup.Params, ASetup.Uri, TDocumentUris.FromPath(mFileName));
  end;
  ASetup.Uri := TDocumentUris.FromPath(mFileName);
end;

function DidOpenMessage(const AUri, AText: string): TJSONObject;
var
  mDocument: TJSONObject;
begin
  mDocument := TJSONObject.Create;
  mDocument.AddPair('uri', AUri);
  mDocument.AddPair('languageId', 'pascal');
  mDocument.AddPair('version', TJSONNumber.Create(1));
  mDocument.AddPair('text', AText);
  Result := NewMessage('', 'textDocument/didOpen', TJSONObject.Create(TJSONPair.Create('textDocument', mDocument)));
end;

/// <summary>Die Nachrichten des Nachstellens; ASetup.Params geht in die Anfrage über (danach nil).</summary>
function ReplayMessages(const ACase: TCrashCase; var ASetup: TReplaySetup; out ARequestIndex: Integer):
  TArray<TJSONObject>;
var
  mInitialize: TJSONObject;
begin
  if ASetup.Original then
  begin
    mInitialize := OriginalInitialize(ASetup.Initialize);
  end
  else
  begin
    mInitialize := IsolatedInitialize(ASetup.Folder, ASetup.Initialize);
  end;
  Result := TArray<TJSONObject>.Create(NewMessage(cInitializeId, 'initialize', mInitialize),
    NewMessage('', 'initialized', TJSONObject.Create));
  if ACase.HasText and (ASetup.Uri <> '') then
  begin
    Result := Result + [DidOpenMessage(ASetup.Uri, ACase.Text)];
  end;
  ARequestIndex := Length(Result);
  Result := Result + [NewMessage(cRequestId, ACase.Method, ASetup.Params)];
  ASetup.Params := nil;
  Result := Result + [NewMessage(cShutdownId, 'shutdown', nil), NewMessage('', 'exit', nil)];
end;

/// <summary>Ergebnis aus der Antwort auf die Anfrage des Falls.</summary>
procedure Judge(const ACase: TCrashCase; const ATransport: IReplayTransport; var AResult: TReplayResult);
var
  mAnswer: TJSONObject;
  mDetail: string;
begin
  mAnswer := ATransport.TakeAnswer;
  try
    AResult.Outcome := TReplayOutcome.NotReproduced;
    if TReplayPlayer.Reproduces(ACase, mAnswer, mDetail) then
    begin
      AResult.Outcome := TReplayOutcome.Reproduced;
    end;
    AResult.Detail := mDetail;
  finally
    mAnswer.Free;
  end;
end;

procedure DeleteReplayFolder(const AFolder: string);
begin
  try
    TDirectory.Delete(AFolder, True);
  except
    // Noch gesperrt (Index-Threads): bleibt im Temp-Ordner liegen.
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
    end;
  end;
end;

class function TReplayPlayer.Run(const ACase: TCrashCase; APlace: TReplayPlace; const ALogger: ILogger;
  const AServer: TReplayServer; const ANewTransport: TReplayTransportFactory): TReplayResult;
var
  mSetup: TReplaySetup;
  mTransport: IReplayTransport;
  mLogger: ILogger;
  mRequestIndex: Integer;
  mMessages: TArray<TJSONObject>;
begin
  Result := Default(TReplayResult);
  Result.Outcome := TReplayOutcome.Unreadable;
  mLogger := ALogger;
  mSetup := Default(TReplaySetup);
  mSetup.Initialize := TJsonRead.Parse(ACase.Initialize);
  mSetup.Params := TJsonRead.Parse(ACase.Params);
  mSetup.Folder := NewReplayFolder;
  try
    TDirectory.CreateDirectory(mSetup.Folder);
    mSetup.SettingsFile := WriteSettingsFile(ACase, mSetup.Folder);
    mSetup.Original := (APlace = TReplayPlace.Automatic) and (mSetup.Initialize is TJSONObject) and
      (ACase.FileName <> '') and TFile.Exists(ACase.FileName);
    Result.Original := mSetup.Original;
    mSetup.Uri := ACase.Uri;
    if not mSetup.Original then
    begin
      IsolateCase(ACase, mSetup);
    end;
    mMessages := ReplayMessages(ACase, mSetup, mRequestIndex);
    mTransport := ANewTransport(mMessages, mRequestIndex, cAnswerMs + 2 * ACase.TimeoutMs);
    AServer(mTransport, mLogger, mSetup.SettingsFile);
    Judge(ACase, mTransport, Result);
  finally
    mSetup.Params.Free;
    mSetup.Initialize.Free;
    DeleteReplayFolder(mSetup.Folder);
  end;
end;

class function TReplayPlayer.ExitCodeOf(const AResult: TReplayResult): Integer;
begin
  case AResult.Outcome of
    TReplayOutcome.Reproduced:
      Result := cExitReproduced;
    TReplayOutcome.NotReproduced:
      Result := cExitNotReproduced;
  else
    Result := cExitUnreadable;
  end;
end;

class function TReplayPlayer.Reproduces(const ACase: TCrashCase; const AResponse: TJSONObject;
  out ADetail: string): Boolean;
var
  mError, mValue: TJSONValue;
  mCode: Integer;
  mText: string;
begin
  Result := False;
  if AResponse = nil then
  begin
    ADetail := cTexts[TReplayText.NoAnswer].Text;
    Exit;
  end;
  mError := AResponse.GetValue('error');
  if not (mError is TJSONObject) then
  begin
    ADetail := cTexts[TReplayText.NoError].Text;
    Exit;
  end;
  mCode := 0;
  mValue := TJSONObject(mError).GetValue('code');
  if mValue is TJSONNumber then
  begin
    mCode := TJSONNumber(mValue).AsInt;
  end;
  mText := '';
  mValue := TJSONObject(mError).GetValue('message');
  if mValue is TJSONString then
  begin
    mText := mValue.Value;
  end;
  ADetail := cTexts[TReplayText.Error].Fmt([mCode, mText]);
  if ACase.Kind = TCrashCaseKind.Timeout then
  begin
    Result := mCode = TJsonRpcErrorCode.cRequestCancelled;
  end
  else
  begin
    Result := (mCode = TJsonRpcErrorCode.cInternalError) and
      ((ACase.ExceptionClass = '') or StartsText(ACase.ExceptionClass + ':', mText));
  end;
end;

initialization
  TAtlasTextTables.Add('Replay.Player', cTexts);

end.
