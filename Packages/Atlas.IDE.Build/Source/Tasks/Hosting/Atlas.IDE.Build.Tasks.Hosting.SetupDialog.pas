/// <summary>Dialog „Projektaufgaben einrichten“, reine VCL.</summary>
/// <remarks>
/// Dialog „Projektaufgaben einrichten“ (#2298), reine VCL: ein Haken je Kandidat mit Befehl, Gruppe, Muster und
/// Hinweis, darunter Gruppe und Muster des markierten Kandidaten zum Ändern, das Ziel (atlas.json der Gruppe oder des
/// Projekts) und „vor dem Build: warn“; „Vorschau JSON“ klappt unten das JSON auf, das geschrieben würde.
///   Projektaufgaben einrichten · Atlas.groupproj
///   Gefunden in Tools/ (15) und .github/workflows/package-dependencies.yml
///   [x] pwsh Tools/Check-Delphi12.ps1        check   pwsh
///   [ ] pwsh Tools/Update-ConfigDoc.ps1      other   pwsh
///   Gruppe: [check v]  Muster: [pwsh v]
///   Ziel: [atlas.json neben Atlas.groupproj v]   [x] vor dem Build: warn
///                   [Vorschau JSON] [4 Aufgaben anlegen] [Abbrechen]
/// Den Stand führt IAtlasTaskSetupModel (Atlas.IDE.Build.Tasks.Setup.Contract); der Dialog zeigt ihn an und gibt die
/// Eingaben zurück. Die Texte kommen als TAtlasTaskSetupDialogTexts herein (Hosting kennt nur Contract). Enter legt
/// an, Esc bricht ab.
/// Anordnung ohne feste Lage: Fundzeile oben (bricht um), unten ein Block aus Gruppe/Muster, Ziel, Knöpfen und
/// Vorschau (Fließzeilen, die umbrechen), dazwischen die Liste mit der Restfläche. Die Spalte „Hinweis“ füllt die
/// Restbreite, der volle Text steht im Tooltip der Zeile. Die Größe ist änderbar; die Mindesthöhe lässt der Liste
/// immer cListMinHeight (Resize rechnet sie neu, weil die Zeilen bei schmalem Fenster umbrechen).</remarks>
unit Atlas.IDE.Build.Tasks.Hosting.SetupDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Build.Tasks.Setup.Contract,
  Atlas.IDE.Build.Tasks.Hosting.SetupLayout;

