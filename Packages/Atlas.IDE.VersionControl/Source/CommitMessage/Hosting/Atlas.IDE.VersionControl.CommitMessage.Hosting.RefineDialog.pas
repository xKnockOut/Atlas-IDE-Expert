/// <summary>Dialog „Commit-Nachricht verfeinern“ (#2587): Vorlage oben, Text des KI-Anbieters darunter.</summary>
/// <remarks>
/// Gesendet wird erst mit „Verfeinern“; der Hinweis nennt vorher den Anbieter. Der verfeinerte Text lässt sich ändern,
/// ersetzt wird die Vorlage erst mit „Übernehmen“ (auch Strg+Enter im Feld). Schließen bricht eine laufende Anfrage ab,
/// danach kommt keine Antwort mehr. Anfrage und Antwort rechnet IAtlasCommitMessagePlan.</remarks>
unit Atlas.IDE.VersionControl.CommitMessage.Hosting.RefineDialog;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.VersionControl.CommitMessage.Contract,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Dialog zum Verfeinern einer Commit-Nachricht.</summary>
  TAtlasCommitRefineDialog = class(TAtlasDialog)
  private type
    /// <summary>Steuerelemente des Dialogs.</summary>
    TParts = record
      Draft: TMemo;
      Refined: TMemo;
      Status: TAtlasNoteLabel;
      Run: TButton;
      Accept: TButton;
      Cancel: TButton;
    end;
  private
    FParts: TParts;
    FPlan: IAtlasCommitMessagePlan;
    FAi: IAtlasAiText;
    /// <summary>Anfrage mit der Vorlage; geht erst mit „Verfeinern“ hinaus.</summary>
    FRequest: TAtlasAiTextRequest;
    /// <summary>Anfrage läuft; FTicket nennt sie dem Anbieter.</summary>
    FRunning: Boolean;
    FTicket: Integer;
    /// <summary>Überschrift ACaption und darunter ein mehrzeiliges Feld mit Höhe AHeight96.</summary>
    function AddText(const ACaption: string; AHeight96: Integer): TMemo;
    /// <summary>Hinweis auf den Anbieter; bricht um.</summary>
    procedure AddHint;
    /// <summary>„Verfeinern“, „Übernehmen“ und „Abbrechen“.</summary>
    procedure AddButtons;
    /// <summary>„Verfeinern“ geklickt.</summary>
    procedure RunClick(Sender: TObject);
    /// <summary>Text geändert: „Übernehmen“ nur mit Text.</summary>
    procedure RefinedChange(Sender: TObject);
    /// <summary>Antwort AResult des Anbieters zeigen.</summary>
    procedure Done(const AResult: TAtlasAiTextResult);
    /// <summary>Bricht eine laufende Anfrage ab.</summary>
    procedure StopRequest;
  public
    /// <summary>Dialog zur Anfrage ARequest (IAtlasCommitMessagePlan.RefineRequest); ihre Aufgabe ist die Vorlage.
    /// </summary>
    constructor CreateDialog(AOwner: TComponent; const APlan: IAtlasCommitMessagePlan; const AAi: IAtlasAiText;
      const ARequest: TAtlasAiTextRequest);
    destructor Destroy; override;
    /// <summary>Schickt die Vorlage an den Anbieter; nichts, solange eine Anfrage läuft.</summary>
    procedure Refine;
    /// <summary>Zeigt den Dialog; True nach „Übernehmen“, AText ist dann die verfeinerte Nachricht.</summary>
    class function Execute(const APlan: IAtlasCommitMessagePlan; const AAi: IAtlasAiText;
      const ARequest: TAtlasAiTextRequest; out AText: string): Boolean; static;
    /// <summary>Vorlage, nur lesbar.</summary>
    property DraftMemo: TMemo read FParts.Draft;
    /// <summary>Verfeinerte Nachricht, änderbar.</summary>
    property RefinedMemo: TMemo read FParts.Refined;
    /// <summary>Stand der Anfrage oder Fehler.</summary>
    property StatusLabel: TAtlasNoteLabel read FParts.Status;
    /// <summary>Knopf „Verfeinern“.</summary>
    property RunButton: TButton read FParts.Run;
    /// <summary>Knopf „Übernehmen“.</summary>
    property AcceptButton: TButton read FParts.Accept;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.Texts;

const
  /// <summary>Innenbreite des Dialogs und Höhen der Zeilen, logische Pixel.</summary>
  cDialogWidth = 600;
  cHeaderHeight = 20;
  cDraftHeight = 130;
  cRefinedHeight = 170;
  cHintHeight = 32;
  cStatusHeight = 20;

/// <summary>Meldung zu einer Antwort ohne Text; '' bei Ok.</summary>
function ProblemText(const AResult: TAtlasAiTextResult): string;
begin
  case AResult.Status of
    TAtlasAiTextStatus.Cancelled:
      Result := TAtlasCommitMessageTexts.Text(TAtlasCommitMessageTextId.RefineCancelled);
    TAtlasAiTextStatus.NotReady:
      Result := TAtlasCommitMessageTexts.Text(TAtlasCommitMessageTextId.RefineNotReady);
    TAtlasAiTextStatus.Failed:
      Result := TAtlasCommitMessageTexts.Fmt(TAtlasCommitMessageTextId.RefineFailed, [AResult.Error]);
  else
    Result := '';
  end;
end;

{ TAtlasCommitRefineDialog }

constructor TAtlasCommitRefineDialog.CreateDialog(AOwner: TComponent; const APlan: IAtlasCommitMessagePlan;
  const AAi: IAtlasAiText; const ARequest: TAtlasAiTextRequest);
