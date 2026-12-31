/// <summary>Dialog „1 h 25 min auf ATL-123 buchen?“ (#1267), ohne Open Tools API.</summary>
/// <remarks>
/// - Dauer (gerundet auf issues.timeRounding, als "1:25"; Eingabe auch "85",
///   "1 h 25 min"), Beschreibung (Vorlage: Commit-Betreffe) und je nach
///   Tracker der Arbeitstyp (YouTrack, Liste vom Tracker nachgeladen, Eingabe
///   von Hand) bzw. das Häkchen „Als Kommentar … senden“ (GitHub, Vorgabe aus;
///   ohne Häkchen wird nur lokal als gebucht vermerkt).
/// - Knöpfe Buchen, Später (Esc) und Verwerfen. Gebucht wird nur mit „Buchen“:
///   OnBook bucht im Hintergrund und meldet über BookDone im Hauptthread;
///   solange sind die Knöpfe gesperrt und der Dialog schließt nicht. Fehler
///   stehen im Dialog, nichts wird wiederholt.
/// - SetTrackingOff (Zeiterfassung im YouTrack-Projekt aus): Hinweis, „Buchen“
///   gesperrt, die Zeit bleibt lokal.
/// - SetLock (#2437, Recht fehlt): genauso, dazu Schloss und Tooltip; '' gibt
///   wieder frei. Bei GitHub ist nur das Häkchen gesperrt, solange es aus ist.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.TimeDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.ValueBox,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek;

