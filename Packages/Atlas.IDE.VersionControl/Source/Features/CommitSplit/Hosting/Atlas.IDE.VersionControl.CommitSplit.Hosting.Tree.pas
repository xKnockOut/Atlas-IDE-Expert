/// <summary>Baum des Fensters „Atlas-Commits aufteilen“ (#2589): Gruppen mit ihren Abhängigkeiten und Blöcken, Auswahl
/// und Ziehen.</summary>
/// <remarks>
/// Zeigt die Zeilen aus Hosting.Cells; Data eines Knotens ist der Index seiner Zeile. Beim Neuaufbau bleiben Auswahl
/// (über den ersten Block einer Zeile) und Aufklappzustand (über den Titel der Gruppe). Bei vielen Zeilen ist anfangs
/// nur die erste Gruppe offen, dazu jede mit einer Warnung. Der Baum braucht zum Füllen ein Fenster.</remarks>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Tree;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Atlas.IDE.VersionControl.CommitSplit.Contract,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Cells;

type
  /// <summary>Was der Baum meldet.</summary>
  TAtlasCommitSplitTreeEvents = record
    /// <summary>Andere Auswahl.</summary>
    Changed: TProc;
    /// <summary>Auswahl auf eine Gruppe gezogen (cAtlasSplitSkipped: „Nicht aufnehmen“).</summary>
    Dropped: TProc<Integer>;
    /// <summary>Doppelklick oder Enter auf einem Block bzw. einer Datei: Index des ersten Blocks.</summary>
    Opened: TProc<Integer>;
  end;

  /// <summary>Füllt den Baum und liest seine Auswahl; gehört dem Baum.</summary>
  TAtlasCommitSplitTree = class(TComponent)
  private
    FTree: TTreeView;
    FEvents: TAtlasCommitSplitTreeEvents;
    /// <summary>Gezeigte Zeilen.</summary>
    FRows: TArray<TAtlasSplitRow>;
    /// <summary>Titel der Gruppen von FRows; '' bei allen anderen Zeilen.</summary>
    FTitles: TArray<string>;
    /// <summary>Kennung der gezeigten Stände: Bei einer anderen beginnt die Auswahl von vorn.</summary>
    FStamp: string;
    /// <summary>Vom Benutzer auf- oder zugeklappte Gruppen nach Titel.</summary>
    FOpen: TDictionary<string, Boolean>;
    /// <summary>Der Baum wird gefüllt; Ereignisse zählen nicht.</summary>
    FFilling: Boolean;
    /// <summary>FStamp, als das Ziehen begann: Bei einer anderen Kennung gilt die gezogene Auswahl nicht mehr.
    /// </summary>
    FDragStamp: string;
    /// <summary>Knoten zu FRows anlegen.</summary>
    function AddNodes: TArray<TTreeNode>;
    /// <summary>Gruppen auf- und zuklappen.</summary>
    procedure OpenGroups(const ANodes: TArray<TTreeNode>);
    /// <summary>Die Zeilen von ANodes auswählen, die denen in AOld entsprechen, sonst die erste.</summary>
    procedure Restore(const ANodes: TArray<TTreeNode>; const AOld: TArray<TAtlasSplitRow>);
    /// <summary>Index der Zeile zu ANode; -1 ohne.</summary>
    function RowOf(ANode: TTreeNode): Integer;
    /// <summary>Andere Auswahl melden.</summary>
    procedure TreeChange(Sender: TObject; Node: TTreeNode);
    /// <summary>Aufgeklappt: merken.</summary>
    procedure TreeExpanded(Sender: TObject; Node: TTreeNode);
    /// <summary>Zugeklappt: merken.</summary>
    procedure TreeCollapsed(Sender: TObject; Node: TTreeNode);
    /// <summary>Warnungen in der Warnfarbe, passende Abhängigkeiten und „Nicht aufnehmen“ grau.</summary>
    procedure TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Das Ziehen beginnt: Kennung der Stände merken.</summary>
    procedure TreeStartDrag(Sender: TObject; var DragObject: TDragObject);
    /// <summary>Annehmen, was der Baum selbst zieht, solange er dieselben Stände zeigt.</summary>
    procedure TreeDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState; var Accept: Boolean);
    /// <summary>Losgelassen: Ziel ist die Gruppe der Zeile unter der Maus.</summary>
    procedure TreeDragDrop(Sender, Source: TObject; X, Y: Integer);
    /// <summary>Rechtsklick wählt die Zeile darunter, wenn sie nicht schon gewählt ist.</summary>
    procedure TreeContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    /// <summary>Doppelklick auf einen Block.</summary>
    procedure TreeDblClick(Sender: TObject);
    /// <summary>Enter: Block öffnen, Gruppe auf- oder zuklappen.</summary>
    procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public const
    /// <summary>Bis zu so vielen Zeilen sind anfangs alle Gruppen offen.</summary>
    cOpenRows = 40;
  public
    /// <summary>Hängt sich an ATree; Besitzer ist ATree.</summary>
    constructor Create(ATree: TTreeView; const AEvents: TAtlasCommitSplitTreeEvents); reintroduce;
    destructor Destroy; override;
    /// <summary>Zeilen zu AData zeigen; ACommits sind die angelegten Commits, nil davor.</summary>
    procedure Fill(const AData: TAtlasCommitSplitData; const ACommits: TArray<string>);
    /// <summary>Text der Gruppe AGroup nach AData erneuern, ohne neu aufzubauen.</summary>
    procedure UpdateGroup(const AData: TAtlasCommitSplitData; const ACommits: TArray<string>; AGroup: Integer);
    /// <summary>Nur die Gruppe AGroup auswählen.</summary>
    procedure SelectGroup(AGroup: Integer);
    /// <summary>Öffnet den gewählten Block; bei einer Gruppe nichts.</summary>
    procedure OpenSelected;
    /// <summary>AMenu unter der Zeile mit dem Fokus aufklappen, ohne Zeile oben links im Baum.</summary>
    procedure PopupAtCurrent(AMenu: TPopupMenu);
    /// <summary>Zeile mit dem Fokus; False ohne.</summary>
    function Current(out ARow: TAtlasSplitRow): Boolean;
    /// <summary>Gewählte Zeilen.</summary>
    function SelectedRows: TArray<TAtlasSplitRow>;
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Theme.Service;

