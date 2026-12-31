/// <summary>Modaler Dialog „Veraltete Aufrufe“ (VCL, im Code gebaut): Gruppen je veraltetem Symbol, ihre Stellen,
/// Springen und „Alle ersetzen …“.</summary>
/// <remarks>
/// Modaler Dialog „Veraltete Aufrufe“ (#568), reine VCL, im Code gebaut:
/// - Oben die Gruppen (ein veraltetes Symbol mit Zahl der Verwendungen, Ersatz und Zustand), darunter die Stellen der
///   gewählten Gruppe mit Datei, Zeile und Quelle (Index oder Build).
/// - „Alle ersetzen …“ gibt es nur bei einer Gruppe mit eindeutigem Ersatz; der Dialog ruft OnReplace (Vorschau und
///   Anwenden in der IDE). Gelingt es, schließt er sich (ReplacedAny), weil sich die Stellen verschoben haben; der
///   Dienst prüft dann neu. Ein Nein in der Vorschau oder ein Fehler lässt ihn offen und zeigt den Ausgang.
/// - „Zur Stelle“ (auch Doppelklick) springt über OnJump zur gewählten Verwendung.
/// Gruppen und Änderungen holt der Server (atlas.server.deprecatedUsages); der Dialog ändert nichts selbst.</remarks>
unit Atlas.IDE.Build.DeprecatedUsages.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.DeprecatedUsages.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasDeprecatedDialog = class(TAtlasDialog)
  private
    FAnswer: TAtlasDeprecatedAnswer;
    FReplaced: TArray<Boolean>;
    FReplacedAny: Boolean;
    FOnReplace: TAtlasDeprecatedReplace;
    FOnJump: TAtlasDeprecatedJump;
    FSummary: TAtlasNoteLabel;
    FGroups: TAtlasListView;
    FUsages: TAtlasListView;
    FNote: TAtlasNoteLabel;
    FReplace: TButton;
    FJump: TButton;
    /// <summary>Legt die Spalten der Gruppenliste an und füllt sie mit den Gruppen der Antwort.</summary>
    procedure FillGroups;
    /// <summary>Füllt die Stellen der gewählten Gruppe (Spalten beim ersten Mal).</summary>
    procedure FillUsages;
    /// <summary>Schaltet „Alle ersetzen …“ und „Zur Stelle“ nach der Auswahl frei.</summary>
    procedure UpdateButtons;
    /// <summary>Index der gewählten Gruppe; -1 ohne Auswahl.</summary>
    function SelectedGroup: Integer;
    /// <summary>Index der gewählten Stelle; -1 ohne Auswahl.</summary>
    function SelectedUsage: Integer;
    /// <summary>Gruppe gewählt: zeigt ihre Stellen.</summary>
    procedure GroupSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Stelle gewählt: Schaltflächen neu freischalten.</summary>
    procedure UsageSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Doppelklick auf eine Stelle springt dorthin.</summary>
    procedure UsageDoubleClick(Sender: TObject);
    /// <summary>Ersetzt alle Verwendungen der gewählten Gruppe.</summary>
    procedure ReplaceClick(Sender: TObject);
    /// <summary>Springt zur gewählten Stelle.</summary>
    procedure JumpClick(Sender: TObject);
  public
    /// <summary>Baut den Dialog für das Projekt AProjectName mit der Antwort AAnswer.</summary>
    constructor CreateDialog(AOwner: TComponent; const AProjectName: string; const AAnswer: TAtlasDeprecatedAnswer);
    /// <summary>Gruppe AIndex wählen; die Stellen darunter folgen.</summary>
    procedure SelectGroup(AIndex: Integer);
    /// <summary>Verwendung AIndex der gewählten Gruppe wählen.</summary>
    procedure SelectUsage(AIndex: Integer);
    /// <summary>Die gewählte Gruppe ersetzen wie durch „Alle ersetzen …“.</summary>
    procedure ReplaceSelected;
    /// <summary>Zur gewählten Verwendung springen wie durch „Zur Stelle“.</summary>
    procedure JumpSelected;
    /// <summary>Zustand der Gruppe: „bereit“, „ersetzt“ oder „kein eindeutiger Ersatz“.</summary>
    function StateOf(AGroup: Integer): string;
    /// <summary>Kann „Alle ersetzen …“ jetzt wirken (Gruppe gewählt, ersetzbar, noch nicht ersetzt)?</summary>
    function CanReplaceSelected: Boolean;
    /// <summary>Zahl der Zeilen in der Liste der Stellen.</summary>
    function UsageRowCount: Integer;
    /// <summary>Eine Gruppe wurde ersetzt; die Antwort ist veraltet und der Dialog hat sich geschlossen.</summary>
    property ReplacedAny: Boolean read FReplacedAny;
    /// <summary>Die gezeigte Antwort des Servers.</summary>
    property Answer: TAtlasDeprecatedAnswer read FAnswer;
    /// <summary>Vorschau und Ersetzen einer Gruppe in der IDE.</summary>
    property OnReplace: TAtlasDeprecatedReplace read FOnReplace write FOnReplace;
    /// <summary>Springt zu Datei, Zeile und Spalte einer Stelle.</summary>
    property OnJump: TAtlasDeprecatedJump read FOnJump write FOnJump;
  end;

