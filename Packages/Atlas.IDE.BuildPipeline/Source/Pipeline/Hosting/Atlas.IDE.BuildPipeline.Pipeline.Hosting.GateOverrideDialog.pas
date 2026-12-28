/// <summary>Dialog „Build blockiert“: Befundarten, Grund als Pflichtfeld, einmal trotzdem bauen, Befunde zeigen oder
/// abbrechen.</summary>
/// <remarks>
/// Dialog „Build blockiert“ (#2639), reine VCL: Wer den Build abgebrochen hat und mit wie vielen Befunden (Titel), die
/// Befundarten mit Zahl, ein Grund als Pflichtfeld und die Knöpfe „Einmal trotzdem bauen“, „Befunde zeigen“ und
/// „Abbrechen“:
///   Befunde  metric-method-length (2), unused-uses (1)
///   Grund    [ z. B. Probe für den Absturz beim Speichern   ]
///   Ohne Grund geht es nicht. Er steht im Meldungsfenster und in der Projekt-Zusammenfassung, nicht im Protokoll.
///            [Einmal trotzdem bauen] [Befunde zeigen] [Abbrechen] „Einmal trotzdem bauen“ bleibt gesperrt, solange der
///            Grund nur aus Leerraum besteht; die Eingabetaste löst es dann auch nicht aus. Die Antwort liefert Answer
///            aus dem Ergebnis des Dialogs; was daraus folgt, entscheidet die Shell
///            (Atlas.IDE.BuildPipeline.Shell.GateOverride).</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverrideDialog;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Text.TestSeam,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride;

type
  TAtlasGateOverrideDialog = class(TAtlasDialog)
  private
    FKinds: TLabel;
    FReason: TEdit;
    FNote: TAtlasNoteLabel;
    FBuildOnce: TButton;
    FShowFindings: TButton;
    /// <summary>Grund geändert: Knopf und Hinweis nachziehen.</summary>
    procedure ReasonChange(Sender: TObject);
    /// <summary>Knopf und Hinweis nach dem Stand des Grundes.</summary>
    procedure RefreshState;
  public
    /// <summary>Baut den Dialog zur Frage AAsk (Titel, Befundarten, Grund, Knöpfe).</summary>
    constructor CreateDialog(AOwner: TComponent; const AAsk: TAtlasGateOverrideAsk);
    /// <summary>Antwort aus dem Ergebnis des Dialogs: Ok = einmal bauen (nur mit Grund, sonst Abbrechen), Ignore =
    /// Befunde zeigen, alles andere Abbrechen. Der Grund steht ohne Leerraum außen und nur bei „einmal bauen“.
    /// </summary>
    function Answer: TAtlasGateOverrideAnswer;
    /// <summary>Zeigt den Dialog modal über dem Hauptfenster und liefert die Antwort.</summary>
    class function Execute(const AAsk: TAtlasGateOverrideAsk): TAtlasGateOverrideAnswer; static;
    /// <summary>Befundarten mit Zahl (für Tests).</summary>
    [TestSeam]
    property KindsLabel: TLabel read FKinds;
    /// <summary>Eingabe des Grundes (für Tests).</summary>
    [TestSeam]
    property ReasonEdit: TEdit read FReason;
    /// <summary>Hinweis unter dem Grund (für Tests).</summary>
    [TestSeam]
    property NoteLabel: TAtlasNoteLabel read FNote;
    /// <summary>Knopf „Einmal trotzdem bauen“ (für Tests).</summary>
    [TestSeam]
    property BuildOnceButton: TButton read FBuildOnce;
    /// <summary>Knopf „Befunde zeigen“ (für Tests).</summary>
    [TestSeam]
    property ShowFindingsButton: TButton read FShowFindings;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.UITypes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

const
  // Maße in logischen Pixeln (96 dpi).
  cDialogWidth = 560;
  cLabelWidth = 80;
  cKindsHeight = 20;
  cReasonHeight = 26;
  cNoteHeight = 36;

{ TAtlasGateOverrideDialog }

constructor TAtlasGateOverrideDialog.CreateDialog(AOwner: TComponent; const AAsk: TAtlasGateOverrideAsk);
var
  mRow: TPanel;
  mButtons: TAtlasButtonRow;
begin
  inherited CreateDialog(AOwner, TAtlasGateOverrideTexts.Title(AAsk), cDialogWidth);
  mRow := AddRow(cKindsHeight);
  AddLabel(mRow, TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.OverrideKindsLabel));
  FKinds := TAtlasWrapLabel.Create(Self);
  FKinds.Parent := mRow;
  FKinds.Left := ScaleValue(cLabelWidth);
  FKinds.Top := ScaleValue(cRowLabelTop);
  FKinds.Caption := TAtlasGateOverrideTexts.KindsText(AAsk.Kinds);
  FitRight(FKinds);
  // Viele Befundarten brechen um: Die Zeile wächst mit.
  mRow.Height := Max(mRow.Height, FKinds.Top + FKinds.Height);

  mRow := AddRow(cReasonHeight);
  AddLabel(mRow, TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.OverrideReasonLabel));
  FReason := TEdit.Create(Self);
  FReason.Parent := mRow;
  FReason.SetBounds(ScaleValue(cLabelWidth), 0, ScaleValue(cDialogWidth - cLabelWidth), FReason.Height);
  FReason.TextHint := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.OverrideReasonHint);
  FReason.OnChange := ReasonChange;
  FitRight(FReason);

  FNote := AddNote(cNoteHeight);

  mButtons := AddButtonRow;
  FBuildOnce := mButtons.AddButton(TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.OverrideBuildOnce),
    TAtlasButtonKind.Default);
  FBuildOnce.ModalResult := mrOk;
  FShowFindings := mButtons.AddButton(TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.OverrideShowFindings));
  FShowFindings.ModalResult := mrIgnore;
  mButtons.AddButton(TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.OverrideCancel),
    TAtlasButtonKind.Cancel);
  FitHeight;
  ActiveControl := FReason;
  RefreshState;
end;

procedure TAtlasGateOverrideDialog.ReasonChange(Sender: TObject);
begin
  RefreshState;
end;

procedure TAtlasGateOverrideDialog.RefreshState;
begin
  FBuildOnce.Enabled := TAtlasProjectGate.ReasonValid(FReason.Text);
  if FBuildOnce.Enabled then
  begin
    FNote.ShowNote('', TAtlasSignalKind.Info);
  end
  else
  begin
    FNote.ShowNote(TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.OverrideNeedReason),
      TAtlasSignalKind.Info);
  end;
end;

function TAtlasGateOverrideDialog.Answer: TAtlasGateOverrideAnswer;
begin
  Result := Default(TAtlasGateOverrideAnswer);
  Result.Choice := TAtlasGateOverrideChoice.Cancel;
  if (ModalResult = mrOk) and TAtlasProjectGate.ReasonValid(FReason.Text) then
  begin
    Result.Choice := TAtlasGateOverrideChoice.BuildOnce;
    Result.Reason := Trim(FReason.Text);
  end
  else if ModalResult = mrIgnore then
  begin
    Result.Choice := TAtlasGateOverrideChoice.ShowFindings;
  end;
end;

class function TAtlasGateOverrideDialog.Execute(const AAsk: TAtlasGateOverrideAsk): TAtlasGateOverrideAnswer;
var
  mDialog: TAtlasGateOverrideDialog;
begin
  mDialog := TAtlasGateOverrideDialog.CreateDialog(Application, AAsk);
  try
    mDialog.ShowModal;
    Result := mDialog.Answer;
  finally
    mDialog.Free;
  end;
end;

end.
