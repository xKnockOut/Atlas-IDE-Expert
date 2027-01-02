/// <summary>Dialog „Befehl auf mehrere Issues“ (#3804).</summary>
/// <remarks>
/// Oben die Auswahl in einem Satz, darunter das Feld mit Vorschlägen des
/// Trackers und in Worten, was der Befehl tut, dann die Liste der Issues.
/// - „Auf N Issues anwenden …“ geht erst, wenn der Tracker genau diesen Text
///   geprüft hat, und fragt vorher nach; „Nein“ ist die Vorgabe.
/// - Enter löst wie Esc „Abbrechen“ aus, weil der Befehl viele Issues ändert.
/// - Während des Laufs heißt der Knopf „Anhalten“; auch das Schließkreuz hält
///   dann zuerst an, das Fenster geht erst nach dem letzten Ergebnis zu.
/// - Nach dem Lauf steht je Issue, was geschah; was nicht geändert ist, bleibt
///   ausgewählt und lässt sich erneut anwenden.
/// Was erlaubt ist und was dasteht, entscheidet TAtlasBulkDialogPlan.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.BulkDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.Flow,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit;

type
  /// <summary>Die Steuerelemente des Dialogs (für Tests).</summary>
  TAtlasBulkDialogParts = record
    /// <summary>Anzahl und Herkunft der Auswahl.</summary>
    Head: TAtlasNoteLabel;
    /// <summary>Eingabefeld des Befehls.</summary>
    Command: TAtlasQueryEdit;
    /// <summary>Was der Befehl tut bzw. warum er nicht gilt.</summary>
    Status: TAtlasNoteLabel;
    /// <summary>Issues mit ihrem Ergebnis.</summary>
    List: TAtlasListView;
    /// <summary>Fortschritt des Laufs.</summary>
    Progress: TProgressBar;
    /// <summary>„5 von 12“ während des Laufs.</summary>
    Steps: TLabel;
    /// <summary>Ergebnis nach dem Lauf in einem Satz.</summary>
    Summary: TAtlasNoteLabel;
    /// <summary>Reihe der Knöpfe.</summary>
    Buttons: TAtlasButtonRow;
    /// <summary>„Auf N Issues anwenden …“.</summary>
    Apply: TButton;
    /// <summary>„Abbrechen“, „Anhalten“ bzw. „Schließen“.</summary>
    Close: TButton;
  end;

  /// <summary>Dialog „Befehl auf mehrere Issues“.</summary>
  TAtlasBulkCommandDialog = class(TAtlasDialog)
  public const
    /// <summary>Breite des Dialogs bei 96 dpi.</summary>
    cDialogWidth = 600;
  private
    /// <summary>Steuerelemente.</summary>
    FParts: TAtlasBulkDialogParts;
    /// <summary>Prüft, führt den Lauf und kennt den Stand.</summary>
    FFlow: TAtlasBulkDialogFlow;
    /// <summary>Hält FFlow.</summary>
    FFlowRef: IAtlasQueryAssist;
    /// <summary>Ersatz der Rückfrage in Tests.</summary>
    FConfirm: TFunc<string, Boolean>;
    /// <summary>Das Fenster zeigt den Lauf.</summary>
    FShowsRun: Boolean;
    /// <summary>Feld des Befehls anlegen.</summary>
    procedure AddCommand;
    /// <summary>Liste der Issues anlegen.</summary>
    procedure AddIssues;
    /// <summary>Zeile für Fortschritt und Ergebnis anlegen.</summary>
    procedure AddProgress;
    /// <summary>Knöpfe anlegen.</summary>
    procedure AddButtons;
    /// <summary>Aufschrift und Breite von AButton.</summary>
    procedure ShowCaption(AButton: TButton; const ACaption: string);
    /// <summary>Texte und Sperren nach dem Stand.</summary>
    procedure ShowState;
    /// <summary>Feld, Fortschritt und Auswahl beim Beginn und am Ende eines Laufs umstellen.</summary>
    procedure SwitchRun;
    /// <summary>Stellt die Rückfrage AQuestion; „Nein“ ist anders als in TAtlasDialog.Confirmed die Vorgabe.</summary>
    function IsConfirmed(const AQuestion: string): Boolean;
    /// <summary>Tracker der Auswahl für das Eingabefeld.</summary>
    function CommandTarget(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Der Befehl hat sich geändert.</summary>
    procedure CommandChange(Sender: TObject);
    /// <summary>Prüfung oder Lauf haben sich geändert.</summary>
    procedure FlowChanged(Sender: TObject);
    /// <summary>Die Zeile ARow hat ein Ergebnis.</summary>
    procedure FlowRow(ARow: Integer);
    /// <summary>„Auf N Issues anwenden …“.</summary>
    procedure ApplyClick(Sender: TObject);
    /// <summary>Während des Laufs erst anhalten.</summary>
    procedure DialogCloseQuery(Sender: TObject; var CanClose: Boolean);
    /// <summary>Färbt das Ergebnis.</summary>
    procedure ListDrawCell(Sender: TCustomListView; AItem: TListItem; ASubItem: Integer; AState: TCustomDrawState;
      var ADefaultDraw: Boolean);
    /// <summary>Voller Titel und voller Grund einer Zeile.</summary>
    procedure ListInfoTip(Sender: TObject; AItem: TListItem; var AInfoTip: string);
  public
    /// <summary>Dialog zu ARequest; ASession prüft und schreibt.</summary>
    constructor CreateDialog(AOwner: TComponent; const ARequest: TAtlasBulkRequest;
      const ASession: IAtlasBulkSession);
    /// <summary>Löst den Ablauf; späte Antworten erreichen das Fenster nicht mehr.</summary>
    destructor Destroy; override;
    /// <summary>Was ausgewählt bleibt, und das Ergebnis.</summary>
    function Outcome: TAtlasBulkResult;
    /// <summary>Steuerelemente.</summary>
    property Parts: TAtlasBulkDialogParts read FParts;
    /// <summary>Ersatz der Rückfrage in Tests; nil = Meldungsfenster.</summary>
    property Confirm: TFunc<string, Boolean> read FConfirm write FConfirm;
  end;

  /// <summary>IAtlasBulkDialogs der IDE: öffnet TAtlasBulkCommandDialog (die Shell setzt ihn in die Views).</summary>
  TAtlasBulkDialogs = class(TInterfacedObject, IAtlasBulkDialogs)
  public
    /// <inheritdoc/>
    function Execute(const ARequest: TAtlasBulkRequest; const ASession: IAtlasBulkSession): TAtlasBulkResult;
  end;

implementation

uses
  System.UITypes,
  Vcl.Controls,
  Vcl.Dialogs,
  Vcl.Forms,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.Plan,
  Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.Texts;

const
  /// <summary>Höhe einer Textzeile und zweier bei 96 dpi.</summary>
  cLineHeight = 18;
  cTwoLines = 34;
  /// <summary>Höhe der Zeile mit dem Eingabefeld.</summary>
  cFieldHeight = 24;
  /// <summary>Höhe der Liste, wie im Entwurf.</summary>
  cListHeight = 144;
  /// <summary>Breiten der Spalten Issue und Titel; das Ergebnis nimmt den Rest.</summary>
  cKeyWidth = 72;
  cTitleWidth = 262;
  /// <summary>Schmaler wird die Spalte Ergebnis nicht; darunter rollt die Liste waagerecht.</summary>
  cResultWidth = 230;
  /// <summary>Spalte Ergebnis.</summary>
  cResultColumn = 2;
  /// <summary>Farbe je Ergebnis.</summary>
  cSignals: array[TAtlasBulkOutcome] of TAtlasSignalKind = (TAtlasSignalKind.Info, TAtlasSignalKind.Ok,
    TAtlasSignalKind.Error, TAtlasSignalKind.Warn, TAtlasSignalKind.Ok);

{ TAtlasBulkCommandDialog }

constructor TAtlasBulkCommandDialog.CreateDialog(AOwner: TComponent; const ARequest: TAtlasBulkRequest;
  const ASession: IAtlasBulkSession);
begin
  FFlow := TAtlasBulkDialogFlow.Create(ARequest, ASession);
  FFlowRef := FFlow;
  inherited CreateDialog(AOwner, TAtlasBulkDialogStrings.Text(TAtlasBulkDialogTextId.Title), cDialogWidth);
  // Ab zwei Issues sagt ein zweiter Satz, für welche der Befehl gilt.
  if Length(ARequest.Issues) > 1 then
  begin
    FParts.Head := AddNote(cTwoLines);
  end
  else
  begin
    FParts.Head := AddNote(cLineHeight);
  end;
  FParts.Head.ShowAccelChar := False;
  AddCommand;
  FParts.Status := AddNote(cTwoLines);
  FParts.Status.ShowAccelChar := False;
  AddIssues;
  AddProgress;
  AddButtons;
  FitHeight;
  AllowResize(FParts.List);
  OnCloseQuery := DialogCloseQuery;
  FFlow.OnChanged := FlowChanged;
  FFlow.OnRow := FlowRow;
  ActiveControl := FParts.Command;
  ShowState;
end;

destructor TAtlasBulkCommandDialog.Destroy;
begin
  if FFlow <> nil then
  begin
    FFlow.Detach;
  end;
  FFlow := nil;
  inherited;
  FFlowRef := nil;
end;

procedure TAtlasBulkCommandDialog.AddCommand;
var
  mRow: TPanel;
  mLabel: TLabel;
  mHint: TAtlasBulkDialogTextId;
begin
  mRow := AddRow(cFieldHeight);
  mLabel := AddLabel(mRow, TAtlasBulkDialogStrings.Text(TAtlasBulkDialogTextId.Command));
  mHint := TAtlasBulkDialogTextId.HintYouTrack;
  if SameText(FFlow.Plan.Request.Target.Provider, TAtlasTrackerTarget.cGitHub) then
  begin
    mHint := TAtlasBulkDialogTextId.HintGitHub;
  end;
  FParts.Command := TAtlasQueryEdit.Create(Self);
  FParts.Command.Parent := mRow;
  FParts.Command.Top := 0;
  FParts.Command.Left := TextWidth(Font, mLabel.Caption) + ScaleValue(cRowGap);
  FParts.Command.TextHint := TAtlasBulkDialogStrings.Text(mHint);
  FParts.Command.Assist := FFlowRef;
  FParts.Command.OnTarget := CommandTarget;
  FParts.Command.OnChange := CommandChange;
  FitRight(FParts.Command);
end;

procedure TAtlasBulkCommandDialog.AddIssues;
var
  mTop: Integer;
  mIssue: TAtlasBulkIssue;
  mItem: TListItem;
begin
  mTop := NextTop;
  FParts.List := TAtlasListView.Create(Self);
  FParts.List.Top := mTop;
  FParts.List.Height := ScaleValue(cListHeight);
  FParts.List.AlignWithMargins := True;
  FParts.List.Margins.SetBounds(ScaleValue(cRowGap), ScaleValue(cRowGap div 2), ScaleValue(cRowGap), 0);
  FParts.List.Align := alTop;
  FParts.List.Parent := Self;
  FParts.List.ViewStyle := vsReport;
  FParts.List.ReadOnly := True;
  FParts.List.RowSelect := True;
  FParts.List.HideSelection := False;
  FParts.List.MultiSelect := True;
  FParts.List.ShowHint := True;
  FParts.List.OnInfoTip := ListInfoTip;
  FParts.List.OnCustomDrawSubItem := ListDrawCell;
  FParts.List.AddColumn(TAtlasBulkDialogStrings.Text(TAtlasBulkDialogTextId.ColumnKey), cKeyWidth);
  FParts.List.AddColumn(TAtlasBulkDialogStrings.Text(TAtlasBulkDialogTextId.ColumnTitle), cTitleWidth);
  FParts.List.AddColumn(TAtlasBulkDialogStrings.Text(TAtlasBulkDialogTextId.ColumnResult), cResultWidth);
  FParts.List.FillColumn(cResultColumn, cResultWidth);
  FParts.List.Items.BeginUpdate;
  try
    for mIssue in FFlow.Plan.Request.Issues do
    begin
      mItem := FParts.List.Items.Add;
      mItem.Caption := mIssue.Key;
      mItem.SubItems.Add(mIssue.Title);
      mItem.SubItems.Add('');
    end;
  finally
    FParts.List.Items.EndUpdate;
  end;
end;

procedure TAtlasBulkCommandDialog.AddProgress;
var
  mRow: TPanel;
begin
  // Eine Zeile für beides: So springt das Fenster nicht, wenn der Lauf beginnt oder endet.
  mRow := AddRow(cLineHeight);
  FParts.Steps := TLabel.Create(Self);
  FParts.Steps.Parent := mRow;
  FParts.Steps.Align := alRight;
  FParts.Steps.AlignWithMargins := True;
  FParts.Steps.Margins.SetBounds(ScaleValue(cRowGap), 0, 0, 0);
  FParts.Steps.Visible := False;
  FParts.Progress := TProgressBar.Create(Self);
  FParts.Progress.Parent := mRow;
  FParts.Progress.Align := alClient;
  FParts.Progress.Visible := False;
  FParts.Summary := TAtlasNoteLabel.Create(Self);
  FParts.Summary.Parent := mRow;
  FParts.Summary.Align := alClient;
  FParts.Summary.ShowAccelChar := False;
end;

procedure TAtlasBulkCommandDialog.AddButtons;
begin
  FParts.Buttons := AddButtonRow;
  FParts.Apply := FParts.Buttons.AddButton(FFlow.Plan.ApplyCaption);
  FParts.Apply.OnClick := ApplyClick;
  FParts.Close := FParts.Buttons.AddButton(FFlow.Plan.CloseCaption, TAtlasButtonKind.Cancel);
  FParts.Close.Default := True;
end;

procedure TAtlasBulkCommandDialog.ShowCaption(AButton: TButton; const ACaption: string);
begin
  if AButton.Caption <> ACaption then
  begin
    AButton.Caption := ACaption;
    AButton.Width := FParts.Buttons.ButtonWidth(ACaption);
  end;
end;

procedure TAtlasBulkCommandDialog.ShowState;
var
  mPlan: TAtlasBulkDialogPlan;
  mCommand: string;
  mKind: TAtlasSignalKind;
begin
  mPlan := FFlow.Plan;
  mCommand := FParts.Command.Text;
  mKind := TAtlasSignalKind.Info;
  if mPlan.IsProblem(mCommand) then
  begin
    mKind := TAtlasSignalKind.Error;
  end;
  FParts.Head.ShowNote(mPlan.HeadText, TAtlasSignalKind.Info);
  FParts.Status.ShowNote(mPlan.StatusText(mCommand), mKind);
  FParts.Summary.ShowNote(mPlan.SummaryText, TAtlasSignalKind.Info);
  FParts.Apply.Visible := mPlan.HasPending;
  FParts.Apply.Enabled := mPlan.CanApply(mCommand);
  FParts.Close.Enabled := not mPlan.Halting;
  ShowCaption(FParts.Apply, mPlan.ApplyCaption);
  ShowCaption(FParts.Close, mPlan.CloseCaption);
  if mPlan.Running then
  begin
    FParts.Progress.Max := mPlan.Total;
    FParts.Progress.Position := mPlan.Steps;
    FParts.Steps.Caption := mPlan.ProgressText;
  end;
end;

procedure TAtlasBulkCommandDialog.SwitchRun;
var
  mRow: Integer;
begin
  FShowsRun := FFlow.Plan.Running;
  // Vor dem Sperren des Felds: Ein gesperrtes Steuerelement darf den Fokus nicht haben.
  ActiveControl := FParts.Close;
  FParts.Command.Enabled := not FShowsRun;
  FParts.Progress.Visible := FShowsRun;
  FParts.Steps.Visible := FShowsRun;
  FParts.Summary.Visible := not FShowsRun;
  for mRow := 0 to High(FFlow.Plan.Items) do
  begin
    FParts.List.Items[mRow].Selected := not FShowsRun and
      not FFlow.Plan.Items[mRow].Done;
  end;
end;

function TAtlasBulkCommandDialog.IsConfirmed(const AQuestion: string): Boolean;
begin
  if Assigned(FConfirm) then
  begin
    Result := FConfirm(AQuestion);
  end
  else
  begin
    Result := MessageDlg(AQuestion, mtConfirmation, [mbYes, mbNo], 0, mbNo) = mrYes;
  end;
end;

function TAtlasBulkCommandDialog.CommandTarget(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  ATarget := FFlow.Plan.Request.Target;
  Result := True;
end;

procedure TAtlasBulkCommandDialog.CommandChange(Sender: TObject);
begin
  ShowState;
end;

procedure TAtlasBulkCommandDialog.FlowChanged(Sender: TObject);
begin
  ShowState;
  if FFlow.Plan.Running <> FShowsRun then
  begin
    SwitchRun;
  end;
end;

procedure TAtlasBulkCommandDialog.FlowRow(ARow: Integer);
var
  mItem: TListItem;
begin
  mItem := FParts.List.Items[ARow];
  mItem.SubItems[cResultColumn - 1] := FFlow.Plan.ResultText(ARow, FFlow.ReasonOf(ARow));
  mItem.MakeVisible(False);
end;

procedure TAtlasBulkCommandDialog.ApplyClick(Sender: TObject);
var
  mCommand: string;
begin
  mCommand := FParts.Command.Text;
  if FFlow.Plan.CanApply(mCommand) and IsConfirmed(FFlow.Plan.Question(mCommand)) then
  begin
    FFlow.Apply(mCommand);
  end;
end;

procedure TAtlasBulkCommandDialog.DialogCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := not FFlow.Plan.Running;
  if not CanClose then
  begin
    FFlow.StopRun;
  end;
end;

procedure TAtlasBulkCommandDialog.ListDrawCell(Sender: TCustomListView; AItem: TListItem; ASubItem: Integer;
  AState: TCustomDrawState; var ADefaultDraw: Boolean);
var
  mKind: TAtlasSignalKind;
begin
  ADefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, AItem.Selected, False);
  if (ASubItem <> cResultColumn) or AItem.Selected then
  begin
    Exit;
  end;
  mKind := cSignals[FFlow.Plan.Items[AItem.Index].Outcome];
  if not TAtlasUiTheme.UsesStyleText(mKind) then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(mKind);
  end;
end;

procedure TAtlasBulkCommandDialog.ListInfoTip(Sender: TObject; AItem: TListItem; var AInfoTip: string);
begin
  if AItem <> nil then
  begin
    AInfoTip := Trim(AItem.Caption + ' ' + AItem.SubItems[0] + sLineBreak + AItem.SubItems[cResultColumn - 1]);
  end;
end;

function TAtlasBulkCommandDialog.Outcome: TAtlasBulkResult;
begin
  Result.Stay := FFlow.Plan.Remaining;
  Result.Summary := FFlow.Plan.SummaryText;
end;

{ TAtlasBulkDialogs }

function TAtlasBulkDialogs.Execute(const ARequest: TAtlasBulkRequest;
  const ASession: IAtlasBulkSession): TAtlasBulkResult;
var
  mDialog: TAtlasBulkCommandDialog;
begin
  mDialog := TAtlasBulkCommandDialog.CreateDialog(nil, ARequest, ASession);
  try
    mDialog.ShowModal;
    Result := mDialog.Outcome;
  finally
    mDialog.Free;
  end;
end;

end.
