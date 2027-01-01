/// <summary>Logpunkte in der IDE: Quelltext-Haltepunkte ohne Anhalten, die eine Meldung ins Ereignisprotokoll
/// schreiben.</summary>
/// <remarks>
/// Logpunkte (#583), IDE-Schicht: Ein Logpunkt ist ein Quelltext-Haltepunkt
/// der IDE ohne Anhalten (DoBreak aus) in der Gruppe cGroup, der eine Meldung
/// und höchstens einen ausgewerteten Ausdruck ins Ereignisprotokoll schreibt
/// (TAtlasLogpointPlan). Atlas führt Meldung und Wert im eigenen
/// Ereignisprotokoll (#580) zu einer Zeile zusammen.
/// - Set: an der Zeile eines Rechtsklicks in die Rinne
///   (TAtlasDebugHost.TakeGutterLine), sonst an der Cursorzeile; der Dialog
///   (TAtlasLogpointDialog) setzt, ändert oder entfernt. Ein gewöhnlicher
///   Haltepunkt an der Zeile wird zum Logpunkt.
/// - Den Text mit Platzhaltern merkt Atlas je Datei und Zeile, solange die IDE
///   läuft, und findet ihn über Meldung und Ausdruck des Haltepunkts (die
///   Zeile wandert beim Bearbeiten); sonst wird er aus beiden zurückgewonnen.
/// - Alle aus, an, löschen: nur Haltepunkte der Gruppe cGroup.
/// - „Zahl aufzeichnen“ (#2552) steht in der gemerkten Eingabe; RecordedInput
///   findet sie zum Ort der Ausgabe für den Logpunkt-Verlauf.
/// - Lines/Item liefern der Rinne (TAtlasIdeLogpointGutter) die Zeilen ohne
///   IDE-Aufrufe; Refresh liest die Haltepunkte höchstens alle cRefreshMs neu.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Logpoints;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Contract.Logpoint,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Logpunkt an einer Zeile, wie ihn die Rinne zeigt.</summary>
  TAtlasIdeLogpointMark = record
    /// <summary>0-basiert.</summary>
    Line: Integer;
    Enabled: Boolean;
    Input: TAtlasLogpointInput;
  end;

  TAtlasIdeLogpoints = class
  private
    FDebug: TAtlasDebugContext;
  public const
    /// <summary>Haltepunktgruppe der Logpunkte (in der Haltepunktliste der IDE sichtbar).</summary>
    cGroup = 'Atlas.Logpunkte';
    cRefreshMs = 1000;
  private
    FMessage: TProc<string>;
    /// <summary>Eingaben der gesetzten Logpunkte je Datei und Zeile.</summary>
    FInputs: IAtlasLogpointInputs;
    /// <summary>Datei (groß) → Logpunkte; neu gelesen von Refresh.</summary>
    FMarks: TDictionary<string, TArray<TAtlasIdeLogpointMark>>;
    FRefreshedAt: UInt64;
    /// <summary>Datei und Zeile der Schreibmarke im aktiven Editor; False ohne Editor.</summary>
    function TargetLine(out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Eingaben des Logpunkts ABreakpoint; leer, wenn es keiner ist.</summary>
    function InputOf(const ABreakpoint: IOTABreakpoint): TAtlasLogpointInput;
    /// <summary>Setzt oder ändert den Logpunkt in AFileName, Zeile ALine; False, wenn das nicht ging.</summary>
    function Apply(const AFileName: string; ALine: Integer; const AExisting: IOTABreakpoint;
      const AInput: TAtlasLogpointInput): Boolean;
    /// <summary>Entfernt den Logpunkt ABreakpoint in AFileName.</summary>
    procedure Remove(const AFileName: string; const ABreakpoint: IOTABreakpoint);
    /// <summary>Alle Logpunkte von Atlas.</summary>
    class function Own: TArray<IOTABreakpoint>; static;
    /// <summary>Gibt AText an die Meldungsausgabe.</summary>
    procedure Say(const AText: string);
    /// <summary>Logpunkte geändert: Markierungen neu lesen und Editor neu zeichnen.</summary>
    procedure Changed;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Startet die Logpunkte mit der Meldungsausgabe AMessage.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Gibt alles frei.</summary>
    procedure Release;
    /// <summary>Sind die Logpunkte gestartet?</summary>
    function Started: Boolean;
    /// <summary>Gehört ABreakpoint zu den Logpunkten?</summary>
    class function IsLogpoint(const ABreakpoint: IOTABreakpoint): Boolean; static;
    /// <summary>Dialog für die Zeile der Rinne bzw. des Cursors.</summary>
    procedure SetAtCursor;
    /// <summary>Schaltet alle Logpunkte aus.</summary>
    procedure DisableAll;
    /// <summary>Schaltet alle Logpunkte ein.</summary>
    procedure EnableAll;
    /// <summary>Löscht alle Logpunkte.</summary>
    procedure DeleteAll;
    /// <summary>Haltepunkte neu lesen; ohne AForce höchstens alle cRefreshMs.</summary>
    procedure Refresh(AForce: Boolean);
    /// <summary>Logpunkte in AFileName (aus dem Zwischenstand von Refresh).</summary>
    function Marks(const AFileName: string): TArray<TAtlasIdeLogpointMark>;
    /// <summary>Markierung des Logpunkts in AFileName, Zeile ALine; False ohne.</summary>
    function TryMark(const AFileName: string; ALine: Integer; out AMark: TAtlasIdeLogpointMark): Boolean;
    /// <summary>Eingabe des Logpunkts am Ort APlace („Unit1.pas:12“, wie in der Ausgabe), wenn er Werte
    /// aufzeichnet (#2552); False sonst. Bei gleichnamigen Dateien gilt der erste.</summary>
    function RecordedInput(const APlace: string; out AInput: TAtlasLogpointInput): Boolean;
  end;

implementation

uses
  Winapi.Windows,
  ToolsAPI.Editor,
  Atlas.Text.PathKeys,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointDialog,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointsTexts,
  Atlas.Plugin.Calls.Optional,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

{ TAtlasIdeLogpoints }

constructor TAtlasIdeLogpoints.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

function TAtlasIdeLogpoints.TargetLine(out AFileName: string; out ALine: Integer): Boolean;
var
  mView: IOTAEditView;
begin
  AFileName := '';
  ALine := -1;
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or (mView.Buffer = nil) or (mView.Buffer.FileName = '') then
  begin
    Exit(False);
  end;
  AFileName := mView.Buffer.FileName;
  // Rechtsklick in die Rinne gilt vor dem Cursor, solange er frisch ist und zur Datei passt.
  if not FDebug.Host.TakeGutterLine(AFileName, ALine) then
  begin
    ALine := mView.CursorPos.Line - 1;
  end;
  Result := ALine >= 0;
end;

function TAtlasIdeLogpoints.InputOf(const ABreakpoint: IOTABreakpoint): TAtlasLogpointInput;
begin
  Result := Default(TAtlasLogpointInput);
  if not IsLogpoint(ABreakpoint) then
  begin
    Exit;
  end;
  // Nicht über die Zeile: Dort kann nach dem Einfügen von Zeilen die Eingabe eines anderen Logpunkts stehen.
  if FInputs.TryGet(ABreakpoint.FileName, ABreakpoint.LogMessage, ABreakpoint.EvalExpression, Result) then
  begin
    Exit;
  end;
  Result.Text := FDebug.BreakpointLogic.Logpoint.TemplateOf(ABreakpoint.LogMessage, ABreakpoint.EvalExpression,
    TAtlasDebuggerSettings.Current.DebugLogpointPrefix);
  Result.Condition := ABreakpoint.Expression;
  Result.PassCount := ABreakpoint.PassCount;
end;

function TAtlasIdeLogpoints.Apply(const AFileName: string; ALine: Integer; const AExisting: IOTABreakpoint;
  const AInput: TAtlasLogpointInput): Boolean;
var
  mBreakpoint: IOTABreakpoint;
  mLogic: IAtlasLogpointLogic;
  mPlan: TAtlasLogpointPlan;
begin
  mBreakpoint := AExisting;
  if mBreakpoint = nil then
  begin
    mBreakpoint := TAtlasIdeBreakpoints.Add(AFileName, ALine, cGroup);
  end;
  if mBreakpoint = nil then
  begin
    Exit(False);
  end;
  mLogic := FDebug.BreakpointLogic.Logpoint;
  mPlan := mLogic.Build(mLogic.Parse(AInput.Text), TAtlasDebuggerSettings.Current.DebugLogpointPrefix,
    mLogic.PlaceOf(AFileName, ALine), AInput.Condition, AInput.PassCount);
  // Die bisherige Eingabe hängt an der alten Meldung.
  FInputs.Remove(AFileName, mBreakpoint.LogMessage, mBreakpoint.EvalExpression);
  mBreakpoint.GroupName := cGroup;
  mBreakpoint.DoBreak := False;
  mBreakpoint.LogMessage := mPlan.LogMessage;
  mBreakpoint.EvalExpression := mPlan.EvalExpression;
  mBreakpoint.LogResult := mPlan.EvalExpression <> '';
  mBreakpoint.Expression := mPlan.Condition;
  mBreakpoint.PassCount := mPlan.PassCount;
  mBreakpoint.Enabled := True;
  FInputs.Put(AFileName, ALine, AInput, mPlan);
  Result := True;
end;

procedure TAtlasIdeLogpoints.Remove(const AFileName: string; const ABreakpoint: IOTABreakpoint);
var
  mServices: IOTADebuggerServices;
begin
  if ABreakpoint = nil then
  begin
    Exit;
  end;
  FInputs.Remove(AFileName, ABreakpoint.LogMessage, ABreakpoint.EvalExpression);
  mServices := TAtlasIdeDebugger.Services;
  if mServices <> nil then
  begin
    mServices.RemoveBreakpoint(ABreakpoint);
  end;
end;

class function TAtlasIdeLogpoints.Own: TArray<IOTABreakpoint>;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
  mBreakpoint: IOTABreakpoint;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mBreakpoint := mServices.SourceBkpts[mIndex];
    if IsLogpoint(mBreakpoint) then
    begin
      Result := Result + [mBreakpoint];
    end;
  end;
end;

procedure TAtlasIdeLogpoints.Say(const AText: string);
begin
  TAtlasCalls.Send(FMessage, AText);
end;

procedure TAtlasIdeLogpoints.Changed;
var
  mEditors: INTACodeEditorServices;
begin
  Refresh(True);
  if Supports(BorlandIDEServices, INTACodeEditorServices, mEditors) then
  begin
    TAtlasIdeEditorRefresh.InvalidateTop(mEditors);
  end;
end;

procedure TAtlasIdeLogpoints.Start(const AMessage: TProc<string>);
begin
  FMessage := AMessage;
  if FInputs = nil then
  begin
    FInputs := FDebug.BreakpointLogic.Logpoint.NewInputs;
  end;
  if FMarks = nil then
  begin
    FMarks := TDictionary<string, TArray<TAtlasIdeLogpointMark>>.Create;
  end;
  Refresh(True);
end;

procedure TAtlasIdeLogpoints.Release;
begin
  FreeAndNil(FMarks);
  FInputs := nil;
  FMessage := nil;
  FRefreshedAt := 0;
end;

function TAtlasIdeLogpoints.Started: Boolean;
begin
  Result := FInputs <> nil;
end;

class function TAtlasIdeLogpoints.IsLogpoint(const ABreakpoint: IOTABreakpoint): Boolean;
begin
  Result := (ABreakpoint <> nil) and SameText(ABreakpoint.GroupName, cGroup);
end;

procedure TAtlasIdeLogpoints.SetAtCursor;
var
  mFileName: string;
  mLine: Integer;
  mExisting: IOTABreakpoint;
  mInput: TAtlasLogpointInput;
  mPlace: string;
begin
  if not Started then
  begin
    Exit;
  end;
  if not TargetLine(mFileName, mLine) then
  begin
    Say(TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.LogpointNoEditor));
    Exit;
  end;
  mExisting := TAtlasIdeBreakpoints.Find(mFileName, mLine);
  mInput := InputOf(mExisting);
  mPlace := FDebug.BreakpointLogic.Logpoint.PlaceOf(mFileName, mLine);
  case TAtlasLogpointDialog.Execute(FDebug, mPlace, IsLogpoint(mExisting),
    TAtlasDebuggerSettings.Current.DebugLogpointsRecordValues,
    mInput) of
    TAtlasLogpointChoice.SetLogpoint:
      if Apply(mFileName, mLine, mExisting, mInput) then
      begin
        Say(TAtlasLogpointsStrings.Fmt(TAtlasLogpointsTextId.LogpointSaidSet, [mPlace]));
      end
      else
      begin
        Say(TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.LogpointFailed));
      end;
    TAtlasLogpointChoice.Remove:
      begin
        Remove(mFileName, mExisting);
        Say(TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.LogpointSaidRemoved));
      end;
  else
    Exit;
  end;
  Changed;
