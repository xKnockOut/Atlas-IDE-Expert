/// <summary>Dialog „Regel aus Beispiel“: Felder des Entwurfs, Ziel des Eintrags und Treffer des Probelaufs.</summary>
/// <remarks>
/// Dialog „Regel aus Beispiel“ von „Regel daraus …“ (#2609): oben, was im Code markiert war, darunter die Felder des
/// Entwurfs (Symbol oder verbotene Unit, Art, nur mit erstem Argument, Units mit "!" für Ausnahmen, Meldung, Ersatz,
/// Schweregrad), dann wohin der Eintrag geht, der Hinweis bei Überladungen und die Trefferzahl des Entwurfs mit den
/// ersten Stellen (Doppelklick springt hin). Jede Änderung eines Felds startet nach einer kurzen Pause einen neuen
/// Probelauf nur dieser Regel (Atlas.IDE.Rules.RuleFromExample.Hosting.Probe). Unten „In atlas.json eintragen“,
/// „Danach den Regel-Editor öffnen“ und „Abbrechen“. Reine VCL; den Probelauf liefert der Aufrufer, die Texte kommen
/// aus Atlas.IDE.Rules.RuleFromExample.Hosting.Summary.</remarks>
unit Atlas.IDE.Rules.RuleFromExample.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Rules.RuleFromExample.Contract,
  Atlas.IDE.Rules.RuleFromExample.Hosting.Probe;

type
  /// <summary>Eingabefelder des Dialogs; nicht vorhandene (Art, Argument und Ersatz gibt es nur für ein Symbol) sind
  /// nil.</summary>
  TAtlasRuleDraftFields = record
    Name: TEdit;
    Kind: TComboBox;
    OnlyWithArgument: TCheckBox;
    FirstArgument: TEdit;
    Units: TEdit;
    Message: TEdit;
    Replacement: TEdit;
    Severity: TComboBox;
  end;

  /// <summary>Anzeige und Knöpfe unter den Feldern.</summary>
  TAtlasRuleDraftParts = record
    Hits: TAtlasNoteLabel;
    SamplesRow: TPanel;
    Samples: TAtlasListBox;
    OpenAfter: TCheckBox;
    Write: TButton;
    Cancel: TButton;
  end;

  TAtlasRuleFromExampleDialog = class(TAtlasDialog)
  private
    FExample: TAtlasRuleExample;
    FTarget: TAtlasRuleDraftTarget;
    FChoice: TAtlasRuleDraftChoice;
    FFilling: Boolean;
    FFields: TAtlasRuleDraftFields;
    FParts: TAtlasRuleDraftParts;
    FProbe: TAtlasRuleDraftProbe;
    /// <summary>Innenhöhe mit und ohne den Bereich der Stellen.</summary>
    FHeightWithSamples: Integer;
    FHeightWithoutSamples: Integer;
    /// <summary>Hinweise, Felder und Fußzeile anlegen und die Höhe anpassen.</summary>
    procedure CreateParts;
    /// <summary>Felder des Entwurfs nach der Art des Vorschlags anlegen.</summary>
    procedure CreateFields;
    /// <summary>Trefferzeile, erste Stellen, „Danach öffnen“ und Knöpfe anlegen.</summary>
    procedure CreateFooter;
    /// <summary>Zeile mit Beschriftung ACaption und Feld AControl anlegen.</summary>
    function InputRow(const ACaption: string; AControl: TWinControl): TPanel;
    /// <summary>Eingabefeld, das Änderungen meldet.</summary>
    function NewEdit: TEdit;
    /// <summary>Auswahlfeld, das Änderungen meldet.</summary>
    function NewCombo: TComboBox;
    /// <summary>Zeile mit „nur mit erstem Argument“ und dem Feld des Arguments anlegen.</summary>
    procedure CreateArgumentRow;
    /// <summary>Feld geändert: Schreiben nach dem Entwurf freigeben und den Probelauf planen.</summary>
    procedure FieldChange(Sender: TObject);
    /// <summary>Haken „nur mit erstem Argument“ geändert: Feld des Arguments freigeben.</summary>
    procedure ArgumentClick(Sender: TObject);
    /// <summary>Knopf zum Eintragen: Wahl setzen (mit „Danach öffnen“) und schließen.</summary>
    procedure WriteClick(Sender: TObject);
    /// <summary>Doppelklick auf eine Stelle: dorthin springen.</summary>
    procedure SamplesDblClick(Sender: TObject);
    /// <summary>Entwurf aus den Feldern.</summary>
    function GetDraft: TAtlasRuleDraft;
    /// <summary>Felder aus dem Entwurf AValue füllen, ohne einen Probelauf zu starten.</summary>
    procedure SetDraft(const AValue: TAtlasRuleDraft);
    /// <summary>Trefferzeile und erste Stellen nach dem Stand des Probelaufs zeigen.</summary>
    procedure ShowHits;
  protected
    procedure DoShow; override;
  public
    /// <summary>Dialog zum Vorschlag AExample mit dem Ziel ATarget; ANewRun legt die Probeläufe an.</summary>
    constructor CreateDialog(AOwner: TComponent; const AExample: TAtlasRuleExample;
      const ATarget: TAtlasRuleDraftTarget; const ANewRun: TAtlasRuleDraftNewRun);
    destructor Destroy; override;
    /// <summary>Dialog zeigen (modal); die Wahl am Ende (Abbrechen auch beim Schließen). Mit Eintragen steht in
    /// ADraft die Eingabe.</summary>
    class function Execute(const AExample: TAtlasRuleExample; var ADraft: TAtlasRuleDraft;
      const ATarget: TAtlasRuleDraftTarget; const ANewRun: TAtlasRuleDraftNewRun): TAtlasRuleDraftChoice; static;
    /// <summary>Wahl am Ende.</summary>
    property Choice: TAtlasRuleDraftChoice read FChoice;
    /// <summary>Entwurf aus den Feldern.</summary>
    property Draft: TAtlasRuleDraft read GetDraft write SetDraft;
    /// <summary>Felder des Entwurfs.</summary>
    property Fields: TAtlasRuleDraftFields read FFields;
    /// <summary>Weitere Teile des Dialogs.</summary>
    property Parts: TAtlasRuleDraftParts read FParts;
    /// <summary>Probelauf des Entwurfs (Pause, Start, Lauf).</summary>
    property Probe: TAtlasRuleDraftProbe read FProbe;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Rules.RuleFromExample.Hosting.Texts,
  Atlas.IDE.Rules.RuleFromExample.Hosting.Summary;

