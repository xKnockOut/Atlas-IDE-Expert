/// <summary>Anfragen des Doku-Browsers über das Doku-Modell der Projektdateien.</summary>
/// <remarks>
/// Anfragen des Doku-Browsers (#2429) über das Doku-Modell (TDocBrowser) der Projektdateien:
/// - atlas/docTree {textDocument?}: Units mit Doku-Abdeckung. Im Server rechnet TShellDocTree im Hintergrund
///   (TDocTreeJob): Ohne Baum zum Stand kommt sofort {"pending": true}, mit älterem Baum dieser mit "stale": true;
///   die Abdeckung parst jede Datei und dauert in großen Projektgruppen länger als das Zeitlimit einer Anfrage.
///   "projects" nennt je Projekt der Gruppe Datei, Name, Abdeckung und Units (TDocTreeProjects); einen älteren Baum
///   gibt es nur zu denselben Projekten und Dateien, nach einem Projektwechsel kommt "pending".
/// - atlas/docPage {unit, path?}: Seite der Unit, eines Typs ("TTyp"), Mitglieds ("TTyp.Name") oder einer Routine;
///   null, wenn es sie nicht gibt.
/// - atlas/docSearch {query, limit?}: Namen und Kurzdoku, Vorgabe 50 Treffer.
/// - atlas/docServe {textDocument?}: startet beim ersten Aufruf die Webseiten des Doku-Browsers im Server (wie
///   --doc-serve, nur 127.0.0.1, freier Port) und liefert {"url": "http://127.0.0.1:&lt;Port&gt;/"} (#2430); null, wenn
///   sich kein Port öffnen lässt. Die Seiten folgen dem Index (Generation) und enden mit dem Server.
/// textDocument wählt die Einstellungen (hints.xmlDocAtBody); ohne gelten die Vorgaben. "visibility": "all" zeigt
/// auch private Mitglieder (Doku-Fenster, #2430).</remarks>
unit Shell.Composition.DocBrowser;

interface

uses
  System.SysUtils,
  System.JSON,
  System.SyncObjs,
  Atlas.Text.TestSeam,
  Atlas.Common.Http.Contract,
  Atlas.Common.Http.Server,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Logging.Contract,
  Core.DocServe.Site,
  Core.DocBrowser.TreeJob,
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
    /// <summary>Quelle für den Doku-Server mit Titel, Modell und Abgleich.</summary>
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

  /// <summary>atlas/docTree im Hintergrund: ein Baum je Index-Generation, Einstellung und Dateiliste.</summary>
  TShellDocTree = class
  private
    FServices: TShellAffectedTestsServices;
    FJob: TDocTreeJob;
  public
    /// <summary>Doku-Browser mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellAffectedTestsServices);
    /// <summary>Bricht eine laufende Rechnung ab.</summary>
    destructor Destroy; override;
    /// <summary>Antwort auf atlas/docTree mit AParams; der Aufrufer übernimmt sie.</summary>
    function Answer(const AParams: TJSONValue): TJSONValue;
    /// <summary>Wartet auf die laufende Rechnung (Tests).</summary>
    [TestSeam]
    procedure WaitIdle;
  end;

  TShellDocBrowserRequest = class
  public const
    cTreeMethod = 'atlas/docTree';
    cPageMethod = 'atlas/docPage';
    cSearchMethod = 'atlas/docSearch';
    cServeMethod = 'atlas/docServe';
    cDefaultLimit = 50;
  public
    /// <summary>Meldet die drei Anfragen nebenläufig am Verteiler an, atlas/docTree über ATree (nil = ohne
    /// Hintergrund), dazu atlas/docServe über AServer (nil = ohne).</summary>
    class procedure Attach(ADispatcher: TJsonRpcDispatcher; const AServices: TShellAffectedTestsServices;
      ATree: TShellDocTree; AServer: TShellDocServer); static;
    /// <summary>Antwort auf AMethod mit AParams; der Aufrufer übernimmt sie.</summary>
    class function Handle(const AServices: TShellAffectedTestsServices; const AMethod: string;
      const AParams: TJSONValue): TJSONValue; static;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Projects.Contract,
  Core.DocBrowser.Projects,
  Core.Workspace,
  Atlas.Text.LogMarks,
  Atlas.Common.DocBrowser.Model,
  Atlas.Common.Semantics.Hints.Settings;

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

