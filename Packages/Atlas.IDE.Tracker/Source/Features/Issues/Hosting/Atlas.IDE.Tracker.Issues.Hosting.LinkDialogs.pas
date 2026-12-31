/// <summary>Dialoge zu Abhängigkeiten und Unteraufgaben (#1279), reine VCL ohne Open Tools API.</summary>
/// <remarks>
/// - TAtlasSubtaskDialog „Unteraufgabe zu ATL-12 anlegen“: Projekt
///   (vorbelegt, das des übergeordneten Issues), Titel, Beschreibung als
///   Markdown; „Anlegen“ erst mit Titel. Gesendet wird vom Aufrufer.
/// - TAtlasIssueLinkDialog „ATL-12 verknüpfen“: Art („ATL-12 hängt ab von …“
///   bzw. „ATL-12 blockiert …“) und Kennung des anderen Issues; „Verknüpfen“
///   erst mit gültiger Kennung, die nicht das Issue selbst ist.
/// - TAtlasBlockedPrompt: Rückfrage beim Beginnen „ATL-129 blockiert dieses
///   Issue und ist noch offen“ mit „Trotzdem beginnen“, „ATL-129 ansehen“ und
///   Abbrechen.
/// - TAtlasLinkDialogs: diese Dialoge und die Rückfrage zum Sprint
///   (Hosting.SprintDialog) hinter IAtlasLinkDialogs.
/// Das Kennungsfeld nimmt Kennung oder Adresse wie „Issue anzeigen …“; was
/// gültig ist, sagt TAtlasLinkKeyForm.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.LinkDialogs;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tracker.Issues.Contract.Links;

