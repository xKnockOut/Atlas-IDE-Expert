/// <summary>Dialog „ATL-2052 prüfen“, ohne Open Tools API und nicht modal.</summary>
/// <remarks>
/// Dialog „ATL-2052 prüfen“ (#2126), ohne Open Tools API und nicht modal: Der
/// Ablauf (Atlas.IDE.Tracker.Issues.IdeReview) öffnet ihn über IAtlasReviewDialogs
/// (Atlas.IDE.Tracker.Issues.Contract.Review), wechselt den Branch, baut und testet im
/// Hintergrund, der Dialog zeigt die Schritte mit ✓/✗ und lässt die IDE frei.
/// - Branch: Trägt genau ein Branch die Kennung, wechselt der Ablauf von selbst;
///   sonst wählt der Benutzer in der Klappliste und klickt „Wechseln“.
/// - Ergebnis: „Zustand nicht ändern“, dann unter einer Zustandsmaschine
///   (#2122) die ab dem Prüfzustand erlaubten Übergänge mit bekanntem Ziel
///   („Verifizieren → Verifiziert“), sonst die Zustände vom Tracker.
/// - Kommentar: Kommentar-Editor (#1278) mit issues.reviewComment; {build} und
///   {tests} folgen den Ergebnissen, solange der Benutzer nichts geändert hat.
/// - „Danach zurück zu … (mein Stand)“: Rückweg auf den eigenen Branch, für
///   „Senden“ wie für „Später entscheiden“ und das Schließen.
/// - Geschrieben wird nur mit „Senden“; ein Fehler steht im Dialog, der offen
///   bleibt. Später entscheiden und Schließen schreiben nichts. Steht der
///   Kommentar schon und nur das Ergebnis scheiterte (#2436), geht beim
///   nächsten „Senden“ bloß das Ergebnis hinaus, und sein Feld ist zu.
/// - Ohne Recht (#2437, TAtlasReviewLocks): Ohne „Issue bearbeiten“ sind Ergebnis und „Senden“ gesperrt. Ohne
///   „Kommentieren“ ist das Kommentarfeld gesperrt, und das Ergebnis geht ohne Kommentar hinaus; bei „Zustand nicht
///   ändern“ bliebe nichts zu senden, dann ist auch „Senden“ gesperrt. Der Grund steht im Tooltip.
/// Texte zu Build und Tests, Kommentar, Änderung und Schreibfehler liefert die
/// Logik über IAtlasReviewRules.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.ReviewDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.CommentEditor,
  Atlas.IDE.Tracker.Issues.Hosting.CommentLock,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tracker.Issues.Contract.CommentRules,
  Atlas.IDE.Tracker.Issues.Contract.Review,
  Atlas.IDE.Tracker.Issues.Contract.Workflow;

