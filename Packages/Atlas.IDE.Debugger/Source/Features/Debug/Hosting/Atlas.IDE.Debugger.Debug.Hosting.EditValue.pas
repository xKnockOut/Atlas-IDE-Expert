/// <summary>Werte ändern beim Debuggen in der IDE: Eingabe, Zuweisung, Rückgängig und Markierung geänderter Werte im
/// Editor.</summary>
/// <remarks>
/// Werte ändern beim Debuggen (#868) in der IDE:
///   - Im Debug-Hover: „Ändern …“, bei True/False zusätzlich „Auf False setzen“
///     und nach einer Änderung „Rückgängig (vorher 125)“ (Actions/Act, von der
///     zusammen mit „Anheften“ #526 über IAtlasDebugValueDetails im Hover).
///   - Im Editor: F2 bzw. „Atlas: Wert ändern“ für den Bezeichner an der
///     Schreibmarke, nur im angehaltenen Zustand; sonst geht F2 an die IDE.
///     „Atlas: Geänderten Wert zurücksetzen“ setzt den alten Wert.
///   - Ablauf: Typ und Art der Eingabe vom Server (atlas.server.valueEdit; ohne
///     Server freie Eingabe), Dialog TAtlasEditValueDialog, bei einem Setter
///     Rückfrage; dann IOTAThread.Modify über TAtlasIdeDebugValues. Eine
///     Eigenschaft mit Setter ändert Atlas über den Aufruf des Setters
///     („K.SetBetrag(150)“, ausgewertet mit Nebenwirkungen).
///   - Geänderte Werte stehen bis zum nächsten Schritt am Zeilenende
///     („Betrag = 150 (vorher 125)“, Warnfarbe); Werte im Editor und
///     angeheftete Werte werten danach im selben Halt neu aus (AChanged).
///     Fortsetzen und Ende der Sitzung vergessen die Änderungen.
/// Ohne debug.editValues ist nichts angemeldet. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EditValue;

interface

