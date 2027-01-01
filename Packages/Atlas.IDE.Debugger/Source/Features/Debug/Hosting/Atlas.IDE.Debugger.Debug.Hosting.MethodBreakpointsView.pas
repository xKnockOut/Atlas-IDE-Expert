/// <summary>Dialoge „Haltepunkt auf Methoden“ und „Haltepunktgruppen der Methoden“.</summary>
/// <remarks>
/// Haltepunkte auf Methoden nach Name oder Muster (#855), Fensterteil (nur VCL):
///   Haltepunkt auf Methoden
///   Muster:    [*.Validiere*                                   ] [Suchen]
///              z. B. TKunde.Speichere, TKunde.*, *.Validiere*, Unit.*, IAuftrag.Pruefe
///   [x] Überschreibungen  [x] Überladungen
///   [ ] Mitwachsen: neue Methoden beim Debug-Start ergänzen
///   Bedingung: [                                                        ]
///   [ ] Nicht anhalten, nur protokollieren
///   ┌──────────────────────────────────────────────────────────────────┐
///   │ [x] Kunden.pas:42  TKunde.Validiere                              │
///   │ [x] Kunden.pas:57  TSpezial.Validiere  ·  überschreibt TKunde.…  │
///   │ [ ] Basis.pas      TListe.Validiere  ·  ohne Quelltext (grau)    │
///   └──────────────────────────────────────────────────────────────────┘
///   12 Treffer, 11 gewählt
///                                                  [Setzen (11)] [Abbrechen]
/// Suchen (auch Eingabetaste und Umschalten der beiden Schalter) fragt über ASearch den Server. Treffer ohne
/// Quelltext sind grau und nicht wählbar. Zeilen zeigt der Dialog ab 1 wie der Editor.
///
/// TAtlasMethodGroupsDialog listet die Gruppen des Projekts mit Zahl der Haltepunkte und Aktiven; Ein-/Ausschalten
/// und Entfernen rufen die Aktionen der IDE-Seite und lesen die Liste danach neu.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.MethodBreakpointsView;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.CheckLst,
  Atlas.IDE.Debugger.Debug.Contract.MethodBreakpoints,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  /// <summary>Server fragen; False ohne Server oder bei Fehler (AError).</summary>
  TAtlasMethodSearch = reference to function(const AQuery: TAtlasMethodQuery; out AAnswer: TAtlasMethodAnswer;
    out AError: string): Boolean;

  /// <summary>Texte des Dialogs zu Treffern.</summary>
  TAtlasMethodBreakpointTexts = record
    /// <summary>Zeile der Liste: „Kunden.pas:42  TKunde.Validiere  ·  überschreibt TBasis.Validiere“.</summary>
    class function HitText(const AHit: TAtlasMethodHit): string; static;
    /// <summary>Fußzeile: Zahl der Treffer und der gewählten.</summary>
    class function FooterText(const AAnswer: TAtlasMethodAnswer; ASelected: Integer): string; static;
  end;

  TAtlasMethodBreakpointsDialog = class(TAtlasDialog)
  private
    FDebug: TAtlasDebugLogic;
    FSearch: TAtlasMethodSearch;
    /// <summary>Vorgabe; Muster und Schalter ab der ersten Suche aus der letzten, zu der FFound gehört. Der Text im
    /// Feld kann schon ein anderer sein.</summary>
    FInitial: TAtlasMethodGroup;
    FPattern: TEdit;
    FOverrides: TCheckBox;
    FOverloads: TCheckBox;
    FGrow: TCheckBox;
    FCondition: TEdit;
    FLogOnly: TCheckBox;
    FList: TCheckListBox;
    FNote: TAtlasNoteLabel;
    FSet: TButton;
    /// <summary>Ergebnis der letzten Suche.</summary>
    FFound: record
      /// <summary>Die Treffer.</summary>
      Answer: TAtlasMethodAnswer;
      /// <summary>Wurde schon gesucht?</summary>
      Searched: Boolean;
    end;
    FChosen: Boolean;
    /// <summary>Haken in AParent an ALeft (logische Pixel, 96 dpi).</summary>
    function AddCheck(AParent: TWinControl; const ACaption: string; ALeft: Integer; AChecked: Boolean): TCheckBox;
    /// <summary>Neues Eingabefeld mit Beschriftung ACaption in einer Zeile der Höhe AHeight96 (bei 96 dpi).</summary>
    function AddLabeledEdit(const ACaption: string; AHeight96: Integer): TEdit;
    /// <summary>Legt Muster und „Suchen“ an.</summary>
    procedure CreatePatternRows;
    /// <summary>Legt die Optionen an.</summary>
    procedure CreateOptionRows;
    /// <summary>Legt die Liste der Treffer an.</summary>
    procedure CreateList;
    /// <summary>Legt die Knöpfe an.</summary>
    procedure CreateButtons;
    /// <summary>Knopf „Setzen“ und Fußzeile zur letzten gelungenen Suche; nicht nach einem Fehler, sonst überschreibt
    /// „nichts gefunden“ den Grund.</summary>
    procedure UpdateFooter;
    /// <summary>Sucht nach dem Muster.</summary>
    procedure FindClick(Sender: TObject);
    /// <summary>Option geändert: sucht erneut, wenn schon gesucht wurde.</summary>
    procedure SwitchClick(Sender: TObject);
    /// <summary>Häkchen geändert: Fußzeile anpassen.</summary>
    procedure ListClickCheck(Sender: TObject);
    /// <summary>Setzt die Haltepunkte, wenn Methoden gewählt sind.</summary>
    procedure SetClick(Sender: TObject);
  protected
    procedure DoShow; override;
  public
    /// <summary>AGroup gibt Muster und Schalter vor (beim ersten Aufruf das Wort am Cursor).</summary>
    constructor CreateDialog(ADebug: TAtlasDebugLogic; AOwner: TComponent; const AGroup: TAtlasMethodGroup;
      const ASearch: TAtlasMethodSearch);
    /// <summary>Server fragen und die Liste neu füllen; braucht ein Fenster.</summary>
    procedure RunSearch;
    /// <summary>Muster und Schalter der letzten Suche, Bedingung und alle gesehenen Treffer als Gruppe.</summary>
    function Group: TAtlasMethodGroup;
    /// <summary>Angehakte Treffer mit Quelltext.</summary>
    function Selected: TAtlasMethodHits;
    /// <summary>Zeigt den Dialog modal; True mit „Setzen“. AGroup kommt mit dem Stand des Dialogs zurück.
    /// </summary>
    class function Execute(ADebug: TAtlasDebugLogic; var AGroup: TAtlasMethodGroup; const ASearch: TAtlasMethodSearch;
      out ASelected: TAtlasMethodHits): Boolean; static;
    /// <summary>Muster.</summary>
    property PatternEdit: TEdit read FPattern;
    /// <summary>Überschreibungen einbeziehen.</summary>
    property OverridesBox: TCheckBox read FOverrides;
    /// <summary>Überladungen einbeziehen.</summary>
    property OverloadsBox: TCheckBox read FOverloads;
    /// <summary>Mitwachsen.</summary>
    property GrowBox: TCheckBox read FGrow;
    /// <summary>Bedingung.</summary>
    property ConditionEdit: TEdit read FCondition;
    /// <summary>Nur protokollieren.</summary>
    property LogOnlyBox: TCheckBox read FLogOnly;
    /// <summary>Liste der Treffer.</summary>
    property HitList: TCheckListBox read FList;
    /// <summary>Hinweis.</summary>
    property Note: TAtlasNoteLabel read FNote;
    /// <summary>Knopf „Setzen“.</summary>
    property SetButton: TButton read FSet;
  end;

  /// <summary>Stand einer Gruppe in der IDE für die Liste.</summary>
  TAtlasMethodGroupState = record
    Group: TAtlasMethodGroup;
    Breakpoints: Integer;
    Enabled: Integer;
  end;

  TAtlasMethodGroupStates = TArray<TAtlasMethodGroupState>;
  TAtlasMethodGroupStatesFunc = reference to function: TAtlasMethodGroupStates;
  TAtlasMethodGroupAction = reference to procedure(const AGroup: TAtlasMethodGroup);

  TAtlasMethodGroupsDialog = class(TAtlasDialog)
  private
    FStates: TAtlasMethodGroupStatesFunc;
    FToggle: TAtlasMethodGroupAction;
    FRemove: TAtlasMethodGroupAction;
    FItems: TAtlasMethodGroupStates;
    FList: TListBox;
    FToggleButton: TButton;
    FRemoveButton: TButton;
    /// <summary>Legt die Liste der Gruppen an.</summary>
    procedure CreateList;
    /// <summary>Legt die Knöpfe an.</summary>
    procedure CreateButtons;
    /// <summary>Führt AAction für die gewählte Gruppe aus und füllt neu.</summary>
    procedure Act(const AAction: TAtlasMethodGroupAction);
    /// <summary>Schaltet die gewählte Gruppe ein oder aus.</summary>
    procedure ToggleClick(Sender: TObject);
    /// <summary>Entfernt die gewählte Gruppe.</summary>
    procedure RemoveClick(Sender: TObject);
  protected
    procedure DoShow; override;
  public
    /// <summary>Legt den Dialog an; AStates liefert die Gruppen, AToggle und ARemove führen die Knöpfe aus.</summary>
    constructor CreateDialog(AOwner: TComponent; const AStates: TAtlasMethodGroupStatesFunc;
      const AToggle, ARemove: TAtlasMethodGroupAction);
    /// <summary>Liste neu füllen (nach jeder Aktion); braucht ein Fenster.</summary>
    procedure Refill;
    /// <summary>Zeile der Gruppe AState mit Zahl der Haltepunkte und der eingeschalteten.</summary>
    class function StateText(const AState: TAtlasMethodGroupState): string; static;
    /// <summary>Zeigt den Dialog modal.</summary>
    class procedure Execute(const AStates: TAtlasMethodGroupStatesFunc;
      const AToggle, ARemove: TAtlasMethodGroupAction); static;
    /// <summary>Liste der Gruppen.</summary>
    property GroupList: TListBox read FList;
    /// <summary>Knopf „Ein/Aus“.</summary>
    property ToggleButton: TButton read FToggleButton;
    /// <summary>Knopf „Entfernen“.</summary>
    property RemoveButton: TButton read FRemoveButton;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Debugger.Debug.Hosting.MethodBreakpointsTexts;

