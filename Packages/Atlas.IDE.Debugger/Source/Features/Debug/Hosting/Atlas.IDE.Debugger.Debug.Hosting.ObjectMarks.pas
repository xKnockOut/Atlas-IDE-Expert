/// <summary>Objekte beim Debuggen markieren (#839) in der IDE: Befehl, Fenster „Markierte Objekte“ und Prüfung bei
/// jedem Halt.</summary>
/// <remarks>
/// Objekte beim Debuggen markieren (#839) in der IDE:
///   - Markieren: Befehl „Objekt markieren …“ (Kontextmenü des Editors im Halt, Fenster „Auswerten“) für den
///     Ausdruck an der Schreibmarke. Adresse über „Pointer(Ausdruck)“ ohne Nebenwirkungen, Klasse aus der VMT im
///     Speicher des Programms (keine Auswertung im Programm), Vorschlag aus Klasse und „Ausdruck.Name“ (Getter
///     erlaubt). Das Etikett fragt InputQuery ab.
///   - Anzeige: Caption liefert zu einem Ausdruck mit einem Wert, der wie ein Objekt aussieht, das Etikett; für
///     Werte im Editor (#508), den Debug-Hover und das Fenster „Auswerten“ (#784). Nur mit Markierungen; die Adresse
///     jedes Ausdrucks wertet Atlas einmal je Halt aus (cAddressTimeoutMs). Gefundene Objekte gelten als „zuletzt
///     gesehen“ unter diesem Ausdruck.
///   - Halt: Atlas liest an jeder markierten Adresse die Klasse aus der VMT; steht dort eine andere als beim
///     Markieren, gilt das Objekt als „vermutlich freigegeben“ und sein Etikett erscheint nirgends mehr.
///   - Ende der Sitzung (ProcessDestroyed): Markierungen und Fenster sind leer.
///   - Fenster „Markierte Objekte“ (TAtlasIdeDebugDockPanel): Etikett, Klasse, Adresse, zuletzt gesehen, Zustand;
///     Entfernen, Farbe wechseln, Etikett ändern.
/// Teil „DebugObjectMarks“ (debug.objectMarks); aus = nichts angemeldet, kein Menüpunkt, keine Etiketten. Nur im
/// Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ObjectMarks;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Hosting.StopView,
  Atlas.IDE.Debugger.Debug.Hosting.DockPanel,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectMarksFrame,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Laufender Teil zu TAtlasIdeDebugObjectMarks; es legt ihn beim Start an und gibt ihn frei.</summary>
  TAtlasIdeDebugObjectMarksView = class(TAtlasIdeDebugStopView)
  public const
    /// <summary>So lange wartet Atlas auf die Adresse eines Ausdrucks (verzögert unter LLDB).</summary>
    cAddressTimeoutMs = 300;
    /// <summary>Ab dem Halt bis zum Abgleich mit dem Speicher.</summary>
    cCheckDelayMs = 50;
  private
    FMarks: IAtlasObjectMarks;
    /// <summary>Adresse je Ausdruck im jetzigen Halt; 0 = kein Objekt.</summary>
    FAddresses: TDictionary<string, UInt64>;
    FPanel: TAtlasIdeDebugDockPanel;
    FMessage: TProc<string>;
    /// <summary>Legt Markierungen und Fenster an; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    constructor Create(ADebug: TAtlasDebugContext; const AMessage: TProc<string>);
    /// <summary>Adresse des Objekts zum Ausdruck AExpression, ohne Nebenwirkungen ausgewertet und je Ausdruck gemerkt;
    /// 0, wenn keine.</summary>
    function AddressOf(const AExpression: string): UInt64;
    /// <summary>Prüft im Halt, ob markierte Objekte noch leben, und zeigt Änderungen.</summary>
    procedure CheckMarks;
    /// <summary>Zeigt die Markierungen im Fenster.</summary>
    procedure Refresh;
    /// <summary>Verbindet die Ereignisse des Fensters AFrame mit den Markierungen.</summary>
    procedure WireFrame(AFrame: TAtlasDebugObjectMarksFrame);
    /// <summary>Lässt das Etikett der Markierung an AAddress ändern.</summary>
    procedure Rename(AAddress: UInt64);
    /// <summary>Inhalt des Fensters, wenn er schon angelegt ist; sonst nil.</summary>
    function Frame: TAtlasDebugObjectMarksFrame;
  protected
    procedure SessionStarted; override;
    procedure SessionStopped; override;
    procedure SessionResumed; override;
    procedure SessionEnded; override;
    procedure Advance; override;
  public
    destructor Destroy; override;
  end;

  TAtlasIdeDebugObjectMarks = class
  private
    FDebug: TAtlasDebugContext;
    FInstance: TAtlasIdeDebugObjectMarksView;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Teil starten; AMessage schreibt in die Meldungsansicht.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Beendet den Teil.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.objectMarks an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Etikett des Objekts unter AExpression mit dem Wert AValueText an AFileName, ALine (1-basiert); ''
    /// ohne Markierung. Merkt das Objekt als gesehen.</summary>
    function Caption(const AExpression, AValueText, AFileName: string; ALine: Integer): string;
    /// <summary>AValueText mit dem Etikett dahinter („(FNr: 4)  ‹Kunde A›“); ohne Etikett unverändert.</summary>
    function Decorate(const AExpression, AValueText, AFileName: string; ALine: Integer): string;
    /// <summary>Für Werte im Editor: Etikett vorn („‹Kunde A› (FNr: 4)“), weil lange Werte hinten gekürzt werden.
    /// </summary>
    function DecorateInline(const AExpression, AValueText, AFileName: string; ALine: Integer): string;
    /// <summary>Für das Fenster „Auswerten“: nur der Zusatz hinter dem Wert („  ‹Kunde A›“); '' ohne Etikett.
    /// </summary>
    function Suffix(const AExpression, AValueText, AFileName: string; ALine: Integer): string;
    /// <summary>Für den Debug-Hover: Wert mit Etikett.</summary>
    function DecorateHover(const AValue: TAtlasDebugValue; const AFileName: string;
      ALine: Integer): TAtlasDebugValue;
    /// <summary>AExpression markieren: Adresse und Klasse lesen, Etikett abfragen. False ohne Objekt.</summary>
    function MarkExpression(const AExpression, AFileName: string; ALine: Integer): Boolean;
    /// <summary>Befehl Atlas.DebugMarkObject: Ausdruck an der Schreibmarke markieren.</summary>
    procedure MarkAtCursor;
    /// <summary>Befehl Atlas.DebugObjectMarks: Fenster „Markierte Objekte“.</summary>
    procedure ShowWindow;
    /// <summary>Übernimmt das IDE-Thema in das Fenster.</summary>
    procedure ThemeChanged;
  end;