/// <summary>Erster Block von ARow; -1 ohne.</summary>
function FirstBlock(const ARow: TAtlasSplitRow): Integer;
begin
  Result := -1;
  if ARow.Blocks <> nil then
  begin
    Result := ARow.Blocks[0];
  end;
end;

/// <summary>Steht ABlock in ARow?</summary>
function HasBlock(const ARow: TAtlasSplitRow; ABlock: Integer): Boolean;
var
  mBlock: Integer;
begin
  Result := False;
  for mBlock in ARow.Blocks do
  begin
    Result := Result or (mBlock = ABlock);
  end;
end;

/// <summary>Ist ANew dieselbe Zeile wie AOld vor dem Neuaufbau? Gruppen erkennt ihr erster Block, denn beim Verschieben
/// ändern sich Nummer und Titel.</summary>
function SameRow(const ANew, AOld: TAtlasSplitRow): Boolean;
begin
  Result := (ANew.Kind = AOld.Kind) and (ANew.Kind <> TAtlasSplitRowKind.Need) and HasBlock(ANew, FirstBlock(AOld));
end;

{ TAtlasCommitSplitTree }

constructor TAtlasCommitSplitTree.Create(ATree: TTreeView; const AEvents: TAtlasCommitSplitTreeEvents);
begin
  inherited Create(ATree);
  FTree := ATree;
  FEvents := AEvents;
  FOpen := TDictionary<string, Boolean>.Create;
  FTree.ReadOnly := True;
  FTree.RowSelect := True;
  FTree.HideSelection := False;
  FTree.MultiSelect := True;
  FTree.MultiSelectStyle := [msControlSelect, msShiftSelect];
  FTree.DragMode := dmAutomatic;
  FTree.OnChange := TreeChange;
  FTree.OnExpanded := TreeExpanded;
  FTree.OnCollapsed := TreeCollapsed;
  FTree.OnCustomDrawItem := TreeCustomDrawItem;
  FTree.OnStartDrag := TreeStartDrag;
  FTree.OnDragOver := TreeDragOver;
  FTree.OnDragDrop := TreeDragDrop;
  FTree.OnContextPopup := TreeContextPopup;
  FTree.OnDblClick := TreeDblClick;
  FTree.OnKeyDown := TreeKeyDown;