const
  cDialogWidth = 640;
  cGroupsWidth = 520;
  cRowHeight = 26;
  cHintHeight = 18;
  cLabelWidth = 80;
  cListHeight = 240;
  cNoteHeight = 22;
  cCheckWidth = 180;

{ TAtlasMethodBreakpointsDialog }

constructor TAtlasMethodBreakpointsDialog.CreateDialog(ADebug: TAtlasDebugLogic; AOwner: TComponent;
  const AGroup: TAtlasMethodGroup;
  const ASearch: TAtlasMethodSearch);
begin
  FDebug := ADebug;
  inherited CreateDialog(AOwner,
    TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodBreakpointsTitle), cDialogWidth);
  FSearch := ASearch;
  FInitial := AGroup;
  CreatePatternRows;
  CreateOptionRows;
  CreateList;
  FNote := AddNote(cNoteHeight);
  CreateButtons;
  FitHeight;
  // Größer ziehen: Die Liste nimmt die Höhe auf.
  AllowResize(FList);
  ActiveControl := FPattern;
  UpdateFooter;
end;

procedure TAtlasMethodBreakpointsDialog.DoShow;
begin
  inherited;
  // Die Liste braucht ein Fenster: erst hier suchen und füllen.
  if (Trim(FPattern.Text) <> '') and not FFound.Searched then
  begin
    RunSearch;
  end;