type
  TAtlasReviewLocks = class;

  /// <summary>Die Steuerelemente des Dialogs (für Tests).</summary>
  TAtlasReviewDialogParts = record
    Branch: TComboBox;
    Switch: TButton;
    Steps: array[TAtlasReviewStep] of TLabel;
    Choice: TComboBox;
    Editor: TAtlasCommentEditor;
    Comment: TMemo;
    /// <summary>Beschriftung des Kommentars.</summary>
    CommentLabel: TLabel;
    Back: TCheckBox;
    Note: TAtlasNoteLabel;
    Later: TButton;
    Send: TButton;
    /// <summary>Sperren ohne Recht (#2437).</summary>
    Locks: TAtlasReviewLocks;
  end;

  TAtlasTrackerReviewDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 540;
    cCommentHeight = 110;
    cEditorBarHeight = 30;
    cLabelWidth = 90;
  private
    FState: TAtlasReviewState;
    FRules: IAtlasReviewRules;
    FTemplate: string;
    FPreset: string;
    FParts: TAtlasReviewDialogParts;
    FEvents: TAtlasReviewDialogEvents;
    FStateRules: TAtlasTrackerStateRules;
    FStates: TArray<string>;
    FSending: Boolean;
    FOnGone: TProc;
    /// <summary>Zeile für den Branch anlegen.</summary>
    procedure AddBranch;
    /// <summary>Zeilen der Schritte anlegen.</summary>
    procedure AddSteps;
    /// <summary>Auswahl des Ergebnisses anlegen.</summary>
    procedure AddChoice;
    /// <summary>Kommentarfeld anlegen.</summary>
    procedure AddComment;
    /// <summary>Fußzeile mit Haken und Schaltern anlegen.</summary>
    procedure AddFoot;
    /// <summary>Auf den eingetragenen Branch wechseln.</summary>
    procedure SwitchClick(Sender: TObject);
    /// <summary>Ergebnis senden.</summary>
    procedure SendClick(Sender: TObject);
    /// <summary>Später: Dialog schließen.</summary>
    procedure LaterClick(Sender: TObject);
    /// <summary>Haken bzw. Ergebnis geändert: Schalter nachführen.</summary>
    procedure BackClick(Sender: TObject);
    /// <summary>Esc im Kommentarfeld: Dialog schließen.</summary>
    procedure EditorCancel(Sender: TObject);
    /// <summary>Dialog freigeben und das Schließen melden.</summary>
    procedure DialogClose(Sender: TObject; var Action: TCloseAction);
    /// <summary>Während des Schreibens nicht schließen.</summary>
    procedure DialogCloseQuery(Sender: TObject; var CanClose: Boolean);
    /// <summary>Auswahl der Ergebnisse füllen.</summary>
    procedure FillChoices;
    /// <summary>Kommentar aus der Vorlage nachführen, solange er unverändert ist.</summary>
    procedure UpdateComment;
    /// <summary>Schalter freigeben oder sperren.</summary>
    procedure UpdateButtons;
    /// <summary>Schließen genau einmal melden; danach sind die Ereignisse gelöst.</summary>
    procedure FireClosed;
  public
    /// <summary>ATemplate: issues.reviewComment in der Sprache der IDE; ARules nicht nil.</summary>
    constructor CreateDialog(AOwner: TComponent; const AState: TAtlasReviewState; const ARules: IAtlasReviewRules;
      const ATemplate: string);
    destructor Destroy; override;
    /// <summary>Neuer Stand der Schritte: Zeilen, Kommentarvorlage und Rückweg nachziehen.</summary>
    procedure ShowState(const AState: TAtlasReviewState);
    /// <summary>Branch wählen lassen: AChoices in der Klappliste, ANone = kein Branch trägt die Kennung.</summary>
    procedure AskBranch(const AChoices: TArray<string>; ANone: Boolean);
    /// <summary>Zustände und Regeln vom Tracker (ReadStates): Einträge der Klappliste „Ergebnis“.</summary>
    procedure SetStates(const AStates: TArray<string>; const ARules: TAtlasTrackerStateRules);
    /// <summary>Hinweis- oder Fehlerzeile.</summary>
    procedure ShowNote(const AText: string);
    /// <summary>Änderung nach Klappliste und Kommentar, ohne gesperrte Teile.</summary>
    function Change: TAtlasTrackerWrite;
    /// <summary>Ergebnis von Send: geschrieben schließt den Dialog, sonst steht der Grund im Dialog.</summary>
    procedure SendDone(const AResult: TAtlasTrackerWriteResult);
    /// <summary>Einträge der Klappliste „Ergebnis“: „Zustand nicht ändern“, dann unter einer Zustandsmaschine die
    /// Übergänge (mit Ziel aus AStates), sonst die Zustände außer ACurrent.</summary>
    class function ResultChoices(const ARules: TAtlasTrackerStateRules; const AStates: TArray<string>;
      const ACurrent: string): TArray<string>; static;
    /// <summary>Zeile eines Schritts, z. B. „✓ Build Win64 Debug 0/0/0“ (Build und Tests aus ARules).</summary>
    class function StepText(const AState: TAtlasReviewState; AStep: TAtlasReviewStep;
      const ARules: IAtlasReviewRules): string; static;
    /// <summary>Ereignisse.</summary>
    property Events: TAtlasReviewDialogEvents read FEvents write FEvents;
    /// <summary>Steuerelemente.</summary>
    property Parts: TAtlasReviewDialogParts read FParts;
    /// <summary>Wird gesendet?</summary>
    property Sending: Boolean read FSending;
    /// <summary>Beim Freigeben (auch caFree nach dem Schließen) genau einmal.</summary>
    property OnGone: TProc read FOnGone write FOnGone;
  end;

  /// <summary>Sperren des Prüfen-Dialogs ohne Recht (#2437): Ergebnis, Kommentarfeld und „Senden“. Gehört dem Dialog.
  /// </summary>
  TAtlasReviewLocks = class(TComponent)
  strict private
    /// <summary>Der Dialog.</summary>
    FDialog: TAtlasTrackerReviewDialog;
    /// <summary>Gründe der Sperren; '' = frei.</summary>
    FReasons: TAtlasTrackerWriteLocks;
    /// <summary>Gesperrte Steuerelemente.</summary>
    FControls: TAtlasControlLocks;
    /// <summary>Sperre des Kommentarfelds.</summary>
    FComment: TAtlasCommentLock;
    /// <summary>Der Kommentar steht schon am Issue (#2436).</summary>
    FCommentWritten: Boolean;
    /// <summary>Grund, warum kein Kommentar hinausgehen darf; '' = frei oder schon geschrieben.</summary>
    function CommentReason: string;
    /// <summary>Beschriftung und Sperre von „Senden“; ein Hinweis mit dem alten Grund verschwindet mit ihm.</summary>
    procedure UpdateSend;
  public
    /// <summary>Für ADialog, dessen Kommentarfeld schon angelegt ist; ohne Sperren.</summary>
    constructor CreateLocks(ADialog: TAtlasTrackerReviewDialog);
    /// <summary>Teile nach ALocks sperren bzw. wieder freigeben; auch nach dem Binden des Kommentarfelds rufen.
    /// </summary>
    procedure Apply(const ALocks: TAtlasTrackerWriteLocks);
    /// <summary>Ergebnis, Kommentarfeld und „Senden“ nach Auswahl, Haken und Senden nachführen.</summary>
    procedure Update;
    /// <summary>Grund, warum „Senden“ gesperrt ist; '' = frei.</summary>
    function SendLock: string;
    /// <summary>Gründe der Sperren; '' = frei.</summary>
    property Reasons: TAtlasTrackerWriteLocks read FReasons;
    /// <summary>Der Kommentar steht schon am Issue (#2436): Er geht nicht noch einmal hinaus, sein Feld ist zu. Gilt
    /// ab dem nächsten Update.</summary>
    property CommentWritten: Boolean read FCommentWritten write FCommentWritten;
  end;

  /// <summary>Der Dialog als IAtlasReviewDialog: nach dem Freigeben des Formulars wirkungslos.</summary>
  TAtlasReviewDialogView = class(TInterfacedObject, IAtlasReviewDialog)
  private
    FDialog: TAtlasTrackerReviewDialog;
  public
    /// <summary>Ansicht des Dialogs ADialog.</summary>
    constructor Create(ADialog: TAtlasTrackerReviewDialog);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Show;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasReviewDialogEvents);
    /// <inheritdoc/>
    procedure ShowState(const AState: TAtlasReviewState);
    /// <inheritdoc/>
    procedure AskBranch(const AChoices: TArray<string>; ANone: Boolean);
    /// <inheritdoc/>
    procedure SetStates(const AStates: TArray<string>; const ARules: TAtlasTrackerStateRules);
    /// <inheritdoc/>
    procedure ShowNote(const AText: string);
    /// <inheritdoc/>
    procedure SetLocks(const ALocks: TAtlasTrackerWriteLocks);
    /// <inheritdoc/>
    procedure Discard;
    /// <summary>Dialog; nil, sobald er weg ist.</summary>
    property Dialog: TAtlasTrackerReviewDialog read FDialog;
  end;

  /// <summary>IAtlasReviewDialogs der IDE: öffnet TAtlasTrackerReviewDialog (Shell setzt ihn in die Views).
  /// </summary>
  TAtlasReviewDialogs = class(TInterfacedObject, IAtlasReviewDialogs)
  private
    FCommentRules: IAtlasCommentRules;
  public
    /// <summary>ACommentRules: Entscheidungen des Kommentarfelds; nil = schlichtes Textfeld.</summary>
    constructor Create(const ACommentRules: IAtlasCommentRules);
    /// <summary>Dialog zu AAsk mit gebundenem Kommentarfeld und Sperren, noch nicht gezeigt.</summary>
    function NewDialog(const AAsk: TAtlasReviewAsk): TAtlasTrackerReviewDialog;
    /// <inheritdoc/>
    function Open(const AAsk: TAtlasReviewAsk): IAtlasReviewDialog;
  end;

