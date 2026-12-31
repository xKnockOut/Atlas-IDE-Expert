/// <summary>Lebenszyklus eines Language Servers (initialize, initialized, shutdown, exit): Guard am Dispatcher, der
/// Anfragen im falschen Zustand ablehnt, und Exitcode.</summary>
/// <remarks>
/// Hängt sich als Guard und mit eigenen Handlern an einen JSON-RPC-Dispatcher und weist Nachrichten ab, die im
/// aktuellen Zustand nicht erlaubt sind.</remarks>
unit Lsp.Adapters.Lifecycle;

interface

uses
  System.SysUtils,
  System.JSON,
  Lsp.Contract,
  Atlas.Common.JsonRpc.Contract;

type
  TLspLifecycle = class(TNoRefCountObject, IJsonRpcFeature)
  private
    FServerName: string;
    FServerVersion: string;
    FCapabilities: TLspCapabilitiesFactory;
    FState: TLspServerState;
    FShutdownReceived: Boolean;
    FInitializeParams: TJSONObject;
    FOnExit: TProc;
    FOnInitialized: TProc;
    /// <summary>Beantwortet initialize: merkt eine Kopie der Parameter und liefert capabilities (vom Rückruf) und
    /// serverInfo.</summary>
    function HandleInitialize(const AParams: TJSONValue): TJSONValue;
    /// <summary>initialized: Der Client bestätigt; jetzt dürfen Features den Arbeitsbereich laden
    /// (OnInitialized).</summary>
    procedure HandleInitialized(const AParams: TJSONValue);
    /// <summary>Beantwortet shutdown mit null und wechselt in ShuttingDown; der Exitcode ist danach 0.</summary>
    function HandleShutdown(const AParams: TJSONValue): TJSONValue;
    /// <summary>exit: wechselt in Exited und ruft OnExit.</summary>
    procedure HandleExit(const AParams: TJSONValue);
    /// <summary>Guard vor jeder Nachricht: EJsonRpcError, wenn AMethod im aktuellen Zustand nicht erlaubt ist; exit ist
    /// immer erlaubt.</summary>
    procedure CheckState(const AMethod: string; AIsRequest: Boolean);
    /// <summary>0 nach shutdown, sonst 1 (Ende ohne geordnetes Herunterfahren).</summary>
    function GetExitCode: Integer;
  public
    /// <summary>ACapabilities liefert die Capabilities für die Antwort auf initialize.</summary>
    constructor Create(const AServerName, AServerVersion: string; const ACapabilities: TLspCapabilitiesFactory);
    destructor Destroy; override;
    /// <summary>Registriert die Handler des Lebenszyklus; Guard setzt der Host am Dispatcher.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Prüfung vor jeder Nachricht für TJsonRpcDispatcher.Guard: weist im falschen Zustand ab.</summary>
    function Guard: TJsonRpcGuard;
    /// <summary>Aktueller Zustand des Servers.</summary>
    property State: TLspServerState read FState;
    /// <summary>Parameter von initialize (Kopie), vorher nil.</summary>
    property InitializeParams: TJSONObject read FInitializeParams;
    /// <summary>0, wenn vor dem Beenden shutdown kam, sonst 1 (LSP-Spezifikation zu exit).</summary>
    property ExitCode: Integer read GetExitCode;
    /// <summary>Wird bei exit aufgerufen, z. B. um die Nachrichtenschleife zu beenden.</summary>
    property OnExit: TProc read FOnExit write FOnExit;
    /// <summary>Wird nach initialized aufgerufen, z. B. um den Arbeitsbereich zu laden.</summary>
    property OnInitialized: TProc read FOnInitialized write FOnInitialized;
  end;

implementation

uses
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLifecycleText = (ServerIsNotInitializedYet, ServerIsAlreadyInitialized, ServerIsShuttingDown, ServerHasShutDown);

const
  cTexts: array[TLifecycleText] of TAtlasText = (
    (De: 'Server ist noch nicht initialisiert'; En: 'Server is not initialized yet'),
    (De: 'Server ist bereits initialisiert'; En: 'Server is already initialized'),
    (De: 'Server wird beendet'; En: 'Server is shutting down'),
    (De: 'Server ist beendet'; En: 'Server has shut down'));

{$SCOPEDENUMS OFF}

{ TLspLifecycle }

constructor TLspLifecycle.Create(const AServerName, AServerVersion: string;
  const ACapabilities: TLspCapabilitiesFactory);