end;

function TAtlasMethodBreakpointsDialog.AddCheck(AParent: TWinControl; const ACaption: string; ALeft: Integer;
  AChecked: Boolean): TCheckBox;
begin
  Result := TCheckBox.Create(Self);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Left := ScaleValue(ALeft);
  Result.Top := ScaleValue(cRowLabelTop);
  Result.Width := ScaleValue(cCheckWidth);
  Result.Checked := AChecked;
end;

function TAtlasMethodBreakpointsDialog.AddLabeledEdit(const ACaption: string; AHeight96: Integer): TEdit;
var
  mRow: TPanel;
begin
  mRow := AddRow(AHeight96);
  AddLabel(mRow, ACaption).ShowAccelChar := False;
  Result := TEdit.Create(Self);
  Result.Parent := mRow;
  Result.Left := ScaleValue(cLabelWidth);
  Result.Top := 0;
  FitRight(Result);
end;

procedure TAtlasMethodBreakpointsDialog.CreatePatternRows;
var
  mFind: TButton;
  mRow: TPanel;
  mHint: TLabel;
begin
  FPattern := AddLabeledEdit(TAtlasMethodBreakpointsStrings.Text(
    TAtlasMethodBreakpointsTextId.MethodBreakpointsPattern), cRowHeight);
  FPattern.Text := FInitial.Pattern;
  // „Suchen“ rechts in derselben Zeile; Vorgabeknopf, damit die Eingabetaste sucht statt zu setzen.
  mFind := TButton.Create(Self);
  mFind.Parent := FPattern.Parent;
  mFind.Caption := TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodBreakpointsSearch);
  mFind.Default := True;
  mFind.Width := Max(ScaleValue(TAtlasButtonRow.cButtonMinWidth),
    Canvas.TextWidth(mFind.Caption) + ScaleValue(TAtlasButtonRow.cButtonPadding));
  mFind.Top := 0;
  mFind.Height := FPattern.Height;
  mFind.Left := FPattern.Parent.ClientWidth - mFind.Width;
  mFind.Anchors := [akTop, akRight];
  mFind.OnClick := FindClick;
  FPattern.Width := mFind.Left - FPattern.Left - ScaleValue(cRowGap);
  mRow := AddRow(cHintHeight);
  mHint := AddLabel(mRow,
    TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodBreakpointsPatternHint));
  mHint.ShowAccelChar := False;
  mHint.Left := ScaleValue(cLabelWidth);
  mHint.Top := 0;
  mHint.Enabled := False;
