/// <summary>Modaler Dialog „Unit aufteilen“, reine VCL: Gruppen mit Deklarationen, uses, Warnungen und
/// Vorschau.</summary>
/// <remarks>
/// Modaler Dialog „Unit aufteilen“ (#2154, Stufe 2), reine VCL, im Code gebaut:
/// - Kopfzeile: Unit, Zeilen und Grenze der Längenmetrik.
/// - Links ein Baum der Gruppen (Unit-Namen) mit ihren Deklarationen; Deklarationen per Ziehen in eine andere Gruppe,
///   F2 benennt eine Gruppe um, „Neue Gruppe“ legt eine leere an.
/// - Rechts die Gruppen mit Zeilen und uses auf die anderen Gruppen, darunter die Warnungen (Zyklus im interface,
///   viel genutzte Deklarationen, private Mitglieder, Deklarationen, die ins interface kommen).
/// - Nach jeder Änderung rechnet der Server neu (OnRecalculate, Antwort über ShowModel); solange ist „Vorschau …“
///   gesperrt. „Vorschau …“ schließt nur mit einer Zuordnung, die sich anwenden lässt (IAtlasUnitSplitProtocol).
/// </remarks>
unit Atlas.IDE.Analysis.UnitSplit.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Analysis.UnitSplit.Contract,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Zuordnung neu durchrechnen lassen; die Antwort kommt über ShowModel.</summary>
  TAtlasUnitSplitRecalculate = reference to procedure(const AModel: TAtlasUnitSplitModel);

  TAtlasUnitSplitDialog = class(TAtlasDialog)
  private
    FProtocol: IAtlasUnitSplitProtocol;
    FModel: TAtlasUnitSplitModel;
    FOnRecalculate: TAtlasUnitSplitRecalculate;
    FPending: Boolean;
    FError: string;
    FSummary: TAtlasWrapLabel;
    FTree: TTreeView;
    FGroups: TAtlasListView;
    FWarnings: TAtlasListBox;
    FNote: TAtlasNoteLabel;
    FPreview: TButton;
    FNewGroup: TButton;
    /// <summary>Baut die Hauptzeile: links der Baum der Gruppen, rechts Gruppen und Warnungen.</summary>
    procedure BuildMain(ARow: TPanel);
    /// <summary>Baut die Knopfzeile: „Neue Gruppe“, „Vorschau …“ und „Abbrechen“.</summary>
    procedure BuildButtons;
    /// <summary>Füllt den Baum der Gruppen mit ihren Deklarationen; aufgeklappte Gruppen bleiben offen.</summary>
    procedure FillTree;
    /// <summary>Füllt die Liste der Gruppen mit Zeilen und uses auf die anderen Gruppen.</summary>
    procedure FillGroups;
    /// <summary>Füllt die Liste der Warnungen.</summary>
    procedure FillWarnings;
    /// <summary>Zeigt Kopfzeile und Hinweis: „rechnet …“ oder den ersten Grund gegen das Anwenden.</summary>
    procedure ShowState;
    /// <summary>Lässt die Zuordnung neu rechnen und zeigt den Zustand.</summary>
    procedure Recalculate;
    /// <summary>Nach einer Änderung des Benutzers: zeigen und neu rechnen lassen.</summary>
    procedure Changed;
    /// <summary>Gruppe des Knotens ANode (bei einer Deklaration die ihrer Gruppe); -1 ohne Knoten.</summary>
    function GroupOfNode(ANode: TTreeNode): Integer;
    /// <summary>Ziehen im Baum: nur Deklarationen und nur auf eine Gruppe.</summary>
    procedure TreeDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState; var Accept: Boolean);
    /// <summary>Ablegen im Baum: verschiebt die Deklaration in die Gruppe und lässt den Server neu rechnen.</summary>
    procedure TreeDragDrop(Sender, Source: TObject; X, Y: Integer);
    /// <summary>Umbenennen nur für Gruppen, nicht für Deklarationen.</summary>
    procedure TreeEditing(Sender: TObject; Node: TTreeNode; var AllowEdit: Boolean);
    /// <summary>Gruppe umbenannt: übernimmt den getrimmten Namen und lässt den Server neu rechnen.</summary>
    procedure TreeEdited(Sender: TObject; Node: TTreeNode; var S: string);
    /// <summary>„Neue Gruppe“: legt eine leere Gruppe an und beginnt das Umbenennen.</summary>
    procedure NewGroupClick(Sender: TObject);
    /// <summary>„Vorschau …“: schließt mit mrOk, wenn nichts dagegen spricht, sonst nennt der Hinweis den
    /// Grund.</summary>
    procedure PreviewClick(Sender: TObject);
  public
    /// <summary>Baut den Dialog im Code mit Protokoll AProtocol und Vorschlag AModel.</summary>
    constructor CreateDialog(AOwner: TComponent; const AProtocol: IAtlasUnitSplitProtocol;
      const AModel: TAtlasUnitSplitModel);
    /// <summary>Antwort des Servers zur letzten Änderung zeigen.</summary>
    procedure ShowModel(const AModel: TAtlasUnitSplitModel);
    /// <summary>Fehler beim Neurechnen; „Vorschau …“ bleibt gesperrt, bis eine Antwort kommt.</summary>
    procedure ShowError(const AText: string);
    /// <summary>Deklaration AName in die Gruppe AGroup verschieben (wie Ziehen).</summary>
    procedure MoveMember(const AName: string; AGroup: Integer);
    /// <summary>Text der Problemzeile zu AProblem für die Gruppe AGroup.</summary>
    class function ProblemText(const AModel: TAtlasUnitSplitModel; AProblem: TAtlasUnitSplitProblem;
      AGroup: Integer): string; static;
    /// <summary>Zeilen der Warnungsliste.</summary>
    class function WarningLines(const AModel: TAtlasUnitSplitModel): TArray<string>; static;
    /// <summary>Aktuelle Zuordnung im Dialog.</summary>
    property Model: TAtlasUnitSplitModel read FModel;
    /// <summary>True, solange die Zuordnung nicht nachgerechnet ist, auch nach einem Fehler des Servers.</summary>
    property Pending: Boolean read FPending;
    /// <summary>Nach einer Änderung neu rechnen lassen; die Antwort kommt über ShowModel.</summary>
    property OnRecalculate: TAtlasUnitSplitRecalculate read FOnRecalculate write FOnRecalculate;
  end;