type
  /// <summary>Die Steuerelemente des Dialogs (für Tests und Nachladen).</summary>
  TAtlasTimeDialogParts = record
    Question: TLabel;
    Duration: TEdit;
    WorkType: TAtlasValueBox;
    Text: TMemo;
    AsComment: TCheckBox;
    Note: TLabel;
    Book: TButton;
    Later: TButton;
    Discard: TButton;
  end;

  TAtlasTrackerTimeDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 480;
    cTextHeight = 90;
  private
    FRequest: TAtlasTimeRequest;
    FParts: TAtlasTimeDialogParts;
    FOnBook: TAtlasTimeBookEvent;
    FIsTrackingOff: TAtlasTimeOffCheck;
    FSending: Boolean;
    FTrackingOff: Boolean;
    FDecision: TAtlasTimeDecision;
    FItem: TAtlasTrackerWorkItem;
    FSent: Boolean;
    /// <summary>Sperrt „Buchen“ bzw. „Als Kommentar senden“ mit Schloss und Tooltip (#2437).</summary>
    FLocks: TAtlasControlLocks;
    /// <summary>Warum das Buchen im Tracker gesperrt ist; '' = frei.</summary>
    FLock: string;
    /// <summary>Zeile für die Dauer AMinutes anlegen.</summary>
    procedure AddDuration(AMinutes: Integer);
    /// <summary>Art der Arbeit und Haken „Als Kommentar“ anlegen.</summary>
    procedure AddKind;
    /// <summary>Beschreibung anlegen.</summary>
    function AddText: TPanel;
    /// <summary>Schalter bei ATop anlegen.</summary>
    procedure AddButtons(ATop: Integer);
    /// <summary>Buchen.</summary>
    procedure BookClick(Sender: TObject);
    /// <summary>Verwerfen.</summary>
    procedure DiscardClick(Sender: TObject);
    /// <summary>Dauer geändert: Frage nachführen.</summary>
    procedure DurationChange(Sender: TObject);
    /// <summary>Während der Buchung nicht schließen.</summary>
    procedure DialogCloseQuery(Sender: TObject; var CanClose: Boolean);
    /// <summary>Buchungszustand AValue setzen.</summary>
    procedure SetBusy(AValue: Boolean);
    /// <summary>„Buchen“, das Häkchen „Als Kommentar senden“ und Enter nach Sperre und Zustand stellen; Sender ist
    /// das umgeschaltete Häkchen, sonst nil.</summary>
    procedure UpdateBook(Sender: TObject);
    /// <summary>Hinweis ohne laufende Buchung und Fehler: Zeiterfassung aus, Grund der Sperre, nur lokal, sonst
    /// keiner.</summary>
    procedure ShowIdle;
    /// <summary>Hinweis AText zeigen, als Fehler in eigener Farbe.</summary>
    procedure ShowNote(const AText: string; AError: Boolean);
  public
    /// <summary>Dialog für die Anfrage ARequest.</summary>
    constructor CreateDialog(AOwner: TComponent; const ARequest: TAtlasTimeRequest);
    /// <summary>Arbeitstypen vom Tracker für die Klappliste.</summary>
    procedure SetWorkTypes(const ATypes: TArray<string>);
    /// <summary>Zeiterfassung im Projekt aus: Hinweis, „Buchen“ gesperrt.</summary>
    procedure SetTrackingOff;
    /// <summary>Erkennt am Fehler des Buchens „Zeiterfassung im Projekt aus“ (wie IsTrackingOff).</summary>
    procedure SetOffCheck(const ACheck: TAtlasTimeOffCheck);
    /// <summary>Grund AReason, warum das Buchen im Tracker gesperrt ist (#2437); '' gibt wieder frei.</summary>
    procedure SetLock(const AReason: string);
    /// <summary>Buchung nach den Feldern; False bei ungültiger Dauer.</summary>
    function Item(out AItem: TAtlasTrackerWorkItem): Boolean;
    /// <summary>Ergebnis von OnBook: gebucht schließt den Dialog, sonst steht der Grund im Dialog.</summary>
    procedure BookDone(const AResult: TAtlasTrackerWriteResult);
    /// <summary>Frage über dem Dialog: „1 h 25 min auf ATL-123 buchen?“.</summary>
    class function QuestionText(const AKey: string; AMinutes: Integer): string; static;
    /// <summary>Modal zeigen; Entscheidung mit der gebuchten Zeit in AItem (gilt bei Booked). APrepare (darf nil
    /// sein) bekommt die Ansicht vor dem Zeigen und lädt Arbeitstypen und Rechte nach.</summary>
    class function Execute(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
      const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision; static;
    /// <summary>Meldet das Buchen.</summary>
    property OnBook: TAtlasTimeBookEvent read FOnBook write FOnBook;
    /// <summary>Prüft, ob die Zeiterfassung beim Tracker aus ist.</summary>
    property IsTrackingOff: TAtlasTimeOffCheck read FIsTrackingOff write FIsTrackingOff;
    /// <summary>Entscheidung des Benutzers.</summary>
    property Decision: TAtlasTimeDecision read FDecision;
    /// <summary>Gebuchte Zeit (gilt mit Decision = Booked).</summary>
    property BookedItem: TAtlasTrackerWorkItem read FItem;
    /// <summary>Beim Tracker gebucht (nicht nur lokal vermerkt).</summary>
    property Sent: Boolean read FSent;
    /// <summary>Wird gebucht?</summary>
    property Sending: Boolean read FSending;
    /// <summary>Ist die Zeiterfassung beim Tracker aus?</summary>
    property TrackingOff: Boolean read FTrackingOff;
    /// <summary>Steuerelemente.</summary>
    property Parts: TAtlasTimeDialogParts read FParts;
  end;

  /// <summary>Der Dialog als IAtlasTimeBookView: nach Forget wirkungslos.</summary>
  TAtlasTimeBookDialogView = class(TInterfacedObject, IAtlasTimeBookView)
  private
    FDialog: TAtlasTrackerTimeDialog;
  public
    /// <summary>Ansicht des Dialogs ADialog.</summary>
    constructor Create(ADialog: TAtlasTrackerTimeDialog);
    /// <inheritdoc/>
    procedure SetWorkTypes(const ATypes: TArray<string>);
    /// <inheritdoc/>
    procedure SetTrackingOff;
    /// <inheritdoc/>
    procedure SetOffCheck(const ACheck: TAtlasTimeOffCheck);
    /// <inheritdoc/>
    procedure SetLock(const AReason: string);
    /// <summary>Den Dialog vergessen, bevor er freigegeben wird: Arbeitstypen und Rechte können danach noch kommen.
    /// </summary>
    procedure Forget;
  end;

  /// <summary>Die Dialoge der Zeiterfassung als Fenster (Buchen, Offene Zeitbuchungen).</summary>
  TAtlasTimeDialogs = class(TInterfacedObject, IAtlasTimeDialogs)
  public
    /// <inheritdoc/>
    function Book(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
      const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision;
    /// <inheritdoc/>
    function ChooseOpen(const AItems: TArray<TAtlasTimeOpen>; const AWeek: TAtlasTimeWeekOpen;
      out AIndex: Integer): TAtlasTimeListAction;
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Scaling,
  Atlas.IDE.Tracker.Issues.Hosting.TimeList,
  Atlas.Text.Durations;

const
  cGap = 8;
  // Platz links und rechts neben dem Text eines Knopfs.
  cButtonPadding = 32;
  cFieldLeft = 120;
  // Höhen der Zeilen (logische Pixel).
  cQuestionRowHeight = 22;
  cFieldRowHeight = 26;
  cLabelRowHeight = 20;
  cNoteRowHeight = 34;
  cDurationWidth = 80;
  cWorkTypeWidth = 240;
  /// <summary>Häkchen mittig zur Zeile.</summary>
  cCheckBoxTop = 3;

{ TAtlasTrackerTimeDialog }

constructor TAtlasTrackerTimeDialog.CreateDialog(AOwner: TComponent; const ARequest: TAtlasTimeRequest);
var
  mRow: TPanel;
  mMinutes: Integer;
begin
  inherited CreateDialog(AOwner, '', cDialogWidth);
  FRequest := ARequest;
  FDecision := TAtlasTimeDecision.Later;
  FItem := TAtlasTrackerWorkItem.Create(0, ARequest.Date, '', '');
  Caption := TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookCaption);
  OnCloseQuery := DialogCloseQuery;
  FLocks := TAtlasControlLocks.Create(Self);
  mMinutes := TTextDurations.Minutes(ARequest.Seconds, ARequest.Rounding);

  mRow := AddRow(cQuestionRowHeight);
  FParts.Question := AddLabel(mRow, QuestionText(ARequest.Key, mMinutes));
  FParts.Question.Font.Style := [fsBold];
  AddDuration(mMinutes);
  AddKind;
  mRow := AddText;
  AddButtons(mRow.Top + mRow.Height + 1);
  // Größer ziehen: Arbeitstyp wird breiter, die Beschreibung nimmt die Höhe auf.
  FitRight(FParts.WorkType);
  AllowResize(FParts.Text);
  ActiveControl := FParts.Duration;
end;

procedure TAtlasTrackerTimeDialog.AddDuration(AMinutes: Integer);
var
  mRow: TPanel;
begin
  mRow := AddRow(cFieldRowHeight);
  AddLabel(mRow, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookDuration));
  FParts.Duration := TEdit.Create(Self);
  FParts.Duration.Parent := mRow;
  FParts.Duration.Left := ScaleValue(cFieldLeft);
  FParts.Duration.Top := 0;
  FParts.Duration.Width := ScaleValue(cDurationWidth);
  FParts.Duration.Text := TTextDurations.ClockText(Int64(AMinutes) * 60);
  FParts.Duration.OnChange := DurationChange;
