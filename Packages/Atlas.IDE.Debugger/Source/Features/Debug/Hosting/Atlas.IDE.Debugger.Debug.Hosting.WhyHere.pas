/// <summary>„Warum bin ich hier?“ (#1878) in der IDE: Bei jedem Halt zeigt Atlas hinter den Zeilen, warum der Ablauf
/// hier ankam.</summary>
/// <remarks>
/// „Warum bin ich hier?“ (#1878) in der IDE:
///   - Auslöser: Halt der Debug-Sitzung. Atlas liest den obersten Rahmen
///     (Datei und Zeile des Ausführungspunkts; LLDB liefert ihn verzögert).
///   - Blöcke: atlas.server.enclosingConditions über den Aufruf FRun, den die
///     Shell beim Start übergibt, im Hintergrund (Antwort im Hauptthread, nur solange das Modul angemeldet
///     ist); den Text der Datei gleicht Atlas vorher ab. Startet keinen Server.
///   - Werte: IOTAThread.Evaluate über TAtlasIdeDebugValueRequest ohne Nebenwirkungen
///     (eseNone), im Hauptthread in Zeitscheiben wie die Werte im Editor (#508);
///     welcher Teil als Nächstes dran ist (Kurzschluss, Aufrufe), entscheidet
///     TAtlasWhyHere.
///   - Zeichnen: am Ende der Kopfzeile, hinter den Werten im Editor
///     (TAtlasDebugLineEnd), gedimmt wie diese.
///   - Klick auf den Text einer Zeile mit Aufrufen: Rückfrage mit den Aufrufen;
///     erst dann wertet Atlas sie mit Nebenwirkungen (eseAll) aus. Es zählt nur
///     Text, der noch dort steht: gleiche Datei, nicht gescrollt (#4573).
///   - Fortsetzen, neuer Halt und Ende der Sitzung verwerfen alles.
///   - Bedingungen vorausschauen (#2169): atlas.server.upcomingConditions im
///     selben Ablauf, ausgewertet nur ohne Aufrufe; Anzeige, Blässe und Menü in
///     TAtlasIdeDebugForecast. Klick auf einen Hinweis ohne Aufrufe öffnet das
///     Menü „Vorhersage für diese Sitzung aus“. In den Zeilen, für die OnCovered
///     zutrifft, zeigt sie keinen Hinweis: Dort steht das Ergebnis schon bei der
///     zerlegten Bedingung (#3927).
/// Ohne debug.whyHere und debug.predictConditions ist nichts angemeldet. Nur im
/// Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.WhyHere;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  Vcl.Controls,
  ToolsAPI.Editor,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Debugger.Debug.Hosting.StopColumnModel,
  Atlas.IDE.Debugger.Debug.Hosting.StopView,
  Atlas.IDE.Debugger.Debug.Hosting.Forecast,
  Atlas.IDE.Debugger.Debug.Hosting.ValueRequest,
  Atlas.IDE.Debugger.Debug.Hosting.InlineValuePainter,
  Atlas.IDE.Debugger.Debug.Contract.WhyHere;

