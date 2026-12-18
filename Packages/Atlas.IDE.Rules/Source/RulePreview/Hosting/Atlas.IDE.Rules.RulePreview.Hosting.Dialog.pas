/// <summary>Dialog „Folgen prüfen“ der Regel-Vorschau: Stand des Probelaufs, erste Stellen und Wahl.</summary>
/// <remarks>
/// Dialog „Folgen prüfen“ der Regel-Vorschau (#2602) aus dem Regel-Editor: oben der Stand des Probelaufs (Fortschritt,
/// dann die Zahlen: Treffer mit der Einstellung, mehr oder weniger als bisher, sicher korrigierbar, in Testunits, in
/// der Baseline), darunter die ersten Stellen (Doppelklick springt hin), unten „Einschalten“, „Einschalten und
/// Baseline anlegen“ und „Abbrechen“. Der Lauf startet, sobald der Dialog erscheint; solange er läuft, bleiben nur
/// „Abbrechen“ und das Schließen. Ohne Projekt oder bei einem Fehler steht ein Hinweis da, die Regel lässt sich
/// trotzdem einschalten. Reine VCL; den Lauf (IAtlasRulePreviewRun) liefert der Aufrufer, der Text kommt aus
/// Atlas.IDE.Rules.RulePreview.Hosting.Summary.</remarks>
unit Atlas.IDE.Rules.RulePreview.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Rules.RulePreview.Contract;

type
  TAtlasRulePreviewDialog = class(TAtlasDialog)
  private
    FRun: IAtlasRulePreviewRun;
    FChoice: TAtlasRulePreviewChoice;
    FInfo: TAtlasNoteLabel;
    FProgressRow: TPanel;
    FProgress: TProgressBar;
    FSamplesRow: TPanel;
    FSamples: TAtlasListBox;
    FButtons: TAtlasButtonRow;
    FEnable: TButton;
    FBaseline: TButton;
    FCancel: TButton;
    /// <summary>Innenhöhe mit und ohne den Bereich der Stellen.</summary>
    FHeightWithSamples: Integer;
    FHeightWithoutSamples: Integer;
    /// <summary>Stand, Fortschritt, erste Stellen und Knöpfe anlegen.</summary>
    procedure CreateParts;
    /// <summary>Lauf hat sich geändert: Anzeige nachführen.</summary>
    procedure RunChanged;
    /// <summary>Knopf „Einschalten“.</summary>
    procedure EnableClick(Sender: TObject);
    /// <summary>Knopf „Einschalten und Baseline anlegen“.</summary>
    procedure BaselineClick(Sender: TObject);
    /// <summary>Doppelklick auf eine Stelle: dorthin springen.</summary>
    procedure SamplesDblClick(Sender: TObject);
  protected
    procedure DoShow; override;
  public
    /// <summary>Dialog zum Lauf ARun.</summary>
    constructor CreateDialog(AOwner: TComponent; const ARun: IAtlasRulePreviewRun);
    destructor Destroy; override;
    /// <summary>Dialog zeigen; die Wahl am Ende (Abbrechen auch beim Schließen).</summary>
    class function Execute(const ARun: IAtlasRulePreviewRun): TAtlasRulePreviewChoice; static;
    /// <summary>Anzeige nach dem aktuellen Stand des Laufs aufbauen; die Liste braucht ein Fenster, darum erst mit
    /// DoShow (Tests nach HandleNeeded).</summary>
    procedure Refresh;
    /// <summary>Wahl am Ende.</summary>
    property Choice: TAtlasRulePreviewChoice read FChoice;
    /// <summary>Stand des Laufs.</summary>
    property InfoLabel: TAtlasNoteLabel read FInfo;
    /// <summary>Fortschritt, solange der Lauf rechnet.</summary>
    property Progress: TProgressBar read FProgress;
    /// <summary>Erste Stellen.</summary>
    property SamplesList: TAtlasListBox read FSamples;
    /// <summary>Knopf „Einschalten“.</summary>
    property EnableButton: TButton read FEnable;
    /// <summary>Knopf „Einschalten und Baseline anlegen“.</summary>
    property BaselineButton: TButton read FBaseline;
    /// <summary>Knopf „Abbrechen“.</summary>
    property CancelButton: TButton read FCancel;
  end;

implementation

uses
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Rules.RulePreview.Hosting.Texts,
  Atlas.IDE.Rules.RulePreview.Hosting.Summary;

const
  cDialogWidth = 560;
  // Maße in logischen Pixeln: Zeilen der Zahlen (bis zu fünf Zeilen mit Umbruch), Fortschrittsbalken, Titel und Liste
  // der Stellen.
  cInfoHeight = 118;
  cProgressHeight = 18;
  cSamplesTitleHeight = 22;
  cSamplesHeight = 66;

{ TAtlasRulePreviewDialog }

constructor TAtlasRulePreviewDialog.CreateDialog(AOwner: TComponent; const ARun: IAtlasRulePreviewRun);
begin
  inherited CreateDialog(AOwner, TAtlasRulesPreviewDialogStrings.Fmt(TAtlasRulesPreviewDialogTextId.Title,
    [ARun.Rule]), cDialogWidth);
  FRun := ARun;
  FChoice := TAtlasRulePreviewChoice.Cancel;
  CreateParts;
end;

destructor TAtlasRulePreviewDialog.Destroy;
begin
  // Der Lauf überlebt den Dialog (späte Antworten): Er darf ihn nicht mehr erreichen.
  if FRun <> nil then
  begin
    FRun.OnChanged := nil;
  end;
  FRun := nil;
  inherited Destroy;
