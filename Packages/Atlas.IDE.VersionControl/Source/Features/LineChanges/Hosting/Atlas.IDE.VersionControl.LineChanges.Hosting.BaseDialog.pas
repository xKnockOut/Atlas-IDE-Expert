/// <summary>Dialog „Vergleichsbasis der Änderungsmarken“: Stand oder Branch wählen, mit dem die Marken vergleichen.
/// </summary>
/// <remarks>
/// Dialog „Vergleichsbasis der Änderungsmarken“ (#898): Auswahl „Vergleichen mit“ (TAtlasLineBaseView) und darunter der
/// Branch, nur bei „Anderer Branch“ bedienbar. Die Branches kommen im Hintergrund nach (SetBranches); ein Name lässt
/// sich auch eintippen. Ohne Branch bleibt „Übernehmen“ gesperrt. Der Hinweis nennt, wofür die Wahl gilt.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.BaseDialog;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Hosting.BaseView;

type
  /// <summary>Dialog „Vergleichsbasis der Änderungsmarken“.</summary>
  TAtlasLineBaseDialog = class(TAtlasDialog)
  private
    FQuestion: TAtlasLineBaseQuestion;
    FKinds: TAtlasChoiceBox;
    FBranches: TAtlasChoiceBox;
    FApply: TButton;
    /// <summary>Zeile mit Beschriftung ACaption und Auswahl, rechts mitwachsend.</summary>
    function AddChoiceRow(const ACaption: string): TAtlasChoiceBox;
    /// <summary>Hinweis, wofür die Wahl gilt.</summary>
    procedure AddScope;
    /// <summary>Jede Änderung: Branch nur bei „Anderer Branch“, „Übernehmen“ nur mit einer Basis.</summary>
    procedure Changed(Sender: TObject);
  public
    /// <summary>Dialog zur Frage AQuestion mit der jetzigen Basis als Vorauswahl.</summary>
    constructor CreateFor(AOwner: TComponent; const AQuestion: TAtlasLineBaseQuestion);
    /// <summary>Branches der Arbeitskopie sind da; ein eingegebener Name bleibt stehen.</summary>
    procedure SetBranches(const ABranches: TArray<string>);
    /// <summary>Gewählte Basis; False, solange der Branch fehlt.</summary>
    function Chosen(out ABase: TAtlasVcsBase): Boolean;
    /// <summary>Auswahl „Vergleichen mit“.</summary>
    property Kinds: TAtlasChoiceBox read FKinds;
    /// <summary>Auswahl des Branches mit freier Eingabe.</summary>
    property Branches: TAtlasChoiceBox read FBranches;
    /// <summary>Knopf „Übernehmen“.</summary>
    property ApplyButton: TButton read FApply;
  end;

implementation

uses
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Texts;

const
  /// <summary>Breite des Dialogs, Höhe der Zeilen und linker Rand der Auswahl, logische Pixel.</summary>
  cDialogWidth = 480;
  cRowHeight = 26;
  cScopeHeight = 34;
  cFieldLeft = 110;

{ TAtlasLineBaseDialog }

constructor TAtlasLineBaseDialog.CreateFor(AOwner: TComponent; const AQuestion: TAtlasLineBaseQuestion);
var
  mButtons: TAtlasButtonRow;
begin
  inherited CreateDialog(AOwner, TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BaseDialogTitle),
    cDialogWidth);
  FQuestion := AQuestion;
  FKinds := AddChoiceRow(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BaseDialogKind));
  FKinds.SetChoices(TAtlasLineBaseView.Captions(FQuestion));
  FKinds.Choice := TAtlasLineBaseView.Choice(FQuestion);
  FBranches := AddChoiceRow(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BaseDialogBranch));
  FBranches.Style := csDropDown;
  if FQuestion.Current.Kind = TAtlasVcsBaseKind.Branch then
  begin
    FBranches.Text := FQuestion.Current.Name;
  end;
  AddScope;
  mButtons := AddButtonRow;
  FApply := mButtons.AddButton(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BaseDialogOk),
    TAtlasButtonKind.Default);
  mButtons.AddButton(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BaseDialogCancel),
    TAtlasButtonKind.Cancel);
  FitHeight;
  FKinds.OnChange := Changed;
  FBranches.OnChange := Changed;
  Changed(nil);
end;

function TAtlasLineBaseDialog.AddChoiceRow(const ACaption: string): TAtlasChoiceBox;
var
  mRow: TPanel;
begin
  mRow := AddRow(cRowHeight);
  Result := TAtlasChoiceBox.Create(Self);
  Result.Parent := mRow;
  Result.Left := ScaleValue(cFieldLeft);
  AddLabel(mRow, ACaption).FocusControl := Result;
  FitRight(Result);
end;

procedure TAtlasLineBaseDialog.AddScope;
var
  mScope: TAtlasWrapLabel;
begin
  mScope := TAtlasWrapLabel.Create(Self);
  mScope.ShowAccelChar := False;
  mScope.Align := alClient;
  mScope.Caption := TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BaseDialogScope);
  mScope.Parent := AddRow(cScopeHeight);
end;

procedure TAtlasLineBaseDialog.Changed(Sender: TObject);
var
  mBase: TAtlasVcsBase;
begin
  FBranches.Enabled := TAtlasLineBaseView.NeedsBranch(FQuestion, FKinds.Choice);
  FApply.Enabled := Chosen(mBase);
end;

procedure TAtlasLineBaseDialog.SetBranches(const ABranches: TArray<string>);
begin
  FBranches.SetChoices(ABranches);
  Changed(nil);
end;

function TAtlasLineBaseDialog.Chosen(out ABase: TAtlasVcsBase): Boolean;
begin
  Result := TAtlasLineBaseView.Chosen(FQuestion, FKinds.Choice, FBranches.Text, ABase);
end;

end.
