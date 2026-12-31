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
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.InlineValuePainter,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Host;

type
  TAtlasIdeDebugEditValue = class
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
    public
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
    TPlace = TAtlasEditPlace;
  private class var
    FInstance: TAtlasIdeDebugEditValue;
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
    constructor Create(const ARun: TAtlasDebugHostRunner; const AMessage: TProc<string>; const AChanged: TProc);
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
    /// <summary>Stelle an der Schreibmarke des aktiven Editors; False ohne Bezeichner.</summary>
    class function PlaceAtCursor(out APlace: TPlace): Boolean; static;
  public
    destructor Destroy; override;
    /// <summary>Teil starten. ARun schickt Befehle an den laufenden Server, AMessage schreibt in die
    /// Meldungsansicht, AChanged läuft nach jeder Änderung (Werte im Editor neu auswerten).</summary>
    class procedure Start(const ARun: TAtlasDebugHostRunner; const AMessage: TProc<string>;
      const AChanged: TProc); static;
    /// <summary>Weiter beobachten: Leiste zu und Halte neu setzen.</summary>
    class procedure Release; static;
    /// <summary>Ist die Funktion gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>debug.editValues an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Aktionen unter dem Wert im Debug-Hover.</summary>
    class function Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>; static;
    /// <summary>Aktion AAction für AValue an AFileName, ALine (1-basiert); False, wenn sie nicht hierher gehört.
    /// </summary>
    class function Act(const AValue: TAtlasDebugValue; const AFileName: string; ALine, AAction: Integer): Boolean;
      static;
    /// <summary>Befehl Atlas.DebugEditValue: Wert an der Schreibmarke ändern.</summary>
    class procedure EditAtCursor; static;
    /// <summary>Taste F2: False, wenn das Programm nicht angehalten ist oder kein Bezeichner an der Schreibmarke
    /// steht (die Taste geht dann an die IDE).</summary>
    class function TryEditAtCursor: Boolean; static;
    /// <summary>Befehl Atlas.DebugUndoValue: geänderten Wert an der Schreibmarke zurücksetzen.</summary>
    class procedure UndoAtCursor; static;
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
  Atlas.IDE.Debugger.Debug.Hosting.ThreadEvaluator,
  Atlas.IDE.Debugger.Debug.Hosting.IdeValues,
  Atlas.IDE.Debugger.Debug.Hosting.LineEnd,
  Atlas.IDE.Debugger.Debug.Hosting.EditValueDialog,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.ToolsApi.Editor.Refresh;

{ TAtlasIdeDebugEditValue.TListener }

procedure TAtlasIdeDebugEditValue.TListener.DebugResumed;
begin
  if FInstance <> nil then
  begin
    FInstance.Forget;
  end;
end;

procedure TAtlasIdeDebugEditValue.TListener.DebugEnded;
begin
  if FInstance <> nil then
  begin
    FInstance.Forget;
  end;
end;

{ TAtlasIdeDebugEditValue.TEvents }

function TAtlasIdeDebugEditValue.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents];
end;

function TAtlasIdeDebugEditValue.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasIdeDebugEditValue }

constructor TAtlasIdeDebugEditValue.Create(const ARun: TAtlasDebugHostRunner; const AMessage: TProc<string>;
  const AChanged: TProc);
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FRun := ARun;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FChanged := AChanged;
  FIndex := -1;
  FChanges := TAtlasDebugEditValueSlot.Get.NewChanges();
  FStyle := TAtlasInlineValuePainter.Create;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
end;

destructor TAtlasIdeDebugEditValue.Destroy;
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

procedure TAtlasIdeDebugEditValue.Answered(ARequest: Integer; const APlace: TPlace; const AAnswer: string);
begin
  // Eine neuere Anfrage oder ein Schritt dazwischen: nichts mehr anzeigen.
  if not TAtlasDebugEditValueSlot.Get.Current(ARequest, FRequest, TAtlasIdeDebugValues.StoppedThread <> nil) then
  begin
    Exit;
  end;
  Edit(APlace, TAtlasDebugEditValueSlot.Get.ReadAnswerText(AAnswer, APlace.Expression));
end;

procedure TAtlasIdeDebugEditValue.Edit(const APlace: TPlace; const AInfo: TAtlasEditInfo);
var
  mNew: string;
  mCheck: TAtlasEditCheck;