uses
  System.SysUtils,
  System.Types,
  ToolsAPI.Editor,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract.EditValue,
  Atlas.IDE.Debugger.Debug.Hosting.InlineValuePainter,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Host,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugEditValue = class;

  /// <summary>Laufender Teil zu TAtlasIdeDebugEditValue; es legt ihn beim Start an und gibt ihn frei.</summary>
  TAtlasIdeDebugEditValueWorker = class
  private
    FOwner: TAtlasIdeDebugEditValue;
  public const
    /// <summary>Ids der Aktionen im Debug-Hover.</summary>
    cEditAction = cAtlasEditAction;
    cToggleAction = cAtlasEditToggleAction;
    cUndoAction = cAtlasEditUndoAction;
    cRequestTimeoutMs = 3000;
    /// <summary>Höchstens so lange wartet der Befehl an der Schreibmarke auf eine verzögerte Antwort (LLDB).
    /// </summary>
    cValueTimeoutMs = 1000;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugEditValue;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugEditValue);
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
    TPlace = TAtlasEditPlace;
  private
    FChanges: IAtlasEditChanges;
    FRun: TAtlasDebugHostRunner;
    FMessage: TAtlasMessageSink;
    FChanged: TProc;
    FListener: IAtlasDebugListener;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FStyle: TAtlasInlineValuePainter;
    /// <summary>Nummer der letzten Anfrage an den Server; ältere Antworten zählen nicht.</summary>
    FRequest: Integer;
    /// <summary>Legt die Funktion mit dem Ausführer ARun, der Meldungsausgabe AMessage und der Rückmeldung AChanged
    /// an.</summary>
    constructor Create(AOwner: TAtlasIdeDebugEditValue; const ARun: TAtlasDebugHostRunner;
      const AMessage: TProc<string>; const AChanged: TProc);
    /// <summary>Fragt den Server nach Art und Werten des Ausdrucks an APlace; ohne Server gleich als einfacher
    /// Text.</summary>
    procedure Ask(const APlace: TPlace);
    /// <summary>Antwort AAnswer zur Anfrage ARequest: öffnet die Eingabe, wenn die Anfrage noch gilt und der Halt
    /// steht.</summary>
    procedure Answered(ARequest: Integer; const APlace: TPlace; const AAnswer: string);
    /// <summary>Fragt den neuen Wert ab (außer bei direktem Wert), prüft ihn und weist ihn zu.</summary>
    procedure Edit(const APlace: TPlace; const AInfo: TAtlasEditInfo);
    /// <summary>ANew setzen (bei einem Setter über dessen Aufruf), Änderung merken; False mit Meldung.</summary>
    function Apply(const APlace: TPlace; const AInfo: TAtlasEditInfo; const ANew: string): Boolean;
    /// <summary>Vergisst die gemerkten Änderungen und die laufende Anfrage.</summary>
    procedure Forget;
    /// <summary>Zeichnet hinter geänderte Zeilen die Markierung mit dem alten Wert.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
  public
    destructor Destroy; override;
  end;

  TAtlasIdeDebugEditValue = class
  private
    FDebug: TAtlasDebugContext;
    FInstance: TAtlasIdeDebugEditValueWorker;
    /// <summary>APlace für „Rückgängig“: alter Wert als Direct; False ohne gemerkte Änderung.</summary>
    function UndoPlace(var APlace: TAtlasIdeDebugEditValueWorker.TPlace): Boolean;
    /// <summary>Antwort des Servers zur Anfrage ARequest an die laufende Instanz.</summary>
    function AnswerTo(ARequest: Integer; const APlace: TAtlasIdeDebugEditValueWorker.TPlace): TProc<string>;
  private
    /// <summary>Stelle an der Schreibmarke des aktiven Editors; False ohne Bezeichner.</summary>
    class function PlaceAtCursor(out APlace: TAtlasIdeDebugEditValueWorker.TPlace): Boolean; static;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Teil starten. ARun schickt Befehle an den laufenden Server, AMessage schreibt in die
    /// Meldungsansicht, AChanged läuft nach jeder Änderung (Werte im Editor neu auswerten).</summary>
    procedure Start(const ARun: TAtlasDebugHostRunner; const AMessage: TProc<string>;
      const AChanged: TProc);
    /// <summary>Weiter beobachten: Leiste zu und Halte neu setzen.</summary>
    procedure Release;
    /// <summary>Ist die Funktion gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.editValues an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Aktionen unter dem Wert im Debug-Hover.</summary>
    function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
    /// <summary>Aktion AAction für AValue an AFileName, ALine (1-basiert); False, wenn sie nicht hierher gehört.
    /// </summary>
    function Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean;
    /// <summary>Befehl Atlas.DebugEditValue: Wert an der Schreibmarke ändern.</summary>
    procedure EditAtCursor;
    /// <summary>Taste F2: False, wenn das Programm nicht angehalten ist oder kein Bezeichner an der Schreibmarke
    /// steht (die Taste geht dann an die IDE).</summary>
    function TryEditAtCursor: Boolean;
    /// <summary>Befehl Atlas.DebugUndoValue: geänderten Wert an der Schreibmarke zurücksetzen.</summary>
    procedure UndoAtCursor;
  end;

implementation

uses
  System.UITypes,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Debugger.Debug.Contract.InlineValues,
  Atlas.Plugin.Hover.DebugValue,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Debugger.Debug.Hosting.IdeValues,
  Atlas.IDE.Debugger.Debug.Hosting.LineEnd,
  Atlas.IDE.Debugger.Debug.Hosting.EditValueDialog,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesTexts,
  Atlas.ToolsApi.Editor.Refresh;

{ TAtlasIdeDebugEditValueWorker.TListener }

constructor TAtlasIdeDebugEditValueWorker.TListener.Create(AOwner: TAtlasIdeDebugEditValue);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugEditValueWorker.TListener.DebugResumed;
begin
  if FOwner.FInstance <> nil then
  begin
    FOwner.FInstance.Forget;
  end;
end;

procedure TAtlasIdeDebugEditValueWorker.TListener.DebugEnded;
begin
  if FOwner.FInstance <> nil then
  begin
    FOwner.FInstance.Forget;
  end;
end;

{ TAtlasIdeDebugEditValueWorker.TEvents }

function TAtlasIdeDebugEditValueWorker.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents];
end;

function TAtlasIdeDebugEditValueWorker.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasIdeDebugEditValueWorker }

