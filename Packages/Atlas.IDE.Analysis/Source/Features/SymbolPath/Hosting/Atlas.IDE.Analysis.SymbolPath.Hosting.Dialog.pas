/// <summary>Eingabedialog „Weg zwischen Symbolen“, reine VCL: „Von“, „Nach“ mit Vorschlägen, Schritte, alle kürzesten
/// Wege.</summary>
/// <remarks>
/// Eingabedialog „Weg zwischen Symbolen“ (#1117), reine VCL: zwei Felder
/// „Von“ und „Nach“ mit Vervollständigung, „Höchstens Schritte“ (1–16) und
/// „Alle gleich kurzen Wege“. Die Vorschläge beim Tippen (Symbole des
/// Projekts, setzt die IDE-Schicht) zeigt TAtlasSymbolPathSuggestions in einer
/// Liste unter dem Feld; Esc schließt erst die Liste, dann den Dialog. Ohne
/// beide Angaben bleibt der Dialog offen und sagt, was fehlt. Aufgebaut wird
/// im Code (keine DFM), damit der Dialog ohne Ressource entsteht.</remarks>
unit Atlas.IDE.Analysis.SymbolPath.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.Graphics,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Analysis.SymbolPath.Hosting.Suggestions;

type
  TAtlasSymbolPathRequestInput = record
    From: string;
    To_: string;
    MaxSteps: Integer;
    All: Boolean;
  end;

  TAtlasSymbolPathDialog = class(TAtlasDialog)
  private
    FFrom: TEdit;
    FTo: TEdit;
    FSteps: TEdit;
    FStepsUpDown: TUpDown;
    FAll: TCheckBox;
    FMessage: TLabel;
    FSearch: TButton;
    FCancel: TButton;
    /// <summary>Vorschlagsliste der Felder „Von“ und „Nach“.</summary>
    FSuggestions: TAtlasSymbolPathSuggestions;
    /// <summary>Beim Tippen: Hinweis auf fehlende Angaben löschen.</summary>
    procedure Typing(Sender: TObject);
    /// <summary>„Suchen“: wie Accept.</summary>
    procedure SearchClick(Sender: TObject);
    /// <summary>Enter und Esc bei offener Vorschlagsliste: übernehmen bzw. Liste schließen, statt „Suchen“
    /// oder „Abbrechen“ auszulösen (die VCL fragt Standard- und Abbrechen-Knopf vor OnKeyDown).</summary>
    procedure CMDialogKey(var Message: TCMDialogKey); message CM_DIALOGKEY;
    /// <summary>Schließt die Vorschläge und den Dialog mit mrOk, wenn beide Angaben da sind.</summary>
    procedure Accept;
    /// <summary>Angaben aus den Feldern; Schritte auf 1 bis cMaxSteps begrenzt.</summary>
    function GetInput: TAtlasSymbolPathRequestInput;
    /// <summary>Setzt die Felder auf AValue; ungültige Schrittzahlen werden zur Vorgabe.</summary>
    procedure SetInput(const AValue: TAtlasSymbolPathRequestInput);
    /// <summary>Liste der Vorschläge.</summary>
    function GetSuggestionList: TListBox;
  public
    /// <summary>Baut den Dialog im Code; ASuggest liefert die Vorschläge beim Tippen.</summary>
    constructor CreateDialog(AOwner: TComponent; const ASuggest: TAtlasSymbolPathSuggest);
    /// <summary>Vorschläge für AEdit sofort holen und zeigen (ohne Pause; auch für Tests).</summary>
    procedure Suggest(AEdit: TEdit);
    /// <summary>Gewählten Vorschlag ins Feld übernehmen.</summary>
    procedure TakeSuggestion;
    /// <summary>Beide Angaben vorhanden; sonst Hinweis und Fokus ins leere Feld.</summary>
    function Validate: Boolean;
    /// <summary>Modal zeigen; True mit AInput, wenn „Suchen“ gewählt wurde.</summary>
    class function Execute(const ASuggest: TAtlasSymbolPathSuggest; var AInput: TAtlasSymbolPathRequestInput): Boolean;
      static;
    /// <summary>Angaben im Dialog.</summary>
    property Input: TAtlasSymbolPathRequestInput read GetInput write SetInput;
    /// <summary>Feld „Von“.</summary>
    property FromEdit: TEdit read FFrom;
    /// <summary>Feld „Nach“.</summary>
    property ToEdit: TEdit read FTo;
    /// <summary>Feld „Höchstens Schritte“.</summary>
    property StepsEdit: TEdit read FSteps;
    /// <summary>Schalter „Alle gleich kurzen Wege“.</summary>
    property AllCheck: TCheckBox read FAll;
    /// <summary>Hinweis, welche Angabe fehlt.</summary>
    property MessageLabel: TLabel read FMessage;
    /// <summary>Liste der Vorschläge unter dem Feld.</summary>
    property SuggestionList: TListBox read GetSuggestionList;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Atlas.IDE.Analysis.SymbolPath.Hosting.Texts,
  Atlas.IDE.Analysis.Framework.Dialogs.FormLayout,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service;

