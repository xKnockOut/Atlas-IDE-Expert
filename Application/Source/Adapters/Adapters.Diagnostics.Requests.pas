/// <summary>Beobachter der Anfragen für das anonymisierte Diagnoselog.</summary>
/// <remarks>
/// Host-Adapter (#647): setzt IJsonRpcRequestObserver um. Je Anfrage eine Zeile mit Dauer, Wartezeit, Ergebnis mit
/// Grundcode, Dokument als Kurz-ID mit Version, Länge und Prüfsumme, Position als Zahlen und Zustand des Index. Log,
/// Datei und Lebensdauer des Laufs gehören der Shell (Shell.Diagnostics).</remarks>
unit Adapters.Diagnostics.Requests;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Diagnostics.Contract,
  Atlas.Common.Diagnostics.Anonymizer;

type
  /// <summary>Schreibt je Anfrage eine Zeile ins Diagnoselog; nach Close keine mehr. Threadsicher.</summary>
  TDiagnosticRequestObserver = class(TInterfacedObject, IJsonRpcRequestObserver)
  private
    FLog: IDiagnosticLog;
    FIds: TDiagnosticIds;
    FDocuments: IDocumentStore;
    FIndex: ISymbolIndex;
    FLock: TObject;
    FLibraryGeneration: Int64;
    FLibraryCount: Integer;
    /// <summary>Laufende Anfragen je Kurzname (hover, diagnostic, wsDiagnostic); unter FLock.</summary>
    FRunning: TDictionary<string, Integer>;
    FIndexLoading: TFunc<Integer>;
    FTimeoutMs: TFunc<Cardinal>;
    /// <summary>Close gerufen; danach keine Zeilen mehr.</summary>
    FClosed: Boolean;
    /// <summary>Methodenname ohne Schrägstrich, weil der Filter des Diagnoselogs solche Zeilen verwirft.</summary>
    class function ShortMethod(const AMethod: string): string; static;
    /// <summary>Zahl der Bibliotheks-Units im Index; neu gezählt nur nach einer Änderung des Index.</summary>
    function LibraryCount: Integer;
    /// <summary>Ergänzt ARequest um Dokument und Stelle aus AParams.</summary>
    procedure DescribeDocument(const AParams: TJSONValue; var ARequest: TDiagnosticRequest);
    /// <summary>Zahl der Einträge in AResult; 0 ohne.</summary>
    class function CountOf(const AResult: TJSONValue): Integer; static;
    /// <summary>Zählt AName als beendet; liefert, was danach noch läuft.</summary>
    function EndRunning(const AName: string): string;
    /// <summary>Setzt Ergebnis bzw. Fehler AError der Anfrage mit ANoteCount Notizen.</summary>
    procedure SetOutcome(var ARequest: TDiagnosticRequest; const AResult: TJSONValue; const AError: Exception;
      ANoteCount: Integer);
    /// <summary>Ergänzt ARequest um den Stand des Index.</summary>
    procedure AddIndexState(var ARequest: TDiagnosticRequest);
  public
    /// <summary>Beobachter für ALog; ADocuments und AIndex beschreiben die Anfrage und dürfen nil sein.</summary>
    constructor Create(const ALog: IDiagnosticLog; const ADocuments: IDocumentStore; const AIndex: ISymbolIndex);
    destructor Destroy; override;
    { IJsonRpcRequestObserver }
    /// <inheritdoc/>
    procedure Started(const AMethod: string);
    /// <inheritdoc/>
    procedure Finished(const AMethod: string; const AParams, AResult: TJSONValue; const AError: Exception;
      AQueueMs, AElapsedMs: Int64);
    /// <summary>Der Lauf ist zu Ende: Spätere Anfragen schreiben nichts mehr.</summary>
    procedure Close;
    /// <summary>Ordner der Delphi-Installation: Units darunter erscheinen mit Namen.</summary>
    procedure SetLibraryRoots(const ARoots: TArray<string>);
    /// <summary>Anonymes Kennzeichen einer Quelldatei (#1094): "unit#N", unter einem Bibliothekspfad der Unit-Name.
    /// </summary>
    function FileLabel(const AFileName: string): string;
    /// <summary>Zeilen der Karte von Kennzeichen zu Pfaden (nur auf Wunsch neben dem Log).</summary>
    function MapLines: TArray<string>;
    /// <summary>Fortschritt des Indexaufbaus in Prozent, -1 ohne Aufbau.</summary>
    property IndexLoading: TFunc<Integer> read FIndexLoading write FIndexLoading;
    /// <summary>Zeitlimit für Anfragen; abgebrochene Anfragen ab dieser Dauer gelten als timeout.</summary>
    property TimeoutMs: TFunc<Cardinal> read FTimeoutMs write FTimeoutMs;
  end;

