/// <summary>Füllen des Baums im Fenster „Atlas-Selbsttest“; Auswahl, Fokus und Aufklappzustand bleiben beim Neuaufbau
/// erhalten.</summary>
/// <remarks>
/// Füllen des Baums im Fenster „Atlas-Selbsttest“ (#3638): Aus den Szenarien, ihren Ergebnissen und den Filtern
/// entstehen die Zeilen (TAtlasSelfTestTree), aus den Zeilen die Knoten. Beim Neuaufbau bleiben Auswahl, Fokus und
/// Aufklappzustand der Bereiche erhalten; was der Benutzer auf- oder zugeklappt hat, merkt sich der Baum je Bereich.
/// Data eines Knotens ist der Index seiner Zeile. Der Baum braucht dazu ein Fenster.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.TreeFill;

interface

uses
  System.Classes,
  System.Generics.Collections,
  Vcl.ComCtrls,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Tree;

type
  TAtlasSelfTestTreeFill = class(TComponent)
  private
    FTree: TTreeView;
    FAreaState: TDictionary<string, Boolean>;
    FScenarios: TArray<TAtlasScenario>;
    FResults: TArray<TAtlasScenarioResult>;
    /// <summary>Zeilen nach den Filtern und Zeilen, die der Baum gerade zeigt (Data der Knoten indiziert sie).
    /// </summary>
    FRows: TArray<TAtlasSelfTestRow>;
    FTreeRows: TArray<TAtlasSelfTestRow>;
    FFilling: Boolean;
    procedure AddItems(out AItems: TArray<TTreeNode>);
    function AreaExpanded(const ARow: TAtlasSelfTestRow): Boolean;
    /// <summary>Nach dem Neuaufbau: Bereiche wie zuvor aufklappen, Szenarien ASelected wieder auswählen und AFocused
    /// fokussieren.</summary>
    procedure Restore(const AItems: TArray<TTreeNode>; const ASelected: TArray<Integer>; AFocused: Integer);
  public
    /// <summary>Füllt ATree; Besitzer ist ATree.</summary>
    constructor Create(ATree: TTreeView); reintroduce;
    destructor Destroy; override;
    /// <summary>Neuer Stand: Szenarien und Ergebnisse (gleicher Index) mit den Filtern „nur fehlgeschlagene“ und
    /// Suchtext; der Baum ändert sich erst mit Fill.</summary>
    procedure SetModel(const AScenarios: TArray<TAtlasScenario>; const AResults: TArray<TAtlasScenarioResult>;
      AOnlyFailed: Boolean; const ASearch: string);
    /// <summary>Baum neu füllen (braucht das Fenster).</summary>
    procedure Fill;
    /// <summary>Zeile des Knotens; -1 ohne Knoten oder bei einem Knoten, den der Baum nicht (mehr) kennt.</summary>
    function RowOf(ANode: TTreeNode): Integer;
    /// <summary>Index des Szenarios des Knotens; -1 bei einem Bereich oder ohne.</summary>
    function ScenarioOf(ANode: TTreeNode): Integer;
    /// <summary>Ist der Knoten ein Bereich?</summary>
    function IsArea(ANode: TTreeNode): Boolean;
    /// <summary>Zeit rechts in der Zeile des Knotens; leer ohne Zeit.</summary>
    function TimeText(ANode: TTreeNode): string;
    /// <summary>Merkt, dass der Benutzer den Bereich des Knotens auf- oder zugeklappt hat.</summary>
    procedure Remember(ANode: TTreeNode; AExpanded: Boolean);
    /// <summary>Indizes der gewählten Szenarien (bei einem Bereich die gezeigten darunter), ohne doppelte.</summary>
    function SelectedScenarios: TArray<Integer>;
    /// <summary>Index des Szenarios mit dem Fokus; -1 bei einem Bereich oder ohne.</summary>
    function FocusedScenario: Integer;
    /// <summary>Zeigt der Baum (nach den Filtern) etwas?</summary>
    function HasRows: Boolean;
    /// <summary>Zahl der Szenarien vor den Filtern.</summary>
    function ScenarioCount: Integer;
    /// <summary>Der Baum wird gerade gefüllt: Ereignisse der Knoten übergehen.</summary>
    property Filling: Boolean read FFilling;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasSelfTestTreeFill }

