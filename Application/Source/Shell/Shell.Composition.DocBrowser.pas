unit Shell.Composition.DocBrowser;

// Anfragen des Doku-Browsers (#2429) über das Doku-Modell (TDocBrowser) der Projektdateien:
// - atlas/docTree {textDocument?}: Units mit Doku-Abdeckung.
// - atlas/docPage {unit, path?}: Seite der Unit, eines Typs ("TTyp"), Mitglieds ("TTyp.Name") oder einer Routine;
//   null, wenn es sie nicht gibt.
// - atlas/docSearch {query, limit?}: Namen und Kurzdoku, Vorgabe 50 Treffer.
// - atlas/docServe {textDocument?}: startet beim ersten Aufruf die Webseiten des Doku-Browsers im Server (wie
//   --doc-serve, nur 127.0.0.1, freier Port) und liefert {"url": "http://127.0.0.1:<Port>/"} (#2430); null, wenn
//   sich kein Port öffnen lässt. Die Seiten folgen dem Index (Generation) und enden mit dem Server.
// textDocument wählt die Einstellungen (hints.xmlDocAtBody); ohne gelten die Vorgaben. "visibility": "all" zeigt
// auch private Mitglieder (Doku-Fenster, #2430).

interface

uses
  System.SysUtils,
  System.JSON,
  System.SyncObjs,
  Atlas.Common.Http.Contract,
  Atlas.Common.Http.Server,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Logging.Contract,
  Core.DocServe.Site,
  Shell.Composition.AffectedTests;

type
  /// <summary>Webseiten des Doku-Browsers im Sprachserver (atlas/docServe): einmal gestartet, frei mit dem Objekt.
  /// </summary>
  TShellDocServer = class
  public const
    cTitle = 'Atlas';
  private
    FServices: TShellAffectedTestsServices;
    FListeners: THttpListenerFactory;
    FLogger: ILogger;
    FLock: TCriticalSection;
    FSite: TDocServeSite;
    FServer: THttpServer;
    FGeneration: Int64;
    function Source: TDocServeSource;
  public
    /// <summary>AListeners öffnet den Socket an 127.0.0.1 (Port 0 = frei); ALogger (darf nil sein) bekommt Fehler
    /// des HTTP-Servers.</summary>
    constructor Create(const AServices: TShellAffectedTestsServices; const AListeners: THttpListenerFactory;
      const ALogger: ILogger);
    /// <summary>Hält den HTTP-Server an, dann die Seiten.</summary>
    destructor Destroy; override;
    /// <summary>Adresse der Startseite; startet beim ersten Aufruf. '' ohne Port (kein Listener, Port belegt).
    /// </summary>
    function Url: string;
  end;

  TShellDocBrowserRequest = class
  public const
    cTreeMethod = 'atlas/docTree';
    cPageMethod = 'atlas/docPage';
    cSearchMethod = 'atlas/docSearch';
    cServeMethod = 'atlas/docServe';
    cDefaultLimit = 50;
  public
    /// <summary>Meldet die drei Anfragen nebenläufig am Verteiler an, dazu atlas/docServe über AServer (nil = ohne).
    /// </summary>
    class procedure Attach(ADispatcher: TJsonRpcDispatcher; const AServices: TShellAffectedTestsServices;
      AServer: TShellDocServer); static;
    /// <summary>Antwort auf AMethod mit AParams; der Aufrufer übernimmt sie.</summary>
    class function Handle(const AServices: TShellAffectedTestsServices; const AMethod: string;
      const AParams: TJSONValue): TJSONValue; static;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Text.LogMarks,
  Atlas.Common.DocBrowser.Model;

type
{$SCOPEDENUMS ON}
  TDocBrowserRequestText = (FieldMissing);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TDocBrowserRequestText] of TAtlasText = (
    (De: 'Feld "%s" fehlt in %s'; En: 'Field "%s" is missing in %s'));

/// <summary>Handler für AMethod; eigene Routine, damit jeder Handler seinen eigenen Methodennamen fängt.</summary>
function Responder(const AServices: TShellAffectedTestsServices; const AMethod: string): TJsonRpcRequestHandler;
var
  mServices: TShellAffectedTestsServices;
  mMethod: string;
begin
  mServices := AServices;
  mMethod := AMethod;
  Result :=
    function(const AParams: TJSONValue): TJSONValue
    begin
      Result := TShellDocBrowserRequest.Handle(mServices, mMethod, AParams);
    end;
end;

/// <summary>Antwort auf atlas/docServe über AServer; eigene Routine, damit der Handler nur AServer fängt.</summary>
function ServeResponder(AServer: TShellDocServer): TJsonRpcRequestHandler;
begin
  Result :=
    function(const AParams: TJSONValue): TJSONValue
    var
      mUrl: string;
      mAnswer: TJSONObject;
    begin
      mUrl := AServer.Url;
      if mUrl = '' then
      begin
        Exit(TJSONNull.Create);
      end;
      mAnswer := TJSONObject.Create;
      mAnswer.AddPair('url', mUrl);
      Result := mAnswer;
    end;