type
  TAtlasSubtaskDialog = class(TAtlasDialog)
  private
    FProject: TLabel;
    FTitleLabel: TLabel;
    FTitle: TEdit;
    FDescriptionLabel: TLabel;
    FDescription: TMemo;
    FOk: TButton;
    FCancel: TButton;
    /// <summary>Schalter ACaption mit Klick AClick in AParent anlegen.</summary>
    function AddButton(AParent: TWinControl; const ACaption: string; AClick: TNotifyEvent): TButton;
    /// <summary>Beschriftung ACaption bei ATop anlegen.</summary>
    function AddLabel(const ACaption: string; ATop: Integer): TLabel;
    /// <summary>Titel geändert: OK nur mit Titel.</summary>
    procedure TitleChange(Sender: TObject);
    /// <summary>Anlegen, sofern ein Titel eingetragen ist.</summary>
    procedure OkClick(Sender: TObject);
    /// <summary>Abbrechen.</summary>
    procedure CancelClick(Sender: TObject);
  public
    /// <summary>AParentKey: übergeordnetes Issue; AProject: Projekt, in dem die Unteraufgabe entsteht.</summary>
    constructor CreateDialog(AOwner: TComponent; const AParentKey, AProject: string);
    /// <summary>Titel ohne Leerraum am Rand.</summary>
    function IssueTitle: string;
    /// <summary>Eingetragene Beschreibung.</summary>
    function Description: string;
    /// <summary>Zeigt den Dialog modal; True mit Titel und Beschreibung.</summary>
    class function Execute(const AParentKey, AProject: string; out ATitle, ADescription: string): Boolean; static;
    /// <summary>Beschriftung des Projekts.</summary>
    property ProjectLabel: TLabel read FProject;
    /// <summary>Eingabe des Titels.</summary>
    property TitleEdit: TEdit read FTitle;
    /// <summary>Eingabe der Beschreibung.</summary>
    property DescriptionMemo: TMemo read FDescription;
    /// <summary>Schalter OK.</summary>
    property OkButton: TButton read FOk;
    /// <summary>Schalter Abbrechen.</summary>
    property CancelButton: TButton read FCancel;
  end;

  TAtlasIssueLinkDialog = class(TAtlasDialog)
  private
    FKey: string;
    FForm: TAtlasLinkKeyForm;
    FDependsOn: TRadioButton;
    FBlocks: TRadioButton;
    FOtherLabel: TLabel;
    FOther: TEdit;
    FOk: TButton;
    FCancel: TButton;
    /// <summary>Schalter ACaption mit Klick AClick in AParent anlegen.</summary>
    function AddButton(AParent: TWinControl; const ACaption: string; AClick: TNotifyEvent): TButton;
    /// <summary>Kennung geändert: OK nur mit Kennung.</summary>
    procedure OtherChange(Sender: TObject);
    /// <summary>Verknüpfen, sofern eine Kennung eingetragen ist.</summary>
    procedure OkClick(Sender: TObject);
    /// <summary>Abbrechen.</summary>
    procedure CancelClick(Sender: TObject);
  public
    /// <summary>AKey: das gezeigte Issue; AForm: Beispiel und Lesen der anderen Kennung.</summary>
    constructor CreateDialog(AOwner: TComponent; const AKey: string; const AForm: TAtlasLinkKeyForm);
    /// <summary>Kennung des anderen Issues; '' ungültig oder das Issue selbst.</summary>
    function OtherKey: string;
    /// <summary>DependsOn oder Blocks.</summary>
    function Kind: TAtlasTrackerLinkKind;
    /// <summary>Zeigt den Dialog modal; True mit Art und Kennung.</summary>
    class function Execute(const AKey: string; const AForm: TAtlasLinkKeyForm; out AKind: TAtlasTrackerLinkKind;
      out AOtherKey: string): Boolean; static;
    /// <summary>Wahl „hängt ab von“.</summary>
    property DependsOnButton: TRadioButton read FDependsOn;
    /// <summary>Wahl „blockiert“.</summary>
    property BlocksButton: TRadioButton read FBlocks;
    /// <summary>Eingabe der anderen Kennung.</summary>
    property OtherEdit: TEdit read FOther;
    /// <summary>Schalter OK.</summary>
    property OkButton: TButton read FOk;
  end;

  TAtlasBlockedPrompt = class
  public
    /// <summary>„ATL-129 blockiert dieses Issue und ist noch offen.“ bzw. „ATL-129 und 2 weitere blockieren …“;
    /// '' ohne Blocker.</summary>
    class function Text(const ABlockers: TArray<TAtlasTrackerLink>): string; static;
    /// <summary>Rückfrage zeigen; Cancel ohne Blocker.</summary>
    class function Ask(const ABlockers: TArray<TAtlasTrackerLink>): TAtlasBlockedChoice; static;
  end;

  /// <summary>Dialoge zu Verknüpfungen, Unteraufgaben und Sprint als Fenster (IAtlasLinkDialogs).</summary>
  TAtlasLinkDialogs = class(TInterfacedObject, IAtlasLinkDialogs)
  public
    /// <inheritdoc/>
    function Subtask(const AParentKey, AProject: string; out ATitle, ADescription: string): Boolean;
    /// <inheritdoc/>
    function LinkIssue(const AKey: string; const AForm: TAtlasLinkKeyForm; out AKind: TAtlasTrackerLinkKind;
      out AOtherKey: string): Boolean;
    /// <inheritdoc/>
    function AskBlocked(const ABlockers: TArray<TAtlasTrackerLink>): TAtlasBlockedChoice;
    /// <inheritdoc/>
    function AskSprint(const AKey, ATitle: string; const ASprint: TAtlasTrackerSprintRef;
      out ADontAsk: Boolean): TAtlasSprintAnswer;
  end;

implementation

uses
  Winapi.Windows,
  System.UITypes,
  Vcl.Graphics,
  Vcl.Dialogs,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.SprintDialog,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 8;
  cDialogWidth = 520;
  /// <summary>Knöpfe: Rand um die Beschriftung, Mindestbreite, Höhe; Höhe der unteren Leiste.</summary>
  cButtonPadding = 32;
  cMinButtonWidth = 90;
  cButtonHeight = 28;
  cBottomBarHeight = 44;
  cDescriptionHeight = 140;

function Scaled(AForm: TForm; AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, AForm.CurrentPPI, 96);
end;

function MakeButton(AForm: TForm; AParent: TWinControl; const ACaption: string; AClick: TNotifyEvent): TButton;
var
  mMeasure: TBitmap;
begin
  Result := TButton.Create(AForm);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.OnClick := AClick;
  // Gemessen auf einer Bitmap: Das Formular hat im Konstruktor noch kein Fenster.
  mMeasure := TBitmap.Create;
  try
    mMeasure.Canvas.Font.Assign(AForm.Font);
    Result.Width := mMeasure.Canvas.TextWidth(ACaption) + Scaled(AForm, cButtonPadding);
  finally
    mMeasure.Free;
  end;
  if Result.Width < Scaled(AForm, cMinButtonWidth) then
  begin
    Result.Width := Scaled(AForm, cMinButtonWidth);
  end;
  Result.Top := Scaled(AForm, cGap);
  Result.Height := Scaled(AForm, cButtonHeight);
  Result.Anchors := [akTop, akRight];
