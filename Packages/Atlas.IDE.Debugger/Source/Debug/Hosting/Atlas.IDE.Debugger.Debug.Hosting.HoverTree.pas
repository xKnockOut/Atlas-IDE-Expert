/// <summary>Debug-Hover in der IDE: Wert aufklappen und geänderte Werte zeigen.</summary>
/// <remarks>
/// Debug-Hover aufklappen und geänderte Werte zeigen (#895) in der IDE:
///   - Decorate (über IAtlasDebugValueDetails im Hover): Baum zum Wert unter der Maus (TAtlasHoverTree) und
///     alter Wert aus TAtlasValueChanges. Ausstehende Auswertungen holt Pump der Reihe nach: Werte über
///     TAtlasIdeDebugValues (verzögerte Antworten des Win64-Debuggers füllen die Zeile nach, die IDE wartet nie),
///     Eigenschaften über atlas/expressionCompletion im Hintergrund. Danach zeichnet der Tooltip neu.
///   - Row (an OnDebugRow): Zeile auf- bzw. zuklappen, Getter auswerten, weitere zeigen.
///   - Aktionen neben „Anheften“ und „Ändern …“, für die gewählte Zeile: Kopieren (Wert; mit Umschalt
///     „Ausdruck = Wert“) und Beobachten (Fenster „Auswerten“ von Atlas mit dem Ausdruck).
///   - Halt: Kontext aus Thread und Methode für den Vergleich; Fortsetzen verwirft den Baum, das Ende der Sitzung
///     auch die gemerkten Werte.
/// debug.hoverExpand aus: keine Zeilen, keine Aktionen; debug.hoverChanges aus: keine Markierung; beide aus:
/// nichts angemeldet. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.HoverTree;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract.HoverTree,
  Atlas.IDE.Debugger.Debug.Hosting.IdeValues,
  Atlas.IDE.Debugger.Debug.Hosting.StopView;

type
  /// <summary>Anfrage AMethod mit AParamsJson im Hintergrund an den laufenden Server; ADone im Hauptthread, nur
  /// solange das Modul angemeldet ist. False = nicht gestartet (kein Server).</summary>
  TAtlasHoverTreeRequestRunner = reference to function(const AMethod, AParamsJson: string;
    const ADone: TProc<string>): Boolean;

  TAtlasIdeDebugHoverTree = class(TAtlasIdeDebugStopView)
  public const
    /// <summary>Ids der Aktionen im Debug-Hover.</summary>
    cCopyAction = 895;
    cWatchAction = 8951;
  private class var
    FInstance: TAtlasIdeDebugHoverTree;
  private
    FChanges: IAtlasValueChanges;
    FTree: IAtlasHoverTree;
    FDebug: TAtlasIdeDebugValues;
    FRequest: TAtlasHoverTreeRequestRunner;
    FRefresh: TProc;
    FFileName: string;
    FLine: Integer;
    /// <summary>Eine Auswertung bzw. Anfrage läuft; Antworten älterer Generationen (vor Halt, Fortsetzen) zählen
    /// nicht.</summary>
    FBusy: Boolean;
    FGeneration: Integer;
    /// <summary>Legt Baum, Änderungen und Auswerter an; ARequest schickt Anfragen an den Server.</summary>
    constructor Create(const ARequest: TAtlasHoverTreeRequestRunner);
    /// <summary>Übernimmt Höchstzahl der Kinder und Anzeige der Änderungen aus den Einstellungen.</summary>
    procedure ApplySettings;
    /// <summary>Baum verwerfen; AEnded: auch die gemerkten Werte (Ende der Sitzung).</summary>
    procedure Forget(AEnded: Boolean);
    /// <summary>Nächste Auswertung starten, wenn keine läuft.</summary>
    procedure Pump;
    /// <summary>Wertet den Ausdruck der ausstehenden Anfrage ARequest aus und trägt das Ergebnis in den Baum.</summary>
    procedure Evaluate(const ARequest: TAtlasHoverTreeRequest);
    /// <summary>Fragt den Server nach den Feldern des Ausdrucks von ARequest.</summary>
    procedure AskServer(const ARequest: TAtlasHoverTreeRequest);
    /// <summary>Antwort angekommen: Tooltip neu zeichnen, weiter mit der nächsten.</summary>
    procedure Answered(AGeneration: Integer);
    /// <summary>Thread und Methode des Halts; '' ohne angehaltenen Prozess.</summary>
    class function Context: string; static;
    /// <summary>Kopiert den Wert AValue; mit Umschalttaste als „Ausdruck = Wert“.</summary>
    class procedure Copy(const AValue: TAtlasDebugValue); static;
  protected
    procedure SessionStopped; override;
    procedure SessionResumed; override;
    procedure SessionEnded; override;
  public
    destructor Destroy; override;
    /// <summary>Teil starten; ARequest schickt Anfragen an den laufenden Server (Eigenschaften).</summary>
    class procedure Start(const ARequest: TAtlasHoverTreeRequestRunner); static;
    /// <summary>Gibt die Instanz frei.</summary>
    class procedure Release; static;
    /// <summary>Ist die Funktion gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>debug.hoverExpand oder debug.hoverChanges an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>AValue an AFileName, ALine (1-basiert) mit Zeilen und altem Wert; ARefresh, sobald ausstehende
    /// Kinder da sind.</summary>
    class function Decorate(const AValue: TAtlasDebugValue; const AFileName: string; ALine: Integer;
      const ARefresh: TProc): TAtlasDebugValue; static;
    /// <summary>Klick auf Zeile ARow (-1 der Wert selbst).</summary>
    class procedure Row(ARow: Integer); static;
    /// <summary>Kopieren und Beobachten für AValue (die gewählte Zeile).</summary>
    class function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>; static;
    /// <summary>Aktion AAction für AValue; False, wenn sie nicht hierher gehört.</summary>
    class function Act(const AValue: TAtlasDebugValue; AAction: Integer): Boolean; static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Winapi.Windows,
  Vcl.Clipbrd,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Hover.DebugValue,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluate,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesTexts,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasIdeDebugHoverTree }

