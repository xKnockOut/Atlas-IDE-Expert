/// <summary>Anhalten, wenn sich ein Feld ändert: Datenhaltepunkt auf die Adresse eines Felds in der IDE.</summary>
/// <remarks>
/// Anhalten, wenn sich ein Feld ändert (#584) im Debugger der IDE:
/// - Befehl Atlas.BreakOnFieldChange „Anhalten, wenn sich FKunde.FSumme
///   ändert“ (Kontextmenü des Editors, nur im angehaltenen Programm): Atlas
///   wertet „Pointer(@FKunde.FSumme)“, „SizeOf(FKunde.FSumme)“ und
///   „SizeOf(Pointer)“ aus und legt mit IOTADebuggerServices.NewAddressBreakpoint
///   einen Datenhaltepunkt (Schreiben) an. Plan und Grenzen kommen aus dem Kern
///   (Atlas.IDE.Debugger.Debug.Internals.DataBreakpoint): vier Plätze, 4 Byte unter Win32, 8 unter
///   Win64, ausgerichtet. Ist das Feld größer, fragt Atlas, ob nur der erste Teil
///   überwacht werden soll; bei Strings überwacht der Platz den Zeiger, bei Char
///   und ShortString die Zeichen selbst.
/// - Belegte Plätze zählt Atlas selbst: aktive Adresshaltepunkte der IDE, die
///   nicht auf Ausführen stehen. Sind alle belegt, kommt eine Meldung statt
///   eines Haltepunkts.
/// - Hinweis beim Setzen: gilt nur für dieses eine Objekt; am Ende der Sitzung
///   entfernt Atlas seine Datenhaltepunkte, weil die Adresse beim nächsten Lauf
///   nicht mehr stimmt.
/// - Bei jedem Halt liest Atlas die überwachten Bytes neu. Haben sie sich
///   geändert, stehen alter und neuer Wert in der Meldungsansicht und bis zum
///   Weiterlaufen im Atlas-Statusfeld.
/// Ein Teil der Feature-Tabelle (debug.dataBreakpoints): aus = kein Zuhörer,
/// Befehl unsichtbar. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.DataBreakpoint;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Contract.DataBreakpoint,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract;

type
  TAtlasIdeDataBreakpoint = class
  private const
    cTimeoutMs = 2000;
    cStatusId = 'atlas.debug.dataBreakpoint';
  private type
    /// <summary>Ein gesetzter Datenhaltepunkt mit dem zuletzt gezeigten Wert.</summary>
    TWatch = record
      Expression: string;
      Breakpoint: IOTABreakpoint;
      Plan: TAtlasDataWatchPlan;
      Kind: TAtlasDataValueKind;
      Value: string;
      Bytes: TBytes;
    end;

    TListener = class(TAtlasDebugListener)
    public
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
  private class var
    FMessage: TAtlasMessageSink;
    FListener: IAtlasDebugListener;
    FWatches: TList<TWatch>;
    /// <summary>Wertet AExpression intern mit Zeitgrenze aus; False ohne Wert.</summary>
    class function Evaluate(const AExpression: string; out AValue: string): Boolean; static;
    /// <summary>Ausdruck unter der Schreibmarke des obersten Editors; '' ohne.</summary>
    class function CursorExpression: string; static;
    /// <summary>Ausdruck für den Befehl: Teil an, Programm angehalten, Feld unter der Schreibmarke, Platz frei;
    /// False mit Meldung sonst.</summary>
    class function TargetExpression(out AExpression: string): Boolean; static;
    /// <summary>Neuer Eintrag mit aktuellem Wert und Bytes, noch ohne Haltepunkt.</summary>
    class function NewWatch(const AExpression: string; const APlan: TAtlasDataWatchPlan): TWatch; static;
    /// <summary>Aktive Datenhaltepunkte der IDE (Adresshaltepunkte zum Lesen oder Schreiben).</summary>
    class function UsedSlots: Integer; static;
    /// <summary>Plan für AExpression aus Adresse und Größe; False mit Meldung, wenn der Debugger sie nicht liefert.
    /// </summary>
    class function PlanFor(const AExpression: string; out APlan: TAtlasDataWatchPlan): Boolean; static;
    /// <summary>Nur einen Teil überwachen? Fragt bei zu großen Feldern; True ohne Frage sonst.</summary>
    class function AcceptPlan(const AExpression: string; const APlan: TAtlasDataWatchPlan): Boolean; static;
    /// <summary>Legt den Adresshaltepunkt nach APlan an; nil ohne Debugger oder bei Fehler.</summary>
    class function CreateBreakpoint(const APlan: TAtlasDataWatchPlan): IOTABreakpoint; static;
    /// <summary>Anzeigetext des Werts nach einer Änderung.</summary>
    class function NewValue(const AWatch: TWatch; const ABytes: TBytes): string; static;
    /// <summary>Prüft die beobachteten Felder auf Änderungen und zeigt die letzte in der Statusleiste.</summary>
    class procedure CheckChanges; static;
    /// <summary>Leert den Eintrag in der Statusleiste.</summary>
    class procedure ClearStatus; static;
    /// <summary>Entfernt alle Datenhaltepunkte; AReport meldet das.</summary>
    class procedure RemoveWatches(AReport: Boolean); static;
  public
    /// <summary>Teil starten: Zuhörer bei der Debug-Sitzung anmelden. AMessage schreibt eine Zeile in die
    /// Meldungsansicht.</summary>
    class procedure Start(const AMessage: TProc<string>); static;
    /// <summary>Zuhörer abmelden, eigene Datenhaltepunkte entfernen.</summary>
    class procedure Release; static;
    /// <summary>Ist die Funktion gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Text des Befehls: mit dem Ausdruck unter der Schreibmarke, solange das Programm angehalten ist.
    /// </summary>
    class function CommandCaption: string; static;
    /// <summary>Befehl Atlas.BreakOnFieldChange.</summary>
    class procedure WatchAtCursor; static;
  end;

