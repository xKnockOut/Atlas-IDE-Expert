/// <summary>Basis für Datenquellen der Vervollständigung, die im Hintergrund-Thread suchen.</summary>
/// <remarks>
/// Basis für Datenquellen der Vervollständigung, die im Hintergrund arbeiten
/// (#408). Query ruft Prepare im aufrufenden Thread – meist ein
/// Arbeiter von TAtlasTimeLimit (Composite.QueryOne), nicht der Hauptthread –
/// und Fetch in einem eigenen Thread; dessen Ergebnis geht nur an die Senke,
/// wenn der Query noch aktuell ist. Mehrere Threads dürfen gleichzeitig laufen,
/// damit ein neuer Query nie auf einen langsamen alten warten muss. Beim
/// Freigeben wartet die Quelle auf alle Threads (Entladen des Packages, #493).
/// Fehler in Fetch und in RunInBackground zählt die Sicherung je Quelle
/// (ProviderName, #493); IsFailure nimmt erwartbare Fälle aus (Server weg).</remarks>
unit Atlas.IDE.Editor.Completion.Internals.Async;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.ThreadList;

type
  /// <summary>True, sobald der Query abgebrochen oder durch einen neuen ersetzt ist.</summary>
  TAtlasCancelledFunc = reference to function: Boolean;

  /// <summary>Teilergebnis während Fetch (#616): geht sofort an die Senke, solange der Query aktuell ist.</summary>
  TAtlasEmitProc = reference to procedure(const AItems: TAtlasCompletionItems);

  /// <summary>Merker, ob die Quelle noch lebt; eingereihte Aufrufe halten ihn selbst.</summary>
  TAtlasAliveToken = class(TInterfacedObject)
  private
    FAlive: Boolean;
  public
    /// <summary>Lebt die Quelle noch? Nach Shutdown False.</summary>
    property Alive: Boolean read FAlive write FAlive;
  end;

  /// <summary>Datenquelle der Vervollständigung, die Prepare im aufrufenden Thread und Fetch im Hintergrund
  /// ausführt.</summary>
  TAtlasAsyncCompletionProvider = class(TInterfacedObject, IAtlasCompletionProvider, IAtlasNamedProvider)
  private
    FName: string;
    FToken: TAtlasAliveToken;
    FTokenRef: IInterface;
    FGeneration: Integer;
    FWorkers: TAtlasThreadList;
    /// <summary>Ist AGeneration noch die laufende Abfrage?</summary>
    function IsCurrent(AGeneration: Integer): Boolean;
    /// <summary>Meldet AE der Sicherung, wenn IsFailure es als Fehler zählt; wirft nie.</summary>
    procedure Failed(AE: Exception);
    /// <summary>Arbeit eines Hintergrund-Threads von Query: Fetch mit Teilergebnissen, dann das Ergebnis an
    /// ASink, solange AGeneration aktuell ist.</summary>
    procedure RunFetch(const AContext: TAtlasContext; AData: TObject; const ASink: IAtlasCompletionSink;
      AGeneration: Integer);
  protected
    /// <summary>Zählt E als Fehler der Quelle? Standard: ja.</summary>
    function IsFailure(AE: Exception): Boolean; virtual;
    /// <summary>Im aufrufenden Thread vor dem Start, meist im Zeitlimit-Arbeiter (#493): weder VCL noch Open Tools
    /// API, kein Serverstart. False = nichts zu tun (Complete sofort).
    /// AData geht unverändert an Fetch (nicht übernommen, muss bis zum Ende von Fetch leben).</summary>
    function Prepare(const AContext: TAtlasContext; out AData: TObject): Boolean; virtual;
    /// <summary>Im Hintergrund. Ausnahmen gelten als leeres Ergebnis. AState.Incomplete: Die Liste ist
    /// gekürzt, beim Weitertippen neu fragen (#431); AState.Syntax: Hinweis bei unvollständigem Code (#457).
    /// AEmit liefert Teilergebnisse vorab (#616), auch aus
    /// anderen Threads, aber nur bis Fetch zurückkehrt; das Ergebnis kommt danach dazu.</summary>
    function Fetch(const AContext: TAtlasContext; AData: TObject; const ACancelled: TAtlasCancelledFunc;
      const AEmit: TAtlasEmitProc; out AState: TAtlasFetchState): TAtlasCompletionItems; virtual; abstract;
    /// <summary>Weitere Arbeit im Hintergrund (z. B. Details nachfragen); Shutdown wartet auch darauf.</summary>
    procedure RunInBackground(const AWork: TProc);
    /// <summary>Für Aufrufe per TAtlasMainThread.Queue: nur ausführen, solange Token.Alive gilt.</summary>
    property Token: TAtlasAliveToken read FToken;
    /// <summary>Verweis, der Token am Leben hält; für eingereihte Aufrufe.</summary>
    property TokenRef: IInterface read FTokenRef;
  public
    /// <summary>Quelle mit lebendem Token und leerer Liste der Hintergrund-Threads.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Bricht ab und wartet auf alle laufenden Threads.</summary>
    procedure Shutdown;
    { IAtlasCompletionProvider }
    /// <inheritdoc/>
    procedure Query(const AContext: TAtlasContext; const ASink: IAtlasCompletionSink);
    /// <inheritdoc/>
    procedure Cancel;
    { IAtlasNamedProvider }
    /// <inheritdoc/>
    function ProviderName: string;
    /// <summary>Name für Sicherung, Meldungen und Einstellungsseite; '' = Klassenname.</summary>
    property Name: string read FName write FName;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.Text.Reporting;

