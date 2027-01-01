/// <summary>Vervollständigung in den Debugger-Dialogen der IDE: Eingabefeld verfolgen, Server fragen und Liste
/// zeigen.</summary>
/// <remarks>
/// Vervollständigung in den Debugger-Dialogen (#538) in der IDE:
///   - Ein Zeitgeber (100 ms) sieht nach dem Eingabefeld mit dem Fokus. Gehört
///     es zu einem VCL-Formular, das TAtlasDebugDialogs als „Auswerten/Ändern“,
///     Überwachung oder Haltepunkt erkennt, und ist es das Feld für Ausdruck,
///     Bedingung oder Log-Ausdruck (Beschriftung über FocusControl, sonst das
///     nächste Label links bzw. darüber), folgt Atlas ihm. Klasse, Titel und
///     Beschriftungen eines erkannten Dialogs stehen einmal im Diagnoselog,
///     damit sich die Erkennung für neue Delphi-Versionen nachziehen lässt.
///   - Getippt wird wie im Editor: Ein Buchstabe am Wortanfang oder „.“ öffnet
///     das Atlas-Popup (#410) über IAtlasExpressionCompletion (Vertrag in
///     Base, #2935; ohne Anbieter keine Liste), Weitertippen filtert,
///     Strg+Leer öffnet von Hand. Pfeiltasten, Bild auf/ab, Enter, Tab
///     und Esc gehören dem Popup, solange es offen ist (TAtlasKeyHook, auch in
///     modalen Dialogen). Übernehmen ersetzt das Wort an der Schreibmarke über
///     EM_SETSEL/EM_REPLACESEL (Strg+Z im Feld nimmt es zurück).
///   - Gültigkeitsbereich: im Haltepunktdialog Datei und Zeilennummer aus
///     dessen Feldern, bei angehaltenem Programm der Ausführungspunkt, sonst die
///     Cursorzeile im Editor. Die Datei wird im Hauptthread abgeglichen
///     (Editorpuffer, sonst von der Platte); die Anfrage
///     atlas/expressionCompletion läuft im Hintergrund. Ohne laufenden Server
///     bleibt die Liste leer; Atlas startet keinen.
///   - Verlauf: Ausdrücke, die ausgewertet wurden (das Feld ist danach ganz
///     markiert) oder mit denen das Feld verlassen wurde, kommen in
///     %LOCALAPPDATA%\Atlas\debug-expressions.json, 20 je Projekt. Pfeil nach
///     unten im leeren Feld zeigt sie; Übernehmen ersetzt das ganze Feld.
///   - Fenster „Auswerten“ (#784): Sein Eingabefeld meldet OwnField; es gilt
///     als Ausdrucksfeld von „Auswerten/Ändern“. Verlauf (50 je Projekt) und
///     Pfeil nach unten im leeren Feld übernimmt dort das Fenster selbst.
/// Ohne debug.completionInDialogs läuft kein Zeitgeber und kein Hook. Nur im
/// Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.DialogCompletion;

interface

