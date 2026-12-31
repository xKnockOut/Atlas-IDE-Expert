/// <summary>Haltepunkt nur für ein Objekt in der IDE: Bedingung auf Self oder ein Feld davon.</summary>
/// <remarks>
/// Haltepunkt nur für ein Objekt (#857) im Debugger der IDE:
/// - „Haltepunkt nur für dieses Objekt“ (Atlas.BreakpointOnlyForObject): Im
///   angehaltenen Programm wertet Atlas „Pointer(Self)“ aus und schränkt den
///   Haltepunkt auf der Zeile der Schreibmarke darauf ein; eine vorhandene
///   Bedingung bleibt erhalten (Kern Atlas.IDE.Debugger.Debug.Internals.InstanceBreakpoint).
///   Dabei merkt sich Atlas die einfachen Felder des Objekts für das spätere
///   Ersetzen (nur solange die IDE läuft).
/// - „Haltepunkt nur wenn …“ (Atlas.BreakpointOnlyIf): Feldwert von Self
///   wählen, Bedingung „Nr = 4711“; sie gilt auch in späteren Sitzungen.
/// - Beides nur in Methoden: Die Routine an der Zeile des Haltepunkts muss ein
///   Self haben, sonst eine Meldung statt einer Bedingung.
/// - Vor dem nächsten Start (IAtlasIdeDebugLaunchCheck) fragt ein Dialog nach
///   Adressbedingungen der letzten Sitzung: entfernen, durch eine
///   Feldbedingung ersetzen (Felder des gemerkten Objekts; ohne gemerkte
///   Felder wird die Adressbedingung entfernt, bei Abbruch der Feldwahl bleibt
///   sie) oder behalten. Der Start läuft in jedem Fall weiter.
/// Ein Teil der Feature-Tabelle (debug.instanceBreakpoints): aus = kein
/// Zuhörer, Befehle unsichtbar. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.InstanceBreakpoint;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Contract.InstanceBreakpoint,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract;

type
  TAtlasIdeInstanceBreakpoint = class
  private const
    cTimeoutMs = 2000;
  private type
    TListener = class(TAtlasDebugListener, IAtlasIdeDebugLaunchCheck)
    public
      /// <inheritdoc/>
      function AllowLaunch(const AProject: IOTAProject): Boolean;
    end;
  private class var
    FMessage: TAtlasMessageSink;
    FListener: IAtlasDebugListener;
    /// <summary>Felder der Objekte, auf die ein Haltepunkt eingeschränkt wurde, je Adresse.</summary>
    FFields: TDictionary<UInt64, TAtlasEvalParts>;
    /// <summary>Haltepunkt an der Zeile der Schreibmarke in einer Methode des angehaltenen Programms; False mit
    /// Meldung sonst.</summary>
    class function TargetBreakpoint(out ABreakpoint: IOTABreakpoint): Boolean; static;
    /// <summary>Wertet AExpression mit Zeitgrenze aus; False ohne Wert.</summary>
    class function Evaluate(const AExpression: string; out AValue: string): Boolean; static;
    /// <summary>Felder von Self mit ihren Werten; leer, wenn die Auswertung scheitert.</summary>
    class function SelfFields: TAtlasEvalParts; static;
    /// <summary>Bedingungen „Feld = Wert“ zu AFields für die Liste.</summary>
    class function FieldItems(const AFields: TAtlasEvalParts): TArray<string>; static;
    /// <summary>Feld wählen; '' bei Abbruch.</summary>
    class function ChooseField(const ABreakpoint: IOTABreakpoint; const AFields: TAtlasEvalParts): string; static;
    /// <summary>Dateiname des Haltepunkts ABreakpoint.</summary>
    class function Place(const ABreakpoint: IOTABreakpoint): string; static;
    /// <summary>Quelltext-Haltepunkte mit einer Bedingung auf eine Objektadresse.</summary>
    class function OrphanBreakpoints: TArray<IOTABreakpoint>; static;
    /// <summary>Lässt für ABreakpoint eines der gemerkten Felder des Objekts wählen; AField ist die Ersatzbedingung
    /// ('' außer bei Chosen).</summary>
    class function Replacement(const ABreakpoint: IOTABreakpoint; out AField: string): TAtlasOrphanAnswer; static;
    /// <summary>Entfernt in AOrphans die Bedingungen auf Objektadressen oder ersetzt sie (AReplace); die Zahlen stehen
    /// in der Meldung.</summary>
    class procedure ChangeOrphans(const AOrphans: TArray<IOTABreakpoint>; AReplace: Boolean); static;
    /// <summary>Fragt vor dem Start, was mit Bedingungen auf Objektadressen geschehen soll: entfernen, durch ein Feld
    /// ersetzen oder lassen.</summary>
    class procedure ResolveOrphans; static;
  public
    /// <summary>Teil starten: Zuhörer bei der Debug-Sitzung anmelden. AMessage schreibt eine Zeile in die
    /// Meldungsansicht.</summary>
    class procedure Start(const AMessage: TProc<string>); static;
    /// <summary>Meldet den Empfänger ab und gibt alles frei.</summary>
    class procedure Release; static;
    /// <summary>Ist die Funktion gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl Atlas.BreakpointOnlyForObject.</summary>
    class procedure RestrictToObject; static;
    /// <summary>Befehl Atlas.BreakpointOnlyIf.</summary>
    class procedure RestrictToField; static;
  end;

