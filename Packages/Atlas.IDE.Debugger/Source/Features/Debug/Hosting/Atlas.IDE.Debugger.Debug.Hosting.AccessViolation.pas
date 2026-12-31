/// <summary>Zugriffsverletzung erklären in der IDE: Halt auswerten, Ketten beim Server erfragen, Glieder prüfen und die
/// Erklärung zeigen.</summary>
/// <remarks>
/// Zugriffsverletzung erklären (#865) in der IDE:
///   - Auslöser: Halt wegen einer Exception aus dem Exception-Verlauf (#517). Atlas prüft nur
///     EAccessViolation bzw. EExternalException mit C0000005 (TAtlasAvMessage) und nur, wenn der oberste
///     Rahmen eigener Code mit Quelltext ist (#578): Dort steht der Ausführungspunkt, und dort wertet der
///     Debugger aus. Liegt der Fehler in der RTL oder ohne Quelltext, bleibt es bei der Meldung.
///   - Warten: wie die Exception-Leiste, bis kein modales Fenster (Dialog der IDE) mehr offen ist und der Prozess
///     noch am selben Halt steht; ShowWaitMs höchstens.
///   - Zerlegen: atlas/accessChains (TLspSession.AccessChains) im Hintergrund-Thread; den Text der Datei gleicht
///     Atlas vorher im Hauptthread ab. Startet keinen Server.
///   - Auswerten: TAtlasAvAnalysis fragt, Atlas antwortet über TAtlasIdeDebugThreadValues im Hauptthread in
///     Zeitscheiben von höchstens SliceMs (wie die Werte im Editor, #508); verzögerte Antworten (LLDB)
///     höchstens DeferredTimeoutMs. Ohne debug.explainAccessViolation.allowCalls ohne Nebenwirkungen (eseNone):
///     Glieder mit Getter oder Aufruf bleiben „nicht ausgewertet“.
///   - Ergebnis: in der Exception-Leiste (TAtlasIdeDebugExceptionBar.Explain), sonst (debug.exceptionBanner aus)
///     als Zeilen in den Meldungen. Das schuldige Glied unterstreicht Atlas im Editor, bis weitergelaufen wird.
///   - Knöpfe der Leiste: „Wo wird X zugewiesen?“ (OnWhereAssigned, #690), „Ausdruck auswerten“ (OnEvaluate,
///     #784), „Erklärung kopieren“. Was die ersten beiden tun, setzt die Zusammensetzung.
///   - Modul der Fehleradresse (#1820, debug.moduleOfAddress): beim Halt die geladenen Module lesen
///     (TAtlasIdeDebugModules) und das Modul der Adresse hinter der Erklärung nennen. Liegt der Halt nicht in
///     eigenem Code, ist das Modul die ganze Erklärung („Adresse liegt in vcl290.bpl (RTL/VCL)“ mit der letzten
///     eigenen Stelle); gezeigt wird sie wie sonst erst, wenn der Dialog der IDE zu ist.
///   - Fortsetzen, neuer Halt, Ende der Sitzung verwerfen Ergebnis, Unterstreichung und laufende Arbeit.
/// Ohne debug.explainAccessViolation ist nichts angemeldet. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.AccessViolation;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Winapi.Windows,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.Plugin.Lsp.AccessChains,
  Atlas.IDE.Debugger.Debug.Contract.AccessViolation,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.AccessViolationUnderline,
  Atlas.IDE.Debugger.Debug.Hosting.Modules,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadEvaluator,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

