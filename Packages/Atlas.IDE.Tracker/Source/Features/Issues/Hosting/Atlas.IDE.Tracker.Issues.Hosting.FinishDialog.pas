/// <summary>Dialog „#1926 beenden“: Ergebnis der Prüfung vor dem Beenden eines Issues, nicht modal.</summary>
/// <remarks>
/// Dialog der Prüfung beim Beenden (#2053), ohne Open Tools API und nicht modal: Der Ablauf
/// (Atlas.IDE.Tracker.Issues.Internals.IssueFinish) öffnet ihn über IAtlasFinishDialogs und schickt jeden neuen Stand
/// mit ShowResult; bewertet ist er schon (Atlas.IDE.Tracker.Issues.Contract.FinishCheck).
/// - Je Abschnitt eine Zeile mit Zeichen, Überschrift und Stand; offene Punkte der Checkliste und Befunde stehen
///   darunter in einer Liste. Doppelklick oder Enter springt zum Befund, der Dialog bleibt offen.
/// - Die Einschätzung des KI-Anbieters steht zuletzt und mit „?“: Sie ist eine Vermutung, ändert weder Urteil noch
///   Knöpfe und kommt auch dann noch, wenn sonst alles grün ist. Nennt sie eine Stelle, springt ihre Zeile dorthin.
/// - „Jetzt laufen lassen“ startet die betroffenen Tests; es ist frei, wenn welche rot sind oder fehlen.
/// - Alles grün: nur eine Zeile, „Beenden“ ist vorausgewählt. Bei Warnungen heißt der Knopf „Trotzdem beenden“ und
///   ist nicht vorausgewählt: Enter in einer Liste beendet nichts. Solange die Prüfung läuft, ist er gesperrt.
/// - Schließen und Esc antworten wie „Abbrechen“. Vor der Antwort verschwindet der Dialog, denn beim Beenden können
///   weitere Fenster folgen.
/// Die Höhe folgt dem Inhalt.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.FinishDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.ListBox,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck;