implementation

uses
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.DataBreakpointsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.InstanceBreakpointView,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic;

{ TAtlasIdeInstanceBreakpoint.TListener }

function TAtlasIdeInstanceBreakpoint.TListener.AllowLaunch(const AProject: IOTAProject): Boolean;
begin
  TAtlasIdeInstanceBreakpoint.ResolveOrphans;
  Result := True;
end;

{ TAtlasIdeInstanceBreakpoint }

class function TAtlasIdeInstanceBreakpoint.TargetBreakpoint(out ABreakpoint: IOTABreakpoint): Boolean;
var
  mView: IOTAEditView;
  mLine: Integer;
  mLines: TArray<string>;
begin
  ABreakpoint := nil;
  Result := False;
  if not Started then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.InstanceOff));
    Exit;
  end;
  if TAtlasIdeBreakpoints.StoppedProcess = nil then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.InstanceNotStopped));
    Exit;
  end;
  mView := TAtlasEditorBuffer.ActiveView;
  if mView = nil then
  begin
    Exit;
  end;
  mLine := mView.CursorPos.Line - 1;
  ABreakpoint := TAtlasIdeBreakpoints.Find(mView.Buffer.FileName, mLine);
  if ABreakpoint = nil then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.InstanceNoBreakpoint, [mLine + 1]));
    Exit;
  end;
  mLines := TAtlasEditorBuffer.Text(mView.Buffer).Replace(#13#10, #10).Split([#10]);
  Result := TAtlasDebugInstanceBreakpointSlot.Get.RoutineHasSelf(mLines, mLine);
  if not Result then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.InstanceNoSelf, [mLine + 1]));
  end;
end;

class function TAtlasIdeInstanceBreakpoint.Evaluate(const AExpression: string; out AValue: string): Boolean;
begin
  Result := TAtlasIdeDebugEvaluator.Evaluate(AExpression, TAtlasVisualizerEvaluation.Fields, cTimeoutMs, AValue);
end;

class function TAtlasIdeInstanceBreakpoint.SelfFields: TAtlasEvalParts;
var
  mValue: string;
begin
  Result := nil;
  if Evaluate(cAtlasInstanceSelfExpression, mValue) then
  begin
    Result := TAtlasDebugInstanceBreakpointSlot.Get.FieldChoices(mValue);
  end;
end;

class function TAtlasIdeInstanceBreakpoint.FieldItems(const AFields: TAtlasEvalParts): TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AFields));
  for mIndex := 0 to High(AFields) do
  begin
    Result[mIndex] := TAtlasDebugInstanceBreakpointSlot.Get.FieldCondition(AFields[mIndex].Name, AFields[mIndex].Value);
  end;
