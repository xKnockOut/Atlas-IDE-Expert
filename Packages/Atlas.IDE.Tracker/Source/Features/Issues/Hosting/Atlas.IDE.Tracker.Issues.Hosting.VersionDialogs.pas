/// <summary>Dialog „Offene Issues verschieben“ und seine Umsetzung von IAtlasTrackerVersionDialogs, reine
/// VCL.</summary>
/// <remarks>
/// Dialog „Offene Issues verschieben“, reine VCL:
///   12 Issues von v2.2.0 sind noch offen. Wählen Sie, welche verschoben werden.
///   Verschieben nach: [v2.2.1 · 15.01.2027          v]
///   [x] ATL-640  Setup: Pfade relativ zur Projektdatei
///   [ ] ATL-766  Kommentar-Editor verliert den Entwurf
///   [Alle] [Keine] 11 von 12 gewählt
///   Befehl: add {Fix versions} v2.2.1 remove …          (nur mit Vorschau)
///   Andere Versionen eines Issues bleiben.              (nur mit Vorschau)
///   [11 Issues verschieben] [Abbrechen]
/// Zu Beginn ist alles angehakt. Enter und Esc lösen „Abbrechen“ aus, weil der
/// Schritt viele Issues ändert; ohne Haken ist der andere Knopf gesperrt. Beim
/// Größerziehen wächst die Liste. Haken und Ziel hält der Dialog selbst, die
/// Steuerelemente zeigen sie nur: Die Antwort braucht kein Fenster.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.VersionDialogs;

interface

uses
  System.Classes,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView;

type
  /// <summary>Dialog „Offene Issues verschieben“: Ziel und Issues wählen.</summary>
  TAtlasTrackerVersionMoveDialog = class(TAtlasDialog)
  public const
    /// <summary>Gebaute und kleinste Breite in logischen Pixeln.</summary>
    cDialogWidth = 560;
    /// <summary>Gebaute Höhe der Liste, elf Zeilen.</summary>
    cListHeight = 222;
  private
    FAsk: TAtlasTrackerVersionMoveAsk;
    /// <summary>Haken je Zeile.</summary>
    FChecked: TArray<Boolean>;
    /// <summary>Gewähltes Ziel, Platz in FAsk.Targets.</summary>
    FPlace: Integer;
    /// <summary>Haken setzt gerade der Dialog, nicht der Benutzer.</summary>
    FFilling: Boolean;
    FIntro: TAtlasWrapLabel;
    FTarget: TComboBox;
    FList: TAtlasListView;
    FAll: TButton;
    FNone: TButton;
    FSelected: TLabel;
    FCommand: TAtlasWrapLabel;
    FMove: TButton;
    FCancel: TButton;
    /// <summary>Umbrechende Zeile AText mit dem Abstand ATopGap96 nach oben anfügen.</summary>
    function AddText(const AText: string; ATopGap96: Integer): TAtlasWrapLabel;
    /// <summary>Zeile „Verschieben nach:“ mit der Auswahl.</summary>
    procedure BuildTarget;
    /// <summary>Liste der Issues mit Haken.</summary>
    procedure BuildList;
    /// <summary>„Alle“, „Keine“ und der Zähler.</summary>
    procedure BuildSelection;
    /// <summary>Befehlsvorschau und Satz zu anderen Versionen; nichts ohne Befehle.</summary>
    procedure BuildPreview;
    /// <summary>Knopfleiste; Vorgabe ist „Abbrechen“.</summary>
    procedure BuildButtons;
    /// <summary>Ziele und Zeilen eintragen; braucht das Fenster.</summary>
    procedure Fill;
    /// <summary>Alle Haken auf AChecked setzen.</summary>
    procedure CheckAll(AChecked: Boolean);
    /// <summary>Zähler und Knopf nach den Haken stellen.</summary>
    procedure ShowSelection;
    /// <summary>Befehl des gewählten Ziels zeigen.</summary>
    procedure ShowCommand;
    /// <summary>Anderes Ziel gewählt.</summary>
    procedure TargetChange(Sender: TObject);
    /// <summary>Haken von AItem geändert.</summary>
    procedure ListItemChecked(Sender: TObject; AItem: TListItem);
    /// <summary>„Alle“ bzw. „Keine“ geklickt.</summary>
    procedure SelectionClick(Sender: TObject);
  protected
    /// <inheritdoc/>
    procedure DoShow; override;
  public
    /// <summary>Dialog zu den Issues und Zielen aus AAsk.</summary>
    constructor CreateDialog(AOwner: TComponent; const AAsk: TAtlasTrackerVersionMoveAsk);
    /// <summary>Gewähltes Ziel und angehakte Zeilen.</summary>
    function Answer: TAtlasTrackerVersionMoveAnswer;
    /// <summary>Modal fragen; False bei Abbruch, ohne Haken und wenn es nichts zu wählen gibt.</summary>
    class function Execute(const AAsk: TAtlasTrackerVersionMoveAsk;
      out AAnswer: TAtlasTrackerVersionMoveAnswer): Boolean; static;
    /// <summary>Einleitung.</summary>
    property Intro: TAtlasWrapLabel read FIntro;
    /// <summary>Auswahl des Ziels.</summary>
    property Target: TComboBox read FTarget;
    /// <summary>Liste der Issues.</summary>
    property List: TAtlasListView read FList;
    /// <summary>Schalter Alle.</summary>
    property AllButton: TButton read FAll;
    /// <summary>Schalter Keine.</summary>
    property NoneButton: TButton read FNone;
    /// <summary>Zähler „11 von 12 gewählt“.</summary>
    property Selected: TLabel read FSelected;
    /// <summary>Befehlsvorschau; nil ohne.</summary>
    property Command: TAtlasWrapLabel read FCommand;
    /// <summary>Schalter, der verschiebt.</summary>
    property MoveButton: TButton read FMove;
    /// <summary>Schalter Abbrechen.</summary>
    property CancelButton: TButton read FCancel;
  end;

  /// <summary>Dialoge der Versionen für den Ablauf.</summary>
  TAtlasTrackerVersionDialogs = class(TInterfacedObject, IAtlasTrackerVersionDialogs)
  public
    /// <inheritdoc/>
    function AskMove(const AAsk: TAtlasTrackerVersionMoveAsk; out AAnswer: TAtlasTrackerVersionMoveAnswer): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.UITypes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  /// <summary>Höhe der Zeile mit der Auswahlliste.</summary>
  cTargetHeight = 24;
  /// <summary>Kleinste Breite der einzigen Spalte.</summary>
  cColumnMinWidth = 300;
  /// <summary>Der Zähler steht auf halber Höhe der Knöpfe neben ihm.</summary>
  cSelectedTop = 5;

