/// <summary>Dialog „Muster in Unterdrückungen und Baseline“, reine VCL und modal.</summary>
/// <remarks>
/// Dialog „Muster in Unterdrückungen und Baseline“ (#2614), reine VCL und modal:
///   Hinweis: Nichts wird geändert oder gesendet, bevor Sie eine Schaltfläche drücken.
///   Zeile: wie viele Regeln mit Mustern in wie vielen Dateien
///   Gruppen (Regel · Fälle · Merkmale)      | Einzelheiten und Vorschlag [Memo, schreibgeschützt]
///   Statuszeile
///   [Übernehmen] [Als Issue-Text kopieren] [Muster als Fehlalarm melden …]                  [Schließen]
/// „Übernehmen“ gibt es nur, wo die Regel die Option des Vorschlags schon hat (Applicable); sonst bleibt der
/// Issue-Text.
/// Die Texte zu den Gruppen baut IAtlasPatternText der Sitzung; „Übernehmen“, Zwischenablage und „Muster als Fehlalarm
/// melden“ kommen über TAtlasPatternActions von der Shell des Moduls (Tests setzen eigene).</remarks>
unit Atlas.IDE.Rules.Patterns.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Rules.Patterns.Contract;

type
  TAtlasPatternDialog = class(TAtlasDialog)
  private
    FSession: TAtlasPatternSession;
    FActions: TAtlasPatternActions;
    /// <summary>Die Gruppen aller Regeln in der Reihenfolge der Liste.</summary>
    FGroups: TArray<TAtlasPatternGroup>;
    FNote: TLabel;
    FInfo: TAtlasNoteLabel;
    FGroupList: TListBox;
    FDetail: TMemo;
    FStatus: TLabel;
    FApply: TButton;
    FCopy: TButton;
    FReport: TButton;
    FClose: TButton;
    /// <summary>Hinweis und Zeile mit der Zusammenfassung anlegen.</summary>
    procedure CreateHead;
    /// <summary>Liste der Gruppen und Feld der Einzelheiten anlegen.</summary>
    procedure CreateBody;
    /// <summary>Statuszeile und Knöpfe unten anlegen.</summary>
    procedure CreateFoot;
    /// <summary>Text AText in die Statuszeile setzen.</summary>
    procedure SetStatus(const AText: string);
    /// <summary>„Übernehmen“ ist für die Gruppe möglich: eine Option oder Ausnahme, die die Regel schon hat.</summary>
    function CanApply(const AGroup: TAtlasPatternGroup): Boolean;
    /// <summary>Einzelheiten der gewählten Gruppe zeigen; ohne passende Option der Regel einen Hinweis.</summary>
    procedure ShowSelected;
    /// <summary>Knöpfe nach der Auswahl und den vorhandenen Aktionen freigeben.</summary>
    procedure UpdateButtons;
    /// <summary>Gruppe gewählt: Einzelheiten zeigen.</summary>
    procedure ListClick(Sender: TObject);
    /// <summary>Knopf „Übernehmen“: Vorschlag in atlas.json schreiben.</summary>
    procedure ApplyClick(Sender: TObject);
    /// <summary>Knopf „Als Issue-Text kopieren“.</summary>
    procedure CopyClick(Sender: TObject);
    /// <summary>Knopf „Muster als Fehlalarm melden …“.</summary>
    procedure ReportClick(Sender: TObject);
  protected
    procedure DoShow; override;
  public
    /// <summary>Dialog zur Sitzung ASession mit den Aktionen AActions.</summary>
    constructor CreateDialog(AOwner: TComponent; const ASession: TAtlasPatternSession;
      const AActions: TAtlasPatternActions);
    destructor Destroy; override;
    /// <summary>Liste füllen; braucht ein Fenster (DoShow, Tests nach HandleNeeded).</summary>
    procedure Fill;
    /// <summary>Die gewählte Gruppe; False ohne Wahl.</summary>
    function Selected(out AGroup: TAtlasPatternGroup): Boolean;
    /// <summary>Dialog modal zeigen und danach freigeben.</summary>
    class procedure Execute(const ASession: TAtlasPatternSession; const AActions: TAtlasPatternActions); static;
    /// <summary>Hinweis oben.</summary>
    property NoteLabel: TLabel read FNote;
    /// <summary>Zeile mit der Zusammenfassung.</summary>
    property InfoLabel: TAtlasNoteLabel read FInfo;
    /// <summary>Liste der Gruppen.</summary>
    property GroupList: TListBox read FGroupList;
    /// <summary>Einzelheiten der gewählten Gruppe.</summary>
    property DetailMemo: TMemo read FDetail;
    /// <summary>Statuszeile.</summary>
    property StatusLabel: TLabel read FStatus;
    /// <summary>Knopf „Übernehmen“.</summary>
    property ApplyButton: TButton read FApply;
    /// <summary>Knopf „Als Issue-Text kopieren“.</summary>
    property CopyButton: TButton read FCopy;
    /// <summary>Knopf „Muster als Fehlalarm melden …“.</summary>
    property ReportButton: TButton read FReport;
  end;