begin
  inherited CreateDialog(AOwner, TAtlasCommitMessageTexts.Text(TAtlasCommitMessageTextId.RefineTitle), cDialogWidth);
  FPlan := APlan;
  FAi := AAi;
  FRequest := ARequest;
  FParts.Draft := AddText(TAtlasCommitMessageTexts.Text(TAtlasCommitMessageTextId.RefineDraft), cDraftHeight);
  FParts.Draft.ReadOnly := True;
  FParts.Draft.Text := ARequest.Task;
  FParts.Refined := AddText(TAtlasCommitMessageTexts.Text(TAtlasCommitMessageTextId.RefineResult), cRefinedHeight);
  FParts.Refined.OnChange := RefinedChange;
  AcceptOnCtrlEnter(FParts.Refined,
    procedure
    begin
      if FParts.Accept.Enabled then
      begin
        ModalResult := mrOk;
      end;
    end);
  FParts.Status := AddNote(cStatusHeight);
  AddHint;
  AddButtons;
  FitHeight;
  AllowResize(FParts.Refined);
  ActiveControl := FParts.Run;
end;

destructor TAtlasCommitRefineDialog.Destroy;
begin
  StopRequest;
  inherited Destroy;
end;

function TAtlasCommitRefineDialog.AddText(const ACaption: string; AHeight96: Integer): TMemo;
begin
  AddLabel(AddRow(cHeaderHeight), ACaption);
  Result := TMemo.Create(Self);
  // Lage vor Align und Parent, sonst reiht die VCL das Feld über den Zeilen ein (wie TAtlasDialog.AddRow).
  Result.Top := NextTop;
  Result.Height := ScaleValue(AHeight96);
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(ScaleValue(cRowGap), 0, ScaleValue(cRowGap), 0);
  Result.Align := alTop;
  Result.Parent := Self;
  Result.ScrollBars := TScrollStyle.ssVertical;
end;

procedure TAtlasCommitRefineDialog.AddHint;
var
  mLabel: TAtlasWrapLabel;
begin
  mLabel := TAtlasWrapLabel.Create(Self);
  mLabel.Parent := AddRow(cHintHeight);
  mLabel.Align := alClient;
  mLabel.ShowAccelChar := False;
  mLabel.Caption := TAtlasCommitMessageTexts.Fmt(TAtlasCommitMessageTextId.RefineNote, [FAi.ProviderName]);
end;

procedure TAtlasCommitRefineDialog.AddButtons;
var
  mButtons: TAtlasButtonRow;
begin
  mButtons := AddButtonRow;
  FParts.Run := mButtons.AddButton(TAtlasCommitMessageTexts.Text(TAtlasCommitMessageTextId.RefineRun),
    TAtlasButtonKind.Default);
  FParts.Run.ModalResult := mrNone;
  FParts.Run.OnClick := RunClick;
  FParts.Accept := mButtons.AddButton(TAtlasCommitMessageTexts.Text(TAtlasCommitMessageTextId.RefineAccept));
  FParts.Accept.ModalResult := mrOk;
  FParts.Accept.Enabled := False;
  FParts.Cancel := mButtons.AddButton(TAtlasStrings.Text(TAtlasTextId.ProjectSettingsCancel),
    TAtlasButtonKind.Cancel);
end;

procedure TAtlasCommitRefineDialog.RunClick(Sender: TObject);
begin
  Refine;
end;

procedure TAtlasCommitRefineDialog.RefinedChange(Sender: TObject);
begin
  FParts.Accept.Enabled := not FRunning and (Trim(FParts.Refined.Text) <> '');
end;

procedure TAtlasCommitRefineDialog.Refine;
begin
  if FRunning then
  begin
    Exit;
  end;
  FRunning := True;
  FParts.Run.Enabled := False;
  FParts.Accept.Enabled := False;
  FParts.Status.ShowNote(TAtlasCommitMessageTexts.Text(TAtlasCommitMessageTextId.RefineRunning),
    TAtlasSignalKind.Idle);
  FTicket := FAi.Ask(FRequest, Done);
end;

procedure TAtlasCommitRefineDialog.Done(const AResult: TAtlasAiTextResult);
var
  mText, mProblem: string;
begin
  FRunning := False;
  FParts.Run.Enabled := True;
  mProblem := ProblemText(AResult);
  mText := FPlan.Refined(AResult.Text);
  if (mProblem = '') and (mText = '') then
  begin
    mProblem := TAtlasCommitMessageTexts.Text(TAtlasCommitMessageTextId.RefineEmpty);
  end;
  FParts.Status.ShowNote(mProblem, TAtlasSignalKind.Error);
  if mProblem = '' then
  begin
    FParts.Refined.Text := mText;
  end;
  RefinedChange(nil);
end;

procedure TAtlasCommitRefineDialog.StopRequest;
begin
  if FRunning and (FAi <> nil) then
  begin
    FRunning := False;
    FAi.Cancel(FTicket);
  end;
end;

class function TAtlasCommitRefineDialog.Execute(const APlan: IAtlasCommitMessagePlan; const AAi: IAtlasAiText;
  const ARequest: TAtlasAiTextRequest; out AText: string): Boolean;
var
  mDialog: TAtlasCommitRefineDialog;
begin
  AText := '';
  mDialog := TAtlasCommitRefineDialog.CreateDialog(nil, APlan, AAi, ARequest);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      AText := mDialog.RefinedMemo.Text;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
