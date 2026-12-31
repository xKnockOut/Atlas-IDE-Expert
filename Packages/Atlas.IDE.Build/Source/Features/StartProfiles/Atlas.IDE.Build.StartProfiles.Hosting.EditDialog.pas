/// <summary>Dialog „Startprofile bearbeiten“ (VCL): Liste der Profile, Felder des gewählten Profils und Aufgaben vor
/// dem Start und nach dem Ende.</summary>
/// <remarks>
/// Dialog „Startprofile bearbeiten“ (#2300), reine VCL: oben die Profile des Projekts (Name, Quelle, Aufgabe vor dem
/// Start, Aufgabe nach dem Ende), darunter die Felder des gewählten Profils und zwei Auswahllisten mit den
/// Projektaufgaben.
///   Kasse.dproj · Profile aus der .atlas (Team) und persönliche
///   Name                 Quelle       Vor dem Start        Nach dem Ende
///   Kasse mit Testdaten  Team         Testdatenbank …      Protokolle …
///   Kasse Demo           Persönlich   Mock-Server starten  Protokolle …
///   [Neu] [Kopieren] [Löschen]                 ([Team-Datei öffnen …] bei einem gemeinsamen Profil)
///   Name / Parameter / Arbeitsordner / Host-Anwendung / Umgebung / Logdateien   Eingabefelder
///   Vor dem Start [Aufgabe v]   Nach dem Ende [Aufgabe v]
///   Hinweis oder Fehler zum gewählten Profil
///   [Speichern] [Abbrechen]
///   F2 Name ändern · Entf Löschen · Enter Speichern · Esc Abbrechen
/// Liste und Felder sind eigene Bausteine (Atlas.IDE.Build.StartProfiles.Hosting.EditParts); der Dialog setzt sie
/// zusammen, sperrt Knöpfe und zeigt den Hinweis. Den Stand führt IAtlasStartEditModel
/// (Atlas.IDE.Build.StartProfiles.Contract.Edit); der Dialog zeigt ihn an und gibt die Eingaben zurück, geschrieben
/// wird erst nach „Speichern“ durch den Aufrufer. Gemeinsame Profile aus der .atlas sind nur lesbar (Felder
/// gesperrt). Die Texte kommen als TAtlasStartEditDialogTexts herein (Hosting kennt nur Contract). Enter speichert,
/// Esc bricht ab; „Team-Datei öffnen …“ schließt den Dialog mit OpenTeamFile und ist nur wählbar, solange nichts
/// geändert ist (sonst gingen die Änderungen verloren).</remarks>
unit Atlas.IDE.Build.StartProfiles.Hosting.EditDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Build.StartProfiles.Contract.Edit,
  Atlas.IDE.Build.StartProfiles.Hosting.EditParts;

type
  TAtlasStartEditDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 660;
    cHeaderHeight = 24;
    cNoteHeight = 36;
    cButtonPadding = 32;
  private
    FModel: IAtlasStartEditModel;
    FTexts: TAtlasStartEditDialogTexts;
    FList: TAtlasStartEditList;
    FFields: TAtlasStartEditFields;
    FNew: TButton;
    FCopy: TButton;
    FDelete: TButton;
    FOpenTeam: TButton;
    FNote: TAtlasNoteLabel;
    FSave: TButton;
    FOutcome: TAtlasStartEditOutcome;
    procedure AddMutedLine(const AText: string);
    /// <summary>Legt die Liste der Profile an.</summary>
    procedure BuildList;
    procedure BuildListButtons;
    /// <summary>Legt Speichern und Abbrechen an.</summary>
    procedure BuildButtons;
    procedure ShowRow(AIndex: Integer);
    procedure UpdateState;
    procedure FieldsEdited(Sender: TObject);
    procedure DialogKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure AddClick(Sender: TObject);
    /// <summary>Löscht das gewählte persönliche Profil und wählt die nächste Zeile.</summary>
    procedure DeleteClick(Sender: TObject);
    /// <summary>Schließt den Dialog mit dem Wunsch, die Team-Datei zu öffnen.</summary>
    procedure OpenTeamClick(Sender: TObject);
  public
    /// <summary>Baut den Dialog mit dem Stand AModel und den Texten ATexts.</summary>
    constructor CreateDialog(AOwner: TComponent; const AModel: IAtlasStartEditModel;
      const ATexts: TAtlasStartEditDialogTexts; const AProjectName: string);
    /// <summary>Modal zeigen; Saved, wenn gespeichert werden soll (die Eingaben stehen dann in AModel).</summary>
    class function Execute(const AModel: IAtlasStartEditModel; const ATexts: TAtlasStartEditDialogTexts;
      const AProjectName: string): TAtlasStartEditOutcome; static;
    /// <summary>Liste der Profile.</summary>
    property List: TAtlasStartEditList read FList;
    /// <summary>Felder des gewählten Profils.</summary>
    property Fields: TAtlasStartEditFields read FFields;
    /// <summary>Schaltfläche „Speichern“.</summary>
    property SaveButton: TButton read FSave;
    /// <summary>Schaltfläche „Neu“.</summary>
    property NewButton: TButton read FNew;
    /// <summary>Schaltfläche „Kopieren“.</summary>
    property CopyButton: TButton read FCopy;
    /// <summary>Schaltfläche „Löschen“.</summary>
    property DeleteButton: TButton read FDelete;
    /// <summary>Schaltfläche „Team-Datei öffnen …“.</summary>
    property OpenTeamButton: TButton read FOpenTeam;
    /// <summary>Hinweis unter den Feldern.</summary>
    property NoteLabel: TAtlasNoteLabel read FNote;
    /// <summary>Wie der Dialog geschlossen wurde (abgebrochen, gespeichert, Team-Datei öffnen).</summary>
    property Outcome: TAtlasStartEditOutcome read FOutcome;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service;