implementation

uses
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 8;
  /// <summary>Höhen der Zeilen (Feld, Schritt, Haken) und Breite der Klapplisten bei 96 dpi.</summary>
  cFieldRow = 26;
  cStepRow = 20;
  cCheckRow = 24;
  cFieldWidth = 300;
  /// <summary>Zeichen vor den Schritten: wartet, läuft, fertig, gescheitert, ausgelassen.</summary>
  cMarks: array[TAtlasReviewMark] of string = ('○', '…', '✓', '✗', '–');

{ TAtlasTrackerReviewDialog }

constructor TAtlasTrackerReviewDialog.CreateDialog(AOwner: TComponent; const AState: TAtlasReviewState;
  const ARules: IAtlasReviewRules; const ATemplate: string);
begin
  inherited CreateDialog(AOwner, TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerReviewCaption, [AState.Key]),
    cDialogWidth);
  FState := AState;
  FRules := ARules;
  FTemplate := ATemplate;
  OnClose := DialogClose;
  OnCloseQuery := DialogCloseQuery;
  AddBranch;
  AddSteps;
  AddChoice;
  AddComment;
  FParts.Locks := TAtlasReviewLocks.CreateLocks(Self);
  AddFoot;
  FitHeight;
  FillChoices;
  ShowState(AState);
