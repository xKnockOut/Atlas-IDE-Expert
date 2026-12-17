/// <summary>Rückfrage beim Ziehen einer Karte im „Atlas-Board“, reine VCL.</summary>
/// <remarks>
/// Rückfrage beim Ziehen einer Karte im „Atlas-Board“ (#1272), reine VCL:
///   ATL-123 → Zur Prüfung?
///   Kommentar (optional, Markdown):
///   [                                   ]
///   [ ] Nicht mehr fragen
///                          [Verschieben] [Abbrechen]
/// Wie der Dialog „Beenden …“ (#1266) mit Kommentarfeld; geschrieben wird erst
/// nach „Verschieben“ in der IDE-Schicht, Fehlertexte kommen aus
/// TAtlasTrackerEndDialog.ErrorText. Strg+Enter verschiebt.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MoveDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasBoardMoveDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 460;
    cCommentHeight = 110;
  private
    FQuestion: TLabel;
    FComment: TMemo;
    FDontAsk: TCheckBox;
    FMove: TButton;
    FCancel: TButton;
    /// <summary>Strg+Enter verschiebt; im Kommentar ist Enter ein Zeilenumbruch.</summary>
    procedure DialogKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Schalter ACaption in AParent anlegen.</summary>
    function AddButton(AParent: TWinControl; const ACaption: string): TButton;
    /// <summary>Schalter bei ATop anlegen.</summary>
    procedure AddButtons(ATop: Integer);
  public
    /// <summary>Rückfrage zum Verschieben von AKey in die Spalte AColumn.</summary>
    constructor CreateDialog(AOwner: TComponent; const AKey, AColumn: string);
    /// <summary>Kommentar ohne Leerzeilen am Ende; '' = keiner.</summary>
    function Comment: string;
    /// <summary>Modal zeigen; True nach „Verschieben“ mit Kommentar und „Nicht mehr fragen“.</summary>
    class function Execute(const AKey, AColumn: string; out AComment: string; out ADontAsk: Boolean): Boolean;
      static;
    /// <summary>Frage.</summary>
    property QuestionLabel: TLabel read FQuestion;
    /// <summary>Kommentar.</summary>
    property CommentMemo: TMemo read FComment;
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
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 10;
  // Platz links und rechts neben dem Text eines Knopfs.
  cButtonPadding = 32;

{ TAtlasBoardMoveDialog }

constructor TAtlasBoardMoveDialog.CreateDialog(AOwner: TComponent; const AKey, AColumn: string);
var
  mLabel: TLabel;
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
  FQuestion.Caption := TAtlasBoardStrings.Fmt(TAtlasBoardTextId.BoardMoveQuestion, [AKey, AColumn]);

  mLabel := TLabel.Create(Self);
  mLabel.Parent := Self;
  mLabel.Align := alTop;
  mLabel.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(mLabel, cGap, cGap, cGap, 0);
  mLabel.Top := FQuestion.Top + FQuestion.Height + 1;
  mLabel.Caption := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMoveComment);

  FComment := TMemo.Create(Self);
  FComment.Parent := Self;
  FComment.Align := alTop;
  FComment.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FComment, cGap, cGap div 2, cGap, 0);
  FComment.Top := mLabel.Top + mLabel.Height + 1;
  FComment.Height := ScaleValue(cCommentHeight);
  FComment.ScrollBars := ssVertical;
  FComment.WantReturns := True;

  FDontAsk := TCheckBox.Create(Self);
  FDontAsk.Parent := Self;
  FDontAsk.Align := alTop;
  FDontAsk.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FDontAsk, cGap, cGap div 2, cGap, 0);
  FDontAsk.Top := FComment.Top + FComment.Height + 1;
  FDontAsk.Caption := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMoveDontAsk);

  AddButtons(FDontAsk.Top + FDontAsk.Height + 1);
  // Größer ziehen: Der Kommentar nimmt die Höhe auf.
  AllowResize(FComment);
  ActiveControl := FComment;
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

procedure TAtlasBoardMoveDialog.AddButtons(ATop: Integer);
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

class function TAtlasBoardMoveDialog.Execute(const AKey, AColumn: string; out AComment: string;
  out ADontAsk: Boolean): Boolean;
var
  mDialog: TAtlasBoardMoveDialog;
begin
  mDialog := TAtlasBoardMoveDialog.CreateDialog(nil, AKey, AColumn);
  try
    Result := mDialog.ShowModal = mrOk;
    AComment := mDialog.Comment;
    ADontAsk := Result and mDialog.DontAskCheck.Checked;
  finally
    mDialog.Free;
  end;
end;

end.
