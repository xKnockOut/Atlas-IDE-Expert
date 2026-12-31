/// <summary>Dialog „Test aus dem Debug-Halt“: Werte, Art des Tests, erwartetes Ergebnis, Name und Testunit.</summary>
/// <remarks>
/// Dialog „Test aus dem Debug-Halt“ (#1873), reine VCL:
///   Test für TGewicht.Parse aus dem Halt in Gewicht.pas:42
///   Werte aus dem Halt (abgewählte bleiben Platzhalter):
///   [x] AText = '12.5 kg'
///   [x] FEinheit (Feld) = 'kg'
///   [ ] FListe (Feld) = TODO, wird nicht übernommen
///   (•) Soll funktionieren   ( ) Soll EConvertError werfen
///   Erwartetes Ergebnis (Double; leer = Platzhalter): [        ]
///   Name des Tests: [ParseMit12_5Kg]
///   Testunit: Gewicht.Tests
///                                        [Test anlegen] [Abbrechen]
/// Zeilen ohne gelesenen Wert sind gesperrt. „Soll … werfen“ gibt es nur,
/// wenn das Programm an einer Exception steht; das erwartete Ergebnis nur bei
/// Funktionen und solange der Test funktionieren soll. Den Server fragt die
/// IDE-Schicht.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.FromDebugStopDialog;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Vcl.CheckLst,
  Atlas.Text.TestSeam,
  Atlas.IDE.Tests.Testing.Contract.FromDebugStop,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasTestFromDebugDialog = class(TAtlasDialog)
  private
    FDescription: TAtlasStopDescription;
    FChoice: TAtlasStopChoice;
    FValues: TCheckListBox;
    FWorks: TRadioButton;
    FRaises: TRadioButton;
    FExpected: TEdit;
    FName: TEdit;
    FCreate: TButton;
    /// <summary>Zeilen mit Ziel, Fundstelle ALocation und der Liste der Werte aus dem Halt anlegen.</summary>
    procedure CreateValues(const ALocation: string);
    /// <summary>Zeilen „Soll funktionieren“ bzw. „Soll … werfen“ und das erwartete Ergebnis anlegen.</summary>
    procedure CreateKind;
    /// <summary>Zeilen für Namen des Tests und Testunit anlegen.</summary>
    procedure CreateNameAndUnit;
    /// <summary>Erwartetes Ergebnis nur bei „Soll funktionieren“ freigeben.</summary>
    procedure KindClick(Sender: TObject);
  protected
    procedure DoShow; override;
  public
    /// <summary>Dialog zu ADescription (Zeilen mit Vorauswahl) und AChoice (Exception, Vorgaben); ALocation ist
    /// „Datei:Zeile“ des Halts.</summary>
    constructor CreateDialog(AOwner: TComponent; const ADescription: TAtlasStopDescription;
      const AChoice: TAtlasStopChoice; const ALocation: string);
    /// <summary>Liste füllen; braucht ein Fenster (DoShow, Tests nach HandleNeeded).</summary>
    procedure Fill;
    /// <summary>Beschreibung mit der Auswahl der Liste.</summary>
    function Description: TAtlasStopDescription;
    /// <summary>Art, erwarteter Wert und Name aus dem Dialog.</summary>
    function Choice: TAtlasStopChoice;
    /// <summary>True mit „Test anlegen“; Auswahl dann in ADescription und AChoice.</summary>
    class function Execute(var ADescription: TAtlasStopDescription; var AChoice: TAtlasStopChoice;
      const ALocation: string): Boolean; static;
    /// <summary>Liste der Werte (für Tests).</summary>
    [TestSeam]
    property ValueList: TCheckListBox read FValues;
    /// <summary>Auswahl „Soll funktionieren“ (für Tests).</summary>
    [TestSeam]
    property WorksButton: TRadioButton read FWorks;
    /// <summary>Auswahl „Soll … werfen“ (für Tests).</summary>
    [TestSeam]
    property RaisesButton: TRadioButton read FRaises;
    /// <summary>Feld für das erwartete Ergebnis (für Tests).</summary>
    [TestSeam]
    property ExpectedEdit: TEdit read FExpected;
    /// <summary>Feld für den Namen des Tests (für Tests).</summary>
    [TestSeam]
    property NameEdit: TEdit read FName;
    /// <summary>Knopf „Test anlegen“ (für Tests).</summary>
    [TestSeam]
    property CreateButton: TButton read FCreate;
  end;