implementation

uses
  System.Hash,
  System.StrUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Diagnostics.RequestScope,
  Framework.Server;

threadvar
  /// <summary>Rechenzeit des Handler-Threads beim Start der Anfrage.</summary>
  StartCpuMs: Int64;

{ TDiagnosticRequestObserver }

constructor TDiagnosticRequestObserver.Create(const ALog: IDiagnosticLog; const ADocuments: IDocumentStore;
  const AIndex: ISymbolIndex);
begin
  inherited Create;
  FLog := ALog;
  FLock := TObject.Create;
  FRunning := TDictionary<string, Integer>.Create;
  FIds := TDiagnosticIds.Create;
  FDocuments := ADocuments;
  FIndex := AIndex;
  FLibraryGeneration := -1;
end;

destructor TDiagnosticRequestObserver.Destroy;
begin
  FIds.Free;
  FRunning.Free;
  FLock.Free;
  inherited;
end;

class function TDiagnosticRequestObserver.ShortMethod(const AMethod: string): string;
var
  mSlash: Integer;
begin
  // Ohne "/": Der Filter des Diagnoselogs verwirft Zeilen mit Schrägstrich.
  mSlash := LastDelimiter('/', AMethod);
  Result := Copy(AMethod, mSlash + 1, MaxInt);
  if StartsText('workspace/', AMethod) and (Result <> '') then
  begin
    Result := 'ws' + UpperCase(Result[1]) + Copy(Result, 2, MaxInt);
  end;
end;

function TDiagnosticRequestObserver.LibraryCount: Integer;
var
  mGeneration: Int64;
  mUnitIndex: TUnitIndex;
  mCount: Integer;
begin
  // Teuer bei vielen Units; nur neu zählen, wenn sich der Index geändert hat.
  mGeneration := FIndex.Generation;
  TMonitor.Enter(FLock);
  try
    if mGeneration = FLibraryGeneration then
    begin
      Exit(FLibraryCount);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
  mCount := 0;
  for mUnitIndex in FIndex.Units do
  begin
    if mUnitIndex.Library_ then
    begin
      Inc(mCount);
    end;
  end;
  TMonitor.Enter(FLock);
  try
    FLibraryGeneration := mGeneration;
    FLibraryCount := mCount;
  finally
    TMonitor.Exit(FLock);
  end;
  Result := mCount;
end;

procedure TDiagnosticRequestObserver.DescribeDocument(const AParams: TJSONValue; var ARequest: TDiagnosticRequest);
var
  mUri: string;
  mLine, mCharacter: Integer;
  mDocument: ITextDocument;
  mText: string;
begin
  if not (AParams is TJSONObject) then
  begin
    Exit;
  end;
  if TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) then
  begin
    ARequest.Document := FIds.IdOf(TDiagnosticIdKind.Document, TDocumentUris.ToPath(mUri));
    ARequest.Version := -1;
    if (FDocuments <> nil) and FDocuments.TryGet(mUri, mDocument) then
    begin
      mText := mDocument.Text;
      ARequest.Version := mDocument.Version;
      ARequest.Length_ := Length(mText);
      ARequest.Checksum := IntToHex(Cardinal(THashFNV1a32.GetHashValue(mText)), 8);
      ARequest.LineCount := mDocument.LineCount;
    end;
  end;
  if TJSONObject(AParams).TryGetValue<Integer>('position.line', mLine) and
    TJSONObject(AParams).TryGetValue<Integer>('position.character', mCharacter) then
  begin
    ARequest.Line := mLine;
    ARequest.Column := mCharacter;
  end;