type
  /// <summary>Die Steuerelemente des Dialogs (für Tests).</summary>
  TAtlasFinishDialogParts = record
    /// <summary>Eine Zeile für alles.</summary>
    Summary: TAtlasNoteLabel;
    /// <summary>Zeilen der drei Abschnitte.</summary>
    Checklist, Tests, Findings: TAtlasNoteLabel;
    /// <summary>Offene Punkte der Checkliste.</summary>
    OpenItems: TAtlasListBox;
    /// <summary>Befunde in geänderten Zeilen.</summary>
    FindingList: TAtlasListBox;
    /// <summary>Zeile der Einschätzung und ihre Punkte.</summary>
    Guess: TAtlasNoteLabel;
    GuessList: TAtlasListBox;
    /// <summary>„Jetzt laufen lassen“.</summary>
    Run: TButton;
    /// <summary>„Abbrechen“, „Ohne Prüfung beenden“ und „Trotzdem beenden“ bzw. „Beenden“.</summary>
    Cancel, Skip, Finish: TButton;
  end;

  /// <summary>Dialog der Prüfung beim Beenden.</summary>
  TAtlasTrackerFinishDialog = class(TAtlasDialog)
  public const
    /// <summary>Breite des Dialogs bei 96 dpi.</summary>
    cDialogWidth = 560;
    /// <summary>So viele Zeilen zeigt eine Liste ohne Rollen.</summary>
    cVisibleLines = 6;
  private type
    /// <summary>Stelle, zu der eine Listenzeile springt.</summary>
    TPlace = record
      /// <summary>Voller Pfad; '' = keine Stelle.</summary>
      FileName: string;
      /// <summary>Zeile ab 1.</summary>
      Line: Integer;
    end;
  private
    FParts: TAtlasFinishDialogParts;
    FEvents: TAtlasFinishDialogEvents;
    /// <summary>Stellen zu den Zeilen von FParts.FindingList und FParts.GuessList.</summary>
    FFound, FGuessed: TArray<TPlace>;
    /// <summary>Antwort beim Schließen.</summary>
    FDecision: TAtlasFinishDecision;
    FOnGone: TProc;
    /// <summary>Zeile mit einem einzeiligen Text anlegen.</summary>
    function AddLine: TAtlasNoteLabel;
    /// <summary>Knopf „Jetzt laufen lassen“ in der Zeile der Tests anlegen.</summary>
    procedure AddRun(AVisible: Boolean);
    /// <summary>Liste anlegen, deren Zeilen zu einer Stelle springen.</summary>
    function AddPlaceList: TAtlasListBox;
    /// <summary>Knöpfe unten anlegen.</summary>
    procedure AddButtons;
    /// <summary>Text AText mit der Farbe zu AState in ALabel zeigen.</summary>
    class procedure ShowLine(ALabel: TAtlasNoteLabel; const AText: string; AState: TAtlasFinishState); static;
    /// <summary>Zeilen ALines in AList zeigen; ohne Zeilen verschwindet sie. Gleiche Zeilen bleiben unberührt.
    /// </summary>
    procedure ShowLines(AList: TAtlasListBox; const ALines: TArray<string>);
    /// <summary>Höhe der waagerechten Bildlaufleiste von AList; 0, wenn ihre Zeilen in die Breite passen.</summary>
    function ScrollBarHeight(AList: TAtlasListBox): Integer;
    /// <summary>Die Stellen von AResult zu den Zeilen der beiden Listen merken.</summary>
    procedure KeepPlaces(const AResult: TAtlasFinishResult);
    /// <summary>Knöpfe nach dem Urteil AVerdict beschriften und freigeben. Ist es erstmals grün, ist „Beenden“
    /// vorausgewählt, ist es das nicht mehr, wieder „Abbrechen“.</summary>
    procedure ShowButtons(AVerdict: TAtlasFinishVerdict);
    /// <summary>Sichtbare Zeilen untereinander setzen und die Höhe anpassen.</summary>
    procedure Arrange;
    /// <summary>Mit der Antwort ADecision schließen.</summary>
    procedure Decide(ADecision: TAtlasFinishDecision);
    /// <summary>„Jetzt laufen lassen“.</summary>
    procedure RunClick(Sender: TObject);
    /// <summary>„Abbrechen“ und Esc.</summary>
    procedure CancelClick(Sender: TObject);
    /// <summary>„Ohne Prüfung beenden“.</summary>
    procedure SkipClick(Sender: TObject);
    /// <summary>„Trotzdem beenden“ bzw. „Beenden“.</summary>
    procedure FinishClick(Sender: TObject);
    /// <summary>Doppelklick: zur Stelle der gewählten Zeile springen.</summary>
    procedure PlaceDblClick(Sender: TObject);
    /// <summary>Enter: zur Stelle der gewählten Zeile springen.</summary>
    procedure PlaceKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Dialog verbergen, freigeben und die Antwort melden.</summary>
    procedure DialogClose(Sender: TObject; var Action: TCloseAction);
    /// <summary>Antwort genau einmal melden; danach sind die Ereignisse gelöst.</summary>
    procedure FireClosed;
  public
    /// <summary>Dialog mit dem Stand AResult und den Ereignissen AEvents.</summary>
    constructor CreateDialog(AOwner: TComponent; const AResult: TAtlasFinishResult;
      const AEvents: TAtlasFinishDialogEvents);
    destructor Destroy; override;
    /// <summary>Neuen Stand zeigen.</summary>
    procedure ShowResult(const AResult: TAtlasFinishResult);
    /// <summary>Zeile eines Abschnitts, z. B. „✗ Checkliste 3/5 · 2 offen“.</summary>
    class function SectionText(const ASection: TAtlasFinishSection): string; static;
    /// <summary>Steuerelemente.</summary>
    property Parts: TAtlasFinishDialogParts read FParts;
    /// <summary>Beim Freigeben (auch caFree nach dem Schließen) genau einmal.</summary>
    property OnGone: TProc read FOnGone write FOnGone;
  end;

  /// <summary>Der Dialog als IAtlasFinishDialog: nach dem Freigeben des Formulars wirkungslos.</summary>
  TAtlasFinishDialogView = class(TInterfacedObject, IAtlasFinishDialog)
  private
    FDialog: TAtlasTrackerFinishDialog;
    /// <summary>Vom Dialog lösen und ihn herausgeben; nil, wenn er schon weg ist.</summary>
    function Detach: TAtlasTrackerFinishDialog;
  public
    /// <summary>Ansicht des Dialogs ADialog.</summary>
    constructor Create(ADialog: TAtlasTrackerFinishDialog);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure ShowResult(const AResult: TAtlasFinishResult);
    /// <inheritdoc/>
    procedure Discard;
    /// <summary>Dialog; nil, sobald er weg ist.</summary>
    property Dialog: TAtlasTrackerFinishDialog read FDialog;
  end;

  /// <summary>IAtlasFinishDialogs der IDE: öffnet TAtlasTrackerFinishDialog (die Shell setzt ihn in die Views).
  /// </summary>
  TAtlasFinishDialogs = class(TInterfacedObject, IAtlasFinishDialogs)
  public
    /// <inheritdoc/>
    function Open(const AResult: TAtlasFinishResult; const AEvents: TAtlasFinishDialogEvents): IAtlasFinishDialog;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  /// <summary>Höhe einer Zeile und einer Listenzeile bei 96 dpi.</summary>
  cLineHeight = 26;
  cListLine = 16;
  /// <summary>Rahmen einer Liste oben und unten zusammen, Abstand unter ihrem Text rechts.</summary>
  cListFrame = 6;
  cListPadding = 12;
  /// <summary>Zeichen vor den Abschnitten: in Ordnung, Warnung, läuft, nicht geprüft, abgeschaltet, Vermutung.
  /// </summary>
  cMarks: array[TAtlasFinishState] of string = ('✓', '✗', '…', '–', '–', '?');
  /// <summary>Farbe je Stand.</summary>
  cKinds: array[TAtlasFinishState] of TAtlasSignalKind = (TAtlasSignalKind.Info, TAtlasSignalKind.Warn,
    TAtlasSignalKind.Info, TAtlasSignalKind.Warn, TAtlasSignalKind.Info, TAtlasSignalKind.Info);

