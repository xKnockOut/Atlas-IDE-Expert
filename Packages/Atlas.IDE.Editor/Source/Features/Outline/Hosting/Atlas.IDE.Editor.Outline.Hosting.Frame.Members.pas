/// <summary>Mehrfachauswahl von Mitgliedern, ihre Umbauten und Umordnen durch Ziehen im Seitenfenster „Gliederung“
/// (#2578, #2373, #3096).</summary>
unit Atlas.IDE.Editor.Outline.Hosting.Frame.Members;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Menus,
  Atlas.IDE.Editor.Outline.Contract.Members,
  Atlas.IDE.Editor.Outline.Hosting.ReorderPlan,
  Atlas.IDE.Editor.Outline.Hosting.DragGesture,
  Atlas.IDE.Editor.Outline.Hosting.Frame.Bodies;

type
  /// <summary>Umbauten, die der Server für die Mitglieder AMembers anbietet.</summary>
  TAtlasOutlineMemberActionsFunc = reference to function(const AMembers: TAtlasOutlineMembers):
    TAtlasOutlineRefactorActions;
  /// <summary>Umbau AAction für die Mitglieder AMembers starten.</summary>
  TAtlasOutlineRefactorProc = reference to procedure(const AAction: TAtlasOutlineRefactorAction;
    const AMembers: TAtlasOutlineMembers);

  /// <summary>Mehrfachauswahl von Mitgliedern einer Klasse und ihre Umbauten im Kontextmenü (#2578); Umordnen durch
  /// Ziehen und Strg+Alt+↑/↓ (#2373).</summary>
  TAtlasOutlineFrameMembers = class(TAtlasOutlineFrameBodies)
  private
    /// <summary>Einträge, die UpdateRefactorItems ins Kontextmenü gesetzt hat.</summary>
    FRefactorItems: TArray<TMenuItem>;
    /// <summary>Umbauten zu FRefactorItems (Tag = Index).</summary>
    FActions: TAtlasOutlineRefactorActions;
    FOnMemberActions: TAtlasOutlineMemberActionsFunc;
    FOnRefactor: TAtlasOutlineRefactorProc;
    /// <summary>Ziehen zum Umordnen (#2373); mit WireDrag angelegt.</summary>
    FDrag: TAtlasOutlineDragGesture;
    FCanDragMembers: Boolean;
    FOnReorder: TAtlasOutlineReorderProc;
    /// <summary>Einträge der Umbauten aus dem Kontextmenü entfernen.</summary>
    procedure ClearRefactorItems;
    /// <summary>Eintrag der Umbauten im Kontextmenü; ATag ist der Index der Aktion, negativ ohne Klick.</summary>
    function AddRefactorItem(const ACaption: string; ATag: Integer): TMenuItem;
    /// <summary>Klick auf einen Umbau: ihn auf die gewählten Mitglieder anwenden.</summary>
    procedure RefactorItemClick(Sender: TObject);
    /// <summary>Ist Zeile AIndex gewählt (braucht das Fenster der Liste)?</summary>
    function RowSelected(AIndex: Integer): Boolean;
    /// <summary>Stand für das Ziehen: Knoten, Zeilen und ob Umordnen gerade erlaubt ist.</summary>
    function DragState: TAtlasOutlineDragState;
    /// <summary>Maus bewegt: ein vorbereitetes Ziehen nachführen.</summary>
    procedure ListMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    /// <summary>Maus losgelassen: Ziehen beenden und gegebenenfalls umordnen.</summary>
    procedure ListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  protected
    procedure NodesChanged; override;
    function HoldsRows: Boolean; override;
    /// <summary>Ziehen anlegen und die Mausereignisse der Liste setzen (aus BuildList).</summary>
    procedure WireDrag;
    /// <summary>Linke Maustaste ohne Strg und Umschalt auf der gezeigten Zeile AIndex an AX, AY.</summary>
    procedure StartDragAt(AIndex, AX, AY: Integer);
    /// <summary>Strg+Alt+↑/↓ und Esc während des Ziehens (#2373); True, wenn die Taste verbraucht ist.</summary>
    function ReorderKey(AKey: Word; AShift: TShiftState): Boolean;
    /// <summary>Auswahl auf Mitglieder der Klasse der Zeile mit der Schreibmarke beschränken.</summary>
    procedure RestrictSelection;
    /// <summary>Kopfzeile „n Mitglieder ausgewählt“ und die Umbauten für die Auswahl ins Kontextmenü.</summary>
    procedure UpdateRefactorItems;
  public
    /// <summary>Knoten der gewählten Zeilen (ohne Verweise, Kopfzeilen und Geerbtes), in Reihenfolge der Liste.
    /// </summary>
    function SelectedNodes: TArray<Integer>;
    /// <summary>Gewählte Mitglieder einer Klasse; leer, wenn keine gewählt sind.</summary>
    function SelectedMembers: TAtlasOutlineMembers;
    /// <summary>Zeile AIndex zusätzlich wählen bzw. abwählen (Strg+Klick).</summary>
    procedure SetRowSelected(AIndex: Integer; ASelected: Boolean);
    /// <summary>Umbauten, die der Server für die gewählten Mitglieder anbietet; ohne Zuweisung keine.</summary>
    property OnMemberActions: TAtlasOutlineMemberActionsFunc read FOnMemberActions write FOnMemberActions;
    /// <summary>Umbau im Kontextmenü gewählt.</summary>
    property OnRefactor: TAtlasOutlineRefactorProc read FOnRefactor write FOnRefactor;
    /// <summary>Mitglieder durch Ziehen umordnen (outline.dragMembers, #2373).</summary>
    property CanDragMembers: Boolean read FCanDragMembers write FCanDragMembers;
    /// <summary>Mitglied umordnen; ohne Zuweisung ist Ziehen aus.</summary>
    property OnReorder: TAtlasOutlineReorderProc read FOnReorder write FOnReorder;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.Plugin.Outline.Model;