type
  /// <summary>Laufende Sitzung oder nil; startet keinen Server.</summary>
  TAtlasAvSessionFunc = reference to function: TLspSession;
  /// <summary>„Wo wird AName zugewiesen?“ an der Stelle des Namens (0-basiert).</summary>
  TAtlasAvWhereAssignedProc = reference to procedure(const AFileName: string; ALine, ACharacter: Integer;
    const AName: string);
  TAtlasAvEvaluateProc = reference to procedure(const AExpression: string);

  TAtlasIdeDebugAccessViolation = class
  public const
    cSliceMs = 30;
    cTickMs = 10;
    cWaitMs = 100;
    /// <summary>So lange wartet Atlas höchstens, bis der Dialog der IDE zu ist.</summary>
    cShowWaitMs = 120000;
    /// <summary>So lange wartet Atlas auf einen verzögerten Wert (LLDB).</summary>
    cDeferredTimeoutMs = 2000;
    cRequestTimeoutMs = 5000;
  private type
    TListener = class(TAtlasDebugListener)
    public
      procedure DebugStarted; override;
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
    {$SCOPEDENUMS ON}
    TPhase = (Idle, Wait, Request, Evaluate);
    /// <summary>Nach einer Antwort: weiter, auf den verzögerten Wert warten oder fertig bzw. verworfen.</summary>
    TSliceStep = (Next, Wait, Stopped);
    {$SCOPEDENUMS OFF}
    THooks = record
      Session: TAtlasAvSessionFunc;
      Message: TProc<string>;
      WhereAssigned: TAtlasAvWhereAssignedProc;
      Evaluate: TAtlasAvEvaluateProc;
    end;
    TProgress = record
      Phase: TPhase;
      Stop: Integer;
      Request: Integer;
      Since: UInt64;
      Quiet: Integer;
    end;
    /// <summary>Verzögerter Wert (LLDB) und seit wann Atlas auf ihn wartet.</summary>
    TDeferred = record
      Active: Boolean;
      Since: UInt64;
    end;
    /// <summary>Was zum Halt gehört: Meldung, Ort, Zeigergröße und abgeglichener Text der Datei.
    /// </summary>
    TStopFacts = record
      /// <summary>Halt der Exception; Header liest daraus Klasse und Meldung (#2460).</summary>
      ExceptionStop: TAtlasDebugExceptionStop;
      Access: TAtlasAvMessage;
      FileName: string;
      Line: Integer;
      PointerSize: Integer;
      Lines: TArray<string>;
      /// <summary>Modul der Fehleradresse (#1820; Known = False ohne).</summary>
      Note: TAtlasDebugModuleNote;
      /// <summary>Halt nicht in eigenem Code: nur das Modul nennen, nichts auswerten.</summary>
      ModuleOnly: Boolean;
      /// <summary>„Datei:Zeile“ (1-basiert).</summary>
      function Place: string;
      /// <summary>Klasse, Meldung und Ort für die Überschrift.</summary>
      function Header: string;
    end;
    TOutcome = record
      Explanation: TAtlasDebugBannerExplanation;
      Culprit: TAtlasAvLink;
      HasCulprit: Boolean;
    end;
  private class var
    FInstance: TAtlasIdeDebugAccessViolation;
  private
    FHooks: THooks;
    FListener: IAtlasDebugListener;
    FHandler: Integer;
    FTimer: TTimer;
    FWorkers: TAtlasWorkerSlot;
    /// <summary>Eigene Auswertungen im angehaltenen Thread (BeginInternal/EndInternal darin).</summary>
    FEvaluator: TAtlasIdeDebugThreadValues;
    FAnalysis: IAtlasAvAnalysis;
    FProgress: TProgress;
    FDeferred: TDeferred;
    FFacts: TStopFacts;
    FOutcome: TOutcome;
    FUnderline: TAtlasIdeAvUnderline;
    /// <summary>Legt den Ablauf mit der Sitzungsquelle ASession und der Meldungsausgabe AMessage an; Start ruft ihn
    /// auf.</summary>
    constructor Create(const ASession: TAtlasAvSessionFunc; const AMessage: TProc<string>);
    /// <summary>Neuer Exception-Halt AStop: verwirft eine laufende Erklärung und beginnt eine neue, wenn sie
    /// passt.</summary>
    procedure ExceptionTaken(const AStop: TAtlasDebugExceptionStop);
    /// <summary>Bricht die laufende Erklärung ab: Anfrage ungültig, Zeitgeber aus, verzögerte Auswertung
    /// abgebrochen.</summary>
    procedure Drop;

    /// <summary>Zeitgeber: führt die aktuelle Phase der Erklärung einen Schritt weiter.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Wartet, bis der Halt steht; bricht ab, wenn der Debugger weiterläuft oder die Wartezeit um
    /// ist.</summary>
    procedure CheckWait;
    /// <summary>Fragt den Server nach den Ketten an der Zugriffsstelle; ohne Server sofort mit Fehlermeldung.</summary>
    procedure Ask;
    /// <summary>Antwort ARequest des Servers mit den Ketten AChains: startet die Analyse, wenn die Anfrage noch gilt
    /// und der Halt steht.</summary>
    procedure Accept(ARequest: Integer; const AChains: TAtlasAvChains);
    /// <summary>Wertet einen Teil der offenen Fragen der Analyse aus; bricht ab, wenn der Halt nicht mehr
    /// steht.</summary>
    procedure EvaluateSlice;
    /// <summary>Wartet Atlas noch auf den verzögerten Wert? Nach DeferredTimeoutMs als Fehler weiter.</summary>
    function DeferredPending: Boolean;
    /// <summary>Wertet die Frage ARequest im angehaltenen Thread aus; das Ergebnis sagt, ob es weitergeht oder gewartet
    /// wird.</summary>
    function EvaluateOne(const ARequest: TAtlasAvRequest): TSliceStep;
    /// <summary>atlas/accessChains im Hintergrund; die Antwort geht an Accept.</summary>
    procedure Fetch(ASession: TLspSession);
    /// <summary>Verzögerter Wert AValue ist da: gibt ihn als Antwort an die Analyse.</summary>
    procedure DeferredDone(const AValue: TAtlasDebugValue);
    /// <summary>Schließt die Analyse ab, merkt die Ursache und zeigt die Erklärung.</summary>
    procedure Finish;
    /// <summary>Zeigt die Erklärung AExplanation in der Exception-Leiste, mit dem Modul der Fehleradresse als
    /// Zusatz.</summary>
    procedure Publish(const AExplanation: TAtlasDebugBannerExplanation);
    /// <summary>Führt den Knopf AAction der Exception-Leiste aus, solange eine fertige Erklärung steht.</summary>
    procedure RunAction(AAction: TAtlasDebugBarAction);
    /// <summary>Steht noch derselbe Halt, mit dem die Erklärung begann?</summary>
    function StillStopped: Boolean;
  public
    destructor Destroy; override;
    /// <summary>Legt die einzige Instanz an und meldet sie bei Sitzung und Exception-Verlauf an; ASession liefert die
    /// Server-Sitzung.</summary>
    class procedure Start(const ASession: TAtlasAvSessionFunc; const AMessage: TProc<string>); static;
    /// <summary>Meldet die Instanz ab und gibt sie frei; ohne Instanz nichts.</summary>
    class procedure Release; static;
    /// <summary>Ist die Instanz angelegt?</summary>
    class function Started: Boolean; static;
    /// <summary>debug.explainAccessViolation an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Knopf „Wo wird X zugewiesen?“; nil = kein Knopf.</summary>
    class procedure SetWhereAssigned(const AProc: TAtlasAvWhereAssignedProc); static;
    /// <summary>Knopf „Ausdruck auswerten“; nil = kein Knopf.</summary>
    class procedure SetEvaluate(const AProc: TAtlasAvEvaluateProc); static;
  end;

