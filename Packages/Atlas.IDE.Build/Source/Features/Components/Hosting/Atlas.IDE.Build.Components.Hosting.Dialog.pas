/// <summary>Modaler Dialog „Angaben ergänzen“ des Fensters „Atlas Components“ (VCL, im Code gebaut).</summary>
/// <remarks>
/// Modaler Dialog „Angaben ergänzen“ (#3618), reine VCL, im Code gebaut:
/// - Ordner (nur lesbar), Name, Version, Lizenz (SPDX), Lieferant, Package-URL und „Speichern in“ (Projekt oder alle
///   Projekte).
/// - „Speichern“ reicht die Eingaben über OnSave an die IDE-Schicht; der Server prüft die Lizenz (SPDX), die
///   IDE-Schicht schreibt die atlas.json. Bei einem Fehler bleibt der Dialog offen und zeigt die Meldung, bei einer
///   Lizenz mit Vorschlag („Meinten Sie MIT?“); bei Erfolg schließt er.
/// - Während des Speicherns sind die Eingaben und das Schließen gesperrt, damit die Antwort nie ins Leere läuft.
/// </remarks>
unit Atlas.IDE.Build.Components.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.Components.Contract,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasComponentDetailsDialog = class(TAtlasDialog)
  private type
    TFields = record
      Folder: TEdit;
      Name: TEdit;
      Version: TEdit;
      License: TEdit;
      Supplier: TEdit;
      Purl: TEdit;
      SaveIn: TComboBox;
    end;
  private
    FFields: TFields;
    FNote: TAtlasNoteLabel;
    FSave: TButton;
    FCancel: TButton;
    FBusy: Boolean;
    FOnSave: TAtlasComponentsSaveRequest;
    /// <summary>Fügt eine Zeile mit Beschriftung ACaption und dem Steuerelement AControl hinzu und gibt AControl
    /// zurück.</summary>
    function AddField(const ACaption: string; AControl: TWinControl): TWinControl;
    /// <summary>Fügt ein Eingabefeld mit Beschriftung ACaption und Text AText hinzu, auf Wunsch nur lesbar.</summary>
    function AddEdit(const ACaption, AText: string; AReadOnly: Boolean): TEdit;
    /// <summary>Baut die Eingabefelder aus ADetails; „Speichern in“ bietet das Projekt nur mit AHasProject
    /// an.</summary>
    procedure BuildFields(const ADetails: TAtlasComponentDetails; AHasProject: Boolean);
    /// <summary>Sperrt oder entsperrt die Schaltflächen, solange gespeichert wird.</summary>
    procedure SetBusy(AValue: Boolean);
    /// <summary>„Speichern“: reicht die Eingaben weiter.</summary>
    procedure SaveClick(Sender: TObject);
    /// <summary>Ergebnis des Speicherns: schließt den Dialog bei Erfolg, sonst zeigt er den Fehler.</summary>
    procedure SaveDone(const AOutcome: TAtlasComponentsSaveOutcome);
    /// <summary>Zeigt den Fehler aus AOutcome, bei einer Lizenz mit Vorschlag die Frage „Meinten Sie …?“.</summary>
    procedure ShowFailure(const AOutcome: TAtlasComponentsSaveOutcome);
    /// <summary>Lässt das Schließen nicht zu, solange gespeichert wird.</summary>
    procedure HandleCloseQuery(Sender: TObject; var ACanClose: Boolean);
  public
    /// <summary>Baut den Dialog mit den Angaben ADetails.</summary>
    constructor CreateDialog(AOwner: TComponent; const ADetails: TAtlasComponentDetails; AHasProject: Boolean);
    /// <summary>Die Eingaben als Angaben (InProject nach „Speichern in“).</summary>
    function Details: TAtlasComponentDetails;
    /// <summary>Speichern wie durch den Knopf.</summary>
    procedure Save;
    /// <summary>Eingaben setzen (Tests, Wiederholung).</summary>
    procedure SetInput(const AName, AVersion, ALicense, ASupplier, APurl: string);
    /// <summary>Meldung unter den Feldern.</summary>
    function NoteText: string;
    /// <summary>Wird gerade gespeichert?</summary>
    property Busy: Boolean read FBusy;
    /// <summary>Reicht die Eingaben zum Speichern an die IDE-Schicht.</summary>
    property OnSave: TAtlasComponentsSaveRequest read FOnSave write FOnSave;
  end;

implementation

uses
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.Components.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 440;
  cFieldHeight = 26;
  cLabelWidth = 110;
  cNoteHeight = 34;
  cSaveInProject = 0;

{ TAtlasComponentDetailsDialog }

constructor TAtlasComponentDetailsDialog.CreateDialog(AOwner: TComponent; const ADetails: TAtlasComponentDetails;
  AHasProject: Boolean);
var
  mButtons: TAtlasButtonRow;
begin
  inherited CreateDialog(AOwner, TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DialogTitle), cDialogWidth);
  BuildFields(ADetails, AHasProject);
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  mButtons := AddButtonRow;
  FSave := mButtons.AddButton(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DialogSave),
    TAtlasButtonKind.Default);
  FCancel := mButtons.AddButton(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DialogCancel),
    TAtlasButtonKind.Cancel);
  FSave.OnClick := SaveClick;
  OnCloseQuery := HandleCloseQuery;
  FitHeight;
  ActiveControl := FFields.License;