implementation

uses
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.DeprecatedUsages.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 880;
  cGroupsHeight = 220;
  cUsagesHeight = 160;
  cNoteHeight = 20;
  cSymbolColumnWidth = 280;
  cUsesColumnWidth = 100;
  cReplacementColumnWidth = 260;
  cStateColumnWidth = 190;
  cPlaceColumnWidth = 560;
  cSourceColumnWidth = 120;
  cNoSelection = -1;

{ TAtlasDeprecatedDialog }

constructor TAtlasDeprecatedDialog.CreateDialog(AOwner: TComponent; const AProjectName: string;
  const AAnswer: TAtlasDeprecatedAnswer);
var
  mGroups, mUsages: TPanel;
  mButtons: TAtlasButtonRow;
begin
  FAnswer := AAnswer;
  SetLength(FReplaced, Length(FAnswer.Groups));
  inherited CreateDialog(AOwner, TAtlasDeprecatedStrings.Fmt(TAtlasDeprecatedTextId.Title, [AProjectName]),
    cDialogWidth);
  FSummary := AddNote(cNoteHeight);
  FSummary.ShowAccelChar := False;
  mGroups := AddRow(cGroupsHeight);
  FGroups := TAtlasListView.Create(Self);
  FGroups.Sortable := True;
  FGroups.ViewStyle := vsReport;
  FGroups.ReadOnly := True;
  FGroups.RowSelect := True;
  FGroups.HideSelection := False;
  FGroups.Align := alClient;
  FGroups.Parent := mGroups;
  FGroups.OnSelectItem := GroupSelected;
  mUsages := AddRow(cUsagesHeight);
  FUsages := TAtlasListView.Create(Self);
  FUsages.Sortable := True;
  FUsages.ViewStyle := vsReport;
  FUsages.ReadOnly := True;
  FUsages.RowSelect := True;
  FUsages.HideSelection := False;
  FUsages.Align := alClient;
  FUsages.Parent := mUsages;
  FUsages.OnSelectItem := UsageSelected;
  FUsages.OnDblClick := UsageDoubleClick;
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  mButtons := AddButtonRow;
  FReplace := mButtons.AddButton(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.Replace));
  FJump := mButtons.AddButton(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.JumpTo));
  mButtons.AddButton(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.Close), TAtlasButtonKind.Cancel);
  FReplace.OnClick := ReplaceClick;
  FJump.OnClick := JumpClick;
  FitHeight;
  // Größer ziehen: Die Liste der Gruppen nimmt die Höhe auf.
  AllowResize(mGroups);
  FillGroups;
  UpdateButtons;
  ActiveControl := FGroups;