implementation

uses
  Vcl.Forms,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.Plugin.Hover.DebugValue,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Debugger.Debug.Hosting.Evaluator,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectMarksTexts,
  Atlas.IDE.Debugger.Debug.Hosting.IdeValues,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

/// <summary>Zeigergröße des Programms: 8 unter Win64, sonst 4.</summary>
function PointerSize(ADebug: TAtlasDebugContext): Integer;
begin
  Result := cAtlasObjectPointerSize32;
  if SameText(ADebug.Session.Launch.Target, 'Win64') then
  begin
    Result := cAtlasObjectPointerSize64;
  end;
end;

/// <summary>Klasse des Objekts an AAddress aus dem Speicher des angehaltenen Programms; '' wenn nicht lesbar.
/// </summary>
function ClassAt(ADebug: TAtlasDebugContext; AAddress: UInt64): string;
begin
  Result := ADebug.ValueLogic.ObjectMarks.ReadClassName(AAddress, PointerSize(ADebug),
    function(AAt: UInt64; ACount: Integer; out ABytes: TBytes): Boolean
    begin
      Result := TAtlasIdeDebugEvaluator.ReadMemory(AAt, ACount, ABytes);
    end);
end;

/// <summary>AExpression im angehaltenen Programm als eigene Auswertung der Sitzung (Zustandswechsel sind kein
/// Fortsetzen).</summary>
function EvaluateQuietly(ADebug: TAtlasDebugContext; const AExpression: string; AEvaluation: TAtlasVisualizerEvaluation;
  out AText: string): Boolean;
begin
  ADebug.Session.BeginInternal;
  try
    Result := TAtlasIdeDebugEvaluator.Evaluate(AExpression, AEvaluation,
      TAtlasIdeDebugObjectMarksView.cAddressTimeoutMs, AText);
  finally
    ADebug.Session.EndInternal;
  end;
end;

{ TAtlasIdeDebugObjectMarksView }