end;

/// <summary>Arbeitstyp (YouTrack) bzw. Häkchen „Als Kommentar senden“ (GitHub, Vorgabe aus).</summary>
procedure TAtlasTrackerTimeDialog.AddKind;
var
  mRow: TPanel;
begin
  FParts.WorkType := TAtlasValueBox.Create(Self);
  FParts.AsComment := TCheckBox.Create(Self);
  mRow := AddRow(cFieldRowHeight);
  if FRequest.Mode = TAtlasTimeBookMode.WorkItem then
  begin
    AddLabel(mRow, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookWorkType));
    FParts.WorkType.Parent := mRow;
    FParts.WorkType.Left := ScaleValue(cFieldLeft);
    FParts.WorkType.Top := 0;
    FParts.WorkType.Width := ScaleValue(cWorkTypeWidth);
  end
  else
  begin
    FParts.AsComment.Parent := mRow;
    FParts.AsComment.Caption := TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookAsComment);
    FParts.AsComment.Left := 0;
    FParts.AsComment.Top := ScaleValue(cCheckBoxTop);
    FParts.AsComment.Width := ScaleValue(cDialogWidth - 2 * cGap);
    FParts.AsComment.Checked := False;
    FParts.AsComment.OnClick := UpdateBook;
  end;