uses
  System.SysUtils,
  System.Classes,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Foundation.ExpressionCompletion,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Laufende Sitzung oder nil; startet keinen Server.</summary>
  TAtlasDialogSessionFunc = TAtlasSessionFunc;

  TAtlasIdeDebugDialogCompletion = class;

  /// <summary>Laufender Teil zu TAtlasIdeDebugDialogCompletion; es legt ihn beim Start an und gibt ihn frei.</summary>
  TAtlasIdeDebugDialogCompletionWorker = class
  private
    FOwner: TAtlasIdeDebugDialogCompletion;
  public const
    cTickMs = 100;
  private type
    TKeys = class(TAtlasKeyClient)
    private
      FOwner: TAtlasIdeDebugDialogCompletion;
    protected
      function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
      procedure HandleKey(AKey: Word; AShift: TShiftState); override;
    public
      /// <summary>Empfänger der Tasten von AOwner mit der Priorität APriority.</summary>
      constructor Create(AOwner: TAtlasIdeDebugDialogCompletion; APriority: Integer);
    end;
  private
    FSession: TAtlasDialogSessionFunc;
    FLog: TProc<string>;
    FHistoryCaption: string;
    FTimer: TTimer;
    FKeys: TKeys;
    FHistory: IAtlasExpressionStore;
    // Verfolgtes Feld.
    FEdit: HWND;
    FForm: TCustomForm;
    FDialog: TAtlasDebugDialog;
    FText: string;
    FCaret: Integer;
    FAllSelected: Boolean;
    FWordStart: Integer;
    FHistoryMode: Boolean;
    // Feld des Atlas-Fensters „Auswerten“: ohne eigenen Verlauf.
    FOwnField: Boolean;
    FLogged: TStringList;
    /// <summary>Fenster mit Fokus, das kein Eingabefeld ist (Editor, Willkommensseite); solange es den Fokus hält,
    /// überspringt Tick die Arbeit. 0 = keins.</summary>
    FIdleFocus: HWND;
    /// <summary>Legt die Vervollständigung mit Sitzungsquelle ASession, Protokoll ALog und Beschriftung des Verlaufs
    /// an.</summary>
    constructor Create(AOwner: TAtlasIdeDebugDialogCompletion; const ASession: TAtlasDialogSessionFunc;
      const ALog: TProc<string>;
      const AHistoryCaption: string);
    /// <summary>Zeitgeber: sieht nach dem Eingabefeld mit dem Fokus; ohne Feld nur, wenn der Fokus gewechselt
    /// hat.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Verfolgt den Fokus und fragt bei Bedarf automatisch nach Vorschlägen.</summary>
    procedure Step;
    /// <summary>Text oder Schreibmarke des Felds geändert: Popup öffnen, filtern oder schließen.</summary>
    procedure Follow(const AText: string; ACaret: Integer);
    /// <summary>Beginnt das Verfolgen des Felds AFocus, wenn es zu einem erkannten Debugger-Dialog gehört.</summary>
    procedure Track(AFocus: HWND);
    /// <summary>Beendet das Verfolgen, schließt die Liste und merkt den Ausdruck im Verlauf.</summary>
    procedure Untrack;
    /// <summary>Merkt AExpression im Verlauf, außer in eigenen Feldern.</summary>
    procedure Remember(const AExpression: string);
    /// <summary>Anfrage an die Liste für das verfolgte Feld ab FWordStart; der Verlauf ist der von AProject.</summary>
    function Request(const AProject: string): TAtlasExpressionRequest;
    /// <summary>Fragt nach Vorschlägen; AHistory zeigt den Verlauf, AAutomatic bei Eingabe statt auf
    /// Tastendruck.</summary>
    procedure Query(AHistory, AAutomatic: Boolean);
    /// <summary>AInsert an der Schreibmarke einsetzen (Wort ersetzen).</summary>
    procedure Commit(const AInsert: string);
    /// <summary>Will die Vervollständigung die Taste AKey mit AShift selbst behandeln?</summary>
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean;
    /// <summary>Behandelt AKey: Strg+Leertaste fragt, Pfeile bewegen die Liste, Pfeil runter zeigt den
    /// Verlauf.</summary>
    procedure HandleKey(AKey: Word);
    /// <summary>Schreibt AText ins Protokoll.</summary>
    procedure LogLine(const AText: string);
    /// <summary>Schreibt Klasse, Titel und Beschriftungen von AForm einmal ins Protokoll.</summary>
    procedure LogDialog(AForm: TCustomForm);
  public
    destructor Destroy; override;
  end;

  TAtlasIdeDebugDialogCompletion = class
  private
    FDebug: TAtlasDebugContext;
    FOwnField: TFunc<TWinControl, Boolean>;
    FInstance: TAtlasIdeDebugDialogCompletionWorker;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>ALog: Zeile fürs Diagnoselog; AHistoryCaption beschriftet die Verlaufseinträge.</summary>
    procedure Start(const ASession: TAtlasDialogSessionFunc; const ALog: TProc<string>;
      const AHistoryCaption: string);
    /// <summary>Gibt die Instanz frei.</summary>
    procedure Release;
    /// <summary>Ist die Vervollständigung gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.completionInDialogs an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Wendet die Einstellungen an; ausgeschaltet endet das Verfolgen.</summary>
    procedure ApplySettings;
    /// <summary>True für das Eingabefeld des Fensters „Auswerten“ (#784); setzt TAtlasIdeDebugEvaluate.</summary>
    property OwnField: TFunc<TWinControl, Boolean> read FOwnField write FOwnField;
  end;

implementation

uses
  System.Math,
  Winapi.Messages,
  Vcl.StdCtrls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Values,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

const
  /// <summary>Verlauf der Ausdrücke in den Dialogen (#538) unter %LOCALAPPDATA%\Atlas.</summary>
  cHistoryFileName = 'debug-expressions.json';
  /// <summary>Name der Datei im Protokoll.</summary>
  cHistoryWhat = 'Verlauf der Debug-Ausdrücke';

