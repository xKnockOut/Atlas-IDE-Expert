/// <summary>MCP-Werkzeug für Unit-Abhängigkeiten (#64).</summary>
/// <remarks>
/// get_unit_dependencies: direkte uses einer Unit und die Units, die sie verwenden, je mit Abschnitt; auf Wunsch die
/// transitiven Hüllen und die Zyklen durch die Unit mit vollständigem Pfad (wie uses-cycle). Grundlage ist der
/// gemeinsame Uses-Graph (#268) ohne Bibliotheks-Units. Liefert Markdown oder mit format=json die Daten.</remarks>
unit Mcp.Internals.DependencyTools;

interface

uses
  Atlas.Common.Architecture.UsesGraph;

{$SCOPEDENUMS ON}

type
  TMcpUsesDirection = (Uses_, UsedBy, Both);

  TMcpDependencyTools = class
  public
    /// <summary>"uses", "usedBy" oder "both" ('' = both); False bei anderem Text.</summary>
    class function ParseDirection(const AText: string; out ADirection: TMcpUsesDirection): Boolean; static;
    /// <summary>get_unit_dependencies für die Unit AUnit (Name oder absoluter Pfad); eine
    /// unbekannte Unit liefert einen Hinweistext.</summary>
    class function UnitDependencies(AGraph: TUsesGraph; const AUnit, ARoot: string; ADirection: TMcpUsesDirection;
      ATransitive, AJson: Boolean): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Paths,
  Atlas.Text.Names;

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TMcpDependencyText = (FileText, AllDependenciesTransitive, ViaImplementationUses, None, UnitIsNotInThe, UsedBy,
    AllUsersTransitive, InterfaceUsesOnlyCompilerError, UsesText, Cycles);

const
  cTexts: array[TMcpDependencyText] of TAtlasText = (
    (De: 'Datei: '; En: 'File: '),
    (De: 'Alle Abhängigkeiten, transitiv'; En: 'All dependencies, transitive'),
    (De: '- %s (über implementation-uses)'; En: '- %s (via implementation uses)'),
    (De: '- keine'; En: '- none'),
    (De: 'Unit %s steht nicht im Uses-Graphen (nur Units der Projekte, ohne RTL/VCL; Index noch nicht vollständig?).';
     En: 'Unit %s is not in the uses graph (only units of the projects, without RTL/VCL; index not complete yet?).'),
    (De: '## Verwendet von (%d)'; En: '## Used by (%d)'),
    (De: 'Alle Nutzer, transitiv'; En: 'All users, transitive'),
    (De: '- %s (nur interface-uses, Compilerfehler wie F2047)';
     En: '- %s (interface uses only, compiler error like F2047)'),
    (De: '## Verwendet (%d)'; En: '## Uses (%d)'),
    (De: '## Zyklen'; En: '## Cycles'));

{ TMcpDependencyTools }

class function TMcpDependencyTools.ParseDirection(const AText: string; out ADirection: TMcpUsesDirection): Boolean;
begin
  Result := True;
  if (AText = '') or SameText(AText, 'both') then
  begin
    ADirection := TMcpUsesDirection.Both;
  end
  else if SameText(AText, 'uses') then
  begin
    ADirection := TMcpUsesDirection.Uses_;
  end
  else if SameText(AText, 'usedBy') then
  begin
    ADirection := TMcpUsesDirection.UsedBy;
  end
  else
  begin
    ADirection := TMcpUsesDirection.Both;
    Result := False;
  end;
end;

type
  /// <summary>Bericht von get_unit_dependencies für einen Knoten des Uses-Graphen, als Markdown und JSON.</summary>
  TDependencyReport = class
  private
    FGraph: TUsesGraph;
    FRoot: string;
    FNode: Integer;
    FCurrent: TUsesNode;
    // Zeilen als string statt TStringList: Pfeile und andere Zeichen außerhalb der Codepage bleiben so auf jeder
    // Plattform erhalten.
    FOutput: string;
    FJson: TJSONObject;
    procedure Add(const ALine: string);
    procedure AddNames(const ATitle, AKey: string; const ANodes: TArray<Integer>);
    procedure AddUnit(AList: TJSONArray; const AUnit, ASection: string);
    function CyclePath(const AEdge: TUsesEdge; out AInterfaceOnly: Boolean): TUsesEdges;
    procedure AddCycle(AList: TJSONArray; const APath: TUsesEdges; AInterfaceOnly: Boolean);
  public
    constructor Create(AGraph: TUsesGraph; ANode: Integer; const ARoot: string);
    destructor Destroy; override;
    procedure AddUses(ATransitive: Boolean);
    procedure AddUsedBy(ATransitive: Boolean);
    procedure AddCycles;
    function Text(AJson: Boolean): string;
  end;