constructor TAtlasIdeDebugEditValueWorker.Create(AOwner: TAtlasIdeDebugEditValue; const ARun: TAtlasDebugHostRunner;
  const AMessage: TProc<string>;
  const AChanged: TProc);
var
  mServices: INTACodeEditorServices;
begin
  FOwner := AOwner;
  inherited Create;
  FRun := ARun;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FChanged := AChanged;
  FIndex := -1;
  FChanges := FOwner.FDebug.ValueLogic.EditValue.NewChanges();
  FStyle := TAtlasInlineValuePainter.Create;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
end;

destructor TAtlasIdeDebugEditValueWorker.Destroy;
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
  end;
  FEventsRef := nil;
  FreeAndNil(FStyle);
  FChanges := nil;
  FRun := nil;
  FMessage.Clear;
  FChanged := nil;
  inherited Destroy;
end;

procedure TAtlasIdeDebugEditValueWorker.Answered(ARequest: Integer; const APlace: TPlace; const AAnswer: string);
begin
  // Eine neuere Anfrage oder ein Schritt dazwischen: nichts mehr anzeigen.
  if not FOwner.FDebug.ValueLogic.EditValue.Current(ARequest, FRequest, TAtlasIdeDebugValues.StoppedThread <> nil) then
  begin
    Exit;
  end;
  Edit(APlace, FOwner.FDebug.ValueLogic.EditValue.ReadAnswerText(AAnswer, APlace.Expression));
end;

procedure TAtlasIdeDebugEditValueWorker.Edit(const APlace: TPlace; const AInfo: TAtlasEditInfo);
var
  mNew: string;
  mCheck: TAtlasEditCheck;