/// <summary>Hinweistext und Bedeutung zur Zeile ARow, wenn nichts falsch ist: Ein gemeinsames Profil ist nur
/// lesbar, eine fehlende Aufgabe ist eine Warnung.</summary>
function NoteFor(const ATexts: TAtlasStartEditDialogTexts; const ARow: TAtlasStartEditRow;
  out AKind: TAtlasSignalKind): string;
begin
  AKind := TAtlasSignalKind.Info;
  Result := '';
  if ARow.Team then
  begin
    Result := ATexts.NoteTeam;
  end
  else if ARow.BeforeMissing then
  begin
    AKind := TAtlasSignalKind.Warn;
    Result := Format(ATexts.NoteBeforeMissing, [ARow.Before]);
  end
  else if ARow.AfterMissing then
  begin
    AKind := TAtlasSignalKind.Warn;
    Result := Format(ATexts.NoteAfterMissing, [ARow.After]);
  end;
end;

{ TAtlasStartEditDialog }

constructor TAtlasStartEditDialog.CreateDialog(AOwner: TComponent; const AModel: IAtlasStartEditModel;
  const ATexts: TAtlasStartEditDialogTexts; const AProjectName: string);
begin
  inherited CreateDialog(AOwner, ATexts.Title, cDialogWidth);
  FModel := AModel;
  FTexts := ATexts;
  FOutcome := TAtlasStartEditOutcome.Cancelled;
  KeyPreview := True;
  OnKeyDown := DialogKeyDown;
  AddMutedLine(Format(FTexts.Header, [AProjectName]));
  BuildList;
  BuildListButtons;
  FFields := TAtlasStartEditFields.CreateFields(Self, FModel, FTexts);
  FFields.OnEdited := FieldsEdited;
  // Hinweis, Warnung oder Fehler zum gewählten Profil.
  FNote := AddNote(cNoteHeight);
  BuildButtons;
  AddMutedLine(FTexts.Keys);
  FitHeight;
  // Größer ziehen: Die Liste nimmt die Höhe auf.
  AllowResize(FList);
  FList.OnPick := ShowRow;
  FList.Fill;
  UpdateState;
  ActiveControl := FList;
end;

class function TAtlasStartEditDialog.Execute(const AModel: IAtlasStartEditModel;
  const ATexts: TAtlasStartEditDialogTexts; const AProjectName: string): TAtlasStartEditOutcome;
var
  mDialog: TAtlasStartEditDialog;
begin
  mDialog := TAtlasStartEditDialog.CreateDialog(nil, AModel, ATexts, AProjectName);
  try
    if mDialog.ShowModal = mrOk then
    begin
      Result := TAtlasStartEditOutcome.Saved;
    end
    else
    begin
      Result := mDialog.Outcome;
    end;
  finally
    mDialog.Free;
  end;
end;

{ Aufbau }

/// <summary>Eine gedämpfte Textzeile: Kopfzeile mit dem Projekt, Tastenzeile unten.</summary>
procedure TAtlasStartEditDialog.AddMutedLine(const AText: string);
var
  mRow: TPanel;
  mLabel: TLabel;
begin
  mRow := AddRow(cHeaderHeight);
  mLabel := AddLabel(mRow, AText);
  mLabel.ShowAccelChar := False;
  TAtlasUiTheme.UseFontColor(mLabel, clGrayText);
end;

procedure TAtlasStartEditDialog.BuildList;
begin
  FList := TAtlasStartEditList.CreateList(Self, NextTop, FModel, FTexts);
end;

/// <summary>Neu, Kopieren, Löschen und bei einem gemeinsamen Profil „Team-Datei öffnen …“.</summary>
procedure TAtlasStartEditDialog.BuildListButtons;
var
  mTop: Integer;
  mRow: TFlowPanel;
begin
  // Die Fließzeile liegt vorläufig weit unten: Gleich unter die Liste setzen, damit weitere Zeilen darunter folgen.
  mTop := NextTop;
  mRow := NewFlowRow(cRowGap);
  mRow.Top := mTop;
  FNew := NewTextButton(mRow, FTexts.ButtonNew, cButtonPadding, cRowGap);
  FNew.OnClick := AddClick;
  FCopy := NewTextButton(mRow, FTexts.ButtonCopy, cButtonPadding, cRowGap);
  FCopy.OnClick := AddClick;
  FDelete := NewTextButton(mRow, FTexts.ButtonDelete, cButtonPadding, cRowGap);
  FDelete.OnClick := DeleteClick;
  FOpenTeam := NewTextButton(mRow, FTexts.ButtonOpenTeam, cButtonPadding, cRowGap);
  FOpenTeam.OnClick := OpenTeamClick;