end;

procedure TAtlasMethodBreakpointsDialog.CreateOptionRows;
var
  mRow: TPanel;
begin
  mRow := AddRow(cRowHeight);
  FOverrides := AddCheck(mRow,
    TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodBreakpointsOverrides), 0,
    FInitial.Overrides);
  FOverrides.OnClick := SwitchClick;
  FOverloads := AddCheck(mRow,
    TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodBreakpointsOverloads),
    cCheckWidth, FInitial.Overloads);
  FOverloads.OnClick := SwitchClick;
  mRow := AddRow(cRowHeight);
  FGrow := AddCheck(mRow, TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodBreakpointsGrow), 0,
    FInitial.Grow);
  FitRight(FGrow);
  FCondition := AddLabeledEdit(TAtlasMethodBreakpointsStrings.Text(
    TAtlasMethodBreakpointsTextId.MethodBreakpointsCondition), cRowHeight);
  FCondition.Text := FInitial.Condition;
  mRow := AddRow(cRowHeight);
  FLogOnly := AddCheck(mRow,
    TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodBreakpointsLogOnly), 0,
    FInitial.LogOnly);
  FitRight(FLogOnly);
end;

procedure TAtlasMethodBreakpointsDialog.CreateList;
begin
  FList := TCheckListBox.Create(Self);
  // Lage vor Align und Parent wie bei AddRow.
  FList.Top := NextTop;
  FList.Height := ScaleValue(cListHeight);
  FList.AlignWithMargins := True;
  FList.Margins.SetBounds(ScaleValue(cRowGap), ScaleValue(cRowGap div 2), ScaleValue(cRowGap), 0);
  FList.Align := alTop;
  FList.Parent := Self;
  FList.OnClickCheck := ListClickCheck;
