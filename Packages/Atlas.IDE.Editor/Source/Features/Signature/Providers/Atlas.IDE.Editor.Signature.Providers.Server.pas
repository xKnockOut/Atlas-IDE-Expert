/// <summary>Signaturen für den Parameter-Hint vom Atlas-Server.</summary>
/// <remarks>
/// Signaturen für den Parameter-Hint (#436) vom Atlas-Server
/// (textDocument/signatureHelp, #32). Query holt die Sitzung und gleicht den
/// Editortext im aufrufenden Thread ab und fragt im Hintergrund; das Ergebnis
/// kommt per TAtlasMainThread.Queue im Hauptthread an, aber nur für die jüngste
/// Anfrage. Vor dem Freigeben der Sitzung Shutdown aufrufen (wartet auf
/// laufende Anfragen). Die Sitzungsfunktion darf keinen Server starten.
/// Abgleich ohne Zeitlimit-Arbeiter: Sync legt die Nachricht nur in die
/// Schreibwarteschlange (TLspServerProcess schreibt in einem eigenen Thread)
/// und wartet nie auf den Server. Mit einem Zeitlimit (etwa 200 ms) schalteten
/// drei Überschreitungen auf einem beschäftigten Rechner den Parameter-Hint ab,
/// obwohl nichts kaputt ist. Dauert der Abgleich trotzdem
/// länger als TAtlasTimeLimit.LimitMs, steht das als „langsam“ im Protokoll.
/// Absturzsicherheit (#493): Fehler zählt die Sicherung der Quelle
/// ProviderTitle, die nach 3 Fehlern in 5 Minuten nur den Parameter-Hint
/// vom Server abschaltet. Server weg bzw. dessen Zeitlimit zählt nicht.
/// Die Antwort liest TAtlasSignatureServerAnswer.</remarks>
unit Atlas.IDE.Editor.Signature.Providers.Server;

interface

uses
  System.SysUtils,
  System.Types,
  System.SyncObjs,
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Diagnostics.ThreadList;

type
  TAtlasServerSignatureProvider = class(TInterfacedObject, IAtlasSignatureSource)
  public const
    cDefaultTimeoutMs = 2000;
  public
    /// <summary>Name der Quelle für die Sicherung (#493) und ihre Meldungen, in der Sprache der Oberfläche.
    /// </summary>
    class function ProviderTitle: string; static;
  private type
    /// <summary>Hält eingereihte Aufrufe davon ab, eine freigegebene Quelle zu benutzen.</summary>
    TAliveFlag = class(TInterfacedObject)
    public
      Alive: Boolean;
    end;
  private
    FSession: TAtlasSessionFunc;
    FTimeoutMs: Cardinal;
    FGeneration: Integer;
    FWorkers: TAtlasThreadList;
    FFlag: TAliveFlag;
    FFlagRef: IInterface;
    /// <summary>Sitzung holen und den Text abgleichen; False ohne Server.</summary>
    function SyncedSession(const AFileName, AText: string; out ASession: TLspSession): Boolean;
    /// <summary>Fragt im eigenen Thread an; APosition: X Zeichen, Y Zeile (0-basiert).</summary>
    procedure StartWorker(ASession: TLspSession; const AFileName: string; const APosition: TPoint;
      AGeneration: Integer; const ACallback: TAtlasSignatureCallback);
  public
    /// <summary>ASession liefert die Sitzung, ATimeoutMs begrenzt die Wartezeit einer Anfrage.</summary>
    constructor Create(const ASession: TAtlasSessionFunc; ATimeoutMs: Cardinal); overload;
    /// <summary>Wie oben mit ATimeoutMs = DefaultTimeoutMs.</summary>
    constructor Create(const ASession: TAtlasSessionFunc); overload;
    destructor Destroy; override;
    /// <summary>Fragt die Signaturen an ALine/ACharacter (0-basiert) an; ACallback im Hauptthread.
    /// False, wenn kein Server verfügbar ist.</summary>
    function Query(const AFileName, AText: string; ALine, ACharacter: Integer;
      const ACallback: TAtlasSignatureCallback): Boolean;
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    procedure Shutdown;
  end;

implementation

uses
  System.JSON,
  System.Diagnostics,
  Atlas.IDE.Editor.Signature.Internals.ServerAnswer,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.TimeLimit,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TServerText = (ParameterHintServer);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TServerText] of TAtlasUiText = (
    (De: 'Parameter-Hint (Server)'; En: 'Parameter hint (server)'));

{ TAtlasServerSignatureProvider }

constructor TAtlasServerSignatureProvider.Create(const ASession: TAtlasSessionFunc; ATimeoutMs: Cardinal);
begin
  inherited Create;
  FSession := ASession;
  FTimeoutMs := ATimeoutMs;
  FFlag := TAliveFlag.Create;
  FFlag.Alive := True;
  FFlagRef := FFlag;
  FWorkers := TAtlasThreadList.Create;
end;

constructor TAtlasServerSignatureProvider.Create(const ASession: TAtlasSessionFunc);
begin
  Create(ASession, cDefaultTimeoutMs);
end;

