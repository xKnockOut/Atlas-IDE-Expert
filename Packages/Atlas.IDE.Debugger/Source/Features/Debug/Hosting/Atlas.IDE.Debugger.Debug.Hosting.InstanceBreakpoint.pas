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
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeInstanceBreakpoint = class
  private
    FDebug: TAtlasDebugContext;
  private const
    cTimeoutMs = 2000;
  private type
    TListener = class(TAtlasDebugListener, IAtlasIdeDebugLaunchCheck)
    private
      FOwner: TAtlasIdeInstanceBreakpoint;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeInstanceBreakpoint);
      /// <inheritdoc/>
      function AllowLaunch(const AProject: IOTAProject): Boolean;
    end;
  private
    FMessage: TAtlasMessageSink;
    FListener: IAtlasDebugListener;
    /// <summary>Felder der Objekte, auf die ein Haltepunkt eingeschränkt wurde, je Adresse.</summary>
    FFields: TDictionary<UInt64, TAtlasEvalParts>;
    /// <summary>Haltepunkt an der Zeile der Schreibmarke in einer Methode des angehaltenen Programms; False mit
    /// Meldung sonst.</summary>
    function TargetBreakpoint(out ABreakpoint: IOTABreakpoint): Boolean;
    /// <summary>Wertet AExpression mit Zeitgrenze aus; False ohne Wert.</summary>
    class function Evaluate(const AExpression: string; out AValue: string): Boolean; static;
    /// <summary>Felder von Self mit ihren Werten; leer, wenn die Auswertung scheitert.</summary>
    function SelfFields: TAtlasEvalParts;
    /// <summary>Bedingungen „Feld = Wert“ zu AFields für die Liste.</summary>
    function FieldItems(const AFields: TAtlasEvalParts): TArray<string>;
    /// <summary>Feld wählen; '' bei Abbruch.</summary>
    function ChooseField(const ABreakpoint: IOTABreakpoint; const AFields: TAtlasEvalParts): string;
    /// <summary>Dateiname des Haltepunkts ABreakpoint.</summary>
    class function Place(const ABreakpoint: IOTABreakpoint): string; static;
    /// <summary>Quelltext-Haltepunkte mit einer Bedingung auf eine Objektadresse.</summary>
    function OrphanBreakpoints: TArray<IOTABreakpoint>;
    /// <summary>Lässt für ABreakpoint eines der gemerkten Felder des Objekts wählen; AField ist die Ersatzbedingung
    /// ('' außer bei Chosen).</summary>
    function Replacement(const ABreakpoint: IOTABreakpoint; out AField: string): TAtlasOrphanAnswer;
    /// <summary>Entfernt in AOrphans die Bedingungen auf Objektadressen oder ersetzt sie (AReplace); die Zahlen stehen
    /// in der Meldung.</summary>
    procedure ChangeOrphans(const AOrphans: TArray<IOTABreakpoint>; AReplace: Boolean);
    /// <summary>Fragt vor dem Start, was mit Bedingungen auf Objektadressen geschehen soll: entfernen, durch ein Feld
    /// ersetzen oder lassen.</summary>
    procedure ResolveOrphans;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Teil starten: Zuhörer bei der Debug-Sitzung anmelden. AMessage schreibt eine Zeile in die
    /// Meldungsansicht.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Meldet den Empfänger ab und gibt alles frei.</summary>
    procedure Release;
    /// <summary>Ist die Funktion gestartet?</summary>
    function Started: Boolean;
    /// <summary>Befehl Atlas.BreakpointOnlyForObject.</summary>
    procedure RestrictToObject;
    /// <summary>Befehl Atlas.BreakpointOnlyIf.</summary>
    procedure RestrictToField;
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
  Atlas.ToolsApi.Debugger.Services;

{ TAtlasIdeInstanceBreakpoint.TListener }

constructor TAtlasIdeInstanceBreakpoint.TListener.Create(AOwner: TAtlasIdeInstanceBreakpoint);
begin
  inherited Create;
  FOwner := AOwner;
end;

function TAtlasIdeInstanceBreakpoint.TListener.AllowLaunch(const AProject: IOTAProject): Boolean;
begin
  FOwner.ResolveOrphans;
  Result := True;
end;

{ TAtlasIdeInstanceBreakpoint }

constructor TAtlasIdeInstanceBreakpoint.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