{ TDependencyReport }

constructor TDependencyReport.Create(AGraph: TUsesGraph; ANode: Integer; const ARoot: string);
begin
  inherited Create;
  FGraph := AGraph;
  FNode := ANode;
  FRoot := ARoot;
  FCurrent := AGraph.Node(ANode);
  FJson := TJSONObject.Create;
  FJson.AddPair('unit', FCurrent.UnitName);
  FJson.AddPair('file', TProjectPaths.RelativeTo(ARoot, FCurrent.FileName));
  Add('# ' + FCurrent.UnitName);
  Add(cTexts[TMcpDependencyText.FileText].Text + TProjectPaths.RelativeTo(ARoot, FCurrent.FileName));
end;

destructor TDependencyReport.Destroy;
begin
  FJson.Free;
  inherited;
end;

procedure TDependencyReport.Add(const ALine: string);
begin
  FOutput := FOutput + ALine + sLineBreak;
end;

procedure TDependencyReport.AddNames(const ATitle, AKey: string; const ANodes: TArray<Integer>);
var
  mNames: TStringList;
  mEntry: Integer;
  mName: string;
  mValues: TJSONArray;
begin
  mNames := TStringList.Create;
  try
    mNames.Sorted := True;
    mNames.Duplicates := dupIgnore;
    for mEntry in ANodes do
    begin
      mNames.Add(FGraph.Node(mEntry).UnitName);
    end;
    mValues := TJSONArray.Create;
    FJson.AddPair(AKey, mValues);
    Add('');
    Add(Format('## %s (%d)', [ATitle, mNames.Count]));
    for mName in mNames do
    begin
      Add('- ' + mName);
      mValues.Add(mName);
    end;
  finally
    mNames.Free;
  end;
end;

procedure TDependencyReport.AddUnit(AList: TJSONArray; const AUnit, ASection: string);
var
  mItem: TJSONObject;
begin
  Add(Format('- %s (%s)', [AUnit, ASection]));
  mItem := TJSONObject.Create;
  AList.AddElement(mItem);
  mItem.AddPair('unit', AUnit);
  mItem.AddPair('section', ASection);
end;

function TDependencyReport.CyclePath(const AEdge: TUsesEdge; out AInterfaceOnly: Boolean): TUsesEdges;
begin
  Result := nil;
  AInterfaceOnly := False;
  if AEdge.Section = TUsesSection.Interface_ then
  begin
    Result := FGraph.Path(AEdge.Target, FNode, cInterfaceUsesOnly);
    AInterfaceOnly := Result <> nil;
  end;
  if Result = nil then
  begin
    Result := FGraph.Path(AEdge.Target, FNode, cAllUsesSections);
  end;
  if Result <> nil then
  begin
    Result := TArray<TUsesEdge>.Create(AEdge) + Result;
  end;
end;

procedure TDependencyReport.AddCycle(AList: TJSONArray; const APath: TUsesEdges; AInterfaceOnly: Boolean);
var
  mItem: TJSONObject;
  mSteps: TJSONArray;
  mBack: TUsesEdge;
begin
  if AInterfaceOnly then
  begin
    Add(cTexts[TMcpDependencyText.InterfaceUsesOnlyCompilerError].Fmt([FGraph.Describe(APath)]));
  end
  else
  begin
    Add(cTexts[TMcpDependencyText.ViaImplementationUses].Fmt([FGraph.Describe(APath)]));
  end;
  mItem := TJSONObject.Create;
  AList.AddElement(mItem);
  mSteps := TJSONArray.Create;
  mItem.AddPair('path', mSteps);
  mSteps.Add(FCurrent.UnitName);
  for mBack in APath do
  begin
    mSteps.Add(FGraph.Node(mBack.Target).UnitName);
  end;
  mItem.AddPair('interfaceOnly', TJSONBool.Create(AInterfaceOnly));
end;

procedure TDependencyReport.AddUses(ATransitive: Boolean);
var
  mList: TJSONArray;
  mEdge: TUsesEdge;