constructor TAtlasIdeDebugHoverTree.Create(const ARequest: TAtlasHoverTreeRequestRunner);
var
  mTexts: TAtlasHoverTreeTexts;
begin
  inherited Create;
  FRequest := ARequest;
  FChanges := TAtlasDebugHoverTreeSlot.Get.NewChanges();
  FTree := TAtlasDebugHoverTreeSlot.Get.NewTree(FChanges);
  FDebug := TAtlasIdeDebugValues.Create;
  mTexts := Default(TAtlasHoverTreeTexts);
  mTexts.Evaluate := TAtlasValuesStrings.Text(TAtlasValuesTextId.HoverTreeEvaluate);
  mTexts.Pending := TAtlasValuesStrings.Text(TAtlasValuesTextId.HoverTreePending);
  mTexts.More := TAtlasValuesStrings.Text(TAtlasValuesTextId.HoverTreeMore);
  FTree.SetTexts(mTexts);
  ApplySettings;
end;

destructor TAtlasIdeDebugHoverTree.Destroy;
begin
  // Laufende Auswertung verwerfen: ihr Rückruf erreicht das Objekt nicht mehr.
  if FDebug <> nil then
  begin
    FDebug.Cancel;
  end;
  FreeAndNil(FDebug);
  FTree := nil;
  FChanges := nil;
  FRequest := nil;
  FRefresh := nil;
  inherited Destroy;
end;

procedure TAtlasIdeDebugHoverTree.ApplySettings;
var
  mSettings: TAtlasDebuggerValues;
begin
  mSettings := TAtlasDebuggerSettings.Current;
  FTree.SetMaxChildren(mSettings.DebugHoverMaxChildren);
  FTree.SetShowChanges(mSettings.DebugHoverChanges);
end;

procedure TAtlasIdeDebugHoverTree.SessionStopped;
begin
  Forget(False);
  FChanges.BeginStop(Context);
end;

procedure TAtlasIdeDebugHoverTree.SessionResumed;
begin
  Forget(False);
end;

procedure TAtlasIdeDebugHoverTree.SessionEnded;
begin
  Forget(True);
end;

procedure TAtlasIdeDebugHoverTree.Forget(AEnded: Boolean);
begin
  FDebug.Cancel;
  Inc(FGeneration);
  FBusy := False;
  if AEnded then
  begin
    FTree.Clear;
    FChanges.Clear;
  end
  else
  begin
    FTree.Reset;
  end;
end;

