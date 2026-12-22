/// <summary>Modaler Dialog „Minimalfall“ zu einer Regellücke (VCL, im Code gebaut): der verkleinerte Fall und der
/// Issue-Entwurf damit.</summary>
/// <remarks>
/// Modaler Dialog „Minimalfall“ (#3933), reine VCL, im Code gebaut: oben der Hinweis, dass der Fall ungeprüft ist (den
/// Delphi-Compiler kann Atlas nicht fragen), darunter seine Größe und der Quelltext. „Issue-Entwurf mit Fall kopieren“
/// hängt den Fall, wie er im Feld steht, an den Entwurf der Gruppe; ändern und kürzen darf man ihn dort. Nichts wird
/// gesendet.</remarks>
unit Atlas.IDE.Build.RuleGaps.Hosting.CaseDialog;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Build.RuleGaps.Contract;

type
  TAtlasRuleGapCaseDialog = class(TAtlasDialog)
  private
    FGroup: TAtlasRuleGapGroup;
    FServices: TAtlasRuleGapServices;
    FNote: TAtlasNoteLabel;
    FStatus: TAtlasNoteLabel;
    FCase: TMemo;
    FCopy: TButton;
    /// <summary>Issue-Entwurf mit dem Fall, wie er im Feld steht, kopieren.</summary>
    procedure CopyClick(Sender: TObject);
  public
    /// <summary>Dialog zum Fall ACase der Gruppe AGroup.</summary>
    constructor CreateDialog(AOwner: TComponent; const AGroup: TAtlasRuleGapGroup; const ACase: TAtlasRuleGapCase;
      const AServices: TAtlasRuleGapServices);
    /// <summary>Hinweis oben.</summary>
    property Note: TAtlasNoteLabel read FNote;
    /// <summary>Größe des Falls, nach dem Kopieren die Rückmeldung.</summary>
    property Status: TAtlasNoteLabel read FStatus;
    /// <summary>Feld mit dem Fall.</summary>
    property CaseMemo: TMemo read FCase;
    /// <summary>Knopf „Issue-Entwurf mit Fall kopieren“.</summary>
    property CopyButton: TButton read FCopy;
  end;

implementation

uses
  Vcl.Controls,
  Vcl.ExtCtrls,
  System.UITypes,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.RuleGaps.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 640;
  cNoteHeight = 48;
  cStatusHeight = 20;
  cCaseHeight = 320;
  cCaseFont = 'Consolas';
  cCaseFontSize = 9;

{ TAtlasRuleGapCaseDialog }

constructor TAtlasRuleGapCaseDialog.CreateDialog(AOwner: TComponent; const AGroup: TAtlasRuleGapGroup;
  const ACase: TAtlasRuleGapCase; const AServices: TAtlasRuleGapServices);
var
  mRow: TPanel;
  mButtons: TAtlasButtonRow;
begin
  inherited CreateDialog(AOwner, TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.CaseTitle, [AGroup.Code]), cDialogWidth);
  FGroup := AGroup;
  FServices := AServices;
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  FNote.ShowNote(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.CaseNote, [AGroup.Code]), TAtlasSignalKind.Info);
  FStatus := AddNote(cStatusHeight);
  FStatus.ShowAccelChar := False;
  FStatus.ShowNote(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.CaseLines, [ACase.Lines, ACase.OriginalLines]),
    TAtlasSignalKind.Info);
  mRow := AddRow(cCaseHeight);
  FCase := TMemo.Create(Self);
  FCase.Align := alClient;
  FCase.Parent := mRow;
  FCase.ScrollBars := System.UITypes.TScrollStyle.ssBoth;
  FCase.WordWrap := False;
  FCase.WantTabs := False;
  FCase.Font.Name := cCaseFont;
  FCase.Font.Size := cCaseFontSize;
  FCase.Lines.Text := ACase.Text;
  mButtons := AddButtonRow;
  FCopy := mButtons.AddButton(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.CaseCopy));
  FCopy.OnClick := CopyClick;
  mButtons.AddButton(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.Close), TAtlasButtonKind.Cancel);
  FitHeight;
  AllowResize(mRow);
  ActiveControl := FCopy;
end;

procedure TAtlasRuleGapCaseDialog.CopyClick(Sender: TObject);
begin
  if not Assigned(FServices.CopyText) then
  begin
    Exit;
  end;
  FServices.CopyText(FServices.Logic.DraftWithCase(FGroup.Draft, FCase.Lines.Text,
    TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.CaseHeading),
    TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.CaseUnchecked)));
  FStatus.ShowNote(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.Copied, [FGroup.Code]), TAtlasSignalKind.Ok);
end;

end.