end;

class function TDiagnosticRequestObserver.CountOf(const AResult: TJSONValue): Integer;
var
  mItems: TJSONValue;
begin
  if (AResult = nil) or (AResult is TJSONNull) then
  begin
    Exit(0);
  end;
  if AResult is TJSONArray then
  begin
    Exit(TJSONArray(AResult).Count);
  end;
  if AResult is TJSONObject then
  begin
    mItems := TJSONObject(AResult).GetValue('items');
    if mItems is TJSONArray then
    begin
      Exit(TJSONArray(mItems).Count);
    end;
  end;
  Result := 1;
end;

procedure TDiagnosticRequestObserver.AddIndexState(var ARequest: TDiagnosticRequest);
begin
  if FIndex <> nil then
  begin
    ARequest.IndexUnits := FIndex.UnitCount;
    ARequest.IndexLibrary := LibraryCount;
  end;
  ARequest.IndexLoading := -1;
  if Assigned(FIndexLoading) then
  begin
    ARequest.IndexLoading := FIndexLoading();
  end;
end;

procedure TDiagnosticRequestObserver.Started(const AMethod: string);
var
  mName: string;
  mCount: Integer;
begin
  TRequestDiagnostics.Open;
  StartCpuMs := TProcessInfo.ThreadCpuMs;
  mName := ShortMethod(AMethod);
  TMonitor.Enter(FLock);
  try
    if FRunning.TryGetValue(mName, mCount) then
    begin
      FRunning[mName] := mCount + 1;
    end
    else
    begin
      FRunning.Add(mName, 1);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

// Was beim Ende einer Anfrage noch läuft, etwa „hover1,completion2“.
function RunningText(ARunning: TDictionary<string, Integer>): string;
var
  mPair: TPair<string, Integer>;
begin
  Result := '';
  for mPair in ARunning do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mPair.Key + IntToStr(mPair.Value);
  end;
end;

function TDiagnosticRequestObserver.EndRunning(const AName: string): string;
var
  mCount: Integer;
begin
  TMonitor.Enter(FLock);
  try
    if FRunning.TryGetValue(AName, mCount) then
    begin
      if mCount <= 1 then
      begin
        FRunning.Remove(AName);
      end
      else
      begin
        FRunning[AName] := mCount - 1;
      end;
    end;
    Result := RunningText(FRunning);
  finally
    TMonitor.Exit(FLock);
  end;
end;

// Zusätze am Ende einer Anfrage: Rechenzeit, Parallelität, Unit und Regel beim Fehler.
procedure AddEndNotes(var ANotes: TRequestNotes; const AParallel: string);
var
  mCpuMs: Int64;
begin
  // Rechenzeit gegen Laufzeit (#647): cpu weit unter ms heißt Warten (Sperre, volle CPU), nicht Rechnen.
  mCpuMs := TProcessInfo.ThreadCpuMs;
  if (mCpuMs >= 0) and (StartCpuMs >= 0) then
  begin
    ANotes.Notes := ANotes.Notes + ['cpu=' + IntToStr(mCpuMs - StartCpuMs)];
  end;
  if AParallel <> '' then
  begin
    ANotes.Notes := ANotes.Notes + ['parallel=' + AParallel];
  end;
  // Bei einem Fehler noch offen (#1094): die Unit und die Regel, an denen die Anfrage scheiterte.
  if ANotes.Subject <> '' then
  begin
    ANotes.Notes := ANotes.Notes + ['unit=' + ANotes.Subject];
  end;
  if ANotes.Rule <> '' then
  begin
    ANotes.Notes := ANotes.Notes + ['rule=' + ANotes.Rule];
  end;
end;

// Abbruch durch den Wächter (Zeitlimit) oder durch Client bzw. Änderung.
function CancelOutcome(const ATimeoutMs: TFunc<Cardinal>; AWaitedMs: Int64): TDiagnosticOutcome;
var
  mTimeout: Cardinal;