procedure TAtlasIdeDebugHoverTree.Pump;
var
  mRequest, mLast: TAtlasHoverTreeRequest;
begin
  // Sofortige Antworten (Win32) gehen in einer Schleife; verzögerte (Win64) und der Server melden sich später.
  mLast := Default(TAtlasHoverTreeRequest);
  while not FBusy and FTree.NextRequest(mRequest) do
  begin
    // Dieselbe Anfrage noch einmal: Die Antwort hat nichts bewegt, nicht im Kreis fragen.
    if (mRequest.Key = mLast.Key) and (mRequest.Expression = mLast.Expression) then
    begin
      Exit;
    end;
    mLast := mRequest;
    if mRequest.Properties then
    begin
      AskServer(mRequest);
    end
    else
    begin
      Evaluate(mRequest);
    end;
  end;
end;

procedure TAtlasIdeDebugHoverTree.Evaluate(const ARequest: TAtlasHoverTreeRequest);
var
  mGeneration: Integer;
  mKey: string;
  mValue: TAtlasDebugValue;
  mDone: TAtlasDebugValueEvent;
begin
  mGeneration := FGeneration;
  mKey := ARequest.Key;
  FBusy := True;
  // Typisierte Variable: Evaluate ist überladen.
  mDone :=
    procedure(const AValue: TAtlasDebugValue)
    begin
      // Verzögert (Win64): Antwort im Hauptthread; nach Release hat FDebug sie verworfen.
      if (FInstance = nil) or (mGeneration <> FInstance.FGeneration) then
      begin
        Exit;
      end;
      FInstance.FTree.SetResult(mKey, AValue.State = TAtlasDebugValueState.Value, AValue.Text);
      FInstance.Answered(mGeneration);
    end;
  mValue := FDebug.Evaluate(ARequest.Expression, FFileName, FLine, ARequest.SideEffects, mDone);
  if mValue.State = TAtlasDebugValueState.Pending then
  begin
    Exit;
  end;
  FTree.SetResult(mKey, mValue.State = TAtlasDebugValueState.Value, mValue.Text);
  FBusy := False;
end;

procedure TAtlasIdeDebugHoverTree.AskServer(const ARequest: TAtlasHoverTreeRequest);
var
  mGeneration: Integer;
  mKey: string;
begin
  mGeneration := FGeneration;
  mKey := ARequest.Key;
  FBusy := True;
  if Assigned(FRequest) and FRequest('atlas/expressionCompletion', TAtlasDebugHoverTreeSlot.Get.CompletionParams(
    TLspSession.PathToUri(FFileName), FLine - 1, ARequest.Expression),
    procedure(AAnswer: string)
    begin
      if (FInstance = nil) or (mGeneration <> FInstance.FGeneration) then
      begin
        Exit;
      end;
      FInstance.FTree.SetProperties(mKey, TAtlasDebugHoverTreeSlot.Get.PropertiesOf(AAnswer));
      FInstance.Answered(mGeneration);
    end) then
  begin
    Exit;
  end;
  // Ohne Server: nur die Felder aus dem Debugger.
  FTree.SetProperties(mKey, nil);
  FBusy := False;
end;

procedure TAtlasIdeDebugHoverTree.Answered(AGeneration: Integer);
begin
  if AGeneration <> FGeneration then
  begin
    Exit;
  end;
  FBusy := False;
  if Assigned(FRefresh) then
  begin
    FRefresh();
  end;
  Pump;
end;

class function TAtlasIdeDebugHoverTree.Context: string;
var
  mThread: IOTAThread;
