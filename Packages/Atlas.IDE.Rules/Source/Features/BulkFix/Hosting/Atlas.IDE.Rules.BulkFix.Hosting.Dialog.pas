/// <summary>Dialog mit der Vorschau der Sammelkorrektur: Dateien abwählbar, Diff der markierten Datei.</summary>
/// <remarks>
/// Vorschau der Sammelkorrektur (#1352) aus dem Fenster „Atlas-Prüfung“:
/// oben die Zusammenfassung des Servers, links die Dateien mit Anzahl der
/// Korrekturen (abwählbar; verworfene Dateien grau und nicht wählbar), rechts
/// der Diff der markierten Datei in Festbreitenschrift, unten die Auswahl
/// („n Korrekturen in m Dateien gewählt“), „Korrigieren“ und „Abbrechen“.
/// „Korrigieren“ ist nur mit mindestens einer gewählten Datei möglich. Reine
/// VCL; die Vorschau (IAtlasBulkFixPreview) liefert der Aufrufer.</remarks>
unit Atlas.IDE.Rules.BulkFix.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.CheckLst,
  Atlas.IDE.Rules.BulkFix.Contract,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasBulkFixDialog = class(TAtlasDialog)
  private
    FPreview: IAtlasBulkFixPreview;
    FSummary: TLabel;
    FFiles: TCheckListBox;
    FDiff: TMemo;
    FSelection: TLabel;
    FApply: TButton;
    FCancel: TButton;
    FUpdating: Boolean;
    /// <summary>Kopfzeile mit der Zusammenfassung des Servers anlegen.</summary>
    procedure CreateSummary;
    /// <summary>Fußzeile mit Auswahl, „Korrigieren“ und „Abbrechen“ anlegen.</summary>
    procedure CreateButtons;
    /// <summary>Liste der Dateien und Diff anlegen.</summary>
    procedure CreateLists;
    /// <summary>Beschriftung der Datei AIndex mit Anzahl der Korrekturen bzw. Grund der Ablehnung.</summary>
    function FileCaption(AIndex: Integer): string;
    /// <summary>Diff der markierten Datei zeigen.</summary>
    procedure ShowDiff;
    /// <summary>Zeile der Auswahl nachführen und „Korrigieren“ nur mit gewählter Datei freigeben.</summary>
    procedure UpdateSelection;
    /// <summary>Datei markiert: ihren Diff zeigen.</summary>
    procedure FilesClick(Sender: TObject);
    /// <summary>Haken geändert: Auswahl an die Vorschau geben.</summary>
    procedure FilesClickCheck(Sender: TObject);
    /// <summary>Knopf „Korrigieren“.</summary>
    procedure ApplyClick(Sender: TObject);
    /// <summary>Knopf „Abbrechen“.</summary>
    procedure CancelClick(Sender: TObject);
  protected
    procedure DoShow; override;
  public
    /// <summary>Dialog zur Vorschau APreview.</summary>
    constructor CreateDialog(AOwner: TComponent; const APreview: IAtlasBulkFixPreview);
    /// <summary>Liste füllen; braucht ein Fenster (DoShow, Tests nach HandleNeeded).</summary>
    procedure Fill;
    /// <summary>True mit „Korrigieren“; die Auswahl steht dann in APreview.</summary>
    class function Execute(const APreview: IAtlasBulkFixPreview): Boolean; static;
    /// <summary>Zusammenfassung des Servers.</summary>
    property SummaryLabel: TLabel read FSummary;
    /// <summary>Liste der Dateien.</summary>
    property FileList: TCheckListBox read FFiles;
    /// <summary>Diff der markierten Datei.</summary>
    property DiffMemo: TMemo read FDiff;
    /// <summary>Zeile der Auswahl.</summary>
    property SelectionLabel: TLabel read FSelection;
    /// <summary>Knopf „Korrigieren“.</summary>
    property ApplyButton: TButton read FApply;
  end;

implementation

uses
  Atlas.Vcl.Controls.SplitPane,
  Atlas.IDE.Rules.BulkFix.Hosting.Texts,
  Atlas.Vcl.Controls.WrapLabel;

