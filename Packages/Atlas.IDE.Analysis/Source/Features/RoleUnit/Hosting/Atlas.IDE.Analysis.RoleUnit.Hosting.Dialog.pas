/// <summary>Dialog des Assistenten „Unit nach Architekturrolle“, reine VCL: Angaben, Vorschau des Namens, Importe,
/// Fehler.</summary>
/// <remarks>
/// Dialog des Assistenten „Unit nach Architekturrolle“ (#1821), reine VCL:
/// Ausgabeartefakt (Auswahl aus den Präfixen der Projektdatei oder frei),
/// Feature, Rolle, Sache; darunter laufend der Name der Unit und was die Rolle
/// importieren darf, nach „Anlegen“ mit falschen Angaben der Grund
/// (IAtlasRoleUnitRules). „Anlegen“ schließt nur mit gültigen
/// Angaben. Aufgebaut im Code (keine DFM).</remarks>
unit Atlas.IDE.Analysis.RoleUnit.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.IDE.Analysis.RoleUnit.Contract,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasRoleUnitDialog = class(TAtlasDialog)
  private
    FRules: IAtlasRoleUnitRules;
    FPrefix: TComboBox;
    FFeature: TEdit;
    FRole: TComboBox;
    FThing: TEdit;
    FPreview: TLabel;
    FOwn: TLabel;
    FForeign: TLabel;
    FMessage: TLabel;
    FCreate: TButton;
    FCancel: TButton;
    /// <summary>Eine Angabe wurde geändert: Vorschau und Importe neu zeigen, Fehlermeldung leeren.</summary>
    procedure InputChange(Sender: TObject);
    /// <summary>„Anlegen“: schließt nur mit gültigen Angaben, sonst bleibt der Dialog offen und nennt den
    /// Fehler.</summary>
    procedure CreateClick(Sender: TObject);
    /// <summary>Angaben aus den Feldern (getrimmt).</summary>
    function GetInput: TAtlasRoleUnitInput;
    /// <summary>Setzt die Felder auf AValue und zeigt den Stand.</summary>
    procedure SetInput(const AValue: TAtlasRoleUnitInput);
    /// <summary>Zeigt Name der Unit und erlaubte Importe und leert die Fehlermeldung.</summary>
    procedure ShowState;
  public
    /// <summary>Baut den Dialog im Code mit den Regeln ARules und den Präfixen APrefixes der Projektdatei.</summary>
    constructor CreateDialog(AOwner: TComponent; const ARules: IAtlasRoleUnitRules; const APrefixes: TArray<string>);
    /// <summary>Text zu AProblem; '' für None.</summary>
    class function ProblemText(AProblem: TAtlasRoleUnitProblem): string; static;
    /// <summary>Zeilen „darf importieren“ zu ARole.</summary>
    class procedure ImportTexts(const ARules: IAtlasRoleUnitRules; ARole: TAtlasArchitectureRole; out AOwn,
      AForeign: string); static;
    /// <summary>Modal zeigen; True mit AInput, wenn „Anlegen“ mit gültigen Angaben gewählt wurde.</summary>
    class function Execute(const ARules: IAtlasRoleUnitRules; const APrefixes: TArray<string>;
      var AInput: TAtlasRoleUnitInput): Boolean; static;
    /// <summary>Angaben im Dialog.</summary>
    property Input: TAtlasRoleUnitInput read GetInput write SetInput;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Graphics,
  Atlas.IDE.Analysis.RoleUnit.Hosting.Texts,
  Atlas.IDE.Analysis.Framework.Dialogs.FormLayout,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service;

const
  // Breite der Eingabefelder und Abstand unter einer Hinweiszeile bei 96 dpi.
  cEditWidth = 320;
  cInfoSpacing = 4;

procedure AddLabel(ADialog: TForm; const ALayout: TAtlasFormLayout; AText: TAtlasRoleUnitTextId;
  AFocus: TWinControl);
var
  mLabel: TLabel;
begin
  mLabel := TLabel.Create(ADialog);
  mLabel.Parent := ADialog;
  mLabel.Left := ALayout.Gap;
  mLabel.Top := AFocus.Top + ALayout.LabelOffset;
  mLabel.Caption := TAtlasRoleUnitStrings.Text(AText);
  mLabel.FocusControl := AFocus;
end;

function NewInfo(ADialog: TForm; const ALayout: TAtlasFormLayout; var AY: Integer): TLabel;
begin
  Result := TLabel.Create(ADialog);
  Result.Parent := ADialog;
  Result.ShowAccelChar := False;
  Result.SetBounds(ALayout.Gap, AY, ALayout.LabelWidth + ALayout.EditWidth, Result.Height);
  Inc(AY, Result.Height + MulDiv(cInfoSpacing, ADialog.CurrentPPI, 96));
end;

type
  /// <summary>Eingabefelder des Dialogs.</summary>
  TRoleUnitFields = record
    Prefix: TComboBox;
    Feature: TEdit;
    Role: TComboBox;
    Thing: TEdit;
  end;