end;

class function TAtlasIdeInstanceBreakpoint.ChooseField(const ABreakpoint: IOTABreakpoint;
  const AFields: TAtlasEvalParts): string;
var
  mItems: TArray<string>;
  mItem: Integer;
begin
  Result := '';
  mItems := FieldItems(AFields);
  if TAtlasInstanceBreakpointDialog.Ask(TAtlasDataBreakpointsStrings.Text(
    TAtlasDataBreakpointsTextId.InstanceFieldTitle),
    TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.InstanceFieldSummary, [Place(ABreakpoint),
      ABreakpoint.LineNumber]),
    mItems, TArray<string>.Create(TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.InstanceFieldApply),
    TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.InstanceCancel)), 1, mItem) = 0 then
  begin
    if (mItem >= 0) and (mItem <= High(mItems)) then
    begin
      Result := mItems[mItem];
    end;
  end;
end;

class function TAtlasIdeInstanceBreakpoint.Place(const ABreakpoint: IOTABreakpoint): string;
begin
  Result := ExtractFileName(ABreakpoint.FileName);
end;

class function TAtlasIdeInstanceBreakpoint.OrphanBreakpoints: TArray<IOTABreakpoint>;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
  mBreakpoint: IOTASourceBreakpoint;
  mFound: TList<IOTABreakpoint>;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  mFound := TList<IOTABreakpoint>.Create;
  try
    for mIndex := 0 to mServices.SourceBkptCount - 1 do
    begin
      mBreakpoint := mServices.SourceBkpts[mIndex];
      if (mBreakpoint <> nil) and TAtlasDebugInstanceBreakpointSlot.Get.HasAddressCondition(mBreakpoint.Expression) then
      begin
        mFound.Add(mBreakpoint);
      end;
    end;
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

class function TAtlasIdeInstanceBreakpoint.Replacement(const ABreakpoint: IOTABreakpoint;
  out AField: string): TAtlasOrphanAnswer;
var
  mAddress: UInt64;
  mFields: TAtlasEvalParts;
begin
  AField := '';
  Result := TAtlasOrphanAnswer.NoFields;
  for mAddress in TAtlasDebugInstanceBreakpointSlot.Get.Addresses(ABreakpoint.Expression) do
  begin
    if (FFields <> nil) and FFields.TryGetValue(mAddress, mFields) and (mFields <> nil) then
    begin
      AField := ChooseField(ABreakpoint, mFields);
      Result := TAtlasOrphanAnswer.Chosen;
      if AField = '' then
      begin
        Result := TAtlasOrphanAnswer.Cancelled;
      end;
      Exit;
    end;
  end;
end;

class procedure TAtlasIdeInstanceBreakpoint.ChangeOrphans(const AOrphans: TArray<IOTABreakpoint>;
  AReplace: Boolean);
var
  mBreakpoint: IOTABreakpoint;
  mAnswer: TAtlasOrphanAnswer;
  mField: string;
  mCounts: array[TAtlasOrphanAnswer] of Integer;
begin
  FillChar(mCounts, SizeOf(mCounts), 0);
  for mBreakpoint in AOrphans do
  begin
    mField := '';
    mAnswer := TAtlasOrphanAnswer.NoFields;
    if AReplace then
    begin
      mAnswer := Replacement(mBreakpoint, mField);
    end;
    Inc(mCounts[mAnswer]);
    if mAnswer <> TAtlasOrphanAnswer.Cancelled then
    begin
      mBreakpoint.Expression := TAtlasDebugInstanceBreakpointSlot.Get.ResolveAddress(mBreakpoint.Expression, mAnswer,
        mField);
    end;
  end;
  // Alles abgebrochen: nichts geändert, nichts zu melden.
  if mCounts[TAtlasOrphanAnswer.Cancelled] < Length(AOrphans) then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.InstanceOrphanDone,
      [mCounts[TAtlasOrphanAnswer.NoFields], mCounts[TAtlasOrphanAnswer.Chosen]]));
  end;