const
  cGap = 8;
  cDialogWidth = 860;
  // Weitere Maße in logischen Pixeln: Dialoghöhe, Knopfleiste, Knöpfe, Liste der Dateien; Auswahltext etwas tiefer
  // als die Knöpfe, damit er mittig zu ihnen steht.
  cDialogHeight = 520;
  cBottomHeight = 44;
  cButtonHeight = 28;
  cFilesWidth = 280;
  cLabelTop = 6;
  // Schriftgröße der Vorschau in Punkt.
  cDiffFontSize = 9;

{ TAtlasBulkFixDialog }

constructor TAtlasBulkFixDialog.CreateDialog(AOwner: TComponent; const APreview: IAtlasBulkFixPreview);
begin
  inherited CreateDialog(AOwner, '', cDialogWidth);
  FPreview := APreview;
  Caption := TAtlasRulesFixPreviewStrings.Fmt(TAtlasRulesFixPreviewTextId.FixPreviewTitle, [APreview.Rule]);
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu, biMaximize];
  KeyPreview := True;
  ClientHeight := ScaleValue(cDialogHeight);

  CreateSummary;
  CreateButtons;
  CreateLists;
  ActiveControl := FFiles;
end;

procedure TAtlasBulkFixDialog.DoShow;
begin
  inherited;
  // Die Liste braucht ein Fenster: erst hier füllen.
  Fill;
end;

/// <summary>Oben die Zusammenfassung des Servers.</summary>
procedure TAtlasBulkFixDialog.CreateSummary;
var
  mTop: TPanel;
begin
  mTop := TPanel.Create(Self);
  mTop.Parent := Self;
  mTop.Align := alTop;
  mTop.BevelOuter := bvNone;
  mTop.ShowCaption := False;
  mTop.AutoSize := True;
  FSummary := TAtlasWrapLabel.Create(Self);
  FSummary.Parent := mTop;
  FSummary.Align := alTop;
  FSummary.AlignWithMargins := True;
  FSummary.Margins.SetBounds(ScaleValue(cGap), ScaleValue(cGap), ScaleValue(cGap), ScaleValue(cGap div 2));
  FSummary.ShowAccelChar := False;
  FSummary.Caption := FPreview.Summary;
end;

/// <summary>Unten die Auswahl, „Korrigieren“ und „Abbrechen“.</summary>
procedure TAtlasBulkFixDialog.CreateButtons;
var
  mBottom: TPanel;
begin
  mBottom := TPanel.Create(Self);
  mBottom.Parent := Self;
  mBottom.Align := alBottom;
  mBottom.Height := ScaleValue(cBottomHeight);
  mBottom.BevelOuter := bvNone;
  mBottom.ShowCaption := False;
  FCancel := TButton.Create(Self);
  FCancel.Parent := mBottom;
  FCancel.Caption := TAtlasRulesFixPreviewStrings.Text(TAtlasRulesFixPreviewTextId.FixPreviewCancel);
  FCancel.Width := ScaleValue(100);
  FCancel.Height := ScaleValue(cButtonHeight);
  FCancel.Top := ScaleValue(cGap);
  FCancel.Left := mBottom.ClientWidth - FCancel.Width - ScaleValue(cGap);
  FCancel.Anchors := [akTop, akRight];
  FCancel.Cancel := True;
  FCancel.OnClick := CancelClick;
  FApply := TButton.Create(Self);
  FApply.Parent := mBottom;
  FApply.Caption := TAtlasRulesFixPreviewStrings.Text(TAtlasRulesFixPreviewTextId.FixPreviewApply);
  FApply.Width := ScaleValue(100);
  FApply.Height := ScaleValue(cButtonHeight);
  FApply.Top := ScaleValue(cGap);
  FApply.Left := FCancel.Left - FApply.Width - ScaleValue(cGap);
  FApply.Anchors := [akTop, akRight];
  FApply.Default := True;
  FApply.OnClick := ApplyClick;
  FSelection := TLabel.Create(Self);
  FSelection.Parent := mBottom;
  FSelection.Left := ScaleValue(cGap);
  FSelection.Top := ScaleValue(cGap + cLabelTop);
  FSelection.ShowAccelChar := False;
end;

