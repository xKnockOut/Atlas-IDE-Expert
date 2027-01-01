/// <summary>Dialog zum Anlegen oder Bearbeiten einer Exception-Regel.</summary>
/// <remarks>
/// Eine Exception-Regel anlegen oder bearbeiten (#838), reine VCL:
///   Klasse:   [EConvertError                    ] [ ] mit Nachfahren
///   Ort:      [Bericht.Druck.*                  ]
///             Unit, Klasse oder Unit.Klasse.Methode; * als Platzhalter; leer = überall
///   Meldung:  [                                 ] [ ] regulärer Ausdruck
///             [Meldung passt ▾]
///   Aktion:   [Weiterlaufen ▾]                    [x] eingeschaltet
///   Gilt für: [nur für mich ▾]  (oder alle im Projekt, .atlas)
///                                           [Übernehmen] [Abbrechen]
/// „Übernehmen“ geht nur mit Klasse und gültigem Muster. „Gilt für“ ist mit
/// der Herkunft der Regel vorbelegt. Aufgebaut im Code (keine DFM).</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ExceptionRuleEdit;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  TAtlasExceptionRuleEditDialog = class(TAtlasDialog)
  private
    FDebug: TAtlasDebugLogic;
    FRule: TAtlasExceptionRule;
    FClass: TEdit;
    FDescendants: TCheckBox;
    FOrigin: TComboBox;
    FPlace: TEdit;
    FMessage: TEdit;
    FRegex: TCheckBox;
    FMatch: TComboBox;
    FAction: TComboBox;
    FEnabled: TCheckBox;
    FNote: TAtlasNoteLabel;
    FSave: TButton;
    FFilled: Boolean;
    /// <summary>Neue Zeile mit Beschriftung ACaption.</summary>
    function AddField(const ACaption: string): TPanel;
    /// <summary>Neues Eingabefeld in ARow mit Text AText.</summary>
    function AddEdit(ARow: TPanel; const AText: string): TEdit;
    /// <summary>Neue Auswahlliste in ARow.</summary>
    function AddCombo(ARow: TPanel): TComboBox;
    /// <summary>Neues Kontrollkästchen rechts in ARow mit Text AText.</summary>
    function AddCheck(ARow: TPanel; AText: TAtlasExceptionsTextId; AChecked: Boolean): TCheckBox;
    /// <summary>Legt die Zeilen für die Meldung an.</summary>
    procedure CreateMessageRows;
    /// <summary>Eingabe geändert: prüft Klasse und Muster und gibt „Speichern“ frei.</summary>
    procedure InputChange(Sender: TObject);
    /// <summary>Speichert, wenn die Eingaben gültig sind.</summary>
    procedure SaveClick(Sender: TObject);
  protected
    procedure DoShow; override;
  public
    /// <summary>ANew: Titel „anlegen“ statt „bearbeiten“.</summary>
    constructor CreateFor(ADebug: TAtlasDebugLogic; AOwner: TComponent; const ARule: TAtlasExceptionRule;
      ANew: Boolean);
    /// <summary>Auswahlfelder füllen; braucht ein Fenster (DoShow, Tests nach HandleNeeded). Einmal.</summary>
    procedure Fill;
    /// <summary>Regel aus den Feldern; False ohne Klasse oder mit ungültigem Muster.</summary>
    function TryRule(out ARule: TAtlasExceptionRule): Boolean;
    /// <summary>Dialog zeigen; True mit ARule nach „Übernehmen“.</summary>
    class function Execute(ADebug: TAtlasDebugLogic; var ARule: TAtlasExceptionRule; ANew: Boolean): Boolean; static;
    /// <summary>Text der Aktion für Listen und Auswahl.</summary>
    class function ActionText(AAction: TAtlasExceptionAction): string; static;
    /// <summary>Klasse.</summary>
    property ClassEdit: TEdit read FClass;
    /// <summary>Mit Nachfahren.</summary>
    property DescendantsBox: TCheckBox read FDescendants;
    /// <summary>Herkunft der Regel.</summary>
    property OriginBox: TComboBox read FOrigin;
    /// <summary>Ort.</summary>
    property PlaceEdit: TEdit read FPlace;
    /// <summary>Meldung.</summary>
    property MessageEdit: TEdit read FMessage;
    /// <summary>Regulärer Ausdruck.</summary>
    property RegexBox: TCheckBox read FRegex;
    /// <summary>Art des Vergleichs mit der Meldung.</summary>
    property MatchBox: TComboBox read FMatch;
    /// <summary>Aktion.</summary>
    property ActionBox: TComboBox read FAction;
    /// <summary>Regel eingeschaltet.</summary>
    property EnabledBox: TCheckBox read FEnabled;
    /// <summary>Hinweis oder Fehler.</summary>
    property Note: TAtlasNoteLabel read FNote;
    /// <summary>Knopf „Speichern“.</summary>
    property SaveButton: TButton read FSave;
  end;