end;

destructor TAtlasTrackerReviewDialog.Destroy;
var
  mGone: TProc;
begin
  FEvents := Default(TAtlasReviewDialogEvents);
  mGone := FOnGone;
  FOnGone := nil;
  if Assigned(mGone) then
  begin
    mGone();
  end;
  inherited;
end;

procedure TAtlasTrackerReviewDialog.AddBranch;
var
  mRow: TPanel;
begin
  mRow := AddRow(cFieldRow);
  AddLabel(mRow, TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewBranch));
  FParts.Branch := TComboBox.Create(Self);
  FParts.Branch.Parent := mRow;
  FParts.Branch.Left := ScaleValue(cLabelWidth);
  FParts.Branch.Top := 0;
  FParts.Branch.Width := ScaleValue(cFieldWidth);
  FParts.Branch.Style := csDropDown;
  FParts.Branch.Enabled := False;
  FParts.Switch := TButton.Create(Self);
  FParts.Switch.Parent := mRow;
  FParts.Switch.Caption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewSwitch);
  FParts.Switch.Left := FParts.Branch.Left + FParts.Branch.Width + ScaleValue(cGap);
  FParts.Switch.Top := 0;
  FParts.Switch.Width := ScaleValue(100);
  FParts.Switch.OnClick := SwitchClick;
  FParts.Switch.Visible := False;
end;

procedure TAtlasTrackerReviewDialog.AddSteps;
var
  mStep: TAtlasReviewStep;
  mRow: TPanel;
begin
  for mStep := Low(TAtlasReviewStep) to High(TAtlasReviewStep) do
  begin
    mRow := AddRow(cStepRow);
    FParts.Steps[mStep] := TLabel.Create(Self);
    FParts.Steps[mStep].Parent := mRow;
    FParts.Steps[mStep].Align := alClient;
    FParts.Steps[mStep].EllipsisPosition := epEndEllipsis;
    FParts.Steps[mStep].ShowHint := True;
  end;
end;

procedure TAtlasTrackerReviewDialog.AddChoice;
var
  mRow: TPanel;
begin
  mRow := AddRow(cFieldRow);
  AddLabel(mRow, TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewResult));
  FParts.Choice := TComboBox.Create(Self);
  FParts.Choice.Parent := mRow;
  FParts.Choice.Left := ScaleValue(cLabelWidth);
  FParts.Choice.Top := 0;
  FParts.Choice.Width := ScaleValue(cFieldWidth);
  FParts.Choice.Style := csDropDownList;
  FParts.Choice.OnChange := BackClick;
end;

/// <summary>Kommentar-Editor (#1278) mit seiner Leiste; die Vorlage ist kein Entwurf.</summary>
procedure TAtlasTrackerReviewDialog.AddComment;
var
  mRow: TPanel;
begin
  mRow := AddRow(cStepRow);
  FParts.CommentLabel := AddLabel(mRow, TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewComment));
  FParts.Editor := TAtlasCommentEditor.Create(Self);
  FParts.Editor.Parent := Self;
  FParts.Editor.Align := alTop;
  FParts.Editor.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FParts.Editor, cGap, cGap div 2, cGap, 0);
  FParts.Editor.Top := NextTop;
  FParts.Editor.Height := ScaleValue(cCommentHeight + cEditorBarHeight);
  FParts.Editor.Events := TAtlasCommentEditorEvents.Create(SendClick, EditorCancel);
  FParts.Comment := FParts.Editor.Memo;