type
  // FocusControl ist in TCustomLabel geschützt.
  TLabelAccess = class(TCustomLabel);

function NavigationOf(AKey: Word; out ANavigation: TAtlasExpressionKey): Boolean;
begin
  Result := True;
  case AKey of
    VK_UP: ANavigation := TAtlasExpressionKey.Up;
    VK_DOWN: ANavigation := TAtlasExpressionKey.Down;
    VK_PRIOR: ANavigation := TAtlasExpressionKey.PageUp;
    VK_NEXT: ANavigation := TAtlasExpressionKey.PageDown;
    VK_RETURN, VK_TAB: ANavigation := TAtlasExpressionKey.Accept;
    VK_ESCAPE: ANavigation := TAtlasExpressionKey.Cancel;
  else
    Result := False;
  end;
end;

function WindowText(AWindow: HWND): string;
var
  mCount: Integer;
begin
  Result := '';
  mCount := SendMessage(AWindow, WM_GETTEXTLENGTH, 0, 0);
  if mCount <= 0 then
  begin
    Exit;
  end;
  SetLength(Result, mCount + 1);
  mCount := SendMessage(AWindow, WM_GETTEXT, mCount + 1, LPARAM(PChar(Result)));
  SetLength(Result, Max(mCount, 0));
end;

procedure Selection(AWindow: HWND; out AStart, AStop: Integer);
var
  mStart, mStop: DWORD;
begin
  mStart := 0;
  mStop := 0;
  SendMessage(AWindow, EM_GETSEL, WPARAM(@mStart), LPARAM(@mStop));
  AStart := Integer(mStart);
  AStop := Integer(mStop);
end;

function EditControl(AFocus: HWND): TWinControl;
begin
  // Ein Kombinationsfeld hat das Eingabefeld als eigenes Fenster ohne VCL-Objekt.
  Result := FindControl(AFocus);
  if Result = nil then
  begin
    Result := FindControl(GetParent(AFocus));
  end;
  if (Result <> nil) and not ((Result is TCustomEdit) or (Result is TCustomComboBox)) then
  begin
    Result := nil;
  end;
end;

/// <summary>Label mit FocusControl = AControl; False ohne.</summary>
function FocusLabel(AForm: TCustomForm; AControl: TWinControl; out ACaption: string): Boolean;
var
  mIndex: Integer;
  mComponent: TComponent;
begin
  Result := False;
  ACaption := '';
  mIndex := 0;
  while not Result and (mIndex < AForm.ComponentCount) do
  begin
    mComponent := AForm.Components[mIndex];
    if (mComponent is TCustomLabel) and (TLabelAccess(mComponent).FocusControl = AControl) then
    begin
      ACaption := TLabelAccess(mComponent).Caption;
      Result := True;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Nächstes sichtbares Label im selben Container wie AControl; '' ohne.</summary>
function NearestLabel(ADebug: TAtlasDebugContext; AControl: TWinControl): string;
var
  mIndex, mCount: Integer;
  mControl: TControl;
  mLabels: TArray<TAtlasDialogLabel>;
begin
  Result := '';
  if AControl.Parent = nil then
  begin
    Exit;
  end;
  SetLength(mLabels, AControl.Parent.ControlCount);
  mCount := 0;
  for mIndex := 0 to AControl.Parent.ControlCount - 1 do
  begin
    mControl := AControl.Parent.Controls[mIndex];
    if (mControl is TCustomLabel) and mControl.Visible then
    begin
      mLabels[mCount] := TAtlasDialogLabel.Create(TLabelAccess(mControl).Caption, mControl.BoundsRect);
      Inc(mCount);
    end;
  end;
  SetLength(mLabels, mCount);
  Result := ADebug.ValueLogic.Dialogs.NearestLabel(mLabels, AControl.BoundsRect);
end;

/// <summary>Beschriftung von AControl: Label mit FocusControl, sonst das nächste links bzw. darüber.</summary>
function LabelOf(ADebug: TAtlasDebugContext; AForm: TCustomForm; AControl: TWinControl): string;
begin
  if not FocusLabel(AForm, AControl, Result) then
  begin
    Result := NearestLabel(ADebug, AControl);
  end;
end;