/// <summary>Antwort auf atlas/docTree über ATree; eigene Routine, damit der Handler nur ATree fängt.</summary>
function TreeResponder(ATree: TShellDocTree): TJsonRpcRequestHandler;
begin
  Result :=
    function(const AParams: TJSONValue): TJSONValue
    begin
      Result := ATree.Answer(AParams);
    end;
end;

{ TShellDocBrowserRequest }

class procedure TShellDocBrowserRequest.Attach(ADispatcher: TJsonRpcDispatcher;
  const AServices: TShellAffectedTestsServices; ATree: TShellDocTree; AServer: TShellDocServer);
var
  mMethod: string;
begin
  for mMethod in TArray<string>.Create(cPageMethod, cSearchMethod) do
  begin
    ADispatcher.RegisterConcurrentPlain(mMethod, Responder(AServices, mMethod));
  end;
  if ATree <> nil then
  begin
    ADispatcher.RegisterConcurrentPlain(cTreeMethod, TreeResponder(ATree));
  end
  else
  begin
    ADispatcher.RegisterConcurrentPlain(cTreeMethod, Responder(AServices, cTreeMethod));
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

function Browser(const AServices: TShellAffectedTestsServices; const AParams: TJSONValue;
  const ACancelled: TFunc<Boolean>): TDocBrowser;
var
  mInput: TDocBrowserInput;
  mUri: string;
begin
  mUri := Optional(AParams, 'textDocument.uri');
  mInput := Default(TDocBrowserInput);
  mInput.Index := AServices.Index;
  mInput.Files := AServices.ProjectFiles();
  mInput.ReadText := AServices.ReadText;
  mInput.BodyDocs := THintSettings.From(AServices.Settings.SettingsFor(mUri)).XmlDocAtBody;
  mInput.ShowPrivate := SameText(Optional(AParams, 'visibility'), 'all');
  mInput.Cancelled := ACancelled;
  Result := TDocBrowser.Create(mInput);
end;

/// <summary>Projekte der Arbeitsbereiche mit ihren Dateien; Ordner ohne Projekt fallen weg.</summary>
function ProjectsOf(const AServices: TShellAffectedTestsServices): TArray<TDocTreeProject>;
var
  mWorkspace: TCoreWorkspace;
  mInfo: TProjectInfo;
  mProject: TDocTreeProject;
begin
  Result := nil;
  if AServices.Workspaces = nil then
  begin
    Exit;
  end;
  System.TMonitor.Enter(AServices.Workspaces.Lock);
  try
    for mWorkspace in AServices.Workspaces.Items do
    begin
      mProject := Default(TDocTreeProject);
      mProject.FileName := mWorkspace.Setup.ProjectFile;
      if (mProject.FileName = '') and mWorkspace.State.Project(mInfo) then
      begin
        mProject.FileName := mInfo.FileName;
      end;
      if mProject.FileName = '' then
      begin
        Continue;
      end;
      mProject.Name := ChangeFileExt(ExtractFileName(mProject.FileName), '');
      mProject.Files := mWorkspace.State.ProjectFiles;
      Result := Result + [mProject];
    end;
  finally
    System.TMonitor.Exit(AServices.Workspaces.Lock);
  end;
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
  mTree: TJSONObject;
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
  mBrowser := Browser(AServices, AParams, nil);
  try
    if AMethod = cTreeMethod then
    begin
      mTree := mBrowser.Tree;
      TDocTreeProjects.AddTo(mTree, ProjectsOf(AServices));
      Result := mTree;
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

{ TShellDocTree }

constructor TShellDocTree.Create(const AServices: TShellAffectedTestsServices);
begin
  inherited Create;
  FServices := AServices;
  FJob := TDocTreeJob.Create;
end;

destructor TShellDocTree.Destroy;
begin
  FJob.Free;
  inherited Destroy;
end;

/// <summary>Rechnung des Baums für den Arbeiter; AJson sind die Parameter der Anfrage als Text, denn die Anfrage
/// ist vorbei, wenn der Arbeiter rechnet. AProjects sind die Projekte beim Stellen der Anfrage.</summary>
function TreeCompute(const AServices: TShellAffectedTestsServices; const AJson: string;
  const AProjects: TArray<TDocTreeProject>): TDocTreeCompute;