const
  cDefaultSteps = 8;
  cMaxSteps = 16;
  // Höhe der Vorschlagsliste bei 96 dpi.
  cSuggestionsHeight = 160;
  // Breite der Eingabefelder und des Felds „Höchstens Schritte“ bei 96 dpi.
  cEditWidth = 360;
  cStepsWidth = 50;

{ TAtlasSymbolPathDialog }

// Nicht "AddLabel": Im Konstruktor verdeckt die geerbte Methode AddLabel des Dialogs den Namen (E2010/E2034).
function AddFieldLabel(ADialog: TAtlasSymbolPathDialog; const ALayout: TAtlasFormLayout; const AText: string;
  ATop: Integer; AFocus: TWinControl): TLabel;
begin
  Result := TLabel.Create(ADialog);
  Result.Parent := ADialog;
  Result.Left := ALayout.Gap;
  Result.Top := ATop + ALayout.LabelOffset;
  Result.Caption := AText;
  Result.FocusControl := AFocus;
end;

function NewEdit(ADialog: TAtlasSymbolPathDialog; const ALayout: TAtlasFormLayout; ATop: Integer;
  ASuggestions: TAtlasSymbolPathSuggestions): TEdit;
begin
  Result := TEdit.Create(ADialog);
  Result.Parent := ADialog;
  Result.Left := ALayout.FieldLeft;
  Result.Top := ATop;
  Result.Width := ALayout.EditWidth;
  Result.TextHint := TAtlasSymbolPathSearchTexts.Text(TAtlasSymbolPathSearchTextId.SymbolPathInputHint);
  ASuggestions.Attach(Result);
end;

/// <summary>„Höchstens Schritte“ mit Drehfeld und „Alle gleich kurzen Wege“ ab AY; AY steht danach darunter.</summary>
procedure BuildOptions(ADialog: TAtlasSymbolPathDialog; const ALayout: TAtlasFormLayout; var AY: Integer);
begin
  ADialog.FSteps := TEdit.Create(ADialog);
  ADialog.FSteps.Parent := ADialog;
  ADialog.FSteps.Left := ALayout.FieldLeft;
  ADialog.FSteps.Top := AY;
  ADialog.FSteps.Width := MulDiv(cStepsWidth, ADialog.CurrentPPI, 96);
  ADialog.FSteps.NumbersOnly := True;
  ADialog.FSteps.OnEnter := ADialog.FSuggestions.ControlEnter;
  ADialog.FStepsUpDown := TUpDown.Create(ADialog);
  ADialog.FStepsUpDown.Parent := ADialog;
  ADialog.FStepsUpDown.Associate := ADialog.FSteps;
  ADialog.FStepsUpDown.Min := 1;
  ADialog.FStepsUpDown.Max := cMaxSteps;
  ADialog.FStepsUpDown.Position := cDefaultSteps;
  AddFieldLabel(ADialog, ALayout, TAtlasSymbolPathSearchTexts.Text(TAtlasSymbolPathSearchTextId.SymbolPathMaxSteps), AY,
    ADialog.FSteps);
  Inc(AY, ADialog.FSteps.Height + ALayout.Spacing);
  ADialog.FAll := TCheckBox.Create(ADialog);
  ADialog.FAll.Parent := ADialog;
  ADialog.FAll.Left := ALayout.FieldLeft;
  ADialog.FAll.Top := AY;
  ADialog.FAll.Width := ALayout.EditWidth;
  ADialog.FAll.Caption := TAtlasSymbolPathSearchTexts.Text(TAtlasSymbolPathSearchTextId.SymbolPathAll);
  ADialog.FAll.OnEnter := ADialog.FSuggestions.ControlEnter;
  Inc(AY, ADialog.FAll.Height + ALayout.Spacing);