implementation

uses
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Rules.Patterns.Hosting.Texts;

const
  // Maße in logischen Pixeln (96 dpi).
  cDialogWidth = 860;
  cDialogHeight = 540;
  cGap = 8;
  cNoteHeight = 34;
  cInfoHeight = 34;
  cLabelHeight = 18;
  cListWidth = 400;
  cStatusHeight = 20;
  cButtonRowHeight = 28;

{ TAtlasPatternDialog }

constructor TAtlasPatternDialog.CreateDialog(AOwner: TComponent; const ASession: TAtlasPatternSession;
  const AActions: TAtlasPatternActions);
var
  mRule: TAtlasRulePatterns;
begin
  inherited CreateDialog(AOwner, '', cDialogWidth);
  FSession := ASession;
  FActions := AActions;
  for mRule in ASession.Found.Rules do
  begin
    FGroups := FGroups + mRule.Groups;
  end;
  Caption := TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.Title);
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu, biMaximize];
  ClientHeight := ScaleValue(cDialogHeight);
  CreateHead;
  CreateBody;
  CreateFoot;
  UpdateButtons;
  ActiveControl := FGroupList;
end;

destructor TAtlasPatternDialog.Destroy;
begin
  FSession := Default(TAtlasPatternSession);
  FActions := Default(TAtlasPatternActions);
  FGroups := nil;
  inherited Destroy;
end;

procedure TAtlasPatternDialog.DoShow;
begin
  inherited;
  // Die Liste braucht ein Fenster: erst hier füllen.
  Fill;
end;

/// <summary>Oben der Hinweis und die Zeile zur Auswertung.</summary>
procedure TAtlasPatternDialog.CreateHead;
var
  mWidth: Integer;
begin
  mWidth := cDialogWidth - 2 * cGap;
  FNote := TAtlasWrapLabel.Create(Self);
  FNote.Parent := Self;
  FNote.AutoSize := False;
  FNote.SetBounds(ScaleValue(cGap), ScaleValue(cGap), ScaleValue(mWidth), ScaleValue(cNoteHeight));
  FNote.Anchors := [akLeft, akTop, akRight];
  FNote.Caption := TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.Note);
  FInfo := TAtlasNoteLabel.Create(Self);
  FInfo.Parent := Self;
  FInfo.AutoSize := False;
  FInfo.SetBounds(ScaleValue(cGap), ScaleValue(cGap + cNoteHeight), ScaleValue(mWidth), ScaleValue(cInfoHeight));
  FInfo.Anchors := [akLeft, akTop, akRight];
  if Length(FGroups) > 0 then
  begin
    FInfo.ShowNote(FSession.Text.Summary(FSession.Found), TAtlasSignalKind.Info);
  end
  else
  begin
    FInfo.ShowNote(FSession.Text.Summary(FSession.Found), TAtlasSignalKind.Warn);
  end;
end;

