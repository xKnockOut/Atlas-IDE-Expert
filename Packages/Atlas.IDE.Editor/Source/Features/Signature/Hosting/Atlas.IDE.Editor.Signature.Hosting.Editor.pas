/// <summary>Parameter-Hint im Editor der IDE: verbindet Server, Ablauf und Hint-Fenster mit dem Editor.</summary>
/// <remarks>
/// Parameter-Hint im Editor der IDE (#436, #437, #440): verbindet die Signaturen
/// des Servers, den Ablauf (IAtlasSignatureController) und das Hint-Fenster mit
/// dem Editor. Der Code Insight-Manager ruft Invoke bei "(", "," und
/// Strg+Umschalt+Leer statt der eingebauten Parameterhilfe.
///   - Start: Aufruf am Caret lokal suchen (IAtlasSignatureRules.Scan), Signaturen beim
///     Server anfragen, Hint an der öffnenden Klammer zeigen.
///   - Weitertippen: EditorViewModified und ein Zeitgeber zählen den aktiven
///     Parameter lokal neu; der Hint wechselt bei Bedarf die Überladung.
///   - Verschachtelt (#438): Pfadzeile mit den äußeren Aufrufen; verlässt der Caret
///     den inneren Aufruf nach vorn (Klammer davor), zeigt der Hint den äußeren.
///   - Schließen (#414): Caret verlässt den Aufruf (auch durch ")"), Esc,
///     Fokusverlust, IDE inaktiv, Scrollen, Tab-Wechsel.
///   - Wieder öffnen: Wird die schließende Klammer entfernt (Rücktaste, Entf) und
///     steht der Caret danach in einem Aufruf, erscheint der Hint erneut; nicht für
///     einen Aufruf, dessen Hint mit Esc geschlossen wurde. Dazu merkt sich jede
///     Änderung die Zeile vorher.
///   - Alle Überladungen stehen untereinander; Klick wählt eine. Tasten über den
///     gemeinsamen Hook: Esc schließt, Alt+↑/↓ wechselt die gewählte Überladung;
///     nach der Vervollständigung, die Esc zuerst bekommt.
///   - Platzhalter (#451): Bei Format und anderen Formatroutinen zeigt der Hint, welchen Platzhalter der Eintrag
///     am Cursor füllt, und TAtlasIdeFormatMarks färbt Platzhalter und Argumente im Editor. Ändern sich Text oder
///     Cursor, fragt der Zeitgeber nach kurzer Ruhe neu; UpdateFormat übernimmt nur die neue Zuordnung.
///     Abschaltbar mit completion.formatPlaceholders.
///   - Erlaubte Werte (#2584): Ein Klick auf einen Wert der Wertezeile setzt ihn an der Schreibmarke ein (ein
///     Rückgängig-Schritt), die Schreibmarke steht dahinter. Abschaltbar mit completion.parameterValues.</remarks>
unit Atlas.IDE.Editor.Signature.Hosting.Editor;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.IDE.Editor.Signature.Hosting.Hint,
  Atlas.IDE.Editor.Signature.Hosting.ProbeView,
  Atlas.ToolsApi.Editor.CloseRules,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Editor.Signature.Hosting.FormatMarks;