type
  /// <summary>Laufende Sitzung oder nil; startet keinen Server.</summary>
  TAtlasWhyHereSessionFunc = reference to function: TLspSession;
  /// <summary>Serverbefehl im Hintergrund; ADone im Hauptthread mit der Antwort als JSON-Text ('' bei Fehler).
  /// False = nicht gestartet.</summary>
  TAtlasWhyHereRunner = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  TAtlasIdeDebugWhyHere = class(TAtlasIdeDebugStopView)
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
  private class var
    FInstance: TAtlasIdeDebugWhyHere;
    FOnCovered: TAtlasWhyHereCovered;
  private
    FSession: TAtlasWhyHereSessionFunc;
    FRun: TAtlasWhyHereRunner;
    FWhy: IAtlasWhyHere;
    FForecast: TAtlasIdeDebugForecast;
    FValues: TAtlasIdeDebugValueRequest;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FFileName: string;
    FLine: Integer;
    FText: string;
    FLines: TArray<string>;
    /// <summary>Gezeichneter Text je Zeile mit Datei und oberster Zeile, für den Klick.</summary>
    FHits: TArray<TAtlasDebugStopRow>;
    FStyle: TAtlasInlineValuePainter;
    /// <summary>Legt den Teil an; ASession liefert die Sitzung, ARun schickt Befehle an den Server.</summary>
    constructor Create(const ASession: TAtlasWhyHereSessionFunc; const ARun: TAtlasWhyHereRunner);
    /// <summary>Verwirft Anzeige, Anfragen und Auswertungen.</summary>
    procedure Drop;
    /// <summary>Antwort auf „Warum bin ich hier?“ bzw. (AForecast) auf die Vorhersage.</summary>
    procedure Accept(ARequest: Integer; AForecast: Boolean; const AAnswer: string);
    /// <summary>Fordert den Wert zu ARef an (AForecast: für die Vorschau); False, wenn keine Auswertung möglich
    /// ist.</summary>
    function EvaluateOne(const ARef: TAtlasWhyHereRef; AForecast: Boolean): Boolean;
    /// <summary>Übernimmt den Wert AText zu ARef und zeichnet bei Bedarf neu.</summary>
    procedure ValueArrived(const ARef: TAtlasWhyHereRef; AForecast: Boolean; const AText: string; AOk: Boolean);
    /// <summary>Hinweis der Vorhersage in Zeile ALine (ab 0) von AFileName; '' in den Zeilen der zerlegten
    /// Bedingung.</summary>
    function ForecastText(const AFileName: string; ALine: Integer): string;
    /// <summary>Merkt für den Klick, dass der Text der Zeile ALine in ARect steht.</summary>
    procedure RememberHit(const AContext: INTACodeEditorPaintContext; ALine: Integer; const ARect: TRect);
    /// <summary>Zeichnet die Erklärungen hinter den Zeilen.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Klick auf eine Erklärung im Editor: Aufrufe der Zeile auswerten.</summary>
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Wertet nach Rückfrage die Aufrufe der Zeile ALine aus.</summary>
    procedure AskCalls(ALine: Integer);
  protected
    procedure SessionStarted; override;
    procedure SessionStopped; override;
    procedure SessionResumed; override;
    procedure SessionEnded; override;
    function ReadLocation: Boolean; override;
    procedure Ask; override;
    procedure EvaluateSlice; override;
  public
    destructor Destroy; override;
    /// <summary>Teil starten; ASession liefert die Sitzung, ARun schickt Befehle an den Server.</summary>
    class procedure Start(const ASession: TAtlasWhyHereSessionFunc; const ARun: TAtlasWhyHereRunner); static;
    /// <summary>Beendet den Teil.</summary>
    class procedure Release; static;
    /// <summary>Teil gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>debug.whyHere oder debug.predictConditions an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Zeilen, deren Bedingung schon zerlegt dasteht (#3927); setzt die Komposition des Moduls, nil
    /// ohne.</summary>
    class property OnCovered: TAtlasWhyHereCovered read FOnCovered write FOnCovered;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  System.UITypes,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Sources,
  Atlas.IDE.Debugger.Debug.Hosting.LineEnd,
  Atlas.IDE.Debugger.Debug.Hosting.ExplainTexts,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.StopProgress,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.ToolsApi.Editor.Refresh;

const
  cSliceMs = 30;
  cTickMs = 10;
  cDeferredTimeoutMs = 500;
  cRequestTimeoutMs = 3000;
  cLocationRetries = 20;
  /// <summary>Wartezeit zwischen zwei Versuchen, den Ausführungspunkt zu lesen: so viele Takte.</summary>
  cLocationTicks = 5;

function WhyHereTexts: TAtlasWhyHereTexts;
begin
  Result := Default(TAtlasWhyHereTexts);
  Result.NotNeeded := TAtlasExplainStrings.Text(TAtlasExplainTextId.WhyHereNotNeeded);
  Result.NotEvaluated := TAtlasExplainStrings.Text(TAtlasExplainTextId.WhyHereNotEvaluated);
  Result.Failed := '?';
  Result.ElseBranch := TAtlasExplainStrings.Text(TAtlasExplainTextId.WhyHereElseBranch);
  Result.Of_ := TAtlasExplainStrings.Text(TAtlasExplainTextId.WhyHereOf);
