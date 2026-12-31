/// <summary>Dialog „Branches löschen“ (#2586): Haken für entfernte und mit -D zu löschende Branches, Nachricht für SVN
/// und die Befehle im Klartext.</summary>
/// <remarks>
/// Gelöscht wird erst nach „Löschen“ und genau das, was die Vorschau zeigt; jeder Haken rechnet sie neu. Der Fokus
/// steht anfangs auf „Abbrechen“, die Eingabetaste löscht also nichts aus Versehen. Ein Haken ohne passende Branches
/// entfällt. Reine VCL; Auftrag und Befehle rechnen IAtlasBranchOverviewPlan und TAtlasVcsBranchCleanup.</remarks>
unit Atlas.IDE.VersionControl.BranchOverview.Hosting.DeleteDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.IDE.VersionControl.BranchOverview.Contract,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Dialog „Branches löschen“ für eine Auswahl von Branches.</summary>
  TAtlasBranchDeleteDialog = class(TAtlasDialog)
  private type
    /// <summary>Steuerelemente des Dialogs; Haken und Nachricht nur, wo sie gelten, sonst nil.</summary>
    TParts = record
      Header: TLabel;
      Remote: TCheckBox;
      Forced: TCheckBox;
      Message: TEdit;
      Commands: TMemo;
      Run: TButton;
      Cancel: TButton;
    end;
  private
    FParts: TParts;
    FPlan: IAtlasBranchOverviewPlan;
    FData: TAtlasBranchOverviewData;
    FIndexes: TArray<Integer>;
    /// <summary>Haken ACaption in einer eigenen Zeile, anfangs aus.</summary>
    function AddCheck(const ACaption: string): TCheckBox;
    /// <summary>Vorgabe der Nachricht; ist ein Branch ohne eigene Commits dabei, behauptet sie keinen Merge.</summary>
    function DefaultMessage: string;
    /// <summary>Feld für die Nachricht von svn delete, vorbelegt.</summary>
    procedure AddMessage;
    /// <summary>Überschrift und Liste der Befehle.</summary>
    procedure AddCommands;
    /// <summary>Hinweis AText unter den Befehlen; bricht um.</summary>
    procedure AddHint(const AText: string);
    /// <summary>„Löschen“ und „Abbrechen“.</summary>
    procedure AddButtons;
    /// <summary>Haken oder Nachricht geändert: Befehle neu zeigen.</summary>
    procedure OptionsChange(Sender: TObject);
    /// <summary>Befehle und Überschrift zum jetzigen Auftrag zeigen; ohne Befehl ist „Löschen“ gesperrt.</summary>
    procedure ShowCommands;
  public
    /// <summary>Dialog für die Branches AIndexes aus AData.</summary>
    constructor CreateDialog(AOwner: TComponent; const APlan: IAtlasBranchOverviewPlan;
      const AData: TAtlasBranchOverviewData; const AIndexes: TArray<Integer>);
    /// <summary>Auftrag nach den jetzigen Haken.</summary>
    function Request: TAtlasVcsCleanupRequest;
    /// <summary>Zeigt den Dialog; True nach „Löschen“, ARequest ist dann der bestätigte Auftrag.</summary>
    class function Execute(const APlan: IAtlasBranchOverviewPlan; const AData: TAtlasBranchOverviewData;
      const AIndexes: TArray<Integer>; out ARequest: TAtlasVcsCleanupRequest): Boolean; static;
    /// <summary>Überschrift mit der Anzahl.</summary>
    property HeaderLabel: TLabel read FParts.Header;
    /// <summary>„Entfernte auch“; nil ohne entfernte Branches in der Auswahl.</summary>
    property RemoteBox: TCheckBox read FParts.Remote;
    /// <summary>„Auch mit git branch -D“; nil, wenn keiner der Branches das braucht.</summary>
    property ForcedBox: TCheckBox read FParts.Forced;
    /// <summary>Nachricht für svn delete; nil bei Git.</summary>
    property MessageEdit: TEdit read FParts.Message;
    /// <summary>Befehle im Klartext.</summary>
    property Commands: TMemo read FParts.Commands;
    /// <summary>Knopf „Löschen“.</summary>
    property RunButton: TButton read FParts.Run;
    /// <summary>Knopf „Abbrechen“.</summary>
    property CancelButton: TButton read FParts.Cancel;
  end;