implementation

uses
  Atlas.Plugin.Style.Signal;

const
  cWidth = 560;
  cRowHeight = 26;
  cLabelWidth = 80;
  cFieldWidth = 300;
  cHintHeight = 20;
  cGap = 8;
  cNoteHeight = 36;

function TitleOf(ANew: Boolean): string;
begin
  if ANew then
  begin
    Result := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRuleTitleNew);
  end
  else
  begin
    Result := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRuleTitleEdit);
  end;
end;

{ TAtlasExceptionRuleEditDialog }

constructor TAtlasExceptionRuleEditDialog.CreateFor(ADebug: TAtlasDebugLogic; AOwner: TComponent;
  const ARule: TAtlasExceptionRule;
  ANew: Boolean);
var
  mRow: TPanel;
  mButtons: TAtlasButtonRow;
begin
  FDebug := ADebug;
  inherited CreateDialog(AOwner, TitleOf(ANew), cWidth);
  FRule := ARule;
  mRow := AddField(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugMessageRuleClass));
  FClass := AddEdit(mRow, ARule.ExceptionClass);
  FDescendants := AddCheck(mRow, TAtlasExceptionsTextId.DebugRuleDescendants, ARule.Descendants);
  FPlace := AddEdit(AddField(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRulePlace)), ARule.Location);
  mRow := AddRow(cHintHeight);
  AddLabel(mRow, TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRulePlaceHint)).Left :=
    ScaleValue(cLabelWidth);
  CreateMessageRows;
  mRow := AddField(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRuleAction));
  FAction := AddCombo(mRow);
  FEnabled := AddCheck(mRow, TAtlasExceptionsTextId.DebugRuleEnabled, ARule.Enabled);
  FOrigin := AddCombo(AddField(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRuleOrigin)));
  FNote := AddNote(cNoteHeight);
  mButtons := AddButtonRow;
  FSave := mButtons.AddButton(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRulesSave),
    TAtlasButtonKind.Default);
  FSave.ModalResult := mrNone;
  FSave.OnClick := SaveClick;
  mButtons.AddButton(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRulesCancel), TAtlasButtonKind.Cancel);
  FitHeight;
  ActiveControl := FClass;
  InputChange(nil);
end;

procedure TAtlasExceptionRuleEditDialog.CreateMessageRows;
var
  mRow: TPanel;
begin
  mRow := AddField(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRuleMessage));
  FMessage := AddEdit(mRow, FRule.Message);
  FMessage.TextHint := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRuleMessageHint);
  FRegex := AddCheck(mRow, TAtlasExceptionsTextId.DebugMessageRuleRegex, FRule.Regex);
  FRegex.OnClick := InputChange;
  FMatch := AddCombo(AddRow(cRowHeight));
end;

procedure TAtlasExceptionRuleEditDialog.DoShow;
begin
  inherited;
  Fill;
end;

function TAtlasExceptionRuleEditDialog.AddField(const ACaption: string): TPanel;
begin
  Result := AddRow(cRowHeight);
  AddLabel(Result, ACaption).ShowAccelChar := False;
end;

function TAtlasExceptionRuleEditDialog.AddEdit(ARow: TPanel; const AText: string): TEdit;
begin
  Result := TEdit.Create(Self);
  Result.Left := ScaleValue(cLabelWidth);
  Result.Width := ScaleValue(cFieldWidth);
  Result.Parent := ARow;
  Result.Text := AText;
  Result.OnChange := InputChange;
end;

function TAtlasExceptionRuleEditDialog.AddCheck(ARow: TPanel; AText: TAtlasExceptionsTextId;
  AChecked: Boolean): TCheckBox;
begin
  Result := TCheckBox.Create(Self);
  Result.Left := ScaleValue(cLabelWidth + cFieldWidth + cGap);
  Result.Width := ScaleValue(cWidth - cLabelWidth - cFieldWidth - 2 * cGap);
  Result.Caption := TAtlasExceptionsStrings.Text(AText);
  Result.Parent := ARow;
  Result.Checked := AChecked;
end;

function TAtlasExceptionRuleEditDialog.AddCombo(ARow: TPanel): TComboBox;
begin
  Result := TComboBox.Create(Self);
  Result.Style := csDropDownList;
  Result.Left := ScaleValue(cLabelWidth);
  Result.Width := ScaleValue(cFieldWidth);
  Result.Parent := ARow;
end;