end;

destructor TAtlasCommitSplitTree.Destroy;
begin
  FTree.OnChange := nil;
  FTree.OnExpanded := nil;
  FTree.OnCollapsed := nil;
  FTree.OnCustomDrawItem := nil;
  FTree.OnStartDrag := nil;
  FTree.OnDragOver := nil;
  FTree.OnDragDrop := nil;
  FTree.OnContextPopup := nil;
  FTree.OnDblClick := nil;
  FTree.OnKeyDown := nil;
  FreeAndNil(FOpen);
  inherited Destroy;
end;

function TAtlasCommitSplitTree.AddNodes: TArray<TTreeNode>;
var
  mIndex: Integer;
  mParent: TTreeNode;
begin
  Result := nil;
  SetLength(Result, Length(FRows));
  mParent := nil;
  for mIndex := 0 to High(FRows) do
  begin
    if FRows[mIndex].Kind = TAtlasSplitRowKind.Group then
    begin
      mParent := FTree.Items.AddObject(nil, FRows[mIndex].Text, Pointer(NativeInt(mIndex)));
      Result[mIndex] := mParent;
    end
    else
    begin
      Result[mIndex] := FTree.Items.AddChildObject(mParent, FRows[mIndex].Text, Pointer(NativeInt(mIndex)));
    end;
  end;
end;

procedure TAtlasCommitSplitTree.OpenGroups(const ANodes: TArray<TTreeNode>);
var
  mIndex, mGroup: Integer;
  mWanted: TArray<Boolean>;
  mOpen: Boolean;
begin
  mWanted := nil;
  SetLength(mWanted, Length(FRows));
  mGroup := 0;
  for mIndex := 0 to High(FRows) do
  begin
    if FRows[mIndex].Kind = TAtlasSplitRowKind.Group then
    begin
      mGroup := mIndex;
      mWanted[mIndex] := (mIndex = 0) or (Length(FRows) <= cOpenRows);
      if FOpen.TryGetValue(FTitles[mIndex], mOpen) then
      begin
        mWanted[mIndex] := mOpen;
      end;
    end
    else if FRows[mIndex].Warning then
    begin
      mWanted[mGroup] := True;
    end;
  end;
  for mIndex := 0 to High(FRows) do
  begin
    if mWanted[mIndex] then
    begin
      ANodes[mIndex].Expand(False);
    end;
  end;
end;

procedure TAtlasCommitSplitTree.Restore(const ANodes: TArray<TTreeNode>; const AOld: TArray<TAtlasSplitRow>);
var
  mIndex: Integer;
  mOld: TAtlasSplitRow;
  mNodes: TArray<TTreeNode>;
begin
  mNodes := nil;
  for mOld in AOld do
  begin
    for mIndex := 0 to High(FRows) do
    begin
      if SameRow(FRows[mIndex], mOld) then
      begin
        mNodes := mNodes + [ANodes[mIndex]];
        Break;
      end;
    end;
  end;
  if (mNodes = nil) and (ANodes <> nil) then
  begin
    mNodes := TArray<TTreeNode>.Create(ANodes[0]);
  end;
  if mNodes <> nil then
  begin
    FTree.Select(mNodes);
    mNodes[0].Focused := True;
    mNodes[0].MakeVisible;
  end;
end;

procedure TAtlasCommitSplitTree.Fill(const AData: TAtlasCommitSplitData; const ACommits: TArray<string>);
var
  mOld: TArray<TAtlasSplitRow>;
  mNodes: TArray<TTreeNode>;
  mIndex: Integer;