constructor TAtlasSelfTestTreeFill.Create(ATree: TTreeView);
begin
  inherited Create(ATree);
  FTree := ATree;
  FAreaState := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasSelfTestTreeFill.Destroy;
begin
  FreeAndNil(FAreaState);
  inherited Destroy;
end;

procedure TAtlasSelfTestTreeFill.SetModel(const AScenarios: TArray<TAtlasScenario>;
  const AResults: TArray<TAtlasScenarioResult>; AOnlyFailed: Boolean; const ASearch: string);
begin
  FScenarios := AScenarios;
  FResults := AResults;
  FRows := TAtlasSelfTestTree.Build(FScenarios, FResults, AOnlyFailed, ASearch);
end;

function TAtlasSelfTestTreeFill.HasRows: Boolean;
begin
  Result := Length(FRows) > 0;
end;

function TAtlasSelfTestTreeFill.ScenarioCount: Integer;
begin
  Result := Length(FScenarios);
end;

/// <summary>Knoten zu FRows anlegen; Data eines Knotens ist der Index seiner Zeile.</summary>
procedure TAtlasSelfTestTreeFill.AddItems(out AItems: TArray<TTreeNode>);
var
  mIndex, mParentRow: Integer;
  mItem: TTreeNode;
  mText: string;
begin
  AItems := nil;
  SetLength(AItems, Length(FRows));
  for mIndex := 0 to High(FRows) do
  begin
    mParentRow := FRows[mIndex].Parent;
    mText := TAtlasSelfTestTree.RowText(FRows[mIndex], FScenarios);
    if (mParentRow >= 0) and (mParentRow < mIndex) then
    begin
      mItem := FTree.Items.AddChildObject(AItems[mParentRow], mText, Pointer(NativeInt(mIndex)));
    end
    else
    begin
      mItem := FTree.Items.AddObject(nil, mText, Pointer(NativeInt(mIndex)));
    end;
    mItem.ImageIndex := Ord(FRows[mIndex].Outcome);
    mItem.SelectedIndex := mItem.ImageIndex;
    AItems[mIndex] := mItem;
  end;
end;

/// <summary>Bereich mit Fehlschlag oder Lauf offen, sonst wie zuletzt vom Benutzer gewählt, sonst nach der
/// Vorgabe der Zeile (bei sehr vielen Szenarien nur Bereiche mit Fehlschlag oder Lauf).</summary>
function TAtlasSelfTestTreeFill.AreaExpanded(const ARow: TAtlasSelfTestRow): Boolean;
var
  mState: Boolean;
begin
  if TAtlasSelfTestTree.IsFailure(ARow.Outcome) or (ARow.Outcome = TAtlasScenarioOutcome.Running) then
  begin
    Result := True;
  end
  else if FAreaState.TryGetValue(ARow.Area, mState) then
  begin
    Result := mState;
  end
  else
  begin
    Result := ARow.Expanded;
  end;
end;

procedure TAtlasSelfTestTreeFill.Restore(const AItems: TArray<TTreeNode>; const ASelected: TArray<Integer>;
  AFocused: Integer);
var
  mIndex, mRow: Integer;
  mScenario: Integer;
begin
  for mIndex := 0 to High(FRows) do
  begin
    if (FRows[mIndex].Kind = TAtlasSelfTestRowKind.Area) and AreaExpanded(FRows[mIndex]) then
    begin
      AItems[mIndex].Expand(False);
    end;
  end;
  for mScenario in ASelected do
  begin
    mRow := TAtlasSelfTestTree.RowOf(FRows, mScenario);
    if mRow >= 0 then
    begin
      AItems[mRow].Selected := True;
    end;
  end;
  mRow := TAtlasSelfTestTree.RowOf(FRows, AFocused);
  if mRow >= 0 then
  begin
    AItems[mRow].Focused := True;
  end;