end;

/// <summary>Beschreibung und darunter die Zeile für Hinweise; liefert die Hinweiszeile.</summary>
function TAtlasTrackerTimeDialog.AddText: TPanel;
var
  mRow: TPanel;
begin
  mRow := AddRow(cLabelRowHeight);
  AddLabel(mRow, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookText));
  FParts.Text := TMemo.Create(Self);
  FParts.Text.Parent := Self;
  FParts.Text.Align := alTop;
  FParts.Text.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FParts.Text, cGap, cGap div 2, cGap, 0);
  FParts.Text.Top := mRow.Top + mRow.Height + 1;
  FParts.Text.Height := ScaleValue(cTextHeight);
  FParts.Text.ScrollBars := ssVertical;
  FParts.Text.WantReturns := True;
  FParts.Text.Text := AdjustLineBreaks(FRequest.Text, tlbsCRLF);

  Result := AddRow(cNoteRowHeight);
  Result.Top := FParts.Text.Top + FParts.Text.Height + 1;
  FParts.Note := TAtlasWrapLabel.Create(Self);
  FParts.Note.Parent := Result;
  FParts.Note.Align := alClient;
  FParts.Note.Caption := '';
  ShowIdle;
end;

procedure TAtlasTrackerTimeDialog.AddButtons(ATop: Integer);
var
  mButtons: TFlowPanel;
begin
  mButtons := TFlowPanel.Create(Self);
  mButtons.Parent := Self;
  mButtons.Align := alTop;
  mButtons.AutoSize := True;
  mButtons.BevelOuter := bvNone;
  mButtons.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(mButtons, cGap);
  mButtons.Top := ATop;
  FParts.Book := NewTextButton(mButtons, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookBook), cButtonPadding, cGap);
  FParts.Book.OnClick := BookClick;
  FParts.Book.Default := True;
  FParts.Later := NewTextButton(mButtons, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookLater), cButtonPadding, cGap);
  FParts.Later.ModalResult := mrCancel;
  FParts.Later.Cancel := True;
  FParts.Discard := NewTextButton(mButtons, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookDiscard),
    cButtonPadding, cGap);
  FParts.Discard.OnClick := DiscardClick;
  ClientHeight := mButtons.Top + mButtons.Height + ScaleValue(cGap);
end;

procedure TAtlasTrackerTimeDialog.BookClick(Sender: TObject);
var
  mDialog: TAtlasTrackerTimeDialog;
begin
  if FSending or FTrackingOff or (FLocks.ReasonOf(FParts.Book) <> '') then
  begin
    Exit;
  end;
  if not Item(FItem) then
  begin
    ShowNote(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookInvalid), True);
    Exit;
  end;
  // GitHub ohne Häkchen bzw. ohne Buchungsweg: nur lokal als gebucht vermerken.
  if ((FRequest.Mode = TAtlasTimeBookMode.Comment) and not FParts.AsComment.Checked) or not Assigned(FOnBook) then
  begin
    FDecision := TAtlasTimeDecision.Booked;
    ModalResult := mrOk;
    Exit;
  end;
  ShowNote(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookSending), False);
  SetBusy(True);
  mDialog := Self;
  FOnBook(FItem,
    procedure(const AResult: TAtlasTrackerWriteResult)
    begin
      mDialog.BookDone(AResult);
    end);
end;

procedure TAtlasTrackerTimeDialog.DiscardClick(Sender: TObject);
begin
  if FSending then
  begin
    Exit;
  end;
  FDecision := TAtlasTimeDecision.Discarded;
  ModalResult := mrAbort;
end;