begin
  FTree.HandleNeeded;
  mOld := nil;
  if FStamp = AData.Stamp then
  begin
    mOld := SelectedRows;
  end;
  FFilling := True;
  FTree.Items.BeginUpdate;
  try
    FTree.Items.Clear;
    FStamp := AData.Stamp;
    FRows := TAtlasCommitSplitCells.Rows(AData, ACommits);
    FTitles := nil;
    SetLength(FTitles, Length(FRows));
    for mIndex := 0 to High(FRows) do
    begin
      if (FRows[mIndex].Kind = TAtlasSplitRowKind.Group) and (FRows[mIndex].Group <> cAtlasSplitSkipped) then
      begin
        FTitles[mIndex] := AData.Groups[FRows[mIndex].Group].Title;
      end;
    end;
    mNodes := AddNodes;
    OpenGroups(mNodes);
    Restore(mNodes, mOld);
  finally
    FTree.Items.EndUpdate;
    FFilling := False;
  end;
end;

procedure TAtlasCommitSplitTree.UpdateGroup(const AData: TAtlasCommitSplitData; const ACommits: TArray<string>;
  AGroup: Integer);
var
  mNode: TTreeNode;
  mRow: Integer;
  mNew: TAtlasSplitRow;
begin
  if not FTree.HandleAllocated then
  begin
    Exit;
  end;
  for mNew in TAtlasCommitSplitCells.Rows(AData, ACommits) do
  begin
    if (mNew.Kind <> TAtlasSplitRowKind.Group) or (mNew.Group <> AGroup) then
    begin
      Continue;
    end;
    mNode := FTree.Items.GetFirstNode;
    while mNode <> nil do
    begin
      mRow := RowOf(mNode);
      if (mRow >= 0) and (FRows[mRow].Group = AGroup) then
      begin
        FRows[mRow] := mNew;
        FTitles[mRow] := AData.Groups[AGroup].Title;
        mNode.Text := mNew.Text;
      end;
      mNode := mNode.GetNextSibling;
    end;
  end;
end;

procedure TAtlasCommitSplitTree.SelectGroup(AGroup: Integer);
var
  mNode: TTreeNode;
begin
  if not FTree.HandleAllocated then
  begin
    Exit;
  end;
  mNode := FTree.Items.GetFirstNode;
  while mNode <> nil do
  begin
    if FRows[RowOf(mNode)].Group = AGroup then
    begin
      FTree.Select(mNode);
      mNode.Focused := True;
      mNode.MakeVisible;
      TreeChange(FTree, mNode);
      Exit;
    end;
    mNode := mNode.GetNextSibling;
  end;
end;

procedure TAtlasCommitSplitTree.OpenSelected;
var
  mRow: TAtlasSplitRow;
begin
  if Current(mRow) and (mRow.Kind = TAtlasSplitRowKind.Block) and Assigned(FEvents.Opened) then
  begin
    FEvents.Opened(mRow.Blocks[0]);
  end;
end;

procedure TAtlasCommitSplitTree.PopupAtCurrent(AMenu: TPopupMenu);
var
  mPoint: TPoint;
  mRect: TRect;
begin
  mPoint := TPoint.Create(0, 0);
  if FTree.HandleAllocated and (FTree.Selected <> nil) then
  begin
    mRect := FTree.Selected.DisplayRect(True);
    mPoint := TPoint.Create(mRect.Left, mRect.Bottom);
  end;
  mPoint := FTree.ClientToScreen(mPoint);
  AMenu.Popup(mPoint.X, mPoint.Y);
end;

function TAtlasCommitSplitTree.RowOf(ANode: TTreeNode): Integer;
begin
  Result := TAtlasControls.RowIndex(ANode, Length(FRows));
end;

function TAtlasCommitSplitTree.SelectedRows: TArray<TAtlasSplitRow>;
var
  mIndex, mRow: Integer;