/// <summary>Datei und Zeile aus den Feldern des Haltepunktdialogs AForm.</summary>
function BreakpointScope(ADebug: TAtlasDebugContext; AForm: TCustomForm; ADialog: TAtlasDebugDialog;
  out AFileName: string;
  out ALine: Integer): Boolean;
var
  mIndex: Integer;
  mComponent: TComponent;
  mControl: TWinControl;
  mFileText, mLineText: string;
begin
  mFileText := '';
  mLineText := '';
  for mIndex := 0 to AForm.ComponentCount - 1 do
  begin
    mComponent := AForm.Components[mIndex];
    if ((mComponent is TCustomEdit) or (mComponent is TCustomComboBox)) and
      TWinControl(mComponent).HandleAllocated then
    begin
      mControl := TWinControl(mComponent);
      case ADebug.ValueLogic.Dialogs.FieldOf(ADialog, LabelOf(ADebug, AForm, mControl)) of
        TAtlasDebugField.FileName: mFileText := Trim(WindowText(mControl.Handle));
        TAtlasDebugField.LineNumber: mLineText := WindowText(mControl.Handle);
      end;
    end;
  end;
  ALine := ADebug.ValueLogic.Dialogs.ScopeLine(mLineText);
  AFileName := '';
  if mFileText <> '' then
  begin
    AFileName := ADebug.Sources.Resolve(mFileText);
  end;
  Result := (AFileName <> '') and (ALine >= 0);
end;

/// <summary>Ausführungspunkt des angehaltenen Programms; False ohne Halt mit Quelltext.</summary>
function StopScope(ADebug: TAtlasDebugContext; out AFileName: string; out ALine: Integer): Boolean;
var
  mFrames: TAtlasDebugFrames;
begin
  AFileName := '';
  ALine := -1;
  Result := (TAtlasIdeDebugSession.StoppedThread <> nil) and
    (TAtlasIdeDebugSession.ReadStack(TAtlasIdeDebugSession.StoppedThread, 1, mFrames) = TAtlasDebugStackRead.Ready)
    and (Length(mFrames) > 0) and mFrames[0].HasSource;
  if Result then
  begin
    ADebug.Sources.MarkFrames(mFrames);
    AFileName := mFrames[0].FileName;
    ALine := mFrames[0].Line - 1;
  end;
end;

/// <summary>Cursorzeile im Editor; False ohne Editor.</summary>
function EditorScope(out AFileName: string; out ALine: Integer): Boolean;
var
  mView: IOTAEditView;
begin
  AFileName := '';
  ALine := -1;
  mView := TAtlasEditorBuffer.ActiveView;
  Result := (mView <> nil) and (mView.Buffer <> nil);
  if Result then
  begin
    AFileName := mView.Buffer.FileName;
    ALine := mView.CursorPos.Line - 1;
  end;
end;

/// <summary>Gültigkeitsbereich: Haltepunktdialog, sonst Ausführungspunkt, sonst die Cursorzeile im Editor.</summary>
function Scope(ADebug: TAtlasDebugContext; AForm: TCustomForm; ADialog: TAtlasDebugDialog; out AFileName: string;
  out ALine: Integer): Boolean;
begin
  Result := ((ADialog = TAtlasDebugDialog.Breakpoint) and BreakpointScope(ADebug, AForm, ADialog, AFileName, ALine)) or
    StopScope(ADebug, AFileName, ALine) or EditorScope(AFileName, ALine);
end;

/// <summary>AContext für den Server ergänzen (Datei, Zeile, Auslöser) und die Datei im Hauptthread abgleichen;
/// False ohne Gültigkeitsbereich oder Quelltext.</summary>
function ServerContext(ADebug: TAtlasDebugContext; ASession: TLspSession; AForm: TCustomForm;
  ADialog: TAtlasDebugDialog;
  var AContext: TAtlasContext): Boolean;
var
  mFileName, mSource: string;
  mLine: Integer;
begin
  Result := Scope(ADebug, AForm, ADialog, mFileName, mLine) and TAtlasIdeFiles.SourceText(mFileName, mSource);
  if not Result then
  begin
    Exit;
  end;
  // Im Hauptthread abgleichen: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  ASession.Sync(mFileName, mSource);
  AContext.FileName := mFileName;
  AContext.Line := mLine;
  // Nach "." Mitgliederliste (#497).
  if ADebug.ValueLogic.Dialogs.MemberTrigger(AContext.Text, AContext.Character, AContext.Prefix) then
  begin
    AContext.Trigger := '.';
  end;
end;