begin
  mNew := APlace.Direct;
  if (mNew = '') and not TAtlasEditValueDialog.Execute(AInfo, APlace.Value, mNew) then
  begin
    Exit;
  end;
  // Umschalten und Rückgängig: wie der Dialog umsetzen (Typpräfix, Hochkommas), sonst unverändert.
  mCheck := TAtlasDebugEditValueSlot.Get.Check(AInfo, mNew);
  // Umschalten einer nur lesbaren Eigenschaft: Der Dialog sagt das selbst, hier die Meldung statt eines Versuchs.
  if TAtlasDebugEditValueSlot.Get.Refused(APlace.Direct, mCheck) then
  begin
    MessageDlg(TAtlasEditValueDialog.ProblemText(mCheck), mtWarning, [mbOK], 0);
    Exit;
  end;
  mNew := TAtlasDebugEditValueSlot.Get.Final(APlace.Direct, mNew, mCheck);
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

procedure TAtlasIdeDebugEditValue.Forget;
begin
  Inc(FRequest);
  if FChanges.Count > 0 then
  begin
    FChanges.Clear;
    TAtlasDebugLineEnd.Invalidate;
  end;
end;

class function TAtlasIdeDebugEditValue.PlaceAtCursor(out APlace: TPlace): Boolean;
var
  mView: IOTAEditView;
  mLine: string;
begin
  APlace := Default(TPlace);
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

/// <summary>APlace für „Rückgängig“: alter Wert als Direct; False ohne gemerkte Änderung.</summary>
function UndoPlace(var APlace: TAtlasIdeDebugEditValue.TPlace): Boolean;
var
  mChange: TAtlasEditChange;
begin
  Result := (TAtlasIdeDebugEditValue.FInstance <> nil) and
    TAtlasIdeDebugEditValue.FInstance.FChanges.Find(APlace.FileName, APlace.Expression, mChange);
  if Result then
  begin
    TAtlasDebugEditValueSlot.Get.ApplyUndo(APlace, mChange);
  end;
end;

class procedure TAtlasIdeDebugEditValue.Start(const ARun: TAtlasDebugHostRunner; const AMessage: TProc<string>;
  const AChanged: TProc);
begin
  if FInstance <> nil then
  begin
    Exit;
  end;
  FInstance := TAtlasIdeDebugEditValue.Create(ARun, AMessage, AChanged);
  FInstance.FListener := TListener.Create;
  TAtlasIdeDebugSession.AddListener(FInstance.FListener);
  TAtlasIdeDebugSession.Start;
end;

class procedure TAtlasIdeDebugEditValue.Release;
var
  mInstance: TAtlasIdeDebugEditValue;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  mInstance := FInstance;
  FInstance := nil;
  if mInstance.FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(mInstance.FListener);
  end;
  mInstance.FListener := nil;
  mInstance.Free;
  TAtlasDebugLineEnd.Invalidate;
end;

class function TAtlasIdeDebugEditValue.Started: Boolean;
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

class function TAtlasIdeDebugEditValue.Actions(const AValue: TAtlasDebugValue): TArray<TAtlasDebugValueFix>;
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
  Result := [TAtlasDebugValueFix.Create(cEditAction, TAtlasValuesStrings.Text(TAtlasValuesTextId.EditValueAction))];
  // Booleans per Klick umschalten.
  if TAtlasDebugEditValueSlot.Get.Toggled(AValue.Text, mNew) then
  begin
    Result := Result + [TAtlasDebugValueFix.Create(cToggleAction,
      TAtlasValuesStrings.Fmt(TAtlasValuesTextId.EditValueToggle, [mNew]))];
  end;
  // Der Hover gehört zum aktiven Editor.
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView <> nil) and (mView.Buffer <> nil) and
    FInstance.FChanges.Find(mView.Buffer.FileName, AValue.Expression, mChange) then
  begin
    Result := Result + [TAtlasDebugValueFix.Create(cUndoAction,
      TAtlasValuesStrings.Fmt(TAtlasValuesTextId.EditValueUndo, [mChange.OldValue]))];
  end;
end;

/// <summary>Antwort des Servers zur Anfrage ARequest an die laufende Instanz.</summary>
function AnswerTo(ARequest: Integer; const APlace: TAtlasIdeDebugEditValue.TPlace): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    begin
      if TAtlasIdeDebugEditValue.FInstance <> nil then
      begin
        TAtlasIdeDebugEditValue.FInstance.Answered(ARequest, APlace, AAnswer);
      end;
    end;
end;

procedure TAtlasIdeDebugEditValue.Ask(const APlace: TPlace);
begin
  Inc(FRequest);
  // Ohne laufenden Server freie Eingabe.
  if not Assigned(FRun) or not FRun(cAtlasEditValueCommand,
    TAtlasDebugEditValueSlot.Get.Arguments(TLspSession.PathToUri(APlace.FileName), APlace.Line - 1, APlace.Expression),
    cRequestTimeoutMs, AnswerTo(FRequest, APlace)) then
  begin
    Edit(APlace, TAtlasEditInfo.Plain(APlace.Expression));
  end;