begin
  Result := nil;
  if not FTree.HandleAllocated then
  begin
    Exit;
  end;
  for mIndex := 0 to Integer(FTree.SelectionCount) - 1 do
  begin
    mRow := RowOf(FTree.Selections[mIndex]);
    if mRow >= 0 then
    begin
      Result := Result + [FRows[mRow]];
    end;
  end;
end;

function TAtlasCommitSplitTree.Current(out ARow: TAtlasSplitRow): Boolean;
var
  mRow: Integer;
begin
  mRow := -1;
  if FTree.HandleAllocated then
  begin
    mRow := RowOf(FTree.Selected);
  end;
  Result := mRow >= 0;
  ARow := Default(TAtlasSplitRow);
  if Result then
  begin
    ARow := FRows[mRow];
  end;
end;

procedure TAtlasCommitSplitTree.TreeChange(Sender: TObject; Node: TTreeNode);
begin
  if not FFilling and Assigned(FEvents.Changed) then
  begin
    FEvents.Changed();
  end;
end;

procedure TAtlasCommitSplitTree.TreeExpanded(Sender: TObject; Node: TTreeNode);
begin
  if not FFilling and (RowOf(Node) >= 0) then
  begin
    FOpen.AddOrSetValue(FTitles[RowOf(Node)], True);
  end;
end;

procedure TAtlasCommitSplitTree.TreeCollapsed(Sender: TObject; Node: TTreeNode);
begin
  if not FFilling and (RowOf(Node) >= 0) then
  begin
    FOpen.AddOrSetValue(FTitles[RowOf(Node)], False);
  end;
end;

procedure TAtlasCommitSplitTree.TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
  var DefaultDraw: Boolean);
var
  mRow: Integer;
  mGray: Boolean;
begin
  DefaultDraw := True;
  mRow := RowOf(Node);
  mGray := (mRow >= 0) and ((FRows[mRow].Kind = TAtlasSplitRowKind.Need) or
    (FRows[mRow].Group = cAtlasSplitSkipped));
  // Fläche und Schrift über den Stil: Systemfarben auf der Canvas wären im dunklen IDE-Thema hell.
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, Node.Selected, mGray);
  if (mRow >= 0) and FRows[mRow].Warning and not Node.Selected then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  end;
end;

procedure TAtlasCommitSplitTree.TreeStartDrag(Sender: TObject; var DragObject: TDragObject);
begin
  FDragStamp := FStamp;
end;

procedure TAtlasCommitSplitTree.TreeDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState;
  var Accept: Boolean);
begin
  Accept := (Source = FTree) and (FDragStamp = FStamp) and (RowOf(FTree.GetNodeAt(X, Y)) >= 0);
end;

procedure TAtlasCommitSplitTree.TreeDragDrop(Sender, Source: TObject; X, Y: Integer);
var
  mRow: Integer;
begin
  mRow := RowOf(FTree.GetNodeAt(X, Y));
  if (mRow >= 0) and (FDragStamp = FStamp) and Assigned(FEvents.Dropped) then
  begin
    FEvents.Dropped(FRows[mRow].Group);
  end;
end;

procedure TAtlasCommitSplitTree.TreeContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
var
  mNode: TTreeNode;
begin
  mNode := FTree.GetNodeAt(MousePos.X, MousePos.Y);
  if (mNode <> nil) and not mNode.Selected then
  begin
    FTree.Select(mNode);
    mNode.Focused := True;
    TreeChange(FTree, mNode);
  end;
end;

procedure TAtlasCommitSplitTree.TreeDblClick(Sender: TObject);
begin
  OpenSelected;
end;

procedure TAtlasCommitSplitTree.TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mRow: TAtlasSplitRow;
begin
  if not Current(mRow) then
  begin
    Exit;
  end;
  TAtlasControls.ReturnKey(Key,
    procedure
    begin
      if mRow.Kind = TAtlasSplitRowKind.Group then
      begin
        FTree.Selected.Expanded := not FTree.Selected.Expanded;
      end
      else
      begin
        OpenSelected;
      end;
    end);
end;

end.