begin
  inherited Create;
  FServerName := AServerName;
  FServerVersion := AServerVersion;
  FCapabilities := ACapabilities;
  FState := TLspServerState.Uninitialized;
end;

destructor TLspLifecycle.Destroy;
begin
  FInitializeParams.Free;
  inherited;
end;

function TLspLifecycle.GetExitCode: Integer;
begin
  if FShutdownReceived then
  begin
    Result := 0;
  end
  else
  begin
    Result := 1;
  end;
end;

/// <summary>Fehler für AMethod im Zustand AState; '' = erlaubt. exit ist in jedem Zustand erlaubt.</summary>
function StateError(AState: TLspServerState; const AMethod: string; out ACode: Integer): string;
begin
  Result := '';
  ACode := TJsonRpcErrorCode.cInvalidRequest;
  if AMethod = TLspLifecycleMethod.cExitNotification then
  begin
    Exit;
  end;
  case AState of
    TLspServerState.Uninitialized:
      if AMethod <> TLspLifecycleMethod.cInitializeRequest then
      begin
        ACode := TLspErrorCode.cServerNotInitialized;
        Result := cTexts[TLifecycleText.ServerIsNotInitializedYet].Text;
      end;
    TLspServerState.Running:
      if AMethod = TLspLifecycleMethod.cInitializeRequest then
      begin
        Result := cTexts[TLifecycleText.ServerIsAlreadyInitialized].Text;
      end;
    TLspServerState.ShuttingDown:
      Result := cTexts[TLifecycleText.ServerIsShuttingDown].Text;
    TLspServerState.Exited:
      Result := cTexts[TLifecycleText.ServerHasShutDown].Text;
  end;
end;

function TLspLifecycle.HandleInitialize(const AParams: TJSONValue): TJSONValue;
var
  mInitializeResult: TJSONObject;
  mCapabilities: TJSONObject;
  mServerInfo: TJSONObject;
begin
  FreeAndNil(FInitializeParams);
  if AParams is TJSONObject then
  begin
    FInitializeParams := TJSONObject(AParams.Clone);
  end;

  mCapabilities := nil;
  if Assigned(FCapabilities) then
  begin
    mCapabilities := FCapabilities();
  end;
  if mCapabilities = nil then
  begin
    mCapabilities := TJSONObject.Create;
  end;

  mServerInfo := TJSONObject.Create;
  mServerInfo.AddPair('name', FServerName);
  mServerInfo.AddPair('version', FServerVersion);

  mInitializeResult := TJSONObject.Create;
  mInitializeResult.AddPair('capabilities', mCapabilities);
  mInitializeResult.AddPair('serverInfo', mServerInfo);

  FState := TLspServerState.Running;
  Result := mInitializeResult;
end;

procedure TLspLifecycle.HandleInitialized(const AParams: TJSONValue);
begin
  // Der Client bestätigt die Initialisierung; jetzt dürfen Features den Arbeitsbereich laden.
  if Assigned(FOnInitialized) then
  begin
    FOnInitialized();
  end;
end;

function TLspLifecycle.HandleShutdown(const AParams: TJSONValue): TJSONValue;
begin
  FShutdownReceived := True;
  FState := TLspServerState.ShuttingDown;
  Result := TJSONNull.Create;
end;

procedure TLspLifecycle.HandleExit(const AParams: TJSONValue);
begin
  FState := TLspServerState.Exited;
  if Assigned(FOnExit) then
  begin
    FOnExit();
  end;
end;

procedure TLspLifecycle.CheckState(const AMethod: string; AIsRequest: Boolean);
var
  mCode: Integer;
  mMessage: string;
begin
  mMessage := StateError(FState, AMethod, mCode);
  if mMessage <> '' then
  begin
    raise EJsonRpcError.Create(mCode, mMessage);
  end;
end;

procedure TLspLifecycle.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterRequest(TLspLifecycleMethod.cInitializeRequest, HandleInitialize);
  ARegistrar.RegisterNotification(TLspLifecycleMethod.cInitializedNotification, HandleInitialized);
  ARegistrar.RegisterRequest(TLspLifecycleMethod.cShutdownRequest, HandleShutdown);
  ARegistrar.RegisterNotification(TLspLifecycleMethod.cExitNotification, HandleExit);
end;

function TLspLifecycle.Guard: TJsonRpcGuard;
begin
  Result := CheckState;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.Lifecycle', cTexts);

end.