end;

procedure TAtlasSelfTestTreeFill.Fill;
var
  mItems: TArray<TTreeNode>;
  mSelected: TArray<Integer>;
  mFocused: Integer;
begin
  FTree.HandleNeeded;
  // Auswahl über die Szenarien des Modells behalten (die Knoten zeigen noch auf die alten Zeilen).
  mSelected := SelectedScenarios;
  mFocused := FocusedScenario;
  FFilling := True;
  FTree.Items.BeginUpdate;
  try
    FTree.Items.Clear;
    AddItems(mItems);
    FTreeRows := FRows;
    Restore(mItems, mSelected, mFocused);
  finally
    FTree.Items.EndUpdate;
    FFilling := False;
  end;
end;

function TAtlasSelfTestTreeFill.RowOf(ANode: TTreeNode): Integer;
begin
  Result := -1;
  if ANode <> nil then
  begin
    Result := Integer(NativeInt(ANode.Data));
  end;
  if (Result < 0) or (Result > High(FTreeRows)) then
  begin
    Result := -1;
  end;
end;

function TAtlasSelfTestTreeFill.ScenarioOf(ANode: TTreeNode): Integer;
var
  mRow: Integer;
begin
  Result := -1;
  mRow := RowOf(ANode);
  if (mRow >= 0) and (FTreeRows[mRow].Kind = TAtlasSelfTestRowKind.Scenario) then
  begin
    Result := FTreeRows[mRow].Index;
  end;
end;

function TAtlasSelfTestTreeFill.IsArea(ANode: TTreeNode): Boolean;
var
  mRow: Integer;
begin
  mRow := RowOf(ANode);
  Result := (mRow >= 0) and (FTreeRows[mRow].Kind = TAtlasSelfTestRowKind.Area);
end;

function TAtlasSelfTestTreeFill.TimeText(ANode: TTreeNode): string;
var
  mRow: Integer;
begin
  Result := '';
  mRow := RowOf(ANode);
  if mRow >= 0 then
  begin
    Result := TAtlasSelfTestTree.TimeText(FTreeRows[mRow]);
  end;
end;

procedure TAtlasSelfTestTreeFill.Remember(ANode: TTreeNode; AExpanded: Boolean);
var
  mRow: Integer;
begin
  mRow := RowOf(ANode);
  if (not FFilling) and (FAreaState <> nil) and (mRow >= 0) and
    (FTreeRows[mRow].Kind = TAtlasSelfTestRowKind.Area) then
  begin
    FAreaState.AddOrSetValue(FTreeRows[mRow].Area, AExpanded);
  end;
end;

function TAtlasSelfTestTreeFill.SelectedScenarios: TArray<Integer>;
var
  mList: TList<Integer>;
  mSeen: THashSet<Integer>;
  mIndex, mScenario: Integer;
begin
  Result := nil;
  if not FTree.HandleAllocated then
  begin
    Exit;
  end;
  mList := TList<Integer>.Create;
  mSeen := THashSet<Integer>.Create;
  try
    for mIndex := 0 to Integer(FTree.SelectionCount) - 1 do
    begin
      for mScenario in TAtlasSelfTestTree.ScenariosOf(FTreeRows, RowOf(FTree.Selections[mIndex])) do
      begin
        if mSeen.Add(mScenario) then
        begin
          mList.Add(mScenario);
        end;
      end;
    end;
    Result := mList.ToArray;
  finally
    mSeen.Free;
    mList.Free;
  end;
end;

function TAtlasSelfTestTreeFill.FocusedScenario: Integer;
begin
  Result := -1;
  if FTree.HandleAllocated then
  begin
    Result := ScenarioOf(FTree.Selected);
  end;
end;

end.
