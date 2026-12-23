/// <summary>Rückfrage beim Ziehen einer Karte im „Atlas-Board“, reine VCL.</summary>
/// <remarks>
/// Rückfrage beim Ziehen einer Karte im „Atlas-Board“ (#1272), reine VCL:
///   ATL-123 → Zur Prüfung?
///   Kommentar (optional, Markdown):
///   [                                   ]
///   [Für alle ▾]
///   [ ] Nicht mehr fragen
///                          [Verschieben] [Abbrechen]
/// Wie der Dialog „Beenden …“ (#1266) mit Kommentarfeld; geschrieben wird erst
/// nach „Verschieben“ in der IDE-Schicht, Fehlertexte kommen aus
/// TAtlasTrackerEndDialog.ErrorText. Strg+Enter verschiebt. Wer den Kommentar sieht, wählt die Klappliste darunter
/// (#2436); ohne Auswahl (GitHub) fehlt sie. Darf der Benutzer nicht kommentieren (#2437), lässt sich das Feld nur
/// lesen, ein Schloss steht vor der Beschriftung und der Grund im Tooltip; verschieben geht weiter.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MoveDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Hosting.AudiencePicker;

type
  TAtlasBoardMoveDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 460;
    cCommentHeight = 110;
  private
    FQuestion: TLabel;
    /// <summary>Beschriftung des Kommentars, gesperrt mit Schloss.</summary>
    FCommentLabel: TLabel;
    FComment: TMemo;
    /// <summary>Wer den Kommentar sieht; nil ohne Auswahl.</summary>
    FAudience: TAtlasAudiencePicker;
    FDontAsk: TCheckBox;
    FMove: TButton;
    FCancel: TButton;
    /// <summary>Strg+Enter verschiebt; im Kommentar ist Enter ein Zeilenumbruch.</summary>
    procedure DialogKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Schalter ACaption in AParent anlegen.</summary>
    function AddButton(AParent: TWinControl; const ACaption: string): TButton;
    /// <summary>AControl als Zeile unter allen bisherigen einhängen; seinen Rand setzt der Aufrufer vorher.</summary>
    procedure AddBelow(AControl: TControl);
    /// <summary>Klappliste zu AChoice anlegen.</summary>
    procedure AddAudience(const AChoice: IAtlasAudienceChoice);
    /// <summary>Kommentar mit Beschriftung unter der Frage anlegen; ALock sperrt ihn mit Grund.</summary>
    procedure AddComment(const ALock: string);
    /// <summary>Schalter anlegen.</summary>
    procedure AddButtons;
  public
    /// <summary>Rückfrage AAsk zum Verschieben.</summary>
    constructor CreateDialog(AOwner: TComponent; const AAsk: TAtlasBoardMoveAsk);
    /// <summary>Kommentar ohne Leerzeilen am Ende; '' = keiner.</summary>
    function Comment: string;
    /// <summary>Modal zeigen; True nach „Verschieben“ mit Kommentar und „Nicht mehr fragen“. Wer den Kommentar sieht,
    /// steht danach in AAsk.Audience (nil = keine Auswahl).</summary>
    class function Execute(const AAsk: TAtlasBoardMoveAsk; out AComment: string; out ADontAsk: Boolean): Boolean;
      static;
    /// <summary>Frage.</summary>
    property QuestionLabel: TLabel read FQuestion;
    /// <summary>Beschriftung des Kommentars.</summary>
    property CommentLabel: TLabel read FCommentLabel;
    /// <summary>Kommentar.</summary>
    property CommentMemo: TMemo read FComment;
    /// <summary>Wer den Kommentar sieht; nil ohne Auswahl.</summary>
    property AudiencePicker: TAtlasAudiencePicker read FAudience;
    /// <summary>Haken „Nicht mehr fragen“.</summary>
    property DontAskCheck: TCheckBox read FDontAsk;
    /// <summary>Schalter Verschieben.</summary>
    property MoveButton: TButton read FMove;
    /// <summary>Schalter Abbrechen.</summary>
    property CancelButton: TButton read FCancel;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Graphics,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Theme.Service;

const
  cGap = 10;
  // Platz links und rechts neben dem Text eines Knopfs.
  cButtonPadding = 32;

{ TAtlasBoardMoveDialog }

constructor TAtlasBoardMoveDialog.CreateDialog(AOwner: TComponent; const AAsk: TAtlasBoardMoveAsk);
begin
  inherited CreateDialog(AOwner, TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMoveTitle), cDialogWidth);
  KeyPreview := True;
  OnKeyDown := DialogKeyDown;

  FQuestion := TAtlasWrapLabel.Create(Self);
  FQuestion.Parent := Self;
  FQuestion.Align := alTop;
  FQuestion.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FQuestion, cGap, cGap, cGap, 0);
  FQuestion.Font.Style := [fsBold];
  FQuestion.Caption := TAtlasBoardStrings.Fmt(TAtlasBoardTextId.BoardMoveQuestion, [AAsk.Key, AAsk.Column]);

  AddComment(AAsk.CommentLock);
  if AAsk.Audience <> nil then
  begin
    AddAudience(AAsk.Audience);
  end;

  FDontAsk := TCheckBox.Create(Self);
  TAtlasControlScaling.SetMargins(FDontAsk, cGap, cGap div 2, cGap, 0);
  AddBelow(FDontAsk);
  FDontAsk.Caption := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMoveDontAsk);

  AddButtons;
  // Größer ziehen: Der Kommentar nimmt die Höhe auf.
  AllowResize(FComment);
  ActiveControl := FComment;
  if AAsk.CommentLock <> '' then
  begin
    ActiveControl := FMove;
  end;