implementation

uses
  System.UITypes,
  Vcl.ExtCtrls,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.BranchCleanup,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Cells,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Texts;

const
  /// <summary>Innenbreite des Dialogs und Höhen der Zeilen, logische Pixel.</summary>
  cDialogWidth = 560;
  cRowHeight = 24;
  cHeaderHeight = 20;
  cHintHeight = 32;
  cCommandsHeight = 160;
  cCommandsFontSize = 9;

{ TAtlasBranchDeleteDialog }

constructor TAtlasBranchDeleteDialog.CreateDialog(AOwner: TComponent; const APlan: IAtlasBranchOverviewPlan;
  const AData: TAtlasBranchOverviewData; const AIndexes: TArray<Integer>);
var
  mChoice: TAtlasBranchDeleteChoice;
begin
  inherited CreateDialog(AOwner, TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.DeleteTitle),
    cDialogWidth);
  FPlan := APlan;
  FData := AData;
  // Eigene Kopie: Der Ablauf misst weiter, während der Dialog offen ist.
  FData.Branches := Copy(AData.Branches);
  FIndexes := AIndexes;
  mChoice := FPlan.Choice(FData, FIndexes);
  if mChoice.Remote > 0 then
  begin
    FParts.Remote := AddCheck(TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.DeleteRemote,
      [mChoice.Remote]));
  end;
  if mChoice.Forced > 0 then
  begin
    FParts.Forced := AddCheck(TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.DeleteForced,
      [mChoice.Forced]));
  end;
  if FData.Kind = TAtlasVcsKind.Svn then
  begin
    AddMessage;
  end;
  AddCommands;
  AddHint(TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.DeleteRestore));
  if FData.Kind = TAtlasVcsKind.Svn then
  begin
    AddHint(TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.DeleteSvnNote));
  end;
  AddButtons;
  FitHeight;
  AllowResize(FParts.Commands);
  ShowCommands;
  // Nicht „Löschen“: Die Eingabetaste direkt nach dem Öffnen soll nichts löschen.
  ActiveControl := FParts.Cancel;
end;

function TAtlasBranchDeleteDialog.AddCheck(const ACaption: string): TCheckBox;
begin
  Result := TCheckBox.Create(Self);
  Result.Parent := AddRow(cRowHeight);
  Result.Align := alClient;
  Result.Caption := ACaption;
  Result.Checked := False;
  Result.OnClick := OptionsChange;
end;

function TAtlasBranchDeleteDialog.DefaultMessage: string;
var
  mIndex: Integer;
begin
  Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.DeleteMessageDefault);
  for mIndex in FIndexes do
  begin
    if FData.Branches[mIndex].State = TAtlasVcsBranchMergeState.Unused then
    begin
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.DeleteMessageUnused);
    end;
  end;
end;

procedure TAtlasBranchDeleteDialog.AddMessage;
var
  mRow: TPanel;
  mLabel: TLabel;
begin
  mRow := AddRow(cRowHeight);
  mLabel := AddLabel(mRow, TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.DeleteMessage));
  FParts.Message := TEdit.Create(Self);
  FParts.Message.Parent := mRow;
  FParts.Message.Left := TextWidth(Font, mLabel.Caption) + ScaleValue(cRowGap);
  FParts.Message.Top := 0;
  FParts.Message.Text := DefaultMessage;
  FParts.Message.Hint := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.DeleteMessageHint);
  FParts.Message.ShowHint := True;
  FitRight(FParts.Message);
  FParts.Message.OnChange := OptionsChange;