const
  // Maße in logischen Pixeln: Breite des Dialogs, Spalte der Beschriftungen, Abstand, Zeile mit einem Feld, Hinweise
  // (eine und zwei Zeilen, Trefferzahl mit der Zeile der Baseline), Titel und Liste der Stellen.
  cDialogWidth = 620;
  cLabelColumn = 140;
  cGap = 8;
  cFieldWidth = cDialogWidth - cLabelColumn - 2 * cGap;
  cArgumentCheckWidth = 190;
  cArgumentEditWidth = cFieldWidth - cArgumentCheckWidth - cGap;
  cFieldRowHeight = 28;
  cFieldTop = 2;
  cNoteHeight = 20;
  cNoteTwoLinesHeight = 36;
  cHitsHeight = 40;
  cSamplesTitleHeight = 22;
  cSamplesHeight = 66;

function DialogText(AId: TAtlasRuleFromExampleDialogTextId): string;
begin
  Result := TAtlasRuleFromExampleDialogStrings.Text(AId);
end;

/// <summary>Beschriftungen der Arten bzw. Schweregrade für die Auswahl.</summary>
function Captions(ACount: Integer; const ACaption: TFunc<Integer, string>): TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := ACaption(mIndex);
  end;
end;

function KindCaptions: TArray<string>;
begin
  Result := Captions(Length(TAtlasRuleDraftSummary.cKinds),
    function(AIndex: Integer): string
    begin
      Result := TAtlasRuleDraftSummary.KindCaption(AIndex);
    end);
end;

function SeverityCaptions: TArray<string>;
begin
  Result := Captions(Length(TAtlasRuleDraftSummary.cSeverities),
    function(AIndex: Integer): string
    begin
      Result := TAtlasRuleDraftSummary.SeverityCaption(AIndex);
    end);
end;

/// <summary>Einträge der Auswahl; die Liste einer ComboBox braucht das Fenster, also erst nach dem Parent.</summary>
procedure FillCombo(ACombo: TComboBox; const AItems: TArray<string>);
var
  mItem: string;
begin
  ACombo.Items.BeginUpdate;
  try
    for mItem in AItems do
    begin
      ACombo.Items.Add(mItem);
    end;
  finally
    ACombo.Items.EndUpdate;
  end;
end;

{ TAtlasRuleFromExampleDialog }