/// <summary>AControl in der Zeile AY mit Beschriftung AText; AY rückt um die Höhe und ASpacing weiter.</summary>
procedure PlaceRow(ADialog: TForm; const ALayout: TAtlasFormLayout; AControl: TWinControl; AText: TAtlasRoleUnitTextId;
  ASpacing: Integer; var AY: Integer);
begin
  AControl.Parent := ADialog;
  AControl.SetBounds(ALayout.FieldLeft, AY, ALayout.EditWidth, AControl.Height);
  AddLabel(ADialog, ALayout, AText, AControl);
  Inc(AY, AControl.Height + ASpacing);
end;

/// <summary>Auswahl der Rollen; die Wurzel heißt im Dialog anders als in der Architektur.</summary>
procedure FillRoles(ARole: TComboBox; const ARules: IAtlasRoleUnitRules);
var
  mRole: TAtlasArchitectureRole;
begin
  ARole.Items.BeginUpdate;
  try
    for mRole := Low(TAtlasArchitectureRole) to High(TAtlasArchitectureRole) do
    begin
      if mRole = TAtlasArchitectureRole.Root then
      begin
        ARole.Items.Add(TAtlasRoleUnitStrings.Text(TAtlasRoleUnitTextId.RoleUnitRoot));
      end
      else
      begin
        ARole.Items.Add(ARules.RoleName(mRole));
      end;
    end;
  finally
    ARole.Items.EndUpdate;
  end;
end;

/// <summary>Felder Ausgabeartefakt, Feature, Rolle und Sache ab AY.</summary>
function BuildFields(ADialog: TAtlasRoleUnitDialog; const ALayout: TAtlasFormLayout; const APrefixes: TArray<string>;
  var AY: Integer): TRoleUnitFields;
begin
  // Einträge erst mit Parent: die Liste einer ComboBox braucht das Fenster.
  Result.Prefix := TComboBox.Create(ADialog);
  PlaceRow(ADialog, ALayout, Result.Prefix, TAtlasRoleUnitTextId.RoleUnitPrefix, ALayout.Spacing, AY);
  Result.Prefix.Items.AddStrings(APrefixes);
  Result.Feature := TEdit.Create(ADialog);
  PlaceRow(ADialog, ALayout, Result.Feature, TAtlasRoleUnitTextId.RoleUnitFeature, ALayout.Spacing, AY);
  Result.Role := TComboBox.Create(ADialog);
  Result.Role.Parent := ADialog;
  Result.Role.Style := csDropDownList;
  PlaceRow(ADialog, ALayout, Result.Role, TAtlasRoleUnitTextId.RoleUnitRole, ALayout.Spacing, AY);
  FillRoles(Result.Role, ADialog.FRules);
  Result.Thing := TEdit.Create(ADialog);
  PlaceRow(ADialog, ALayout, Result.Thing, TAtlasRoleUnitTextId.RoleUnitThing, ALayout.Spacing * 2, AY);
end;

{ TAtlasRoleUnitDialog }

constructor TAtlasRoleUnitDialog.CreateDialog(AOwner: TComponent; const ARules: IAtlasRoleUnitRules;
  const APrefixes: TArray<string>);
var
  mLayout: TAtlasFormLayout;
  mY: Integer;
  mFields: TRoleUnitFields;
begin
  FRules := ARules;
  inherited CreateDialog(AOwner, TAtlasRoleUnitStrings.Text(TAtlasRoleUnitTextId.RoleUnitCommand), 0);
  mLayout := TAtlasFormLayout.Create(cEditWidth, CurrentPPI);
  ClientWidth := mLayout.ClientWidth;
  mY := mLayout.Gap;
  mFields := BuildFields(Self, mLayout, APrefixes, mY);
  FPrefix := mFields.Prefix;
  FFeature := mFields.Feature;
  FRole := mFields.Role;
  FThing := mFields.Thing;
  FPreview := NewInfo(Self, mLayout, mY);
  FPreview.Font.Style := [fsBold];
  FOwn := NewInfo(Self, mLayout, mY);
  FForeign := NewInfo(Self, mLayout, mY);
  FMessage := NewInfo(Self, mLayout, mY);
  FMessage.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  // Mit seFont übergeht der Stil Font.Color.
  FMessage.StyleElements := FMessage.StyleElements - [seFont];
  Inc(mY, mLayout.Spacing);
  FCancel := TButton.Create(Self);
  FCancel.Parent := Self;
  FCancel.Caption := TAtlasRoleUnitStrings.Text(TAtlasRoleUnitTextId.RoleUnitCancel);
  FCancel.Cancel := True;
  FCancel.ModalResult := mrCancel;
  FCancel.Top := mY;
  FCancel.Left := ClientWidth - mLayout.Gap - FCancel.Width;
  FCreate := TButton.Create(Self);
  FCreate.Parent := Self;
  FCreate.Caption := TAtlasRoleUnitStrings.Text(TAtlasRoleUnitTextId.RoleUnitCreate);
  FCreate.Default := True;
  FCreate.Top := mY;
  FCreate.Left := FCancel.Left - mLayout.Spacing - FCreate.Width;
  FCreate.OnClick := CreateClick;
  ClientHeight := mY + FCreate.Height + mLayout.Gap;
  FPrefix.OnChange := InputChange;
  FFeature.OnChange := InputChange;
  FRole.OnChange := InputChange;
  FThing.OnChange := InputChange;
  ActiveControl := FFeature;