begin
  mTimeout := 0;
  if Assigned(ATimeoutMs) then
  begin
    mTimeout := ATimeoutMs();
  end;
  // Der Wächter bricht nach dem Zeitlimit ab; früher abgebrochen hat der Client oder eine Änderung.
  Result := TDiagnosticOutcome.Cancelled;
  if (mTimeout > 0) and (AWaitedMs >= Int64(mTimeout) - 50) then
  begin
    Result := TDiagnosticOutcome.Timeout;
  end;
end;

/// <summary>Gewollter Abbruch statt Fehler: Das Dokument hat sich geändert (ContentModified) oder der Server hat
/// die Anfrage abgegeben, der Client fragt nach refresh erneut (ServerCancelled, textDocument/diagnostic nach der
/// Wartezeit).</summary>
function IsExpectedAbort(const AError: Exception): Boolean;
begin
  Result := (AError is EJsonRpcError) and ((EJsonRpcError(AError).Code = TJsonRpcErrorCode.cContentModified) or
    (EJsonRpcError(AError).Code = TJsonRpcErrorCode.cServerCancelled));
end;

procedure TDiagnosticRequestObserver.SetOutcome(var ARequest: TDiagnosticRequest; const AResult: TJSONValue;
  const AError: Exception; ANoteCount: Integer);
begin
  if AError is EJsonRpcRequestCancelled then
  begin
    ARequest.Outcome := CancelOutcome(FTimeoutMs, ARequest.QueueMs + ARequest.ElapsedMs);
  end
  else if IsExpectedAbort(AError) then
  begin
    ARequest.Outcome := TDiagnosticOutcome.Cancelled;
  end
  else if AError <> nil then
  begin
    ARequest.Outcome := TDiagnosticOutcome.Error;
    ARequest.Reason := AError.ClassName;
  end
  else
  begin
    ARequest.Count := ANoteCount;
    if ARequest.Count < 0 then
    begin
      ARequest.Count := CountOf(AResult);
    end;
    ARequest.Outcome := TDiagnosticOutcome.Empty;
    if ARequest.Count > 0 then
    begin
      ARequest.Outcome := TDiagnosticOutcome.Ok;
    end;
  end;
end;

procedure TDiagnosticRequestObserver.Finished(const AMethod: string; const AParams, AResult: TJSONValue;
  const AError: Exception; AQueueMs, AElapsedMs: Int64);
var
  mNotes: TRequestNotes;
  mRequest: TDiagnosticRequest;
begin
  mNotes := TRequestDiagnostics.Close;
  AddEndNotes(mNotes, EndRunning(ShortMethod(AMethod)));
  if FClosed or not FLog.Enabled then
  begin
    Exit;
  end;
  mRequest := Default(TDiagnosticRequest);
  mRequest.Time := Now;
  mRequest.Method := AMethod;
  mRequest.ElapsedMs := AElapsedMs;
  mRequest.QueueMs := AQueueMs;
  mRequest.Line := -1;
  mRequest.Notes := mNotes.Notes;
  mRequest.Resolve := mNotes.Resolve;
  mRequest.Reason := mNotes.Reason;
  SetOutcome(mRequest, AResult, AError, mNotes.Count);
  DescribeDocument(AParams, mRequest);
  AddIndexState(mRequest);
  FLog.LogRequest(mRequest);
end;

procedure TDiagnosticRequestObserver.Close;
begin
  FClosed := True;
end;

procedure TDiagnosticRequestObserver.SetLibraryRoots(const ARoots: TArray<string>);
begin
  FIds.SetLibraryRoots(ARoots);
end;

function TDiagnosticRequestObserver.FileLabel(const AFileName: string): string;
begin
  Result := FIds.UnitLabel(ChangeFileExt(ExtractFileName(AFileName), ''), AFileName);
end;

function TDiagnosticRequestObserver.MapLines: TArray<string>;
begin
  Result := FIds.MapLines;
end;

end.