{ TAtlasTrackerFinishDialog }

constructor TAtlasTrackerFinishDialog.CreateDialog(AOwner: TComponent; const AResult: TAtlasFinishResult;
  const AEvents: TAtlasFinishDialogEvents);
begin
  inherited CreateDialog(AOwner, AResult.Caption, cDialogWidth);
  FEvents := AEvents;
  FDecision := TAtlasFinishDecision.Cancel;
  OnClose := DialogClose;
  FParts.Summary := AddLine;
  FParts.Checklist := AddLine;
  FParts.OpenItems := AddList(cListLine, 0);
  FParts.Tests := AddLine;
  AddRun(Assigned(AEvents.RunTests));
  FParts.Findings := AddLine;
  FParts.FindingList := AddPlaceList;
  FParts.Guess := AddLine;
  FParts.GuessList := AddPlaceList;
  AddButtons;
  ActiveControl := FParts.Cancel;
  ShowResult(AResult);
end;

destructor TAtlasTrackerFinishDialog.Destroy;
var
  mGone: TProc;
begin
  FEvents := Default(TAtlasFinishDialogEvents);
  mGone := FOnGone;
  FOnGone := nil;
  if Assigned(mGone) then
  begin
    mGone();
  end;
  inherited;
end;

function TAtlasTrackerFinishDialog.AddLine: TAtlasNoteLabel;
begin
  Result := AddNote(cLineHeight);
  Result.WordWrap := False;
  Result.Layout := tlCenter;
  Result.ShowAccelChar := False;
  Result.EllipsisPosition := epEndEllipsis;
  Result.ShowHint := True;
end;

procedure TAtlasTrackerFinishDialog.AddRun(AVisible: Boolean);
begin
  FParts.Run := NewTextButton(FParts.Tests.Parent, TAtlasWorkflowStrings.Text(
    TAtlasWorkflowTextId.TrackerFinishRunTests), TAtlasButtonRow.cButtonPadding, 0);
  FParts.Run.Align := alRight;
  FParts.Run.Visible := AVisible;
  FParts.Run.OnClick := RunClick;