end;

{ TAtlasIdeDebugWhyHere.TEvents }

function TAtlasIdeDebugWhyHere.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents, cevMouseEvents];
end;

function TAtlasIdeDebugWhyHere.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasIdeDebugWhyHere }

constructor TAtlasIdeDebugWhyHere.Create(const ASession: TAtlasWhyHereSessionFunc; const ARun: TAtlasWhyHereRunner);
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FSession := ASession;
  FRun := ARun;
  FIndex := -1;
  FWhy := TAtlasDebugWhyHereSlot.Get.NewWhyHere();
  FForecast := TAtlasIdeDebugForecast.Create;
  FValues := TAtlasIdeDebugValueRequest.Create(cDeferredTimeoutMs);
  FStyle := TAtlasInlineValuePainter.Create;
  CreateTimer(cTickMs);
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  FEvents.OnEditorMouseDown := EditorMouseDown;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
end;

destructor TAtlasIdeDebugWhyHere.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  if FEvents <> nil then
  begin
    FEvents.OnEditorPaintLine := nil;
    FEvents.OnEditorMouseDown := nil;
  end;
  FEventsRef := nil;
  FreeAndNil(FValues);
  FWhy := nil;
  FreeAndNil(FForecast);
  FHits := nil;
  FreeAndNil(FStyle);
  FText := '';
  FLines := nil;
  inherited Destroy;
end;

procedure TAtlasIdeDebugWhyHere.Drop;
var
  mHad: Boolean;
begin
  mHad := FWhy.Active or FForecast.Model.Active;
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  FValues.Cancel;
  // Antworten noch laufender Anfragen verwerfen.
  TAtlasDebugStopProgressSlot.Get.StopDiscard(FProgress);
  FWhy.Clear;
  FForecast.Clear;
  FHits := nil;
  FText := '';
  FLines := nil;
  if mHad then
  begin
    TAtlasDebugLineEnd.Invalidate;
  end;
end;

procedure TAtlasIdeDebugWhyHere.SessionStarted;
begin
  FForecast.SessionChanged;
  Drop;
end;

procedure TAtlasIdeDebugWhyHere.SessionStopped;
begin
  Drop;
  BeginStop(Enabled);
end;

procedure TAtlasIdeDebugWhyHere.SessionResumed;
begin
  Drop;
end;

procedure TAtlasIdeDebugWhyHere.SessionEnded;
begin
  FForecast.SessionChanged;
  Drop;
end;

function TAtlasIdeDebugWhyHere.ReadLocation: Boolean;
var

  mFrames: TAtlasDebugFrames;
  mBuffer: IOTAEditBuffer;
  mRead: TAtlasDebugStackRead;
  mWithoutSource: Boolean;