implementation

uses
  System.UITypes,
  Vcl.Dialogs,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator,
  Atlas.IDE.Debugger.Debug.Hosting.DataBreakpointsTexts,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Hosting.Host;

{ TAtlasIdeDataBreakpoint.TListener }

procedure TAtlasIdeDataBreakpoint.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  TAtlasIdeDataBreakpoint.CheckChanges;
end;

procedure TAtlasIdeDataBreakpoint.TListener.DebugResumed;
begin
  TAtlasIdeDataBreakpoint.ClearStatus;
end;

procedure TAtlasIdeDataBreakpoint.TListener.DebugEnded;
begin
  TAtlasIdeDataBreakpoint.RemoveWatches(True);
end;

{ TAtlasIdeDataBreakpoint }

class function TAtlasIdeDataBreakpoint.Evaluate(const AExpression: string; out AValue: string): Boolean;
begin
  // Eigene Auswertung: Zustandswechsel dabei sind kein Weiterlaufen.
  TAtlasIdeDebugSession.BeginInternal;
  try
    Result := TAtlasIdeDebugEvaluator.Evaluate(AExpression, TAtlasVisualizerEvaluation.Fields, cTimeoutMs, AValue);
  finally
    TAtlasIdeDebugSession.EndInternal;
  end;
end;

class function TAtlasIdeDataBreakpoint.CursorExpression: string;
var
  mView: IOTAEditView;
  mCursor: TOTAEditPos;
  mLine: string;
begin
  Result := '';
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    Exit;
  end;
  mCursor := mView.CursorPos;
  mLine := TAtlasEditorBuffer.LineText(mView, mCursor.Line);
  Result := TAtlasDebugDataBreakpointSlot.Get.ExpressionAt(mLine, TLspSession.ColumnToIndex(mLine, mCursor.Col,
    TAtlasEditorBuffer.TabWidth(mView.Buffer)));
end;

class function TAtlasIdeDataBreakpoint.TargetExpression(out AExpression: string): Boolean;
begin
  AExpression := '';
  Result := False;
  if not Started then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.DataOff));
  end
  else if TAtlasIdeBreakpoints.StoppedProcess = nil then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.DataNotStopped));
  end
  else
  begin
    AExpression := CursorExpression;
    if AExpression = '' then
    begin
      FMessage.Say(TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.DataNoExpression));
    end
    else if TAtlasDebugDataBreakpointSlot.Get.FreeSlots(UsedSlots) = 0 then
    begin
      FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.DataNoSlot,
        [cAtlasDataBreakpointSlots]));
    end
    else
    begin
      Result := True;
    end;
  end;
end;

class function TAtlasIdeDataBreakpoint.NewWatch(const AExpression: string; const APlan: TAtlasDataWatchPlan): TWatch;
var
  mValue: string;
