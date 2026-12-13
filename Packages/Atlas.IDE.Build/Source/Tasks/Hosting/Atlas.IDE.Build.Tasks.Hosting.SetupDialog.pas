unit Atlas.IDE.Build.Tasks.Hosting.SetupDialog;

// Dialog „Projektaufgaben einrichten“ (#2298), reine VCL: ein Haken je Kandidat mit Befehl, Gruppe, Muster und
// Hinweis, darunter Gruppe und Muster des markierten Kandidaten zum Ändern, das Ziel (atlas.json der Gruppe oder des
// Projekts) und „vor dem Build: warn“; „Vorschau JSON“ klappt unten das JSON auf, das geschrieben würde.
//   Projektaufgaben einrichten · Atlas.groupproj
//   Gefunden in Tools/ (15) und .github/workflows/package-dependencies.yml
//   [x] pwsh Tools/Check-Delphi12.ps1        check   pwsh
//   [ ] pwsh Tools/Update-ConfigDoc.ps1      other   pwsh
//   Gruppe: [check v]  Muster: [pwsh v]
//   Ziel: [atlas.json neben Atlas.groupproj v]   [x] vor dem Build: warn
//                   [Vorschau JSON] [4 Aufgaben anlegen] [Abbrechen]
// Den Stand führt IAtlasTaskSetupModel (Atlas.IDE.Build.Tasks.Setup.Contract); der Dialog zeigt ihn an und gibt die
// Eingaben zurück. Die Texte kommen als TAtlasTaskSetupDialogTexts herein (Hosting kennt nur Contract). Enter legt
// an, Esc bricht ab.
// Anordnung ohne feste Lage: Fundzeile oben (bricht um), unten ein Block aus Gruppe/Muster, Ziel, Knöpfen und
// Vorschau (Fließzeilen, die umbrechen), dazwischen die Liste mit der Restfläche. Die Spalte „Hinweis“ füllt die
// Restbreite, der volle Text steht im Tooltip der Zeile. Die Größe ist änderbar; die Mindesthöhe lässt der Liste
// immer cListMinHeight (Resize rechnet sie neu, weil die Zeilen bei schmalem Fenster umbrechen).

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
  Atlas.IDE.Build.Tasks.Setup.Contract;

