/// <summary>Baum des Fensters „Atlas-Vergleich“ (#2055): Units, Klassen und ihre Mitglieder mit Zustand.</summary>
/// <remarks>
/// Zeigt die Zeilen aus TAtlasUnitCompareView; Data eines Knotens ist der Index seiner Zeile. Beim Neuaufbau (Filter,
/// Aktualisieren, die nächste Unit eines Branchs ist verglichen) bleiben Auswahl, Aufklappzustand und Bildlauf über den
/// Schlüssel der Zeile. Hat noch niemand gewählt, steht die Auswahl auf der ersten Änderung. Von mehreren Units ist
/// anfangs nur die erste offen. Der Baum braucht zum Füllen ein Fenster.</remarks>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Tree;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.ComCtrls,
  Atlas.IDE.VersionControl.UnitCompare.Contract,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Cells;

type
  /// <summary>Was der Baum meldet.</summary>
  TAtlasUnitCompareTreeEvents = record
    /// <summary>Andere Auswahl.</summary>
    Changed: TProc;
    /// <summary>Doppelklick oder Enter auf einer Zeile ohne Unterzeilen.</summary>
    Opened: TProc;
  end;

  /// <summary>Füllt den Baum und liest seine Auswahl; gehört dem Baum.</summary>
  /// <remarks>Jede Zeile hat einen Knoten, in derselben Reihenfolge: Items[n] ist der Knoten der Zeile n.</remarks>
  TAtlasUnitCompareTree = class(TComponent)
  private
    FTree: TTreeView;
    FEvents: TAtlasUnitCompareTreeEvents;
    /// <summary>Gezeigte Zeilen.</summary>
    FRows: TArray<TAtlasCompareRow>;
    /// <summary>Schlüssel und Farbton je Zeile.</summary>
    FKeys: TArray<string>;
    FTones: TArray<TAtlasCompareTone>;
    /// <summary>Kennung des gezeigten Vergleichs.</summary>
    FStamp: string;
    /// <summary>Vom Benutzer auf- oder zugeklappte Zeilen nach Schlüssel.</summary>
    FOpen: TDictionary<string, Boolean>;
    /// <summary>Der Baum wird gefüllt; Ereignisse zählen nicht.</summary>
    FFilling: Boolean;
    /// <summary>Der Benutzer hat selbst gewählt.</summary>
    FTouched: Boolean;
    /// <summary>Der Benutzer hat geblättert.</summary>
    FScrolled: Boolean;
    /// <summary>Schlüssel der obersten Zeile nach dem letzten Füllen; steht dort eine andere, hat der Benutzer
    /// geblättert.</summary>
    FTopKey: string;
    /// <summary>Zeilen, Schlüssel und Farbtöne aus AView übernehmen.</summary>
    procedure TakeRows(const AView: TAtlasUnitCompareView);
    /// <summary>Knoten der Zeile ARow in ANodes wählen; -1: FirstRow.</summary>
    procedure ShowRow(const ANodes: TArray<TTreeNode>; ARow: Integer);
    /// <summary>Knoten zu FRows mit den Texten aus AView anlegen.</summary>
    function AddNodes(const AView: TAtlasUnitCompareView): TArray<TTreeNode>;
    /// <summary>Zeilen auf- und zuklappen.</summary>
    procedure OpenNodes(const ANodes: TArray<TTreeNode>);
    /// <summary>Zeile mit dem Schlüssel AKey; -1 ohne.</summary>
    function RowWithKey(const AKey: string): Integer;
    /// <summary>Erste Änderung, sonst die erste Zeile.</summary>
    function FirstRow: Integer;
    /// <summary>Schlüssel der Zeile zu ANode; '' ohne.</summary>
    function KeyOf(ANode: TTreeNode): string;
    /// <summary>Index der Zeile zu ANode; -1 ohne.</summary>
    function RowOf(ANode: TTreeNode): Integer;
    /// <summary>Ist die Zeile ARow eine Änderung, zu der F7 und F8 springen?</summary>
    function IsChange(ARow: Integer): Boolean;
    /// <summary>ANode allein wählen und zeigen.</summary>
    procedure Select(ANode: TTreeNode);
    /// <summary>Auf- oder zugeklappt: merken.</summary>
    procedure Remember(ANode: TTreeNode; AOpen: Boolean);
    /// <summary>Andere Auswahl melden.</summary>
    procedure TreeChange(Sender: TObject; Node: TTreeNode);
    /// <summary>Aufgeklappt.</summary>
    procedure TreeExpanded(Sender: TObject; Node: TTreeNode);
    /// <summary>Zugeklappt.</summary>
    procedure TreeCollapsed(Sender: TObject; Node: TTreeNode);
    /// <summary>Farbe nach Zustand: Gleiches und Verschobenes grau, Geändertes, Neues und Entfallenes farbig.</summary>
    procedure TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Rechtsklick wählt die Zeile darunter.</summary>
    procedure TreeContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    /// <summary>Doppelklick.</summary>
    procedure TreeDblClick(Sender: TObject);
    /// <summary>Enter: zur Stelle, bei einer Zeile mit Unterzeilen auf- oder zuklappen.</summary>
    procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    /// <summary>Hängt sich an ATree; Besitzer ist ATree.</summary>
    constructor Create(ATree: TTreeView; const AEvents: TAtlasUnitCompareTreeEvents); reintroduce;
    destructor Destroy; override;
    /// <summary>Zeilen von AView zeigen.</summary>
    procedure Fill(const AView: TAtlasUnitCompareView);
    /// <summary>Zeile mit dem Fokus; False ohne.</summary>
    function Current(out ARow: TAtlasCompareRow): Boolean;
    /// <summary>Zur nächsten (ADelta 1) bzw. vorigen (-1) Änderung; False ohne.</summary>
    function Step(ADelta: Integer): Boolean;
  end;