begin
  Result := Default(TWatch);
  Result.Expression := AExpression;
  Result.Plan := APlan;
  if not Evaluate(AExpression, mValue) then
  begin
    mValue := '';
  end;
  Result.Value := mValue;
  if not TAtlasIdeDebugEvaluator.ReadMemory(APlan.Address, APlan.Length, Result.Bytes) then
  begin
    Result.Bytes := nil;
  end;
  Result.Kind := TAtlasDebugDataBreakpointSlot.Get.KindOf(mValue, Result.Bytes, APlan.Partial);
end;

class function TAtlasIdeDataBreakpoint.UsedSlots: Integer;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
  mBreakpoint: IOTAAddressBreakpoint;
begin
  Result := 0;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.GetAddressBkptCount - 1 do
  begin
    mBreakpoint := mServices.GetAddressBkpt(mIndex);
    if (mBreakpoint <> nil) and mBreakpoint.Enabled and
      (mBreakpoint.GetAccessType <> TOTAAccessType.atExecute) then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasIdeDataBreakpoint.PlanFor(const AExpression: string; out APlan: TAtlasDataWatchPlan): Boolean;
var
  mValue: string;
  mAddress: UInt64;
  mSize, mPointerSize: Integer;
begin
  APlan := Default(TAtlasDataWatchPlan);
  Result := False;
  if not Evaluate(TAtlasDebugDataBreakpointSlot.Get.AddressExpression(AExpression), mValue) or
    not TAtlasDebugInstanceBreakpointSlot.Get.TryParseAddress(mValue, mAddress) then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.DataNoAddress, [AExpression, mValue]));
    Exit;
  end;
  if not Evaluate(TAtlasDebugDataBreakpointSlot.Get.SizeExpression(AExpression), mValue) or
    not TAtlasDebugDataBreakpointSlot.Get.TryParseSize(mValue, mSize) then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.DataNoSize, [AExpression, mValue]));
    Exit;
  end;
  if not Evaluate(cAtlasDataBreakpointPointerSizeExpression, mValue) or
    not TAtlasDebugDataBreakpointSlot.Get.TryParseSize(mValue, mPointerSize) then
  begin
    mPointerSize := 0;
  end;
  APlan := TAtlasDebugDataBreakpointSlot.Get.Plan(mAddress, mSize,
    TAtlasDebugDataBreakpointSlot.Get.MaxLength(mPointerSize));
  Result := APlan.Length > 0;
end;

class function TAtlasIdeDataBreakpoint.AcceptPlan(const AExpression: string;
  const APlan: TAtlasDataWatchPlan): Boolean;
begin
  Result := not APlan.Partial or (MessageDlg(TAtlasDataBreakpointsStrings.Fmt(
    TAtlasDataBreakpointsTextId.DataPartialQuestion,
    [AExpression, APlan.Size, APlan.Length]), mtConfirmation, [mbYes, mbNo], 0) = mrYes);
end;

class function TAtlasIdeDataBreakpoint.CreateBreakpoint(const APlan: TAtlasDataWatchPlan): IOTABreakpoint;
var
  mServices: IOTADebuggerServices;
  mAddress: TOTAAddress;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  mAddress := APlan.Address;
  try
    Result := mServices.NewAddressBreakpoint(mAddress, LongWord(APlan.Length), TOTAAccessType.atWrite,
      TAtlasIdeBreakpoints.StoppedProcess);
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Debugger: Daten-Haltepunkt nicht gesetzt: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      Result := nil;
    end;
  end;
end;

class function TAtlasIdeDataBreakpoint.NewValue(const AWatch: TWatch; const ABytes: TBytes): string;
var
  mElementSize: TBytes;
  mExpression: string;
begin
  mElementSize := nil;
  // string und AnsiString unterscheidet erst der Kopf des neuen Texts; ein leerer String (nil) hat keinen.
  if (AWatch.Kind = TAtlasDataValueKind.Text) and
    not TAtlasIdeDebugEvaluator.ReadMemory(TAtlasDebugDataBreakpointSlot.Get.ElementSizeAddress(ABytes),
      cAtlasDataBreakpointElementSizeBytes, mElementSize) then
  begin
    mElementSize := nil;
  end;
  mExpression := TAtlasDebugDataBreakpointSlot.Get.TextExpression(AWatch.Kind, AWatch.Plan.Address, mElementSize);
  if mExpression = '' then
  begin
    Result := TAtlasDebugDataBreakpointSlot.Get.ValueText(AWatch.Kind, ABytes);
  end
  else if not Evaluate(mExpression, Result) then
  begin
    Result := TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.DataReassigned);
  end;