procedure TAtlasTrackerTimeDialog.DurationChange(Sender: TObject);
var
  mMinutes: Integer;
begin
  // Die Frage folgt der eingegebenen Dauer.
  if TTextDurations.ParseDuration(FParts.Duration.Text, mMinutes) then
  begin
    FParts.Question.Caption := QuestionText(FRequest.Key, mMinutes);
  end;
end;

procedure TAtlasTrackerTimeDialog.DialogCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Während der Buchung nicht schließen: Das Ergebnis kommt noch an diesen Dialog.
  CanClose := not FSending;
end;

procedure TAtlasTrackerTimeDialog.SetBusy(AValue: Boolean);
begin
  FSending := AValue;
  FParts.Duration.ReadOnly := AValue;
  FParts.WorkType.Enabled := not AValue;
  FParts.Text.ReadOnly := AValue;
  UpdateBook(nil);
  FParts.Later.Enabled := not AValue;
  FParts.Discard.Enabled := not AValue;
end;

procedure TAtlasTrackerTimeDialog.UpdateBook(Sender: TObject);
var
  mBook, mBox: string;
begin
  mBook := FLock;
  mBox := '';
  // Ohne Häkchen wird die Zeit nur lokal vermerkt: Dann ist nur das Häkchen gesperrt. Mit Häkchen bleibt es
  // bedienbar, damit nichts still nur lokal landet.
  if (FRequest.Mode = TAtlasTimeBookMode.Comment) and not FParts.AsComment.Checked then
  begin
    mBook := '';
    mBox := FLock;
  end;
  FLocks.Apply(FParts.Book, not FSending and not FTrackingOff, mBook);
  FLocks.Apply(FParts.AsComment, not FSending, mBox);
  FParts.Later.Default := FTrackingOff or (mBook <> '');
  FParts.Book.Default := not FParts.Later.Default;
  if (Sender <> nil) and (FLock <> '') then
  begin
    ShowIdle;
  end;
end;

procedure TAtlasTrackerTimeDialog.ShowIdle;
var
  mNote: string;
begin
  mNote := FLocks.ReasonOf(FParts.Book);
  if FTrackingOff then
  begin
    mNote := TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookOff);
  end
  else if (mNote = '') and (FRequest.Mode = TAtlasTimeBookMode.Comment) then
  begin
    mNote := TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookLocalOnly);
  end;
  ShowNote(mNote, False);
end;

procedure TAtlasTrackerTimeDialog.ShowNote(const AText: string; AError: Boolean);
begin
  // Mit seFont übergeht der Stil Font.Color: Fehler zeichnen ihre Farbe selbst.
  if AError then
  begin
    FParts.Note.StyleElements := FParts.Note.StyleElements - [seFont];
    FParts.Note.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  end
  else
  begin
    TAtlasUiTheme.UseFontColor(FParts.Note, clDefault);
  end;
  FParts.Note.Caption := AText;
end;

procedure TAtlasTrackerTimeDialog.SetWorkTypes(const ATypes: TArray<string>);
begin
  FParts.WorkType.SetValues(ATypes);
end;

procedure TAtlasTrackerTimeDialog.SetTrackingOff;
begin
  FTrackingOff := True;
  UpdateBook(nil);
  ShowIdle;
end;

function TAtlasTrackerTimeDialog.Item(out AItem: TAtlasTrackerWorkItem): Boolean;
var
  mMinutes: Integer;
  mType: string;