constructor TAtlasIdeDebugObjectMarksView.Create(ADebug: TAtlasDebugContext; const AMessage: TProc<string>);
begin
  inherited Create(ADebug);
  FMessage := AMessage;
  FMarks := FDebug.ValueLogic.ObjectMarks.NewMarks();
  FAddresses := TDictionary<string, UInt64>.Create;
  FPanel := TAtlasIdeDebugDockPanel.Create('AtlasDebugObjectMarks', TAtlasDebugObjectMarksFrame,
    function: string
    begin
      Result := TAtlasObjectMarksStrings.Text(TAtlasObjectMarksTextId.ObjectMarksCaption);
    end);
  CreateTimer(cCheckDelayMs);
end;

destructor TAtlasIdeDebugObjectMarksView.Destroy;
begin
  FreeAndNil(FPanel);
  FreeAndNil(FAddresses);
  FMarks := nil;
  FMessage := nil;
  inherited Destroy;
end;

function TAtlasIdeDebugObjectMarksView.Frame: TAtlasDebugObjectMarksFrame;
begin
  Result := nil;
  if (FPanel <> nil) and (FPanel.ExistingFrame is TAtlasDebugObjectMarksFrame) then
  begin
    Result := TAtlasDebugObjectMarksFrame(FPanel.ExistingFrame);
  end;
end;

procedure TAtlasIdeDebugObjectMarksView.Refresh;
var
  mFrame: TAtlasDebugObjectMarksFrame;
begin
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.SetMarks(FMarks.Items);
  end;
end;

procedure TAtlasIdeDebugObjectMarksView.SessionStarted;
begin
  FMarks.Clear;
  FAddresses.Clear;
  Refresh;
end;

procedure TAtlasIdeDebugObjectMarksView.SessionStopped;
begin
  FAddresses.Clear;
  if FMarks.Count > 0 then
  begin
    // Kurz nach dem Halt: Der Debugger hat den Prozess dann sicher angehalten.
    FTimer.Enabled := True;
  end;
end;

procedure TAtlasIdeDebugObjectMarksView.SessionResumed;
begin
  FTimer.Enabled := False;
  FAddresses.Clear;
end;

procedure TAtlasIdeDebugObjectMarksView.SessionEnded;
begin
  FTimer.Enabled := False;
  FMarks.Clear;
  FAddresses.Clear;
  Refresh;
end;

procedure TAtlasIdeDebugObjectMarksView.Advance;
begin
  FTimer.Enabled := False;
  CheckMarks;
end;

procedure TAtlasIdeDebugObjectMarksView.CheckMarks;
var
  mMark: TAtlasObjectMark;
  mChanged: Boolean;
begin
  if TAtlasIdeDebugValues.StoppedThread = nil then
  begin
    Exit;
  end;
  mChanged := False;
  for mMark in FMarks.Items do
  begin
    if not mMark.Freed and FMarks.Check(mMark.Address, ClassAt(FDebug, mMark.Address)) then
    begin
      mChanged := True;
    end;
  end;
  if mChanged then
  begin
    Refresh;
  end;
end;

function TAtlasIdeDebugObjectMarksView.AddressOf(const AExpression: string): UInt64;
var
  mKey, mText: string;
begin
  mKey := LowerCase(Trim(AExpression));
  if FAddresses.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := 0;
  if EvaluateQuietly(FDebug, Format(cAtlasObjectAddressExpression, [Trim(AExpression)]),
    TAtlasVisualizerEvaluation.Fields, mText) and not FDebug.BreakpointLogic.InstanceBreakpoint.TryParseAddress(mText,
      Result) then
  begin
    Result := 0;
  end;
  FAddresses.AddOrSetValue(mKey, Result);
end;

{ TAtlasIdeDebugObjectMarks }

constructor TAtlasIdeDebugObjectMarks.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

function TAtlasIdeDebugObjectMarks.Caption(const AExpression, AValueText, AFileName: string;
  ALine: Integer): string;
var
  mAddress: UInt64;
begin
  Result := '';
  if (FInstance = nil) or (FInstance.FMarks.Count = 0) or
    not FDebug.ValueLogic.ObjectMarks.LooksLikeObject(AValueText) or (TAtlasIdeDebugValues.StoppedThread = nil) then
  begin
    Exit;
  end;
  mAddress := FInstance.AddressOf(AExpression);
  Result := FInstance.FMarks.CaptionOf(mAddress);
  if (Result <> '') and FInstance.FMarks.Seen(mAddress, AExpression,
    FDebug.ValueLogic.ObjectMarks.PlaceText(AFileName, ALine)) then
  begin
    FInstance.Refresh;
  end;