end;

procedure TAtlasTrackerReviewDialog.AddFoot;
var
  mRow: TPanel;
  mButtons: TAtlasButtonRow;
begin
  mRow := AddRow(cCheckRow);
  FParts.Back := TCheckBox.Create(Self);
  FParts.Back.Parent := mRow;
  FParts.Back.Align := alClient;
  FParts.Back.Checked := True;
  FParts.Back.OnClick := BackClick;
  FParts.Note := AddNote(cStepRow);
  mButtons := AddButtonRow;
  FParts.Later := mButtons.AddButton(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewLater));
  FParts.Later.OnClick := LaterClick;
  FParts.Send := mButtons.AddButton(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewSendBack),
    TAtlasButtonKind.Default);
  FParts.Send.ModalResult := mrNone;
  FParts.Send.OnClick := SendClick;
end;

procedure TAtlasTrackerReviewDialog.SwitchClick(Sender: TObject);
var
  mBranch: string;
begin
  mBranch := Trim(FParts.Branch.Text);
  if (mBranch = '') or not Assigned(FEvents.Switch) then
  begin
    Exit;
  end;
  FParts.Switch.Visible := False;
  FParts.Branch.Enabled := False;
  ShowNote('');
  FEvents.Switch(mBranch);
end;

procedure TAtlasTrackerReviewDialog.SendClick(Sender: TObject);
var
  mChange: TAtlasTrackerWrite;
begin
  if FSending then
  begin
    Exit;
  end;
  // Strg+Enter im Kommentarfeld kommt auch bei gesperrtem Knopf hierher.
  if FParts.Locks.SendLock <> '' then
  begin
    ShowNote(FParts.Locks.SendLock);
    Exit;
  end;
  mChange := Change;
  if not mChange.HasWork or not Assigned(FEvents.Send) then
  begin
    // Nichts zu schreiben: wie „Später entscheiden“.
    Close;
    Exit;
  end;
  FSending := True;
  ShowNote('');
  UpdateButtons;
  FEvents.Send(mChange, SendDone);
end;

procedure TAtlasTrackerReviewDialog.LaterClick(Sender: TObject);
begin
  Close;
end;

procedure TAtlasTrackerReviewDialog.BackClick(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TAtlasTrackerReviewDialog.EditorCancel(Sender: TObject);
begin
  Close;
end;

procedure TAtlasTrackerReviewDialog.DialogClose(Sender: TObject; var Action: TCloseAction);
begin
  Action := caFree;
  FireClosed;
end;

/// <summary>Text des Schritts „Branch gewechselt“ ohne Zeichen davor.</summary>
function SwitchText(const AState: TAtlasReviewState): string;
begin
  case AState.Marks[TAtlasReviewStep.Switched] of
    TAtlasReviewMark.Running:
      Result := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerReviewSwitching, [AState.Branch]);
    TAtlasReviewMark.Done:
      Result := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerReviewSwitched, [AState.Branch]);
    TAtlasReviewMark.Failed:
      Result := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerReviewSwitchFailed, [AState.Branch,
        AState.SwitchError]);
  else
    Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewSwitchWaiting);
  end;
end;

procedure TAtlasTrackerReviewDialog.DialogCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Während des Schreibens bleibt der Dialog offen (höchstens TAtlasTrackerWorkflow.cWriteTimeoutMs).
  CanClose := not FSending;
end;

procedure TAtlasTrackerReviewDialog.FillChoices;
var
  mChoices: TArray<string>;
  mChoice: string;
begin
  mChoices := ResultChoices(FStateRules, FStates, FStateRules.Current);
  FParts.Choice.Items.BeginUpdate;
  try
    FParts.Choice.Items.Clear;
    for mChoice in mChoices do
    begin
      FParts.Choice.Items.Add(mChoice);
    end;
  finally
    FParts.Choice.Items.EndUpdate;
  end;
  FParts.Choice.ItemIndex := 0;
end;

/// <summary>Kommentar aus der Vorlage, solange der Benutzer ihn nicht geändert hat.</summary>
procedure TAtlasTrackerReviewDialog.UpdateComment;
var
  mText: string;