end;

/// <summary>Meldungszeile und die Knöpfe „Suchen“ und „Abbrechen“ ab AY; danach die Höhe des Dialogs.</summary>
procedure BuildButtons(ADialog: TAtlasSymbolPathDialog; const ALayout: TAtlasFormLayout; AY: Integer);
begin
  ADialog.FMessage := TLabel.Create(ADialog);
  ADialog.FMessage.Parent := ADialog;
  ADialog.FMessage.Left := ALayout.Gap;
  ADialog.FMessage.Top := AY;
  ADialog.FMessage.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  // Mit seFont übergeht der Stil Font.Color.
  ADialog.FMessage.StyleElements := ADialog.FMessage.StyleElements - [seFont];
  ADialog.FMessage.ShowAccelChar := False;
  Inc(AY, ADialog.FMessage.Height + ALayout.Spacing);
  ADialog.FCancel := TButton.Create(ADialog);
  ADialog.FCancel.Parent := ADialog;
  ADialog.FCancel.Caption := TAtlasSymbolPathSearchTexts.Text(TAtlasSymbolPathSearchTextId.SymbolPathCancel);
  ADialog.FCancel.Cancel := True;
  ADialog.FCancel.ModalResult := mrCancel;
  ADialog.FCancel.Top := AY;
  ADialog.FCancel.Left := ADialog.ClientWidth - ALayout.Gap - ADialog.FCancel.Width;
  ADialog.FSearch := TButton.Create(ADialog);
  ADialog.FSearch.Parent := ADialog;
  ADialog.FSearch.Caption := TAtlasSymbolPathSearchTexts.Text(TAtlasSymbolPathSearchTextId.SymbolPathSearch);
  ADialog.FSearch.Default := True;
  ADialog.FSearch.Top := AY;
  ADialog.FSearch.Left := ADialog.FCancel.Left - ALayout.Spacing - ADialog.FSearch.Width;
  ADialog.FSearch.OnClick := ADialog.SearchClick;
  ADialog.ClientHeight := AY + ADialog.FSearch.Height + ALayout.Gap;
end;

{ TAtlasSymbolPathDialog }

constructor TAtlasSymbolPathDialog.CreateDialog(AOwner: TComponent; const ASuggest: TAtlasSymbolPathSuggest);
var
  mLayout: TAtlasFormLayout;
  mY: Integer;
begin
  inherited CreateDialog(AOwner, '', 0);
  Caption := TAtlasSymbolPathSearchTexts.Text(TAtlasSymbolPathSearchTextId.SymbolPathCaption);
  mLayout := TAtlasFormLayout.Create(cEditWidth, CurrentPPI);
  ClientWidth := mLayout.ClientWidth;
  // Liste über den Feldern darunter, erst beim Tippen sichtbar.
  FSuggestions := TAtlasSymbolPathSuggestions.CreateIn(Self, ASuggest, mLayout.EditWidth,
    MulDiv(cSuggestionsHeight, CurrentPPI, 96));
  FSuggestions.OnTyping := Typing;
  mY := mLayout.Gap;
  FFrom := NewEdit(Self, mLayout, mY, FSuggestions);
  AddFieldLabel(Self, mLayout, TAtlasSymbolPathSearchTexts.Text(TAtlasSymbolPathSearchTextId.SymbolPathFrom), mY,
    FFrom);
  Inc(mY, FFrom.Height + mLayout.Spacing);
  FTo := NewEdit(Self, mLayout, mY, FSuggestions);
  AddFieldLabel(Self, mLayout, TAtlasSymbolPathSearchTexts.Text(TAtlasSymbolPathSearchTextId.SymbolPathTo), mY, FTo);
  Inc(mY, FTo.Height + mLayout.Spacing);
  BuildOptions(Self, mLayout, mY);
  BuildButtons(Self, mLayout, mY);
  ActiveControl := FFrom;