/// <summary>„v2.2.1 · 15.01.2027“ bzw. „… · ohne Datum“.</summary>
function TargetText(const AVersion: TAtlasTrackerVersion): string;
begin
  if AVersion.ReleaseDate > 0 then
  begin
    // Der Tag gilt überall gleich: keine Umrechnung in die Ortszeit.
    Result := AVersion.Name + ' · ' + FormatDateTime(TAtlasVersionStrings.Text(TAtlasVersionTextId.DayLong),
      AVersion.ReleaseDate, TFormatSettings.Invariant);
  end
  else
  begin
    Result := AVersion.Name + ' · ' + TAtlasVersionStrings.Text(TAtlasVersionTextId.NoDate);
  end;
end;

/// <summary>Einleitung: wie viele offen sind und ob die Liste alle zeigt.</summary>
function IntroText(const AAsk: TAtlasTrackerVersionMoveAsk): string;
var
  mListed: Integer;
begin
  mListed := Length(AAsk.Lines);
  if AAsk.More = TAtlasTrackerVersionCounts.cUnknown then
  begin
    Result := TAtlasVersionStrings.Fmt(TAtlasVersionTextId.MoveIntroCapped, [mListed, AAsk.Source]);
  end
  else if AAsk.More > 0 then
  begin
    Result := TAtlasVersionStrings.Fmt(TAtlasVersionTextId.MoveIntro, [mListed + AAsk.More, AAsk.Source]) + ' ' +
      TAtlasVersionStrings.Fmt(TAtlasVersionTextId.MoveIntroMore, [mListed, mListed + AAsk.More]);
  end
  else if mListed = 1 then
  begin
    Result := TAtlasVersionStrings.Fmt(TAtlasVersionTextId.MoveIntroOne, [AAsk.Source]);
  end
  else
  begin
    Result := TAtlasVersionStrings.Fmt(TAtlasVersionTextId.MoveIntro, [mListed, AAsk.Source]);
  end;
end;

/// <summary>Text des Knopfs für ACount Issues.</summary>
function MoveText(ACount: Integer): string;
begin
  if ACount = 1 then
  begin
    Result := TAtlasVersionStrings.Text(TAtlasVersionTextId.MoveAcceptOne);
  end
  else
  begin
    Result := TAtlasVersionStrings.Fmt(TAtlasVersionTextId.MoveAccept, [ACount]);
  end;
end;

{ TAtlasTrackerVersionMoveDialog }