/// <summary>Liste aus der Registry; nil ohne Anbieter. Bei jedem Aufruf neu gefragt (Modulregel 3).</summary>
function List(ADebug: TAtlasDebugContext): IAtlasExpressionCompletion;
begin
  Result := ADebug.Host.ExpressionCompletion();
end;

/// <summary>Offene Liste schließen, falls es eine gibt.</summary>
procedure CloseList(ADebug: TAtlasDebugContext);
var
  mList: IAtlasExpressionCompletion;
begin
  mList := List(ADebug);
  if mList <> nil then
  begin
    mList.Close;
  end;
end;

/// <summary>Bildschirmstelle für das Popup: linke Kante des Worts ab AWordStart in AEdit (Text AText).</summary>
function Anchor(AEdit: HWND; AWordStart: Integer; const AText: string): TRect;
var
  mCaret, mOrigin: TPoint;
  mWindow: TRect;
  mPosition: LRESULT;
begin
  GetWindowRect(AEdit, mWindow);
  Result := mWindow;
  // Linke Kante des Worts: EM_POSFROMCHAR gilt nur für vorhandene Zeichen, am Ende die Schreibmarke.
  mPosition := -1;
  if (AWordStart >= 0) and (AWordStart < Length(AText)) then
  begin
    mPosition := SendMessage(AEdit, EM_POSFROMCHAR, WPARAM(AWordStart), 0);
  end;
  if mPosition <> -1 then
  begin
    mCaret := Point(SmallInt(LoWord(DWORD(mPosition))), SmallInt(HiWord(DWORD(mPosition))));
  end
  else if not GetCaretPos(mCaret) then
  begin
    mCaret := Point(0, 0);
  end;
  mOrigin := Point(0, 0);
  ClientToScreen(AEdit, mOrigin);
  Result.Left := mOrigin.X + mCaret.X;
  Result.Right := Result.Left + 1;
end;

{ TAtlasIdeDebugDialogCompletionWorker.TKeys }

constructor TAtlasIdeDebugDialogCompletionWorker.TKeys.Create(AOwner: TAtlasIdeDebugDialogCompletion;
  APriority: Integer);
begin
  inherited Create(APriority);
  FOwner := AOwner;
end;

function TAtlasIdeDebugDialogCompletionWorker.TKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := (FOwner.FInstance <> nil) and
    FOwner.FInstance.WantsKey(AKey, AShift);
end;

procedure TAtlasIdeDebugDialogCompletionWorker.TKeys.HandleKey(AKey: Word; AShift: TShiftState);
begin
  try
    if FOwner.FInstance <> nil then
    begin
      FOwner.FInstance.HandleKey(AKey);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

{ TAtlasIdeDebugDialogCompletionWorker }

constructor TAtlasIdeDebugDialogCompletionWorker.Create(AOwner: TAtlasIdeDebugDialogCompletion;
  const ASession: TAtlasDialogSessionFunc;
  const ALog: TProc<string>; const AHistoryCaption: string);
begin
  FOwner := AOwner;
  inherited Create;
  FSession := ASession;
  FLog := ALog;
  FHistoryCaption := AHistoryCaption;
  FHistory := FOwner.FDebug.ValueLogic.Dialogs.NewStore(cHistoryFileName, cHistoryWhat, cAtlasExpressionHistoryLimit);
  FLogged := TStringList.Create;
  FLogged.Sorted := True;
  FLogged.Duplicates := dupIgnore;
  FKeys := TKeys.Create(FOwner, 0);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
  TAtlasKeyHook.Add(FKeys);
end;

destructor TAtlasIdeDebugDialogCompletionWorker.Destroy;
begin
  // Erst abmelden, dann freigeben: Hook und Zeitgeber riefen sonst in freigegebene Objekte.
  TAtlasKeyHook.Remove(FKeys);
  FTimer.Free;
  // Danach ruft die Liste nicht mehr in dieses Objekt.
  CloseList(FOwner.FDebug);
  FKeys.Free;
  FLogged.Free;
  FHistory := nil;
  inherited;
end;

procedure TAtlasIdeDebugDialogCompletionWorker.Tick(Sender: TObject);
var
  mFocus: HWND;