procedure TAtlasOutlineFrameMembers.WireDrag;
begin
  FDrag := TAtlasOutlineDragGesture.CreateFor(Self, FList, Scale(2));
  FList.OnMouseMove := ListMouseMove;
  FList.OnMouseUp := ListMouseUp;
end;

function TAtlasOutlineFrameMembers.DragState: TAtlasOutlineDragState;
begin
  Result.Nodes := FNodes;
  Result.Rows := FRows;
  Result.Members := Plans.Members;
  Result.CanReorder := FCanDragMembers and Assigned(FOnReorder) and TAtlasOutlineReorderPlan.CanDrag(FSort,
    FFilter.Text);
end;

procedure TAtlasOutlineFrameMembers.NodesChanged;
begin
  inherited;
  // Neue Knoten: Der gezogene Index stimmt nicht mehr.
  if FDrag <> nil then
  begin
    FDrag.Stop;
  end;
end;

function TAtlasOutlineFrameMembers.HoldsRows: Boolean;
begin
  // Beim Ziehen darf sich unter der Maus nichts verschieben: Die Einfügestelle ist die Zeile unter ihr.
  Result := (FDrag <> nil) and FDrag.Armed;
end;

procedure TAtlasOutlineFrameMembers.StartDragAt(AIndex, AX, AY: Integer);
begin
  if (FDrag <> nil) and FCanDragMembers then
  begin
    FDrag.Start(DragState, AIndex, AX, AY);
  end;
end;

procedure TAtlasOutlineFrameMembers.ListMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  if FDrag.Armed then
  begin
    FDrag.Move(DragState, X, Y, Shift);
  end;
end;

procedure TAtlasOutlineFrameMembers.ListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,
  Y: Integer);
var
  mReorder: TAtlasOutlineReorder;
begin
  if FDrag.Armed and FDrag.Finish(DragState, Button, Shift, Point(X, Y), mReorder) and Assigned(FOnReorder) then
  begin
    FOnReorder(mReorder);
  end;
end;

function TAtlasOutlineFrameMembers.ReorderKey(AKey: Word; AShift: TShiftState): Boolean;
var
  mReorder: TAtlasOutlineReorder;
begin
  Result := (AKey = VK_ESCAPE) and (FDrag <> nil) and FDrag.Armed;
  if Result then
  begin
    FDrag.Stop;
    Exit;
  end;
  // Strg+Alt+↑/↓ gehört dem Umordnen, auch wenn es gerade nicht geht.
  Result := ((AKey = VK_UP) or (AKey = VK_DOWN)) and (AShift * [ssCtrl, ssAlt, ssShift] = [ssCtrl, ssAlt]);
  if Result and Assigned(FOnReorder) and DragState.CanReorder and TAtlasOutlineReorderPlan.Step(Plans.Members, FNodes,
    FRows, FList.ItemIndex, AKey = VK_DOWN, mReorder) then
  begin
    FOnReorder(mReorder);
  end;
end;

function TAtlasOutlineFrameMembers.RowSelected(AIndex: Integer): Boolean;
begin
  Result := FList.HandleAllocated and (AIndex >= 0) and (AIndex <= High(FRows)) and (AIndex < FList.Count) and
    FList.Selected[AIndex];
end;

procedure TAtlasOutlineFrameMembers.SetRowSelected(AIndex: Integer; ASelected: Boolean);
begin
  if FList.MultiSelect and ListCanHaveHandle and (AIndex >= 0) and (AIndex <= High(FRows)) then
  begin
    FList.HandleNeeded;
    FList.Selected[AIndex] := ASelected;
  end;
end;

function TAtlasOutlineFrameMembers.SelectedNodes: TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  if not FList.MultiSelect then
  begin
    if SelectedNode >= 0 then
    begin
      Result := [SelectedNode];
    end;
    Exit;
  end;
  for mIndex := 0 to High(FRows) do
  begin
    if (FRows[mIndex].Kind = TAtlasOutlineRowKind.Node) and RowSelected(mIndex) then
    begin
      Result := Result + [FRows[mIndex].Node];
    end;
  end;
