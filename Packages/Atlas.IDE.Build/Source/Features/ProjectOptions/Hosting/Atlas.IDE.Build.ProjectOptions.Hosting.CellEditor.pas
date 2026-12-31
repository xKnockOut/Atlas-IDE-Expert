/// <summary>Eingabedialog einer Zelle der Projektoptionen, gewählt nach der Werteart (Ja/Nein, Aufzählung, Text, Pfad,
/// Liste).</summary>
/// <remarks>
/// Projektoptionen bearbeiten (#3875): Eingabedialog einer Zelle, gewählt nach der Werteart:
/// - Ja/Nein: Auswahl aus true/false; Aufzählung: Auswahl aus den Werten der Tabelle (auch eintippbar, dann geprüft).
/// - Text und Pfad: Eingabefeld, bei Pfaden mit Knopf „Ordner wählen …“.
/// - Liste: ein Eintrag je Zeile, gespeichert mit ';'.
/// OK prüft die Eingabe (IAtlasProjectOptionsEditing.Validate); bei ungültiger Eingabe bleibt der Dialog offen und
/// nennt die erlaubten Werte.</remarks>
unit Atlas.IDE.Build.ProjectOptions.Hosting.CellEditor;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Text.TestSeam,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasProjectOptionCellEditor = class(TAtlasDialog)
  private
    FEditing: IAtlasProjectOptionsEditing;
    FKind: TAtlasOptionValueKind;
    FName: string;
    FCombo: TComboBox;
    FEdit: TEdit;
    FMemo: TMemo;
    FNote: TAtlasNoteLabel;
    /// <summary>Eingabe als Wert; eine Liste mit ';' verbunden.</summary>
    function GetValue: string;
    /// <summary>Setzt den Wert AValue in die Eingabe.</summary>
    procedure SetValue(const AValue: string);
    /// <summary>OK: prüft die Eingabe und schließt bei gültiger.</summary>
    procedure OkClick(Sender: TObject);
    /// <summary>Wählt einen Ordner und setzt ihn ins Eingabefeld.</summary>
    procedure FolderClick(Sender: TObject);
    /// <summary>Baut die Auswahl für Ja/Nein (fest) oder eine Aufzählung (auch eintippbar) mit den Werten
    /// AChoices.</summary>
    procedure BuildChoice(AKind: TAtlasOptionValueKind; const AChoices: TArray<string>);
    /// <summary>Baut das mehrzeilige Feld für eine Liste, ein Eintrag je Zeile.</summary>
    procedure BuildList;
    /// <summary>Baut das Eingabefeld; bei einem Pfad mit Knopf „Ordner wählen …“.</summary>
    procedure BuildText(AKind: TAtlasOptionValueKind);
  public
    /// <summary>Baut den Dialog für die Option AName der Art AKind mit dem Wert AValue; AEditing prüft die
    /// Eingabe.</summary>
    constructor CreateEditor(AOwner: TComponent; const AEditing: IAtlasProjectOptionsEditing;
      AKind: TAtlasOptionValueKind; const AName, AValue: string; const AChoices: TArray<string>);
    /// <summary>Eingabe prüfen; gültig setzt ModalResult auf mrOk, sonst bleibt der Dialog offen mit Hinweis.
    /// </summary>
    function Accept: Boolean;
    /// <summary>Modal bearbeiten; True mit dem normalisierten Wert in AResult.</summary>
    class function Edit(const AEditing: IAtlasProjectOptionsEditing; AKind: TAtlasOptionValueKind;
      const AName, AValue: string; const AChoices: TArray<string>; out AResult: string): Boolean; static;
    /// <summary>Eingabe; bei Listen die Zeilen mit ';' verbunden.</summary>
    property Value: string read GetValue write SetValue;
    /// <summary>Das Eingabe-Steuerelement (Auswahl, Feld oder Liste); für Tests.</summary>
    [TestSeam]
    function ValueControl: TWinControl;
  end;

implementation

uses
  System.UITypes,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Vcl.FileCtrl,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.ProjectOptions.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cEditorWidth = 520;
  cLineHeight = 26;
  cMemoHeight = 180;
  cNoteHeight = 20;
  cFolderButtonWidth = 120;
  cGap = 8;

{ TAtlasProjectOptionCellEditor }

constructor TAtlasProjectOptionCellEditor.CreateEditor(AOwner: TComponent;
  const AEditing: IAtlasProjectOptionsEditing; AKind: TAtlasOptionValueKind; const AName, AValue: string;
  const AChoices: TArray<string>);
var
  mButtons: TAtlasButtonRow;
begin
  FEditing := AEditing;
  FKind := AKind;
  FName := AName;
  inherited CreateDialog(AOwner, TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.EditorTitle, [AName]),
    cEditorWidth);
  case AKind of
    TAtlasOptionValueKind.YesNo, TAtlasOptionValueKind.Choice:
      BuildChoice(AKind, AChoices);
    TAtlasOptionValueKind.List:
      BuildList;
    TAtlasOptionValueKind.Text, TAtlasOptionValueKind.Path:
      BuildText(AKind);
  end;
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  mButtons := AddButtonRow;
  mButtons.AddButton(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.Ok),
    TAtlasButtonKind.Default).OnClick := OkClick;
  mButtons.AddButton(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.Cancel), TAtlasButtonKind.Cancel);
  FitHeight;
  SetValue(AValue);
  ActiveControl := ValueControl;