end;

function AddBottom(AForm: TForm): TPanel;
begin
  Result := TPanel.Create(AForm);
  Result.Parent := AForm;
  Result.Align := alBottom;
  Result.Height := Scaled(AForm, cBottomBarHeight);
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
end;

{ TAtlasSubtaskDialog }

constructor TAtlasSubtaskDialog.CreateDialog(AOwner: TComponent; const AParentKey, AProject: string);
const
  // Reihenfolge der oben ausgerichteten Steuerelemente über ihr Top beim Anlegen.
  cSummaryTop = 100;
  cTitleTop = 200;
  cDescriptionLabelTop = 300;
  cDescriptionTop = 400;
var
  mBottom: TPanel;
begin
  inherited CreateDialog(AOwner, TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueSubtaskTitle, [AParentKey]),
    cDialogWidth);
  BorderIcons := [biSystemMenu];
  FProject := AddLabel(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueSubtaskProject, [AProject]), 0);
  FTitleLabel := AddLabel(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSubtaskSummary), cSummaryTop);

  FTitle := TEdit.Create(Self);
  FTitle.Parent := Self;
  FTitle.Align := alTop;
  FTitle.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FTitle, cGap, 0, cGap, 0);
  FTitle.Top := FTitle.ScaleValue(cTitleTop);
  FTitle.MaxLength := TAtlasTrackerIssue.cMaxTitle;
  FTitle.OnChange := TitleChange;
  FTitleLabel.FocusControl := FTitle;

  FDescriptionLabel := AddLabel(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSubtaskDescription),
    cDescriptionLabelTop);
  FDescription := TMemo.Create(Self);
  FDescription.Parent := Self;
  FDescription.Align := alTop;
  FDescription.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FDescription, cGap, 0, cGap, 0);
  FDescription.Top := FDescription.ScaleValue(cDescriptionTop);
  FDescription.Height := ScaleValue(cDescriptionHeight);
  FDescription.ScrollBars := ssVertical;
  FDescription.WantReturns := True;
  FDescriptionLabel.FocusControl := FDescription;

  mBottom := AddBottom(Self);
  FCancel := AddButton(mBottom, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueDialogCancel), CancelClick);
  FCancel.Cancel := True;
  FCancel.Left := mBottom.ClientWidth - FCancel.Width - ScaleValue(cGap);
  FOk := AddButton(mBottom, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueSubtaskOk), OkClick);
  FOk.Default := True;
  FOk.Left := FCancel.Left - FOk.Width - ScaleValue(cGap);
  // Knöpfe bleiben rechts, wenn der Dialog breiter wird.
  FCancel.Anchors := [akTop, akRight];
  FOk.Anchors := [akTop, akRight];

  ClientHeight := FDescription.Top + FDescription.Height + ScaleValue(cGap) + mBottom.Height;
  // Größer ziehen: Die Beschreibung nimmt die Höhe auf.
  AllowResize(FDescription);
  ActiveControl := FTitle;
  TitleChange(FTitle);
end;

function TAtlasSubtaskDialog.AddButton(AParent: TWinControl; const ACaption: string; AClick: TNotifyEvent): TButton;
begin
  Result := MakeButton(Self, AParent, ACaption, AClick);
end;

function TAtlasSubtaskDialog.AddLabel(const ACaption: string; ATop: Integer): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := Self;
  Result.Align := alTop;
  Result.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(Result, cGap, cGap, cGap, cGap div 2);
  Result.Top := ATop;
  Result.ShowAccelChar := False;
  Result.Caption := ACaption;
end;

procedure TAtlasSubtaskDialog.TitleChange(Sender: TObject);
begin
  FOk.Enabled := IssueTitle <> '';
end;

procedure TAtlasSubtaskDialog.OkClick(Sender: TObject);
begin
  if IssueTitle = '' then
  begin
    Exit;
  end;
  ModalResult := mrOk;
end;

procedure TAtlasSubtaskDialog.CancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

function TAtlasSubtaskDialog.IssueTitle: string;
begin
  Result := Trim(FTitle.Text);
