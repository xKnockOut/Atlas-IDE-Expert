/// <summary>Filter der TODO-Liste, reine VCL: Kategorie, Person, Unit, Marke und „Erledigte zeigen“.</summary>
/// <remarks>
/// Filter der TODO-Liste (#68): Kategorie (-c), Person (-o), Unit und Marke
/// als Auswahlfelder, in die man auch tippen kann (Vorschläge aus der letzten
/// Liste), dazu „Erledigte zeigen (DONE)“. „Anzeigen“ übernimmt, Enter auch;
/// „Zurücksetzen“ leert alle Felder; Esc bricht ab. Reine VCL; die Abfrage
/// mit dem Filter macht der Aufrufer über den Filter des Servers.</remarks>
unit Atlas.IDE.Bookmarks.Todos.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Bookmarks.Todos.Hosting.List,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasTodoFilterDialog = class(TAtlasDialog)
  private
    FCategory: TComboBox;
    FOwner: TComboBox;
    FUnit: TComboBox;
    FKeyword: TComboBox;
    FIncludeDone: TCheckBox;
    FHint: TLabel;
    FOk: TButton;
    FCancel: TButton;
    FReset: TButton;
    FNextTop: Integer;
    /// <summary>Legt Beschriftung ACaption und ein Auswahlfeld mit den Vorschlägen AItems und dem Text AText
    /// an.</summary>
    function AddCombo(const ACaption: string; const AItems: TArray<string>; const AText: string): TComboBox;
    /// <summary>„Anzeigen“: schließt mit mrOk.</summary>
    procedure OkClick(Sender: TObject);
    /// <summary>„Abbrechen“: schließt mit mrCancel.</summary>
    procedure CancelClick(Sender: TObject);
    /// <summary>„Zurücksetzen“: leert alle Felder und setzt den Fokus in „Kategorie“.</summary>
    procedure ResetClick(Sender: TObject);
  public
    /// <summary>Baut den Dialog mit den Vorschlägen AChoices und dem aktuellen Filter AFilter.</summary>
    constructor CreateDialog(AOwner: TComponent; const AChoices: TAtlasTodoChoices; const AFilter: TAtlasTodoFilter);
    /// <summary>Filter aus den Feldern, ohne Leerraum am Rand.</summary>
    function Filter: TAtlasTodoFilter;
    /// <summary>Zeigt den Dialog modal; True mit dem neuen Filter in AFilter, False bei Abbrechen.</summary>
    class function Execute(const AChoices: TAtlasTodoChoices; var AFilter: TAtlasTodoFilter): Boolean; static;
    /// <summary>Auswahlfeld „Kategorie“ (-c).</summary>
    property CategoryBox: TComboBox read FCategory;
    /// <summary>Auswahlfeld „Person“ (-o).</summary>
    property OwnerBox: TComboBox read FOwner;
    /// <summary>Auswahlfeld „Unit“.</summary>
    property UnitBox: TComboBox read FUnit;
    /// <summary>Auswahlfeld „Marke“.</summary>
    property KeywordBox: TComboBox read FKeyword;
    /// <summary>Schalter „Erledigte zeigen (DONE)“.</summary>
    property IncludeDoneCheck: TCheckBox read FIncludeDone;
    /// <summary>Knopf „Anzeigen“.</summary>
    property OkButton: TButton read FOk;
    /// <summary>Knopf „Abbrechen“.</summary>
    property CancelButton: TButton read FCancel;
    /// <summary>Knopf „Zurücksetzen“.</summary>
    property ResetButton: TButton read FReset;
  end;

implementation

uses
  Atlas.IDE.Bookmarks.Todos.Hosting.Texts,
  Atlas.Vcl.Controls.WrapLabel;

const
  cGap = 8;
  // Höhe der Knopfleiste unten, logische Pixel.
  cBottomHeight = 44;
  cDialogWidth = 420;
  cLabelWidth = 120;
  // Höhen von Kästchen, Hinweis (zwei Zeilen), Beschriftung und Auswahlfeld; Beschriftung etwas tiefer als das
  // Auswahlfeld, damit die Texte auf einer Linie stehen. Logische Pixel.
  cCheckHeight = 20;
  cHintHeight = 32;
  cLabelHeight = 18;
  cComboHeight = 23;
  cLabelTop = 3;

{ TAtlasTodoFilterDialog }

constructor TAtlasTodoFilterDialog.CreateDialog(AOwner: TComponent; const AChoices: TAtlasTodoChoices;
  const AFilter: TAtlasTodoFilter);
var
  mBottom: TPanel;