end;

procedure TAtlasMethodBreakpointsDialog.CreateButtons;
var
  mButtons: TAtlasButtonRow;
begin
  mButtons := AddButtonRow;
  FSet := mButtons.AddButton(TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodBreakpointsSet,
    [0]));
  FSet.OnClick := SetClick;
  mButtons.AddButton(TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodBreakpointsCancel),
    TAtlasButtonKind.Cancel);
end;

{ TAtlasMethodBreakpointTexts }

class function TAtlasMethodBreakpointTexts.HitText(const AHit: TAtlasMethodHit): string;
var
  mFile, mExtra: string;
begin
  mFile := ExtractFileName(AHit.FileName.Replace('/', PathDelim));
  if AHit.HasSource then
  begin
    Result := TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodBreakpointsHitLine, [mFile,
      AHit.Line + 1,
      AHit.DisplayName]);
  end
  else
  begin
    Result := mFile + '  ' + AHit.DisplayName;
  end;
  case AHit.Reason of
    TAtlasMethodHitReason.Override_:
      mExtra := TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodBreakpointsOverride, [AHit.Via]);
    TAtlasMethodHitReason.Implementation_:
      mExtra := TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodBreakpointsImplements,
        [AHit.Via]);
  else
    // Passt selbst: kein Zusatz.
    mExtra := '';
  end;
  if not AHit.HasSource then
  begin
    if mExtra <> '' then
    begin
      mExtra := mExtra + ', ';
    end;
    mExtra := mExtra + TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodBreakpointsNoSource);
  end;
  if mExtra <> '' then
  begin
    Result := Result + '  ·  ' + mExtra;
  end;
end;

class function TAtlasMethodBreakpointTexts.FooterText(const AAnswer: TAtlasMethodAnswer;
  ASelected: Integer): string;
begin
  if AAnswer.Truncated then
  begin
    Result := TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodBreakpointsTruncated,
      [Length(AAnswer.Hits),
      ASelected]);
  end
  else
  begin
    Result := TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodBreakpointsFooter,
      [Length(AAnswer.Hits), ASelected]);
  end;
end;

/// <summary>Zeigt die Zahl ASelected der gewählten Methoden im Knopf AButton („Setzen“) und gibt ihn frei.</summary>
procedure ShowSelected(AButton: TButton; ASelected: Integer);
begin
  AButton.Caption := TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodBreakpointsSet,
    [ASelected]);
  AButton.Enabled := ASelected > 0;
end;

{ TAtlasMethodBreakpointsDialog }

procedure TAtlasMethodBreakpointsDialog.UpdateFooter;
var
  mCount: Integer;
begin
  mCount := Length(Selected);
  ShowSelected(FSet, mCount);
  if not FFound.Searched then
  begin
    FNote.ShowNote('', TAtlasSignalKind.Info);
  end
  else if FFound.Answer.Hits = nil then
  begin
    FNote.ShowNote(TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodBreakpointsNone),
      TAtlasSignalKind.Warn);
  end
  else
  begin
    FNote.ShowNote(TAtlasMethodBreakpointTexts.FooterText(FFound.Answer, mCount), TAtlasSignalKind.Info);
  end;
end;

procedure TAtlasMethodBreakpointsDialog.FindClick(Sender: TObject);
begin
  RunSearch;
end;

procedure TAtlasMethodBreakpointsDialog.SwitchClick(Sender: TObject);
begin
  if FFound.Searched and (Trim(FPattern.Text) <> '') then
  begin
    RunSearch;
  end;