end;

function TAtlasSymbolPathDialog.GetInput: TAtlasSymbolPathRequestInput;
begin
  Result.From := Trim(FFrom.Text);
  Result.To_ := Trim(FTo.Text);
  Result.MaxSteps := EnsureRange(StrToIntDef(FSteps.Text, cDefaultSteps), 1, cMaxSteps);
  Result.All := FAll.Checked;
end;

procedure TAtlasSymbolPathDialog.SetInput(const AValue: TAtlasSymbolPathRequestInput);
begin
  FSuggestions.Fill(FFrom, AValue.From);
  FSuggestions.Fill(FTo, AValue.To_);
  if (AValue.MaxSteps >= 1) and (AValue.MaxSteps <= cMaxSteps) then
  begin
    FStepsUpDown.Position := AValue.MaxSteps;
  end
  else
  begin
    FStepsUpDown.Position := cDefaultSteps;
  end;
  // Ohne Fenster schreibt TUpDown nicht ins verbundene Feld; GetInput liest das Feld.
  FSteps.Text := IntToStr(FStepsUpDown.Position);
  FAll.Checked := AValue.All;
end;

function TAtlasSymbolPathDialog.GetSuggestionList: TListBox;
begin
  Result := FSuggestions.List;
end;

procedure TAtlasSymbolPathDialog.Typing(Sender: TObject);
begin
  FMessage.Caption := '';
end;

procedure TAtlasSymbolPathDialog.SearchClick(Sender: TObject);
begin
  Accept;
end;

procedure TAtlasSymbolPathDialog.CMDialogKey(var Message: TCMDialogKey);
begin
  if FSuggestions.HandleDialogKey(Message.CharCode) then
  begin
    Message.Result := 1;
    Exit;
  end;
  inherited;
end;

procedure TAtlasSymbolPathDialog.Accept;
begin
  FSuggestions.Hide;
  if Validate then
  begin
    ModalResult := mrOk;
  end;
end;

procedure TAtlasSymbolPathDialog.Suggest(AEdit: TEdit);
begin
  FSuggestions.Show(AEdit);
end;

procedure TAtlasSymbolPathDialog.TakeSuggestion;
begin
  FSuggestions.Take;
end;

function TAtlasSymbolPathDialog.Validate: Boolean;
begin
  Result := (Trim(FFrom.Text) <> '') and (Trim(FTo.Text) <> '');
  if Result then
  begin
    Exit;
  end;
  FMessage.Caption := TAtlasSymbolPathSearchTexts.Text(TAtlasSymbolPathSearchTextId.SymbolPathMissing);
  if Trim(FFrom.Text) = '' then
  begin
    ActiveControl := FFrom;
  end
  else
  begin
    ActiveControl := FTo;
  end;
end;

class function TAtlasSymbolPathDialog.Execute(const ASuggest: TAtlasSymbolPathSuggest;
  var AInput: TAtlasSymbolPathRequestInput): Boolean;
var
  mDialog: TAtlasSymbolPathDialog;
begin
  mDialog := TAtlasSymbolPathDialog.CreateDialog(Application, ASuggest);
  try
    mDialog.Input := AInput;
    // Von schon gefüllt („Weg von hier nach …“): gleich ins Ziel.
    if mDialog.FFrom.Text <> '' then
    begin
      mDialog.ActiveControl := mDialog.FTo;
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
