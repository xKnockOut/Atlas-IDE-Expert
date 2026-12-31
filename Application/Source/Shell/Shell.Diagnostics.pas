/// <summary>Anbindung des anonymisierten Diagnoselogs.</summary>
/// <remarks>
/// Host-Rolle Shell: Anbindung des anonymisierten Diagnoselogs (#647).
/// - Beobachter des Dispatchers: Adapters.Diagnostics.Requests, hier nur erzeugt.
/// - Start und Ende des Serverlaufs mit Grund, Speicher und Threads; bei einer
///   Exception Klasse und Aufrufstapel (Adressen und Atlas-eigene Routinen aus
///   der Map-Datei, ohne Dateinamen).
/// - Läufe, die ohne Endzeile aufhörten (Prozess von der IDE beendet oder
///   abgestürzt), meldet der nächste Start; im Server-Log ebenso (#175).
/// Ordner: %LOCALAPPDATA%\Atlas\Logs\Diagnose, eine Datei je Tag und Prozess.</remarks>
unit Shell.Diagnostics;

interface

uses
  System.SysUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Adapters.Diagnostics.Requests,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Diagnostics.Contract,
  Atlas.Common.Diagnostics.Anonymizer,
  Atlas.Common.Diagnostics.Providers.Log,
  Atlas.Common.Diagnostics.Providers.LogFolder;

type
  /// <summary>Diagnoselog eines Serverlaufs: Datei, Filter, Start- und Endzeile. Die Anfragen beobachtet
  /// Requests.</summary>
  TShellDiagnostics = class
  private
    FLogImpl: TDiagnosticLog;
    FLog: IDiagnosticLog;
    FFolder: TDiagnosticLogFolder;
    FWriter: IDiagnosticWriter;
    FRequests: TDiagnosticRequestObserver;
    /// <summary>Hält FRequests am Leben; der Verteiler darf länger beobachten.</summary>
    FObserver: IJsonRpcRequestObserver;
    FMapFile: Boolean;
    /// <summary>Endzeile geschrieben; danach keine Zeilen mehr.</summary>
    FEnded: Boolean;
  public
    /// <summary>AFolder: Ordner der Tagesdateien; ATag unterscheidet die Prozesse.</summary>
    constructor Create(const AFolder, ATag: string; const ADocuments: IDocumentStore; const AIndex: ISymbolIndex);
    destructor Destroy; override;
    /// <summary>Standardordner des Diagnoselogs.</summary>
    class function DefaultFolder: string; static;
    /// <summary>Senke für das Server-Log (--log). Anonymisiert (#647), außer mit ANames (--log-names);
    /// AAnonymizer ist dann nil.</summary>
    class function LogFileSink(const AFileName, AFallbackTag: string; ANames: Boolean;
      out AAnonymizer: ILogAnonymizer): ILogSink; static;
    /// <summary>Hängt die Logdatei AFileName (--log) ab ALevel an ALogger; gemeinsam für LSP-Server und
    /// MCP-Modus. Lässt sie sich nicht öffnen, steht der Fehler im Log und das Ergebnis ist False.
    /// Ohne AFileName geschieht nichts (True).</summary>
    class function AddLogFile(ALogger: TLogger; const AFileName, AFallbackTag: string; ANames: Boolean;
      ALevel: TLogLevel; out AAnonymizer: ILogAnonymizer): Boolean; static;
    /// <summary>Startzeile und Meldung früherer Läufe ohne Ende; liefert deren Zahl.</summary>
    function BeginRun(const AVersion: string; AMemoryBytes: Int64): Integer;
    /// <summary>Lesbarer Grund für das Server-Log, z. B. „Eingabe geschlossen ohne exit“ (#175).</summary>
    class function EndReasonText(AReason: TDiagnosticEndReason): string; static;
    /// <summary>Endzeile; AError nur bei einer unbehandelten Exception. Nur der erste Aufruf zählt.</summary>
    procedure EndRun(AReason: TDiagnosticEndReason; AExitCode: Integer; AMemoryBytes: Int64;
      const AError: Exception); overload;
    /// <summary>Wie oben ohne Exception (AError = nil).</summary>
    procedure EndRun(AReason: TDiagnosticEndReason; AExitCode: Integer; AMemoryBytes: Int64); overload;
    /// <summary>Übernimmt Karte, Aufbewahrung und Schalter des Diagnoselogs aus ASettings.</summary>
    procedure ApplySettings(const ASettings: TServerSettings);
    /// <summary>Feste Methodennamen, die "/" enthalten dürfen.</summary>
    procedure AllowMethods(const AMethods: TArray<string>);
    /// <summary>Ordner der Delphi-Installation: Units darunter erscheinen mit Namen.</summary>
    procedure SetLibraryRoots(const ARoots: TArray<string>);
    /// <summary>Anonymes Kennzeichen einer Quelldatei für das Diagnoselog (#1094): "unit#N", unter einem
    /// Bibliothekspfad der Unit-Name.</summary>
    function FileLabel(const AFileName: string): string;
    /// <summary>Beobachter der Anfragen; Zeitlimit und Indexfortschritt setzt die Sitzung.</summary>
    property Requests: TDiagnosticRequestObserver read FRequests;
    /// <summary>Requests für den Verteiler.</summary>
    property Observer: IJsonRpcRequestObserver read FObserver;
    /// <summary>Diagnoselog.</summary>
    property Log: IDiagnosticLog read FLog;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Common.Logging.Providers.StreamSink,
  Atlas.Common.Logging.Providers.TransformSink,
  Framework.Server,
  Atlas.Text.LogMarks;