begin
  // Ruht ohne Arbeit: Die Debugger-Dialoge sind auch ohne Debug-Sitzung offen (Haltepunkt, Auswerten), ein
  // Ereignis für den Fokuswechsel gibt die IDE nicht. Hält aber dasselbe Fenster den Fokus, das schon beim letzten
  // Takt kein Eingabefeld war, ändert Step nichts; vorher lief Step so 10-mal je Sekunde auch auf der
  // Willkommensseite. GetFocus und FindControl werfen nicht.
  mFocus := GetFocus;
  if (FEdit = 0) and (mFocus = FIdleFocus) then
  begin
    Exit;
  end;
  FIdleFocus := 0;
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      Step;
    end);
  if (FEdit = 0) and (EditControl(mFocus) = nil) then
  begin
    FIdleFocus := mFocus;
  end;
end;

procedure TAtlasIdeDebugDialogCompletionWorker.Step;
var
  mFocus: HWND;
  mText: string;
  mStart, mStop: Integer;
  mAllSelected: Boolean;
begin
  if not TAtlasIdeDebugDialogCompletion.Enabled then
  begin
    Untrack;
    Exit;
  end;
  mFocus := GetFocus;
  if mFocus <> FEdit then
  begin
    Untrack;
    if mFocus <> 0 then
    begin
      Track(mFocus);
    end;
  end;
  if (FEdit = 0) or not IsWindow(FEdit) then
  begin
    Exit;
  end;
  mText := WindowText(FEdit);
  Selection(FEdit, mStart, mStop);
  mAllSelected := FOwner.FDebug.ValueLogic.Dialogs.AllSelected(mText, mStart, mStop);
  // Ausgewertet: Die IDE markiert danach das ganze Feld.
  if (mText = FText) and mAllSelected and not FAllSelected then
  begin
    Remember(mText);
  end;
  FAllSelected := mAllSelected;
  if (mText <> FText) or (mStop <> FCaret) then
  begin
    Follow(mText, mStop);
  end;
end;

procedure TAtlasIdeDebugDialogCompletionWorker.Follow(const AText: string; ACaret: Integer);
var
  mPrefix: string;
  mOpens: Boolean;
  mList: IAtlasExpressionCompletion;
begin
  mOpens := FOwner.FDebug.ValueLogic.Dialogs.OpensAfter(FText, AText, ACaret);
  FText := AText;
  FCaret := ACaret;
  mPrefix := FOwner.FDebug.ValueLogic.Dialogs.PrefixAt(AText, ACaret);
  mList := List(FOwner.FDebug);
  if mList = nil then
  begin
    Exit;
  end;
  if mList.Active then
  begin
    case FOwner.FDebug.ValueLogic.Dialogs.Follow(FHistoryMode, ACaret - Length(mPrefix) = FWordStart,
      mList.NeedsQuery(mPrefix)) of
      TAtlasDialogFollow.Close:
        mList.Close;
      TAtlasDialogFollow.Query:
        Query(False, True);
      TAtlasDialogFollow.UpdatePrefix:
        mList.UpdatePrefix(mPrefix);
    end;
  end;
  if not mList.Active and mOpens then
  begin
    Query(False, True);
  end;
end;

procedure TAtlasIdeDebugDialogCompletionWorker.Track(AFocus: HWND);
var
  mControl: TWinControl;
  mForm: TCustomForm;
  mDialog: TAtlasDebugDialog;
  mField: TAtlasDebugField;
  mStart, mStop: Integer;
begin
  mControl := EditControl(AFocus);
  if mControl = nil then
  begin
    Exit;
  end;
  mForm := GetParentForm(mControl);
  if mForm = nil then
  begin
    Exit;
  end;
  FOwnField := Assigned(FOwner.OwnField) and FOwner.OwnField(mControl);
  if FOwnField then
  begin
    // Angedockt ist Form das Hauptfenster der IDE: an Titel und Klasse nicht zu erkennen.
    mDialog := TAtlasDebugDialog.Evaluate;
    mField := TAtlasDebugField.Expression;
  end
  else
  begin
    mDialog := FOwner.FDebug.ValueLogic.Dialogs.DialogOf(mForm.ClassName, mForm.Caption);
    if mDialog = TAtlasDebugDialog.None then
    begin
      Exit;
    end;
    LogDialog(mForm);
    mField := FOwner.FDebug.ValueLogic.Dialogs.FieldOf(mDialog, LabelOf(FOwner.FDebug, mForm, mControl));
  end;
  if not FOwner.FDebug.ValueLogic.Dialogs.Completes(mField) then
  begin
    Exit;
  end;
  FEdit := AFocus;
  FForm := mForm;
  FDialog := mDialog;
  FText := WindowText(FEdit);
  Selection(FEdit, mStart, mStop);
  FAllSelected := FOwner.FDebug.ValueLogic.Dialogs.AllSelected(FText, mStart, mStop);
  FCaret := Max(mStop, 0);
  FWordStart := -1;
  FHistoryMode := False;