constructor TAtlasTrackerVersionMoveDialog.CreateDialog(AOwner: TComponent; const AAsk: TAtlasTrackerVersionMoveAsk);
var
  mIndex: Integer;
begin
  inherited CreateDialog(AOwner, TAtlasVersionStrings.Fmt(TAtlasVersionTextId.MoveTitle, [AAsk.Source]),
    cDialogWidth);
  FAsk := AAsk;
  SetLength(FChecked, Length(AAsk.Lines));
  for mIndex := 0 to High(FChecked) do
  begin
    FChecked[mIndex] := True;
  end;
  FIntro := AddText(IntroText(AAsk), cRowGap);
  BuildTarget;
  BuildList;
  BuildSelection;
  BuildPreview;
  BuildButtons;
  ShowSelection;
  FitHeight;
  // Größer ziehen: Die Liste nimmt die Höhe auf.
  AllowResize(FList);
  ActiveControl := FTarget;
end;

function TAtlasTrackerVersionMoveDialog.AddText(const AText: string; ATopGap96: Integer): TAtlasWrapLabel;
begin
  Result := TAtlasWrapLabel.Create(Self);
  // Lage vor Align und Parent wie bei AddRow.
  Result.Top := NextTop;
  Result.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(Result, cRowGap, ATopGap96, cRowGap, 0);
  Result.Align := alTop;
  Result.Parent := Self;
  Result.Caption := AText;
end;

procedure TAtlasTrackerVersionMoveDialog.BuildTarget;
var
  mRow: TPanel;
  mLabel: TLabel;
begin
  mRow := AddRow(cTargetHeight);
  mLabel := AddLabel(mRow, TAtlasVersionStrings.Text(TAtlasVersionTextId.MoveTo));
  mLabel.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(mLabel, 0, cRowLabelTop, cRowGap, 0);
  mLabel.Align := alLeft;
  FTarget := TComboBox.Create(Self);
  FTarget.Parent := mRow;
  FTarget.Align := alClient;
  FTarget.Style := csDropDownList;
  FTarget.OnChange := TargetChange;
  mLabel.FocusControl := FTarget;
end;

procedure TAtlasTrackerVersionMoveDialog.BuildList;
begin
  FList := TAtlasListView.Create(Self);
  FList.Top := NextTop;
  FList.Height := ScaleValue(cListHeight);
  FList.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FList, cRowGap, cRowGap, cRowGap, 0);
  FList.Align := alTop;
  FList.Parent := Self;
  FList.ShowColumnHeaders := False;
  FList.Checkboxes := True;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.AddColumn('', cColumnMinWidth);
  FList.FillColumn(0, cColumnMinWidth);
  FList.OnItemChecked := ListItemChecked;
end;

procedure TAtlasTrackerVersionMoveDialog.BuildSelection;
var
  mRow: TAtlasButtonRow;
begin
  mRow := AddButtonRow;
  TAtlasControlScaling.SetMargins(mRow, cRowGap, cRowGap, cRowGap, 0);
  FAll := mRow.AddButton(TAtlasVersionStrings.Text(TAtlasVersionTextId.MoveAll));
  FAll.OnClick := SelectionClick;
  FNone := mRow.AddButton(TAtlasVersionStrings.Text(TAtlasVersionTextId.MoveNone));
  FNone.OnClick := SelectionClick;
  FSelected := TLabel.Create(Self);
  FSelected.Parent := mRow;
  FSelected.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FSelected, 0, cSelectedTop, 0, 0);
end;

procedure TAtlasTrackerVersionMoveDialog.BuildPreview;
begin
  if FAsk.Commands = nil then
  begin
    Exit;
  end;
  FCommand := AddText('', cRowGap div 2);
  TAtlasUiTheme.UseFontColor(FCommand, clGrayText);
  ShowCommand;
  TAtlasUiTheme.UseFontColor(AddText(TAtlasVersionStrings.Text(TAtlasVersionTextId.MoveKeeps), cRowGap),
    clGrayText);
end;

procedure TAtlasTrackerVersionMoveDialog.BuildButtons;
var
  mRow: TAtlasButtonRow;
begin
  mRow := AddButtonRow;
  FMove := mRow.AddButton(MoveText(Length(FChecked)));
  // Die Zahl ändert sich, der Knopf nicht: Er fasst Einzahl und Mehrzahl.
  FMove.Width := Max(FMove.Width, mRow.ButtonWidth(MoveText(1)));
  FMove.ModalResult := mrOk;
  FCancel := mRow.AddButton(TAtlasVersionStrings.Text(TAtlasVersionTextId.Cancel), TAtlasButtonKind.Cancel);
  FCancel.Default := True;
end;