end;

procedure TAtlasMethodBreakpointsDialog.ListClickCheck(Sender: TObject);
begin
  UpdateFooter;
end;

procedure TAtlasMethodBreakpointsDialog.SetClick(Sender: TObject);
begin
  FChosen := Selected <> nil;
  if FChosen then
  begin
    ModalResult := mrOk;
  end;
end;

procedure TAtlasMethodBreakpointsDialog.RunSearch;
var
  mQuery: TAtlasMethodQuery;
  mAnswer: TAtlasMethodAnswer;
  mError: string;
  mIndex: Integer;
begin
  FFound.Searched := True;
  FFound.Answer := Default(TAtlasMethodAnswer);
  FList.Items.Clear;
  ShowSelected(FSet, 0);
  mQuery := TAtlasMethodQuery.Create(Trim(FPattern.Text), FOverrides.Checked, FOverloads.Checked);
  FInitial := FDebug.BreakpointLogic.MethodBreakpoints.SearchedGroup(FInitial, mQuery);
  if not Assigned(FSearch) or not FSearch(mQuery, mAnswer, mError) then
  begin
    FNote.ShowNote(TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodBreakpointsNoServer,
      [mError]),
      TAtlasSignalKind.Error);
    Exit;
  end;
  if mAnswer.Error <> '' then
  begin
    FNote.ShowNote(mAnswer.Error, TAtlasSignalKind.Error);
    Exit;
  end;
  FFound.Answer := mAnswer;
  FList.Items.BeginUpdate;
  try
    for mIndex := 0 to High(FFound.Answer.Hits) do
    begin
      FList.Items.Add(TAtlasMethodBreakpointTexts.HitText(FFound.Answer.Hits[mIndex]));
      FList.Checked[mIndex] := FFound.Answer.Hits[mIndex].HasSource;
      FList.ItemEnabled[mIndex] := FFound.Answer.Hits[mIndex].HasSource;
    end;
  finally
    FList.Items.EndUpdate;
  end;
  UpdateFooter;
end;

function TAtlasMethodBreakpointsDialog.Group: TAtlasMethodGroup;
begin
  // Muster und Schalter der Suche, zu der die Treffer gehören, nicht die jetzigen Eingaben.
  Result := FInitial;
  Result.Grow := FGrow.Checked;
  Result.Condition := Trim(FCondition.Text);
  Result.LogOnly := FLogOnly.Checked;
  // Auch abgewählte Treffer gelten als gesehen: „Mitwachsen“ bringt sie nicht wieder.
  FDebug.BreakpointLogic.MethodBreakpoints.Learn(Result, FFound.Answer.Hits);
end;

function TAtlasMethodBreakpointsDialog.Selected: TAtlasMethodHits;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(FFound.Answer.Hits) do
  begin
    if FFound.Answer.Hits[mIndex].HasSource and (mIndex < FList.Items.Count) and FList.Checked[mIndex] then
    begin
      Result := Result + [FFound.Answer.Hits[mIndex]];
    end;
  end;
end;

class function TAtlasMethodBreakpointsDialog.Execute(ADebug: TAtlasDebugLogic; var AGroup: TAtlasMethodGroup;
  const ASearch: TAtlasMethodSearch; out ASelected: TAtlasMethodHits): Boolean;
var
  mDialog: TAtlasMethodBreakpointsDialog;
begin
  ASelected := nil;
  mDialog := TAtlasMethodBreakpointsDialog.CreateDialog(ADebug, nil, AGroup, ASearch);
  try
    Result := (mDialog.ShowModal = mrOk) and mDialog.FChosen;
    if Result then
    begin
      AGroup := mDialog.Group;
      ASelected := mDialog.Selected;
    end;
  finally
    mDialog.Free;
  end;
end;

{ TAtlasMethodGroupsDialog }