implementation

uses
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Theme.Service;

{ TAtlasUnitCompareTree }

constructor TAtlasUnitCompareTree.Create(ATree: TTreeView; const AEvents: TAtlasUnitCompareTreeEvents);
begin
  inherited Create(ATree);
  FTree := ATree;
  FEvents := AEvents;
  FOpen := TDictionary<string, Boolean>.Create;
  FTree.ReadOnly := True;
  FTree.RowSelect := True;
  FTree.HideSelection := False;
  FTree.OnChange := TreeChange;
  FTree.OnExpanded := TreeExpanded;
  FTree.OnCollapsed := TreeCollapsed;
  FTree.OnCustomDrawItem := TreeCustomDrawItem;
  FTree.OnContextPopup := TreeContextPopup;
  FTree.OnDblClick := TreeDblClick;
  FTree.OnKeyDown := TreeKeyDown;
end;

destructor TAtlasUnitCompareTree.Destroy;
begin
  FTree.OnChange := nil;
  FTree.OnExpanded := nil;
  FTree.OnCollapsed := nil;
  FTree.OnCustomDrawItem := nil;
  FTree.OnContextPopup := nil;
  FTree.OnDblClick := nil;
  FTree.OnKeyDown := nil;
  FreeAndNil(FOpen);
  inherited Destroy;
end;

function TAtlasUnitCompareTree.AddNodes(const AView: TAtlasUnitCompareView): TArray<TTreeNode>;
var
  mIndex, mLevel: Integer;
  mParents: TArray<TTreeNode>;
  mParent: TTreeNode;
begin
  Result := nil;
  SetLength(Result, Length(FRows));
  mParents := nil;
  for mIndex := 0 to High(FRows) do
  begin
    mLevel := FRows[mIndex].Level;
    if mLevel > High(mParents) then
    begin
      SetLength(mParents, mLevel + 1);
    end;
    mParent := nil;
    if mLevel > 0 then
    begin
      mParent := mParents[mLevel - 1];
    end;
    Result[mIndex] := FTree.Items.AddChildObject(mParent, TAtlasUnitCompareCells.RowText(AView, FRows[mIndex]),
      Pointer(NativeInt(mIndex)));
    mParents[mLevel] := Result[mIndex];
  end;