procedure TAtlasTrackerVersionMoveDialog.DoShow;
begin
  inherited DoShow;
  Fill;
end;

procedure TAtlasTrackerVersionMoveDialog.Fill;
var
  mTarget: TAtlasTrackerVersion;
  mItem: TListItem;
  mIndex: Integer;
begin
  FTarget.Items.BeginUpdate;
  try
    FTarget.Items.Clear;
    for mTarget in FAsk.Targets do
    begin
      FTarget.Items.Add(TargetText(mTarget));
    end;
  finally
    FTarget.Items.EndUpdate;
  end;
  FTarget.ItemIndex := FPlace;
  FFilling := True;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mIndex := 0 to High(FAsk.Lines) do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := FAsk.Lines[mIndex];
      mItem.Checked := FChecked[mIndex];
    end;
  finally
    FList.Items.EndUpdate;
    FFilling := False;
  end;
  FList.FitColumns;
end;

procedure TAtlasTrackerVersionMoveDialog.CheckAll(AChecked: Boolean);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FChecked) do
  begin
    FChecked[mIndex] := AChecked;
  end;
  FFilling := True;
  FList.Items.BeginUpdate;
  try
    for mIndex := 0 to FList.Items.Count - 1 do
    begin
      FList.Items[mIndex].Checked := AChecked;
    end;
  finally
    FList.Items.EndUpdate;
    FFilling := False;
  end;
  ShowSelection;
end;

procedure TAtlasTrackerVersionMoveDialog.ShowSelection;
var
  mCount: Integer;
begin
  mCount := Length(Answer.Checked);
  FSelected.Caption := TAtlasVersionStrings.Fmt(TAtlasVersionTextId.MoveSelected,
    [mCount, Integer(Length(FChecked))]);
  FMove.Caption := MoveText(mCount);
  FMove.Enabled := mCount > 0;
end;

procedure TAtlasTrackerVersionMoveDialog.ShowCommand;
begin
  if (FCommand <> nil) and (FPlace >= 0) and (FPlace <= High(FAsk.Commands)) then
  begin
    FCommand.Caption := TAtlasVersionStrings.Fmt(TAtlasVersionTextId.MoveCommand, [FAsk.Commands[FPlace]]);
  end;
end;

procedure TAtlasTrackerVersionMoveDialog.TargetChange(Sender: TObject);
begin
  FPlace := FTarget.ItemIndex;
  ShowCommand;
end;

procedure TAtlasTrackerVersionMoveDialog.ListItemChecked(Sender: TObject; AItem: TListItem);
var
  mRow: Integer;
begin
  mRow := FList.RowOf(AItem);
  if FFilling or (mRow < 0) or (mRow > High(FChecked)) then
  begin
    Exit;
  end;
  FChecked[mRow] := AItem.Checked;
  ShowSelection;
end;

procedure TAtlasTrackerVersionMoveDialog.SelectionClick(Sender: TObject);
begin
  CheckAll(Sender = FAll);
end;

function TAtlasTrackerVersionMoveDialog.Answer: TAtlasTrackerVersionMoveAnswer;
var
  mIndex, mCount: Integer;
begin
  Result := Default(TAtlasTrackerVersionMoveAnswer);
  Result.Target := FPlace;
  SetLength(Result.Checked, Length(FChecked));
  mCount := 0;
  for mIndex := 0 to High(FChecked) do
  begin
    if FChecked[mIndex] then
    begin
      Result.Checked[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(Result.Checked, mCount);
end;

class function TAtlasTrackerVersionMoveDialog.Execute(const AAsk: TAtlasTrackerVersionMoveAsk;
  out AAnswer: TAtlasTrackerVersionMoveAnswer): Boolean;
var
  mDialog: TAtlasTrackerVersionMoveDialog;
begin
  AAnswer := Default(TAtlasTrackerVersionMoveAnswer);
  Result := False;
  if (AAsk.Lines = nil) or (AAsk.Targets = nil) then
  begin
    Exit;
  end;
  mDialog := TAtlasTrackerVersionMoveDialog.CreateDialog(nil, AAsk);
  try
    if mDialog.ShowModal = mrOk then
    begin
      AAnswer := mDialog.Answer;
      Result := AAnswer.Checked <> nil;
    end;
  finally
    mDialog.Free;
  end;
end;

{ TAtlasTrackerVersionDialogs }

function TAtlasTrackerVersionDialogs.AskMove(const AAsk: TAtlasTrackerVersionMoveAsk;
  out AAnswer: TAtlasTrackerVersionMoveAnswer): Boolean;
begin
  Result := TAtlasTrackerVersionMoveDialog.Execute(AAsk, AAnswer);
end;

end.