implementation

uses
  Vcl.Forms,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionBar,
  Atlas.IDE.Debugger.Debug.Hosting.AccessViolationView,
  Atlas.IDE.Debugger.Debug.Hosting.AccessViolationTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.Text.LogMarks;

{ TAtlasIdeDebugAccessViolation.TListener }

procedure TAtlasIdeDebugAccessViolation.TListener.DebugStarted;
begin
  if FInstance <> nil then
  begin
    FInstance.Drop;
  end;
end;

procedure TAtlasIdeDebugAccessViolation.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  // Neuer Halt: Das Ergebnis des alten gilt nicht mehr; ExceptionTaken kommt danach, wenn es eine Exception ist.
  if (FInstance <> nil) and (TAtlasIdeDebugSession.StopCount <> FInstance.FProgress.Stop) then
  begin
    FInstance.Drop;
  end;
end;

procedure TAtlasIdeDebugAccessViolation.TListener.DebugResumed;
begin
  if FInstance <> nil then
  begin
    FInstance.Drop;
  end;
end;

procedure TAtlasIdeDebugAccessViolation.TListener.DebugEnded;
begin
  if FInstance <> nil then
  begin
    FInstance.Drop;
  end;
end;

{ TAtlasIdeDebugAccessViolation }

constructor TAtlasIdeDebugAccessViolation.Create(const ASession: TAtlasAvSessionFunc; const AMessage: TProc<string>);
begin
  inherited Create;
  FHooks.Session := ASession;
  FHooks.Message := AMessage;
  FEvaluator := TAtlasIdeDebugThreadValues.Create;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FUnderline := TAtlasIdeAvUnderline.Create;