end;

class function TAtlasIdeDebugEditValue.Act(const AValue: TAtlasDebugValue; const AFileName: string;
  ALine, AAction: Integer): Boolean;
var
  mPlace: TPlace;
  mNew: string;
begin
  Result := TAtlasDebugEditValueSlot.Get.OwnAction(AAction);
  if not Result or (FInstance = nil) or (TAtlasIdeDebugValues.StoppedThread = nil) then
  begin
    Exit;
  end;
  mPlace := Default(TPlace);
  mPlace.FileName := AFileName;
  mPlace.Line := ALine;
  mPlace.Expression := AValue.Expression;
  mPlace.Value := AValue.Text;
  if (AAction = cToggleAction) and TAtlasDebugEditValueSlot.Get.Toggled(AValue.Text, mNew) then
  begin
    mPlace.Direct := mNew;
  end
  else if (AAction = cUndoAction) and not UndoPlace(mPlace) then
  begin
    Exit;
  end;
  // Auch Umschalten und Rückgängig fragen den Server: Eine Eigenschaft mit Setter ändert Atlas nur nach Rückfrage.
  FInstance.Ask(mPlace);
end;

class procedure TAtlasIdeDebugEditValue.EditAtCursor;
begin
  if not TryEditAtCursor and (FInstance <> nil) then
  begin
    FInstance.FMessage.Say(TAtlasValuesStrings.Text(TAtlasValuesTextId.EditValueNoValue));
  end;
end;

/// <summary>ANew über den Setter in AInfo setzen: der Aufruf ausgewertet vom Debugger der IDE (IOTAThread.Evaluate
/// mit Nebenwirkungen, wie „Auswerten“ in Auswerten/Ändern). AResult: danach gelesener Wert bzw. Fehlertext.</summary>
function CallSetter(const AInfo: TAtlasEditInfo; const AFileName: string; ALine: Integer; const ANew: string;
  out AResult: string): Boolean;
var
  mValues: TAtlasIdeDebugValues;
  mValue, mNow: TAtlasDebugValue;
begin
  AResult := '';
  mValues := TAtlasIdeDebugValues.Create;
  try
    // Eine verzögerte Antwort (LLDB) zeigt sich beim nächsten Auswerten.
    mValue := mValues.Evaluate(TAtlasDebugEditValueSlot.Get.SetterCall(AInfo, ANew), AFileName, ALine, True, nil);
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

function TAtlasIdeDebugEditValue.Apply(const APlace: TPlace; const AInfo: TAtlasEditInfo; const ANew: string): Boolean;
var
  mOutcome: string;
begin
  TAtlasIdeDebugSession.BeginInternal;
  try
    if AInfo.Setter <> '' then
    begin
      Result := CallSetter(AInfo, APlace.FileName, APlace.Line, ANew, mOutcome);
    end
    else
    begin
      Result := TAtlasIdeDebugValues.Modify(APlace.Expression, APlace.FileName, APlace.Line, ANew, mOutcome);
    end;
  finally
    TAtlasIdeDebugSession.EndInternal;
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
    FChanges.Add(TAtlasDebugEditValueSlot.Get.ChangeOf(APlace, ANew, mOutcome));
  end;
  if Assigned(FChanged) then
  begin
    FChanged();
  end;
  TAtlasDebugLineEnd.Invalidate;
end;

class function TAtlasIdeDebugEditValue.TryEditAtCursor: Boolean;
var
  mPlace: TPlace;
  mValue: TAtlasDebugValue;
begin
  Result := (FInstance <> nil) and Enabled and (TAtlasIdeDebugValues.StoppedThread <> nil) and
    PlaceAtCursor(mPlace);
  if not Result then
  begin
    Exit;
  end;
  // Jetziger Wert für den Dialog; ohne rechtzeitige Antwort bleibt er leer.
  mValue := TAtlasIdeInternalEvaluator.ValueAt(mPlace.Expression, mPlace.FileName, mPlace.Line, cValueTimeoutMs);
  Result := TAtlasDebugEditValueSlot.Get.CanEdit(mValue);
  if Result then
  begin
    mPlace.Value := mValue.Text;
    FInstance.Ask(mPlace);
  end;
end;

class procedure TAtlasIdeDebugEditValue.UndoAtCursor;
var
  mPlace: TPlace;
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

procedure TAtlasIdeDebugEditValue.PaintLine(const Rect: TRect; const Stage: TPaintLineStage;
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