constructor TAtlasMethodGroupsDialog.CreateDialog(AOwner: TComponent; const AStates: TAtlasMethodGroupStatesFunc;
  const AToggle, ARemove: TAtlasMethodGroupAction);
begin
  inherited CreateDialog(AOwner, TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodGroupsTitle),
    cGroupsWidth);
  FStates := AStates;
  FToggle := AToggle;
  FRemove := ARemove;
  CreateList;
  CreateButtons;
  FitHeight;
  AllowResize(FList);
  ActiveControl := FList;
end;

procedure TAtlasMethodGroupsDialog.DoShow;
begin
  inherited;
  Refill;
end;

procedure TAtlasMethodGroupsDialog.CreateList;
begin
  FList := AddList(cListHeight, cRowGap);
end;

procedure TAtlasMethodGroupsDialog.CreateButtons;
var
  mButtons: TAtlasButtonRow;
begin
  mButtons := AddButtonRow;
  FToggleButton := mButtons.AddButton(TAtlasMethodBreakpointsStrings.Text(
    TAtlasMethodBreakpointsTextId.MethodGroupsToggle));
  FToggleButton.OnClick := ToggleClick;
  FRemoveButton := mButtons.AddButton(TAtlasMethodBreakpointsStrings.Text(
    TAtlasMethodBreakpointsTextId.MethodGroupsRemove));
  FRemoveButton.OnClick := RemoveClick;
  mButtons.AddButton(TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodGroupsClose),
    TAtlasButtonKind.Cancel);
end;

procedure TAtlasMethodGroupsDialog.Act(const AAction: TAtlasMethodGroupAction);
var
  mIndex: Integer;
begin
  mIndex := FList.ItemIndex;
  if not Assigned(AAction) or (mIndex < 0) or (mIndex > High(FItems)) then
  begin
    Exit;
  end;
  AAction(FItems[mIndex].Group);
  Refill;
end;

procedure TAtlasMethodGroupsDialog.ToggleClick(Sender: TObject);
begin
  Act(FToggle);
end;

procedure TAtlasMethodGroupsDialog.RemoveClick(Sender: TObject);
begin
  Act(FRemove);
end;

procedure TAtlasMethodGroupsDialog.Refill;
var
  mState: TAtlasMethodGroupState;
  mIndex: Integer;
begin
  mIndex := Max(FList.ItemIndex, 0);
  FItems := nil;
  if Assigned(FStates) then
  begin
    FItems := FStates();
  end;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mState in FItems do
    begin
      FList.Items.Add(StateText(mState));
    end;
    if FItems = nil then
    begin
      FList.Items.Add(TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodGroupsEmpty));
    end;
  finally
    FList.Items.EndUpdate;
  end;
  FToggleButton.Enabled := FItems <> nil;
  FRemoveButton.Enabled := FItems <> nil;
  if FItems <> nil then
  begin
    FList.ItemIndex := Min(mIndex, High(FItems));
  end;
end;

class function TAtlasMethodGroupsDialog.StateText(const AState: TAtlasMethodGroupState): string;
begin
  Result := TAtlasMethodBreakpointsStrings.Fmt(TAtlasMethodBreakpointsTextId.MethodGroupsItem, [AState.Group.Pattern,
    AState.Breakpoints,
    AState.Enabled]);
  if AState.Group.Grow then
  begin
    Result := Result + TAtlasMethodBreakpointsStrings.Text(TAtlasMethodBreakpointsTextId.MethodGroupsGrowing);
  end;
end;

class procedure TAtlasMethodGroupsDialog.Execute(const AStates: TAtlasMethodGroupStatesFunc;
  const AToggle, ARemove: TAtlasMethodGroupAction);
var
  mDialog: TAtlasMethodGroupsDialog;
begin
  mDialog := TAtlasMethodGroupsDialog.CreateDialog(nil, AStates, AToggle, ARemove);
  try
    mDialog.ShowModal;
  finally
    mDialog.Free;
  end;
end;

end.