begin
  mText := FRules.Comment(FTemplate, FState);
  if FParts.Locks.CommentWritten or (FParts.Editor.Text <> FPreset) or (mText = FPreset) then
  begin
    Exit;
  end;
  FPreset := mText;
  FParts.Editor.SetText(mText);
end;

procedure TAtlasTrackerReviewDialog.UpdateButtons;
var
  mWaiting: Boolean;
begin
  mWaiting := FState.Marks[TAtlasReviewStep.Switched] = TAtlasReviewMark.Running;
  FParts.Switch.Enabled := not mWaiting and not FSending;
  FParts.Branch.Enabled := FParts.Switch.Visible and FParts.Switch.Enabled;
  FParts.Back.Enabled := FState.CanReturn and not FSending;
  FParts.Later.Enabled := not FSending;
  FParts.Locks.Update;
end;

procedure TAtlasTrackerReviewDialog.FireClosed;
var
  mClosed: TProc<Boolean>;
begin
  // Genau einmal: Danach sind die Ereignisse gelöst.
  mClosed := FEvents.Closed;
  FEvents := Default(TAtlasReviewDialogEvents);
  if Assigned(mClosed) then
  begin
    mClosed(FParts.Back.Enabled and FParts.Back.Checked);
  end;
end;

procedure TAtlasTrackerReviewDialog.ShowState(const AState: TAtlasReviewState);
var
  mStep: TAtlasReviewStep;
begin
  FState := AState;
  for mStep := Low(TAtlasReviewStep) to High(TAtlasReviewStep) do
  begin
    FParts.Steps[mStep].Caption := StepText(AState, mStep, FRules);
    FParts.Steps[mStep].Hint := FParts.Steps[mStep].Caption;
  end;
  if AState.Branch <> '' then
  begin
    FParts.Branch.Text := AState.Branch;
  end;
  FParts.Back.Caption := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerReviewBack, [AState.OwnBranch]);
  UpdateComment;
  UpdateButtons;
end;

procedure TAtlasTrackerReviewDialog.AskBranch(const AChoices: TArray<string>; ANone: Boolean);
var
  mChoice: string;
begin
  FParts.Branch.Items.BeginUpdate;
  try
    FParts.Branch.Items.Clear;
    for mChoice in AChoices do
    begin
      FParts.Branch.Items.Add(mChoice);
    end;
  finally
    FParts.Branch.Items.EndUpdate;
  end;
  if Length(AChoices) > 0 then
  begin
    FParts.Branch.ItemIndex := 0;
  end;
  FParts.Branch.Enabled := True;
  FParts.Switch.Visible := True;
  if ANone then
  begin
    ShowNote(TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerReviewNoBranch, [FState.Key]));
  end
  else
  begin
    ShowNote(TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerReviewChooseBranch, [FState.Key]));
  end;
end;

procedure TAtlasTrackerReviewDialog.SetStates(const AStates: TArray<string>;
  const ARules: TAtlasTrackerStateRules);
begin
  FStates := Copy(AStates);
  FStateRules := ARules;
  FillChoices;
  UpdateButtons;
end;

procedure TAtlasTrackerReviewDialog.ShowNote(const AText: string);
begin
  if AText = '' then
  begin
    FParts.Note.ShowNote('', TAtlasSignalKind.Info);
  end
  else
  begin
    FParts.Note.ShowNote(AText, TAtlasSignalKind.Warn);
  end;
end;

function TAtlasTrackerReviewDialog.Change: TAtlasTrackerWrite;
var
  mIndex: Integer;
  mChoice, mComment: string;
begin
  mIndex := FParts.Choice.ItemIndex - 1;
  mChoice := '';
  if mIndex >= 0 then
  begin
    mChoice := FParts.Choice.Items[FParts.Choice.ItemIndex];
  end;
  mComment := '';
  if not FParts.Locks.CommentWritten then
  begin
    mComment := FParts.Editor.Text;
  end;
  Result := FParts.Locks.Reasons.Allowed(FRules.Change(FStateRules, mIndex, mChoice, mComment));
  Result.Audience := FParts.Editor.Parts.Audience.Audience;
end;

procedure TAtlasTrackerReviewDialog.SendDone(const AResult: TAtlasTrackerWriteResult);
var
  mResult: TAtlasTrackerWriteResult;