end;

function TAtlasSubtaskDialog.Description: string;
begin
  Result := TrimRight(FDescription.Lines.Text);
end;

class function TAtlasSubtaskDialog.Execute(const AParentKey, AProject: string; out ATitle,
  ADescription: string): Boolean;
var
  mDialog: TAtlasSubtaskDialog;
begin
  ATitle := '';
  ADescription := '';
  mDialog := TAtlasSubtaskDialog.CreateDialog(nil, AParentKey, AProject);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      ATitle := mDialog.IssueTitle;
      ADescription := mDialog.Description;
    end;
  finally
    mDialog.Free;
  end;
end;

{ TAtlasIssueLinkDialog }

constructor TAtlasIssueLinkDialog.CreateDialog(AOwner: TComponent; const AKey: string; const AForm: TAtlasLinkKeyForm);
const
  // Reihenfolge der oben ausgerichteten Steuerelemente über ihr Top beim Anlegen.
  cBlocksTop = 100;
  cOtherLabelTop = 200;
  cOtherTop = 300;
var
  mBottom: TPanel;
begin
  inherited CreateDialog(AOwner, TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueLinkTitle, [AKey]), cDialogWidth);
  BorderIcons := [biSystemMenu];
  FKey := AKey;
  FForm := AForm;

  FDependsOn := TRadioButton.Create(Self);
  FDependsOn.Parent := Self;
  FDependsOn.Align := alTop;
  FDependsOn.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FDependsOn, cGap, cGap, cGap, 0);
  FDependsOn.Top := 0;
  FDependsOn.Caption := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueLinkDependsOn, [AKey]);
  FDependsOn.Checked := True;

  FBlocks := TRadioButton.Create(Self);
  FBlocks.Parent := Self;
  FBlocks.Align := alTop;
  FBlocks.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FBlocks, cGap, cGap div 2, cGap, 0);
  FBlocks.Top := FBlocks.ScaleValue(cBlocksTop);
  FBlocks.Caption := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueLinkBlocks, [AKey]);

  FOtherLabel := TLabel.Create(Self);
  FOtherLabel.Parent := Self;
  FOtherLabel.Align := alTop;
  FOtherLabel.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FOtherLabel, cGap, cGap, cGap, cGap div 2);
  FOtherLabel.Top := FOtherLabel.ScaleValue(cOtherLabelTop);
  FOtherLabel.ShowAccelChar := False;
  FOtherLabel.Caption := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueLinkKey, [AForm.Example]);

  FOther := TEdit.Create(Self);
  FOther.Parent := Self;
  FOther.Align := alTop;
  FOther.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FOther, cGap, 0, cGap, 0);
  FOther.Top := FOther.ScaleValue(cOtherTop);
  FOther.OnChange := OtherChange;
  FOtherLabel.FocusControl := FOther;

  mBottom := AddBottom(Self);
  FCancel := AddButton(mBottom, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueDialogCancel), CancelClick);
  FCancel.Cancel := True;
  FCancel.Left := mBottom.ClientWidth - FCancel.Width - ScaleValue(cGap);
  FOk := AddButton(mBottom, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueLinkOk), OkClick);
  FOk.Default := True;
  FOk.Left := FCancel.Left - FOk.Width - ScaleValue(cGap);
  // Knöpfe bleiben rechts, wenn der Dialog breiter wird.
  FCancel.Anchors := [akTop, akRight];
  FOk.Anchors := [akTop, akRight];

  ClientHeight := FOther.Top + FOther.Height + ScaleValue(cGap) + mBottom.Height;
  AllowResize(nil);
  ActiveControl := FOther;
  OtherChange(FOther);
end;

function TAtlasIssueLinkDialog.AddButton(AParent: TWinControl; const ACaption: string;
  AClick: TNotifyEvent): TButton;
begin
  Result := MakeButton(Self, AParent, ACaption, AClick);
end;

procedure TAtlasIssueLinkDialog.OtherChange(Sender: TObject);
begin
  FOk.Enabled := OtherKey <> '';
end;

procedure TAtlasIssueLinkDialog.OkClick(Sender: TObject);
begin
  if OtherKey = '' then
  begin
    Exit;
  end;
  ModalResult := mrOk;
end;

procedure TAtlasIssueLinkDialog.CancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