end;

function TAtlasTrackerFinishDialog.AddPlaceList: TAtlasListBox;
begin
  Result := AddList(cListLine, 0);
  Result.Hint := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerFinishJump);
  Result.ShowHint := True;
  Result.OnDblClick := PlaceDblClick;
  Result.OnKeyDown := PlaceKeyDown;
  // Sonst klickt Enter in der Liste „Beenden“, sobald das der Default-Knopf ist.
  Result.WantReturn := True;
end;

procedure TAtlasTrackerFinishDialog.AddButtons;
var
  mButtons: TAtlasButtonRow;
begin
  mButtons := AddButtonRow;
  FParts.Cancel := mButtons.AddButton(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndCancel),
    TAtlasButtonKind.Cancel);
  // Nicht modal: Schließen über Decide statt über ModalResult.
  FParts.Cancel.ModalResult := mrNone;
  FParts.Cancel.OnClick := CancelClick;
  FParts.Skip := mButtons.AddButton(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerFinishSkip));
  FParts.Skip.OnClick := SkipClick;
  // Breite nach dem längeren der beiden Texte.
  FParts.Finish := mButtons.AddButton(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerFinishAnyway));
  FParts.Finish.OnClick := FinishClick;
end;

class function TAtlasTrackerFinishDialog.SectionText(const ASection: TAtlasFinishSection): string;
begin
  Result := cMarks[ASection.State] + ' ' + ASection.Title;
  if ASection.Brief <> '' then
  begin
    Result := Result + ' · ' + ASection.Brief;
  end;
end;

class procedure TAtlasTrackerFinishDialog.ShowLine(ALabel: TAtlasNoteLabel; const AText: string;
  AState: TAtlasFinishState);
begin
  ALabel.ShowNote(AText, cKinds[AState]);
  ALabel.Hint := AText;
end;

/// <summary>Stehen in AList genau die Zeilen ALines?</summary>
function SameLines(AList: TAtlasListBox; const ALines: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  Result := AList.Items.Count = Length(ALines);
  mIndex := 0;
  while Result and (mIndex < Length(ALines)) do
  begin
    Result := AList.Items[mIndex] = ALines[mIndex];
    Inc(mIndex);
  end;
end;

function TAtlasTrackerFinishDialog.ScrollBarHeight(AList: TAtlasListBox): Integer;
var
  mRoom: Integer;
begin
  Result := 0;
  mRoom := AList.Width - ScaleValue(cListFrame);
  if AList.Items.Count > cVisibleLines then
  begin
    Dec(mRoom, MulDiv(GetSystemMetrics(SM_CXVSCROLL), CurrentPPI, Screen.PixelsPerInch));
  end;
  if AList.ScrollWidth > mRoom then
  begin
    Result := MulDiv(GetSystemMetrics(SM_CYHSCROLL), CurrentPPI, Screen.PixelsPerInch);
  end;
end;

procedure TAtlasTrackerFinishDialog.ShowLines(AList: TAtlasListBox; const ALines: TArray<string>);
var
  mLine: string;
  mWidth, mRows: Integer;
begin
  AList.Visible := ALines <> nil;
  if SameLines(AList, ALines) then
  begin
    Exit;
  end;
  mWidth := 0;
  AList.Items.BeginUpdate;
  try
    AList.Items.Clear;
    for mLine in ALines do
    begin
      AList.Items.Add(mLine);
      if TextWidth(AList.Font, mLine) > mWidth then
      begin
        mWidth := TextWidth(AList.Font, mLine);
      end;
    end;
  finally
    AList.Items.EndUpdate;
  end;
  // Lange Punkte sind waagerecht erreichbar statt abgeschnitten.
  AList.ScrollWidth := mWidth + ScaleValue(cListPadding);
  mRows := AList.Items.Count;
  if mRows > cVisibleLines then
  begin
    mRows := cVisibleLines;
  end;
  AList.Height := mRows * ScaleValue(cListLine) + ScaleValue(cListFrame) + ScrollBarHeight(AList);
end;

procedure TAtlasTrackerFinishDialog.ShowButtons(AVerdict: TAtlasFinishVerdict);
var
  mPassed, mTurned: Boolean;
begin
  mPassed := AVerdict = TAtlasFinishVerdict.Passed;
  mTurned := mPassed <> FParts.Finish.Default;
  FParts.Skip.Visible := not mPassed;
  FParts.Finish.Enabled := AVerdict <> TAtlasFinishVerdict.Running;
  FParts.Finish.Default := mPassed;
  if mPassed then
  begin
    FParts.Finish.Caption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerFinishNow);
  end
  else
  begin
    FParts.Finish.Caption := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerFinishAnyway);
  end;
  // Nur beim Wechsel: Sonst verlöre die Liste bei jeder Antwort den Fokus.
  if mTurned and mPassed then
  begin
    ActiveControl := FParts.Finish;
  end
  else if mTurned then
  begin
    ActiveControl := FParts.Cancel;
  end;