end;

function TAtlasIdeDebugObjectMarks.Decorate(const AExpression, AValueText, AFileName: string;
  ALine: Integer): string;
begin
  Result := FDebug.ValueLogic.ObjectMarks.Decorate(AValueText, Caption(AExpression, AValueText, AFileName, ALine),
    TAtlasObjectMarksStrings.Text(TAtlasObjectMarksTextId.ObjectMarksValueFormat));
end;

function TAtlasIdeDebugObjectMarks.DecorateInline(const AExpression, AValueText, AFileName: string;
  ALine: Integer): string;
begin
  Result := FDebug.ValueLogic.ObjectMarks.Decorate(AValueText, Caption(AExpression, AValueText, AFileName, ALine),
    TAtlasObjectMarksStrings.Text(TAtlasObjectMarksTextId.ObjectMarksInlineFormat));
end;

function TAtlasIdeDebugObjectMarks.Suffix(const AExpression, AValueText, AFileName: string;
  ALine: Integer): string;
begin
  Result := FDebug.ValueLogic.ObjectMarks.Decorate('', Caption(AExpression, AValueText, AFileName, ALine),
    TAtlasObjectMarksStrings.Text(TAtlasObjectMarksTextId.ObjectMarksValueFormat));
end;

function TAtlasIdeDebugObjectMarks.DecorateHover(const AValue: TAtlasDebugValue; const AFileName: string;
  ALine: Integer): TAtlasDebugValue;
begin
  Result := AValue;
  if AValue.State = TAtlasDebugValueState.Value then
  begin
    Result.Text := Decorate(AValue.Expression, AValue.Text, AFileName, ALine);
  end;
end;

function TAtlasIdeDebugObjectMarks.MarkExpression(const AExpression, AFileName: string; ALine: Integer): Boolean;
var
  mAddress: UInt64;
  mText, mTypeName, mName, mCaption: string;
begin
  Result := False;
  if (FInstance = nil) or (Trim(AExpression) = '') or (TAtlasIdeDebugValues.StoppedThread = nil) then
  begin
    Exit;
  end;
  mAddress := 0;
  if not EvaluateQuietly(FDebug, Format(cAtlasObjectAddressExpression, [Trim(AExpression)]),
    TAtlasVisualizerEvaluation.Fields, mText) or not FDebug.BreakpointLogic.InstanceBreakpoint.TryParseAddress(mText,
      mAddress) then
  begin
    FInstance.FMessage(TAtlasObjectMarksStrings.Fmt(TAtlasObjectMarksTextId.MarkObjectNoObject, [AExpression]));
    Exit;
  end;
  mTypeName := ClassAt(FDebug, mAddress);
  mName := '';
  // Namensfeld nur als Vorschlag: Getter erlaubt, Aufrufe nicht.
  if (mTypeName <> '') and not EvaluateQuietly(FDebug, Trim(AExpression) + '.Name',
    TAtlasVisualizerEvaluation.Properties,
    mName) then
  begin
    mName := '';
  end;
  mCaption := FInstance.FMarks.CaptionOf(mAddress);
  if mCaption = '' then
  begin
    mCaption := FDebug.ValueLogic.ObjectMarks.Suggest(mTypeName, mName);
  end;
  if not InputQuery(TAtlasObjectMarksStrings.Text(TAtlasObjectMarksTextId.MarkObjectTitle),
    TAtlasObjectMarksStrings.Fmt(TAtlasObjectMarksTextId.MarkObjectPrompt, [AExpression]), mCaption) then
  begin
    Exit;
  end;
  Result := FInstance.FMarks.Mark(mAddress, mCaption, mTypeName, AExpression,
    FDebug.ValueLogic.ObjectMarks.PlaceText(AFileName, ALine));
  if Result then
  begin
    FInstance.FTimer.Enabled := False;
    FInstance.Refresh;
    // Werte im Editor und Fenster zeigen das Etikett beim nächsten Halt; der Hover sofort.
    FInstance.FMessage(TAtlasObjectMarksStrings.Fmt(TAtlasObjectMarksTextId.MarkObjectDone,
      [mCaption, FDebug.BreakpointLogic.InstanceBreakpoint.AddressText(mAddress)]));
  end;