/// <summary>Links die Gruppen, rechts die Einzelheiten der gewählten Gruppe.</summary>
procedure TAtlasPatternDialog.CreateBody;
var
  mTop, mBottom, mDetailLeft: Integer;
  mGroupsLabel, mDetailLabel: TLabel;
begin
  mTop := cGap + cNoteHeight + cInfoHeight + cGap;
  mBottom := cDialogHeight - cGap - cButtonRowHeight - cGap - cStatusHeight - cGap;
  mDetailLeft := cGap + cListWidth + cGap;
  mGroupsLabel := TLabel.Create(Self);
  mGroupsLabel.Parent := Self;
  mGroupsLabel.SetBounds(ScaleValue(cGap), ScaleValue(mTop), ScaleValue(cListWidth), ScaleValue(cLabelHeight));
  mGroupsLabel.ShowAccelChar := False;
  mGroupsLabel.Caption := TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.GroupsLabel);
  FGroupList := TAtlasListBox.Create(Self);
  FGroupList.Parent := Self;
  FGroupList.SetBounds(ScaleValue(cGap), ScaleValue(mTop + cLabelHeight), ScaleValue(cListWidth),
    ScaleValue(mBottom - mTop - cLabelHeight));
  FGroupList.Anchors := [akLeft, akTop, akBottom];
  FGroupList.OnClick := ListClick;
  mDetailLabel := TLabel.Create(Self);
  mDetailLabel.Parent := Self;
  mDetailLabel.SetBounds(ScaleValue(mDetailLeft), ScaleValue(mTop),
    ScaleValue(cDialogWidth - mDetailLeft - cGap), ScaleValue(cLabelHeight));
  mDetailLabel.ShowAccelChar := False;
  mDetailLabel.Anchors := [akLeft, akTop, akRight];
  mDetailLabel.Caption := TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.DetailLabel);
  FDetail := TMemo.Create(Self);
  FDetail.Parent := Self;
  FDetail.SetBounds(ScaleValue(mDetailLeft), ScaleValue(mTop + cLabelHeight),
    ScaleValue(cDialogWidth - mDetailLeft - cGap), ScaleValue(mBottom - mTop - cLabelHeight));
  FDetail.Anchors := [akLeft, akTop, akRight, akBottom];
  FDetail.ReadOnly := True;
  FDetail.ScrollBars := ssVertical;
  FDetail.WantTabs := False;
end;

/// <summary>Unten die Statuszeile und die Knöpfe.</summary>
procedure TAtlasPatternDialog.CreateFoot;
var
  mTop, mLeft: Integer;
  mButton: TButton;
begin
  mTop := cDialogHeight - cGap - cButtonRowHeight;
  FStatus := TLabel.Create(Self);
  FStatus.Parent := Self;
  FStatus.AutoSize := False;
  FStatus.ShowAccelChar := False;
  FStatus.SetBounds(ScaleValue(cGap), ScaleValue(mTop - cGap - cStatusHeight),
    ScaleValue(cDialogWidth - 2 * cGap), ScaleValue(cStatusHeight));
  FStatus.Anchors := [akLeft, akRight, akBottom];
  FClose := NewFooterButton(Self, TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.Close), nil);
  FReport := NewFooterButton(Self, TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.Report),
    ReportClick);
  FCopy := NewFooterButton(Self, TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.Copy),
    CopyClick);
  FApply := NewFooterButton(Self, TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.Apply),
    ApplyClick);
  FClose.Cancel := True;
  FClose.ModalResult := mrCancel;
  // Von rechts nach links: Schließen, Melden, Kopieren, Übernehmen.
  mLeft := ScaleValue(cDialogWidth - cGap);
  for mButton in TArray<TButton>.Create(FClose, FReport, FCopy, FApply) do
  begin
    Dec(mLeft, mButton.Width);
    mButton.Left := mLeft;
    mButton.Top := ScaleValue(mTop);
    mButton.Height := ScaleValue(cButtonRowHeight);
    mButton.Anchors := [akRight, akBottom];
    Dec(mLeft, ScaleValue(cGap));
  end;
end;

procedure TAtlasPatternDialog.SetStatus(const AText: string);
begin
  FStatus.Caption := AText;