end;

function UsageCount(const AAnswer: TAtlasDeprecatedAnswer): Integer;
var
  mGroup: TAtlasDeprecatedGroup;
begin
  Result := 0;
  for mGroup in AAnswer.Groups do
  begin
    Inc(Result, Length(mGroup.Usages));
  end;
end;

procedure TAtlasDeprecatedDialog.FillGroups;
var
  mIndex: Integer;
  mItem: TListItem;
begin
  FGroups.HandleNeeded;
  FGroups.Columns.BeginUpdate;
  try
    FGroups.Columns.Clear;
    FGroups.AddColumn(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.ColumnSymbol), cSymbolColumnWidth);
    FGroups.AddColumn(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.ColumnUses), cUsesColumnWidth);
    FGroups.AddColumn(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.ColumnReplacement),
      cReplacementColumnWidth);
    FGroups.AddColumn(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.ColumnState), cStateColumnWidth);
  finally
    FGroups.Columns.EndUpdate;
  end;
  FGroups.Items.BeginUpdate;
  try
    FGroups.Items.Clear;
    for mIndex := 0 to High(FAnswer.Groups) do
    begin
      mItem := FGroups.Items.Add;
      mItem.Caption := FAnswer.Groups[mIndex].Symbol;
      mItem.SubItems.Add(IntToStr(Length(FAnswer.Groups[mIndex].Usages)));
      mItem.SubItems.Add(FAnswer.Groups[mIndex].Replacement);
      mItem.SubItems.Add(StateOf(mIndex));
    end;
  finally
    FGroups.Items.EndUpdate;
    FGroups.Resort;
  end;
  if Length(FAnswer.Groups) = 0 then
  begin
    FSummary.ShowNote(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.NoUsages), TAtlasSignalKind.Info);
  end
  else
  begin
    FSummary.ShowNote(TAtlasDeprecatedStrings.Fmt(TAtlasDeprecatedTextId.Summary,
      [Length(FAnswer.Groups), UsageCount(FAnswer)]), TAtlasSignalKind.Info);
  end;
end;

procedure TAtlasDeprecatedDialog.FillUsages;
var
  mGroup: Integer;
  mUsage: TAtlasDeprecatedUsage;
  mItem: TListItem;
  mSource: TAtlasDeprecatedTextId;
begin
  FUsages.HandleNeeded;
  if FUsages.Columns.Count = 0 then
  begin
    FUsages.AddColumn(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.ColumnPlace), cPlaceColumnWidth);
    FUsages.AddColumn(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.ColumnSource), cSourceColumnWidth);
  end;
  mGroup := SelectedGroup;
  FUsages.Items.BeginUpdate;
  try
    FUsages.Items.Clear;
    if mGroup < 0 then
    begin
      Exit;
    end;
    for mUsage in FAnswer.Groups[mGroup].Usages do
    begin
      mItem := FUsages.Items.Add;
      mItem.Caption := Format('%s (%d)', [ExtractFileName(mUsage.FileName), mUsage.Line]);
      mSource := TAtlasDeprecatedTextId.SourceIndex;
      if mUsage.FromBuild then
      begin
        mSource := TAtlasDeprecatedTextId.SourceBuild;
      end;
      mItem.SubItems.Add(TAtlasDeprecatedStrings.Text(mSource));
    end;
  finally
    FUsages.Items.EndUpdate;
    FUsages.Resort;
  end;
end;

function TAtlasDeprecatedDialog.SelectedGroup: Integer;
begin
  Result := cNoSelection;
  if FGroups.Selected <> nil then
  begin
    Result := FGroups.SelectedRow;
  end;
end;

function TAtlasDeprecatedDialog.SelectedUsage: Integer;
begin
  Result := cNoSelection;
  if FUsages.Selected <> nil then
  begin
    Result := FUsages.SelectedRow;
  end;