end;

procedure TAtlasUnitCompareTree.OpenNodes(const ANodes: TArray<TTreeNode>);
var
  mIndex: Integer;
  mOpen, mKnown: Boolean;
begin
  for mIndex := 0 to High(FRows) do
  begin
    mOpen := (FRows[mIndex].Kind <> TAtlasCompareRowKind.UnitRow) or (FRows[mIndex].UnitIndex = 0);
    if FOpen.TryGetValue(FKeys[mIndex], mKnown) then
    begin
      mOpen := mKnown;
    end;
    if mOpen and ANodes[mIndex].HasChildren then
    begin
      ANodes[mIndex].Expand(False);
    end;
  end;
end;

function TAtlasUnitCompareTree.RowWithKey(const AKey: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := High(FKeys) downto 0 do
  begin
    if FKeys[mIndex] = AKey then
    begin
      Result := mIndex;
    end;
  end;
end;

function TAtlasUnitCompareTree.FirstRow: Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := High(FRows) downto 0 do
  begin
    if IsChange(mIndex) then
    begin
      Result := mIndex;
    end;
  end;
end;

procedure TAtlasUnitCompareTree.ShowRow(const ANodes: TArray<TTreeNode>; ARow: Integer);
begin
  if ANodes = nil then
  begin
    Exit;
  end;
  if ARow >= 0 then
  begin
    Select(ANodes[ARow]);
  end
  else
  begin
    Select(ANodes[FirstRow]);
  end;
end;

function TAtlasUnitCompareTree.KeyOf(ANode: TTreeNode): string;
begin
  Result := '';
  if RowOf(ANode) >= 0 then
  begin
    Result := FKeys[RowOf(ANode)];
  end;
end;

procedure TAtlasUnitCompareTree.TakeRows(const AView: TAtlasUnitCompareView);
var
  mIndex: Integer;
begin
  FRows := AView.Rows;
  FKeys := nil;
  SetLength(FKeys, Length(FRows));
  FTones := nil;
  SetLength(FTones, Length(FRows));
  for mIndex := 0 to High(FRows) do
  begin
    FKeys[mIndex] := TAtlasUnitCompareCells.RowKey(AView, FRows[mIndex]);
    FTones[mIndex] := TAtlasUnitCompareCells.RowTone(AView, FRows[mIndex]);
  end;
end;

procedure TAtlasUnitCompareTree.Fill(const AView: TAtlasUnitCompareView);
var
  mSelected, mTop: string;
  mNodes: TArray<TTreeNode>;
begin
  FTree.HandleNeeded;
  mSelected := '';
  mTop := KeyOf(FTree.TopItem);
  if FStamp <> AView.Stamp then
  begin
    FTouched := False;
    FScrolled := False;
    FOpen.Clear;
    FStamp := AView.Stamp;
  end
  else
  begin
    FScrolled := FScrolled or (mTop <> FTopKey);
  end;
  if FTouched then
  begin
    mSelected := KeyOf(FTree.Selected);
  end
  else if not FScrolled then
  begin
    // Weder gewählt noch geblättert: Der Baum zeigt die erste Änderung.
    mTop := '';
  end;
  FFilling := True;
  FTree.Items.BeginUpdate;
  try
    FTree.Items.Clear;
    TakeRows(AView);
    mNodes := AddNodes(AView);
    OpenNodes(mNodes);
  finally
    FTree.Items.EndUpdate;
  end;
  try
    ShowRow(mNodes, RowWithKey(mSelected));
    if RowWithKey(mTop) >= 0 then
    begin
      FTree.TopItem := mNodes[RowWithKey(mTop)];
    end;
    FTopKey := KeyOf(FTree.TopItem);
  finally
    FFilling := False;
  end;
end;

function TAtlasUnitCompareTree.RowOf(ANode: TTreeNode): Integer;
begin
  Result := TAtlasControls.RowIndex(ANode, Length(FRows));
end;

function TAtlasUnitCompareTree.IsChange(ARow: Integer): Boolean;
begin
  Result := FTones[ARow] in [TAtlasCompareTone.Changed, TAtlasCompareTone.Fresh, TAtlasCompareTone.Gone];
end;

procedure TAtlasUnitCompareTree.Select(ANode: TTreeNode);
begin
  FTree.Selected := ANode;
  ANode.MakeVisible;
end;

function TAtlasUnitCompareTree.Current(out ARow: TAtlasCompareRow): Boolean;
var
  mRow: Integer;
begin
  mRow := -1;
  if FTree.HandleAllocated then
  begin
    mRow := RowOf(FTree.Selected);
  end;
  Result := mRow >= 0;
  ARow := Default(TAtlasCompareRow);
  if Result then
  begin
    ARow := FRows[mRow];
  end;
end;

function TAtlasUnitCompareTree.Step(ADelta: Integer): Boolean;
var
  mRow: Integer;
begin
  Result := False;
  if not FTree.HandleAllocated then
  begin
    Exit;
  end;
  mRow := RowOf(FTree.Selected) + ADelta;
  while not Result and (mRow >= 0) and (mRow <= High(FRows)) do
  begin
    Result := IsChange(mRow);
    if not Result then
    begin
      Inc(mRow, ADelta);
    end;
  end;
  if Result then
  begin
    Select(FTree.Items[mRow]);
  end;
end;

procedure TAtlasUnitCompareTree.Remember(ANode: TTreeNode; AOpen: Boolean);
begin
  if not FFilling and (RowOf(ANode) >= 0) then
  begin
    FOpen.AddOrSetValue(FKeys[RowOf(ANode)], AOpen);
  end;
end;

procedure TAtlasUnitCompareTree.TreeChange(Sender: TObject; Node: TTreeNode);
begin
  if FFilling then
  begin
    Exit;
  end;
  FTouched := True;
  if Assigned(FEvents.Changed) then
  begin
    FEvents.Changed();
  end;
end;

procedure TAtlasUnitCompareTree.TreeExpanded(Sender: TObject; Node: TTreeNode);
begin
  Remember(Node, True);
end;

procedure TAtlasUnitCompareTree.TreeCollapsed(Sender: TObject; Node: TTreeNode);
begin
  Remember(Node, False);
end;

procedure TAtlasUnitCompareTree.TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
  var DefaultDraw: Boolean);
