/// <summary>Auswahl der zu bauenden Projekte von „Betroffene bauen“: Liste mit Häkchen und Grund je Projekt.</summary>
/// <remarks>
/// Auswahl der zu bauenden Projekte (#565): eine Liste mit Häkchen und dem Grund je Projekt, alle vorgewählt, in der
/// Bau-Reihenfolge des Servers (Packages zuerst). Aufbau wie die Modulauswahl des Updates: Text, Liste, Knöpfe.
/// </remarks>
unit Atlas.IDE.Build.Affected.Hosting.Dialog;

interface

uses
  System.Classes,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.CheckLst,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Build.Affected.Contract;

type
  TAtlasAffectedDialog = class(TAtlasDialog)
  private
    FText: TLabel;
    FList: TCheckListBox;
    FBuild: TButton;
    FCancel: TButton;
    FProjects: TArray<TAtlasAffectedProject>;
  public
    /// <summary>Baut die Auswahl mit den Projekten AProjects, alle vorgewählt.</summary>
    constructor CreateSelection(AOwner: TComponent; const AProjects: TArray<TAtlasAffectedProject>);
    /// <summary>Liste füllen (braucht ein Fenster); Choose ruft es vor dem Zeigen.</summary>
    procedure Fill;
    /// <summary>Dateien der gewählten Projekte in der Reihenfolge der Liste.</summary>
    function Chosen: TArray<string>;
    /// <summary>Liste der Projekte mit Häkchen.</summary>
    property List: TCheckListBox read FList;
    /// <summary>Modal fragen; leer bei Abbrechen oder ohne Auswahl.</summary>
    class function Choose(const AProjects: TArray<TAtlasAffectedProject>): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.Controls,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Build.Affected.Hosting.Service,
  Atlas.IDE.Build.Affected.Hosting.Texts;

const
  cGap = 8;
  cWidth = 460;
  cListHeight = 200;
  cButtonWidth = 110;
  cTextHeight = 48;
  cButtonHeight = 25;
  cNameSeparator = '  –  ';

{ TAtlasAffectedDialog }

constructor TAtlasAffectedDialog.CreateSelection(AOwner: TComponent; const AProjects: TArray<TAtlasAffectedProject>);
begin
  inherited CreateDialog(AOwner, TAtlasAffectedTexts.Text(TAtlasAffectedTextId.DialogTitle), cWidth);
  FProjects := AProjects;
  FText := TAtlasWrapLabel.Create(Self);
  FText.Parent := Self;
  FText.SetBounds(ScaleValue(cGap), ScaleValue(cGap), ScaleValue(cWidth - 2 * cGap), ScaleValue(cTextHeight));
  FText.Caption := TAtlasAffectedTexts.Text(TAtlasAffectedTextId.DialogText);
  FList := TCheckListBox.Create(Self);
  FList.Parent := Self;
  FList.SetBounds(ScaleValue(cGap), FText.Top + FText.Height + ScaleValue(cGap), ScaleValue(cWidth - 2 * cGap),
    ScaleValue(cListHeight));
  FCancel := TButton.Create(Self);
  FCancel.Parent := Self;
  FCancel.Caption := TAtlasAffectedTexts.Text(TAtlasAffectedTextId.DialogCancel);
  FCancel.ModalResult := mrCancel;
  FCancel.Cancel := True;
  FCancel.SetBounds(ClientWidth - ScaleValue(cGap + cButtonWidth), FList.Top + FList.Height + ScaleValue(cGap),
    ScaleValue(cButtonWidth), ScaleValue(cButtonHeight));
  FBuild := TButton.Create(Self);
  FBuild.Parent := Self;
  FBuild.Caption := TAtlasAffectedTexts.Text(TAtlasAffectedTextId.DialogBuild);
  FBuild.ModalResult := mrOk;
  FBuild.Default := True;
  FBuild.SetBounds(FCancel.Left - ScaleValue(cGap + cButtonWidth), FCancel.Top, ScaleValue(cButtonWidth),
    FCancel.Height);
  ClientHeight := FCancel.Top + FCancel.Height + ScaleValue(cGap);
end;

procedure TAtlasAffectedDialog.Fill;
var
  mProject: TAtlasAffectedProject;
  mIndex: Integer;
begin
  // Die Liste braucht ein Fenster, bevor sie Einträge und Häkchen annimmt.
  FList.HandleNeeded;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mProject in FProjects do
    begin
      mIndex := FList.Items.Add(mProject.Name + cNameSeparator + TAtlasAffectedService.ReasonText(mProject));
      FList.Checked[mIndex] := True;
    end;
  finally
    FList.Items.EndUpdate;
  end;
end;

function TAtlasAffectedDialog.Chosen: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to FList.Items.Count - 1 do
  begin
    if FList.Checked[mIndex] then
    begin
      Result := Result + [FProjects[mIndex].FileName];
    end;
  end;
end;

class function TAtlasAffectedDialog.Choose(const AProjects: TArray<TAtlasAffectedProject>): TArray<string>;
var
  mDialog: TAtlasAffectedDialog;
begin
  Result := nil;
  mDialog := TAtlasAffectedDialog.CreateSelection(nil, AProjects);
  try
    mDialog.Fill;
    if mDialog.ShowModal = mrOk then
    begin
      Result := mDialog.Chosen;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