{ TAtlasAsyncCompletionProvider }

constructor TAtlasAsyncCompletionProvider.Create;
begin
  inherited Create;
  FToken := TAtlasAliveToken.Create;
  FToken.Alive := True;
  FTokenRef := FToken;
  FWorkers := TAtlasThreadList.Create;
end;

destructor TAtlasAsyncCompletionProvider.Destroy;
begin
  Shutdown;
  FToken.Alive := False;
  FTokenRef := nil;
  FWorkers.Free;
  inherited;
end;

function TAtlasAsyncCompletionProvider.IsCurrent(AGeneration: Integer): Boolean;
begin
  Result := TInterlocked.CompareExchange(FGeneration, 0, 0) = AGeneration;
end;

procedure TAtlasAsyncCompletionProvider.Failed(AE: Exception);
begin
  if IsFailure(AE) then
  begin
    // Melden darf den Hintergrund-Thread nicht beenden.
    TReporting.Quietly(
      procedure
      begin
        TAtlasGuard.ReportProvider(ProviderName, AE);
      end);
  end;
end;

function TAtlasAsyncCompletionProvider.IsFailure(AE: Exception): Boolean;
begin
  Result := not (AE is EAbort);
end;

function TAtlasAsyncCompletionProvider.Prepare(const AContext: TAtlasContext; out AData: TObject): Boolean;
begin
  AData := nil;
  Result := True;
end;

procedure TAtlasAsyncCompletionProvider.RunInBackground(const AWork: TProc);
begin
  FWorkers.Start(
    procedure
    begin
      try
        AWork();
      except
        // Hintergrundarbeit darf die IDE nie stören (#493); gezählt je Quelle.
        on E: Exception do
          Failed(E);
      end;
    end);
end;

procedure TAtlasAsyncCompletionProvider.Shutdown;
begin
  Cancel;
  FWorkers.StopAll(TAtlasWorkerSlot.cWaitForever);
end;

procedure TAtlasAsyncCompletionProvider.Query(const AContext: TAtlasContext; const ASink: IAtlasCompletionSink);
var
  mGeneration: Integer;
  mContext: TAtlasContext;
  mSink: IAtlasCompletionSink;
  mData: TObject;
  mWorker: TThread;
begin
  mGeneration := TInterlocked.Increment(FGeneration);
  FWorkers.Prune;
  if not Prepare(AContext, mData) then
  begin
    ASink.Complete;
    Exit;
  end;
  mContext := AContext;
  mSink := ASink;
  mWorker := nil;
  FWorkers.Enter;
  try
    // Prepare läuft im Zeitlimit-Arbeiter und kann das Zeitlimit überdauern: Ist die Anfrage
    // inzwischen überholt, abgebrochen oder hat Shutdown die Arbeiter eingesammelt, keine Vollanfrage mehr stellen.
    // In der Sperre der Threadliste und mit Start darin, damit Shutdown keinen danach gestarteten Arbeiter übersieht.
    if IsCurrent(mGeneration) then
    begin
      mWorker := FWorkers.Start(
        procedure
        begin
          RunFetch(mContext, mData, mSink, mGeneration);
        end);
    end;
  finally
    FWorkers.Leave;
  end;
  // Überholt: Die Senken verwerfen veraltete Aufrufe; Composite erwartet je Teil ein Complete.
  if mWorker = nil then
  begin
    ASink.Complete;
  end;
end;

procedure TAtlasAsyncCompletionProvider.Cancel;
begin
  TInterlocked.Increment(FGeneration);
end;

/// <summary>Ergebnis von Fetch an ASink: Einträge, Kürzung, Syntaxhinweis und Ende.</summary>
procedure Deliver(const ASink: IAtlasCompletionSink; const AItems: TAtlasCompletionItems;
  const AState: TAtlasFetchState);
begin
  ASink.AddItems(AItems);
  if AState.Incomplete then
  begin
    ASink.MarkIncomplete;
  end;
  if AState.Syntax.Trust <> TAtlasSyntaxTrust.Sure then
  begin
    ASink.MarkSyntax(AState.Syntax);
  end;
  ASink.Complete;
end;

procedure TAtlasAsyncCompletionProvider.RunFetch(const AContext: TAtlasContext; AData: TObject;
  const ASink: IAtlasCompletionSink; AGeneration: Integer);
var
  mSink: IAtlasCompletionSink;
  mGeneration: Integer;
  mItems: TAtlasCompletionItems;
  mState: TAtlasFetchState;
begin
  mSink := ASink;
  mGeneration := AGeneration;
  mItems := nil;
  mState := Default(TAtlasFetchState);
  try
    mItems := Fetch(AContext, AData,
      function: Boolean
      begin
        Result := not IsCurrent(mGeneration);
      end,
      procedure(const AItems: TAtlasCompletionItems)
      begin
        if (Length(AItems) > 0) and IsCurrent(mGeneration) then
        begin
          mSink.AddItems(AItems);
        end;
      end, mState);
  except
    // Server weg, Zeitlimit oder unerwartete Antwort: keine Einträge; Fehler zählt die Sicherung (#493).
    on E: Exception do
    begin
      mItems := nil;
      mState := Default(TAtlasFetchState);
      Failed(E);
    end;
  end;
  if IsCurrent(mGeneration) then
  begin
    Deliver(mSink, mItems, mState);
  end;
end;

function TAtlasAsyncCompletionProvider.ProviderName: string;
begin
  Result := FName;
  if Result = '' then
  begin
    Result := ClassName;
  end;
end;

end.