end;

procedure TAtlasTrackerFinishDialog.Arrange;
var
  mIndex, mTop: Integer;
  mControl: TControl;
begin
  DisableAlign;
  try
    mTop := 0;
    for mIndex := 0 to ControlCount - 1 do
    begin
      mControl := Controls[mIndex];
      if mControl.Visible then
      begin
        // Die VCL reiht alTop nach der Lage: Wieder Gezeigtes gehört zwischen seine Nachbarn.
        mControl.Top := mTop + mControl.Margins.Top;
        mTop := mControl.Top + mControl.Height + mControl.Margins.Bottom;
      end;
    end;
    ClientHeight := mTop;
  finally
    EnableAlign;
  end;
end;

procedure TAtlasTrackerFinishDialog.KeepPlaces(const AResult: TAtlasFinishResult);
var
  mIndex: Integer;
begin
  FFound := nil;
  SetLength(FFound, Length(AResult.Found));
  for mIndex := 0 to High(FFound) do
  begin
    FFound[mIndex].FileName := AResult.Found[mIndex].FileName;
    FFound[mIndex].Line := AResult.Found[mIndex].Line;
  end;
  FGuessed := nil;
  SetLength(FGuessed, Length(AResult.Guesses));
  for mIndex := 0 to High(FGuessed) do
  begin
    FGuessed[mIndex].FileName := AResult.Guesses[mIndex].FileName;
    FGuessed[mIndex].Line := AResult.Guesses[mIndex].Line;
  end;
end;

procedure TAtlasTrackerFinishDialog.ShowResult(const AResult: TAtlasFinishResult);
begin
  Caption := AResult.Caption;
  KeepPlaces(AResult);
  FParts.Summary.Parent.Visible := AResult.Summary <> '';
  if AResult.Verdict = TAtlasFinishVerdict.Passed then
  begin
    ShowLine(FParts.Summary, cMarks[TAtlasFinishState.Ok] + ' ' + AResult.Summary, TAtlasFinishState.Ok);
  end
  else
  begin
    ShowLine(FParts.Summary, AResult.Summary, TAtlasFinishState.Running);
  end;
  FParts.Checklist.Parent.Visible := not AResult.Complete;
  FParts.Tests.Parent.Visible := not AResult.Complete;
  FParts.Findings.Parent.Visible := not AResult.Complete;
  FParts.Guess.Parent.Visible := AResult.Guess.State <> TAtlasFinishState.Off;
  ShowLine(FParts.Checklist, SectionText(AResult.Checklist), AResult.Checklist.State);
  ShowLine(FParts.Tests, SectionText(AResult.Tests), AResult.Tests.State);
  ShowLine(FParts.Findings, SectionText(AResult.Findings), AResult.Findings.State);
  ShowLines(FParts.OpenItems, AResult.Checklist.Lines);
  ShowLines(FParts.FindingList, AResult.Findings.Lines);
  ShowLine(FParts.Guess, SectionText(AResult.Guess), AResult.Guess.State);
  ShowLines(FParts.GuessList, AResult.Guess.Lines);
  FParts.Run.Enabled := AResult.Tests.State = TAtlasFinishState.Warning;
  ShowButtons(AResult.Verdict);
  Arrange;
