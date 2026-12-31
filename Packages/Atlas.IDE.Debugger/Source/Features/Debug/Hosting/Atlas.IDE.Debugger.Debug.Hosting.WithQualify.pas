/// <summary>with-Variable für Strg+F7 im Fenster „Auswerten“ (#3491): Der Server qualifiziert den Ausdruck unter dem
/// Cursor.</summary>
/// <remarks>
/// with-Variable für Strg+F7 im Fenster „Auswerten“ (#3491,
/// debug.evaluateWindow.qualifyWith): Der Ausdruck unter dem Cursor geht mit
/// seiner Stelle an atlas/qualifyWithExpression; der Server prüft über die
/// Namensauflösung, ob sein erster Name zu einem with-Element gehört, und
/// stellt es dann voran. Die Anfrage läuft im Hintergrund, die Antwort kommt
/// über TAtlasMainThread (nach dem Abmelden des Moduls nichts mehr). Ohne
/// Server, bei Zeitüberschreitung oder Fehler kommt der Ausdruck unverändert.
/// Den Text der Datei gleicht Start vorher im Hauptthread ab: Die Sitzung führt
/// ihre Dokumentstände nicht threadsicher.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.WithQualify;

interface

uses
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Debugger.Debug.Hosting.CursorExpression;

type
  /// <summary>Auszuwertender Ausdruck im Hauptthread.</summary>
  TAtlasDebugExpressionArrived = reference to procedure(const AExpression: string);

  TAtlasIdeDebugWithQualify = class
  public const
    cTimeoutMs = 1500;
  private class var
    FRequests: TAtlasWorkerSlot;
  public
    /// <summary>Fragt im Hintergrund nach der with-Variable für ACursor und gibt das Ergebnis an AArrived.
    /// False, wenn nicht gefragt wird (abgeschaltet, ohne ASession, ohne Stelle oder lesbare Datei): Dann zeigt
    /// der Aufrufer den Ausdruck selbst.</summary>
    class function Start(ASession: TLspSession; const ACursor: TAtlasCursorExpression;
      const AArrived: TAtlasDebugExpressionArrived): Boolean; static;
    /// <summary>Die Anfrage selbst (im Hintergrund); AExpression, wenn der Server langsam oder weg ist.</summary>
    class function Query(ASession: TLspSession; const AFileName: string; ALine, ACharacter: Integer;
      const AExpression: string): string; static;
    /// <summary>Wartet laufende Anfragen ab und gibt sie frei.</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

/// <summary>AExpression im Hauptthread an AArrived.</summary>
procedure Deliver(const AArrived: TAtlasDebugExpressionArrived; const AExpression: string);
begin
  TAtlasMainThread.Queue(TAtlasFeature.Debugger,
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger,
        procedure
        begin
          AArrived(AExpression);
        end);
    end);
end;

{ TAtlasIdeDebugWithQualify }

class function TAtlasIdeDebugWithQualify.Start(ASession: TLspSession; const ACursor: TAtlasCursorExpression;
  const AArrived: TAtlasDebugExpressionArrived): Boolean;
var
  mSource, mFileName, mExpression: string;
  mLine, mCharacter: Integer;
  mArrived: TAtlasDebugExpressionArrived;
  mWorker: TThread;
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
  mFileName := ACursor.FileName;
  mExpression := ACursor.Expression;
  mLine := ACursor.Line;
  mCharacter := ACursor.Character;
  mArrived := AArrived;
  if FRequests = nil then
  begin
    FRequests := TAtlasWorkerSlot.Create(HInstance);
  end;
  FRequests.Prune;
  mWorker := TThread.CreateAnonymousThread(
    procedure
    begin
      Deliver(mArrived, Query(ASession, mFileName, mLine, mCharacter, mExpression));
    end);
  FRequests.Start(mWorker);
  Result := True;
end;

class function TAtlasIdeDebugWithQualify.Query(ASession: TLspSession; const AFileName: string; ALine,
  ACharacter: Integer; const AExpression: string): string;
begin
  try
    Result := ASession.QualifyWithExpression(AFileName, ALine, ACharacter, AExpression, cTimeoutMs);
  except
    // Server langsam oder weg: der Ausdruck, wie er im Editor steht.
    on ELspClientError do
    begin
      Result := AExpression;
    end;
  end;
end;

class procedure TAtlasIdeDebugWithQualify.Release;
begin
  if FRequests = nil then
  begin
    Exit;
  end;
  FRequests.Stop(TAtlasWorkerSlot.cWaitForever);
  FreeAndNil(FRequests);
end;

end.