implementation

uses
  System.UITypes,
  Vcl.Controls,
  Vcl.Graphics, // fsBold
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.IDE.Tests.Testing.Hosting.FromDebugStopModel;

const
  cDialogWidth = 520;
  cRowHeight = 26;
  cLabelWidth = 150;
  cListRows = 6;
  cListRowHeight = 20;
  cRadioHeight = 18;
  cEditHeight = 22;
  /// <summary>„Soll … werfen“ rechts neben „Soll funktionieren“.</summary>
  cRaisesLeft = cLabelWidth + 2 * TAtlasDialog.cRowGap;

{ TAtlasTestFromDebugDialog }

constructor TAtlasTestFromDebugDialog.CreateDialog(AOwner: TComponent; const ADescription: TAtlasStopDescription;
  const AChoice: TAtlasStopChoice; const ALocation: string);
var
  mButtons: TAtlasButtonRow;
begin
  inherited CreateDialog(AOwner, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsFromDebugTitle),
    cDialogWidth);
  FDescription := ADescription;
  FChoice := AChoice;
  CreateValues(ALocation);
  CreateKind;
  CreateNameAndUnit;
  mButtons := AddButtonRow;
  FCreate := mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsFromDebugCreate),
    TAtlasButtonKind.Default);
  FCreate.ModalResult := mrOk;
  mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsFromDebugCancel),
    TAtlasButtonKind.Cancel);
  FitHeight;
  AllowResize(FValues);
  KindClick(nil);
  ActiveControl := FName;
end;

procedure TAtlasTestFromDebugDialog.DoShow;
begin
  inherited DoShow;
  Fill;
end;

/// <summary>Überschrift und Liste der Werte.</summary>
procedure TAtlasTestFromDebugDialog.CreateValues(const ALocation: string);
var
  mRow: TPanel;
begin
  mRow := AddRow(cRowHeight);
  AddLabel(mRow, TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsFromDebugTarget, [FDescription.Target,
    ALocation])).Font.Style := [fsBold];
  mRow := AddRow(cRowHeight);
  AddLabel(mRow, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsFromDebugValues));
  FValues := TCheckListBox.Create(Self);
  // Lage vor Align und Parent wie bei AddRow.
  FValues.Top := NextTop;
  FValues.Height := ScaleValue(cListRows * cListRowHeight);
  FValues.AlignWithMargins := True;
  FValues.Margins.SetBounds(ScaleValue(cRowGap), 0, ScaleValue(cRowGap), 0);
  FValues.Align := alTop;
  FValues.Parent := Self;
end;

/// <summary>Art des Tests und erwartetes Ergebnis.</summary>
procedure TAtlasTestFromDebugDialog.CreateKind;
var
  mRow: TPanel;