end;

function TAtlasRoleUnitDialog.GetInput: TAtlasRoleUnitInput;
begin
  Result.Prefix := Trim(FPrefix.Text);
  Result.Feature := Trim(FFeature.Text);
  Result.Role := TAtlasArchitectureRole.Root;
  if FRole.ItemIndex > 0 then
  begin
    Result.Role := TAtlasArchitectureRole(FRole.ItemIndex);
  end;
  Result.Thing := Trim(FThing.Text);
end;

procedure TAtlasRoleUnitDialog.SetInput(const AValue: TAtlasRoleUnitInput);
begin
  FPrefix.Text := AValue.Prefix;
  FFeature.Text := AValue.Feature;
  FRole.ItemIndex := Ord(AValue.Role);
  FThing.Text := AValue.Thing;
  ShowState;
end;

procedure TAtlasRoleUnitDialog.InputChange(Sender: TObject);
begin
  ShowState;
end;

procedure TAtlasRoleUnitDialog.CreateClick(Sender: TObject);
var
  mProblem: TAtlasRoleUnitProblem;
begin
  mProblem := FRules.Check(GetInput);
  if mProblem = TAtlasRoleUnitProblem.None then
  begin
    ModalResult := mrOk;
    Exit;
  end;
  FMessage.Caption := ProblemText(mProblem);
  case mProblem of
    TAtlasRoleUnitProblem.NoPrefix, TAtlasRoleUnitProblem.BadPrefix:
      ActiveControl := FPrefix;
    TAtlasRoleUnitProblem.NoFeature, TAtlasRoleUnitProblem.BadFeature, TAtlasRoleUnitProblem.ReservedFeature:
      ActiveControl := FFeature;
  else
    ActiveControl := FThing;
  end;
end;

procedure TAtlasRoleUnitDialog.ShowState;
var
  mInput: TAtlasRoleUnitInput;
  mOwn, mForeign: string;
begin
  mInput := GetInput;
  FPreview.Caption := TAtlasRoleUnitStrings.Fmt(TAtlasRoleUnitTextId.RoleUnitPreview,
    [FRules.UnitName(mInput)]);
  ImportTexts(FRules, mInput.Role, mOwn, mForeign);
  FOwn.Caption := mOwn;
  FForeign.Caption := mForeign;
  FMessage.Caption := '';
end;

class function TAtlasRoleUnitDialog.ProblemText(AProblem: TAtlasRoleUnitProblem): string;
const
  cIds: array[TAtlasRoleUnitProblem] of TAtlasRoleUnitTextId = (TAtlasRoleUnitTextId.RoleUnitPreview,
    TAtlasRoleUnitTextId.RoleUnitNoPrefix, TAtlasRoleUnitTextId.RoleUnitBadPrefix,
    TAtlasRoleUnitTextId.RoleUnitNoFeature, TAtlasRoleUnitTextId.RoleUnitBadFeature,
    TAtlasRoleUnitTextId.RoleUnitReservedFeature, TAtlasRoleUnitTextId.RoleUnitBadThing,
    TAtlasRoleUnitTextId.RoleUnitReservedThing);
begin
  Result := '';
  if AProblem <> TAtlasRoleUnitProblem.None then
  begin
    Result := TAtlasRoleUnitStrings.Text(cIds[AProblem]);
  end;
end;

class procedure TAtlasRoleUnitDialog.ImportTexts(const ARules: IAtlasRoleUnitRules; ARole: TAtlasArchitectureRole;
  out AOwn, AForeign: string);
var
  mOwn, mForeign: TArray<TAtlasArchitectureRole>;
  mRoot: string;
begin
  ARules.Imports(ARole, mOwn, mForeign);
  mRoot := TAtlasRoleUnitStrings.Text(TAtlasRoleUnitTextId.RoleUnitRootShort);
  AOwn := TAtlasRoleUnitStrings.Fmt(TAtlasRoleUnitTextId.RoleUnitOwn, [ARules.RoleList(mOwn, mRoot)]);
  AForeign := TAtlasRoleUnitStrings.Fmt(TAtlasRoleUnitTextId.RoleUnitForeign,
    [ARules.RoleList(mForeign, mRoot)]);
end;

class function TAtlasRoleUnitDialog.Execute(const ARules: IAtlasRoleUnitRules; const APrefixes: TArray<string>;
  var AInput: TAtlasRoleUnitInput): Boolean;
var
  mDialog: TAtlasRoleUnitDialog;
begin
  mDialog := TAtlasRoleUnitDialog.CreateDialog(Application, ARules, APrefixes);
  try
    mDialog.Input := AInput;
    if mDialog.FPrefix.Text = '' then
    begin
      mDialog.ActiveControl := mDialog.FPrefix;
    end;
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      AInput := mDialog.Input;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