function TAtlasIdeInstanceBreakpoint.TargetBreakpoint(out ABreakpoint: IOTABreakpoint): Boolean;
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
  Result := FDebug.BreakpointLogic.InstanceBreakpoint.RoutineHasSelf(mLines, mLine);
  if not Result then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.InstanceNoSelf, [mLine + 1]));
  end;
end;

class function TAtlasIdeInstanceBreakpoint.Evaluate(const AExpression: string; out AValue: string): Boolean;
begin
  Result := TAtlasIdeDebugEvaluator.Evaluate(AExpression, TAtlasVisualizerEvaluation.Fields, cTimeoutMs, AValue);
end;

function TAtlasIdeInstanceBreakpoint.SelfFields: TAtlasEvalParts;
var
  mValue: string;
begin
  Result := nil;
  if Evaluate(cAtlasInstanceSelfExpression, mValue) then
  begin
    Result := FDebug.BreakpointLogic.InstanceBreakpoint.FieldChoices(mValue);
  end;
end;

function TAtlasIdeInstanceBreakpoint.FieldItems(const AFields: TAtlasEvalParts): TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AFields));
  for mIndex := 0 to High(AFields) do
  begin
    Result[mIndex] := FDebug.BreakpointLogic.InstanceBreakpoint.FieldCondition(AFields[mIndex].Name,
      AFields[mIndex].Value);
  end;
end;

function TAtlasIdeInstanceBreakpoint.ChooseField(const ABreakpoint: IOTABreakpoint;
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

function TAtlasIdeInstanceBreakpoint.OrphanBreakpoints: TArray<IOTABreakpoint>;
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
      if (mBreakpoint <> nil) and
        FDebug.BreakpointLogic.InstanceBreakpoint.HasAddressCondition(mBreakpoint.Expression) then
      begin
        mFound.Add(mBreakpoint);
      end;
    end;
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

function TAtlasIdeInstanceBreakpoint.Replacement(const ABreakpoint: IOTABreakpoint;
  out AField: string): TAtlasOrphanAnswer;
var
  mAddress: UInt64;
  mFields: TAtlasEvalParts;
begin
  AField := '';
  Result := TAtlasOrphanAnswer.NoFields;
  for mAddress in FDebug.BreakpointLogic.InstanceBreakpoint.Addresses(ABreakpoint.Expression) do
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

procedure TAtlasIdeInstanceBreakpoint.ChangeOrphans(const AOrphans: TArray<IOTABreakpoint>;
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
      mBreakpoint.Expression := FDebug.BreakpointLogic.InstanceBreakpoint.ResolveAddress(mBreakpoint.Expression,
        mAnswer,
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

procedure TAtlasIdeInstanceBreakpoint.ResolveOrphans;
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

procedure TAtlasIdeInstanceBreakpoint.Start(const AMessage: TProc<string>);
begin
  FMessage := TAtlasMessageSink.Create(AMessage);
  if FFields = nil then
  begin
    FFields := TDictionary<UInt64, TAtlasEvalParts>.Create;
  end;
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
    FDebug.Session.Start;
  end;
end;

procedure TAtlasIdeInstanceBreakpoint.Release;
begin
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  FMessage.Clear;
  FreeAndNil(FFields);
end;

function TAtlasIdeInstanceBreakpoint.Started: Boolean;
begin
  Result := FListener <> nil;
end;

procedure TAtlasIdeInstanceBreakpoint.RestrictToObject;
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
    not FDebug.BreakpointLogic.InstanceBreakpoint.TryParseAddress(mValue, mAddress) then
  begin
    FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.InstanceNoAddress, [mValue]));
    Exit;
  end;
  FFields.AddOrSetValue(mAddress, SelfFields);
  mBreakpoint.Expression := FDebug.BreakpointLogic.InstanceBreakpoint.RestrictToObject(mBreakpoint.Expression,
    mAddress);
  FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.InstanceRestricted, [Place(mBreakpoint),
    mBreakpoint.LineNumber, FDebug.BreakpointLogic.InstanceBreakpoint.AddressText(mAddress)]));
end;

procedure TAtlasIdeInstanceBreakpoint.RestrictToField;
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
  mBreakpoint.Expression := FDebug.BreakpointLogic.InstanceBreakpoint.Combine(mBreakpoint.Expression, mCondition);
  FMessage.Say(TAtlasDataBreakpointsStrings.Fmt(TAtlasDataBreakpointsTextId.InstanceFieldSet, [Place(mBreakpoint),
    mBreakpoint.LineNumber,
    mCondition]));
end;

end.
