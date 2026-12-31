/// <summary>Fenster der Refactorings mit der VCL: Eingabe, Rückfragen und die Dialoge hinter
/// IAtlasRefactoringDialogs.</summary>
/// <remarks>
/// Fenster der Refactorings mit der VCL (#3093): Eingabe, Rückfragen und die Dialoge „Signatur ändern“,
/// „Mitglieder herauslösen“ und die Auswahl der Teile einer Code-Aktion hinter IAtlasRefactoringDialogs.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Hosting.Dialogs;

interface

uses
  Atlas.IDE.Editor.Refactoring.Contract;

type
  TAtlasRefactoringDialogsHost = record
  public
    /// <summary>Neue Fenster der Refactorings.</summary>
    class function New: IAtlasRefactoringDialogs; static;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.Controls,
  Vcl.Dialogs,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.IDE.Editor.Refactoring.Contract.Signature,
  Atlas.IDE.Editor.Refactoring.Contract.Extraction,
  Atlas.IDE.Editor.Refactoring.Hosting.ActionChoices,
  Atlas.IDE.Editor.Refactoring.Hosting.ChangeSignatureDialog,
  Atlas.IDE.Editor.Refactoring.Hosting.ExtractMembersDialog;

type
  TRefactoringDialogs = class(TInterfacedObject, IAtlasRefactoringDialogs)
  public
    function AskText(const ATitle, APrompt: string; var AValue: string): Boolean;
    function Confirm(const AText: string): Boolean;
    procedure Inform(const AText: string);
    function ChooseOnUsages(const AQuestion: TAtlasUsageQuestion): TAtlasUsageChoice;
    function ChangeSignature(const AModel: IAtlasSignatureModel): Boolean;
    function ExtractMembers(const AModel: IAtlasClassExtractionModel; const ATitle: string): Boolean;
    function ChooseActions(const ATitle, AHint: string; const ATitles: TArray<string>;
      out AChosen: TArray<Boolean>): Boolean;
  end;

{ TRefactoringDialogs }

function TRefactoringDialogs.AskText(const ATitle, APrompt: string; var AValue: string): Boolean;
begin
  Result := InputQuery(ATitle, APrompt, AValue);
end;

function TRefactoringDialogs.Confirm(const AText: string): Boolean;
begin
  Result := MessageDlg(AText, mtConfirmation, [mbYes, mbNo], 0) = mrYes;
end;

procedure TRefactoringDialogs.Inform(const AText: string);
begin
  MessageDlg(AText, mtInformation, [mbOK], 0);
end;

/// <summary>Beschriftet die Knöpfe von ADialog nach AQuestion.</summary>
procedure LabelButtons(ADialog: TForm; const AQuestion: TAtlasUsageQuestion);
var
  mIndex: Integer;
  mButton: TButton;
begin
  for mIndex := 0 to ADialog.ComponentCount - 1 do
  begin
    if ADialog.Components[mIndex] is TButton then
    begin
      mButton := TButton(ADialog.Components[mIndex]);
      case mButton.ModalResult of
        mrYes:
          mButton.Caption := AQuestion.ShowLabel;
        mrAll:
          mButton.Caption := AQuestion.ForceLabel;
        mrCancel:
          mButton.Caption := AQuestion.CancelLabel;
      end;
    end;
  end;
end;

function TRefactoringDialogs.ChooseOnUsages(const AQuestion: TAtlasUsageQuestion): TAtlasUsageChoice;
var
  mDialog: TForm;
begin
  mDialog := CreateMessageDialog(AQuestion.Text, TMsgDlgType.mtWarning,
    [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbAll, TMsgDlgBtn.mbCancel], TMsgDlgBtn.mbCancel);
  try
    mDialog.Caption := AQuestion.Caption;
    LabelButtons(mDialog, AQuestion);
    case mDialog.ShowModal of
      mrYes:
        Result := TAtlasUsageChoice.Show;
      mrAll:
        Result := TAtlasUsageChoice.Force;
    else
      Result := TAtlasUsageChoice.Cancel;
    end;
  finally
    mDialog.Free;
  end;
end;

function TRefactoringDialogs.ChangeSignature(const AModel: IAtlasSignatureModel): Boolean;
begin
  Result := TAtlasChangeSignatureDialog.Execute(AModel);
end;

function TRefactoringDialogs.ExtractMembers(const AModel: IAtlasClassExtractionModel; const ATitle: string): Boolean;
begin
  Result := TAtlasExtractMembersDialog.Execute(AModel, ATitle);
end;

function TRefactoringDialogs.ChooseActions(const ATitle, AHint: string; const ATitles: TArray<string>;
  out AChosen: TArray<Boolean>): Boolean;
begin
  Result := TAtlasActionChoicesDialog.Choose(ATitle, AHint, ATitles, AChosen);
end;

{ TAtlasRefactoringDialogsHost }

class function TAtlasRefactoringDialogsHost.New: IAtlasRefactoringDialogs;
begin
  Result := TRefactoringDialogs.Create;
end;

end.