type
  TAtlasLogFunc = reference to procedure(const AMessage: string);
  /// <summary>Ist das Vervollständigungs-Popup offen? Dann steht der Hint über der Zeile (#440).</summary>
  TAtlasBoolFunc = reference to function: Boolean;

  TAtlasEditorSignature = class
  private
    FProvider: IAtlasSignatureSource;
    FRules: IAtlasSignatureRules;
    FHint: TAtlasSignatureHint;
    FController: IAtlasSignatureController;
    FTimer: TTimer;
    FKeys: TAtlasKeyClient;
    FLog: TAtlasLogFunc;
    FCompletionOpen: TAtlasBoolFunc;
    FNotifierIndex: Integer;
    // Zustand des offenen Hints.
    FView: IOTAEditView;
    FEditorWindow: HWND;
    FOpenParen: Integer;
    // Fenster beim Öffnen bzw. nach dem letzten Mitwandern; TAtlasCloseRules vergleicht damit (#414).
    FOpened: TAtlasEditorWindowState;
    /// <summary>Zeile (ab 1), an der der Hint hängt: Caret-Zeile beim Öffnen.</summary>
    FAnchorLine: Integer;
    FPending: Boolean;
    FLast: TAtlasSignatureLastLine;
    FDismissed: TAtlasSignatureDismissed;
    // Platzhalter (#451): Färbung und Stand der letzten Anfrage.
    FMarks: TAtlasIdeFormatMarks;
    FFormat: TAtlasSignatureFormatState;
    /// <summary>Platzhalter von AFormat im Editor färben, wenn eingeschaltet; sonst die Färbung entfernen.</summary>
    procedure ShowFormat(const AFormat: TAtlasSignatureFormat; const AText: string);
    /// <summary>Nach dem Tippen die Platzhalter beim Server neu erfragen, wenn es fällig ist.</summary>
    procedure CheckFormat(const AText: string; ALine, ACharacter, ACaret: Integer);
    /// <summary>Hint nach einer entfernten Klammer wieder öffnen, wenn der Aufruf am Cursor es verlangt.</summary>
    procedure Reopen(const AView: IOTAEditView);
    /// <summary>Antwort des Servers auf die Anfrage aus Invoke; AText: Text zur Zeit der Anfrage.</summary>
    procedure HelpArrived(const AHelp: TAtlasSignatureHelp; const AText: string);
    /// <summary>AMessage ins Protokoll schreiben.</summary>
    procedure Log(const AMessage: string);
    /// <summary>Takt: Recheck, Fehler gehen an den Wächter.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Lage prüfen: schließen, mitwandern, äußeren Aufruf zeigen oder den Parameter nachziehen.</summary>
    procedure Recheck;
    /// <summary>Stil der IDE auf den Hint an ACaret anwenden.</summary>
    procedure ApplyStyle(const ACaret: TRect);
    /// <summary>Takt und Tastenhaken an den Zustand anpassen; geschlossen den Zustand vergessen.</summary>
    procedure ActiveChanged;
    /// <summary>Nimmt der Hint die Taste AKey mit AShift?</summary>
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean;
    /// <summary>Taste AKey mit AShift im Hint ausführen; Fehler gehen an den Wächter.</summary>
    procedure HandleKey(AKey: Word; AShift: TShiftState);
  private class var
    FPreferredName: string;
    FPreferredIndex: Integer;
  public
    /// <summary>Beim nächsten Hint für AName die Überladung AIndex wählen (aus dem Detailpanel, #425).</summary>
    class procedure PreferOverload(const AName: string; AIndex: Integer); static;
    /// <summary>ASource: Server-Anbieter, ARules: Entscheidungen ohne Fenster, beide eingesetzt von der Komposition;
    /// ALog: Protokoll, nie nil; AProbes: Meldewege an den Selbsttest.</summary>
    constructor Create(const ASource: IAtlasSignatureSource; const ARules: IAtlasSignatureRules;
      const ACompletionOpen: TAtlasBoolFunc; const ALog: TAtlasLogFunc; const AProbes: TAtlasSignatureProbes);
    destructor Destroy; override;
    /// <summary>Öffnet den Hint für den Aufruf am Cursor von AView; False ohne Aufruf.</summary>
    function Invoke(const AView: IOTAEditView): Boolean;
    /// <summary>Hint schließen, Anfrage abbrechen und die Färbung entfernen.</summary>
    procedure Close;
    /// <summary>Puffer geändert: Lage prüfen und den Hint nach einer entfernten Klammer wieder öffnen.</summary>
    procedure EditorModified(const AView: IOTAEditView);
    /// <summary>Bricht laufende Serveranfragen ab und wartet auf sie; vor dem Freigeben der Sitzung.</summary>
    procedure Shutdown;
    /// <summary>Ist der Hint offen oder eine Anfrage unterwegs?</summary>
    function Active: Boolean;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Lsp.Client,
  Vcl.Forms,
  DockForm,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.Caret,
  Atlas.ToolsApi.Editor.Windows,
  Atlas.IDE.Editor.Signature.Hosting.HintView,
  Atlas.IDE.Editor.Signature.Hosting.Settings;