end;

procedure TAtlasProjectOptionCellEditor.BuildChoice(AKind: TAtlasOptionValueKind; const AChoices: TArray<string>);
var
  mRow: TPanel;
begin
  mRow := AddRow(cLineHeight);
  FCombo := TComboBox.Create(Self);
  FCombo.Parent := mRow;
  FCombo.Align := alClient;
  // Ja/Nein nur aus der Liste; eine Aufzählung darf man tippen, OK prüft sie.
  if AKind = TAtlasOptionValueKind.YesNo then
  begin
    FCombo.Style := csDropDownList;
  end
  else
  begin
    FCombo.Style := csDropDown;
  end;
  FCombo.Items.AddStrings(AChoices);
end;

procedure TAtlasProjectOptionCellEditor.BuildList;
var
  mRow: TPanel;
begin
  AddLabel(AddRow(cNoteHeight), TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.ListHint));
  mRow := AddRow(cMemoHeight);
  FMemo := TMemo.Create(Self);
  FMemo.Parent := mRow;
  FMemo.Align := alClient;
  FMemo.ScrollBars := ssBoth;
  FMemo.WordWrap := False;
end;

procedure TAtlasProjectOptionCellEditor.BuildText(AKind: TAtlasOptionValueKind);
var
  mRow: TPanel;
  mButton: TButton;
begin
  mRow := AddRow(cLineHeight);
  if AKind = TAtlasOptionValueKind.Path then
  begin
    mButton := TButton.Create(Self);
    mButton.Parent := mRow;
    mButton.Caption := TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.ChooseFolder);
    mButton.Width := ScaleValue(cFolderButtonWidth);
    mButton.Align := alRight;
    mButton.AlignWithMargins := True;
    mButton.Margins.SetBounds(ScaleValue(cGap), 0, 0, 0);
    mButton.OnClick := FolderClick;
  end;
  FEdit := TEdit.Create(Self);
  FEdit.Parent := mRow;
  FEdit.Align := alClient;
end;

function TAtlasProjectOptionCellEditor.ValueControl: TWinControl;
begin
  Result := FEdit;
  if FCombo <> nil then
  begin
    Result := FCombo;
  end
  else if FMemo <> nil then
  begin
    Result := FMemo;
  end;
end;

function TAtlasProjectOptionCellEditor.GetValue: string;
var
  mLine: string;
  mItems: TArray<string>;
begin
  Result := '';
  if FCombo <> nil then
  begin
    Result := FCombo.Text;
  end
  else if FMemo <> nil then
  begin
    mItems := nil;
    for mLine in FMemo.Lines do
    begin
      mItems := mItems + [mLine];
    end;
    Result := string.Join(';', mItems);
  end
  else if FEdit <> nil then
  begin
    Result := FEdit.Text;
  end;
end;

procedure TAtlasProjectOptionCellEditor.SetValue(const AValue: string);
var
  mIndex: Integer;
begin
  if FCombo <> nil then
  begin
    // IndexOf achtet nicht auf Groß- und Kleinschreibung: TRUE trifft true.
    mIndex := FCombo.Items.IndexOf(AValue.Trim);
    FCombo.ItemIndex := mIndex;
    if (mIndex < 0) and (FCombo.Style = csDropDown) then
    begin
      FCombo.Text := AValue;
    end;
  end
  else if FMemo <> nil then
  begin
    FMemo.Lines.Text := AValue.Replace(';', sLineBreak);
  end
  else if FEdit <> nil then
  begin
    FEdit.Text := AValue;
  end;
end;

function TAtlasProjectOptionCellEditor.Accept: Boolean;
var
  mAllowed: string;
begin
  Result := FEditing.Validate(FKind, FName, Value, mAllowed);
  if Result then
  begin
    ModalResult := mrOk;
  end
  else
  begin
    ModalResult := mrNone;
    FNote.ShowNote(TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.InvalidValue, [Value.Trim, mAllowed]),
      TAtlasSignalKind.Error);
  end;
end;

procedure TAtlasProjectOptionCellEditor.OkClick(Sender: TObject);
begin
  Accept;
end;

procedure TAtlasProjectOptionCellEditor.FolderClick(Sender: TObject);
var
  mFolder: string;
begin
  mFolder := FEdit.Text;
  if SelectDirectory(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.ChooseFolder), '', mFolder) then
  begin
    FEdit.Text := mFolder;
  end;
end;

class function TAtlasProjectOptionCellEditor.Edit(const AEditing: IAtlasProjectOptionsEditing;
  AKind: TAtlasOptionValueKind; const AName, AValue: string; const AChoices: TArray<string>;
  out AResult: string): Boolean;
var
  mEditor: TAtlasProjectOptionCellEditor;
begin
  AResult := '';
  mEditor := TAtlasProjectOptionCellEditor.CreateEditor(nil, AEditing, AKind, AName, AValue, AChoices);
  try
    Result := mEditor.ShowModal = mrOk;
    if Result then
    begin
      AResult := AEditing.Normalize(AKind, mEditor.Value, AName);
    end;
  finally
    mEditor.Free;
  end;
end;

end.