type
  TAtlasTaskSetupDialog = class(TAtlasDialog)
  public const
    /// <summary>Anfangsbreite und -höhe der Liste, logische Pixel.</summary>
    cDialogWidth = 760;
    cListHeight = 260;
    /// <summary>Mindestbreite des Inhalts und Mindesthöhe der Liste, logische Pixel.</summary>
    cMinWidth = 480;
    cListMinHeight = 100;
    cPreviewHeight = 160;
    cCommandWidth = 300;
    cGroupWidth = 70;
    cMatcherWidth = 80;
    /// <summary>Mindestbreite der füllenden Spalte „Hinweis“, logische Pixel.</summary>
    cNoteMinWidth = 120;
    cComboWidth = 110;
    cTargetWidth = 220;
    /// <summary>Platz für das Kästchen vor dem Text eines TCheckBox, logische Pixel.</summary>
    cCheckBoxExtra = 24;
    /// <summary>Rand der Steuerelemente in Fließzeilen (R-RASTER-03), logische Pixel.</summary>
    cFlowMargin = 3;
  private
    FModel: IAtlasTaskSetupModel;
    FTexts: TAtlasTaskSetupDialogTexts;
    FHeader: TAtlasWrapLabel;
    FList: TAtlasListView;
    FBottom: TPanel;
    FFields: TArray<TPanel>;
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
    procedure BuildBottom;
    procedure BuildList;
    procedure BuildEditRow;
    procedure BuildTargetRow;
    procedure BuildButtons;
    procedure BuildPreview;
    procedure BuildSize;
    /// <summary>Oberkante unter dem bisher Untersten im unteren Block (alTop ordnet nach Top).</summary>
    function BottomTop: Integer;
    /// <summary>Fließzeile im unteren Block, unter allem bisher darin.</summary>
    function NewFlow: TFlowPanel;
    /// <summary>Beschriftung ACaption und Auswahlliste (Breite AWidth96) als Gruppe, die zusammen umbricht.</summary>
    function NewField(AFlow: TFlowPanel; const ACaption: string; AWidth96: Integer): TComboBox;
    /// <summary>Mindesthöhe so, dass die Liste cListMinHeight behält (bei jeder Breite und mit Vorschau).</summary>
    procedure UpdateMinHeight;
    /// <summary>Höhe des unteren Blocks aus den tatsächlichen Höhen seiner sichtbaren Zeilen samt Rändern.</summary>
    procedure FitBottom;
    /// <summary>Gruppe aus Beschriftung und Auswahlliste nach den tatsächlichen Maßen anordnen.</summary>
    procedure FitField(AGroup: TPanel);
    /// <summary>Alle Gruppen anordnen, danach FitBottom.</summary>
    procedure FitFields;
    procedure ListInfoTip(Sender: TObject; AItem: TListItem; var AInfoTip: string);
    procedure FillRows;
    procedure ShowRow(AItem: TListItem);
    procedure UpdateRow(AIndex: Integer);
    procedure UpdateState;
    procedure ListSelectItem(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    procedure ListItemChecked(Sender: TObject; AItem: TListItem);
    procedure GroupChange(Sender: TObject);
    procedure MatcherChange(Sender: TObject);
    procedure TargetChange(Sender: TObject);
    procedure BeforeBuildClick(Sender: TObject);
    procedure PreviewClick(Sender: TObject);
  protected
    procedure Resize; override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
  public
    constructor CreateDialog(AOwner: TComponent; const AModel: IAtlasTaskSetupModel;
      const ATexts: TAtlasTaskSetupDialogTexts; const ATitle, AFound: string);
    /// <summary>Modal zeigen; True nach „Anlegen“, die Eingaben stehen dann in AModel.</summary>
    class function Execute(const AModel: IAtlasTaskSetupModel; const ATexts: TAtlasTaskSetupDialogTexts;
      const ATitle, AFound: string): Boolean; static;
    property List: TAtlasListView read FList;
    property Header: TAtlasWrapLabel read FHeader;
    property ApplyButton: TButton read FApply;
    property PreviewButton: TButton read FPreviewButton;
    property PreviewMemo: TMemo read FPreview;
  end;

implementation

uses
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

/// <summary>AControl und allen Steuerelementen darin ein Fenster geben (der Parent hat schon eins).</summary>
procedure RealizeTree(AControl: TWinControl);
var
  mIndex: Integer;
begin
  AControl.HandleNeeded;
  for mIndex := 0 to AControl.ControlCount - 1 do
  begin
    if AControl.Controls[mIndex] is TWinControl then
    begin
      RealizeTree(TWinControl(AControl.Controls[mIndex]));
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
  BuildBottom;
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

/// <summary>Unterer Block (Gruppe/Muster, Ziel, Knöpfe, Vorschau); seine Höhe folgt dem Inhalt.</summary>
procedure TAtlasTaskSetupDialog.BuildBottom;
begin
  FBottom := TPanel.Create(Self);
  FBottom.BevelOuter := bvNone;
  FBottom.Caption := '';
  FBottom.ShowCaption := False;
  FBottom.Align := alBottom;
  // Kein AutoSize: Ohne sichtbares Fenster wächst der Block erst, nachdem das Formular ausgerichtet ist, und
  // ragt dann unten hinaus. FitBottom setzt die Höhe selbst.
  FBottom.Parent := Self;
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
  FList.AddColumn(FTexts.ColumnCommand, cCommandWidth);
  FList.AddColumn(FTexts.ColumnGroup, cGroupWidth);
  FList.AddColumn(FTexts.ColumnMatcher, cMatcherWidth);
  FList.AddColumn(FTexts.ColumnNote, cNoteMinWidth);
  FList.FillColumn(FList.Columns.Count - 1, cNoteMinWidth);
end;

function TAtlasTaskSetupDialog.BottomTop: Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 0 to FBottom.ControlCount - 1 do
  begin
    Result := Max(Result, FBottom.Controls[mIndex].Top + FBottom.Controls[mIndex].Height + 1);
  end;
end;

function TAtlasTaskSetupDialog.NewFlow: TFlowPanel;
begin
  Result := TFlowPanel.Create(Self);
  // Lage vor Align und Parent: alTop ordnet nach Top.
  Result.Top := BottomTop;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
  Result.ShowCaption := False;
  Result.AutoWrap := True;
  Result.AutoSize := True;
  Result.AlignWithMargins := True;
  // Die Steuerelemente tragen selbst cFlowMargin; zusammen ergibt das cRowGap zum Fensterrand.
  Result.Margins.SetBounds(ScaleValue(cRowGap - cFlowMargin), 0, ScaleValue(cRowGap - cFlowMargin), 0);
  Result.Align := alTop;
  Result.Parent := FBottom;
end;

function TAtlasTaskSetupDialog.NewField(AFlow: TFlowPanel; const ACaption: string; AWidth96: Integer): TComboBox;
var
  mGroup: TPanel;
  mLabel: TLabel;
begin
  mGroup := TPanel.Create(Self);
  mGroup.BevelOuter := bvNone;
  mGroup.Caption := '';
  mGroup.ShowCaption := False;
  mGroup.AlignWithMargins := True;
  mGroup.Margins.SetBounds(ScaleValue(cFlowMargin), ScaleValue(cFlowMargin), ScaleValue(cFlowMargin),
    ScaleValue(cFlowMargin));
  // Kein AutoSize: Nach ScaleForPPI wuchs das Label (neue Schrift), das Panel blieb bei der alten Höhe. FitField
  // setzt Größe und Lage aus den tatsächlichen Maßen.
  mGroup.Parent := AFlow;
  mLabel := TLabel.Create(Self);
  mLabel.Parent := mGroup;
  mLabel.Caption := ACaption;
  mLabel.Left := 0;
  Result := TComboBox.Create(Self);
  Result.Parent := mGroup;
  Result.Style := csDropDownList;
  Result.Width := ScaleValue(AWidth96);
  FFields := FFields + [mGroup];
  FitField(mGroup);
end;

procedure TAtlasTaskSetupDialog.FitField(AGroup: TPanel);
var
  mLabel, mCombo: TControl;
begin
  if AGroup.ControlCount < 2 then
  begin
    Exit;
  end;
  mLabel := AGroup.Controls[0];
  mCombo := AGroup.Controls[1];
  mCombo.Left := mLabel.Left + mLabel.Width + ScaleValue(cRowGap);
  mCombo.Top := 0;
  AGroup.SetBounds(AGroup.Left, AGroup.Top, mCombo.Left + mCombo.Width, Max(mCombo.Height, mLabel.Height));
  // Beschriftung senkrecht mittig zur Auswahlliste.
  mLabel.Top := (AGroup.Height - mLabel.Height) div 2;
end;

procedure TAtlasTaskSetupDialog.FitFields;
var
  mGroup: TPanel;
begin
  for mGroup in FFields do
  begin
    FitField(mGroup);
  end;
  FitBottom;
end;

procedure TAtlasTaskSetupDialog.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited ChangeScale(M, D, isDpiChange);
  // Schrift und Maße sind skaliert; Labels haben dabei ihre Höhe neu gerechnet, die Gruppen nicht.
  FitFields;
end;

/// <summary>Gruppe und Muster des markierten Kandidaten.</summary>
procedure TAtlasTaskSetupDialog.BuildEditRow;
var
  mFlow: TFlowPanel;
  mKind: TAtlasTaskMatcherKind;
  mGroup: TAtlasTaskGroup;
begin
  mFlow := NewFlow;
  FGroup := NewField(mFlow, FTexts.GroupLabel, cComboWidth);
  for mGroup in cGroups do
  begin
    FGroup.Items.Add(FTexts.GroupName(mGroup));
  end;
  FGroup.OnChange := GroupChange;
  FMatcher := NewField(mFlow, FTexts.MatcherLabel, cComboWidth);
  for mKind in cMatcherKinds do
  begin
    FMatcher.Items.Add(FTexts.MatcherName(mKind));
  end;
  FMatcher.OnChange := MatcherChange;
end;

/// <summary>Ziel und „vor dem Build: warn“.</summary>
procedure TAtlasTaskSetupDialog.BuildTargetRow;
var
  mFlow: TFlowPanel;
  mCaption: string;
begin
  mFlow := NewFlow;
  FTarget := NewField(mFlow, FTexts.TargetLabel, cTargetWidth);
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
  FTarget.OnChange := TargetChange;
  FBeforeBuild := TCheckBox.Create(Self);
  FBeforeBuild.Caption := FTexts.BeforeBuildWarn;
  FBeforeBuild.Width := TextWidth(Font, FTexts.BeforeBuildWarn) + ScaleValue(cCheckBoxExtra);
  FBeforeBuild.AlignWithMargins := True;
  // Oben wie die Beschriftungen neben den Auswahllisten.
  FBeforeBuild.Margins.SetBounds(ScaleValue(cFlowMargin * 2), ScaleValue(cFlowMargin + cRowLabelTop div 2),
    ScaleValue(cFlowMargin), ScaleValue(cFlowMargin));
  FBeforeBuild.Parent := mFlow;
  FBeforeBuild.Checked := FModel.BeforeBuildWarn;
  FBeforeBuild.OnClick := BeforeBuildClick;
end;

procedure TAtlasTaskSetupDialog.BuildButtons;
begin
  FButtons := TAtlasButtonRow.Create(Self);
  FButtons.Top := BottomTop;
  FButtons.Margins.SetBounds(ScaleValue(cRowGap), ScaleValue(cRowGap div 2), ScaleValue(cRowGap),
    ScaleValue(cRowGap div 2));
  FButtons.Parent := FBottom;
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
  FPreview.Top := BottomTop;
  FPreview.Height := ScaleValue(cPreviewHeight);
  FPreview.AlignWithMargins := True;
  FPreview.Margins.SetBounds(ScaleValue(cRowGap), 0, ScaleValue(cRowGap), ScaleValue(cRowGap));
  FPreview.Align := alTop;
  FPreview.Visible := False;
  FPreview.Parent := FBottom;
  FPreview.ReadOnly := True;
  FPreview.ScrollBars := ssBoth;
  FPreview.WordWrap := False;
  FPreview.Font.Name := 'Consolas';
  FPreview.Font.Size := cPreviewFontSize;
end;

/// <summary>Größe ziehbar (wie AllowResize, aber die Liste nimmt jede zusätzliche Fläche), Anfangsgröße höchstens
/// MaxInitialSize, Mindestbreite cMinWidth, Mindesthöhe aus UpdateMinHeight.</summary>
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
  RealizeTree(FBottom);
  FitFields;
  mClientHeight := FHeader.Top + FHeader.Height + FHeader.Margins.Bottom + ScaleValue(cListHeight) +
    FList.Margins.Bottom + FBottom.Height;
  ClientHeight := mClientHeight;
  Constraints.MinWidth := ScaleValue(cMinWidth) + Width - ClientWidth;
  mMax := MaxInitialSize;
  if Width > mMax.cx then
  begin
    Width := Max(mMax.cx, Constraints.MinWidth);
  end;
  UpdateMinHeight;
  if Height > mMax.cy then
  begin
    Height := Max(mMax.cy, Constraints.MinHeight);
  end;
end;

procedure TAtlasTaskSetupDialog.UpdateMinHeight;
var
  mNeeded: Integer;
begin
  if (FList = nil) or (FBottom = nil) or not HandleAllocated then
  begin
    Exit;
  end;
  // Alles außer der Liste plus ihre Mindesthöhe; bei schmalem Fenster brechen die Zeilen um und brauchen mehr.
  mNeeded := Height - FList.Height + ScaleValue(cListMinHeight);
  if Constraints.MinHeight <> mNeeded then
  begin
    Constraints.MinHeight := mNeeded;
  end;
end;

procedure TAtlasTaskSetupDialog.FitBottom;
var
  mIndex, mHeight: Integer;
  mControl: TControl;
begin
  if FBottom = nil then
  begin
    Exit;
  end;
  mHeight := 0;
  for mIndex := 0 to FBottom.ControlCount - 1 do
  begin
    mControl := FBottom.Controls[mIndex];
    if mControl.Visible then
    begin
      Inc(mHeight, mControl.Margins.Top + mControl.Height + mControl.Margins.Bottom);
    end;
  end;
  if FBottom.Height <> mHeight then
  begin
    // Richtet das Formular neu aus: Die Liste gibt die Höhe ab bzw. bekommt sie.
    FBottom.Height := mHeight;
  end;
end;

procedure TAtlasTaskSetupDialog.Resize;
begin
  inherited Resize;
  // Nach dem Ausrichten haben die Fließzeilen bei der neuen Breite umgebrochen.
  FitBottom;
  UpdateMinHeight;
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
  mItem := FList.Items[AIndex];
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
  mEditable := (AItem <> nil) and FModel.IsNew(AItem.Index);
  FGroup.Enabled := mEditable;
  FMatcher.Enabled := mEditable;
  if AItem = nil then
  begin
    FGroup.ItemIndex := -1;
    FMatcher.ItemIndex := -1;
    Exit;
  end;
  mCandidate := FModel.Candidate(AItem.Index);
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
  FModel.SetChecked(AItem.Index, AItem.Checked);
  // Ein vorhandener Name lässt sich nicht anhaken.
  if AItem.Checked <> FModel.Checked(AItem.Index) then
  begin
    FUpdating := True;
    try
      AItem.Checked := FModel.Checked(AItem.Index);
    finally
      FUpdating := False;
    end;
  end;
  UpdateState;
end;

procedure TAtlasTaskSetupDialog.GroupChange(Sender: TObject);
begin
  if (FList.Selected <> nil) and (FGroup.ItemIndex >= 0) then
  begin
    FModel.SetGroup(FList.Selected.Index, cGroups[FGroup.ItemIndex]);
    UpdateRow(FList.Selected.Index);
    UpdateState;
  end;
end;

procedure TAtlasTaskSetupDialog.MatcherChange(Sender: TObject);
begin
  if (FList.Selected <> nil) and (FMatcher.ItemIndex >= 0) then
  begin
    FModel.SetMatcher(FList.Selected.Index, cMatcherKinds[FMatcher.ItemIndex]);
    UpdateRow(FList.Selected.Index);
    UpdateState;
  end;
end;

procedure TAtlasTaskSetupDialog.TargetChange(Sender: TObject);
begin
  FModel.Target := FTarget.ItemIndex;
end;

procedure TAtlasTaskSetupDialog.BeforeBuildClick(Sender: TObject);
begin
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
    FitBottom;
    UpdateMinHeight;
  end
  else
  begin
    FPreviewButton.Caption := FTexts.PreviewShow;
    FPreview.Visible := False;
    FitBottom;
    // Erst die Mindesthöhe senken, sonst hält sie das Fenster auf der alten Höhe.
    UpdateMinHeight;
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