begin
  FSending := False;
  if AResult.Succeeded then
  begin
    Close;
    Exit;
  end;
  // Was einmal geschrieben ist, bleibt es, auch wenn erst ein späterer Versuch scheitert.
  FParts.Locks.CommentWritten := FParts.Locks.CommentWritten or AResult.CommentWritten;
  mResult := AResult;
  mResult.CommentWritten := FParts.Locks.CommentWritten;
  ShowNote(FRules.WriteError(FState.Key, mResult));
  UpdateButtons;
end;

class function TAtlasTrackerReviewDialog.ResultChoices(const ARules: TAtlasTrackerStateRules;
  const AStates: TArray<string>; const ACurrent: string): TArray<string>;
var
  mTransition: TAtlasTrackerTransition;
  mState: string;
begin
  Result := TArray<string>.Create(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndKeepState));
  if ARules.StateMachine and (ARules.FieldId <> '') then
  begin
    for mTransition in ARules.Transitions do
    begin
      Result := Result + [TAtlasTrackerTransitions.ChoiceText(mTransition, AStates)];
    end;
    Exit;
  end;
  for mState in AStates do
  begin
    if not SameText(Trim(mState), Trim(ACurrent)) then
    begin
      Result := Result + [mState];
    end;
  end;
end;

class function TAtlasTrackerReviewDialog.StepText(const AState: TAtlasReviewState; AStep: TAtlasReviewStep;
  const ARules: IAtlasReviewRules): string;
var
  mText: string;
begin
  case AStep of
    TAtlasReviewStep.Saved:
      if AState.OwnBranch <> '' then
      begin
        mText := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerReviewSaved, [AState.OwnBranch]);
      end
      else
      begin
        mText := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewSavedNone);
      end;
    TAtlasReviewStep.Switched:
      mText := SwitchText(AState);
    TAtlasReviewStep.Build:
      mText := ARules.BuildText(AState);
  else
    mText := ARules.TestsText(AState);
  end;
  Result := cMarks[AState.Marks[AStep]] + ' ' + mText;
end;

{ TAtlasReviewLocks }

constructor TAtlasReviewLocks.CreateLocks(ADialog: TAtlasTrackerReviewDialog);
begin
  inherited Create(ADialog);
  FDialog := ADialog;
  FReasons := TAtlasTrackerWriteLocks.None;
  FControls := TAtlasControlLocks.Create(Self);
  FComment := TAtlasCommentLock.CreateLock(Self, ADialog.FParts.Editor, ADialog.FParts.CommentLabel);
end;

function TAtlasReviewLocks.CommentReason: string;
begin
  Result := FReasons.Comment;
  if FCommentWritten then
  begin
    Result := '';
  end;
end;

function TAtlasReviewLocks.SendLock: string;
begin
  Result := FReasons.State;
  // Ohne Kommentar und bei „Zustand nicht ändern“ bliebe nichts zu senden.
  if (Result = '') and (FDialog.FParts.Choice.ItemIndex <= 0) then
  begin
    Result := CommentReason;
  end;
end;

procedure TAtlasReviewLocks.UpdateSend;
var
  mParts: TAtlasReviewDialogParts;
  mCaption, mBefore, mReason: string;
begin
  mParts := FDialog.FParts;
  mCaption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewSend);
  if mParts.Back.Enabled and mParts.Back.Checked then
  begin
    mCaption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewSendBack);
  end;
  mReason := SendLock;
  mBefore := FControls.ReasonOf(mParts.Send);
  if mBefore <> '' then
  begin
    // Vor einer neuen Beschriftung lösen: Die Sperre merkt sich die alte und setzt das Schloss nur einmal.
    FControls.Apply(mParts.Send, False, '');
  end;
  mParts.Send.Caption := mCaption;
  FControls.Apply(mParts.Send, not FDialog.FSending, mReason);
  if (mBefore <> '') or (mReason <> '') then
  begin
    // Wie beim Anlegen nach der längeren Beschriftung, damit „Später“ stehen bleibt.
    mParts.Send.Width := (mParts.Send.Parent as TAtlasButtonRow).ButtonWidth(TAtlasControlLocks.LockedCaption(
      TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewSendBack), mReason));
  end;
  // Den Grund aus SendClick nicht stehen lassen, wenn er nicht mehr gilt.
  if (mBefore <> '') and (mBefore <> mReason) and (mParts.Note.Caption = mBefore) then
  begin
    FDialog.ShowNote('');
  end;