end;

function TAtlasIdeLogpoints.RecordedInput(const APlace: string; out AInput: TAtlasLogpointInput): Boolean;
begin
  AInput := Default(TAtlasLogpointInput);
  Result := (FInputs <> nil) and FInputs.TryRecorded(APlace, AInput);
end;

procedure TAtlasIdeLogpoints.DisableAll;
var
  mBreakpoints: TArray<IOTABreakpoint>;
  mBreakpoint: IOTABreakpoint;
begin
  mBreakpoints := Own;
  for mBreakpoint in mBreakpoints do
  begin
    mBreakpoint.Enabled := False;
  end;
  Say(TAtlasLogpointsStrings.Fmt(TAtlasLogpointsTextId.LogpointSaidDisabled, [Length(mBreakpoints)]));
  Changed;
end;

procedure TAtlasIdeLogpoints.EnableAll;
var
  mBreakpoints: TArray<IOTABreakpoint>;
  mBreakpoint: IOTABreakpoint;
begin
  mBreakpoints := Own;
  for mBreakpoint in mBreakpoints do
  begin
    mBreakpoint.Enabled := True;
  end;
  Say(TAtlasLogpointsStrings.Fmt(TAtlasLogpointsTextId.LogpointSaidEnabled, [Length(mBreakpoints)]));
  Changed;