constructor TAtlasRuleFromExampleDialog.CreateDialog(AOwner: TComponent; const AExample: TAtlasRuleExample;
  const ATarget: TAtlasRuleDraftTarget; const ANewRun: TAtlasRuleDraftNewRun);
begin
  inherited CreateDialog(AOwner, DialogText(TAtlasRuleFromExampleDialogTextId.Title), cDialogWidth);
  FExample := AExample;
  FTarget := ATarget;
  FChoice := TAtlasRuleDraftChoice.Cancel;
  FProbe := TAtlasRuleDraftProbe.Create(ANewRun, GetDraft,
    procedure
    begin
      ShowHits;
    end);
  CreateParts;
end;

destructor TAtlasRuleFromExampleDialog.Destroy;
begin
  // Der Probelauf überlebt den Dialog (späte Antworten): Er darf ihn nicht mehr erreichen.
  FreeAndNil(FProbe);
  inherited Destroy;
end;

function TAtlasRuleFromExampleDialog.NewEdit: TEdit;
begin
  Result := TEdit.Create(Self);
  Result.OnChange := FieldChange;
end;

function TAtlasRuleFromExampleDialog.NewCombo: TComboBox;
begin
  Result := TComboBox.Create(Self);
  Result.Style := csDropDownList;
  Result.OnChange := FieldChange;
end;

function TAtlasRuleFromExampleDialog.InputRow(const ACaption: string; AControl: TWinControl): TPanel;
begin
  Result := AddRow(cFieldRowHeight);
  AddLabel(Result, ACaption);
  AControl.Parent := Result;
  AControl.SetBounds(ScaleValue(cLabelColumn), ScaleValue(cFieldTop), ScaleValue(cFieldWidth), AControl.Height);
end;

procedure TAtlasRuleFromExampleDialog.CreateArgumentRow;
var
  mRow: TPanel;
begin
  mRow := AddRow(cFieldRowHeight);
  FFields.OnlyWithArgument := TCheckBox.Create(Self);
  FFields.OnlyWithArgument.Parent := mRow;
  FFields.OnlyWithArgument.SetBounds(ScaleValue(cLabelColumn), ScaleValue(cFieldTop),
    ScaleValue(cArgumentCheckWidth), FFields.OnlyWithArgument.Height);
  FFields.OnlyWithArgument.Caption := DialogText(TAtlasRuleFromExampleDialogTextId.OnlyWithArgument);
  FFields.OnlyWithArgument.OnClick := ArgumentClick;
  FFields.FirstArgument := NewEdit;
  FFields.FirstArgument.Parent := mRow;
  FFields.FirstArgument.SetBounds(ScaleValue(cLabelColumn + cArgumentCheckWidth + cGap), ScaleValue(cFieldTop),
    ScaleValue(cArgumentEditWidth), FFields.FirstArgument.Height);
end;

procedure TAtlasRuleFromExampleDialog.CreateFields;
var
  mSymbol: Boolean;
  mHint: TAtlasRuleFromExampleDialogTextId;
begin
  mSymbol := FExample.Kind = TAtlasRuleExampleKind.Symbol;
  FFields.Name := NewEdit;
  FFields.Units := NewEdit;
  if mSymbol then
  begin
    InputRow(DialogText(TAtlasRuleFromExampleDialogTextId.SymbolLabel), FFields.Name);
    FFields.Kind := NewCombo;
    InputRow(DialogText(TAtlasRuleFromExampleDialogTextId.KindLabel), FFields.Kind);
    FillCombo(FFields.Kind, KindCaptions);
    CreateArgumentRow;
    InputRow(DialogText(TAtlasRuleFromExampleDialogTextId.UnitsLabel), FFields.Units);
    mHint := TAtlasRuleFromExampleDialogTextId.UnitsHint;
  end
  else
  begin
    InputRow(DialogText(TAtlasRuleFromExampleDialogTextId.UsesDenyLabel), FFields.Name);
    InputRow(DialogText(TAtlasRuleFromExampleDialogTextId.UsesFromLabel), FFields.Units);
    mHint := TAtlasRuleFromExampleDialogTextId.UsesHint;
  end;
  AddNote(cNoteTwoLinesHeight).ShowNote(DialogText(mHint), TAtlasSignalKind.Info);
  FFields.Message := NewEdit;
  InputRow(DialogText(TAtlasRuleFromExampleDialogTextId.MessageLabel), FFields.Message);
  if mSymbol then
  begin
    FFields.Replacement := NewEdit;
    InputRow(DialogText(TAtlasRuleFromExampleDialogTextId.ReplacementLabel), FFields.Replacement);
  end;
  FFields.Severity := NewCombo;
  InputRow(DialogText(TAtlasRuleFromExampleDialogTextId.SeverityLabel), FFields.Severity);
  FillCombo(FFields.Severity, SeverityCaptions);