begin
  mRow := AddRow(cRowHeight);
  FWorks := TRadioButton.Create(Self);
  FWorks.Parent := mRow;
  FWorks.Caption := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsFromDebugWorks);
  FWorks.SetBounds(ScaleValue(cRowGap), ScaleValue(cRowLabelTop), ScaleValue(cLabelWidth),
    ScaleValue(cRadioHeight));
  FWorks.Checked := not FChoice.Raises;
  FWorks.OnClick := KindClick;
  FRaises := TRadioButton.Create(Self);
  FRaises.Parent := mRow;
  FRaises.Caption := TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsFromDebugRaises,
    [FChoice.ExceptionClass]);
  FRaises.SetBounds(ScaleValue(cRaisesLeft), ScaleValue(cRowLabelTop), ScaleValue(cDialogWidth - cRaisesLeft),
    ScaleValue(cRadioHeight));
  FRaises.Checked := FChoice.Raises;
  FRaises.Enabled := TAtlasStopDialogModel.CanRaise(FChoice);
  FRaises.Visible := TAtlasStopDialogModel.CanRaise(FChoice);
  FRaises.OnClick := KindClick;
  FExpected := TEdit.Create(Self);
  if FDescription.ResultType = '' then
  begin
    Exit;
  end;
  mRow := AddRow(cRowHeight);
  AddLabel(mRow, TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsFromDebugExpected,
    [FDescription.ResultType]));
  mRow := AddRow(cRowHeight);
  FExpected.Parent := mRow;
  FExpected.SetBounds(ScaleValue(cRowGap), 0, ScaleValue(cDialogWidth - 2 * cRowGap), ScaleValue(cEditHeight));
  FExpected.Text := FChoice.Expected;
  FitRight(FExpected);
end;

/// <summary>Name des Tests und die Testunit.</summary>
procedure TAtlasTestFromDebugDialog.CreateNameAndUnit;
var
  mRow: TPanel;
begin
  mRow := AddRow(cRowHeight);
  AddLabel(mRow, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsFromDebugName));
  FName := TEdit.Create(Self);
  FName.Parent := mRow;
  FName.SetBounds(ScaleValue(cLabelWidth), 0, ScaleValue(cDialogWidth - cLabelWidth - cRowGap),
    ScaleValue(cEditHeight));
  FName.Text := FDescription.TestName;
  FitRight(FName);
  mRow := AddRow(cRowHeight);
  AddLabel(mRow, TAtlasStopDialogModel.UnitCaption(FDescription));
end;

procedure TAtlasTestFromDebugDialog.KindClick(Sender: TObject);
begin
  FExpected.Enabled := FWorks.Checked;
end;

procedure TAtlasTestFromDebugDialog.Fill;
var
  mIndex: Integer;
begin
  if FValues.Items.Count > 0 then
  begin
    Exit;
  end;
  FValues.Items.BeginUpdate;
  try
    for mIndex := 0 to High(FDescription.Rows) do
    begin
      FValues.Items.Add(TAtlasStopDialogModel.RowCaption(FDescription.Rows[mIndex]));
      FValues.Checked[mIndex] := FDescription.Rows[mIndex].Chosen;
      FValues.ItemEnabled[mIndex] := TAtlasStopDialogModel.CanChoose(FDescription.Rows[mIndex]);
    end;
  finally
    FValues.Items.EndUpdate;
  end;
end;

function TAtlasTestFromDebugDialog.Description: TAtlasStopDescription;
var
  mChecked: TArray<Boolean>;
  mIndex: Integer;
begin
  SetLength(mChecked, FValues.Items.Count);
  for mIndex := 0 to High(mChecked) do
  begin
    mChecked[mIndex] := FValues.Checked[mIndex];
  end;
  Result := TAtlasStopDialogModel.Chosen(FDescription, mChecked);
end;

function TAtlasTestFromDebugDialog.Choice: TAtlasStopChoice;
begin
  Result := TAtlasStopDialogModel.Choice(FChoice, FRaises.Checked, FExpected.Text, FName.Text);
end;

class function TAtlasTestFromDebugDialog.Execute(var ADescription: TAtlasStopDescription;
  var AChoice: TAtlasStopChoice; const ALocation: string): Boolean;
var
  mDialog: TAtlasTestFromDebugDialog;
begin
  mDialog := TAtlasTestFromDebugDialog.CreateDialog(Application, ADescription, AChoice, ALocation);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      ADescription := mDialog.Description;
      AChoice := mDialog.Choice;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
