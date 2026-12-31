/// <summary>Webseiten des Doku-Browsers im Sprachserver (atlas/docServe, #2430).</summary>
/// <remarks>
/// Host-Rolle Core: startet die Seiten beim ersten Aufruf wie --doc-serve (nur 127.0.0.1, freier Port). Sie folgen
/// dem Index (Generation) und enden mit dem Objekt.</remarks>
unit Core.DocBrowser.Server;

interface

uses
  System.SyncObjs,
  Atlas.Common.Http.Contract,
  Atlas.Common.Http.Server,
  Atlas.Common.Logging.Contract,
  Core.DocBrowser.Source,
  Core.DocServe.Site;

type
  /// <summary>Webseiten des Doku-Browsers im Sprachserver (atlas/docServe): einmal gestartet, frei mit dem Objekt.
  /// </summary>
  TCoreDocServer = class
  public const
    cTitle = 'Atlas';
  private
    FSource: TCoreDocSource;
    FListeners: THttpListenerFactory;
    FLogger: ILogger;
    FLock: TCriticalSection;
    FSite: TDocServeSite;
    FServer: THttpServer;
    FGeneration: Int64;
    /// <summary>Quelle für den Doku-Server mit Titel, Modell und Abgleich.</summary>
    function Source: TDocServeSource;
  public
    /// <summary>AListeners öffnet den Socket an 127.0.0.1 (Port 0 = frei); ALogger (darf nil sein) bekommt Fehler
    /// des HTTP-Servers.</summary>
    constructor Create(const ASource: TCoreDocSource; const AListeners: THttpListenerFactory;
      const ALogger: ILogger);
    /// <summary>Hält den HTTP-Server an, dann die Seiten.</summary>
    destructor Destroy; override;
    /// <summary>Adresse der Startseite; startet beim ersten Aufruf. '' ohne Port (kein Listener, Port belegt).
    /// </summary>
    function Url: string;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.DocBrowser.Model,
  Atlas.Common.Index.Contract,
  Atlas.Text.LogMarks,
  Core.DocBrowser.Projects;

/// <summary>Fehler des HTTP-Servers ins Protokoll (Meldung als Text markiert); nil ohne ALogger.</summary>
function ErrorReport(const ALogger: ILogger): THttpErrorReport;
begin
  Result := nil;
  if ALogger <> nil then
  begin
    Result :=
      procedure(AError: Exception)
      begin
        ALogger.Error('Doku-Server: ' + AError.ClassName + ': ' + TLogMarks.Text(AError.Message));
      end;
  end;
end;

{ TCoreDocServer }

constructor TCoreDocServer.Create(const ASource: TCoreDocSource;
  const AListeners: THttpListenerFactory; const ALogger: ILogger);
begin
  inherited Create;
  FSource := ASource;
  FListeners := AListeners;
  FLogger := ALogger;
  FLock := TCriticalSection.Create;
  FGeneration := -1;
end;

destructor TCoreDocServer.Destroy;
begin
  // Erst den Thread anhalten, dann die Seiten, die er benutzt.
  FreeAndNil(FServer);
  FreeAndNil(FSite);
  FLock.Free;
  inherited;
end;

function TCoreDocServer.Source: TDocServeSource;
var
  mServer: TCoreDocServer;
begin
  mServer := Self;
  Result := Default(TDocServeSource);
  Result.Title := cTitle;
  Result.NewBrowser :=
    function: TDocBrowser
    begin
      Result := mServer.FSource.Browser(nil, nil);
    end;
  // Baum nach Projekten wie im Doku-Fenster; die Projekte der Arbeitsbereiche bei jeder Anfrage frisch.
  Result.Projects :=
    function: TArray<TDocTreeProject>
    begin
      Result := mServer.FSource.ProjectList;
    end;
  // Neu bauen, sobald sich der Index geändert hat; alle Seiten kommen aus dem einen Thread des HTTP-Servers.
  Result.Refresh :=
    function: Boolean
    var
      mIndex: ISymbolIndex;
      mGeneration: Int64;
    begin
      mIndex := mServer.FSource.Index;
      mGeneration := 0;
      if mIndex <> nil then
      begin
        mGeneration := mIndex.Generation;
      end;
      Result := mGeneration <> mServer.FGeneration;
      mServer.FGeneration := mGeneration;
    end;
end;

function TCoreDocServer.Url: string;
var
  mListener: IHttpListener;
begin
  FLock.Enter;
  try
    if (FServer = nil) and Assigned(FListeners) then
    begin
      try
        mListener := FListeners(0);
      except
        on EHttpListenError do
        begin
          mListener := nil;
        end;
      end;
      if mListener <> nil then
      begin
        FreeAndNil(FSite);
        FSite := TDocServeSite.Create(Source);
        FServer := THttpServer.Create(mListener, FSite.Handler(), ErrorReport(FLogger));
      end;
    end;
    Result := '';
    if FServer <> nil then
    begin
      Result := 'http://127.0.0.1:' + IntToStr(FServer.Port) + '/';
    end;
  finally
    FLock.Leave;
  end;
end;

end.