end;

function TAtlasComponentDetailsDialog.AddField(const ACaption: string; AControl: TWinControl): TWinControl;
var
  mRow: TPanel;
begin
  mRow := AddRow(cFieldHeight);
  AddLabel(mRow, ACaption).FocusControl := AControl;
  AControl.Parent := mRow;
  AControl.Left := ScaleValue(cLabelWidth);
  AControl.Top := 0;
  FitRight(AControl);
  Result := AControl;
end;

function TAtlasComponentDetailsDialog.AddEdit(const ACaption, AText: string; AReadOnly: Boolean): TEdit;
begin
  Result := TEdit.Create(Self);
  Result.Text := AText;
  Result.ReadOnly := AReadOnly;
  Result.TabStop := not AReadOnly;
  AddField(ACaption, Result);
end;

procedure TAtlasComponentDetailsDialog.BuildFields(const ADetails: TAtlasComponentDetails; AHasProject: Boolean);
begin
  FFields.Folder := AddEdit(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DialogFolder), ADetails.Folder, True);
  FFields.Name := AddEdit(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DialogName), ADetails.Name, False);
  FFields.Version := AddEdit(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DialogVersion), ADetails.Version,
    False);
  FFields.License := AddEdit(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DialogLicense), ADetails.License,
    False);
  FFields.Supplier := AddEdit(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DialogSupplier),
    ADetails.Supplier, False);
  FFields.Purl := AddEdit(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DialogPurl), ADetails.Purl, False);
  FFields.SaveIn := TComboBox.Create(Self);
  // Die Auswahlliste braucht ein Fenster: erst mit Parent (AddField) die Einträge füllen.
  AddField(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DialogSaveIn), FFields.SaveIn);
  FFields.SaveIn.Style := csDropDownList;
  FFields.SaveIn.Items.Add(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DialogProject));
  FFields.SaveIn.Items.Add(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DialogGlobal));
  if ADetails.InProject and AHasProject then
  begin
    FFields.SaveIn.ItemIndex := cSaveInProject;
  end
  else
  begin
    FFields.SaveIn.ItemIndex := 1;
  end;
  FFields.SaveIn.Enabled := AHasProject;
end;

function TAtlasComponentDetailsDialog.Details: TAtlasComponentDetails;
begin
  Result := Default(TAtlasComponentDetails);
  Result.Folder := FFields.Folder.Text;
  Result.Name := Trim(FFields.Name.Text);
  Result.Version := Trim(FFields.Version.Text);
  Result.License := Trim(FFields.License.Text);
  Result.Supplier := Trim(FFields.Supplier.Text);
  Result.Purl := Trim(FFields.Purl.Text);
  Result.InProject := FFields.SaveIn.ItemIndex = cSaveInProject;
end;

procedure TAtlasComponentDetailsDialog.SetInput(const AName, AVersion, ALicense, ASupplier, APurl: string);
begin
  FFields.Name.Text := AName;
  FFields.Version.Text := AVersion;
  FFields.License.Text := ALicense;
  FFields.Supplier.Text := ASupplier;
  FFields.Purl.Text := APurl;
end;

function TAtlasComponentDetailsDialog.NoteText: string;
begin
  Result := FNote.Caption;
end;

procedure TAtlasComponentDetailsDialog.SetBusy(AValue: Boolean);
begin
  FBusy := AValue;
  FSave.Enabled := not AValue;
  FCancel.Enabled := not AValue;
  FFields.Name.Enabled := not AValue;
  FFields.Version.Enabled := not AValue;
  FFields.License.Enabled := not AValue;
  FFields.Supplier.Enabled := not AValue;
  FFields.Purl.Enabled := not AValue;
end;

procedure TAtlasComponentDetailsDialog.SaveClick(Sender: TObject);
begin
  Save;
end;

procedure TAtlasComponentDetailsDialog.Save;
begin
  if FBusy or not Assigned(FOnSave) then
  begin
    Exit;
  end;
  SetBusy(True);
  FNote.ShowNote('', TAtlasSignalKind.Info);
  FOnSave(Details, SaveDone);
end;

procedure TAtlasComponentDetailsDialog.SaveDone(const AOutcome: TAtlasComponentsSaveOutcome);
begin
  SetBusy(False);
  if AOutcome.Ok then
  begin
    ModalResult := mrOk;
    Exit;
  end;
  ShowFailure(AOutcome);
end;

procedure TAtlasComponentDetailsDialog.ShowFailure(const AOutcome: TAtlasComponentsSaveOutcome);
var
  mText: string;
begin
  mText := TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.DialogInvalid, [AOutcome.Message]);
  if AOutcome.Suggestion <> '' then
  begin
    mText := TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.DialogInvalidLicense,
      [AOutcome.Message, AOutcome.Suggestion]);
  end;
  FNote.ShowNote(mText, TAtlasSignalKind.Warn);
  // CanFocus prüft das Formular selbst nicht: ein noch nicht gezeigtes Fenster nimmt den Fokus nicht.
  if (AOutcome.Field = 'license') and Showing and FFields.License.CanFocus then
  begin
    FFields.License.SetFocus;
  end;
end;

procedure TAtlasComponentDetailsDialog.HandleCloseQuery(Sender: TObject; var ACanClose: Boolean);
begin
  ACanClose := not FBusy;
end;

end.