begin
  Result := '';
  mThread := TAtlasIdeDebugValues.StoppedThread;
  if (mThread = nil) or (mThread.GetCallCount < 1) then
  begin
    Exit;
  end;
  try
    // Kopf des obersten Rahmens ohne Argumente: „Unit.TKlasse.Methode“ (Rahmen zählen ab 1).
    Result := mThread.GetCallHeader(1);
    if Pos('(', Result) > 0 then
    begin
      Result := System.Copy(Result, 1, Pos('(', Result) - 1);
    end;
    Result := IntToStr(mThread.OSThreadID) + ':' + Trim(Result);
  except
    // Sitzung beim Lesen beendet ("disconnected session"): ohne Kontext kein Vergleich.
    on E: Exception do
    begin
      TAtlasGuard.Log('Debugger: Aufrufkopf nicht lesbar: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      Result := '';
    end;
  end;
end;

class procedure TAtlasIdeDebugHoverTree.Copy(const AValue: TAtlasDebugValue);
begin
  // Mit Umschalt: „Ausdruck = Wert“.
  if GetKeyState(VK_SHIFT) < 0 then
  begin
    Clipboard.AsText := AValue.Expression + ' = ' + AValue.Text;
  end
  else
  begin
    Clipboard.AsText := AValue.Text;
  end;
end;

class procedure TAtlasIdeDebugHoverTree.Start(const ARequest: TAtlasHoverTreeRequestRunner);
begin
  if FInstance <> nil then
  begin
    FInstance.ApplySettings;
    Exit;
  end;
  FInstance := TAtlasIdeDebugHoverTree.Create(ARequest);
  FInstance.Listen;

  TAtlasIdeDebugSession.Start;
end;

class procedure TAtlasIdeDebugHoverTree.Release;
var
  mInstance: TAtlasIdeDebugHoverTree;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  mInstance := FInstance;
  FInstance := nil;
  mInstance.Free;
end;

class function TAtlasIdeDebugHoverTree.Started: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeDebugHoverTree.Enabled: Boolean;
var
  mDebugger: TAtlasDebuggerValues;
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  mDebugger := TAtlasDebuggerSettings.From(mSettings);
  Result := mSettings.Enabled and (mDebugger.DebugHoverExpand or mDebugger.DebugHoverChanges);
end;

class function TAtlasIdeDebugHoverTree.Decorate(const AValue: TAtlasDebugValue; const AFileName: string;
  ALine: Integer; const ARefresh: TProc): TAtlasDebugValue;
var
  mSettings: TAtlasDebuggerValues;
begin
  Result := AValue;
  if (FInstance = nil) or (AValue.State <> TAtlasDebugValueState.Value) or (AValue.Expression = '') then
  begin
    Exit;
  end;
  mSettings := TAtlasDebuggerSettings.Current;
  FInstance.ApplySettings;
  FInstance.FRefresh := ARefresh;
  FInstance.FFileName := AFileName;
  FInstance.FLine := ALine;
  if mSettings.DebugHoverExpand then
  begin
    // Ein Wert mit Aufruf kommt nur mit Erlaubnis in den Hover; seine Kinder brauchen dieselbe (#3110).
    FInstance.FTree.SetAllowCalls(TAtlasDebugExpression.HasCall(AValue.Expression));
    FInstance.FTree.Bind(AValue.Expression, AValue.Text);
    // Erst auswerten: Sofortige Antworten stehen so gleich in den Zeilen.
    FInstance.Pump;
    Result := FInstance.FTree.Decorate(AValue);
  end
  else if mSettings.DebugHoverChanges then
  begin
    Result.OldText := FInstance.FChanges.Observe(AValue.Expression, AValue.Text);
  end;
end;

class procedure TAtlasIdeDebugHoverTree.Row(ARow: Integer);
begin
  if (FInstance <> nil) and FInstance.FTree.Click(ARow) then
  begin
    FInstance.Pump;
  end;
end;

class function TAtlasIdeDebugHoverTree.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
begin
  Result := nil;
  if (FInstance = nil) or (AValue.State <> TAtlasDebugValueState.Value) or
    not TAtlasDebuggerSettings.Current.DebugHoverExpand then
  begin
    Exit;
  end;
  Result := [TAtlasDebugValueFix.Create(cCopyAction, TAtlasValuesStrings.Text(TAtlasValuesTextId.HoverTreeCopy))];
  if TAtlasIdeDebugEvaluate.Started then
  begin
    Result := Result + [TAtlasDebugValueFix.Create(cWatchAction,
      TAtlasValuesStrings.Text(TAtlasValuesTextId.HoverTreeWatch))];
  end;
end;

class function TAtlasIdeDebugHoverTree.Act(const AValue: TAtlasDebugValue; AAction: Integer): Boolean;
begin
  Result := (FInstance <> nil) and ((AAction = cCopyAction) or (AAction = cWatchAction));
  if not Result then
  begin
    Exit;
  end;
  if AAction = cCopyAction then
  begin
    Copy(AValue);
  end
  else
  begin
    TAtlasIdeDebugEvaluate.ShowWindow(AValue.Expression);
  end;
end;

end.