/// <summary>Links die Dateien, rechts der Diff der markierten Datei.</summary>
procedure TAtlasBulkFixDialog.CreateLists;
begin
  FFiles := TCheckListBox.Create(Self);
  FFiles.Parent := Self;
  FFiles.Align := alLeft;
  FFiles.AlignWithMargins := True;
  FFiles.Margins.SetBounds(ScaleValue(cGap), 0, 0, 0);
  FFiles.Width := ScaleValue(cFilesWidth);
  FFiles.OnClick := FilesClick;
  FFiles.OnClickCheck := FilesClickCheck;
  TAtlasSplitPane.Place(Self, Self, FFiles, alLeft);
  FDiff := TMemo.Create(Self);
  FDiff.Parent := Self;
  FDiff.Align := alClient;
  FDiff.AlignWithMargins := True;
  FDiff.Margins.SetBounds(0, 0, ScaleValue(cGap), 0);
  FDiff.ReadOnly := True;
  FDiff.ScrollBars := ssBoth;
  FDiff.WordWrap := False;
  FDiff.Font.Name := 'Consolas';
  FDiff.Font.Size := cDiffFontSize;
end;

function TAtlasBulkFixDialog.FileCaption(AIndex: Integer): string;
var
  mFile: TAtlasBulkFixFile;
begin
  mFile := FPreview.Files[AIndex];
  if mFile.Rejected then
  begin
    Result := TAtlasRulesFixPreviewStrings.Fmt(TAtlasRulesFixPreviewTextId.FixPreviewRejected,
      [ExtractFileName(mFile.FileName)]);
  end
  else if mFile.Cycle <> '' then
  begin
    Result := TAtlasRulesFixPreviewStrings.Fmt(TAtlasRulesFixPreviewTextId.FixPreviewCycle,
      [ExtractFileName(mFile.FileName), mFile.Cycle]);
  end
  else
  begin
    Result := Format('%s (%d)', [ExtractFileName(mFile.FileName), mFile.Fixes]);
  end;
end;

procedure TAtlasBulkFixDialog.ShowDiff;
begin
  if (FFiles.ItemIndex < 0) or (FFiles.ItemIndex >= FPreview.Count) then
  begin
    FDiff.Lines.Text := '';
  end
  else
  begin
    FDiff.Lines.Text := FPreview.Files[FFiles.ItemIndex].Diff;
  end;
end;

procedure TAtlasBulkFixDialog.UpdateSelection;
begin
  FSelection.Caption := TAtlasRulesFixPreviewStrings.Fmt(TAtlasRulesFixPreviewTextId.FixPreviewSelection,
    [FPreview.SelectedFixes,
    FPreview.SelectedCount]);
  FApply.Enabled := FPreview.SelectedCount > 0;
end;

procedure TAtlasBulkFixDialog.FilesClick(Sender: TObject);
begin
  ShowDiff;
end;

procedure TAtlasBulkFixDialog.FilesClickCheck(Sender: TObject);
var
  mIndex: Integer;
begin
  if FUpdating then
  begin
    Exit;
  end;
  for mIndex := 0 to FFiles.Items.Count - 1 do
  begin
    FPreview.SetChecked(mIndex, FFiles.Checked[mIndex]);
  end;
  UpdateSelection;
end;

procedure TAtlasBulkFixDialog.ApplyClick(Sender: TObject);
begin
  if FPreview.SelectedCount > 0 then
  begin
    ModalResult := mrOk;
  end;
end;

procedure TAtlasBulkFixDialog.CancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TAtlasBulkFixDialog.Fill;
var
  mIndex: Integer;
begin
  if FFiles.Items.Count > 0 then
  begin
    Exit;
  end;
  FUpdating := True;
  try
    FFiles.Items.BeginUpdate;
    try
      for mIndex := 0 to FPreview.Count - 1 do
      begin
        FFiles.Items.Add(FileCaption(mIndex));
        FFiles.Checked[mIndex] := FPreview.Files[mIndex].Checked;
        FFiles.ItemEnabled[mIndex] := FPreview.Files[mIndex].Checked;
      end;
    finally
      FFiles.Items.EndUpdate;
    end;
  finally
    FUpdating := False;
  end;
  if FFiles.Items.Count > 0 then
  begin
    FFiles.ItemIndex := 0;
  end;
  ShowDiff;
  UpdateSelection;
end;

class function TAtlasBulkFixDialog.Execute(const APreview: IAtlasBulkFixPreview): Boolean;
var
  mDialog: TAtlasBulkFixDialog;
begin
  mDialog := TAtlasBulkFixDialog.CreateDialog(nil, APreview);
  try
    Result := mDialog.ShowModal = mrOk;
  finally
    mDialog.Free;
  end;
end;

end.