end;

{ TShellDocBrowserRequest }

class procedure TShellDocBrowserRequest.Attach(ADispatcher: TJsonRpcDispatcher;
  const AServices: TShellAffectedTestsServices; AServer: TShellDocServer);
var
  mMethod: string;
begin
  for mMethod in TArray<string>.Create(cTreeMethod, cPageMethod, cSearchMethod) do
  begin
    ADispatcher.RegisterConcurrentPlain(mMethod, Responder(AServices, mMethod));
  end;
  if AServer <> nil then
  begin
    ADispatcher.RegisterConcurrentPlain(cServeMethod, ServeResponder(AServer));
  end;
end;

/// <summary>Text AName aus AParams; sonst Fehler InvalidParams für AMethod.</summary>
function Required(const AParams: TJSONValue; const AName, AMethod: string): string;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>(AName, Result)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TDocBrowserRequestText.FieldMissing].Fmt([AName, AMethod]));
  end;
end;

/// <summary>Text AName aus AParams; '' ohne.</summary>
function Optional(const AParams: TJSONValue; const AName: string): string;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>(AName, Result)) then
  begin
    Result := '';
  end;
end;

function Browser(const AServices: TShellAffectedTestsServices; const AParams: TJSONValue): TDocBrowser;
var
  mInput: TDocBrowserInput;
  mUri: string;
begin
  mUri := Optional(AParams, 'textDocument.uri');
  mInput := Default(TDocBrowserInput);
  mInput.Index := AServices.Index;
  mInput.Files := AServices.ProjectFiles();
  mInput.ReadText := AServices.ReadText;
  mInput.BodyDocs := AServices.Settings.SettingsFor(mUri).Hints.XmlDocAtBody;
  mInput.ShowPrivate := SameText(Optional(AParams, 'visibility'), 'all');
  Result := TDocBrowser.Create(mInput);
end;

function OrNull(AValue: TJSONObject): TJSONValue;
begin
  Result := AValue;
  if Result = nil then
  begin
    Result := TJSONNull.Create;
  end;
end;

class function TShellDocBrowserRequest.Handle(const AServices: TShellAffectedTestsServices; const AMethod: string;
  const AParams: TJSONValue): TJSONValue;
var
  mBrowser: TDocBrowser;
  mUnit, mPath, mQuery: string;
  mLimit: Integer;
begin
  mUnit := '';
  mQuery := '';
  if AMethod = cPageMethod then
  begin
    mUnit := Required(AParams, 'unit', AMethod);
  end
  else if AMethod = cSearchMethod then
  begin
    mQuery := Required(AParams, 'query', AMethod);
  end;
  mPath := Optional(AParams, 'path');
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<Integer>('limit', mLimit)) or (mLimit < 1) then
  begin
    mLimit := cDefaultLimit;
  end;
  mBrowser := Browser(AServices, AParams);
  try
    if AMethod = cTreeMethod then
    begin
      Result := mBrowser.Tree;
    end
    else if AMethod = cSearchMethod then
    begin
      Result := mBrowser.Search(mQuery, mLimit);
    end
    else if mPath = '' then
    begin
      Result := OrNull(mBrowser.UnitPage(mUnit));
    end
    else
    begin
      Result := OrNull(mBrowser.SymbolPage(mUnit, mPath));
    end;
  finally
    mBrowser.Free;
  end;
end;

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

{ TShellDocServer }

constructor TShellDocServer.Create(const AServices: TShellAffectedTestsServices;
  const AListeners: THttpListenerFactory; const ALogger: ILogger);
begin
  inherited Create;
  FServices := AServices;
  FListeners := AListeners;
  FLogger := ALogger;
  FLock := TCriticalSection.Create;
  FGeneration := -1;
end;

destructor TShellDocServer.Destroy;
begin
  // Erst den Thread anhalten, dann die Seiten, die er benutzt.
  FreeAndNil(FServer);
  FreeAndNil(FSite);
  FLock.Free;
  inherited;
end;

function TShellDocServer.Source: TDocServeSource;
var
  mServer: TShellDocServer;
begin
  mServer := Self;
  Result := Default(TDocServeSource);
  Result.Title := cTitle;
  Result.NewBrowser :=
    function: TDocBrowser
    begin
      Result := Browser(mServer.FServices, nil);
    end;
  // Neu bauen, sobald sich der Index geändert hat; alle Seiten kommen aus dem einen Thread des HTTP-Servers.
  Result.Refresh :=
    function: Boolean
    var
      mIndex: ISymbolIndex;
      mGeneration: Int64;
    begin
      mIndex := mServer.FServices.Index;
      mGeneration := 0;
      if mIndex <> nil then
      begin
        mGeneration := mIndex.Generation;
      end;
      Result := mGeneration <> mServer.FGeneration;
      mServer.FGeneration := mGeneration;
    end;
end;

function TShellDocServer.Url: string;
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

initialization
  TAtlasTextTables.Add('Shell.Composition.DocBrowser', cTexts);

end.
