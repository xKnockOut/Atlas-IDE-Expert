/// <summary>with-Variable für Strg+F7 im Fenster „Auswerten“ (#3491): Der Server qualifiziert den Ausdruck unter dem
/// Cursor.</summary>
/// <remarks>
/// with-Variable für Strg+F7 im Fenster „Auswerten“ (#3491,
/// debug.evaluateWindow.qualifyWith): Der Ausdruck unter dem Cursor geht mit
/// seiner Stelle an atlas/qualifyWithExpression; der Server prüft über die
/// Namensauflösung, ob sein erster Name zu einem with-Element gehört, und
/// stellt es dann voran. Die Anfrage läuft im Hintergrund über Base
/// (TAtlasIdeDebugRequests), die Antwort kommt im Hauptthread. Ohne Server, bei Zeitüberschreitung oder Fehler
/// kommt der Ausdruck unverändert.
/// Den Text der Datei gleicht Start vorher im Hauptthread ab: Die Sitzung führt
/// ihre Dokumentstände nicht threadsicher.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.WithQualify;

interface

uses
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Debugger.Debug.Hosting.CursorExpression,
  Atlas.IDE.Debugger.Debug.Hosting.ServerRequests,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Auszuwertender Ausdruck im Hauptthread.</summary>
  TAtlasDebugExpressionArrived = reference to procedure(const AExpression: string);

  /// <summary>Anfragen nach der with-Variable zum Ausdruck am Cursor.</summary>
  TAtlasIdeDebugWithQualify = class
  public const
    cTimeoutMs = 1500;
  private
    FDebug: TAtlasDebugContext;
    FRequests: TAtlasIdeDebugRequests;
  public
    /// <summary>Noch ohne Anfragen.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    destructor Destroy; override;
    /// <summary>Fragt im Hintergrund nach der with-Variable für ACursor und gibt das Ergebnis an AArrived.
    /// False, wenn nicht gefragt wird (abgeschaltet, ohne ASession, ohne Stelle oder lesbare Datei): Dann zeigt
    /// der Aufrufer den Ausdruck selbst.</summary>
    function Start(ASession: TLspSession; const ACursor: TAtlasCursorExpression;
      const AArrived: TAtlasDebugExpressionArrived): Boolean;
    /// <summary>Laufende Anfragen verfallen.</summary>
    procedure Release;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.DebugQueries,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

{ TAtlasIdeDebugWithQualify }

constructor TAtlasIdeDebugWithQualify.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

destructor TAtlasIdeDebugWithQualify.Destroy;
begin
  Release;
  inherited Destroy;
end;

function TAtlasIdeDebugWithQualify.Start(ASession: TLspSession; const ACursor: TAtlasCursorExpression;
  const AArrived: TAtlasDebugExpressionArrived): Boolean;
var
  mSource, mExpression: string;
  mArrived: TAtlasDebugExpressionArrived;
begin
  Result := False;
  if not TAtlasDebuggerSettings.Current.DebugEvaluateQualifyWith or (ASession = nil) or (ACursor.Character < 0) then
  begin
    Exit;
  end;
  if (ACursor.FileName = '') or (Trim(ACursor.Expression) = '') or
    not TAtlasIdeFiles.SourceText(ACursor.FileName, mSource) then
  begin
    Exit;
  end;
  // Im Hauptthread abgleichen: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  ASession.Sync(ACursor.FileName, mSource);
  mExpression := ACursor.Expression;
  mArrived := AArrived;
  if FRequests = nil then
  begin
    FRequests := TAtlasIdeDebugRequests.Create(FDebug.Host.RunRequest);
  end;
  Result := FRequests.Ask(TAtlasDebugQueries.cQualifyWith,
    TAtlasDebugQueries.QualifyWithParams(ACursor.FileName, ACursor.Line, ACursor.Character, mExpression), cTimeoutMs,
    procedure(const AAnswer: TJSONValue)
    begin
      mArrived(TAtlasDebugQueries.QualifiedExpression(AAnswer, mExpression));
    end);
end;

procedure TAtlasIdeDebugWithQualify.Release;
begin
  FreeAndNil(FRequests);
end;

end.