end;

procedure TAtlasReviewLocks.Update;
begin
  FControls.Apply(FDialog.FParts.Choice, not FDialog.FSending, FReasons.State);
  FComment.Apply(not FDialog.FSending and not FCommentWritten, CommentReason);
  UpdateSend;
end;

procedure TAtlasReviewLocks.Apply(const ALocks: TAtlasTrackerWriteLocks);
begin
  FReasons := ALocks;
  Update;
end;

{ TAtlasReviewDialogView }

constructor TAtlasReviewDialogView.Create(ADialog: TAtlasTrackerReviewDialog);
var
  mView: TAtlasReviewDialogView;
begin
  inherited Create;
  FDialog := ADialog;
  mView := Self;
  // Das Formular gibt sich nach dem Schließen selbst frei (caFree): danach ist die Ansicht leer.
  ADialog.OnGone :=
    procedure
    begin
      mView.FDialog := nil;
    end;
end;

destructor TAtlasReviewDialogView.Destroy;
begin
  if FDialog <> nil then
  begin
    FDialog.OnGone := nil;
  end;
  inherited;
end;

procedure TAtlasReviewDialogView.Show;
begin
  if FDialog <> nil then
  begin
    FDialog.Show;
  end;
end;

procedure TAtlasReviewDialogView.SetEvents(const AEvents: TAtlasReviewDialogEvents);
begin
  if FDialog <> nil then
  begin
    FDialog.Events := AEvents;
  end;
end;

procedure TAtlasReviewDialogView.ShowState(const AState: TAtlasReviewState);
begin
  if FDialog <> nil then
  begin
    FDialog.ShowState(AState);
  end;
end;

procedure TAtlasReviewDialogView.AskBranch(const AChoices: TArray<string>; ANone: Boolean);
begin
  if FDialog <> nil then
  begin
    FDialog.AskBranch(AChoices, ANone);
  end;
end;

procedure TAtlasReviewDialogView.SetStates(const AStates: TArray<string>; const ARules: TAtlasTrackerStateRules);
begin
  if FDialog <> nil then
  begin
    FDialog.SetStates(AStates, ARules);
  end;
end;

procedure TAtlasReviewDialogView.ShowNote(const AText: string);
begin
  if FDialog <> nil then
  begin
    FDialog.ShowNote(AText);
  end;
end;

procedure TAtlasReviewDialogView.SetLocks(const ALocks: TAtlasTrackerWriteLocks);
begin
  if FDialog <> nil then
  begin
    FDialog.Parts.Locks.Apply(ALocks);
  end;
end;

procedure TAtlasReviewDialogView.Discard;
var
  mDialog: TAtlasTrackerReviewDialog;
begin
  mDialog := FDialog;
  if mDialog = nil then
  begin
    Exit;
  end;
  // Ohne Ereignisse schließen: Closed ruft nicht mehr zurück.
  mDialog.Events := Default(TAtlasReviewDialogEvents);
  mDialog.Free;
end;

{ TAtlasReviewDialogs }

constructor TAtlasReviewDialogs.Create(const ACommentRules: IAtlasCommentRules);
begin
  inherited Create;
  FCommentRules := ACommentRules;
end;

function TAtlasReviewDialogs.NewDialog(const AAsk: TAtlasReviewAsk): TAtlasTrackerReviewDialog;
begin
  Result := TAtlasTrackerReviewDialog.CreateDialog(nil, AAsk.State, AAsk.Rules, AAsk.Template);
  // Kommentar-Editor (#1278) mit eigenem Entwurfsfeld; die Vorlage ist kein Entwurf.
  Result.Parts.Editor.Rules := FCommentRules;
  Result.Parts.Editor.Enhanced := AAsk.Assist <> nil;
  Result.Parts.Editor.Bind(AAsk.Assist);
  Result.Parts.Editor.BindAudience(AAsk.Audience);
  Result.Parts.Locks.Apply(AAsk.Locks);
end;

function TAtlasReviewDialogs.Open(const AAsk: TAtlasReviewAsk): IAtlasReviewDialog;
var
  mDialog: TAtlasTrackerReviewDialog;
begin
  mDialog := NewDialog(AAsk);
  Result := TAtlasReviewDialogView.Create(mDialog);
  mDialog.Show;
end;

end.