begin
  mNew := APlace.Direct;
  if (mNew = '') and not TAtlasEditValueDialog.Execute(FOwner.FDebug, AInfo, APlace.Value, mNew) then
  begin
    Exit;
  end;
  // Umschalten und Rückgängig: wie der Dialog umsetzen (Typpräfix, Hochkommas), sonst unverändert.
  mCheck := FOwner.FDebug.ValueLogic.EditValue.Check(AInfo, mNew);
  // Umschalten einer nur lesbaren Eigenschaft: Der Dialog sagt das selbst, hier die Meldung statt eines Versuchs.
  if FOwner.FDebug.ValueLogic.EditValue.Refused(APlace.Direct, mCheck) then
  begin
    MessageDlg(TAtlasEditValueDialog.ProblemText(mCheck), mtWarning, [mbOK], 0);
    Exit;
  end;
  mNew := FOwner.FDebug.ValueLogic.EditValue.Final(APlace.Direct, mNew, mCheck);
  if TAtlasIdeDebugValues.StoppedThread = nil then
  begin
    Exit;
  end;
  if (AInfo.Setter <> '') and (MessageDlg(TAtlasValuesStrings.Fmt(TAtlasValuesTextId.EditValueConfirmSetter,
    [AInfo.Setter]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then
  begin
    Exit;
  end;
  Apply(APlace, AInfo, mNew);
end;

procedure TAtlasIdeDebugEditValueWorker.Forget;
begin
  Inc(FRequest);
  if FChanges.Count > 0 then
  begin
    FChanges.Clear;
    TAtlasDebugLineEnd.Invalidate;
  end;
end;

{ TAtlasIdeDebugEditValue }

constructor TAtlasIdeDebugEditValue.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

class function TAtlasIdeDebugEditValue.PlaceAtCursor(out APlace: TAtlasIdeDebugEditValueWorker.TPlace): Boolean;
var
  mView: IOTAEditView;
  mLine: string;
begin
  APlace := Default(TAtlasIdeDebugEditValueWorker.TPlace);
  mView := TAtlasEditorBuffer.ActiveView;
  Result := (mView <> nil) and (mView.Buffer <> nil);
  if not Result then
  begin
    Exit;
  end;
  APlace.FileName := mView.Buffer.FileName;
  APlace.Line := mView.CursorPos.Line;
  mLine := TAtlasEditorBuffer.LineText(mView, APlace.Line);
  // CursorPos.Col ist 1-basiert und steht hinter dem Zeichen; Tabs zählen hier wie ein Zeichen.
  APlace.Expression := TAtlasDebugExpression.AtCharacter(mLine, mView.CursorPos.Col - 1);
  if APlace.Expression = '' then
  begin
    APlace.Expression := TAtlasDebugExpression.AtCharacter(mLine, mView.CursorPos.Col - 2);
  end;
  Result := APlace.Expression <> '';
end;

function TAtlasIdeDebugEditValue.UndoPlace(var APlace: TAtlasIdeDebugEditValueWorker.TPlace): Boolean;
var
  mChange: TAtlasEditChange;
begin
  Result := (FInstance <> nil) and
    FInstance.FChanges.Find(APlace.FileName, APlace.Expression, mChange);
  if Result then
  begin
    FDebug.ValueLogic.EditValue.ApplyUndo(APlace, mChange);
  end;
end;

procedure TAtlasIdeDebugEditValue.Start(const ARun: TAtlasDebugHostRunner; const AMessage: TProc<string>;
  const AChanged: TProc);
begin
  if FInstance <> nil then
  begin
    Exit;
  end;
  FInstance := TAtlasIdeDebugEditValueWorker.Create(Self, ARun, AMessage, AChanged);
  FInstance.FListener := TAtlasIdeDebugEditValueWorker.TListener.Create(Self);
  FDebug.Session.AddListener(FInstance.FListener);
  FDebug.Session.Start;
end;

procedure TAtlasIdeDebugEditValue.Release;
var
  mInstance: TAtlasIdeDebugEditValueWorker;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  mInstance := FInstance;
  FInstance := nil;
  if mInstance.FListener <> nil then
  begin
    FDebug.Session.RemoveListener(mInstance.FListener);
  end;
  mInstance.FListener := nil;
  mInstance.Free;
  TAtlasDebugLineEnd.Invalidate;
end;

function TAtlasIdeDebugEditValue.Started: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeDebugEditValue.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.Enabled and TAtlasDebuggerSettings.From(mSettings).DebugEditValues;
end;

function TAtlasIdeDebugEditValue.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
var
  mNew: string;
  mChange: TAtlasEditChange;
  mView: IOTAEditView;
begin
  Result := nil;
  if (FInstance = nil) or (AValue.Expression = '') or not Enabled then
  begin
    Exit;
  end;
  Result := [TAtlasDebugValueFix.Create(TAtlasIdeDebugEditValueWorker.cEditAction,
    TAtlasValuesStrings.Text(TAtlasValuesTextId.EditValueAction))];
  // Booleans per Klick umschalten.
  if FDebug.ValueLogic.EditValue.Toggled(AValue.Text, mNew) then
  begin
    Result := Result + [TAtlasDebugValueFix.Create(TAtlasIdeDebugEditValueWorker.cToggleAction,
      TAtlasValuesStrings.Fmt(TAtlasValuesTextId.EditValueToggle, [mNew]))];
  end;
  // Der Hover gehört zum aktiven Editor.
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView <> nil) and (mView.Buffer <> nil) and
    FInstance.FChanges.Find(mView.Buffer.FileName, AValue.Expression, mChange) then
  begin
    Result := Result + [TAtlasDebugValueFix.Create(TAtlasIdeDebugEditValueWorker.cUndoAction,
      TAtlasValuesStrings.Fmt(TAtlasValuesTextId.EditValueUndo, [mChange.OldValue]))];
  end;
end;

function TAtlasIdeDebugEditValue.AnswerTo(ARequest: Integer;
  const APlace: TAtlasIdeDebugEditValueWorker.TPlace): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    begin
      if FInstance <> nil then
      begin
        FInstance.Answered(ARequest, APlace, AAnswer);
      end;
    end;
end;

{ TAtlasIdeDebugEditValueWorker }

procedure TAtlasIdeDebugEditValueWorker.Ask(const APlace: TPlace);
begin
  Inc(FRequest);
  // Ohne laufenden Server freie Eingabe.
  if not Assigned(FRun) or not FRun(cAtlasEditValueCommand,
    FOwner.FDebug.ValueLogic.EditValue.Arguments(TLspSession.PathToUri(APlace.FileName), APlace.Line - 1,
      APlace.Expression),
    cRequestTimeoutMs, FOwner.AnswerTo(FRequest, APlace)) then
  begin
    Edit(APlace, TAtlasEditInfo.Plain(APlace.Expression));
  end;
end;

{ TAtlasIdeDebugEditValue }

function TAtlasIdeDebugEditValue.Act(const AValue: TAtlasDebugValue; const AFileName: string;
  ALine, AAction: Integer): Boolean;
var
  mPlace: TAtlasIdeDebugEditValueWorker.TPlace;
  mNew: string;
begin
  Result := FDebug.ValueLogic.EditValue.OwnAction(AAction);
  if not Result or (FInstance = nil) or (TAtlasIdeDebugValues.StoppedThread = nil) then
  begin
    Exit;
  end;
  mPlace := Default(TAtlasIdeDebugEditValueWorker.TPlace);
  mPlace.FileName := AFileName;
  mPlace.Line := ALine;
  mPlace.Expression := AValue.Expression;
  mPlace.Value := AValue.Text;
  if (AAction = TAtlasIdeDebugEditValueWorker.cToggleAction) and FDebug.ValueLogic.EditValue.Toggled(AValue.Text,
    mNew) then
  begin
    mPlace.Direct := mNew;
  end
  else if (AAction = TAtlasIdeDebugEditValueWorker.cUndoAction) and not UndoPlace(mPlace) then
  begin
    Exit;
  end;
  // Auch Umschalten und Rückgängig fragen den Server: Eine Eigenschaft mit Setter ändert Atlas nur nach Rückfrage.
  FInstance.Ask(mPlace);
end;

procedure TAtlasIdeDebugEditValue.EditAtCursor;
begin
  if not TryEditAtCursor and (FInstance <> nil) then
  begin
    FInstance.FMessage.Say(TAtlasValuesStrings.Text(TAtlasValuesTextId.EditValueNoValue));
  end;
end;

/// <summary>ANew über den Setter in AInfo setzen: der Aufruf ausgewertet vom Debugger der IDE (IOTAThread.Evaluate
/// mit Nebenwirkungen, wie „Auswerten“ in Auswerten/Ändern). AResult: danach gelesener Wert bzw. Fehlertext.</summary>
function CallSetter(ADebug: TAtlasDebugContext; const AInfo: TAtlasEditInfo; const AFileName: string; ALine: Integer;
  const ANew: string;
  out AResult: string): Boolean;
var
  mValues: TAtlasIdeDebugValues;
  mValue, mNow: TAtlasDebugValue;
begin
  AResult := '';
  mValues := TAtlasIdeDebugValues.Create;
  try
    // Eine verzögerte Antwort (LLDB) zeigt sich beim nächsten Auswerten.
    mValue := mValues.Evaluate(ADebug.ValueLogic.EditValue.SetterCall(AInfo, ANew), AFileName, ALine, True, nil);
    Result := mValue.State <> TAtlasDebugValueState.Failed;
    if not Result then
    begin
      AResult := mValue.Text;
      Exit;
    end;
    // Der Aufruf einer Prozedur liefert keinen Wert: Was der Setter gesetzt hat, zeigt erst das Lesen danach.
    if mValue.State = TAtlasDebugValueState.Value then
    begin
      mNow := mValues.Evaluate(AInfo.Expression, AFileName, ALine, True, nil);
      if mNow.State = TAtlasDebugValueState.Value then
      begin
        AResult := mNow.Text;
      end;
    end;
  finally
    mValues.Free;
  end;
end;

{ TAtlasIdeDebugEditValueWorker }

function TAtlasIdeDebugEditValueWorker.Apply(const APlace: TPlace; const AInfo: TAtlasEditInfo;
  const ANew: string): Boolean;
var
  mOutcome: string;
begin
  FOwner.FDebug.Session.BeginInternal;
  try
    if AInfo.Setter <> '' then
    begin
      Result := CallSetter(FOwner.FDebug, AInfo, APlace.FileName, APlace.Line, ANew, mOutcome);
    end
    else
    begin
      Result := TAtlasIdeDebugValues.Modify(APlace.Expression, APlace.FileName, APlace.Line, ANew, mOutcome);
    end;
  finally
    FOwner.FDebug.Session.EndInternal;
  end;
  if not Result then
  begin
    MessageDlg(TAtlasValuesStrings.Fmt(TAtlasValuesTextId.EditValueFailed, [APlace.Expression, mOutcome]), mtWarning,
      [mbOK], 0);
    Exit;
  end;
  if APlace.Undoing then
  begin
    FChanges.Remove(APlace.FileName, APlace.Expression);
  end
  else
  begin
    FChanges.Add(FOwner.FDebug.ValueLogic.EditValue.ChangeOf(APlace, ANew, mOutcome));
  end;
  if Assigned(FChanged) then
  begin
    FChanged();
  end;
  TAtlasDebugLineEnd.Invalidate;
end;

{ TAtlasIdeDebugEditValue }

function TAtlasIdeDebugEditValue.TryEditAtCursor: Boolean;
var
  mPlace: TAtlasIdeDebugEditValueWorker.TPlace;
  mValue: TAtlasDebugValue;
begin
  Result := (FInstance <> nil) and Enabled and (TAtlasIdeDebugValues.StoppedThread <> nil) and
    PlaceAtCursor(mPlace);
  if not Result then
  begin
    Exit;
  end;
  // Jetziger Wert für den Dialog; ohne rechtzeitige Antwort bleibt er leer.
  mValue := FDebug.ThreadEvaluator.ValueAt(mPlace.Expression, mPlace.FileName, mPlace.Line,
    TAtlasIdeDebugEditValueWorker.cValueTimeoutMs);
  Result := FDebug.ValueLogic.EditValue.CanEdit(mValue);
  if Result then
  begin
    mPlace.Value := mValue.Text;
    FInstance.Ask(mPlace);
  end;
end;

procedure TAtlasIdeDebugEditValue.UndoAtCursor;
var
  mPlace: TAtlasIdeDebugEditValueWorker.TPlace;
begin
  if (FInstance = nil) or (TAtlasIdeDebugValues.StoppedThread = nil) then
  begin
    Exit;
  end;
  if PlaceAtCursor(mPlace) and UndoPlace(mPlace) then
  begin
    FInstance.Ask(mPlace);
  end
  else
  begin
    FInstance.FMessage.Say(TAtlasValuesStrings.Text(TAtlasValuesTextId.EditValueNoChange));
  end;
end;

/// <summary>„Betrag = 150 (vorher 125)“ für das Zeilenende, in der Warnfarbe.</summary>
function MarkOf(const AChange: TAtlasEditChange): TAtlasInlineValueItem;
begin
  Result := Default(TAtlasInlineValueItem);
  Result.Name := AChange.Expression;
  Result.Text := TAtlasValuesStrings.Fmt(TAtlasValuesTextId.EditValueMark, [AChange.NewValue, AChange.OldValue]);
  Result.State := TAtlasInlineValueState.Ready;
  Result.Changed := True;
end;

{ TAtlasIdeDebugEditValueWorker }

procedure TAtlasIdeDebugEditValueWorker.PaintLine(const Rect: TRect; const Stage: TPaintLineStage;
  const BeforeEvent: Boolean; var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mItems: TAtlasInlineValueItems;
  mChange: TAtlasEditChange;
  mTailKey: string;
  mX: Integer;
  mClip: TAtlasEditorCodeClip;
begin
  if BeforeEvent or (Stage <> plsEndPaint) or (Context = nil) or (Context.LineState = nil) or
    (FChanges.Count = 0) then
  begin
    Exit;
  end;
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasDebugLineEnd.Covered(Rect, Context) then
  begin
    Exit;
  end;
  try
    mItems := nil;
    for mChange in FChanges.Items do
    begin
      if (mChange.Line = Context.LogicalLineNum) and TPathKeys.Same(mChange.FileName, Context.FileName) then
      begin
        mItems := mItems + [MarkOf(mChange)];
      end;
    end;
    if Length(mItems) = 0 then
    begin
      Exit;
    end;
    // Hinter dem letzten Zeichen der Zeile bzw. hinter den Werten im Editor.
    mX := TAtlasDebugLineEnd.Start(Self, Context, Rect, Context.LineState.Text, FStyle, mTailKey);
    // Nach waagrechtem Bildlauf nicht über Zeilennummern und Rinnenspalten.
    mClip := TAtlasEditorCodeClip.Enter(Context, Rect);
    try
      mX := FStyle.Draw(Context.Canvas.Handle, Rect, mX, mItems);
    finally
      mClip.Leave;
    end;
    TAtlasDebugLineEnd.Finish(Self, mTailKey, mX);
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

end.