var
  mServices: TShellAffectedTestsServices;
  mJson: string;
  mProjects: TArray<TDocTreeProject>;
begin
  mServices := AServices;
  mJson := AJson;
  mProjects := AProjects;
  Result :=
    function(const ACancelled: TFunc<Boolean>): string
    var
      mParams: TJSONValue;
      mBrowser: TDocBrowser;
      mTree: TJSONObject;
    begin
      mParams := TJSONValue.ParseJSONValue(mJson);
      try
        mBrowser := Browser(mServices, mParams, ACancelled);
      finally
        mParams.Free;
      end;
      try
        mTree := mBrowser.Tree;
        try
          TDocTreeProjects.AddTo(mTree, mProjects);
          Result := mTree.ToJSON([]);
        finally
          mTree.Free;
        end;
      finally
        mBrowser.Free;
      end;
    end;
end;

function ParamsText(const AParams: TJSONValue): string;
begin
  Result := '{}';
  if AParams <> nil then
  begin
    Result := AParams.ToJSON([]);
  end;
end;

/// <summary>Umfang des Baums: Doku am Rumpf, die Dateien und die Projekte mit ihren Dateien. Ein älterer Baum
/// gilt nur zum selben Umfang.</summary>
function TreeScope(const AServices: TShellAffectedTestsServices; const AParams: TJSONValue;
  const AProjects: TArray<TDocTreeProject>): string;
var
  mBodyDocs: Boolean;
begin
  mBodyDocs := THintSettings.From(AServices.Settings.SettingsFor(Optional(AParams, 'textDocument.uri'))).XmlDocAtBody;
  Result := BoolToStr(mBodyDocs, True) + '|' + string.Join(#10, AServices.ProjectFiles()) + '|' +
    TDocTreeProjects.Scope(AProjects);
end;

/// <summary>Schlüssel des Baums: Stand des Index und Umfang AScope.</summary>
function TreeKey(const AServices: TShellAffectedTestsServices; const AScope: string): string;
var
  mGeneration: Int64;
begin
  mGeneration := 0;
  if AServices.Index <> nil then
  begin
    mGeneration := AServices.Index.Generation;
  end;
  Result := IntToStr(mGeneration) + '|' + AScope;
end;

function TShellDocTree.Answer(const AParams: TJSONValue): TJSONValue;
var
  mOutcome: TDocTreeOutcome;
  mAnswer: TJSONObject;
  mProjects: TArray<TDocTreeProject>;
  mScope: string;
begin
  mProjects := ProjectsOf(FServices);
  // Die IDE nennt ihr aktives Projekt: Solange der Server es nicht kennt (Projektwechsel), gibt es keinen Baum,
  // auch keinen alten.
  if not TDocTreeProjects.Contains(mProjects, Optional(AParams, 'expectedProject')) then
  begin
    mAnswer := TJSONObject.Create;
    mAnswer.AddPair('pending', TJSONBool.Create(True));
    Exit(mAnswer);
  end;
  mScope := TreeScope(FServices, AParams, mProjects);
  try
    mOutcome := FJob.Take(mScope, TreeKey(FServices, mScope),
      TreeCompute(FServices, ParamsText(AParams), mProjects));
  except
    on E: EDocTreeJob do
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInternalError, E.Message));
  end;
  if mOutcome.State = TDocTreeState.Pending then
  begin
    mAnswer := TJSONObject.Create;
    mAnswer.AddPair('pending', TJSONBool.Create(True));
    Exit(mAnswer);
  end;
  mAnswer := TJSONObject.ParseJSONValue(mOutcome.Json) as TJSONObject;
  if mOutcome.State = TDocTreeState.Stale then
  begin
    mAnswer.AddPair('stale', TJSONBool.Create(True));
  end;
  Result := mAnswer;
end;

procedure TShellDocTree.WaitIdle;
begin
  FJob.WaitIdle;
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
      Result := Browser(mServer.FServices, nil, nil);
    end;
  // Baum nach Projekten wie im Doku-Fenster; die Projekte der Arbeitsbereiche bei jeder Anfrage frisch.
  Result.Projects :=
    function: TArray<TDocTreeProject>
    begin
      Result := ProjectsOf(mServer.FServices);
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

initialization
  TAtlasTextTables.Add('Shell.Composition.DocBrowser', cTexts);

end.