destructor TAtlasServerSignatureProvider.Destroy;
begin
  Shutdown;
  // Eingereihte Aufrufe halten den Merker selbst und sehen dann Alive = False.
  FFlag.Alive := False;
  FFlagRef := nil;
  FWorkers.Free;
  inherited;
end;

class function TAtlasServerSignatureProvider.ProviderTitle: string;
begin
  Result := cTexts[TServerText.ParameterHintServer].Text;
end;

function TAtlasServerSignatureProvider.SyncedSession(const AFileName, AText: string;
  out ASession: TLspSession): Boolean;
const
  cSyncSlow = 'Abgleich dauerte %d ms';
var
  mWatch: TStopwatch;
begin
  // Sitzung holen und abgleichen im aufrufenden Thread: Sync wartet nicht auf den Server (siehe oben).
  ASession := nil;
  mWatch := TStopwatch.StartNew;
  try
    if Assigned(FSession) then
    begin
      ASession := FSession();
    end;
    if ASession <> nil then
    begin
      ASession.Sync(AFileName, AText);
    end;
  except
    // Server weg: kein Hint. Anderes zählt die Sicherung (#493).
    on E: Exception do
    begin
      ASession := nil;
      if not (E is ELspClientError) then
      begin
        TAtlasGuard.ReportProvider(ProviderTitle, E);
      end;
    end;
  end;
  if mWatch.ElapsedMilliseconds > TAtlasTimeLimit.LimitMs then
  begin
    TAtlasGuard.ReportProviderSlow(ProviderTitle, Format(cSyncSlow, [mWatch.ElapsedMilliseconds]));
  end;
  Result := ASession <> nil;
end;

function TAtlasServerSignatureProvider.Query(const AFileName, AText: string; ALine, ACharacter: Integer;
  const ACallback: TAtlasSignatureCallback): Boolean;
var
  mSession: TLspSession;
  mGeneration: Integer;
begin
  mGeneration := TInterlocked.Increment(FGeneration);
  FWorkers.Prune;
  Result := False;
  if (AFileName = '') or TAtlasGuard.ProviderDisabled(ProviderTitle) then
  begin
    Exit;
  end;
  Result := SyncedSession(AFileName, AText, mSession);
  if Result then
  begin
    StartWorker(mSession, AFileName, TPoint.Create(ACharacter, ALine), mGeneration, ACallback);
  end;
end;

procedure TAtlasServerSignatureProvider.Cancel;
begin
  TInterlocked.Increment(FGeneration);
end;

procedure TAtlasServerSignatureProvider.Shutdown;
begin
  Cancel;
  FWorkers.StopAll(TAtlasWorkerSlot.cWaitForever);
end;

/// <summary>Signaturen vom Server; leer, wenn er weg ist oder das Zeitlimit greift.</summary>
function FetchHelp(ASession: TLspSession; const AFileName: string; const APosition: TPoint;
  ATimeoutMs: Cardinal): TAtlasSignatureHelp;
var
  mResponse: TJSONValue;
begin
  Result := Default(TAtlasSignatureHelp);
  try
    mResponse := ASession.SignatureHelp(AFileName, APosition.Y, APosition.X, ATimeoutMs);
    try
      Result := TAtlasSignatureServerAnswer.Read(mResponse);
    finally
      mResponse.Free;
    end;
  except
    // Anderes als ein Fehler des Clients zählt die Sicherung (#493).
    on E: Exception do
    begin
      Result := Default(TAtlasSignatureHelp);
      if not (E is ELspClientError) then
      begin
        TAtlasGuard.ReportProvider(TAtlasServerSignatureProvider.ProviderTitle, E);
      end;
    end;
  end;
end;

procedure TAtlasServerSignatureProvider.StartWorker(ASession: TLspSession; const AFileName: string;
  const APosition: TPoint; AGeneration: Integer; const ACallback: TAtlasSignatureCallback);
var
  mProvider: TAtlasServerSignatureProvider;
  mFlag: TAliveFlag;
  mFlagRef: IInterface;
  mFileName: string;
  mPosition: TPoint;
begin
  mProvider := Self;
  mFlag := FFlag;
  mFlagRef := FFlagRef;
  mFileName := AFileName;
  mPosition := APosition;
  FWorkers.Start(
    procedure
    var
      mHelp: TAtlasSignatureHelp;
    begin
      mHelp := FetchHelp(ASession, mFileName, mPosition, mProvider.FTimeoutMs);
      if TInterlocked.CompareExchange(mProvider.FGeneration, 0, 0) <> AGeneration then
      begin
        Exit;
      end;
      // Im Hauptthread erst prüfen, ob die Quelle noch lebt und dies die jüngste Anfrage ist.
      TAtlasMainThread.Queue(TAtlasFeature.Signature,
        procedure
        begin
          if mFlag.Alive and (mFlagRef <> nil) and
            (TInterlocked.CompareExchange(mProvider.FGeneration, 0, 0) = AGeneration) then
          begin
            TAtlasGuard.Run(TAtlasFeature.Signature,
              procedure
              begin
                ACallback(mHelp);
              end);
          end;
        end);
    end);
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Signature.Providers.Server', cTexts);

end.