end;

function TAtlasOutlineFrameMembers.SelectedMembers: TAtlasOutlineMembers;
var
  mAnchor: Integer;
begin
  mAnchor := SelectedNode;
  if mAnchor < 0 then
  begin
    // Schreibmarke auf einer abgewählten Zeile: das erste gewählte Mitglied ist der Anker.
    Result := Plans.Members.Members(FNodes, SelectedNodes);
    if Result <> nil then
    begin
      mAnchor := Result[0].Node;
    end;
  end;
  Result := Plans.Members.Members(FNodes, Plans.Members.Restrict(FNodes, mAnchor,
    SelectedNodes));
end;

procedure TAtlasOutlineFrameMembers.RestrictSelection;
var
  mCaret, mIndex: Integer;
  mKeep: TArray<Integer>;
  mKeepRow: Boolean;
begin
  if not FList.MultiSelect or not FList.HandleAllocated or (FList.SelCount <= 1) then
  begin
    Exit;
  end;
  mCaret := FList.ItemIndex;
  if (mCaret < 0) or (mCaret > High(FRows)) then
  begin
    Exit;
  end;
  mKeep := nil;
  if FRows[mCaret].Kind = TAtlasOutlineRowKind.Node then
  begin
    mKeep := Plans.Members.Restrict(FNodes, FRows[mCaret].Node, SelectedNodes);
  end;
  for mIndex := 0 to High(FRows) do
  begin
    // Verweise, Kopfzeilen und Geerbtes gehen nie mit; ist die Schreibmarke dort, nur sie.
    mKeepRow := (mIndex = mCaret) or ((FRows[mIndex].Kind = TAtlasOutlineRowKind.Node) and
      Plans.Members.Contains(mKeep, FRows[mIndex].Node));
    if not mKeepRow and RowSelected(mIndex) then
    begin
      FList.Selected[mIndex] := False;
    end;
  end;
end;

procedure TAtlasOutlineFrameMembers.ClearRefactorItems;
var
  mItem: TMenuItem;
begin
  for mItem in FRefactorItems do
  begin
    mItem.Free;
  end;
  FRefactorItems := nil;
  FActions := nil;
end;

function TAtlasOutlineFrameMembers.AddRefactorItem(const ACaption: string; ATag: Integer): TMenuItem;
begin
  Result := TMenuItem.Create(FListMenu);
  Result.Caption := ACaption;
  Result.Tag := ATag;
  if ATag >= 0 then
  begin
    Result.OnClick := RefactorItemClick;
  end
  else
  begin
    Result.Enabled := False;
  end;
  FListMenu.Items.Add(Result);
  FRefactorItems := FRefactorItems + [Result];
end;

procedure TAtlasOutlineFrameMembers.UpdateRefactorItems;
const
  cTexts: array[TAtlasOutlineRefactoring] of TAtlasOutlineWindowTextId = (TAtlasOutlineWindowTextId.OutlineMoveUp,
    TAtlasOutlineWindowTextId.OutlineMoveDown, TAtlasOutlineWindowTextId.OutlineExtractInterface,
    TAtlasOutlineWindowTextId.OutlineExtractSuperclass, TAtlasOutlineWindowTextId.OutlineSafeDelete);
  /// <summary>Tag der Kopfzeile und der Trennlinie: kein Umbau.</summary>
  cNoAction = -1;
var
  mMembers: TAtlasOutlineMembers;
  mActions: TAtlasOutlineRefactorActions;
  mIndex: Integer;
begin
  ClearRefactorItems;
  mMembers := SelectedMembers;
  if (mMembers = nil) or not Assigned(FOnMemberActions) then
  begin
    Exit;
  end;
  mActions := FOnMemberActions(mMembers);
  if mActions = nil then
  begin
    Exit;
  end;
  AddRefactorItem(cLineCaption, cNoAction);
  if Length(mMembers) > 1 then
  begin
    AddRefactorItem(TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineMembersSelected,
      [Length(mMembers)]), cNoAction);
  end;
  for mIndex := 0 to High(mActions) do
  begin
    AddRefactorItem(TAtlasOutlineWindowStrings.Text(cTexts[mActions[mIndex].Refactoring]), mIndex);
  end;
  FActions := mActions;
end;

procedure TAtlasOutlineFrameMembers.RefactorItemClick(Sender: TObject);
var
  mIndex: Integer;
  mMembers: TAtlasOutlineMembers;
begin
  mIndex := TMenuItem(Sender).Tag;
  mMembers := SelectedMembers;
  if (mIndex < 0) or (mIndex > High(FActions)) or (mMembers = nil) or not Assigned(FOnRefactor) then
  begin
    Exit;
  end;
  FOnRefactor(FActions[mIndex], mMembers);
end;

end.