end;

procedure TAtlasRuleFromExampleDialog.CreateFooter;
var
  mRow: TPanel;
  mTitle: TLabel;
  mButtons: TAtlasButtonRow;
begin
  FParts.Hits := AddNote(cHitsHeight);
  FParts.SamplesRow := AddRow(cSamplesTitleHeight);
  mTitle := AddLabel(FParts.SamplesRow, DialogText(TAtlasRuleFromExampleDialogTextId.SamplesTitle));
  mTitle.Left := ScaleValue(cGap);
  FParts.Samples := AddList(cSamplesHeight, 0);
  FParts.Samples.OnDblClick := SamplesDblClick;
  mRow := AddRow(cFieldRowHeight);
  FParts.OpenAfter := TCheckBox.Create(Self);
  FParts.OpenAfter.Parent := mRow;
  FParts.OpenAfter.SetBounds(0, ScaleValue(cFieldTop), ScaleValue(cDialogWidth - 2 * cGap),
    FParts.OpenAfter.Height);
  FParts.OpenAfter.Caption := DialogText(TAtlasRuleFromExampleDialogTextId.OpenAfter);
  mButtons := AddButtonRow;
  FParts.Write := mButtons.AddButton(DialogText(TAtlasRuleFromExampleDialogTextId.Write), TAtlasButtonKind.Default);
  FParts.Write.OnClick := WriteClick;
  FParts.Cancel := mButtons.AddButton(DialogText(TAtlasRuleFromExampleDialogTextId.Cancel), TAtlasButtonKind.Cancel);
end;

procedure TAtlasRuleFromExampleDialog.CreateParts;
begin
  AddNote(cNoteHeight).ShowNote(TAtlasRuleDraftSummary.MarkedLine(FExample), TAtlasSignalKind.Info);
  CreateFields;
  if TAtlasRuleDraftSummary.OverloadsNote(FExample) <> '' then
  begin
    AddNote(cNoteTwoLinesHeight).ShowNote(TAtlasRuleDraftSummary.OverloadsNote(FExample), TAtlasSignalKind.Warn);
  end;
  AddNote(cNoteTwoLinesHeight).ShowNote(TAtlasRuleDraftSummary.TargetNote(FTarget), TAtlasSignalKind.Info);
  CreateFooter;
  FitHeight;
  FHeightWithSamples := ClientHeight;
  FHeightWithoutSamples := ClientHeight - FParts.SamplesRow.Height - FParts.Samples.Height -
    FParts.Samples.Margins.Top;
  ShowHits;
end;

function TAtlasRuleFromExampleDialog.GetDraft: TAtlasRuleDraft;
begin
  Result := Default(TAtlasRuleDraft);
  Result.Kind := FExample.Kind;
  Result.Name := Trim(FFields.Name.Text);
  Result.Units := Trim(FFields.Units.Text);
  Result.Message := Trim(FFields.Message.Text);
  Result.Severity := TAtlasRuleDraftSummary.cSeverities[Max(0, FFields.Severity.ItemIndex)];
  if FFields.Kind <> nil then
  begin
    Result.SymbolKind := TAtlasRuleDraftSummary.cKinds[Max(0, FFields.Kind.ItemIndex)];
  end;
  if FFields.OnlyWithArgument <> nil then
  begin
    Result.OnlyWithArgument := FFields.OnlyWithArgument.Checked;
    Result.FirstArgument := Trim(FFields.FirstArgument.Text);
  end;
  if FFields.Replacement <> nil then
  begin
    Result.Replacement := Trim(FFields.Replacement.Text);
  end;
end;

procedure TAtlasRuleFromExampleDialog.SetDraft(const AValue: TAtlasRuleDraft);
begin
  // Die Änderungen beim Füllen starten keinen Probelauf; den Anfang macht DoShow.
  FFilling := True;
  try
    FFields.Name.Text := AValue.Name;
    FFields.Units.Text := AValue.Units;
    FFields.Message.Text := AValue.Message;
    FFields.Severity.ItemIndex := TAtlasRuleDraftSummary.SeverityIndex(AValue.Severity);
    if FFields.Kind <> nil then
    begin
      FFields.Kind.ItemIndex := TAtlasRuleDraftSummary.KindIndex(AValue.SymbolKind);
    end;
    if FFields.OnlyWithArgument <> nil then
    begin
      FFields.OnlyWithArgument.Checked := AValue.OnlyWithArgument;
      FFields.FirstArgument.Text := AValue.FirstArgument;
      FFields.FirstArgument.Enabled := AValue.OnlyWithArgument;
    end;
    if FFields.Replacement <> nil then
    begin
      FFields.Replacement.Text := AValue.Replacement;
    end;
  finally
    FFilling := False;
  end;
  FParts.Write.Enabled := AValue.IsUsable;