end;

procedure TAtlasPatternDialog.Fill;
var
  mGroup: TAtlasPatternGroup;
begin
  if FGroupList.Items.Count > 0 then
  begin
    Exit;
  end;
  FGroupList.Items.BeginUpdate;
  try
    for mGroup in FGroups do
    begin
      FGroupList.Items.Add(FSession.Text.GroupLine(mGroup));
    end;
  finally
    FGroupList.Items.EndUpdate;
  end;
  if FGroupList.Items.Count > 0 then
  begin
    FGroupList.ItemIndex := 0;
  end
  else
  begin
    FDetail.Lines.Text := TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.Empty);
  end;
  ShowSelected;
end;

function TAtlasPatternDialog.Selected(out AGroup: TAtlasPatternGroup): Boolean;
begin
  Result := (FGroupList.ItemIndex >= 0) and (FGroupList.ItemIndex < Length(FGroups));
  if Result then
  begin
    AGroup := FGroups[FGroupList.ItemIndex];
  end
  else
  begin
    AGroup := Default(TAtlasPatternGroup);
  end;
end;

function TAtlasPatternDialog.CanApply(const AGroup: TAtlasPatternGroup): Boolean;
begin
  Result := AGroup.Applicable and (AGroup.Suggestion in [TAtlasPatternSuggestion.Option,
    TAtlasPatternSuggestion.Exclude]);
end;

/// <summary>Einzelheiten der gewählten Gruppe zeigen und die Knöpfe nachziehen.</summary>
procedure TAtlasPatternDialog.ShowSelected;
var
  mGroup: TAtlasPatternGroup;
begin
  if Selected(mGroup) then
  begin
    FDetail.Lines.Text := FSession.Text.Detail(mGroup);
    // Ein Vorschlag ohne Option der Regel lässt sich nur als Text weitergeben.
    if not CanApply(mGroup) then
    begin
      SetStatus(TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.NotApplicable));
    end
    else
    begin
      SetStatus('');
    end;
  end;
  UpdateButtons;
end;

procedure TAtlasPatternDialog.UpdateButtons;
var
  mGroup: TAtlasPatternGroup;
  mHas: Boolean;
begin
  mHas := Selected(mGroup);
  FApply.Enabled := mHas and Assigned(FActions.Apply) and CanApply(mGroup);
  FCopy.Enabled := mHas and Assigned(FActions.CopyText);
  FReport.Enabled := mHas and Assigned(FActions.ReportFalseAlarm);
end;

procedure TAtlasPatternDialog.ListClick(Sender: TObject);
begin
  ShowSelected;
end;

procedure TAtlasPatternDialog.ApplyClick(Sender: TObject);
var
  mGroup: TAtlasPatternGroup;
begin
  if Selected(mGroup) and Assigned(FActions.Apply) then
  begin
    SetStatus(FActions.Apply(mGroup));
  end;
end;

procedure TAtlasPatternDialog.CopyClick(Sender: TObject);
var
  mGroup: TAtlasPatternGroup;
begin
  if not Selected(mGroup) then
  begin
    SetStatus(TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.NothingToCopy));
    Exit;
  end;
  if Assigned(FActions.CopyText) then
  begin
    FActions.CopyText(FSession.Text.IssueText(mGroup));
    SetStatus(TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.Copied));
  end;
end;

procedure TAtlasPatternDialog.ReportClick(Sender: TObject);
var
  mGroup: TAtlasPatternGroup;
begin
  if Selected(mGroup) and Assigned(FActions.ReportFalseAlarm) then
  begin
    FActions.ReportFalseAlarm(mGroup);
  end;
end;

class procedure TAtlasPatternDialog.Execute(const ASession: TAtlasPatternSession;
  const AActions: TAtlasPatternActions);
var
  mDialog: TAtlasPatternDialog;
begin
  mDialog := TAtlasPatternDialog.CreateDialog(nil, ASession, AActions);
  try
    mDialog.ShowModal;
  finally
    mDialog.Free;
  end;
end;

end.