begin
  mList := TJSONArray.Create;
  FJson.AddPair('uses', mList);
  Add('');
  Add(cTexts[TMcpDependencyText.UsesText].Fmt([Length(FCurrent.Outgoing)]));
  for mEdge in FCurrent.Outgoing do
  begin
    AddUnit(mList, FGraph.Node(mEdge.Target).UnitName,
      TTextNames.SectionKeyword(mEdge.Section = TUsesSection.Interface_));
  end;
  if ATransitive then
  begin
    AddNames(cTexts[TMcpDependencyText.AllDependenciesTransitive].Text, 'transitiveUses', FGraph.Dependencies(FNode,
      cAllUsesSections));
  end;
end;

procedure TDependencyReport.AddUsedBy(ATransitive: Boolean);
var
  mList: TJSONArray;
  mUsers: TStringList;
  mRef: TUsesEdgeRef;
  mEdge: TUsesEdge;
  mText: string;
begin
  mList := TJSONArray.Create;
  FJson.AddPair('usedBy', mList);
  Add('');
  Add(cTexts[TMcpDependencyText.UsedBy].Fmt([Length(FCurrent.Incoming)]));
  // Eingehende Kanten stehen in Ladereihenfolge; nach Unit-Namen sortiert ist die Ausgabe stabil.
  mUsers := TStringList.Create;
  try
    for mRef in FCurrent.Incoming do
    begin
      mEdge := FGraph.Node(mRef.Source).Outgoing[mRef.Item];
      mUsers.Add(FGraph.Node(mRef.Source).UnitName + #9 +
        TTextNames.SectionKeyword(mEdge.Section = TUsesSection.Interface_));
    end;
    mUsers.CaseSensitive := False;
    mUsers.Sort;
    for mText in mUsers do
    begin
      AddUnit(mList, Copy(mText, 1, Pos(#9, mText) - 1), Copy(mText, Pos(#9, mText) + 1, MaxInt));
    end;
  finally
    mUsers.Free;
  end;
  if ATransitive then
  begin
    AddNames(cTexts[TMcpDependencyText.AllUsersTransitive].Text, 'transitiveUsedBy', FGraph.Dependents(FNode,
      cAllUsesSections));
  end;
end;

procedure TDependencyReport.AddCycles;
var
  mList: TJSONArray;
  mSeen: TDictionary<Integer, Boolean>;
  mEdge: TUsesEdge;
  mPath: TUsesEdges;
  mInterfaceOnly: Boolean;
begin
  // Zyklen durch die Unit: je uses-Eintrag der kürzeste Weg zurück, wie die Regel uses-cycle.
  mList := TJSONArray.Create;
  FJson.AddPair('cycles', mList);
  Add('');
  Add(cTexts[TMcpDependencyText.Cycles].Text);
  mSeen := TDictionary<Integer, Boolean>.Create;
  try
    for mEdge in FCurrent.Outgoing do
    begin
      if mSeen.ContainsKey(mEdge.Target) then
      begin
        Continue;
      end;
      mSeen.Add(mEdge.Target, True);
      mPath := CyclePath(mEdge, mInterfaceOnly);
      if mPath <> nil then
      begin
        AddCycle(mList, mPath, mInterfaceOnly);
      end;
    end;
  finally
    mSeen.Free;
  end;
  if mList.Count = 0 then
  begin
    Add(cTexts[TMcpDependencyText.None].Text);
  end;
end;

function TDependencyReport.Text(AJson: Boolean): string;
begin
  if AJson then
  begin
    Result := FJson.ToJSON;
  end
  else
  begin
    Result := TrimRight(FOutput);
  end;
end;

class function TMcpDependencyTools.UnitDependencies(AGraph: TUsesGraph; const AUnit, ARoot: string;
  ADirection: TMcpUsesDirection; ATransitive, AJson: Boolean): string;
var
  mNode: Integer;
  mReport: TDependencyReport;
begin
  mNode := AGraph.IndexOf(AUnit);
  if mNode < 0 then
  begin
    mNode := AGraph.IndexOfFile(AUnit);
  end;
  if (mNode < 0) or not AGraph.Node(mNode).Active then
  begin
    Exit(cTexts[TMcpDependencyText.UnitIsNotInThe].Fmt([AUnit]));
  end;
  mReport := TDependencyReport.Create(AGraph, mNode, ARoot);
  try
    if ADirection in [TMcpUsesDirection.Uses_, TMcpUsesDirection.Both] then
    begin
      mReport.AddUses(ATransitive);
    end;
    if ADirection in [TMcpUsesDirection.UsedBy, TMcpUsesDirection.Both] then
    begin
      mReport.AddUsedBy(ATransitive);
    end;
    mReport.AddCycles;
    Result := mReport.Text(AJson);
  finally
    mReport.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.DependencyTools', cTexts);

end.