end;

procedure TAtlasRuleFromExampleDialog.FieldChange(Sender: TObject);
var
  mDraft: TAtlasRuleDraft;
begin
  if FFilling then
  begin
    Exit;
  end;
  mDraft := GetDraft;
  FParts.Write.Enabled := mDraft.IsUsable;
  FProbe.Schedule;
end;

procedure TAtlasRuleFromExampleDialog.ArgumentClick(Sender: TObject);
begin
  FFields.FirstArgument.Enabled := FFields.OnlyWithArgument.Checked;
  FieldChange(Sender);
end;

procedure TAtlasRuleFromExampleDialog.DoShow;
begin
  inherited DoShow;
  FProbe.Start;
end;

procedure TAtlasRuleFromExampleDialog.ShowHits;
var
  mHits: TAtlasRuleDraftHits;
  mKind: TAtlasSignalKind;
  mSample: TAtlasRuleDraftSample;
  mShowSamples: Boolean;
begin
  mShowSamples := False;
  if FProbe.Run = nil then
  begin
    FParts.Hits.ShowNote('', TAtlasSignalKind.Info);
  end
  else
  begin
    mHits := FProbe.Run.Outcome;
    mKind := TAtlasSignalKind.Info;
    if mHits.State in [TAtlasRuleDraftState.Failed, TAtlasRuleDraftState.NoProject] then
    begin
      mKind := TAtlasSignalKind.Warn;
    end;
    FParts.Hits.ShowNote(string.Join(sLineBreak, TAtlasRuleDraftSummary.HitLines(mHits)), mKind);
    mShowSamples := (mHits.State = TAtlasRuleDraftState.Done) and (Length(mHits.Samples) > 0);
    FParts.Samples.Items.BeginUpdate;
    try
      FParts.Samples.Items.Clear;
      if mShowSamples then
      begin
        for mSample in mHits.Samples do
        begin
          FParts.Samples.Items.Add(TAtlasRuleDraftSummary.SampleCaption(mSample));
        end;
      end;
    finally
      FParts.Samples.Items.EndUpdate;
    end;
  end;
  FParts.SamplesRow.Visible := mShowSamples;
  FParts.Samples.Visible := mShowSamples;
  if mShowSamples then
  begin
    ClientHeight := FHeightWithSamples;
  end
  else
  begin
    ClientHeight := FHeightWithoutSamples;
  end;
end;

procedure TAtlasRuleFromExampleDialog.WriteClick(Sender: TObject);
begin
  FChoice := TAtlasRuleDraftChoice.Write;
  if FParts.OpenAfter.Checked then
  begin
    FChoice := TAtlasRuleDraftChoice.WriteAndOpen;
  end;
  ModalResult := mrOk;
end;

procedure TAtlasRuleFromExampleDialog.SamplesDblClick(Sender: TObject);
var
  mHits: TAtlasRuleDraftHits;
begin
  if FProbe.Run = nil then
  begin
    Exit;
  end;
  mHits := FProbe.Run.Outcome;
  if (FParts.Samples.ItemIndex >= 0) and (FParts.Samples.ItemIndex <= High(mHits.Samples)) then
  begin
    FProbe.Run.Open(mHits.Samples[FParts.Samples.ItemIndex]);
  end;
end;

class function TAtlasRuleFromExampleDialog.Execute(const AExample: TAtlasRuleExample; var ADraft: TAtlasRuleDraft;
  const ATarget: TAtlasRuleDraftTarget; const ANewRun: TAtlasRuleDraftNewRun): TAtlasRuleDraftChoice;
var
  mDialog: TAtlasRuleFromExampleDialog;
begin
  mDialog := TAtlasRuleFromExampleDialog.CreateDialog(nil, AExample, ATarget, ANewRun);
  try
    mDialog.Draft := ADraft;
    mDialog.ShowModal;
    Result := mDialog.Choice;
    if Result <> TAtlasRuleDraftChoice.Cancel then
    begin
      ADraft := mDialog.Draft;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