begin
  Result := TTextDurations.ParseDuration(FParts.Duration.Text, mMinutes);
  mType := '';
  if FRequest.Mode = TAtlasTimeBookMode.WorkItem then
  begin
    mType := FParts.WorkType.Value;
  end;
  AItem := TAtlasTrackerWorkItem.Create(mMinutes, FRequest.Date, mType,
    Trim(StringReplace(FParts.Text.Text, #13#10, #10, [rfReplaceAll])));
end;

procedure TAtlasTrackerTimeDialog.BookDone(const AResult: TAtlasTrackerWriteResult);
begin
  SetBusy(False);
  if AResult.Succeeded then
  begin
    FSent := True;
    FDecision := TAtlasTimeDecision.Booked;
    FParts.Note.Caption := '';
    ModalResult := mrOk;
    Exit;
  end;
  if Assigned(FIsTrackingOff) and FIsTrackingOff(AResult) then
  begin
    SetTrackingOff;
    Exit;
  end;
  // Kein neuer Versuch von selbst; den Text liefert der Aufrufer.
  if Assigned(FRequest.ErrorText) then
  begin
    ShowNote(FRequest.ErrorText(AResult), True);
  end
  else
  begin
    ShowNote('', True);
  end;
end;

procedure TAtlasTrackerTimeDialog.SetOffCheck(const ACheck: TAtlasTimeOffCheck);
begin
  FIsTrackingOff := ACheck;
end;

procedure TAtlasTrackerTimeDialog.SetLock(const AReason: string);
begin
  // Unverändert: Eine Fehlerzeile bleibt stehen.
  if AReason = FLock then
  begin
    Exit;
  end;
  FLock := AReason;
  UpdateBook(nil);
  if not FSending then
  begin
    ShowIdle;
  end;
end;

class function TAtlasTrackerTimeDialog.QuestionText(const AKey: string; AMinutes: Integer): string;
begin
  Result := TAtlasTimeStrings.Fmt(TAtlasTimeTextId.TimeBookQuestion,
    [TTextDurations.DurationText(AMinutes), AKey]);
end;

class function TAtlasTrackerTimeDialog.Execute(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
  const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision;
var
  mDialog: TAtlasTrackerTimeDialog;
  mView: TAtlasTimeBookDialogView;
  mHold: IAtlasTimeBookView;
begin
  mDialog := TAtlasTrackerTimeDialog.CreateDialog(nil, ARequest);
  try
    mDialog.OnBook := AOnBook;
    mView := TAtlasTimeBookDialogView.Create(mDialog);
    mHold := mView;
    try
      if Assigned(APrepare) then
      begin
        APrepare(mHold);
      end;
      mDialog.ShowModal;
    finally
      mView.Forget;
    end;
    Result := mDialog.Decision;
    AItem := mDialog.BookedItem;
  finally
    mDialog.Free;
  end;
end;

{ TAtlasTimeBookDialogView }

constructor TAtlasTimeBookDialogView.Create(ADialog: TAtlasTrackerTimeDialog);
begin
  inherited Create;
  FDialog := ADialog;
end;

procedure TAtlasTimeBookDialogView.Forget;
begin
  FDialog := nil;
end;

procedure TAtlasTimeBookDialogView.SetWorkTypes(const ATypes: TArray<string>);
begin
  if FDialog <> nil then
  begin
    FDialog.SetWorkTypes(ATypes);
  end;
end;

procedure TAtlasTimeBookDialogView.SetTrackingOff;
begin
  if FDialog <> nil then
  begin
    FDialog.SetTrackingOff;
  end;
end;

procedure TAtlasTimeBookDialogView.SetOffCheck(const ACheck: TAtlasTimeOffCheck);
begin
  if FDialog <> nil then
  begin
    FDialog.SetOffCheck(ACheck);
  end;
end;

procedure TAtlasTimeBookDialogView.SetLock(const AReason: string);
begin
  if FDialog <> nil then
  begin
    FDialog.SetLock(AReason);
  end;
end;

{ TAtlasTimeDialogs }

function TAtlasTimeDialogs.Book(const ARequest: TAtlasTimeRequest; const AOnBook: TAtlasTimeBookEvent;
  const APrepare: TAtlasTimeBookPrepared; out AItem: TAtlasTrackerWorkItem): TAtlasTimeDecision;
begin
  Result := TAtlasTrackerTimeDialog.Execute(ARequest, AOnBook, APrepare, AItem);
end;

function TAtlasTimeDialogs.ChooseOpen(const AItems: TArray<TAtlasTimeOpen>; const AWeek: TAtlasTimeWeekOpen;
  out AIndex: Integer): TAtlasTimeListAction;
begin
  Result := TAtlasTrackerTimeListDialog.Execute(AItems, AWeek, AIndex);
end;

end.