end;

procedure TAtlasBoardMoveDialog.AddComment(const ALock: string);
begin
  FCommentLabel := TLabel.Create(Self);
  FCommentLabel.Parent := Self;
  FCommentLabel.Align := alTop;
  FCommentLabel.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FCommentLabel, cGap, cGap, cGap, 0);
  FCommentLabel.Top := FQuestion.Top + FQuestion.Height + 1;
  FCommentLabel.Caption := TAtlasControlLocks.LockedCaption(TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMoveComment),
    ALock);
  FCommentLabel.Hint := ALock;
  FCommentLabel.ShowHint := ALock <> '';

  FComment := TMemo.Create(Self);
  FComment.Parent := Self;
  FComment.Align := alTop;
  FComment.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FComment, cGap, cGap div 2, cGap, 0);
  FComment.Top := FCommentLabel.Top + FCommentLabel.Height + 1;
  FComment.Height := ScaleValue(cCommentHeight);
  FComment.ScrollBars := ssVertical;
  FComment.WantReturns := True;
  if ALock <> '' then
  begin
    FComment.ReadOnly := True;
    FComment.Hint := ALock;
    FComment.ShowHint := True;
    TAtlasUiTheme.UseFontColor(FComment, clGrayText);
  end;
end;

procedure TAtlasBoardMoveDialog.AddBelow(AControl: TControl);
begin
  // Lage vor Align und Parent wie bei TAtlasDialog.AddRow: Das Fenster besteht schon, mit Top 0 reihte die VCL die
  // Zeile zuoberst ein und schöbe alle anderen nach unten (#3884).
  AControl.Top := NextTop;
  AControl.AlignWithMargins := True;
  AControl.Align := alTop;
  AControl.Parent := Self;
end;

procedure TAtlasBoardMoveDialog.AddAudience(const AChoice: IAtlasAudienceChoice);
var
  mRow: TPanel;
begin
  // Eigene Zeile: Oben angelegt nähme die Klappliste sonst die ganze Breite.
  mRow := TPanel.Create(Self);
  mRow.BevelOuter := bvNone;
  TAtlasControlScaling.SetMargins(mRow, cGap, cGap div 2, cGap, 0);
  AddBelow(mRow);
  FAudience := TAtlasAudiencePicker.CreateIn(Self, mRow);
  FAudience.SetBounds(0, 0, FAudience.Width, FAudience.Height);
  FAudience.Bind(AChoice);
  mRow.Height := FAudience.Height;
end;

procedure TAtlasBoardMoveDialog.DialogKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  // Im Kommentar ist Enter ein Zeilenumbruch; Strg+Enter verschiebt.
  if (Key = VK_RETURN) and (ssCtrl in Shift) then
  begin
    Key := 0;
    ModalResult := mrOk;
  end;
end;

function TAtlasBoardMoveDialog.AddButton(AParent: TWinControl; const ACaption: string): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Width := Canvas.TextWidth(ACaption) + ScaleValue(cButtonPadding);
  Result.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(Result, 0, 0, cGap, 0);
end;

procedure TAtlasBoardMoveDialog.AddButtons;
var
  mButtons: TFlowPanel;
begin
  mButtons := TFlowPanel.Create(Self);
  mButtons.AutoSize := True;
  mButtons.BevelOuter := bvNone;
  TAtlasControlScaling.SetMarginsAll(mButtons, cGap);
  AddBelow(mButtons);
  Canvas.Font := Font;
  FMove := AddButton(mButtons, TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMoveOk));
  FMove.Default := True;
  FMove.ModalResult := mrOk;
  FCancel := AddButton(mButtons, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueDialogCancel));
  FCancel.Cancel := True;
  FCancel.ModalResult := mrCancel;
  ClientHeight := mButtons.Top + mButtons.Height + ScaleValue(cGap);
end;

function TAtlasBoardMoveDialog.Comment: string;
begin
  Result := TrimRight(FComment.Text);
end;

class function TAtlasBoardMoveDialog.Execute(const AAsk: TAtlasBoardMoveAsk; out AComment: string;
  out ADontAsk: Boolean): Boolean;
var
  mDialog: TAtlasBoardMoveDialog;
begin
  mDialog := TAtlasBoardMoveDialog.CreateDialog(nil, AAsk);
  try
    Result := mDialog.ShowModal = mrOk;
    AComment := mDialog.Comment;
    ADontAsk := Result and mDialog.DontAskCheck.Checked;
  finally
    mDialog.Free;
  end;
end;

end.
