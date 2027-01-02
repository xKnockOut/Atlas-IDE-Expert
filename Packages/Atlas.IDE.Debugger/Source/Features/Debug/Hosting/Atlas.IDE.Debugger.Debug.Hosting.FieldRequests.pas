/// <summary>Felder eines Ausdrucks aus dem Atlas-Index für die Fenster „Auswerten“ und „Variablen“, im Hintergrund
/// erfragt.</summary>
/// <remarks>
/// Felder eines Ausdrucks aus dem Atlas-Index für die Fenster „Auswerten“
/// (#784) und „Variablen“ (#853): atlas/expressionCompletion auf „Ausdruck.“
/// im Hintergrund über Base (TAtlasIdeDebugRequests), die Antwort im Hauptthread.
/// Ohne Server, bei Zeitüberschreitung oder ohne Felder kommt nil. Den Text der
/// Datei gleicht der Aufrufer vorher im Hauptthread ab: Die Sitzung führt ihre
/// Dokumentstände nicht threadsicher. Nach der Freigabe kommt keine Antwort mehr.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.FieldRequests;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.ServerRequests,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Felder im Hauptthread; nil ohne Server oder ohne Felder.</summary>
  TAtlasDebugFieldsArrived = reference to procedure(const AFields: TArray<string>);

  /// <summary>Feldanfragen eines Fensters.</summary>
  TAtlasIdeDebugFieldRequests = class
  public const
    cTimeoutMs = 3000;
  private
    FDebug: TAtlasDebugContext;
    FRequests: TAtlasIdeDebugRequests;
  public
    /// <summary>Noch ohne Anfragen.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Laufende Anfragen verfallen.</summary>
    destructor Destroy; override;
    /// <summary>Felder von AExpression („Ausdruck.“) an AFileName, ALine (0-basiert) holen; mit AWithProperties auch
    /// Eigenschaften. Ohne laufenden Server kommt AArrived sofort mit nil.</summary>
    procedure Start(const AFileName: string; ALine: Integer; const AExpression: string; AWithProperties: Boolean;
      const AArrived: TAtlasDebugFieldsArrived);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.DebugQueries;

{ TAtlasIdeDebugFieldRequests }

constructor TAtlasIdeDebugFieldRequests.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
  FRequests := TAtlasIdeDebugRequests.Create(ADebug.Host.RunRequest);
end;

destructor TAtlasIdeDebugFieldRequests.Destroy;
begin
  FreeAndNil(FRequests);
  inherited Destroy;
end;

procedure TAtlasIdeDebugFieldRequests.Start(const AFileName: string; ALine: Integer; const AExpression: string;
  AWithProperties: Boolean; const AArrived: TAtlasDebugFieldsArrived);
var
  mArrived: TAtlasDebugFieldsArrived;
begin
  mArrived := AArrived;
  if not FRequests.Ask(TAtlasDebugQueries.cExpressionCompletion,
    TAtlasDebugQueries.ExpressionCompletionParams(AFileName, ALine, AExpression, Length(AExpression)), cTimeoutMs,
    procedure(const AAnswer: TJSONValue)
    begin
      mArrived(FDebug.ValueLogic.Evaluate.FieldsOf(AAnswer, AWithProperties));
    end) then
  begin
    mArrived(nil);
  end;
end;

end.