implementation

uses
  Atlas.Vcl.Controls.SplitPane,
  System.UITypes,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Analysis.UnitSplit.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 820;
  cSummaryHeight = 36;
  cMainHeight = 380;
  cTreeWidth = 320;
  cSplitterWidth = 4;
  cHeadingHeight = 20;
  cWarningsHeight = 110;
  cNoteHeight = 20;
  cUnitColumnWidth = 220;
  cLinesColumnWidth = 70;
  cUsesColumnWidth = 160;
  /// <summary>Gruppen mit höchstens so vielen Deklarationen sind beim ersten Zeigen aufgeklappt.</summary>
  cExpandedMembers = 12;

/// <summary>Überschrift über einer Fläche in AParent (alTop).</summary>
function NewHeading(AParent: TWinControl; AOwner: TComponent; const ACaption: string; AHeight: Integer): TLabel;
begin
  Result := TLabel.Create(AOwner);
  Result.Top := 0;
  Result.Height := AHeight;
  Result.AutoSize := False;
  Result.Layout := tlCenter;
  Result.ShowAccelChar := False;
  Result.Caption := ACaption;
  Result.Align := alTop;
  Result.Parent := AParent;
end;

function NewPanel(AParent: TWinControl; AOwner: TComponent; AAlign: TAlign): TPanel;
begin
  Result := TPanel.Create(AOwner);
  Result.BevelOuter := bvNone;
  Result.Caption := '';
  Result.Align := AAlign;
  Result.Parent := AParent;
end;

{ TAtlasUnitSplitDialog }

constructor TAtlasUnitSplitDialog.CreateDialog(AOwner: TComponent; const AProtocol: IAtlasUnitSplitProtocol;
  const AModel: TAtlasUnitSplitModel);
var
  mRow: TPanel;
begin
  FProtocol := AProtocol;
  FModel := AModel;
  // Eigene Gruppen: Verschieben ändert sonst das geteilte Array des Aufrufers.
  FModel.Groups := Copy(AModel.Groups);
  inherited CreateDialog(AOwner, TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitTitle,
    [AModel.UnitName]), cDialogWidth);
  mRow := AddRow(cSummaryHeight);
  FSummary := TAtlasWrapLabel.Create(Self);
  FSummary.ShowAccelChar := False;
  FSummary.Align := alClient;
  FSummary.Parent := mRow;
  mRow := AddRow(cMainHeight);
  BuildMain(mRow);
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  BuildButtons;
  FitHeight;
  // Größer ziehen: Baum und Listen nehmen die Höhe auf.
  AllowResize(mRow);
  FillTree;
  FillGroups;
  FillWarnings;
  ShowState;
  ActiveControl := FTree;