end;

procedure TAtlasIdeLogpoints.DeleteAll;
var
  mBreakpoints: TArray<IOTABreakpoint>;
  mBreakpoint: IOTABreakpoint;
  mServices: IOTADebuggerServices;
begin
  mServices := TAtlasIdeDebugger.Services;
  mBreakpoints := Own;
  if mServices <> nil then
  begin
    for mBreakpoint in mBreakpoints do
    begin
      mServices.RemoveBreakpoint(mBreakpoint);
    end;
  end;
  if FInputs <> nil then
  begin
    FInputs.Clear;
  end;
  Say(TAtlasLogpointsStrings.Fmt(TAtlasLogpointsTextId.LogpointSaidDeleted, [Length(mBreakpoints)]));
  Changed;
end;

procedure TAtlasIdeLogpoints.Refresh(AForce: Boolean);
var
  mBreakpoint: IOTABreakpoint;
  mSource: IOTASourceBreakpoint;
  mMark: TAtlasIdeLogpointMark;
  mKey: string;
  mList: TArray<TAtlasIdeLogpointMark>;
begin
  if (FMarks = nil) or (not AForce and (GetTickCount64 - FRefreshedAt < cRefreshMs)) then
  begin
    Exit;
  end;
  FRefreshedAt := GetTickCount64;
  FMarks.Clear;
  for mBreakpoint in Own do
  begin
    if not Supports(mBreakpoint, IOTASourceBreakpoint, mSource) then
    begin
      Continue;
    end;
    mMark := Default(TAtlasIdeLogpointMark);
    mMark.Line := mSource.LineNumber - 1;
    mMark.Enabled := mSource.Enabled;
    mMark.Input := InputOf(mSource);
    mKey := TPathKeys.KeyOf(mSource.FileName);
    mList := nil;
    FMarks.TryGetValue(mKey, mList);
    FMarks.AddOrSetValue(mKey, mList + [mMark]);
  end;
end;

function TAtlasIdeLogpoints.Marks(const AFileName: string): TArray<TAtlasIdeLogpointMark>;
begin
  Result := nil;
  if FMarks <> nil then
  begin
    FMarks.TryGetValue(TPathKeys.KeyOf(AFileName), Result);
  end;
end;

function TAtlasIdeLogpoints.TryMark(const AFileName: string; ALine: Integer;
  out AMark: TAtlasIdeLogpointMark): Boolean;
var
  mMark: TAtlasIdeLogpointMark;
begin
  AMark := Default(TAtlasIdeLogpointMark);
  for mMark in Marks(AFileName) do
  begin
    if mMark.Line = ALine then
    begin
      AMark := mMark;
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