end;

procedure TAtlasBranchDeleteDialog.AddCommands;
var
  mRow: TPanel;
begin
  mRow := AddRow(cHeaderHeight);
  FParts.Header := AddLabel(mRow, '');
  FParts.Commands := TMemo.Create(Self);
  // Lage vor Align und Parent, sonst reiht die VCL das Feld über den Zeilen ein (wie TAtlasDialog.AddRow).
  FParts.Commands.Top := NextTop;
  FParts.Commands.Height := ScaleValue(cCommandsHeight);
  FParts.Commands.AlignWithMargins := True;
  FParts.Commands.Margins.SetBounds(ScaleValue(cRowGap), 0, ScaleValue(cRowGap), 0);
  FParts.Commands.Align := alTop;
  FParts.Commands.Parent := Self;
  FParts.Commands.ReadOnly := True;
  FParts.Commands.ScrollBars := TScrollStyle.ssBoth;
  FParts.Commands.WordWrap := False;
  FParts.Commands.Font.Name := 'Consolas';
  FParts.Commands.Font.Size := cCommandsFontSize;
end;

procedure TAtlasBranchDeleteDialog.AddHint(const AText: string);
var
  mLabel: TAtlasWrapLabel;
begin
  mLabel := TAtlasWrapLabel.Create(Self);
  mLabel.Parent := AddRow(cHintHeight);
  mLabel.Align := alClient;
  mLabel.ShowAccelChar := False;
  mLabel.Caption := AText;
end;

procedure TAtlasBranchDeleteDialog.AddButtons;
var
  mButtons: TAtlasButtonRow;
begin
  mButtons := AddButtonRow;
  FParts.Run := mButtons.AddButton(TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.DeleteRun));
  FParts.Run.ModalResult := mrOk;
  FParts.Cancel := mButtons.AddButton(TAtlasStrings.Text(TAtlasTextId.ProjectSettingsCancel),
    TAtlasButtonKind.Cancel);
end;

procedure TAtlasBranchDeleteDialog.OptionsChange(Sender: TObject);
begin
  ShowCommands;
end;

function TAtlasBranchDeleteDialog.Request: TAtlasVcsCleanupRequest;
var
  mOptions: TAtlasBranchDeleteOptions;
begin
  mOptions := Default(TAtlasBranchDeleteOptions);
  mOptions.IncludeRemote := Assigned(FParts.Remote) and FParts.Remote.Checked;
  mOptions.Force := Assigned(FParts.Forced) and FParts.Forced.Checked;
  if Assigned(FParts.Message) then
  begin
    mOptions.Message := FParts.Message.Text;
  end;
  Result := FPlan.Request(FData, FIndexes, mOptions);
end;

procedure TAtlasBranchDeleteDialog.ShowCommands;
var
  mSteps: TArray<TAtlasVcsBranchStep>;
begin
  mSteps := TAtlasVcsBranchCleanup.DeleteSteps(Request);
  FParts.Header.Caption := TAtlasBranchOverviewCells.DeleteHeader(FData.Kind, Length(mSteps));
  FParts.Commands.Text := TAtlasBranchOverviewCells.CommandText(FData.Kind, mSteps);
  FParts.Run.Enabled := Length(mSteps) > 0;
end;

class function TAtlasBranchDeleteDialog.Execute(const APlan: IAtlasBranchOverviewPlan;
  const AData: TAtlasBranchOverviewData; const AIndexes: TArray<Integer>;
  out ARequest: TAtlasVcsCleanupRequest): Boolean;
var
  mDialog: TAtlasBranchDeleteDialog;
begin
  ARequest := Default(TAtlasVcsCleanupRequest);
  mDialog := TAtlasBranchDeleteDialog.CreateDialog(nil, APlan, AData, AIndexes);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      ARequest := mDialog.Request;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