end;

procedure TAtlasUnitSplitDialog.BuildMain(ARow: TPanel);
var
  mLeft, mRight, mBottom: TPanel;
begin
  mLeft := NewPanel(ARow, Self, alLeft);
  mLeft.Width := ScaleValue(cTreeWidth);
  NewHeading(mLeft, Self, TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitGroups),
    ScaleValue(cHeadingHeight));
  FTree := TTreeView.Create(Self);
  FTree.Align := alClient;
  FTree.Parent := mLeft;
  FTree.ReadOnly := False;
  FTree.RowSelect := True;
  FTree.HideSelection := False;
  FTree.DragMode := dmAutomatic;
  FTree.OnDragOver := TreeDragOver;
  FTree.OnDragDrop := TreeDragDrop;
  FTree.OnEditing := TreeEditing;
  FTree.OnEdited := TreeEdited;
  TAtlasSplitPane.Place(Self, ARow, mLeft, alLeft, 0, cSplitterWidth);
  mRight := NewPanel(ARow, Self, alClient);
  // Warnungen unten: vor der Liste anlegen, damit alClient den Rest nimmt.
  mBottom := NewPanel(mRight, Self, alBottom);
  mBottom.Height := ScaleValue(cHeadingHeight + cWarningsHeight);
  NewHeading(mBottom, Self, TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitWarnings),
    ScaleValue(cHeadingHeight));
  FWarnings := TAtlasListBox.Create(Self);
  FWarnings.Align := alClient;
  FWarnings.Parent := mBottom;
  NewHeading(mRight, Self, TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitUses),
    ScaleValue(cHeadingHeight));
  FGroups := TAtlasListView.Create(Self);
  FGroups.Sortable := True;
  FGroups.Align := alClient;
  FGroups.Parent := mRight;
  FGroups.ReadOnly := True;
  FGroups.RowSelect := True;
  FGroups.HideSelection := False;
  FGroups.AddColumn(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitColumnUnit), cUnitColumnWidth);
  FGroups.AddColumn(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitColumnLines), cLinesColumnWidth,
    taRightJustify);
  FGroups.AddColumn(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitColumnUses), cUsesColumnWidth);
  FGroups.FillColumn(2, cUsesColumnWidth);
end;

procedure TAtlasUnitSplitDialog.BuildButtons;
var
  mButtons: TAtlasButtonRow;
begin
  mButtons := AddButtonRow;
  FNewGroup := mButtons.AddButton(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitNewGroup));
  FNewGroup.OnClick := NewGroupClick;
  FPreview := mButtons.AddButton(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitPreview),
    TAtlasButtonKind.Default);
  FPreview.OnClick := PreviewClick;
  mButtons.AddButton(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitCancel), TAtlasButtonKind.Cancel);
end;

procedure TAtlasUnitSplitDialog.FillTree;
var
  mGroup, mExpanded: Integer;
  mNode: TTreeNode;
  mName, mCaption: string;
  mOpen: TArray<Boolean>;
begin
  // Der Aufklappzustand bleibt beim Neuaufbau erhalten.
  SetLength(mOpen, Length(FModel.Groups));
  for mExpanded := 0 to FTree.Items.Count - 1 do
  begin
    mNode := FTree.Items[mExpanded];
    if (mNode.Level = 0) and (mNode.Index <= High(mOpen)) then
    begin
      mOpen[mNode.Index] := mNode.Expanded;
    end;
  end;
  FTree.Items.BeginUpdate;
  try
    FTree.Items.Clear;
    for mGroup := 0 to High(FModel.Groups) do
    begin
      mCaption := FModel.Groups[mGroup].UnitName;
      mNode := FTree.Items.Add(nil, mCaption);
      for mName in FModel.Groups[mGroup].Members do
      begin
        FTree.Items.AddChild(mNode, TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitGroupCaption,
          [mName, FModel.LinesOf(mName)]));
      end;
      mNode.Expanded := mOpen[mGroup] or (Length(FModel.Groups[mGroup].Members) <= cExpandedMembers);
    end;
  finally
    FTree.Items.EndUpdate;
  end;
end;

/// <summary>uses einer Gruppe als Zeile: „A (interface), B“.</summary>
function UsesText(const AUses: TArray<TAtlasUnitSplitUse>): string;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mNames, Length(AUses));
  for mIndex := 0 to High(AUses) do
  begin
    mNames[mIndex] := AUses[mIndex].UnitName;
    if AUses[mIndex].InInterface then
    begin
      mNames[mIndex] := AUses[mIndex].UnitName + ' (interface)';
    end;
  end;
  Result := string.Join(', ', mNames);