end;

procedure TAtlasIdeDebugObjectMarks.MarkAtCursor;
var
  mView: IOTAEditView;
  mLine, mExpression: string;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.ActiveView;
  mExpression := '';
  if (mView <> nil) and (mView.Buffer <> nil) then
  begin
    mLine := TAtlasEditorBuffer.LineText(mView, mView.CursorPos.Line);
    // CursorPos.Col ist 1-basiert und steht hinter dem Zeichen; Tabs zählen hier wie ein Zeichen.
    mExpression := TAtlasDebugExpression.AtCharacter(mLine, mView.CursorPos.Col - 1);
    if mExpression = '' then
    begin
      mExpression := TAtlasDebugExpression.AtCharacter(mLine, mView.CursorPos.Col - 2);
    end;
  end;
  if mExpression = '' then
  begin
    FInstance.FMessage(TAtlasObjectMarksStrings.Text(TAtlasObjectMarksTextId.MarkObjectNoExpression));
    Exit;
  end;
  MarkExpression(mExpression, mView.Buffer.FileName, mView.CursorPos.Line);
end;

{ TAtlasIdeDebugObjectMarksView }

procedure TAtlasIdeDebugObjectMarksView.Rename(AAddress: UInt64);
var
  mMark: TAtlasObjectMark;
  mCaption: string;
begin
  if not FMarks.Find(AAddress, mMark) then
  begin
    Exit;
  end;
  mCaption := mMark.Caption;
  if InputQuery(TAtlasObjectMarksStrings.Text(TAtlasObjectMarksTextId.MarkObjectTitle),
    TAtlasObjectMarksStrings.Fmt(TAtlasObjectMarksTextId.MarkObjectPrompt, [mMark.LastExpression]), mCaption) and
    FMarks.Mark(AAddress, mCaption, mMark.TypeName, mMark.LastExpression, mMark.LastPlace) then
  begin
    Refresh;
  end;
end;

procedure TAtlasIdeDebugObjectMarksView.WireFrame(AFrame: TAtlasDebugObjectMarksFrame);
begin
  AFrame.Debug := FDebug;
  AFrame.OnRemove :=
    procedure(AAddress: UInt64)
    begin
      if FMarks.Remove(AAddress) then
      begin
        Refresh;
      end;
    end;
  AFrame.OnColor :=
    procedure(AAddress: UInt64)
    var
      mMark: TAtlasObjectMark;
    begin
      if FMarks.Find(AAddress, mMark) and FMarks.SetColor(AAddress, mMark.Color + 1) then
      begin
        Refresh;
      end;
    end;
  AFrame.OnRename :=
    procedure(AAddress: UInt64)
    begin
      Rename(AAddress);
    end;
  AFrame.SetMarks(FMarks.Items);
end;

{ TAtlasIdeDebugObjectMarks }

procedure TAtlasIdeDebugObjectMarks.Start(const AMessage: TProc<string>);
begin
  if FInstance <> nil then
  begin
    Exit;
  end;
  FInstance := TAtlasIdeDebugObjectMarksView.Create(FDebug, AMessage);
  FInstance.FPanel.OnFrame :=
    procedure(AFrame: TCustomFrame)
    begin
      if (FInstance <> nil) and (AFrame is TAtlasDebugObjectMarksFrame) then
      begin
        FInstance.WireFrame(TAtlasDebugObjectMarksFrame(AFrame));
      end;
    end;
  // Früh anmelden, damit der Desktop das Fenster speichert und wiederherstellt (#879).
  FInstance.FPanel.Prepare;
  FInstance.Listen;
  FDebug.Session.Start;
end;

procedure TAtlasIdeDebugObjectMarks.Release;
begin
  FreeAndNil(FInstance);
end;

function TAtlasIdeDebugObjectMarks.Started: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeDebugObjectMarks.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.Enabled and TAtlasDebuggerSettings.Current.DebugObjectMarks;
end;

procedure TAtlasIdeDebugObjectMarks.ShowWindow;
begin
  if FInstance <> nil then
  begin
    FInstance.FPanel.Show;
    FInstance.Refresh;
  end;
end;

procedure TAtlasIdeDebugObjectMarks.ThemeChanged;
begin
  if FInstance <> nil then
  begin
    FInstance.FPanel.ApplyTheme;
  end;
end;

end.