const
  cSignals: array[TAtlasCompareTone.Changed..TAtlasCompareTone.Gone] of TAtlasSignalKind = (TAtlasSignalKind.Warn,
    TAtlasSignalKind.Ok, TAtlasSignalKind.Error);
var
  mRow: Integer;
begin
  DefaultDraw := True;
  mRow := RowOf(Node);
  // Fläche und Schrift über den Stil: Systemfarben auf der Canvas wären im dunklen IDE-Thema hell.
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, Node.Selected,
    (mRow >= 0) and (FTones[mRow] = TAtlasCompareTone.Quiet));
  if (mRow >= 0) and not Node.Selected and IsChange(mRow) then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(cSignals[FTones[mRow]]);
  end;
end;

procedure TAtlasUnitCompareTree.TreeContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
var
  mNode: TTreeNode;
begin
  mNode := FTree.GetNodeAt(MousePos.X, MousePos.Y);
  if mNode <> nil then
  begin
    FTree.Selected := mNode;
  end;
end;

procedure TAtlasUnitCompareTree.TreeDblClick(Sender: TObject);
begin
  if (FTree.Selected <> nil) and not FTree.Selected.HasChildren and Assigned(FEvents.Opened) then
  begin
    FEvents.Opened();
  end;
end;

procedure TAtlasUnitCompareTree.TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if FTree.Selected = nil then
  begin
    Exit;
  end;
  TAtlasControls.ReturnKey(Key,
    procedure
    begin
      if FTree.Selected.HasChildren then
      begin
        FTree.Selected.Expanded := not FTree.Selected.Expanded;
      end
      else
      begin
        TreeDblClick(FTree);
      end;
    end);
end;

end.