end;

destructor TAtlasIdeDebugAccessViolation.Destroy;
begin
  FreeAndNil(FUnderline);
  FreeAndNil(FTimer);
  FEvaluator.Cancel;
  // Laufende Anfragen halten die Sitzung als rohen Zeiger: abwarten.
  if FWorkers <> nil then
  begin
    FWorkers.Stop(TAtlasWorkerSlot.cWaitForever);
  end;
  FreeAndNil(FWorkers);
  FreeAndNil(FEvaluator);
  FAnalysis := nil;
  FFacts.Lines := nil;
  FHooks.Message := nil;
  FHooks.Session := nil;
  FHooks.WhereAssigned := nil;
  FHooks.Evaluate := nil;
  inherited Destroy;
end;

procedure TAtlasIdeDebugAccessViolation.Drop;
begin
  // Antworten noch laufender Anfragen verwerfen.
  Inc(FProgress.Request);
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  if FDeferred.Active then
  begin
    FEvaluator.Cancel;
  end;
  FDeferred.Active := False;
  FAnalysis := nil;
  FProgress.Phase := TPhase.Idle;
  FOutcome.Explanation := Default(TAtlasDebugBannerExplanation);
  FOutcome.Culprit := Default(TAtlasAvLink);
  FOutcome.HasCulprit := False;
  FFacts.Lines := nil;
  FFacts.Note := Default(TAtlasDebugModuleNote);
  FFacts.ModuleOnly := False;
  FWorkers.Prune;
  if (FUnderline <> nil) and FUnderline.Clear then
  begin
    TAtlasIdeAvUnderline.Invalidate;
  end;
end;

procedure TAtlasIdeDebugAccessViolation.Tick(Sender: TObject);
begin
  if TAtlasGuard.Disabled(TAtlasFeature.Debugger) then
  begin
    FTimer.Enabled := False;
    Exit;
  end;
  try
    case FProgress.Phase of
      TPhase.Wait:
        CheckWait;
      TPhase.Evaluate:
        EvaluateSlice;
    else
      FTimer.Enabled := False;
    end;
  except
    on E: Exception do
    begin
      FTimer.Enabled := False;
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
    end;
  end;
end;

procedure TAtlasIdeDebugAccessViolation.CheckWait;
begin
  // Weitergelaufen, neuer Halt, Sitzung zu oder zu lange gewartet: nichts. Erst wenn kein Dialog mehr offen ist
  // (zwei ruhige Takte); solange könnte der Benutzer noch fortsetzen.
  case TAtlasDebugAccessViolationSlot.Get.StopWaitStep(StillStopped, TThread.GetTickCount64 - FProgress.Since,
    cShowWaitMs, Application.ModalLevel > 0, FProgress.Quiet) of
    TAtlasAvWaitStep.Drop:
      begin
        Drop;
        Exit;
      end;
    TAtlasAvWaitStep.Wait:
      Exit;
    TAtlasAvWaitStep.Go: ;
  end;
  FTimer.Enabled := False;
  if FFacts.ModuleOnly then
  begin
    Publish(FFacts.Note.Explanation(FFacts.Header));
    Exit;
  end;
  Ask;
end;

procedure TAtlasIdeDebugAccessViolation.Ask;
var
  mSession: TLspSession;
  mBuffer: IOTAEditBuffer;
  mText: string;