end;

procedure TAtlasUnitSplitDialog.FillGroups;
var
  mGroup: TAtlasUnitSplitGroup;
  mItem: TListItem;
  mCaption: string;
begin
  FGroups.Items.BeginUpdate;
  try
    FGroups.Items.Clear;
    for mGroup in FModel.Groups do
    begin
      mCaption := mGroup.UnitName;
      if SameText(mGroup.UnitName, FModel.UnitName) then
      begin
        mCaption := TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitKeeps, [mGroup.UnitName]);
      end;
      mItem := FGroups.Items.Add;
      mItem.Caption := mCaption;
      mItem.SubItems.Add(IntToStr(mGroup.Lines));
      mItem.SubItems.Add(UsesText(mGroup.Uses_));
    end;
  finally
    FGroups.Items.EndUpdate;
    FGroups.Resort;
  end;
end;

class function TAtlasUnitSplitDialog.WarningLines(const AModel: TAtlasUnitSplitModel): TArray<string>;
var
  mGroup: TAtlasUnitSplitGroup;
  mName: string;
begin
  Result := nil;
  for mGroup in AModel.Groups do
  begin
    if mGroup.OnCycle then
    begin
      Result := Result + [TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitWarnCycle, [mGroup.UnitName])];
    end;
  end;
  for mName in AModel.WidelyUsed do
  begin
    Result := Result + [TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitWarnWidelyUsed, [mName])];
  end;
  if Length(AModel.MemberVisibility) > 0 then
  begin
    Result := Result + [TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitWarnMembers,
      [string.Join(', ', AModel.MemberVisibility)])];
  end;
  for mGroup in AModel.Groups do
  begin
    if Length(mGroup.ToInterface) > 0 then
    begin
      Result := Result + [TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitWarnToInterface,
        [mGroup.UnitName, string.Join(', ', mGroup.ToInterface)])];
    end;
  end;
end;

procedure TAtlasUnitSplitDialog.FillWarnings;
var
  mLines: TArray<string>;
  mLine: string;
begin
  mLines := WarningLines(FModel);
  FWarnings.Items.BeginUpdate;
  try
    FWarnings.Items.Clear;
    for mLine in mLines do
    begin
      FWarnings.Items.Add(mLine);
    end;
    if Length(mLines) = 0 then
    begin
      FWarnings.Items.Add(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitNoWarnings));
    end;
  finally
    FWarnings.Items.EndUpdate;
  end;
end;

class function TAtlasUnitSplitDialog.ProblemText(const AModel: TAtlasUnitSplitModel;
  AProblem: TAtlasUnitSplitProblem; AGroup: Integer): string;
var
  mName: string;
begin
  mName := '';
  if (AGroup >= 0) and (AGroup <= High(AModel.Groups)) then
  begin
    mName := AModel.Groups[AGroup].UnitName;
  end;
  case AProblem of
    TAtlasUnitSplitProblem.Single:
      Result := TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitProblemSingle);
    TAtlasUnitSplitProblem.EmptyName:
      Result := TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitProblemEmptyName);
    TAtlasUnitSplitProblem.BadName:
      Result := TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitProblemBadName, [mName]);
    TAtlasUnitSplitProblem.DuplicateName:
      Result := TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitProblemDuplicate, [mName]);
    TAtlasUnitSplitProblem.KeeperRenamed:
      Result := TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitProblemKeeper, [AModel.UnitName]);
    TAtlasUnitSplitProblem.Cycle:
      Result := TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitProblemCycle, [mName]);
  else
    Result := '';
  end;
end;

procedure TAtlasUnitSplitDialog.ShowState;
var
  mProblem: TAtlasUnitSplitProblem;
  mGroup: Integer;
begin
  FSummary.Caption := TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitSummary,
    [FModel.UnitName, FModel.Lines, FModel.MaxLines]);
  // Die Antwort ersetzt den Stand: Eine Gruppe, die bis dahin entsteht, wäre wieder weg. Nach einem Fehler kommt keine.
  FNewGroup.Enabled := not FPending or (FError <> '');
  if FPending then
  begin
    FPreview.Enabled := False;
    if FError <> '' then
    begin
      FNote.ShowNote(FError, TAtlasSignalKind.Error);
      Exit;
    end;
    FNote.ShowNote(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitCalculating), TAtlasSignalKind.Idle);
    Exit;
  end;
  mProblem := FProtocol.Problem(FModel, mGroup);
  if mProblem = TAtlasUnitSplitProblem.None then
  begin
    FNote.ShowNote('', TAtlasSignalKind.Idle);
  end
  else
  begin
    FNote.ShowNote(ProblemText(FModel, mProblem, mGroup), TAtlasSignalKind.Error);
  end;
  FPreview.Enabled := mProblem = TAtlasUnitSplitProblem.None;