end;

procedure TAtlasTrackerFinishDialog.Decide(ADecision: TAtlasFinishDecision);
begin
  FDecision := ADecision;
  Close;
end;

procedure TAtlasTrackerFinishDialog.RunClick(Sender: TObject);
begin
  if Assigned(FEvents.RunTests) then
  begin
    FEvents.RunTests();
  end;
end;

procedure TAtlasTrackerFinishDialog.CancelClick(Sender: TObject);
begin
  Decide(TAtlasFinishDecision.Cancel);
end;

procedure TAtlasTrackerFinishDialog.SkipClick(Sender: TObject);
begin
  Decide(TAtlasFinishDecision.Skip);
end;

procedure TAtlasTrackerFinishDialog.FinishClick(Sender: TObject);
begin
  Decide(TAtlasFinishDecision.Finish);
end;

procedure TAtlasTrackerFinishDialog.PlaceDblClick(Sender: TObject);
var
  mPlaces: TArray<TPlace>;
  mIndex: Integer;
begin
  mPlaces := FFound;
  mIndex := FParts.FindingList.ItemIndex;
  if Sender = FParts.GuessList then
  begin
    mPlaces := FGuessed;
    mIndex := FParts.GuessList.ItemIndex;
  end;
  if (mIndex < 0) or (mIndex >= Length(mPlaces)) then
  begin
    Exit;
  end;
  if (mPlaces[mIndex].FileName <> '') and Assigned(FEvents.OpenPlace) then
  begin
    FEvents.OpenPlace(mPlaces[mIndex].FileName, mPlaces[mIndex].Line);
  end;
end;

procedure TAtlasTrackerFinishDialog.PlaceKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    PlaceDblClick(Sender);
  end;
end;

procedure TAtlasTrackerFinishDialog.DialogClose(Sender: TObject; var Action: TCloseAction);
begin
  Action := caFree;
  // Zuerst weg: Beim Beenden folgen weitere Fenster.
  Hide;
  FireClosed;
end;

procedure TAtlasTrackerFinishDialog.FireClosed;
var
  mClosed: TProc<TAtlasFinishDecision>;
begin
  mClosed := FEvents.Closed;
  FEvents := Default(TAtlasFinishDialogEvents);
  if Assigned(mClosed) then
  begin
    mClosed(FDecision);
  end;
end;

{ TAtlasFinishDialogView }

constructor TAtlasFinishDialogView.Create(ADialog: TAtlasTrackerFinishDialog);
var
  mView: TAtlasFinishDialogView;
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

destructor TAtlasFinishDialogView.Destroy;
begin
  // Ohne Ansicht bleibt der Dialog offen, bis der Benutzer ihn schließt.
  Detach;
  inherited;
end;

function TAtlasFinishDialogView.Detach: TAtlasTrackerFinishDialog;
begin
  Result := FDialog;
  FDialog := nil;
  if Result <> nil then
  begin
    Result.OnGone := nil;
  end;
end;

procedure TAtlasFinishDialogView.ShowResult(const AResult: TAtlasFinishResult);
begin
  if FDialog <> nil then
  begin
    FDialog.ShowResult(AResult);
  end;
end;

procedure TAtlasFinishDialogView.Discard;
begin
  // Freigeben statt schließen: So meldet sich Closed nicht.
  Detach.Free;
end;

{ TAtlasFinishDialogs }

function TAtlasFinishDialogs.Open(const AResult: TAtlasFinishResult;
  const AEvents: TAtlasFinishDialogEvents): IAtlasFinishDialog;
var
  mDialog: TAtlasTrackerFinishDialog;
begin
  mDialog := TAtlasTrackerFinishDialog.CreateDialog(nil, AResult, AEvents);
  Result := TAtlasFinishDialogView.Create(mDialog);
  mDialog.Show;
end;

end.