end;

procedure TAtlasIdeDebugDialogCompletionWorker.Untrack;
begin
  if FEdit = 0 then
  begin
    Exit;
  end;
  CloseList(FOwner.FDebug);
  // Mit einem Ausdruck verlassen: in den Verlauf.
  if IsWindow(FEdit) then
  begin
    Remember(WindowText(FEdit));
  end
  else
  begin
    Remember(FText);
  end;
  FEdit := 0;
  FForm := nil;
  FDialog := TAtlasDebugDialog.None;
  FOwnField := False;
  FText := '';
end;

procedure TAtlasIdeDebugDialogCompletionWorker.Remember(const AExpression: string);
begin
  // Das Fenster „Auswerten“ führt seinen Verlauf selbst.
  if not FOwnField then
  begin
    FHistory.Add(FOwner.FDebug.CurrentProject.FileName, AExpression);
  end;
end;

function TAtlasIdeDebugDialogCompletionWorker.Request(const AProject: string): TAtlasExpressionRequest;
begin
  Result := Default(TAtlasExpressionRequest);
  Result.Anchor := Anchor(FEdit, FWordStart, FText);
  Result.History := FHistory.Items(AProject);
  Result.HistoryCaption := FHistoryCaption;
  Result.OnCommit :=
    procedure(AInsert: string)
    begin
      Commit(AInsert);
    end;
end;

procedure TAtlasIdeDebugDialogCompletionWorker.Query(AHistory, AAutomatic: Boolean);
var
  mContext: TAtlasContext;
  mSession: TLspSession;
  mList: IAtlasExpressionCompletion;
  mRequest: TAtlasExpressionRequest;
  mProject: string;
begin
  mList := List(FOwner.FDebug);
  if mList = nil then
  begin
    Exit;
  end;
  mContext := Default(TAtlasContext);
  mContext.Automatic := AAutomatic;
  mContext.Text := FText;
  mContext.Character := FCaret;
  mContext.Prefix := FOwner.FDebug.ValueLogic.Dialogs.PrefixAt(FText, FCaret);
  mProject := FOwner.FDebug.CurrentProject.FileName;
  if AHistory then
  begin
    FHistory.Load;
    if Length(FHistory.Items(mProject)) = 0 then
    begin
      Exit;
    end;
    mContext.Trigger := TAtlasTriggers.cHistory;
    mContext.Prefix := '';
  end
  else
  begin
    mSession := nil;
    if Assigned(FSession) then
    begin
      mSession := FSession();
    end;
    if (mSession = nil) or not ServerContext(FOwner.FDebug, mSession, FForm, FDialog, mContext) then
    begin
      Exit;
    end;
  end;
  FHistoryMode := AHistory;
  FWordStart := FCaret - Length(mContext.Prefix);
  mRequest := Request(mProject);
  // Ohne Ausdruck, Datei und Zeile: Das Diagnoselog soll weitergegeben werden können (#647).
  LogLine(Format('Debug-Dialog: Vervollständigung (Verlauf %s, Präfix %d Zeichen)',
    [BoolToStr(AHistory, True), Length(mContext.Prefix)]));
  if mList.Active and not AHistory then
  begin
    mList.Requery(mContext, mRequest);
  end
  else
  begin
    mList.Start(mContext, mRequest);
  end;
end;

procedure TAtlasIdeDebugDialogCompletionWorker.Commit(const AInsert: string);
var
  mCommit: TAtlasDialogCommit;
begin
  if (FEdit = 0) or not IsWindow(FEdit) then
  begin
    Exit;
  end;
  mCommit := FOwner.FDebug.ValueLogic.Dialogs.Commit(FText, FCaret, FWordStart, AInsert, FHistoryMode);
  SendMessage(FEdit, EM_SETSEL, WPARAM(mCommit.SelStart), LPARAM(mCommit.SelStop));
  // Mit Rückgängig-Eintrag (wParam = 1): Strg+Z im Feld nimmt es zurück.
  SendMessage(FEdit, EM_REPLACESEL, 1, LPARAM(PChar(AInsert)));
  SendMessage(FEdit, EM_SETSEL, WPARAM(mCommit.Caret), LPARAM(mCommit.Caret));
  FText := WindowText(FEdit);
  FCaret := mCommit.Caret;
  FHistoryMode := False;
