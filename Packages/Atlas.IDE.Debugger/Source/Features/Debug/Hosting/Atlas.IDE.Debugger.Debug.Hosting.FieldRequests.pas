/// <summary>Felder eines Ausdrucks aus dem Atlas-Index für die Fenster „Auswerten“ und „Variablen“, im Hintergrund
/// erfragt.</summary>
/// <remarks>
/// Felder eines Ausdrucks aus dem Atlas-Index für die Fenster „Auswerten“
/// (#784) und „Variablen“ (#853): atlas/expressionCompletion auf „Ausdruck.“
/// im Hintergrund, die Antwort im Hauptthread über TAtlasMainThread (nach dem
/// Abmelden des Moduls kommt nichts mehr an). Ohne Server, bei Zeitüberschreitung
/// oder ohne Felder kommt nil. Den Text der Datei gleicht der Aufrufer vorher im
/// Hauptthread ab: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
/// Laufende Anfragen halten die Sitzung als rohen Zeiger: Wer die Anfragen
/// freigibt, wartet sie ab (Destroy).</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.FieldRequests;

interface

uses
  System.Classes,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.Plugin.Lsp.Session;

type
  /// <summary>Felder im Hauptthread; nil ohne Server oder ohne Felder.</summary>
  TAtlasDebugFieldsArrived = reference to procedure(const AFields: TArray<string>);

  TAtlasIdeDebugFieldRequests = class
  public const
    cTimeoutMs = 3000;
  private
    FThreads: TAtlasWorkerSlot;
  public
    /// <summary>Legt den Platz für die Hintergrundanfragen an.</summary>
    constructor Create;
    /// <summary>Wartet laufende Anfragen ab.</summary>
    destructor Destroy; override;
    /// <summary>Beendete Anfragen freigeben; mit AWait auch laufende (abwarten).</summary>
    procedure Reap(AWait: Boolean);
    /// <summary>Felder von AExpression („Ausdruck.“) an AFileName, ALine (0-basiert) über ASession holen; mit
    /// AWithProperties auch Eigenschaften.</summary>
    procedure Start(ASession: TLspSession; const AFileName: string; ALine: Integer; const AExpression: string;
      AWithProperties: Boolean; const AArrived: TAtlasDebugFieldsArrived);
    /// <summary>Die Anfrage selbst (im Hintergrund); nil, wenn der Server langsam oder weg ist. AFieldsOf liest die
    /// Felder aus der Antwort.</summary>
    class function Query(ASession: TLspSession; const AFileName: string; ALine: Integer; const AExpression: string;
      AWithProperties: Boolean; const AFieldsOf: TAtlasEvalFieldsOf): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic;

/// <summary>AFields im Hauptthread an AArrived.</summary>
procedure Deliver(const AArrived: TAtlasDebugFieldsArrived; const AFields: TArray<string>);
begin
  TAtlasMainThread.Queue(TAtlasFeature.Debugger,
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger,
        procedure
        begin
          AArrived(AFields);
        end);
    end);
end;

{ TAtlasIdeDebugFieldRequests }

constructor TAtlasIdeDebugFieldRequests.Create;
begin
  inherited Create;
  FThreads := TAtlasWorkerSlot.Create(HInstance);
end;

destructor TAtlasIdeDebugFieldRequests.Destroy;
begin
  if FThreads <> nil then
  begin
    Reap(True);
  end;
  FreeAndNil(FThreads);
  inherited Destroy;
end;

procedure TAtlasIdeDebugFieldRequests.Reap(AWait: Boolean);
begin
  if AWait then
  begin
    FThreads.Stop(TAtlasWorkerSlot.cWaitForever);
  end
  else
  begin
    FThreads.Prune;
  end;
end;

procedure TAtlasIdeDebugFieldRequests.Start(ASession: TLspSession; const AFileName: string; ALine: Integer;
  const AExpression: string; AWithProperties: Boolean; const AArrived: TAtlasDebugFieldsArrived);
var
  mFileName, mExpression: string;
  mArrived: TAtlasDebugFieldsArrived;
  mFieldsOf: TAtlasEvalFieldsOf;
  mWorker: TThread;
begin
  mFileName := AFileName;
  mExpression := AExpression;
  mArrived := AArrived;
  // Die Logik im Hauptthread holen: Der Platz gilt nur dort.
  mFieldsOf := TAtlasDebugEvaluateSlot.Get.FieldsOf;
  mWorker := TThread.CreateAnonymousThread(
    procedure
    begin
      Deliver(mArrived, Query(ASession, mFileName, ALine, mExpression, AWithProperties, mFieldsOf));
    end);
  FThreads.Start(mWorker);
end;

class function TAtlasIdeDebugFieldRequests.Query(ASession: TLspSession; const AFileName: string; ALine: Integer;
  const AExpression: string; AWithProperties: Boolean; const AFieldsOf: TAtlasEvalFieldsOf): TArray<string>;
var
  mResponse: TJSONValue;
begin
  Result := nil;
  try
    mResponse := ASession.ExpressionCompletion(AFileName, ALine, AExpression, Length(AExpression), cTimeoutMs);
    try
      Result := AFieldsOf(mResponse, AWithProperties);
    finally
      mResponse.Free;
    end;
  except
    // Server langsam oder weg: Der Aufrufer zerlegt den Ergebnis-String.
    on ELspClientError do
    begin
      Result := nil;
    end;
  end;
end;

end.