begin
  mBuffer := nil;
  mRead := TAtlasIdeDebugSession.ReadStack(TAtlasIdeDebugSession.StoppedThread, 1, mFrames);
  // Nur in Dateien mit Quelltext (#1878, Punkt 4).
  mWithoutSource := (mRead = TAtlasDebugStackRead.Ready) and ((Length(mFrames) = 0) or not mFrames[0].HasSource);
  if (mRead = TAtlasDebugStackRead.Ready) and not mWithoutSource then
  begin
    TAtlasIdeDebugSources.MarkFrames(mFrames);
    mBuffer := TAtlasIdeFiles.BufferOf(mFrames[0].FileName);
  end;
  // LLDB liefert den Stapel bzw. die IDE öffnet die Datei erst gleich danach.
  case TAtlasDebugStopProgressSlot.Get.StopLocate(FProgress, mRead = TAtlasDebugStackRead.None, mWithoutSource,
    mBuffer <> nil, cLocationRetries) of
    TAtlasStopLocation.Retry:
      begin
        FTimer.Interval := cTickMs * cLocationTicks;
        FTimer.Enabled := True;
        Exit(False);
      end;
    TAtlasStopLocation.GiveUp:
      Exit(False);
  end;
  FFileName := mBuffer.FileName;
  FLine := mFrames[0].Line - 1;
  FText := TAtlasEditorBuffer.Text(mBuffer);
  FLines := FText.Split([#13#10, #10]);
  Result := True;
end;

procedure TAtlasIdeDebugWhyHere.Accept(ARequest: Integer; AForecast: Boolean; const AAnswer: string);
var
  mBlocks: TAtlasWhyHereBlocks;
  mStarted: Boolean;
begin
  // Nur die jüngste Antwort (Drop zählt die Anfragen weiter), und nur, solange derselbe Halt besteht.
  if not TAtlasDebugStopProgressSlot.Get.StopIsNewest(FProgress, ARequest) or not StillAtStop or not Enabled then
  begin
    Exit;
  end;
  if AForecast then
  begin
    mStarted := FForecast.Accept(FFileName, AAnswer);
  end
  else
  begin
    mStarted := TAtlasDebuggerSettings.Current.DebugWhyHere
      and TAtlasDebugWhyHereSlot.Get.WhyHereReadAnswerText(AAnswer, mBlocks) and (Length(mBlocks) > 0);
    if mStarted then
    begin
      FWhy.Start(FFileName, mBlocks);
    end;
  end;
  if not mStarted then
  begin
    Exit;
  end;
  BeginEvaluate(cTickMs);
  EvaluateSlice;
  TAtlasDebugLineEnd.Invalidate;
end;

function TAtlasIdeDebugWhyHere.EvaluateOne(const ARef: TAtlasWhyHereRef; AForecast: Boolean): Boolean;
var
  mRef: TAtlasWhyHereRef;
begin
  mRef := ARef;
  case FValues.Evaluate(mRef.Expression, FFileName, FLine + 1, mRef.SideEffects,
    procedure(const AText: string; AOk: Boolean)
    begin
      if FInstance <> nil then
      begin
        FInstance.ValueArrived(mRef, AForecast, AText, AOk);
      end;
    end) of
    TAtlasDebugRequestState.Waiting:
      Result := False;
    TAtlasDebugRequestState.NoProcess:
      begin
        // Kein angehaltener Prozess mehr.
        Drop;
        Result := False;
      end;
  else
    Result := True;
  end;
end;

procedure TAtlasIdeDebugWhyHere.ValueArrived(const ARef: TAtlasWhyHereRef; AForecast: Boolean;
  const AText: string; AOk: Boolean);
begin
  if AForecast then
  begin
    FForecast.Model.Put(ARef, AText, AOk);
  end
  else
  begin
    FWhy.Put(ARef, AText, AOk);
  end;
  // Verzögerte Antworten kommen außerhalb einer Zeitscheibe: dann neu zeichnen.
  if FProgress.Phase = TAtlasStopPhase.Evaluate then
  begin
    TAtlasDebugLineEnd.Invalidate;
  end;
end;

/// <summary>Rückruf für die Antwort der Anfrage ARequest; erreicht das Objekt nur, solange es besteht.</summary>
function AnswerTo(ARequest: Integer; AForecast: Boolean): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    begin
      if TAtlasIdeDebugWhyHere.FInstance <> nil then
      begin
        TAtlasIdeDebugWhyHere.FInstance.Accept(ARequest, AForecast, AAnswer);
      end;
    end;
end;

procedure TAtlasIdeDebugWhyHere.Ask;
var
  mSession: TLspSession;
  mUri: string;
  mAsked: Boolean;
  mRequest: Integer;
begin
  FTimer.Enabled := False;
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  if (mSession = nil) or not Assigned(FRun) then
  begin
    FProgress.Phase := TAtlasStopPhase.Idle;
    Exit;
  end;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mSession.Sync(FFileName, FText);
  mUri := TLspSession.PathToUri(FFileName);
  mRequest := TAtlasDebugStopProgressSlot.Get.StopNextRequest(FProgress);
  mAsked := False;
  if TAtlasDebuggerSettings.Current.DebugWhyHere then
  begin
    mAsked := FRun(cAtlasWhyHereCommand, TAtlasDebugWhyHereSlot.Get.WhyHereArguments(mUri, FLine,
      TAtlasDebuggerSettings.Current.DebugWhyHereDepth), cRequestTimeoutMs, AnswerTo(mRequest, False));
  end;
  // Vorhersage (#2169): eigene Anfrage im selben Halt.
  if FForecast.Wanted and FRun(cAtlasForecastCommand, TAtlasIdeDebugForecast.Arguments(mUri, FLine),
    cRequestTimeoutMs, AnswerTo(mRequest, True)) then
  begin
    mAsked := True;
  end;
  if not mAsked then
  begin
    FProgress.Phase := TAtlasStopPhase.Idle;
  end;
end;

function TAtlasIdeDebugWhyHere.ForecastText(const AFileName: string; ALine: Integer): string;
begin
  Result := TAtlasDebugWhyHereSlot.Get.WhyHereForecastText(FForecast.LineText(AFileName, ALine), FOnCovered, AFileName,
    ALine);
end;

procedure TAtlasIdeDebugWhyHere.RememberHit(const AContext: INTACodeEditorPaintContext; ALine: Integer;
  const ARect: TRect);
var
  mHit: TAtlasDebugStopRow;
begin
  if AContext.EditView = nil then
  begin
    Exit;
  end;
  mHit := Default(TAtlasDebugStopRow);
  mHit.FileName := AContext.FileName;
  mHit.Line := ALine;
  mHit.TopRow := AContext.EditView.TopRow;
  mHit.Rect := ARect;
  FHits := TAtlasDebugStopColumnFlow.WithRow(FHits, mHit);
end;

procedure TAtlasIdeDebugWhyHere.PaintLine(const Rect: TRect; const Stage: TPaintLineStage;
  const BeforeEvent: Boolean; var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mLine, mX, mRight: Integer;
  mTailKey, mText: string;
  mClip: TAtlasEditorCodeClip;
begin
  if TAtlasGuard.Disabled(TAtlasFeature.Debugger) or BeforeEvent or (Stage <> plsEndPaint) or (Context = nil) then
  begin
    Exit;
  end;
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasDebugLineEnd.Covered(Rect, Context) then
  begin
    Exit;
  end;
  try
    mLine := Context.LogicalLineNum - 1;
    FForecast.PaintDimmed(Rect, Context);
    mText := TAtlasDebugWhyHereSlot.Get.WhyHereLineText(FWhy.LineText(Context.FileName, mLine, WhyHereTexts),
      ForecastText(Context.FileName, mLine));
    if (mText = '') or (mLine < 0) or (mLine > High(FLines)) or not TAtlasDebugLineEnd.Matches(Context, FLines[mLine])
      then
    begin
      Exit;
    end;
    // Hinter dem letzten Zeichen der Zeile bzw. hinter den Werten im Editor.
    mX := TAtlasDebugLineEnd.Start(Self, Context, Rect, FLines[mLine], FStyle, mTailKey);
    // Nach waagrechtem Bildlauf nicht über Zeilennummern und Rinnenspalten.
    mClip := TAtlasEditorCodeClip.Enter(Context, Rect);
    try
      mRight := FStyle.DrawText(Context.Canvas.Handle, Rect, mX, mText);
    finally
      mClip.Leave;
    end;
    TAtlasDebugLineEnd.Finish(Self, mTailKey, mRight);
    RememberHit(Context, mLine, TRect.Create(mX, Rect.Top, mRight, Rect.Bottom));
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

procedure TAtlasIdeDebugWhyHere.AskCalls(ALine: Integer);
var
  mCalls: TArray<string>;
begin
  mCalls := FWhy.CallsAt(ALine);
  if (Length(mCalls) = 0) or not StillAtStop then
  begin
    Exit;
  end;
  // Aufrufe können Nebenwirkungen haben: nur nach Rückfrage.
  if MessageDlg(TAtlasExplainStrings.Fmt(TAtlasExplainTextId.WhyHereConfirmCalls, [string.Join(sLineBreak, mCalls)]),
    TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbOK, TMsgDlgBtn.mbCancel], 0) <> mrOk then
  begin
    Exit;
  end;
  if not StillAtStop then
  begin
    Exit;
  end;
  FWhy.AllowCalls(ALine);
  BeginEvaluate(cTickMs);
  EvaluateSlice;
end;

procedure TAtlasIdeDebugWhyHere.EvaluateSlice;
var
  mStartedAt: UInt64;
  mRef: TAtlasWhyHereRef;
  mChanged, mGoOn, mForecast: Boolean;
begin
  if not StillAtStop then
  begin
    Drop;
    Exit;
  end;
  if FValues.Busy then
  begin
    Exit;
  end;
  mChanged := False;
  mGoOn := True;
  mStartedAt := TAtlasTicks.Now;
  while mGoOn and (TAtlasTicks.Since(mStartedAt) < cSliceMs) and
    TAtlasDebugWhyHereSlot.Get.WhyHereNextOf(FWhy, FForecast.Model, mRef, mForecast) do
  begin
    mGoOn := EvaluateOne(mRef, mForecast);
    mChanged := True;
  end;
  if FProgress.Phase <> TAtlasStopPhase.Evaluate then
  begin
    Exit;
  end;
  if not FValues.Busy and not TAtlasDebugWhyHereSlot.Get.WhyHereNextOf(FWhy, FForecast.Model, mRef, mForecast) then
  begin
    FTimer.Enabled := False;
    FProgress.Phase := TAtlasStopPhase.Idle;
  end;
  if mChanged then
  begin
    TAtlasDebugLineEnd.Invalidate;
  end;
end;

class procedure TAtlasIdeDebugWhyHere.Start(const ASession: TAtlasWhyHereSessionFunc; const ARun: TAtlasWhyHereRunner);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeDebugWhyHere.Create(ASession, ARun);
    FInstance.Listen;
  end;
  TAtlasIdeDebugSession.Start;
  if TAtlasIdeDebugSession.StoppedThread <> nil then
  begin
    FInstance.SessionStopped;
  end;
end;

class procedure TAtlasIdeDebugWhyHere.Release;
var
  mInstance: TAtlasIdeDebugWhyHere;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  mInstance := FInstance;
  FInstance := nil;
  mInstance.Free;
  TAtlasDebugLineEnd.Invalidate;
end;

class function TAtlasIdeDebugWhyHere.Started: Boolean;
begin
  Result := FInstance <> nil;
end;

/// <summary>Klick auf den Text der Zeile ALine: Aufrufe gehen vor (Rückfrage), sonst das Menü der Vorhersage an
/// APoint. Erst nach dem Mausereignis: Der Editor setzt sonst den Cursor danach.</summary>
procedure QueueClick(ALine: Integer; const APoint: TPoint);
begin
  TAtlasMainThread.ForceQueue(TAtlasFeature.Debugger,
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger,
        procedure
        var
          mInstance: TAtlasIdeDebugWhyHere;
        begin
          if TAtlasIdeDebugWhyHere.FInstance = nil then
          begin
            Exit;
          end;
          mInstance := TAtlasIdeDebugWhyHere.FInstance;
          case TAtlasDebugWhyHereSlot.Get.WhyHereClick(Length(mInstance.FWhy.CallsAt(ALine)),
            mInstance.ForecastText(mInstance.FFileName, ALine)) of
            TAtlasWhyHereClick.Calls:
              mInstance.AskCalls(ALine);
            TAtlasWhyHereClick.Forecast:
              mInstance.FForecast.ShowMenu(APoint);
          end;
        end);
    end);
end;

procedure TAtlasIdeDebugWhyHere.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  mView: IOTAEditView;
  mLine: Integer;
begin
  if (Button <> mbLeft) or (Shift * [ssShift, ssCtrl, ssAlt] <> []) or not (FWhy.Active or FForecast.Model.Active) then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    Exit;
  end;
  mLine := TAtlasDebugStopColumnFlow.LineAt(FHits, Point(X, Y), mView.Buffer.FileName, mView.TopRow);
  if mLine >= 0 then
  begin
    QueueClick(mLine, Editor.ClientToScreen(Point(X, Y)));
  end;
end;

class function TAtlasIdeDebugWhyHere.Enabled: Boolean;
begin
  Result := (TAtlasSettings.Current.Enabled and TAtlasDebuggerSettings.Current.DebugWhyHere) or
    TAtlasIdeDebugForecast.Enabled;
end;

end.