end;

function TAtlasDeprecatedDialog.StateOf(AGroup: Integer): string;
begin
  Result := '';
  if (AGroup < 0) or (AGroup > High(FAnswer.Groups)) then
  begin
    Exit;
  end;
  if FReplaced[AGroup] then
  begin
    Result := TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.StateReplaced);
  end
  else if FAnswer.Groups[AGroup].Replaceable then
  begin
    Result := TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.StateReplaceable);
  end
  else
  begin
    Result := TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.StateNoReplacement);
  end;
end;

function TAtlasDeprecatedDialog.CanReplaceSelected: Boolean;
var
  mGroup: Integer;
begin
  mGroup := SelectedGroup;
  Result := (mGroup >= 0) and (mGroup <= High(FAnswer.Groups)) and FAnswer.Groups[mGroup].Replaceable and
    not FReplaced[mGroup] and Assigned(FOnReplace);
end;

function TAtlasDeprecatedDialog.UsageRowCount: Integer;
begin
  Result := FUsages.Items.Count;
end;

procedure TAtlasDeprecatedDialog.UpdateButtons;
begin
  FReplace.Enabled := CanReplaceSelected;
  FJump.Enabled := (SelectedGroup >= 0) and (SelectedUsage >= 0) and Assigned(FOnJump);
end;

procedure TAtlasDeprecatedDialog.SelectGroup(AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex < FGroups.Items.Count) then
  begin
    FGroups.SelectDataRow(AIndex);
  end;
  FillUsages;
  UpdateButtons;
end;

procedure TAtlasDeprecatedDialog.SelectUsage(AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex < FUsages.Items.Count) then
  begin
    FUsages.SelectDataRow(AIndex);
  end;
  UpdateButtons;
end;

procedure TAtlasDeprecatedDialog.GroupSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  if ASelected then
  begin
    FillUsages;
  end;
  UpdateButtons;
end;

procedure TAtlasDeprecatedDialog.UsageSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  UpdateButtons;
end;

procedure TAtlasDeprecatedDialog.UsageDoubleClick(Sender: TObject);
begin
  JumpSelected;
end;

procedure TAtlasDeprecatedDialog.ReplaceClick(Sender: TObject);
begin
  ReplaceSelected;
end;

procedure TAtlasDeprecatedDialog.JumpClick(Sender: TObject);
begin
  JumpSelected;
end;

procedure TAtlasDeprecatedDialog.JumpSelected;
var
  mGroup, mUsage: Integer;
  mPlace: TAtlasDeprecatedUsage;
begin
  mGroup := SelectedGroup;
  mUsage := SelectedUsage;
  if (mGroup < 0) or (mUsage < 0) or not Assigned(FOnJump) then
  begin
    Exit;
  end;
  mPlace := FAnswer.Groups[mGroup].Usages[mUsage];
  FOnJump(mPlace.FileName, mPlace.Line, mPlace.Column);
end;

procedure TAtlasDeprecatedDialog.ReplaceSelected;
var
  mGroup: Integer;
begin
  if not CanReplaceSelected then
  begin
    Exit;
  end;
  mGroup := SelectedGroup;
  case FOnReplace(FAnswer.Groups[mGroup]) of
    TAtlasDeprecatedOutcome.Applied:
      begin
        // Die Stellen der übrigen Gruppen haben sich verschoben: Der Dialog schließt, der Dienst prüft neu.
        FReplaced[mGroup] := True;
        FReplacedAny := True;
        ModalResult := mrOk;
      end;
    TAtlasDeprecatedOutcome.Cancelled:
      FNote.ShowNote(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.CancelledNote), TAtlasSignalKind.Info);
  else
    FNote.ShowNote(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.FailedNote), TAtlasSignalKind.Error);
  end;
  UpdateButtons;
end;

end.