end;

class procedure TAtlasIdeDataBreakpoint.CheckChanges;
var
  mIndex: Integer;
  mWatch: TWatch;
  mBytes: TBytes;
  mValue, mLast: string;
begin
  if FWatches = nil then
  begin
    Exit;
  end;
  mLast := '';
  for mIndex := 0 to FWatches.Count - 1 do
  begin
    mWatch := FWatches[mIndex];
    if not TAtlasIdeDebugEvaluator.ReadMemory(mWatch.Plan.Address, mWatch.Plan.Length, mBytes) or
      not TAtlasDebugDataBreakpointSlot.Get.Changed(mWatch.Bytes, mBytes) then
    begin
      Continue;
    end;
    mValue := NewValue(mWatch, mBytes);
    FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.DataChanged, [mWatch.Expression,
      mWatch.Value, mValue]));
    mLast := TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.DataStatus, [mWatch.Expression, mWatch.Value,
      mValue]);
    mWatch.Bytes := mBytes;
    mWatch.Value := mValue;
    FWatches[mIndex] := mWatch;
  end;
  if mLast <> '' then
  begin
    TAtlasDebugHostSlot.Get.SetStatusExtra(cStatusId, mLast);
  end;
end;

class procedure TAtlasIdeDataBreakpoint.ClearStatus;
begin
  TAtlasDebugHostSlot.Get.SetStatusExtra(cStatusId, '');
end;

class procedure TAtlasIdeDataBreakpoint.RemoveWatches(AReport: Boolean);
var
  mBreakpoints: TArray<IOTABreakpoint>;
  mIndex: Integer;
begin
  ClearStatus;
  if (FWatches = nil) or (FWatches.Count = 0) then
  begin
    Exit;
  end;
  SetLength(mBreakpoints, FWatches.Count);
  for mIndex := 0 to FWatches.Count - 1 do
  begin
    mBreakpoints[mIndex] := FWatches[mIndex].Breakpoint;
  end;
  FWatches.Clear;
  if AReport then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.DataRemoved, [Length(mBreakpoints)]));
  end;
  TAtlasIdeBreakpoints.RemoveAll(mBreakpoints);
end;

class procedure TAtlasIdeDataBreakpoint.Start(const AMessage: TProc<string>);
begin
  FMessage := TAtlasMessageSink.Create(AMessage);
  if FWatches = nil then
  begin
    FWatches := TList<TWatch>.Create;
  end;
  if FListener = nil then
  begin
    FListener := TListener.Create;
    TAtlasIdeDebugSession.AddListener(FListener);
    TAtlasIdeDebugSession.Start;
  end;
end;

class procedure TAtlasIdeDataBreakpoint.Release;
begin
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
  end;
  FListener := nil;
  RemoveWatches(False);
  ClearStatus;
  FMessage.Clear;
  FreeAndNil(FWatches);
end;

class function TAtlasIdeDataBreakpoint.Started: Boolean;
begin
  Result := FListener <> nil;
end;

class function TAtlasIdeDataBreakpoint.CommandCaption: string;
var
  mExpression: string;
begin
  mExpression := '';
  if Started and (TAtlasIdeBreakpoints.StoppedProcess <> nil) then
  begin
    mExpression := CursorExpression;
  end;
  if mExpression = '' then
  begin
    Result := TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.DataCommand);
  end
  else
  begin
    Result := TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.DataCommandFor, [mExpression]);
  end;
end;

class procedure TAtlasIdeDataBreakpoint.WatchAtCursor;
var
  mExpression: string;
  mPlan: TAtlasDataWatchPlan;
  mWatch: TWatch;
begin
  if not TargetExpression(mExpression) or not PlanFor(mExpression, mPlan) or not AcceptPlan(mExpression, mPlan) then
  begin
    Exit;
  end;
  mWatch := NewWatch(mExpression, mPlan);
  mWatch.Breakpoint := CreateBreakpoint(mPlan);
  if mWatch.Breakpoint = nil then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.DataRejected, [mExpression,
      cAtlasDataBreakpointSlots]));
    Exit;
  end;
  FWatches.Add(mWatch);
  FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.DataSet, [mExpression, mPlan.Length,
    TAtlasDebugInstanceBreakpointSlot.Get.AddressText(mPlan.Address), mWatch.Value]));
  if mWatch.Kind = TAtlasDataValueKind.Text then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.DataTextHint));
  end;
  FMessage.Say(TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.DataSessionHint));
end;

end.