begin
  inherited CreateDialog(AOwner, TAtlasTodosViewTexts.Text(TAtlasTodosViewTextId.TodoFilterTitle), cDialogWidth);
  BorderIcons := [biSystemMenu];
  FNextTop := ScaleValue(cGap);

  FCategory := AddCombo(TAtlasTodosViewTexts.Text(TAtlasTodosViewTextId.TodoFilterCategory), AChoices.Categories,
    AFilter.Category);
  FOwner := AddCombo(TAtlasTodosViewTexts.Text(TAtlasTodosViewTextId.TodoFilterOwner), AChoices.Owners,
    AFilter.Owner);
  FUnit := AddCombo(TAtlasTodosViewTexts.Text(TAtlasTodosViewTextId.TodoFilterUnit), AChoices.Units,
    AFilter.UnitName);
  FKeyword := AddCombo(TAtlasTodosViewTexts.Text(TAtlasTodosViewTextId.TodoFilterKeyword), AChoices.Keywords,
    AFilter.Keyword);

  FIncludeDone := TCheckBox.Create(Self);
  FIncludeDone.Parent := Self;
  FIncludeDone.Caption := TAtlasTodosViewTexts.Text(TAtlasTodosViewTextId.TodoFilterDone);
  FIncludeDone.Checked := AFilter.IncludeDone;
  FIncludeDone.SetBounds(ScaleValue(cGap + cLabelWidth), FNextTop, ClientWidth - ScaleValue(2 * cGap + cLabelWidth),
    ScaleValue(cCheckHeight));
  FNextTop := FIncludeDone.Top + FIncludeDone.Height + ScaleValue(cGap);

  FHint := TAtlasWrapLabel.Create(Self);
  FHint.Parent := Self;
  FHint.ShowAccelChar := False;
  FHint.AutoSize := False;
  FHint.Caption := TAtlasTodosViewTexts.Text(TAtlasTodosViewTextId.TodoFilterHint);
  FHint.SetBounds(ScaleValue(cGap), FNextTop, ClientWidth - ScaleValue(2 * cGap), ScaleValue(cHintHeight));
  FNextTop := FHint.Top + FHint.Height;

  mBottom := TPanel.Create(Self);
  mBottom.Parent := Self;
  mBottom.Align := alBottom;
  mBottom.Height := ScaleValue(cBottomHeight);
  mBottom.BevelOuter := bvNone;
  // Rechts „Abbrechen“, links davon „Anzeigen“; ganz links „Zurücksetzen“.
  FCancel := NewFooterButton(mBottom, TAtlasTodosViewTexts.Text(TAtlasTodosViewTextId.TodoFilterCancel), CancelClick);
  FCancel.Cancel := True;
  FCancel.Left := mBottom.ClientWidth - FCancel.Width - ScaleValue(cGap);
  FOk := NewFooterButton(mBottom, TAtlasTodosViewTexts.Text(TAtlasTodosViewTextId.TodoFilterOk), OkClick);
  FOk.Default := True;
  FOk.Left := FCancel.Left - FOk.Width - ScaleValue(cGap);
  FReset := NewFooterButton(mBottom, TAtlasTodosViewTexts.Text(TAtlasTodosViewTextId.TodoFilterReset), ResetClick);
  FReset.Anchors := [akTop, akLeft];
  FReset.Left := ScaleValue(cGap);

  ClientHeight := FNextTop + ScaleValue(cGap) + mBottom.Height;
  ActiveControl := FCategory;
end;

function TAtlasTodoFilterDialog.AddCombo(const ACaption: string; const AItems: TArray<string>;
  const AText: string): TComboBox;
var
  mPrompt: TLabel;
  mItem: string;
begin
  mPrompt := TLabel.Create(Self);
  mPrompt.Parent := Self;
  mPrompt.ShowAccelChar := False;
  mPrompt.Caption := ACaption;
  mPrompt.SetBounds(ScaleValue(cGap), FNextTop + ScaleValue(cLabelTop), ScaleValue(cLabelWidth - cGap),
    ScaleValue(cLabelHeight));

  Result := TComboBox.Create(Self);
  Result.Parent := Self;
  // Auswahl aus der letzten Liste oder freier Text (etwa eine Unit, die gerade keine Einträge hat).
  Result.Style := csDropDown;
  Result.AutoComplete := True;
  Result.SetBounds(ScaleValue(cGap + cLabelWidth), FNextTop, ClientWidth - ScaleValue(2 * cGap + cLabelWidth),
    ScaleValue(cComboHeight));
  Result.Items.BeginUpdate;
  try
    for mItem in AItems do
    begin
      Result.Items.Add(mItem);
    end;
  finally
    Result.Items.EndUpdate;
  end;
  Result.Text := AText;
  mPrompt.FocusControl := Result;
  FNextTop := Result.Top + Result.Height + ScaleValue(cGap);
end;

procedure TAtlasTodoFilterDialog.OkClick(Sender: TObject);
begin
  ModalResult := mrOk;
end;

procedure TAtlasTodoFilterDialog.CancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TAtlasTodoFilterDialog.ResetClick(Sender: TObject);
begin
  FCategory.Text := '';
  FOwner.Text := '';
  FUnit.Text := '';
  FKeyword.Text := '';
  FIncludeDone.Checked := False;
  ActiveControl := FCategory;
end;

function TAtlasTodoFilterDialog.Filter: TAtlasTodoFilter;
begin
  Result := Default(TAtlasTodoFilter);
  Result.Category := FCategory.Text;
  Result.Owner := FOwner.Text;
  Result.UnitName := FUnit.Text;
  Result.Keyword := FKeyword.Text;
  Result.IncludeDone := FIncludeDone.Checked;
  Result := Result.Trimmed;
end;

class function TAtlasTodoFilterDialog.Execute(const AChoices: TAtlasTodoChoices;
  var AFilter: TAtlasTodoFilter): Boolean;
var
  mDialog: TAtlasTodoFilterDialog;
begin
  mDialog := TAtlasTodoFilterDialog.CreateDialog(nil, AChoices, AFilter);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      AFilter := mDialog.Filter;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