end;

class procedure TAtlasIdeInstanceBreakpoint.ResolveOrphans;
var
  mOrphans: TArray<IOTABreakpoint>;
  mItems: TArray<string>;
  mIndex, mItem, mChoice: Integer;
begin
  mOrphans := OrphanBreakpoints;
  if mOrphans = nil then
  begin
    Exit;
  end;
  SetLength(mItems, Length(mOrphans));
  for mIndex := 0 to High(mOrphans) do
  begin
    mItems[mIndex] := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointCheckProblemLine,
      [Place(mOrphans[mIndex]), mOrphans[mIndex].LineNumber, mOrphans[mIndex].Expression]);
  end;
  mChoice := TAtlasInstanceBreakpointDialog.Ask(TAtlasDataBreakpointsStrings.Text(
    TAtlasDataBreakpointsTextId.InstanceOrphanTitle),
    TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.InstanceOrphanSummary, [Length(mOrphans)]), mItems,
    TArray<string>.Create(TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.InstanceOrphanRemove),
    TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.InstanceOrphanReplace),
    TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.InstanceOrphanKeep)), 2, mItem);
  if mChoice >= 0 then
  begin
    ChangeOrphans(mOrphans, mChoice = 1);
  end;
end;

class procedure TAtlasIdeInstanceBreakpoint.Start(const AMessage: TProc<string>);
begin
  FMessage := TAtlasMessageSink.Create(AMessage);
  if FFields = nil then
  begin
    FFields := TDictionary<UInt64, TAtlasEvalParts>.Create;
  end;
  if FListener = nil then
  begin
    FListener := TListener.Create;
    TAtlasIdeDebugSession.AddListener(FListener);
    TAtlasIdeDebugSession.Start;
  end;
end;

class procedure TAtlasIdeInstanceBreakpoint.Release;
begin
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
  end;
  FListener := nil;
  FMessage.Clear;
  FreeAndNil(FFields);
end;

class function TAtlasIdeInstanceBreakpoint.Started: Boolean;
begin
  Result := FListener <> nil;
end;

class procedure TAtlasIdeInstanceBreakpoint.RestrictToObject;
var
  mBreakpoint: IOTABreakpoint;
  mValue: string;
  mAddress: UInt64;
begin
  if not TargetBreakpoint(mBreakpoint) then
  begin
    Exit;
  end;
  if not Evaluate(cAtlasInstanceSelfAddressExpression, mValue) or
    not TAtlasDebugInstanceBreakpointSlot.Get.TryParseAddress(mValue, mAddress) then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.InstanceNoAddress, [mValue]));
    Exit;
  end;
  FFields.AddOrSetValue(mAddress, SelfFields);
  mBreakpoint.Expression := TAtlasDebugInstanceBreakpointSlot.Get.RestrictToObject(mBreakpoint.Expression, mAddress);
  FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.InstanceRestricted, [Place(mBreakpoint),
    mBreakpoint.LineNumber, TAtlasDebugInstanceBreakpointSlot.Get.AddressText(mAddress)]));
end;

class procedure TAtlasIdeInstanceBreakpoint.RestrictToField;
var
  mBreakpoint: IOTABreakpoint;
  mFields: TAtlasEvalParts;
  mCondition: string;
begin
  if not TargetBreakpoint(mBreakpoint) then
  begin
    Exit;
  end;
  mFields := SelfFields;
  if mFields = nil then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Text(TAtlasDataBreakpointsTextId.InstanceNoFields));
    Exit;
  end;
  mCondition := ChooseField(mBreakpoint, mFields);
  if mCondition = '' then
  begin
    Exit;
  end;
  mBreakpoint.Expression := TAtlasDebugInstanceBreakpointSlot.Get.Combine(mBreakpoint.Expression, mCondition);
  FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.InstanceFieldSet, [Place(mBreakpoint),
    mBreakpoint.LineNumber,
    mCondition]));
end;

end.