{ TShellDiagnostics }

constructor TShellDiagnostics.Create(const AFolder, ATag: string; const ADocuments: IDocumentStore;
  const AIndex: ISymbolIndex);
begin
  inherited Create;
  FFolder := TDiagnosticLogFolder.Create(AFolder, ATag);
  FWriter := FFolder;
  FLogImpl := TDiagnosticLog.Create(FWriter, TDiagnosticFilter.Create(TProcessInfo.IdentityNames));
  FLog := FLogImpl;
  FRequests := TDiagnosticRequestObserver.Create(FLog, ADocuments, AIndex);
  FObserver := FRequests;
end;

destructor TShellDiagnostics.Destroy;
begin
  if FRequests <> nil then
  begin
    FRequests.Close;
  end;
  FRequests := nil;
  FObserver := nil;
  if FLogImpl <> nil then
  begin
    FLogImpl.Flush;
  end;
  FLog := nil;
  FWriter := nil;
  inherited;
end;

class function TShellDiagnostics.DefaultFolder: string;
begin
  Result := TPath.Combine(TPath.Combine(TPath.Combine(TPath.GetCachePath, 'Atlas'), 'Logs'), 'Diagnose');
end;

class function TShellDiagnostics.LogFileSink(const AFileName, AFallbackTag: string; ANames: Boolean;
  out AAnonymizer: ILogAnonymizer): ILogSink;
var
  mAnonymizer: ILogAnonymizer;
  mInner: ILogSink;
begin
  mInner := TStreamLogSink.CreateForFile(AFileName, AFallbackTag);
  AAnonymizer := nil;
  Result := mInner;
  if ANames then
  begin
    Exit;
  end;
  // Eigene Variable: out-Parameter lassen sich nicht einfangen.
  mAnonymizer := TLogAnonymizer.Create(TProcessInfo.IdentityNames);
  AAnonymizer := mAnonymizer;
  Result := TTransformLogSink.Create(mInner,
    function(const AText: string): string
    begin
      Result := mAnonymizer.Anonymize(AText);
    end);
end;

class function TShellDiagnostics.AddLogFile(ALogger: TLogger; const AFileName, AFallbackTag: string;
  ANames: Boolean; ALevel: TLogLevel; out AAnonymizer: ILogAnonymizer): Boolean;