begin
  mSession := nil;
  if Assigned(FHooks.Session) then
  begin
    mSession := FHooks.Session();
  end;
  if mSession = nil then
  begin
    Publish(TAtlasAvTexts.Failed(TAtlasAccessViolationStrings.Text(TAtlasAccessViolationTextId.DebugAvNoServer),
      FFacts.Header));
    Exit;
  end;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mBuffer := TAtlasIdeFiles.BufferOf(FFacts.FileName);
  if mBuffer <> nil then
  begin
    FFacts.FileName := mBuffer.FileName;
    mText := TAtlasEditorBuffer.Text(mBuffer);
    FFacts.Lines := mText.Split([#13#10, #10]);
    mSession.Sync(FFacts.FileName, mText);
  end;
  Fetch(mSession);
end;

procedure TAtlasIdeDebugAccessViolation.Accept(ARequest: Integer; const AChains: TAtlasAvChains);
begin
  // Nur die jüngste Antwort, und nur, solange derselbe Halt besteht.
  if (ARequest <> FProgress.Request) or (FProgress.Phase <> TPhase.Request) then
  begin
    Exit;
  end;
  if not StillStopped or not Enabled then
  begin
    Drop;
    Exit;
  end;
  case TAtlasDebugAccessViolationSlot.Get.StopFailure(AChains) of
    TAtlasAvFailure.NoServer:
      begin
        Publish(TAtlasAvTexts.Failed(TAtlasAccessViolationStrings.Text(TAtlasAccessViolationTextId.DebugAvNoServer),
          FFacts.Header));
        Exit;
      end;
    TAtlasAvFailure.NoChains:
      begin
        Publish(TAtlasAvTexts.Failed(TAtlasAccessViolationStrings.Text(TAtlasAccessViolationTextId.DebugAvNoChains),
          FFacts.Header));
        Exit;
      end;
    TAtlasAvFailure.None: ;
  end;
  FAnalysis := TAtlasDebugAccessViolationSlot.Get.NewAnalysis(AChains, FFacts.Access, FFacts.PointerSize,
    TAtlasDebuggerSettings.Current.DebugExplainAccessViolationAllowCalls);
  FProgress.Phase := TPhase.Evaluate;
  FTimer.Interval := cTickMs;
  FTimer.Enabled := True;
  EvaluateSlice;
end;

procedure TAtlasIdeDebugAccessViolation.EvaluateSlice;
var
  mStartedAt: UInt64;
  mRequest: TAtlasAvRequest;
  mStep: TSliceStep;
begin
  if (FAnalysis = nil) or not StillStopped then
  begin
    Drop;
    Exit;
  end;
  if DeferredPending then
  begin
    Exit;
  end;
  mStep := TSliceStep.Next;
  mStartedAt := TThread.GetTickCount64;
  while (mStep = TSliceStep.Next) and (TThread.GetTickCount64 - mStartedAt < cSliceMs) do
  begin
    if FAnalysis.Next(mRequest) then
    begin
      mStep := EvaluateOne(mRequest);
    end
    else
    begin
      Finish;
      mStep := TSliceStep.Stopped;
    end;
  end;
end;

function TAtlasIdeDebugAccessViolation.DeferredPending: Boolean;
begin
  Result := False;
  // Verzögerter Wert (LLDB): höchstens DeferredTimeoutMs warten, dann als Fehler weiter.
  if not FDeferred.Active then
  begin
    Exit;
  end;
  Result := TThread.GetTickCount64 - FDeferred.Since < cDeferredTimeoutMs;
  if not Result then
  begin
    FEvaluator.Cancel;
    FDeferred.Active := False;
    FAnalysis.Answer(False, TAtlasAccessViolationStrings.Text(TAtlasAccessViolationTextId.DebugAvNoAnswer));
  end;
end;

function TAtlasIdeDebugAccessViolation.EvaluateOne(const ARequest: TAtlasAvRequest): TSliceStep;
var
  mValue: TAtlasDebugValue;
begin
  Result := TSliceStep.Next;
  // Eigene Auswertung: Zustandswechsel dabei sind kein Fortsetzen (TAtlasIdeDebugThreadValues).
  mValue := FEvaluator.Evaluate(ARequest.Expression, FFacts.FileName, FFacts.Line + 1, ARequest.SideEffects,
    DeferredDone);
  case mValue.State of
    TAtlasDebugValueState.Pending:
      begin
        FDeferred.Active := True;
        FDeferred.Since := TThread.GetTickCount64;
        Result := TSliceStep.Wait;
      end;
    TAtlasDebugValueState.Value:
      FAnalysis.Answer(True, mValue.Text);
    TAtlasDebugValueState.Failed:
      FAnalysis.Answer(False, mValue.Text);
  else
    // Kein angehaltener Prozess mehr.
    Drop;
    Result := TSliceStep.Stopped;
  end;
end;

procedure TAtlasIdeDebugAccessViolation.Fetch(ASession: TLspSession);
var
  mFileName: string;
  mLine, mPointerSize, mRequest: Integer;
  mWorker: TThread;
begin
  mFileName := FFacts.FileName;
  mLine := FFacts.Line;
  mPointerSize := FFacts.PointerSize;
  FWorkers.Prune;
  Inc(FProgress.Request);
  mRequest := FProgress.Request;
  FProgress.Phase := TPhase.Request;
  mWorker := TThread.CreateAnonymousThread(
    procedure
    var
      mChains: TAtlasAvChains;
    begin
      mChains := Default(TAtlasAvChains);
      try
        mChains := ASession.AccessChains(mFileName, mLine, mPointerSize, cRequestTimeoutMs);
      except
        // Server langsam oder weg: keine Ketten.
        on ELspClientError do
        begin
          mChains := Default(TAtlasAvChains);
        end;
      end;
      // Atlas gehört der Eintrag: beim Entladen verworfen.
      TAtlasMainThread.Queue(TAtlasFeature.Debugger,
        procedure
        begin
          if FInstance <> nil then
          begin
            TAtlasGuard.Run(TAtlasFeature.Debugger,
              procedure
              begin
                if FInstance <> nil then
                begin
                  FInstance.Accept(mRequest, mChains);
                end;
              end);
          end;
        end);
    end);
  FWorkers.Start(mWorker);
end;

/// <summary>debug.moduleOfAddress (#1820) zusätzlich zu debug.explainAccessViolation?</summary>
function ModuleOfAddressEnabled: Boolean;
begin
  Result := TAtlasIdeDebugAccessViolation.Enabled and TAtlasDebuggerSettings.Current.DebugModuleOfAddress;
end;

procedure TAtlasIdeDebugAccessViolation.ExceptionTaken(const AStop: TAtlasDebugExceptionStop);
begin
  Drop;
  if AStop.Continued or not Enabled then
  begin
    Exit;
  end;
  FFacts.ExceptionStop := AStop;
  FFacts.Access := TAtlasDebugAccessViolationSlot.Get.ParseMessage(AStop.Exception.ExceptionClass,
    AStop.Exception.Message);
  if not FFacts.Access.IsAccessViolation then
  begin
    Exit;
  end;
  if ModuleOfAddressEnabled then
  begin
    FFacts.Note := TAtlasIdeDebugModules.Note(AStop.Exception.Message, AStop.Frames);
  end;
  // Der Debugger wertet im obersten Rahmen aus: Nur wenn der eigener Code mit Quelltext ist, passt die Zeile.
  // Sonst nennt Atlas nur das Modul der Fehleradresse (#1820), falls bekannt.
  FFacts.ModuleOnly := TAtlasDebugAccessViolationSlot.Get.StopModuleOnly(AStop.Frames);
  if FFacts.ModuleOnly and not FFacts.Note.Known then
  begin
    TAtlasGuard.Log('Zugriffsverletzung erklären: Halt nicht in eigenem Code mit Quelltext; nur die Meldung');
    Exit;
  end;
  FProgress.Stop := AStop.Stop;
  if FFacts.ModuleOnly then
  begin
    // Ort für Kopf und Meldungen: die letzte eigene Stelle, sonst das Modul.
    FFacts.FileName := FFacts.Note.FileName;
    FFacts.Line := FFacts.Note.Line;
  end
  else
  begin
    FFacts.FileName := AStop.Frames[0].FileName;
    FFacts.Line := AStop.Frames[0].Line - 1;
    FFacts.PointerSize := TAtlasAvJson.PointerSize(TAtlasIdeDebugSession.LaunchPlatform);
    TAtlasIdeDebugExceptionBar.Explain(FProgress.Stop, TAtlasAvTexts.Busy);
  end;
  FProgress.Since := TThread.GetTickCount64;
  FProgress.Quiet := 0;
  FProgress.Phase := TPhase.Wait;
  FTimer.Interval := cWaitMs;
  FTimer.Enabled := True;
end;

procedure TAtlasIdeDebugAccessViolation.DeferredDone(const AValue: TAtlasDebugValue);
begin
  if not FDeferred.Active or (FAnalysis = nil) then
  begin
    Exit;
  end;
  FDeferred.Active := False;
  FAnalysis.Answer(AValue.State = TAtlasDebugValueState.Value, AValue.Text);
end;

procedure TAtlasIdeDebugAccessViolation.Finish;
var
  mVerdict: TAtlasAvVerdict;
  mRange: TAtlasAvUnderlineRange;
begin
  FTimer.Enabled := False;
  FProgress.Phase := TPhase.Idle;
  mVerdict := FAnalysis.Verdict;
  FOutcome.Culprit := mVerdict.Culprit;
  FOutcome.HasCulprit := mVerdict.HasCulprit;
  // Unterstreichen: das schuldige Glied in seiner ersten Zeile.
  if TAtlasDebugAccessViolationSlot.Get.StopUnderline(mVerdict, FFacts.Lines, mRange) then
  begin
    FUnderline.Show(FFacts.FileName, mRange.Line, mRange.StartCharacter, mRange.EndCharacter,
      FFacts.Lines[mRange.Line]);
  end;
  Publish(TAtlasAvTexts.FromAnalysis(FAnalysis, Assigned(FHooks.WhereAssigned) and
    TAtlasDebuggerSettings.Shared.DataFlow, Assigned(FHooks.Evaluate) and
    TAtlasDebuggerSettings.Current.DebugEvaluateWindow, FFacts.Header));
end;

procedure TAtlasIdeDebugAccessViolation.Publish(const AExplanation: TAtlasDebugBannerExplanation);
var
  mLine: string;
begin
  FTimer.Enabled := False;
  FProgress.Phase := TPhase.Idle;
  // Modul der Fehleradresse hinter der Erklärung der Auswertung (#1820); die Erklärung nur aus dem Modul hat es
  // schon als Ergebniszeile.
  if FFacts.ModuleOnly then
  begin
    FOutcome.Explanation := AExplanation;
  end
  else
  begin
    FOutcome.Explanation := TAtlasAvTexts.WithModule(AExplanation, FFacts.Note.Text);
  end;
  TAtlasGuard.Log('Zugriffsverletzung erklären: ' + TLogMarks.Text(FOutcome.Explanation.Headline) + ' ' +
    TLogMarks.Text(FOutcome.Explanation.Detail));
  // Steht (oder kommt) die Leiste für diesen Halt, zeigt sie die Erklärung; sonst die Meldungen.
  if TAtlasIdeDebugExceptionBar.Covers(FProgress.Stop) then
  begin
    TAtlasIdeDebugExceptionBar.Explain(FProgress.Stop, FOutcome.Explanation);
  end
  else if Assigned(FHooks.Message) then
  begin
    for mLine in TAtlasAvTexts.MessageLines(FOutcome.Explanation, FFacts.Place) do
    begin
      FHooks.Message(mLine);
    end;
  end;
end;

procedure TAtlasIdeDebugAccessViolation.RunAction(AAction: TAtlasDebugBarAction);
begin
  if not FOutcome.Explanation.Active or FOutcome.Explanation.Busy then
  begin
    Exit;
  end;
  case AAction of
    TAtlasDebugBarAction.WhereAssigned:
      if FOutcome.HasCulprit and Assigned(FHooks.WhereAssigned) then
      begin
        FHooks.WhereAssigned(FFacts.FileName, FOutcome.Culprit.NameLine, FOutcome.Culprit.NameCharacter,
          FOutcome.Culprit.Name);
      end;
    TAtlasDebugBarAction.Evaluate:
      if Assigned(FHooks.Evaluate) and (FOutcome.Explanation.EvaluateExpression <> '') then
      begin
        FHooks.Evaluate(FOutcome.Explanation.EvaluateExpression);
      end;
    TAtlasDebugBarAction.CopyExplanation:
      if FOutcome.Explanation.CopyText <> '' then
      begin
        Clipboard.AsText := FOutcome.Explanation.CopyText;
      end;
    TAtlasDebugBarAction.None, TAtlasDebugBarAction.BreakHere, TAtlasDebugBarAction.Continue,
    TAtlasDebugBarAction.IgnoreClass, TAtlasDebugBarAction.IgnoreLocation, TAtlasDebugBarAction.Copy,
    TAtlasDebugBarAction.Open, TAtlasDebugBarAction.CreateTest, TAtlasDebugBarAction.MessageRule,
    TAtlasDebugBarAction.KnownOpen, TAtlasDebugBarAction.KnownComment, TAtlasDebugBarAction.KnownReopen,
    TAtlasDebugBarAction.KnownNew: ;
  end;
end;

function TAtlasIdeDebugAccessViolation.StillStopped: Boolean;
begin
  Result := (TAtlasIdeDebugSession.StopCount = FProgress.Stop) and (TAtlasIdeDebugSession.StoppedThread <> nil);
end;

class procedure TAtlasIdeDebugAccessViolation.Start(const ASession: TAtlasAvSessionFunc;
  const AMessage: TProc<string>);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeDebugAccessViolation.Create(ASession, AMessage);
    FInstance.FListener := TListener.Create;
    TAtlasIdeDebugSession.AddListener(FInstance.FListener);
    FInstance.FHandler := TAtlasIdeDebugExceptions.AddExceptionHandler(
      procedure(const AStop: TAtlasDebugExceptionStop)
      begin
        if FInstance <> nil then
        begin
          FInstance.ExceptionTaken(AStop);
        end;
      end);
    TAtlasIdeDebugExceptionBar.SetExplanationHandler(
      procedure(AAction: TAtlasDebugBarAction)
      begin
        if FInstance <> nil then
        begin
          FInstance.RunAction(AAction);
        end;
      end);
  end;
  TAtlasIdeDebugSession.Start;
end;

class procedure TAtlasIdeDebugAccessViolation.Release;
var
  mInstance: TAtlasIdeDebugAccessViolation;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  mInstance := FInstance;
  mInstance.Drop;
  FInstance := nil;
  // Abgeschaltet: Die Leiste zeigt wieder nur die Meldung.
  TAtlasIdeDebugExceptionBar.Explain(mInstance.FProgress.Stop, Default(TAtlasDebugBannerExplanation));
  TAtlasIdeDebugExceptionBar.SetExplanationHandler(nil);
  if mInstance.FHandler <> 0 then
  begin
    TAtlasIdeDebugExceptions.RemoveExceptionHandler(mInstance.FHandler);
  end;
  if mInstance.FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(mInstance.FListener);
  end;
  mInstance.FListener := nil;
  mInstance.Free;
  TAtlasIdeAvUnderline.Invalidate;
end;

{ TAtlasIdeDebugAccessViolation.TStopFacts }

function TAtlasIdeDebugAccessViolation.TStopFacts.Place: string;
begin
  Result := TAtlasDebugAccessViolationSlot.Get.StopPlace(FileName, Line);
end;

function TAtlasIdeDebugAccessViolation.TStopFacts.Header: string;
begin
  Result := TAtlasDebugAccessViolationSlot.Get.StopHeader(ExceptionStop.Exception, Place);
end;

class function
 TAtlasIdeDebugAccessViolation.Started: Boolean;

begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeDebugAccessViolation.Enabled: Boolean;
begin
  Result := TAtlasDebuggerSettings.Shared.Enabled and TAtlasDebuggerSettings.Current.DebugExplainAccessViolation;
end;

class procedure TAtlasIdeDebugAccessViolation.SetWhereAssigned(const AProc: TAtlasAvWhereAssignedProc);
begin
  if FInstance <> nil then
  begin
    FInstance.FHooks.WhereAssigned := AProc;
  end;
end;

class procedure TAtlasIdeDebugAccessViolation.SetEvaluate(const AProc: TAtlasAvEvaluateProc);
begin
  if FInstance <> nil then
  begin
    FInstance.FHooks.Evaluate := AProc;
  end;
end;

end.