type
  TAtlasTaskSetupDialog = class(TAtlasDialog)
  private
    FModel: IAtlasTaskSetupModel;
    FTexts: TAtlasTaskSetupDialogTexts;
    FLayout: TAtlasTaskSetupLayout;
    FHeader: TAtlasWrapLabel;
    FList: TAtlasListView;
    FGroup: TComboBox;
    FMatcher: TComboBox;
    FTarget: TComboBox;
    FBeforeBuild: TCheckBox;
    FPreview: TMemo;
    FPreviewButton: TButton;
    FApply: TButton;
    FButtons: TAtlasButtonRow;
    FUpdating: Boolean;
    procedure BuildHeader(const AFound: string);
    procedure BuildList;
    procedure BuildEditRow;
    procedure BuildTargetRow;
    /// <summary>Knopfzeile mit „Vorschau JSON“, Anlegen und Abbrechen.</summary>
    procedure BuildButtons;
    procedure BuildPreview;
    procedure BuildSize;
    procedure ListInfoTip(Sender: TObject; AItem: TListItem; var AInfoTip: string);
    procedure FillRows;
    procedure ShowRow(AItem: TListItem);
    procedure UpdateRow(AIndex: Integer);
    procedure UpdateState;
    /// <summary>Zeigt Gruppe und Muster der neu markierten Zeile.</summary>
    procedure ListSelectItem(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Übernimmt den Haken der Zeile in den Stand; ist er dort nicht möglich, wird er zurückgesetzt.</summary>
    procedure ListItemChecked(Sender: TObject; AItem: TListItem);
    procedure CandidateChange(Sender: TObject);
    procedure OptionChange(Sender: TObject);
    /// <summary>Klappt die Vorschau des JSON auf oder zu.</summary>
    procedure PreviewClick(Sender: TObject);
  protected
    procedure Resize; override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
  public
    /// <summary>Dialog zum Stand AModel mit Titel, Fundort und Texten.</summary>
    constructor CreateDialog(AOwner: TComponent; const AModel: IAtlasTaskSetupModel;
      const ATexts: TAtlasTaskSetupDialogTexts; const ATitle, AFound: string);
    /// <summary>Modal zeigen; True nach „Anlegen“, die Eingaben stehen dann in AModel.</summary>
    class function Execute(const AModel: IAtlasTaskSetupModel; const ATexts: TAtlasTaskSetupDialogTexts;
      const ATitle, AFound: string): Boolean; static;
    /// <summary>Liste der Kandidaten.</summary>
    property List: TAtlasListView read FList;
    /// <summary>Zeile mit dem Fundort.</summary>
    property Header: TAtlasWrapLabel read FHeader;
    /// <summary>Knopf zum Anlegen.</summary>
    property ApplyButton: TButton read FApply;
    /// <summary>Knopf „Vorschau JSON“.</summary>
    property PreviewButton: TButton read FPreviewButton;
    /// <summary>Vorschau des JSON.</summary>
    property PreviewMemo: TMemo read FPreview;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView.Rows,
  System.Types,
  System.Math,
  Atlas.IDE.Build.Tasks.Contract;

const
  cMatcherKinds: array[0..4] of TAtlasTaskMatcherKind = (TAtlasTaskMatcherKind.Dcc, TAtlasTaskMatcherKind.Pwsh,
    TAtlasTaskMatcherKind.MsBuild, TAtlasTaskMatcherKind.Generic, TAtlasTaskMatcherKind.None);
  cGroups: array[0..3] of TAtlasTaskGroup = (TAtlasTaskGroup.Check, TAtlasTaskGroup.Build, TAtlasTaskGroup.Test,
    TAtlasTaskGroup.Other);
  // Schriftgröße der Vorschau in Punkt.
  cPreviewFontSize = 9;
  // Anfangsbreite des Dialogs und Anfangshöhe der Liste, Mindestbreite des Inhalts, logische Pixel.
  cDialogWidth = 760;
  cListHeight = 260;
  cMinWidth = 480;
  // Höhe der Vorschau, Spaltenbreiten und Breiten der Auswahllisten, logische Pixel.
  cPreviewHeight = 160;
  cCommandWidth = 300;
  cGroupWidth = 70;
  cMatcherWidth = 80;
  // Mindestbreite der füllenden Spalte „Hinweis“.
  cNoteMinWidth = 120;
  cComboWidth = 110;
  cTargetWidth = 220;

function IndexOfGroup(AGroup: TAtlasTaskGroup): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 0 to High(cGroups) do
  begin
    if cGroups[mIndex] = AGroup then
    begin
      Result := mIndex;
    end;
  end;
end;

function IndexOfMatcher(AKind: TAtlasTaskMatcherKind): Integer;
var
  mIndex: Integer;
begin
  Result := High(cMatcherKinds);
  for mIndex := 0 to High(cMatcherKinds) do
  begin
    if cMatcherKinds[mIndex] = AKind then
    begin
      Result := mIndex;
    end;
  end;
end;

{ TAtlasTaskSetupDialog }

constructor TAtlasTaskSetupDialog.CreateDialog(AOwner: TComponent; const AModel: IAtlasTaskSetupModel;
  const ATexts: TAtlasTaskSetupDialogTexts; const ATitle, AFound: string);
begin
  inherited CreateDialog(AOwner, ATitle, cDialogWidth);
  FModel := AModel;
  FTexts := ATexts;
  KeyPreview := True;
  BuildHeader(AFound);
  FLayout := TAtlasTaskSetupLayout.CreateFor(Self);
  FLayout.BuildBottom;
  BuildEditRow;
  BuildTargetRow;
  BuildButtons;
  BuildPreview;
  // Die Liste zuletzt: alClient nimmt, was Fundzeile und unterer Block übrig lassen.
  BuildList;
  FillRows;
  UpdateState;
  BuildSize;
  ActiveControl := FList;
end;

/// <summary>Zeile mit dem Fundort; der Titel steht in der Titelleiste. Lange Fundorte brechen um.</summary>
procedure TAtlasTaskSetupDialog.BuildHeader(const AFound: string);
begin
  FHeader := TAtlasWrapLabel.Create(Self);
  FHeader.Top := 0;
  FHeader.AlignWithMargins := True;
  FHeader.Margins.SetBounds(ScaleValue(cRowGap), ScaleValue(cRowGap div 2), ScaleValue(cRowGap),
    ScaleValue(cRowGap div 2));
  FHeader.Align := alTop;
  FHeader.Caption := AFound;
  FHeader.Parent := Self;
end;

/// <summary>Liste der Kandidaten; „Hinweis“ füllt die Restbreite, Tooltip mit vollem Text.</summary>
procedure TAtlasTaskSetupDialog.BuildList;
begin
  FList := TAtlasListView.Create(Self);
  FList.AlignWithMargins := True;
  FList.Margins.SetBounds(ScaleValue(cRowGap), 0, ScaleValue(cRowGap), ScaleValue(cRowGap div 2));
  FList.Align := alClient;
  FList.ShowHint := True;
  FList.OnInfoTip := ListInfoTip;
  FList.Parent := Self;
  FList.ViewStyle := vsReport;
  FList.Checkboxes := True;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  // Klick auf den Spaltenkopf sortiert (#3878); Zuordnung zum Stand über TAtlasListRows.RowIndexOf.
  FList.Sortable := True;
  FList.AddColumn(FTexts.ColumnCommand, cCommandWidth);
  FList.AddColumn(FTexts.ColumnGroup, cGroupWidth);
  FList.AddColumn(FTexts.ColumnMatcher, cMatcherWidth);
  FList.AddColumn(FTexts.ColumnNote, cNoteMinWidth);
  FList.FillColumn(FList.Columns.Count - 1, cNoteMinWidth);
end;

procedure TAtlasTaskSetupDialog.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited ChangeScale(M, D, isDpiChange);
  // Schrift und Maße sind skaliert; Labels haben dabei ihre Höhe neu gerechnet, die Gruppen nicht.
  if FLayout <> nil then
  begin
    FLayout.FitFields;
  end;
end;

/// <summary>Gruppe und Muster des markierten Kandidaten.</summary>
procedure TAtlasTaskSetupDialog.BuildEditRow;
var
  mFlow: TFlowPanel;
  mKind: TAtlasTaskMatcherKind;
  mGroup: TAtlasTaskGroup;
begin
  mFlow := FLayout.NewFlow;
  FGroup := FLayout.NewField(mFlow, FTexts.GroupLabel, cComboWidth);
  for mGroup in cGroups do
  begin
    FGroup.Items.Add(FTexts.GroupName(mGroup));
  end;
  FGroup.OnChange := CandidateChange;
  FMatcher := FLayout.NewField(mFlow, FTexts.MatcherLabel, cComboWidth);
  for mKind in cMatcherKinds do
  begin
    FMatcher.Items.Add(FTexts.MatcherName(mKind));
  end;
  FMatcher.OnChange := CandidateChange;
end;

/// <summary>Ziel und „vor dem Build: warn“.</summary>
procedure TAtlasTaskSetupDialog.BuildTargetRow;
var
  mFlow: TFlowPanel;
  mCaption: string;
begin
  mFlow := FLayout.NewFlow;
  FTarget := FLayout.NewField(mFlow, FTexts.TargetLabel, cTargetWidth);
  FTarget.Items.BeginUpdate;
  try
    for mCaption in FTexts.TargetCaptions do
    begin
      FTarget.Items.Add(mCaption);
    end;
  finally
    FTarget.Items.EndUpdate;
  end;
  FTarget.ItemIndex := FModel.Target;
  FTarget.Enabled := FTarget.Items.Count > 1;
  FTarget.OnChange := OptionChange;
  FBeforeBuild := TCheckBox.Create(Self);
  FBeforeBuild.Caption := FTexts.BeforeBuildWarn;
  FBeforeBuild.Width := TextWidth(Font, FTexts.BeforeBuildWarn) + ScaleValue(TAtlasTaskSetupLayout.cCheckBoxExtra);
  FBeforeBuild.AlignWithMargins := True;
  // Oben wie die Beschriftungen neben den Auswahllisten.
  FBeforeBuild.Margins.SetBounds(ScaleValue(TAtlasTaskSetupLayout.cFlowMargin * 2),
    ScaleValue(TAtlasTaskSetupLayout.cFlowMargin + cRowLabelTop div 2), ScaleValue(TAtlasTaskSetupLayout.cFlowMargin),
    ScaleValue(TAtlasTaskSetupLayout.cFlowMargin));
  FBeforeBuild.Parent := mFlow;
  FBeforeBuild.Checked := FModel.BeforeBuildWarn;
  FBeforeBuild.OnClick := OptionChange;
end;

procedure TAtlasTaskSetupDialog.BuildButtons;
begin
  FButtons := TAtlasButtonRow.Create(Self);
  FButtons.Top := FLayout.BottomTop;
  FButtons.Margins.SetBounds(ScaleValue(cRowGap), ScaleValue(cRowGap div 2), ScaleValue(cRowGap),
    ScaleValue(cRowGap div 2));
  FButtons.Parent := FLayout.Bottom;
  FPreviewButton := FButtons.AddButton(FTexts.PreviewShow);
  FPreviewButton.OnClick := PreviewClick;
  // Breit genug für beide Aufschriften, damit der Knopf beim Umschalten nichts abschneidet.
  FPreviewButton.Width := Max(FButtons.ButtonWidth(FTexts.PreviewShow), FButtons.ButtonWidth(FTexts.PreviewHide));
  FApply := FButtons.AddButton(FTexts.CreateCaption(FModel.SelectedCount), TAtlasButtonKind.Default);
  FApply.ModalResult := mrOk;
  FButtons.AddButton(FTexts.Cancel, TAtlasButtonKind.Cancel);
end;

/// <summary>JSON der gewählten Aufgaben, unter den Knöpfen; anfangs zu.</summary>
procedure TAtlasTaskSetupDialog.BuildPreview;
begin
  FPreview := TMemo.Create(Self);
  FPreview.Top := FLayout.BottomTop;
  FPreview.Height := ScaleValue(cPreviewHeight);
  FPreview.AlignWithMargins := True;
  FPreview.Margins.SetBounds(ScaleValue(cRowGap), 0, ScaleValue(cRowGap), ScaleValue(cRowGap));
  FPreview.Align := alTop;
  FPreview.Visible := False;
  FPreview.Parent := FLayout.Bottom;
  FPreview.ReadOnly := True;
  FPreview.ScrollBars := ssBoth;
  FPreview.WordWrap := False;
  FPreview.Font.Name := 'Consolas';
  FPreview.Font.Size := cPreviewFontSize;
end;

/// <summary>Größe ziehbar (wie AllowResize, aber die Liste nimmt jede zusätzliche Fläche), Anfangsgröße höchstens
/// MaxInitialSize, Mindestbreite cMinWidth, Mindesthöhe aus TAtlasTaskSetupLayout.UpdateMinHeight.</summary>
procedure TAtlasTaskSetupDialog.BuildSize;
var
  mClientWidth, mClientHeight: Integer;
  mMax: TSize;
begin
  mClientWidth := ClientWidth;
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  // Der breitere Rahmen nimmt sonst Platz vom Inhalt.
  ClientWidth := mClientWidth;
  // Die Fließzeilen rechnen ihre Höhe (AutoSize, Umbruch) erst mit Fenster; ohne blieben sie bei der vorläufigen
  // Höhe, und die Starthöhe wäre zu klein.
  TAtlasTaskSetupLayout.RealizeTree(FLayout.Bottom);
  FLayout.FitFields;
  mClientHeight := FHeader.Top + FHeader.Height + FHeader.Margins.Bottom + ScaleValue(cListHeight) +
    FList.Margins.Bottom + FLayout.Bottom.Height;
  ClientHeight := mClientHeight;
  Constraints.MinWidth := ScaleValue(cMinWidth) + Width - ClientWidth;
  mMax := MaxInitialSize;
  if Width > mMax.cx then
  begin
    Width := Max(mMax.cx, Constraints.MinWidth);
  end;
  FLayout.UpdateMinHeight(FList);
  if Height > mMax.cy then
  begin
    Height := Max(mMax.cy, Constraints.MinHeight);
  end;
end;

procedure TAtlasTaskSetupDialog.Resize;
begin
  inherited Resize;
  // Nach dem Ausrichten haben die Fließzeilen bei der neuen Breite umgebrochen.
  if FLayout <> nil then
  begin
    FLayout.FitBottom;
    FLayout.UpdateMinHeight(FList);
  end;
end;

/// <summary>Voller Befehl und Hinweis der Zeile, auch wenn die Spalten gekürzt sind.</summary>
procedure TAtlasTaskSetupDialog.ListInfoTip(Sender: TObject; AItem: TListItem; var AInfoTip: string);
begin
  if AItem = nil then
  begin
    Exit;
  end;
  AInfoTip := AItem.Caption;
  if (AItem.SubItems.Count > 2) and (AItem.SubItems[2] <> '') then
  begin
    AInfoTip := AInfoTip + sLineBreak + AItem.SubItems[2];
  end;
end;

/// <summary>Zeilen der Liste aus dem Stand.</summary>
procedure TAtlasTaskSetupDialog.FillRows;
var
  mIndex: Integer;
  mItem: TListItem;
begin
  FUpdating := True;
  try
    FList.Items.BeginUpdate;
    try
      for mIndex := 0 to FModel.Count - 1 do
      begin
        mItem := FList.Items.Add;
        mItem.SubItems.Add('');
        mItem.SubItems.Add('');
        mItem.SubItems.Add('');
        mItem.Checked := FModel.Checked(mIndex);
        UpdateRow(mIndex);
      end;
    finally
      FList.Items.EndUpdate;
    end;
    TAtlasListView.ResortList(FList);
  finally
    FUpdating := False;
  end;
  FList.OnSelectItem := ListSelectItem;
  FList.OnItemChecked := ListItemChecked;
  if FList.Items.Count > 0 then
  begin
    FList.Items[0].Selected := True;
    FList.Items[0].Focused := True;
    ShowRow(FList.Items[0]);
  end
  else
  begin
    ShowRow(nil);
  end;
end;

/// <summary>Spalten der Zeile AIndex aus dem Stand.</summary>
procedure TAtlasTaskSetupDialog.UpdateRow(AIndex: Integer);
var
  mItem: TListItem;
  mCandidate: TAtlasTaskCandidate;
begin
  mItem := TAtlasListRows.FindRow(FList, AIndex);
  if mItem = nil then
  begin
    Exit;
  end;
  mCandidate := FModel.Candidate(AIndex);
  mItem.Caption := mCandidate.CommandLine;
  mItem.SubItems[0] := FTexts.GroupName(mCandidate.Group);
  mItem.SubItems[1] := FTexts.MatcherName(mCandidate.Matcher);
  mItem.SubItems[2] := FTexts.Note(mCandidate, FModel.IsNew(AIndex));
end;

/// <summary>Gruppe und Muster des markierten Kandidaten in den Auswahllisten; nur für neue änderbar.</summary>
procedure TAtlasTaskSetupDialog.ShowRow(AItem: TListItem);
var
  mCandidate: TAtlasTaskCandidate;
  mEditable: Boolean;
begin
  mEditable := (AItem <> nil) and FModel.IsNew(TAtlasListRows.RowIndexOf(AItem));
  FGroup.Enabled := mEditable;
  FMatcher.Enabled := mEditable;
  if AItem = nil then
  begin
    FGroup.ItemIndex := -1;
    FMatcher.ItemIndex := -1;
    Exit;
  end;
  mCandidate := FModel.Candidate(TAtlasListRows.RowIndexOf(AItem));
  FGroup.ItemIndex := IndexOfGroup(mCandidate.Group);
  FMatcher.ItemIndex := IndexOfMatcher(mCandidate.Matcher);
end;

/// <summary>Knopf, Haken „vor dem Build“ und Vorschau nach jeder Änderung.</summary>
procedure TAtlasTaskSetupDialog.UpdateState;
begin
  FApply.Caption := FTexts.CreateCaption(FModel.SelectedCount);
  // Die Zahl im Text ändert die Breite („57 Aufgaben anlegen“).
  FApply.Width := FButtons.ButtonWidth(FApply.Caption);
  FApply.Enabled := FModel.CanApply;
  FBeforeBuild.Enabled := FModel.HasSelectedCheck;
  if FBeforeBuild.Enabled then
  begin
    FBeforeBuild.Hint := '';
  end
  else
  begin
    FBeforeBuild.Hint := FTexts.NoGroupCheck;
    FBeforeBuild.ShowHint := True;
  end;
  if FPreview.Visible then
  begin
    FPreview.Lines.Text := FModel.Preview;
  end;
end;

procedure TAtlasTaskSetupDialog.ListSelectItem(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  if ASelected and not FUpdating then
  begin
    ShowRow(AItem);
  end;
end;

procedure TAtlasTaskSetupDialog.ListItemChecked(Sender: TObject; AItem: TListItem);
begin
  if FUpdating then
  begin
    Exit;
  end;
  FModel.SetChecked(TAtlasListRows.RowIndexOf(AItem), AItem.Checked);
  // Ein vorhandener Name lässt sich nicht anhaken.
  if AItem.Checked <> FModel.Checked(TAtlasListRows.RowIndexOf(AItem)) then
  begin
    FUpdating := True;
    try
      AItem.Checked := FModel.Checked(TAtlasListRows.RowIndexOf(AItem));
    finally
      FUpdating := False;
    end;
  end;
  UpdateState;
end;

/// <summary>Gruppe oder Muster des markierten Kandidaten geändert.</summary>
procedure TAtlasTaskSetupDialog.CandidateChange(Sender: TObject);
begin
  if FList.Selected = nil then
  begin
    Exit;
  end;
  if (Sender = FGroup) and (FGroup.ItemIndex >= 0) then
  begin
    FModel.SetGroup(TAtlasListRows.RowIndexOf(FList.Selected), cGroups[FGroup.ItemIndex]);
  end
  else if (Sender = FMatcher) and (FMatcher.ItemIndex >= 0) then
  begin
    FModel.SetMatcher(TAtlasListRows.RowIndexOf(FList.Selected), cMatcherKinds[FMatcher.ItemIndex]);
  end
  else
  begin
    Exit;
  end;
  UpdateRow(TAtlasListRows.RowIndexOf(FList.Selected));
  UpdateState;
end;

/// <summary>Ziel oder „vor dem Build: warn“ geändert.</summary>
procedure TAtlasTaskSetupDialog.OptionChange(Sender: TObject);
begin
  FModel.Target := FTarget.ItemIndex;
  FModel.BeforeBuildWarn := FBeforeBuild.Checked;
  UpdateState;
end;

procedure TAtlasTaskSetupDialog.PreviewClick(Sender: TObject);
var
  mDelta: Integer;
begin
  // Das Fenster wächst bzw. schrumpft um die Vorschau, die Liste behält ihre Höhe.
  mDelta := FPreview.Height + FPreview.Margins.Top + FPreview.Margins.Bottom;
  if not FPreview.Visible then
  begin
    FPreviewButton.Caption := FTexts.PreviewHide;
    FPreview.Lines.Text := FModel.Preview;
    ClientHeight := ClientHeight + mDelta;
    FPreview.Visible := True;
    FLayout.FitBottom;
    FLayout.UpdateMinHeight(FList);
  end
  else
  begin
    FPreviewButton.Caption := FTexts.PreviewShow;
    FPreview.Visible := False;
    FLayout.FitBottom;
    // Erst die Mindesthöhe senken, sonst hält sie das Fenster auf der alten Höhe.
    FLayout.UpdateMinHeight(FList);
    ClientHeight := ClientHeight - mDelta;
  end;
end;

class function TAtlasTaskSetupDialog.Execute(const AModel: IAtlasTaskSetupModel;
  const ATexts: TAtlasTaskSetupDialogTexts; const ATitle, AFound: string): Boolean;
var
  mDialog: TAtlasTaskSetupDialog;
begin
  mDialog := TAtlasTaskSetupDialog.CreateDialog(nil, AModel, ATexts, ATitle, AFound);
  try
    Result := mDialog.ShowModal = mrOk;
  finally
    mDialog.Free;
  end;
end;

end.