type
  /// <summary>Cursor eines Editors: Text, Zeile (ab 1), Zeichen in der Zeile und Offset im Text.</summary>
  TCursorSpot = record
    Text: string;
    Line: Integer;
    Character: Integer;
    Caret: Integer;
  end;

function CursorSpot(const AView: IOTAEditView): TCursorSpot;
var
  mCursor: TOTAEditPos;
begin
  Result.Text := TAtlasEditorBuffer.Text(AView.Buffer);
  mCursor := AView.CursorPos;
  Result.Line := mCursor.Line;
  Result.Character := TLspSession.ColumnToIndex(TAtlasEditorBuffer.LineText(AView, mCursor.Line), mCursor.Col,
    TAtlasEditorBuffer.TabWidth(AView.Buffer));
  Result.Caret := TAtlasEditorBuffer.CharOffset(Result.Text, mCursor.Line - 1, Result.Character);
end;

/// <summary>Wert aus der Wertezeile (#2584) an der Schreibmarke von AView einsetzen, ein Rückgängig-Schritt; die
/// Schreibmarke steht danach hinter dem Wert.</summary>
procedure InsertAtCursor(const AView: IOTAEditView; const AText: string);
var
  mSpot: TCursorSpot;
  mPosition: TOTAEditPos;
begin
  if (AView = nil) or (AView.Buffer = nil) or (AText = '') then
  begin
    Exit;
  end;
  mSpot := CursorSpot(AView);
  TAtlasEditorSnapshots.ReplaceText(AView.Buffer, mSpot.Text, mSpot.Caret, 0, AText);
  mPosition.Line := mSpot.Line;
  mPosition.Col := TLspSession.IndexToColumn(TAtlasEditorBuffer.LineText(AView, mSpot.Line),
    mSpot.Character + Length(AText), TAtlasEditorBuffer.TabWidth(AView.Buffer));
  AView.CursorPos := mPosition;
  AView.Paint;
end;