end;

procedure TAtlasStartEditDialog.BuildButtons;
var
  mButtons: TAtlasButtonRow;
begin
  mButtons := AddButtonRow;
  FSave := mButtons.AddButton(FTexts.Save, TAtlasButtonKind.Default);
  FSave.ModalResult := mrOk;
  mButtons.AddButton(FTexts.Cancel, TAtlasButtonKind.Cancel);
end;

{ Anzeige }

/// <summary>Felder und Knöpfe für die Zeile AIndex (-1 = keine).</summary>
procedure TAtlasStartEditDialog.ShowRow(AIndex: Integer);
var
  mTeam: Boolean;
begin
  FFields.ShowRow(AIndex);
  mTeam := (AIndex >= 0) and FModel.Row(AIndex).Team;
  FDelete.Enabled := FFields.Editable;
  FCopy.Enabled := AIndex >= 0;
  FOpenTeam.Visible := mTeam;
  UpdateState;
end;

/// <summary>Hinweis, Speichern und Team-Knopf nach jeder Änderung: Ein Mangel in irgendeiner Zeile sperrt Speichern
/// und steht als Fehler da, sonst der Hinweis zur gewählten Zeile.</summary>
procedure TAtlasStartEditDialog.UpdateState;
var
  mRow: TAtlasStartEditRow;
  mKind: TAtlasSignalKind;
  mText: string;
  mProblem: Integer;
begin
  mProblem := FModel.ProblemRow;
  FSave.Enabled := mProblem < 0;
  FOpenTeam.Enabled := not FModel.Changed;
  FOpenTeam.Hint := '';
  FOpenTeam.ShowHint := FModel.Changed;
  if FModel.Changed then
  begin
    FOpenTeam.Hint := FTexts.OpenTeamBlocked;
  end;
  if mProblem >= 0 then
  begin
    mRow := FModel.Row(mProblem);
    case mRow.Problem of
      TAtlasStartEditProblem.EmptyName:
        mText := FTexts.ProblemEmptyName;
      TAtlasStartEditProblem.DuplicateName:
        mText := Format(FTexts.ProblemDuplicateName, [Trim(mRow.Name)]);
    else
      mText := FTexts.ProblemBadEnvironment;
    end;
    FNote.ShowNote(mText, TAtlasSignalKind.Error);
    Exit;
  end;
  mKind := TAtlasSignalKind.Info;
  mText := '';
  if FList.Current >= 0 then
  begin
    mText := NoteFor(FTexts, FModel.Row(FList.Current), mKind);
  end;
  FNote.ShowNote(mText, mKind);
end;

{ Ereignisse }

/// <summary>Ein Feld hat sich geändert: Zeile der Liste und Hinweis nachziehen.</summary>
procedure TAtlasStartEditDialog.FieldsEdited(Sender: TObject);
begin
  FList.UpdateRow(FList.Current);
  UpdateState;
end;

/// <summary>Neu oder Kopieren: Das Modell legt das Profil an, die Liste zeigt und wählt es, der Name ist gleich zu
/// ändern.</summary>
procedure TAtlasStartEditDialog.AddClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := -1;
  if Sender = FNew then
  begin
    mIndex := FModel.AddNew;
  end
  else if FList.Current >= 0 then
  begin
    mIndex := FModel.Duplicate(FList.Current);
  end;
  if mIndex >= 0 then
  begin
    FList.AppendRow(mIndex);
    FList.Pick(mIndex);
    FFields.FocusName;
  end;
end;

procedure TAtlasStartEditDialog.DeleteClick(Sender: TObject);
var
  mIndex: Integer;
  mNext: Integer;
begin
  mIndex := FList.Current;
  if (mIndex < 0) or FModel.Row(mIndex).Team then
  begin
    Exit;
  end;
  mNext := FModel.Remove(mIndex);
  FList.RemoveRow(mIndex);
  FList.Pick(mNext);
end;

procedure TAtlasStartEditDialog.OpenTeamClick(Sender: TObject);
begin
  FOutcome := TAtlasStartEditOutcome.OpenTeamFile;
  ModalResult := mrYes;
end;

/// <summary>F2 setzt den Cursor in den Namen des Profils, Entf in der Liste löscht es.</summary>
procedure TAtlasStartEditDialog.DialogKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Shift <> [] then
  begin
    Exit;
  end;
  if Key = VK_F2 then
  begin
    Key := 0;
    FFields.FocusName;
  end
  else if (Key = VK_DELETE) and (ActiveControl = FList) and FDelete.Enabled then
  begin
    Key := 0;
    DeleteClick(FDelete);
  end;
end;

end.