function TAtlasIssueLinkDialog.OtherKey: string;
begin
  Result := FForm.KeyOf(FOther.Text);
  if SameText(Result, FKey) then
  begin
    Result := '';
  end;
end;

function TAtlasIssueLinkDialog.Kind: TAtlasTrackerLinkKind;
begin
  if FBlocks.Checked then
  begin
    Result := TAtlasTrackerLinkKind.Blocks;
  end
  else
  begin
    Result := TAtlasTrackerLinkKind.DependsOn;
  end;
end;

class function TAtlasIssueLinkDialog.Execute(const AKey: string; const AForm: TAtlasLinkKeyForm;
  out AKind: TAtlasTrackerLinkKind; out AOtherKey: string): Boolean;
var
  mDialog: TAtlasIssueLinkDialog;
begin
  AKind := TAtlasTrackerLinkKind.DependsOn;
  AOtherKey := '';
  mDialog := TAtlasIssueLinkDialog.CreateDialog(nil, AKey, AForm);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      AKind := mDialog.Kind;
      AOtherKey := mDialog.OtherKey;
    end;
  finally
    mDialog.Free;
  end;
end;

{ TAtlasBlockedPrompt }

class function TAtlasBlockedPrompt.Text(const ABlockers: TArray<TAtlasTrackerLink>): string;
begin
  Result := '';
  if Length(ABlockers) = 1 then
  begin
    Result := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueBlockedOne, [ABlockers[0].Key]);
  end
  else if Length(ABlockers) > 1 then
  begin
    Result := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueBlockedMore, [ABlockers[0].Key, Length(ABlockers) - 1]);
  end;
end;

class function TAtlasBlockedPrompt.Ask(const ABlockers: TArray<TAtlasTrackerLink>): TAtlasBlockedChoice;
const
  cAnswerStart = 100;
  cAnswerShow = 101;
var
  mDialog: TTaskDialog;
  mButton: TTaskDialogBaseButtonItem;
begin
  Result := TAtlasBlockedChoice.Cancel;
  if Length(ABlockers) = 0 then
  begin
    Exit;
  end;
  mDialog := TTaskDialog.Create(nil);
  try
    mDialog.Caption := 'Atlas';
    mDialog.Title := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueBlockedCaption);
    mDialog.Text := Text(ABlockers);
    mDialog.MainIcon := tdiWarning;
    mDialog.CommonButtons := [tcbCancel];
    mButton := mDialog.Buttons.Add;
    mButton.Caption := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueBlockedStart);
    mButton.ModalResult := cAnswerStart;
    mButton := mDialog.Buttons.Add;
    mButton.Caption := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueBlockedShow, [ABlockers[0].Key]);
    mButton.ModalResult := cAnswerShow;
    mButton.Default := True;
    if not mDialog.Execute then
    begin
      Exit;
    end;
    case mDialog.ModalResult of
      cAnswerStart:
        Result := TAtlasBlockedChoice.StartAnyway;
      cAnswerShow:
        Result := TAtlasBlockedChoice.ShowBlocker;
    end;
  finally
    mDialog.Free;
  end;
end;

{ TAtlasLinkDialogs }

function TAtlasLinkDialogs.Subtask(const AParentKey, AProject: string; out ATitle, ADescription: string): Boolean;
begin
  Result := TAtlasSubtaskDialog.Execute(AParentKey, AProject, ATitle, ADescription);
end;

function TAtlasLinkDialogs.LinkIssue(const AKey: string; const AForm: TAtlasLinkKeyForm;
  out AKind: TAtlasTrackerLinkKind; out AOtherKey: string): Boolean;
begin
  Result := TAtlasIssueLinkDialog.Execute(AKey, AForm, AKind, AOtherKey);
end;

function TAtlasLinkDialogs.AskBlocked(const ABlockers: TArray<TAtlasTrackerLink>): TAtlasBlockedChoice;
begin
  Result := TAtlasBlockedPrompt.Ask(ABlockers);
end;

function TAtlasLinkDialogs.AskSprint(const AKey, ATitle: string; const ASprint: TAtlasTrackerSprintRef;
  out ADontAsk: Boolean): TAtlasSprintAnswer;
begin
  Result := TAtlasTrackerSprintDialog.Ask(AKey, ATitle, ASprint, ADontAsk);
end;

end.