type
  TSignatureKeys = class(TAtlasKeyClient)
  private
    FOwner: TAtlasEditorSignature;
  protected
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
    procedure HandleKey(AKey: Word; AShift: TShiftState); override;
  public
    constructor Create(AOwner: TAtlasEditorSignature);
  end;

  TSignatureNotifier = class(TNotifierObject, INTAEditServicesNotifier)
  private
    FOwner: TAtlasEditorSignature;
  public
    constructor Create(AOwner: TAtlasEditorSignature);
    procedure WindowShow(const EditWindow: INTAEditWindow; Show, LoadedFromDesktop: Boolean);
    procedure WindowNotification(const EditWindow: INTAEditWindow; Operation: TOperation);
    procedure WindowActivated(const EditWindow: INTAEditWindow);
    procedure WindowCommand(const EditWindow: INTAEditWindow; Command, Param: Integer; var Handled: Boolean);
    procedure EditorViewActivated(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
    procedure EditorViewModified(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
    procedure DockFormVisibleChanged(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
    procedure DockFormUpdated(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
    procedure DockFormRefresh(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
  end;

{ TSignatureKeys }

constructor TSignatureKeys.Create(AOwner: TAtlasEditorSignature);
begin
  // Nach der Vervollständigung (Priorität 0): Esc schließt zuerst deren Popup.
  inherited Create(10);
  FOwner := AOwner;
end;

function TSignatureKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := FOwner.WantsKey(AKey, AShift);
end;

procedure TSignatureKeys.HandleKey(AKey: Word; AShift: TShiftState);
begin
  try
    FOwner.HandleKey(AKey, AShift);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Signature, E);
  end;
end;

{ TSignatureNotifier }

constructor TSignatureNotifier.Create(AOwner: TAtlasEditorSignature);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TSignatureNotifier.WindowShow(const EditWindow: INTAEditWindow; Show, LoadedFromDesktop: Boolean);
begin
end;

procedure TSignatureNotifier.WindowNotification(const EditWindow: INTAEditWindow; Operation: TOperation);
begin
end;

procedure TSignatureNotifier.WindowActivated(const EditWindow: INTAEditWindow);
begin
end;

procedure TSignatureNotifier.WindowCommand(const EditWindow: INTAEditWindow; Command, Param: Integer;
  var Handled: Boolean);
begin
end;

procedure TSignatureNotifier.EditorViewActivated(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
begin
  try
    FOwner.Close;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Signature, E);
  end;
end;

procedure TSignatureNotifier.EditorViewModified(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
begin
  try
    FOwner.EditorModified(EditView);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Signature, E);
  end;
end;

procedure TSignatureNotifier.DockFormVisibleChanged(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

procedure TSignatureNotifier.DockFormUpdated(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

procedure TSignatureNotifier.DockFormRefresh(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

{ TAtlasEditorSignature }

constructor TAtlasEditorSignature.Create(const ASource: IAtlasSignatureSource; const ARules: IAtlasSignatureRules;
  const ACompletionOpen: TAtlasBoolFunc; const ALog: TAtlasLogFunc; const AProbes: TAtlasSignatureProbes);
const
  cTickMs = 50;
var
  mView: IAtlasSignatureView;
  mEditor: IOTAEditorServices;
  mNotifier: INTAEditServicesNotifier;
begin
  inherited Create;
  FLog := ALog;
  FCompletionOpen := ACompletionOpen;
  FNotifierIndex := -1;
  FOpenParen := -1;
  FLast.Line := -1;
  FDismissed.OpenParen := -1;
  FFormat.Caret := -1;
  FProvider := ASource;
  FMarks := TAtlasIdeFormatMarks.Create;
  FRules := ARules;
  FHint := TAtlasSignatureHint.Create(nil);
  FHint.Rules := ARules;
  mView := TAtlasSignatureHintView.Create(FHint);
  FController := FRules.NewController(TAtlasSignatureProbeView.Create(mView, AProbes));
  FHint.OnSelect :=
    procedure(AIndex: Integer)
    begin
      FController.SelectOverload(AIndex);
    end;
  FHint.ValueRow.OnValue :=
    procedure(AText: string)
    begin
      InsertAtCursor(FView, AText);
    end;
  FKeys := TSignatureKeys.Create(Self);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := TimerTick;
  if Supports(BorlandIDEServices, IOTAEditorServices, mEditor) then
  begin
    mNotifier := TSignatureNotifier.Create(Self);
    FNotifierIndex := mEditor.AddNotifier(mNotifier);
  end;
end;

destructor TAtlasEditorSignature.Destroy;
var
  mEditor: IOTAEditorServices;
begin
  // Erst abmelden, dann freigeben (#493).
  TAtlasKeyHook.Remove(FKeys);
  if (FNotifierIndex >= 0) and Supports(BorlandIDEServices, IOTAEditorServices, mEditor) then
  begin
    mEditor.RemoveNotifier(FNotifierIndex);
  end;
  FTimer.Free;
  Shutdown;
  FController := nil;
  FHint.Free;
  FMarks.Free;
  FProvider := nil;
  FKeys.Free;
  inherited;
end;

procedure TAtlasEditorSignature.ShowFormat(const AFormat: TAtlasSignatureFormat; const AText: string);
begin
  if FHint.FormatPlaceholders and AFormat.Found and (FView <> nil) and (FView.Buffer <> nil) then
  begin
    FMarks.Show(FView.Buffer.FileName, AText, TAtlasEditorBuffer.TabWidth(FView.Buffer),
      FRules.FormatMarks(AFormat));
  end
  else
  begin
    FMarks.Clear;
  end;
end;

procedure TAtlasEditorSignature.CheckFormat(const AText: string; ALine, ACharacter, ACaret: Integer);
var
  mText: string;
begin
  if FPending or not FHint.FormatPlaceholders or not FController.Help.Format.Found or (FView = nil) then
  begin
    Exit;
  end;
  if not FRules.FormatDue(FFormat, AText, ACaret) then
  begin
    Exit;
  end;
  mText := AText;
  FProvider.Query(FView.Buffer.FileName, mText, ALine, ACharacter,
    procedure(const AHelp: TAtlasSignatureHelp)
    begin
      // Inzwischen geschlossen oder weitergetippt: Der nächste Takt fragt neu.
      if (FView = nil) or not FController.Active or (mText <> FFormat.Text) then
      begin
        Exit;
      end;
      FController.UpdateFormat(AHelp.Format);
      ShowFormat(AHelp.Format, mText);
    end);
end;

procedure TAtlasEditorSignature.Reopen(const AView: IOTAEditView);
var
  mSpot: TCursorSpot;
  mSite: TAtlasCallSite;
begin
  if Active or (AView = nil) or (AView.Buffer = nil) or not Application.Active then
  begin
    Exit;
  end;
  mSpot := CursorSpot(AView);
  mSite := FRules.Scan(mSpot.Text, mSpot.Caret);
  if not FRules.Reopens(mSite, FDismissed, AView.Buffer.FileName) then
  begin
    Exit;
  end;
  Log('Parameter-Hint: nach entfernter Klammer wieder geöffnet');
  Invoke(AView);
end;

procedure TAtlasEditorSignature.HelpArrived(const AHelp: TAtlasSignatureHelp; const AText: string);
var
  mCurrent: TAtlasCallSite;
  mSpot: TCursorSpot;
begin
  FPending := False;
  if FView = nil then
  begin
    Exit;
  end;
  // Seit der Anfrage weitergetippt: Parameter lokal neu zählen.
  mSpot := CursorSpot(FView);
  mCurrent := FRules.Scan(mSpot.Text, mSpot.Caret);
  if not FRules.StillAtCall(mCurrent, FOpenParen) then
  begin
    Close;
    Exit;
  end;
  FHint.Above := Assigned(FCompletionOpen) and FCompletionOpen();
  FHint.SetPath(mCurrent.Outer, mCurrent.Name);
  FController.Show(AHelp, mCurrent.ActiveParameter);
  // Im Detailpanel gewählte Überladung übernehmen (#425), einmalig.
  if FRules.TakesOverload(FPreferredName, mCurrent.Name, FPreferredIndex,
    Length(AHelp.Signatures)) then
  begin
    FController.SelectOverload(FPreferredIndex);
  end;
  FPreferredName := '';
  ShowFormat(AHelp.Format, AText);
  Log(Format('Parameter-Hint: %d Signaturen, Parameter %d', [Length(AHelp.Signatures), mCurrent.ActiveParameter]));
  ActiveChanged;
end;

procedure TAtlasEditorSignature.Log(const AMessage: string);
begin
  FLog(AMessage);
end;

procedure TAtlasEditorSignature.TimerTick(Sender: TObject);
begin
  try
    Recheck;
  except
    on E: Exception do
    begin
      Log('Parameter-Hint: ' + E.Message);
      TAtlasGuard.Report(TAtlasFeature.Signature, E);
      Close;
    end;
  end;
end;

procedure TAtlasEditorSignature.Recheck;
var
  mAnchor: TRect;
  mSpot: TCursorSpot;
  mSite: TAtlasCallSite;
  mView: IOTAEditView;
  mNow: TAtlasEditorWindowState;
  mMove: Boolean;
  mStep: TAtlasSignatureStep;
begin
  if not Active or (FView = nil) then
  begin
    ActiveChanged;
    Exit;
  end;
  // IDE inaktiv, Fokus woanders, Größe geändert, Ankerzeile außer Sicht: schließen (#414).
  mNow := TAtlasIdeEditorWindows.WindowState(FView, FEditorWindow, GetFocus);
  if TAtlasCloseRules.Hint(FOpened, mNow, FAnchorLine, mMove) <> TAtlasCloseReason.None then
  begin
    Close;
    Exit;
  end;
  // Gescrollt: mitwandern, solange die Ankerzeile sichtbar ist.
  if mMove then
  begin
    mAnchor := FHint.Anchor;
    mAnchor.Offset(0, FRules.ScrollShift(FOpened.TopRow, mNow.TopRow, mAnchor.Height));
    FHint.MoveTo(mAnchor);
    FOpened.TopRow := mNow.TopRow;
  end;
  mSpot := CursorSpot(FView);
  mSite := FRules.Scan(mSpot.Text, mSpot.Caret);
  mStep := FRules.Step(mSite, FOpenParen);
  // Aufruf verlassen (auch durch ")") oder in einen anderen gewechselt.
  if mStep = TAtlasSignatureStep.Close then
  begin
    Close;
    Exit;
  end;
  // Inneren Aufruf verlassen: wieder den äußeren zeigen (#438).
  if mStep = TAtlasSignatureStep.ShowOuter then
  begin
    mView := FView;
    Close;
    Invoke(mView);
    Exit;
  end;
  if FController.Active then
  begin
    FHint.Above := Assigned(FCompletionOpen) and FCompletionOpen();
    FController.UpdateParameter(mSite.ActiveParameter);
    CheckFormat(mSpot.Text, mSpot.Line - 1, mSpot.Character, mSpot.Caret);
  end;
end;

procedure TAtlasEditorSignature.ApplyStyle(const ACaret: TRect);
begin
  TAtlasIdeStyle.Apply(FHint, ACaret);
end;

procedure TAtlasEditorSignature.ActiveChanged;
begin
  FTimer.Enabled := Active;
  if FController.Active then
  begin
    TAtlasKeyHook.Add(FKeys);
  end
  else
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
  if not Active then
  begin
    FView := nil;
    FOpenParen := -1;
  end;
end;

function TAtlasEditorSignature.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := FRules.Key(AKey, AShift, FController.Active, Length(FController.Help.Signatures)) <>
    TAtlasSignatureKey.None;
end;

procedure TAtlasEditorSignature.HandleKey(AKey: Word; AShift: TShiftState);
begin
  case FRules.Key(AKey, AShift, FController.Active, Length(FController.Help.Signatures)) of
    TAtlasSignatureKey.None:
      Exit;
    TAtlasSignatureKey.Dismiss:
      begin
        // Für diesen Aufruf nicht von selbst wieder öffnen.
        if FView <> nil then
        begin
          FDismissed.FileName := FView.Buffer.FileName;
        end;
        FDismissed.OpenParen := FOpenParen;
        Close;
      end;
    TAtlasSignatureKey.PreviousOverload:
      FController.PreviousOverload;
  else
    FController.NextOverload;
  end;
end;

class procedure TAtlasEditorSignature.PreferOverload(const AName: string; AIndex: Integer);
begin
  FPreferredName := AName;
  FPreferredIndex := AIndex;
end;

function TAtlasEditorSignature.Invoke(const AView: IOTAEditView): Boolean;
var
  mSpot: TCursorSpot;
  mSite: TAtlasCallSite;
  mWindow: HWND;
  mAnchor: TRect;
begin
  Result := False;
  // Parameter-Hint abgeschaltet (#227): weder bei "(" und "," noch nach dem Übernehmen.
  if (AView = nil) or (AView.Buffer = nil) or not TAtlasSignatureSettings.Current.ParameterHints then
  begin
    Exit;
  end;
  mSpot := CursorSpot(AView);
  mSite := FRules.Scan(mSpot.Text, mSpot.Caret);
  if not mSite.Found then
  begin
    Close;
    Exit;
  end;
  // Schon offen für denselben Aufruf (z. B. "," gleich nach "("): nur den Parameter nachziehen.
  if FController.Active and (mSite.OpenParen = FOpenParen) and (AView = FView) then
  begin
    FController.UpdateParameter(mSite.ActiveParameter);
    Exit(True);
  end;
  if not TAtlasIdeCaret.TryFind(mWindow, mAnchor) then
  begin
    Exit;
  end;
  ApplyStyle(mAnchor);
  // Linke Kante an der öffnenden Klammer, wenn sie in derselben Zeile vor dem Caret steht.
  FHint.Canvas.Font := FHint.Font;
  mAnchor.Left := mAnchor.Left - FHint.Canvas.TextWidth(FRules.ParenRun(mSpot.Text, mSpot.Caret,
    mSite.OpenParen, mSpot.Character));
  FHint.Anchor := mAnchor;
  FHint.Above := Assigned(FCompletionOpen) and FCompletionOpen();
  FHint.FormatPlaceholders := TAtlasSignatureSettings.Current.FormatPlaceholders;
  FHint.ValueRow.Enabled := TAtlasSignatureSettings.Current.ParameterValues;
  FController.Close;
  FDismissed.OpenParen := -1;
  FFormat.Text := mSpot.Text;
  FFormat.Caret := mSpot.Caret;
  FFormat.Due := 0;
  FView := AView;
  FEditorWindow := mWindow;
  FOpenParen := mSite.OpenParen;
  FOpened := TAtlasIdeEditorWindows.WindowState(AView, FEditorWindow, FEditorWindow);
  FAnchorLine := mSpot.Line;
  FPending := FProvider.Query(AView.Buffer.FileName, mSpot.Text, mSpot.Line - 1, mSpot.Character,
    procedure(const AHelp: TAtlasSignatureHelp)
    begin
      HelpArrived(AHelp, mSpot.Text);
    end);
  ActiveChanged;
  Result := FPending;
end;

procedure TAtlasEditorSignature.Close;
begin
  FPending := False;
  FProvider.Cancel;
  FController.Close;
  FMarks.Clear;
  FFormat.Text := '';
  FFormat.Caret := -1;
  FFormat.Due := 0;
  ActiveChanged;
end;

procedure TAtlasEditorSignature.EditorModified(const AView: IOTAEditView);
var
  mFileName, mLineText: string;
  mLine: Integer;
  mRemoved: Boolean;
begin
  if Active then
  begin
    Recheck;
  end;
  if (AView = nil) or (AView.Buffer = nil) then
  begin
    Exit;
  end;
  mFileName := AView.Buffer.FileName;
  mLine := AView.CursorPos.Line;
  mLineText := TAtlasEditorBuffer.LineText(AView, mLine);
  mRemoved := FRules.RemovedParen(FLast, mFileName, mLine, mLineText, Active);
  FLast.FileName := mFileName;
  FLast.Line := mLine;
  FLast.Text := mLineText;
  if not mRemoved then
  begin
    Exit;
  end;
  // Erst nach der Änderung, wenn die IDE den Caret gesetzt hat.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Signature,
    procedure
    begin
      try
        Reopen(AView);
      except
        on E: Exception do
        begin
          Log('Parameter-Hint: ' + E.Message);
          // Server weg oder Zeitlimit ist erwartbar; anderes zählt die Sicherung.
          if not (E is ELspClientError) then
          begin
            TAtlasGuard.Report(TAtlasFeature.Signature, E);
          end;
        end;
      end;
    end);
end;

procedure TAtlasEditorSignature.Shutdown;
begin
  Close;
  FProvider.Shutdown;
end;

function TAtlasEditorSignature.Active: Boolean;
begin
  Result := FController.Active or FPending;
end;

end.