begin
  AAnonymizer := nil;
  Result := True;
  if AFileName = '' then
  begin
    Exit;
  end;
  try
    ALogger.AddSink(LogFileSink(AFileName, AFallbackTag, ANames, AAnonymizer), ALevel);
  except
    on E: Exception do
    begin
      ALogger.Error(Format('Logdatei "%s" kann nicht geöffnet werden: %s', [TLogMarks.Path(AFileName),
        TLogMarks.Text(E.Message)]));
      Result := False;
    end;
  end;
end;

function TShellDiagnostics.BeginRun(const AVersion: string; AMemoryBytes: Int64): Integer;
var
  mProcess: TDiagnosticProcess;
  mPrevious, mIndex: Integer;
begin
  mPrevious := FFolder.BeginRun;
  Result := mPrevious;
  mProcess.MemoryBytes := AMemoryBytes;
  mProcess.Threads := TProcessInfo.ThreadCount;
  FLog.LogStart(AVersion, mProcess);
  for mIndex := 1 to mPrevious do
  begin
    FLog.LogEvent('previous run ended without end line (process terminated or crashed)');
  end;
end;

class function TShellDiagnostics.EndReasonText(AReason: TDiagnosticEndReason): string;
begin
  case AReason of
    TDiagnosticEndReason.Clean:
      Result := 'shutdown und exit vom Client';
    TDiagnosticEndReason.InputClosed:
      Result := 'Eingabe geschlossen ohne exit (IDE hat die Verbindung getrennt)';
    TDiagnosticEndReason.ParentExited:
      Result := 'Editor-Prozess beendet';
  else
    Result := 'unbehandelte Exception';
  end;
end;

procedure TShellDiagnostics.EndRun(AReason: TDiagnosticEndReason; AExitCode: Integer; AMemoryBytes: Int64;
  const AError: Exception);
var
  mProcess: TDiagnosticProcess;
  mErrorClass, mStack: string;
begin
  // Die Endzeile kommt schon, wenn die Eingabe endet (#647): Das Plugin wartet danach nur kurz und
  // beendet den Prozess, solange noch Anfragen laufen. Der spätere Aufruf aus Run zählt dann nicht.
  if FEnded then
  begin
    Exit;
  end;
  FEnded := True;
  FRequests.Close;
  mProcess.MemoryBytes := AMemoryBytes;
  mProcess.Threads := TProcessInfo.ThreadCount;
  mErrorClass := '';
  mStack := '';
  if AError <> nil then
  begin
    // Nur Klasse und Aufrufstapel: Die Meldung kann Pfade oder Namen aus dem Projekt enthalten.
    mErrorClass := AError.ClassName;
    mStack := TServerPlatform.StackTraceOf(AError);
  end;
  FLog.LogEnd(AReason, AExitCode, mProcess, mErrorClass, mStack);
  FLogImpl.Flush;
  if FMapFile and FLog.Enabled then
  begin
    FFolder.WriteMap(FRequests.MapLines);
  end;
  FFolder.EndRun;
end;

procedure TShellDiagnostics.EndRun(AReason: TDiagnosticEndReason; AExitCode: Integer; AMemoryBytes: Int64);
begin
  EndRun(AReason, AExitCode, AMemoryBytes, nil);
end;

procedure TShellDiagnostics.ApplySettings(const ASettings: TServerSettings);
begin
  FMapFile := ASettings.DiagnosticsLogMapFile;
  FFolder.RetentionDays := ASettings.DiagnosticsLogDays;
  FLog.Configure(ASettings.DiagnosticsLog);
  if ASettings.DiagnosticsLog then
  begin
    FFolder.Cleanup(ASettings.DiagnosticsLogDays);
  end;
end;

procedure TShellDiagnostics.AllowMethods(const AMethods: TArray<string>);
begin
  // Nur beim Start gesetzt, bevor Anfragen laufen.
  FLogImpl.Filter.Allowed := AMethods;
end;

procedure TShellDiagnostics.SetLibraryRoots(const ARoots: TArray<string>);
begin
  FRequests.SetLibraryRoots(ARoots);
end;

function TShellDiagnostics.FileLabel(const AFileName: string): string;
begin
  Result := FRequests.FileLabel(AFileName);
end;

end.