end;

procedure TAtlasRulePreviewDialog.CreateParts;
var
  mTitle: TLabel;
begin
  FInfo := AddNote(cInfoHeight);
  FProgressRow := AddRow(cProgressHeight);
  FProgress := TProgressBar.Create(Self);
  FProgress.Parent := FProgressRow;
  FProgress.Align := alClient;
  FProgress.AlignWithMargins := True;
  FProgress.Margins.SetBounds(ScaleValue(cRowGap), 0, ScaleValue(cRowGap), 0);
  FProgress.Style := pbstMarquee;
  FSamplesRow := AddRow(cSamplesTitleHeight);
  mTitle := AddLabel(FSamplesRow, TAtlasRulesPreviewDialogStrings.Text(TAtlasRulesPreviewDialogTextId.SamplesTitle));
  mTitle.Left := ScaleValue(cRowGap);
  FSamples := AddList(cSamplesHeight, 0);
  FSamples.OnDblClick := SamplesDblClick;
  FButtons := AddButtonRow;
  FEnable := FButtons.AddButton(TAtlasRulesPreviewDialogStrings.Text(TAtlasRulesPreviewDialogTextId.Enable),
    TAtlasButtonKind.Default);
  FEnable.OnClick := EnableClick;
  FBaseline := FButtons.AddButton(TAtlasRulesPreviewDialogStrings.Text(
    TAtlasRulesPreviewDialogTextId.EnableWithBaseline));
  FBaseline.OnClick := BaselineClick;
  FCancel := FButtons.AddButton(TAtlasRulesPreviewDialogStrings.Text(TAtlasRulesPreviewDialogTextId.Cancel),
    TAtlasButtonKind.Cancel);
  FitHeight;
  FHeightWithSamples := ClientHeight;
  FHeightWithoutSamples := ClientHeight - FSamplesRow.Height - FSamples.Height - FSamples.Margins.Top;
end;

procedure TAtlasRulePreviewDialog.DoShow;
begin
  inherited DoShow;
  // Der Lauf startet erst jetzt: Antworten und Abbruch gehören zu einem sichtbaren Dialog.
  FRun.OnChanged :=
    procedure
    begin
      RunChanged;
    end;
  Refresh;
  FRun.Start;
end;

procedure TAtlasRulePreviewDialog.RunChanged;
begin
  Refresh;
end;

procedure TAtlasRulePreviewDialog.Refresh;
var
  mOutcome: TAtlasRulePreviewResult;
  mKind: TAtlasSignalKind;
  mSample: TAtlasRulePreviewSample;
  mShowSamples: Boolean;
begin
  mOutcome := FRun.Outcome;
  mKind := TAtlasSignalKind.Info;
  if mOutcome.State in [TAtlasRulePreviewState.Failed, TAtlasRulePreviewState.NoProject] then
  begin
    mKind := TAtlasSignalKind.Warn;
  end;
  FInfo.ShowNote(string.Join(sLineBreak, TAtlasRulePreviewSummary.Lines(mOutcome)), mKind);
  FProgressRow.Visible := mOutcome.State in [TAtlasRulePreviewState.Waiting, TAtlasRulePreviewState.Running];
  FEnable.Enabled := TAtlasRulePreviewSummary.CanEnable(mOutcome);
  FBaseline.Enabled := TAtlasRulePreviewSummary.CanBaseline(mOutcome);
  mShowSamples := (mOutcome.State = TAtlasRulePreviewState.Done) and (Length(mOutcome.Samples) > 0);
  FSamples.Items.BeginUpdate;
  try
    FSamples.Items.Clear;
    if mShowSamples then
    begin
      for mSample in mOutcome.Samples do
      begin
        FSamples.Items.Add(TAtlasRulePreviewSummary.SampleCaption(mSample));
      end;
    end;
  finally
    FSamples.Items.EndUpdate;
  end;
  FSamplesRow.Visible := mShowSamples;
  FSamples.Visible := mShowSamples;
  if mShowSamples then
  begin
    ClientHeight := FHeightWithSamples;
  end
  else
  begin
    ClientHeight := FHeightWithoutSamples;
  end;
end;

procedure TAtlasRulePreviewDialog.EnableClick(Sender: TObject);
begin
  FChoice := TAtlasRulePreviewChoice.Enable;
  ModalResult := mrOk;
end;

procedure TAtlasRulePreviewDialog.BaselineClick(Sender: TObject);
begin
  FChoice := TAtlasRulePreviewChoice.EnableWithBaseline;
  ModalResult := mrOk;
end;

procedure TAtlasRulePreviewDialog.SamplesDblClick(Sender: TObject);
var
  mOutcome: TAtlasRulePreviewResult;
begin
  mOutcome := FRun.Outcome;
  if (FSamples.ItemIndex >= 0) and (FSamples.ItemIndex <= High(mOutcome.Samples)) then
  begin
    FRun.Open(mOutcome.Samples[FSamples.ItemIndex]);
  end;
end;

class function TAtlasRulePreviewDialog.Execute(const ARun: IAtlasRulePreviewRun): TAtlasRulePreviewChoice;
var
  mDialog: TAtlasRulePreviewDialog;
begin
  mDialog := TAtlasRulePreviewDialog.CreateDialog(nil, ARun);
  try
    mDialog.ShowModal;
    Result := mDialog.Choice;
  finally
    mDialog.Free;
  end;
end;

end.