end;

function TAtlasIdeDebugDialogCompletionWorker.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
var
  mNavigation: TAtlasExpressionKey;
  mInput: TAtlasDialogKeyInput;
  mList: IAtlasExpressionCompletion;
begin
  mInput := Default(TAtlasDialogKeyInput);
  mInput.Tracked := (FEdit <> 0) and (GetFocus = FEdit) and TAtlasIdeDebugDialogCompletion.Enabled;
  if not mInput.Tracked then
  begin
    Exit(False);
  end;
  mInput.CtrlSpace := (AKey = VK_SPACE) and (AShift = [ssCtrl]);
  mInput.Plain := AShift = [];
  mInput.Navigation := NavigationOf(AKey, mNavigation);
  mInput.Down := AKey = VK_DOWN;
  mList := List(FOwner.FDebug);
  mInput.ListVisible := (mList <> nil) and mList.Visible;
  mInput.ListActive := (mList <> nil) and mList.Active;
  mInput.OwnField := FOwnField;
  mInput.FieldEmpty := WindowText(FEdit) = '';
  Result := FOwner.FDebug.ValueLogic.Dialogs.WantsKey(mInput);
end;

procedure TAtlasIdeDebugDialogCompletionWorker.HandleKey(AKey: Word);
var
  mNavigation: TAtlasExpressionKey;
  mList: IAtlasExpressionCompletion;
begin
  mList := List(FOwner.FDebug);
  if AKey = VK_SPACE then
  begin
    FText := WindowText(FEdit);
    Selection(FEdit, FWordStart, FCaret);
    Query(False, False);
  end
  else if (mList <> nil) and mList.Visible and NavigationOf(AKey, mNavigation) then
  begin
    mList.HandleKey(mNavigation);
  end
  else if AKey = VK_DOWN then
  begin
    FText := '';
    FCaret := 0;
    Query(True, False);
  end;
end;

procedure TAtlasIdeDebugDialogCompletionWorker.LogLine(const AText: string);
begin
  TAtlasCalls.Send(FLog, AText);
end;

procedure TAtlasIdeDebugDialogCompletionWorker.LogDialog(AForm: TCustomForm);
var
  mKey: string;
  mIndex: Integer;
  mLabels: TStringBuilder;
begin
  // Ohne Ausdrücke und Pfade: Klasse, Titel und Beschriftungen des Dialogs.
  mKey := AForm.ClassName + '|' + AForm.Caption;
  if FLogged.IndexOf(mKey) >= 0 then
  begin
    Exit;
  end;
  FLogged.Add(mKey);
  mLabels := TStringBuilder.Create;
  try
    for mIndex := 0 to AForm.ComponentCount - 1 do
    begin
      if AForm.Components[mIndex] is TCustomLabel then
      begin
        mLabels.Append(' [').Append(TLabelAccess(AForm.Components[mIndex]).Caption).Append(']');
      end;
    end;
    LogLine(Format('Debug-Dialog erkannt: %s „%s“, Beschriftungen:%s', [AForm.ClassName, AForm.Caption,
      mLabels.ToString]));
  finally
    mLabels.Free;
  end;
end;

{ TAtlasIdeDebugDialogCompletion }

constructor TAtlasIdeDebugDialogCompletion.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

procedure TAtlasIdeDebugDialogCompletion.Start(const ASession: TAtlasDialogSessionFunc;
  const ALog: TProc<string>; const AHistoryCaption: string);
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeDebugDialogCompletionWorker.Create(Self, ASession, ALog, AHistoryCaption);
  end;
end;

procedure TAtlasIdeDebugDialogCompletion.Release;
var
  mInstance: TAtlasIdeDebugDialogCompletionWorker;
begin
  mInstance := FInstance;
  FInstance := nil;
  mInstance.Free;
end;

function TAtlasIdeDebugDialogCompletion.Started: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeDebugDialogCompletion.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.Enabled and TAtlasDebuggerSettings.From(mSettings).DebugCompletionInDialogs;
end;

procedure TAtlasIdeDebugDialogCompletion.ApplySettings;
begin
  // Breiten des Popups liest die Liste bei jeder Anfrage selbst.
  if FInstance = nil then
  begin
    Exit;
  end;
  if not Enabled then
  begin
    FInstance.Untrack;
  end;
end;

end.