procedure TAtlasExceptionRuleEditDialog.Fill;
var
  mAction: TAtlasExceptionAction;
begin
  if FFilled then
  begin
    Exit;
  end;
  FFilled := True;
  // Reihenfolge wie TAtlasMessageMatch bzw. TAtlasExceptionAction.
  FMatch.Items.Add(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRuleMatchContains));
  FMatch.Items.Add(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRuleMatchNot));
  FMatch.ItemIndex := Ord(FRule.MessageMatch);
  FAction.Items.BeginUpdate;
  try
    for mAction := Low(TAtlasExceptionAction) to High(TAtlasExceptionAction) do
    begin
      FAction.Items.Add(ActionText(mAction));
    end;
  finally
    FAction.Items.EndUpdate;
  end;
  FAction.ItemIndex := Ord(FRule.Action);
  // Reihenfolge wie TAtlasExceptionRuleOrigin.
  FOrigin.Items.Add(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRuleOriginMine));
  FOrigin.Items.Add(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRuleOriginTeam));
  FOrigin.ItemIndex := Ord(FRule.Origin);
end;

class function TAtlasExceptionRuleEditDialog.ActionText(AAction: TAtlasExceptionAction): string;
begin
  case AAction of
    TAtlasExceptionAction.Stop:
      Result := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRulesActionStop);
    TAtlasExceptionAction.Log:
      Result := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRulesActionLog);
  else
    Result := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRulesActionContinue);
  end;
end;

procedure TAtlasExceptionRuleEditDialog.InputChange(Sender: TObject);
var
  mError: string;
  mValid: Boolean;
begin
  mError := '';
  mValid := (Trim(FMessage.Text) = '') or FDebug.StopLogic.ExceptionRules.ValidPattern(FMessage.Text,
    FRegex.Checked, mError);
  FSave.Enabled := (Trim(FClass.Text) <> '') and mValid;
  if Trim(FClass.Text) = '' then
  begin
    FNote.ShowNote(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugRuleNoClass), TAtlasSignalKind.Error);
  end
  else if not mValid then
  begin
    FNote.ShowNote(TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugMessageRuleInvalid, [mError]),
      TAtlasSignalKind.Error);
  end
  else
  begin
    FNote.ShowNote(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugMessageRuleHint), TAtlasSignalKind.Info);
  end;
end;

procedure TAtlasExceptionRuleEditDialog.SaveClick(Sender: TObject);
begin
  if FSave.Enabled then
  begin
    ModalResult := mrOk;
  end;
end;

function TAtlasExceptionRuleEditDialog.TryRule(out ARule: TAtlasExceptionRule): Boolean;
var
  mError: string;
begin
  ARule := FRule;
  ARule.ExceptionClass := Trim(FClass.Text);
  ARule.Location := Trim(FPlace.Text);
  ARule.Message := Trim(FMessage.Text);
  ARule.Regex := FRegex.Checked and (ARule.Message <> '');
  ARule.MessageMatch := TAtlasMessageMatch.Matches;
  if FMatch.ItemIndex = Ord(TAtlasMessageMatch.NotMatches) then
  begin
    ARule.MessageMatch := TAtlasMessageMatch.NotMatches;
  end;
  // Die Auswahl hat genau die Aktionen in ihrer Reihenfolge.
  if FAction.ItemIndex >= 0 then
  begin
    ARule.Action := TAtlasExceptionAction(FAction.ItemIndex);
  end;
  ARule.Enabled := FEnabled.Checked;
  ARule.Descendants := FDescendants.Checked;
  if FOrigin.ItemIndex = Ord(TAtlasExceptionRuleOrigin.Project) then
  begin
    ARule.Origin := TAtlasExceptionRuleOrigin.Project;
  end
  else if FOrigin.ItemIndex = Ord(TAtlasExceptionRuleOrigin.Personal) then
  begin
    ARule.Origin := TAtlasExceptionRuleOrigin.Personal;
  end;
  Result := (ARule.ExceptionClass <> '') and
    ((ARule.Message = '') or FDebug.StopLogic.ExceptionRules.ValidPattern(ARule.Message, ARule.Regex, mError));
end;

class function TAtlasExceptionRuleEditDialog.Execute(ADebug: TAtlasDebugLogic; var ARule: TAtlasExceptionRule;
  ANew: Boolean): Boolean;
var
  mDialog: TAtlasExceptionRuleEditDialog;
  mRule: TAtlasExceptionRule;
begin
  mDialog := TAtlasExceptionRuleEditDialog.CreateFor(ADebug, nil, ARule, ANew);
  try
    Result := (mDialog.ShowModal = mrOk) and mDialog.TryRule(mRule);
    if Result then
    begin
      ARule := mRule;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