end;

procedure TAtlasUnitSplitDialog.Recalculate;
begin
  FPending := Assigned(FOnRecalculate);
  FError := '';
  ShowState;
  if FPending then
  begin
    FOnRecalculate(FModel);
  end;
end;

procedure TAtlasUnitSplitDialog.Changed;
begin
  FillTree;
  FillGroups;
  Recalculate;
end;

procedure TAtlasUnitSplitDialog.ShowModel(const AModel: TAtlasUnitSplitModel);
begin
  FModel := AModel;
  FModel.Groups := Copy(AModel.Groups);
  FPending := False;
  FError := '';
  FillTree;
  FillGroups;
  FillWarnings;
  ShowState;
end;

procedure TAtlasUnitSplitDialog.ShowError(const AText: string);
begin
  FError := AText;
  ShowState;
end;

function TAtlasUnitSplitDialog.GroupOfNode(ANode: TTreeNode): Integer;
begin
  Result := -1;
  if ANode = nil then
  begin
    Exit;
  end;
  if ANode.Level > 0 then
  begin
    ANode := ANode.Parent;
  end;
  Result := ANode.Index;
end;

procedure TAtlasUnitSplitDialog.MoveMember(const AName: string; AGroup: Integer);
begin
  FProtocol.MoveMember(FModel, AName, AGroup);
  Changed;
end;

procedure TAtlasUnitSplitDialog.TreeDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState;
  var Accept: Boolean);
begin
  Accept := (Source = FTree) and (FTree.Selected <> nil) and (FTree.Selected.Level = 1) and
    (GroupOfNode(FTree.GetNodeAt(X, Y)) >= 0);
end;

procedure TAtlasUnitSplitDialog.TreeDragDrop(Sender, Source: TObject; X, Y: Integer);
var
  mDragged: TTreeNode;
  mGroup, mFrom: Integer;
begin
  mDragged := FTree.Selected;
  mGroup := GroupOfNode(FTree.GetNodeAt(X, Y));
  if (mDragged = nil) or (mDragged.Level <> 1) or (mGroup < 0) then
  begin
    Exit;
  end;
  mFrom := GroupOfNode(mDragged);
  MoveMember(FModel.Groups[mFrom].Members[mDragged.Index], mGroup);
end;

procedure TAtlasUnitSplitDialog.TreeEditing(Sender: TObject; Node: TTreeNode; var AllowEdit: Boolean);
begin
  // Nur Gruppen lassen sich umbenennen.
  AllowEdit := Node.Level = 0;
end;

procedure TAtlasUnitSplitDialog.TreeEdited(Sender: TObject; Node: TTreeNode; var S: string);
begin
  FProtocol.RenameGroup(FModel, Node.Index, S);
  S := FModel.Groups[Node.Index].UnitName;
  // Der Baum zeigt den neuen Namen erst nach dem Ereignis; neu aufbauen erst danach (Changed baut ihn neu).
  FillGroups;
  Recalculate;
end;

procedure TAtlasUnitSplitDialog.NewGroupClick(Sender: TObject);
var
  mGroup: Integer;
begin
  mGroup := FProtocol.AddGroup(FModel);
  FillTree;
  FillGroups;
  ShowState;
  if (mGroup >= 0) and (mGroup < FTree.Items.Count) then
  begin
    FTree.Selected := FTree.Items.GetFirstNode;
    while (FTree.Selected <> nil) and (FTree.Selected.Index <> mGroup) do
    begin
      FTree.Selected := FTree.Selected.getNextSibling;
    end;
    if (FTree.Selected <> nil) and FTree.Showing then
    begin
      FTree.SetFocus;
      FTree.Selected.EditText;
    end;
  end;
end;

procedure TAtlasUnitSplitDialog.PreviewClick(Sender: TObject);
var
  mProblem: TAtlasUnitSplitProblem;
  mGroup: Integer;
begin
  if FPending then
  begin
    Exit;
  end;
  mProblem := FProtocol.Problem(FModel, mGroup);
  if mProblem = TAtlasUnitSplitProblem.None then
  begin
    ModalResult := mrOk;
    Exit;
  end;
  FNote.ShowNote(ProblemText(FModel, mProblem, mGroup), TAtlasSignalKind.Error);
end;

end.
